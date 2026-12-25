import { type LlmConfig, makeSuggester, MAX_TOKENS, type Provider, PROVIDERS, TIMEOUT_MS } from "./llm";
import { LruCache } from "./cache";
import { handle } from "./suggest";

const cache = new LruCache<Promise<string[]>>();

const API_KEY_NAMES: Record<Provider, keyof Env | undefined> = {
	openai: "OPENAI_API_KEY",
	groq: "GROQ_API_KEY",
	cerebras: "CEREBRAS_API_KEY",
	"workers-ai": undefined,
};

function readNumber(value: string | undefined, fallback: number): number {
	const n = Number(value);
	return value && Number.isFinite(n) && n >= 0 ? n : fallback;
}

export function llmConfig(env: Env): LlmConfig | undefined {
	const provider = (env.LLM_PROVIDER || "openai") as Provider;
	if (!PROVIDERS.includes(provider) || !env.LLM_MODEL) return undefined;
	const keyName = API_KEY_NAMES[provider];
	const apiKey = keyName ? (env[keyName] as string | undefined) : undefined;
	if (keyName && !apiKey) return undefined;
	return {
		provider,
		model: env.LLM_MODEL,
		apiKey,
		reasoningEffort: env.LLM_REASONING_EFFORT || undefined,
		maxTokens: readNumber(env.LLM_MAX_TOKENS, MAX_TOKENS),
		hedgeMs: readNumber(env.LLM_HEDGE_MS, 0),
		timeoutMs: TIMEOUT_MS,
	};
}

export default {
	async fetch(request, env): Promise<Response> {
		const config = llmConfig(env);
		return handle(request, {
			appKey: env.APP_KEY,
			llmConfigured: config !== undefined,
			suggester: config ? makeSuggester(config, env.AI) : async () => undefined,
			cache,
			rateLimit: async () => {
				try {
					const { success } = await env.RATE_LIMITER.limit({ key: request.headers.get("cf-connecting-ip") ?? "unknown" });
					return success;
				} catch {
					return true;
				}
			},
		});
	},
} satisfies ExportedHandler<Env>;
