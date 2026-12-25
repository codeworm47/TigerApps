import { describe, expect, it, vi } from "vitest";
import { cacheKey, LruCache } from "../src/cache";
import { type Deps, handle } from "../src/suggest";

const KEY = "test-app-key";
const OK_RESULT = { can_suggest: true, suggestion_1: "Only if you dance with me", suggestion_2: "Your smile is louder than the DJ" };

function request(body: unknown) {
	return new Request("https://example.com/suggest", { method: "POST", headers: { "x-app-key": KEY }, body: JSON.stringify(body) });
}

function deps(suggester: Deps["suggester"], cache = new LruCache<Promise<string[]>>()): Deps {
	return { appKey: KEY, llmConfigured: true, suggester, cache };
}

describe("LruCache", () => {
	it("evicts the least recently used item", () => {
		const cache = new LruCache<number>(2);
		cache.set("a", 1);
		cache.set("b", 2);
		expect(cache.get("a")).toBe(1);
		cache.set("c", 3);
		expect(cache.get("b")).toBeUndefined();
		expect(cache.get("a")).toBe(1);
		expect(cache.get("c")).toBe(3);
		expect(cache.size).toBe(2);
	});

	it("overwrites an existing key without growing", () => {
		const cache = new LruCache<number>(2);
		cache.set("a", 1);
		cache.set("a", 2);
		expect(cache.get("a")).toBe(2);
		expect(cache.size).toBe(1);
	});

	it("peeks without changing the order", () => {
		const cache = new LruCache<number>(2);
		cache.set("a", 1);
		cache.set("b", 2);
		expect(cache.peek("a")).toBe(1);
		cache.set("c", 3);
		expect(cache.get("a")).toBeUndefined();
	});

	it("hashes keys so no plain text is stored", async () => {
		const key = await cacheKey(["secret flirt text", []]);
		expect(key).toMatch(/^[0-9a-f]{64}$/);
		expect(await cacheKey(["secret flirt text", []])).toBe(key);
		expect(await cacheKey(["secret flirt text!", []])).not.toBe(key);
	});
});

describe("POST /suggest caching", () => {
	it("serves a repeated request from the cache", async () => {
		const suggester = vi.fn(async () => OK_RESULT);
		const d = deps(suggester);
		const first = await (await handle(request({ message: "Do you like this song?" }), d)).json();
		const second = await (await handle(request({ message: "  Do you like this song?  " }), d)).json();
		expect(second).toEqual(first);
		expect(suggester).toHaveBeenCalledOnce();
	});

	it("caches empty suggestions too", async () => {
		const suggester = vi.fn(async () => ({ can_suggest: false, suggestion_1: "", suggestion_2: "" }));
		const d = deps(suggester);
		await handle(request({ message: "What's your name?" }), d);
		const response = await handle(request({ message: "What's your name?" }), d);
		expect(await response.json()).toEqual({ suggestions: [] });
		expect(suggester).toHaveBeenCalledOnce();
	});

	it("keys on history as well as the message", async () => {
		const suggester = vi.fn(async () => OK_RESULT);
		const d = deps(suggester);
		await handle(request({ message: "hi" }), d);
		await handle(request({ message: "hi", history: [{ side: "them", text: "hey" }] }), d);
		await handle(request({ message: "hi", history: [{ side: "me", text: "hey" }] }), d);
		expect(suggester).toHaveBeenCalledTimes(3);
	});

	it("shares one LLM call between concurrent identical requests", async () => {
		const suggester = vi.fn(() => new Promise((resolve) => setTimeout(() => resolve(OK_RESULT), 10)));
		const d = deps(suggester);
		const responses = await Promise.all([handle(request({ message: "hi" }), d), handle(request({ message: "hi" }), d)]);
		expect(responses.map((r) => r.status)).toEqual([200, 200]);
		expect(suggester).toHaveBeenCalledOnce();
	});

	it.each([
		["LLM failure", vi.fn().mockRejectedValueOnce(new Error("boom")).mockResolvedValue(OK_RESULT)],
		["invalid output", vi.fn().mockResolvedValueOnce("garbage").mockResolvedValue(OK_RESULT)],
	])("does not cache a %s", async (_, suggester) => {
		const log = vi.spyOn(console, "log").mockImplementation(() => {});
		const d = deps(suggester);
		expect((await handle(request({ message: "hi" }), d)).status).toBe(502);
		expect((await handle(request({ message: "hi" }), d)).status).toBe(200);
		expect(suggester).toHaveBeenCalledTimes(2);
		log.mockRestore();
	});

	it("does not touch the cache for rejected requests", async () => {
		const cache = new LruCache<Promise<string[]>>();
		const d = { ...deps(vi.fn(async () => OK_RESULT), cache), rateLimit: async () => false };
		expect((await handle(request({ message: "hi" }), d)).status).toBe(429);
		expect(cache.size).toBe(0);
	});
});
