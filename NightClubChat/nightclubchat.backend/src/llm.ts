import type { ChatMessage, Suggester } from "./suggest";

export const MAX_TOKENS = 100;
export const TEMPERATURE = 0.9;
export const TIMEOUT_MS = 4_500;

export const PROVIDERS = ["openai", "groq", "cerebras", "workers-ai"] as const;
export type Provider = (typeof PROVIDERS)[number];

export const BASE_URLS: Record<Exclude<Provider, "workers-ai">, string> = {
	openai: "https://api.openai.com/v1",
	groq: "https://api.groq.com/openai/v1",
	cerebras: "https://api.cerebras.ai/v1",
};

export interface LlmConfig {
	provider: Provider;
	model: string;
	apiKey?: string;
	reasoningEffort?: string;
	maxTokens: number;
	hedgeMs: number;
	timeoutMs: number;
}

export const RESPONSE_SCHEMA = {
	type: "object",
	properties: {
		can_suggest: { type: "boolean", description: "false when a natural reply needs a personal fact only the replier knows" },
		suggestion_1: { type: "string", description: "First reply, at most 60 characters; empty when can_suggest is false" },
		suggestion_2: { type: "string", description: "Second reply, different style, at most 60 characters; empty when can_suggest is false" },
	},
	required: ["can_suggest", "suggestion_1", "suggestion_2"],
	additionalProperties: false,
} as const;

export class LlmError extends Error {
	override name = "LlmError";
	constructor(
		message: string,
		readonly status?: number,
		readonly code?: string,
	) {
		super(message);
	}
}

export function buildChatBody(config: LlmConfig, messages: ChatMessage[]): Record<string, unknown> {
	const body: Record<string, unknown> = {
		model: config.model,
		messages,
		temperature: TEMPERATURE,
		max_completion_tokens: config.maxTokens,
		response_format: {
			type: "json_schema",
			json_schema: { name: "suggestions", strict: true, schema: RESPONSE_SCHEMA },
		},
	};
	if (config.reasoningEffort) body.reasoning_effort = config.reasoningEffort;
	return body;
}

function parseContent(content: unknown): unknown {
	if (typeof content === "object" && content !== null) return content;
	if (typeof content !== "string") throw new LlmError("empty completion");
	try {
		return JSON.parse(content);
	} catch {
		throw new LlmError("completion is not JSON");
	}
}

export async function callChatCompletions(
	config: LlmConfig,
	messages: ChatMessage[],
	signal: AbortSignal,
	fetchImpl: typeof fetch = fetch,
): Promise<unknown> {
	if (config.provider === "workers-ai") throw new LlmError("workers-ai is not an HTTP provider");
	const response = await fetchImpl(`${BASE_URLS[config.provider]}/chat/completions`, {
		method: "POST",
		headers: { authorization: `Bearer ${config.apiKey}`, "content-type": "application/json" },
		body: JSON.stringify(buildChatBody(config, messages)),
		signal,
	});
	if (!response.ok) {
		let code: string | undefined;
		try {
			const err = (await response.json()) as { error?: { code?: unknown; type?: unknown } };
			code = String(err.error?.code ?? err.error?.type ?? "") || undefined;
		} catch {}
		throw new LlmError("provider returned an error", response.status, code);
	}
	const data = (await response.json()) as { choices?: { message?: { content?: unknown } }[] };
	return parseContent(data.choices?.[0]?.message?.content);
}

export async function callWorkersAi(ai: Ai, config: LlmConfig, messages: ChatMessage[]): Promise<unknown> {
	const binding = ai as unknown as { run(model: string, inputs: Record<string, unknown>): Promise<{ response?: unknown }> };
	const result = await binding.run(config.model, {
		messages,
		temperature: TEMPERATURE,
		max_tokens: config.maxTokens,
		response_format: { type: "json_schema", json_schema: RESPONSE_SCHEMA },
	});
	return parseContent(result?.response);
}

export function hedge<T>(attempt: (signal: AbortSignal) => Promise<T>, hedgeMs: number, timeoutMs: number): Promise<T> {
	return new Promise<T>((resolve, reject) => {
		const controllers: AbortController[] = [];
		let settled = false;
		let running = 0;
		let hedged = false;
		let hedgeTimer: ReturnType<typeof setTimeout> | null = null;

		const finish = (fn: () => void) => {
			if (settled) return;
			settled = true;
			clearTimeout(hedgeTimer);
			clearTimeout(timeoutTimer);
			for (const c of controllers) c.abort();
			fn();
		};

		const launch = () => {
			const controller = new AbortController();
			controllers.push(controller);
			running++;
			attempt(controller.signal).then(
				(value) => finish(() => resolve(value)),
				(err) => {
					running--;
					if (settled) return;
					if (hedgeMs > 0 && !hedged) {
						hedged = true;
						clearTimeout(hedgeTimer);
						launch();
					} else if (running === 0) {
						finish(() => reject(err));
					}
				},
			);
		};

		const timeoutTimer = setTimeout(() => finish(() => reject(new LlmError("timeout"))), timeoutMs);
		launch();
		if (hedgeMs > 0) {
			hedgeTimer = setTimeout(() => {
				if (!settled && !hedged) {
					hedged = true;
					launch();
				}
			}, hedgeMs);
		}
	});
}

export function makeSuggester(config: LlmConfig, ai?: Ai, fetchImpl: typeof fetch = fetch): Suggester {
	return (messages) =>
		hedge(
			(signal) => (config.provider === "workers-ai" ? callWorkersAi(ai as Ai, config, messages) : callChatCompletions(config, messages, signal, fetchImpl)),
			config.hedgeMs,
			config.timeoutMs,
		);
}
