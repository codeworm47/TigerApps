import { env, exports } from "cloudflare:workers";
import { describe, expect, it } from "vitest";
import { llmConfig } from "../src/index";

const URL = "https://example.com/suggest";

describe("worker", () => {
	it("returns 401 without X-App-Key", async () => {
		const response = await exports.default.fetch(URL, { method: "POST", body: JSON.stringify({ message: "hi" }) });
		expect(response.status).toBe(401);
		expect(await response.json()).toEqual({ error: "missing or invalid X-App-Key" });
	});

	it("returns 400 for an empty message with a valid key", async () => {
		const response = await exports.default.fetch(URL, { method: "POST", headers: { "x-app-key": "test-app-key" }, body: JSON.stringify({ message: "" }) });
		expect(response.status).toBe(400);
		expect(response.headers.get("content-type")).toContain("application/json");
	});

	it("returns 404 for other paths", async () => {
		const response = await exports.default.fetch("https://example.com/", { method: "POST" });
		expect(response.status).toBe(404);
	});
});

describe("llmConfig", () => {
	it("reads provider, model, key and tuning vars", () => {
		const config = llmConfig({ ...env, LLM_PROVIDER: "groq", LLM_MODEL: "openai/gpt-oss-20b", GROQ_API_KEY: "gsk", LLM_REASONING_EFFORT: "low", LLM_MAX_TOKENS: "300", LLM_HEDGE_MS: "900" });
		expect(config).toMatchObject({ provider: "groq", model: "openai/gpt-oss-20b", apiKey: "gsk", reasoningEffort: "low", maxTokens: 300, hedgeMs: 900 });
	});

	it("defaults max tokens and hedging", () => {
		expect(llmConfig({ ...env, LLM_MAX_TOKENS: undefined, LLM_HEDGE_MS: "" })).toMatchObject({ maxTokens: 100, hedgeMs: 0 });
	});

	it("is undefined when the provider key is missing or the provider is unknown", () => {
		expect(llmConfig({ ...env, LLM_PROVIDER: "cerebras", CEREBRAS_API_KEY: undefined })).toBeUndefined();
		expect(llmConfig({ ...env, LLM_PROVIDER: "nope" })).toBeUndefined();
	});

	it("needs no key for workers-ai", () => {
		expect(llmConfig({ ...env, LLM_PROVIDER: "workers-ai", LLM_MODEL: "@cf/meta/llama-3.1-8b-instruct" })).toMatchObject({ provider: "workers-ai", apiKey: undefined });
	});
});
