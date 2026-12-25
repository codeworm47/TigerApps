import { describe, expect, it, vi } from "vitest";
import { BASE_URLS, buildChatBody, callChatCompletions, callWorkersAi, hedge, type LlmConfig, LlmError, makeSuggester, MAX_TOKENS, RESPONSE_SCHEMA, TEMPERATURE } from "../src/llm";
import type { ChatMessage } from "../src/suggest";

const MESSAGES: ChatMessage[] = [
	{ role: "system", content: "sys" },
	{ role: "user", content: "hi" },
];
const RESULT = { can_suggest: true, suggestion_1: "a", suggestion_2: "b" };

function config(overrides: Partial<LlmConfig> = {}): LlmConfig {
	return { provider: "openai", model: "gpt-6-luna", apiKey: "sk-test", reasoningEffort: "none", maxTokens: MAX_TOKENS, hedgeMs: 0, timeoutMs: 1_000, ...overrides };
}

function completion(content: unknown, status = 200) {
	return new Response(JSON.stringify(status === 200 ? { choices: [{ message: { content } }] } : content), { status, headers: { "content-type": "application/json" } });
}

describe("buildChatBody", () => {
	it("uses strict structured output, budget, temperature and reasoning effort", () => {
		const body = buildChatBody(config(), MESSAGES);
		expect(body).toMatchObject({ model: "gpt-6-luna", messages: MESSAGES, temperature: TEMPERATURE, max_completion_tokens: 100, reasoning_effort: "none" });
		expect(TEMPERATURE).toBe(0.9);
		expect(body.response_format).toEqual({ type: "json_schema", json_schema: { name: "suggestions", strict: true, schema: RESPONSE_SCHEMA } });
		expect(RESPONSE_SCHEMA.required).toEqual(["can_suggest", "suggestion_1", "suggestion_2"]);
	});

	it("omits reasoning_effort when not set", () => {
		expect(buildChatBody(config({ reasoningEffort: undefined }), MESSAGES)).not.toHaveProperty("reasoning_effort");
	});
});

describe("callChatCompletions", () => {
	it.each(["openai", "groq", "cerebras"] as const)("posts to the %s endpoint and parses JSON content", async (provider) => {
		const fetchImpl = vi.fn(async () => completion(JSON.stringify(RESULT)));
		const result = await callChatCompletions(config({ provider }), MESSAGES, new AbortController().signal, fetchImpl as unknown as typeof fetch);
		expect(result).toEqual(RESULT);
		const [url, init] = fetchImpl.mock.calls[0] as unknown as [string, RequestInit];
		expect(url).toBe(`${BASE_URLS[provider]}/chat/completions`);
		expect(new Headers(init.headers).get("authorization")).toBe("Bearer sk-test");
		expect(JSON.parse(init.body as string).model).toBe("gpt-6-luna");
	});

	it("raises an LlmError with status and code on provider errors", async () => {
		const fetchImpl = vi.fn(async () => completion({ error: { code: "model_not_found" } }, 404));
		const err = await callChatCompletions(config(), MESSAGES, new AbortController().signal, fetchImpl as unknown as typeof fetch).catch((e) => e);
		expect(err).toBeInstanceOf(LlmError);
		expect(err).toMatchObject({ status: 404, code: "model_not_found" });
	});

	it.each([null, "not json"])("raises on unusable content (%s)", async (content) => {
		const fetchImpl = vi.fn(async () => completion(content));
		await expect(callChatCompletions(config(), MESSAGES, new AbortController().signal, fetchImpl as unknown as typeof fetch)).rejects.toBeInstanceOf(LlmError);
	});
});

describe("callWorkersAi", () => {
	it("passes the schema and parses object or string responses", async () => {
		for (const response of [RESULT, JSON.stringify(RESULT)]) {
			const run = vi.fn(async function (this: unknown) {
				if (this !== ai) throw new TypeError("Illegal invocation");
				return { response };
			});
			const ai = { run };
			const result = await callWorkersAi(ai as unknown as Ai, config({ provider: "workers-ai", model: "@cf/meta/llama-3.1-8b-instruct" }), MESSAGES);
			expect(result).toEqual(RESULT);
			expect(run).toHaveBeenCalledWith("@cf/meta/llama-3.1-8b-instruct", expect.objectContaining({ messages: MESSAGES, max_tokens: 100, response_format: { type: "json_schema", json_schema: RESPONSE_SCHEMA } }));
		}
	});
});

const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));

describe("hedge", () => {
	it("does not hedge when disabled", async () => {
		const attempt = vi.fn(async () => {
			await sleep(30);
			return "ok";
		});
		await expect(hedge(attempt, 0, 1_000)).resolves.toBe("ok");
		expect(attempt).toHaveBeenCalledTimes(1);
	});

	it("does not hedge a fast first attempt", async () => {
		const attempt = vi.fn(async () => "ok");
		await expect(hedge(attempt, 50, 1_000)).resolves.toBe("ok");
		await sleep(80);
		expect(attempt).toHaveBeenCalledTimes(1);
	});

	it("starts a second attempt after hedgeMs, takes the first to finish and aborts the other", async () => {
		const signals: AbortSignal[] = [];
		const attempt = vi.fn(async (signal: AbortSignal) => {
			signals.push(signal);
			await sleep(signals.length === 1 ? 300 : 10);
			return `attempt-${signals.length}`;
		});
		const started = Date.now();
		await expect(hedge(attempt, 20, 1_000)).resolves.toBe("attempt-2");
		expect(Date.now() - started).toBeLessThan(200);
		expect(attempt).toHaveBeenCalledTimes(2);
		expect(signals[0].aborted).toBe(true);
	});

	it("retries immediately when the first attempt fails before hedgeMs", async () => {
		let n = 0;
		const attempt = vi.fn(async () => {
			n++;
			if (n === 1) throw new Error("first");
			return "second";
		});
		await expect(hedge(attempt, 500, 1_000)).resolves.toBe("second");
	});

	it("rejects when every attempt fails", async () => {
		const attempt = vi.fn(async () => {
			throw new Error("nope");
		});
		await expect(hedge(attempt, 10, 1_000)).rejects.toThrow("nope");
		expect(attempt).toHaveBeenCalledTimes(2);
	});

	it("rejects on overall timeout", async () => {
		const attempt = vi.fn(() => new Promise<string>(() => {}));
		await expect(hedge(attempt, 0, 50)).rejects.toThrow("timeout");
	});
});

describe("makeSuggester", () => {
	it("routes workers-ai to the AI binding", async () => {
		const run = vi.fn(async () => ({ response: RESULT }));
		const fetchImpl = vi.fn();
		const suggest = makeSuggester(config({ provider: "workers-ai", model: "@cf/x" }), { run } as unknown as Ai, fetchImpl as unknown as typeof fetch);
		await expect(suggest(MESSAGES)).resolves.toEqual(RESULT);
		expect(fetchImpl).not.toHaveBeenCalled();
	});

	it("routes HTTP providers to fetch", async () => {
		const fetchImpl = vi.fn(async () => completion(JSON.stringify(RESULT)));
		const suggest = makeSuggester(config({ provider: "groq", model: "openai/gpt-oss-20b" }), undefined, fetchImpl as unknown as typeof fetch);
		await expect(suggest(MESSAGES)).resolves.toEqual(RESULT);
		expect(fetchImpl).toHaveBeenCalledOnce();
	});
});
