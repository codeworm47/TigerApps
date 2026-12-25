import { describe, expect, it, vi } from "vitest";
import { buildPrompt, cleanSuggestion, type Deps, handle, isAuthorized, MAX_SUGGESTION_CHARS, SYSTEM_PROMPT } from "../src/suggest";

const KEY = "test-app-key";
const OK_RESULT = { can_suggest: true, suggestion_1: "Only if you dance with me 💃", suggestion_2: "Your smile is louder than the DJ" };

function deps(overrides: Partial<Deps> = {}): Deps & { suggester: ReturnType<typeof vi.fn> } {
	return { appKey: KEY, llmConfigured: true, suggester: vi.fn(async () => OK_RESULT), ...overrides } as Deps & { suggester: ReturnType<typeof vi.fn> };
}

async function call(body: unknown, d = deps(), init: { method?: string; path?: string; key?: string | null } = {}) {
	const headers = new Headers({ "content-type": "application/json" });
	const key = init.key === undefined ? KEY : init.key;
	if (key !== null) headers.set("x-app-key", key);
	const method = init.method ?? "POST";
	const request = new Request(`https://example.com${init.path ?? "/suggest"}`, {
		method,
		headers,
		body: method === "GET" ? undefined : typeof body === "string" ? body : JSON.stringify(body),
	});
	const response = await handle(request, d);
	return { status: response.status, payload: (await response.json()) as Record<string, unknown>, deps: d };
}

describe("POST /suggest", () => {
	it("returns two suggestions for a valid request", async () => {
		const { status, payload, deps: d } = await call({ message: "Do you come here often?", history: [{ side: "me", text: "Hi!" }, { side: "them", text: "Hey" }] });
		expect(status).toBe(200);
		expect(payload).toEqual({ suggestions: [OK_RESULT.suggestion_1, OK_RESULT.suggestion_2] });
		expect(d.suggester).toHaveBeenCalledOnce();
		const [messages] = d.suggester.mock.calls[0];
		expect(messages[1].content).toContain("[me] Hi!\n[them] Hey");
	});

	it("treats history as optional", async () => {
		const { status, payload } = await call({ message: "Hola guapo" });
		expect(status).toBe(200);
		expect(payload.suggestions).toHaveLength(2);
	});

	it.each([
		{ can_suggest: false, suggestion_1: "", suggestion_2: "" },
		{ can_suggest: false, suggestion_1: "I'm Alex", suggestion_2: "Guess!" },
	])("returns an empty list when no reply can naturally be suggested (%o)", async (result) => {
		const { status, payload } = await call({ message: "What's your name?" }, deps({ suggester: vi.fn(async () => result) }));
		expect(status).toBe(200);
		expect(payload).toEqual({ suggestions: [] });
	});

	it.each([null, "", "wrong"])("rejects a missing or wrong key with 401 (%s)", async (key) => {
		const { status, payload, deps: d } = await call({ message: "hi" }, deps(), { key });
		expect(status).toBe(401);
		expect(payload.error).toBeTypeOf("string");
		expect(d.suggester).not.toHaveBeenCalled();
	});

	it("rejects everyone when APP_KEY is not configured", async () => {
		const { status } = await call({ message: "hi" }, deps({ appKey: undefined }), { key: "" });
		expect(status).toBe(401);
	});

	it("checks auth before validation", async () => {
		const { status } = await call({ message: "" }, deps(), { key: null });
		expect(status).toBe(401);
	});

	it.each([
		"not json",
		"[]",
		"{}",
		{ message: "" },
		{ message: "   " },
		{ message: 42 },
		{ message: "x".repeat(201) },
		{ message: "hi", history: "nope" },
		{ message: "hi", history: Array(7).fill({ side: "me", text: "a" }) },
		{ message: "hi", history: ["text"] },
		{ message: "hi", history: [{ side: "system", text: "a" }] },
		{ message: "hi", history: [{ side: "me", text: "" }] },
		{ message: "hi", history: [{ side: "me", text: "x".repeat(201) }] },
		{ message: "hi", pad: "x".repeat(20_000) },
	])("rejects invalid input with 400 (%#)", async (body) => {
		const { status, payload, deps: d } = await call(body);
		expect(status).toBe(400);
		expect(payload.error).toBeTypeOf("string");
		expect(d.suggester).not.toHaveBeenCalled();
	});

	it("accepts limits exactly, counting emoji as one character", async () => {
		const { status } = await call({ message: "💃".repeat(200), history: Array(6).fill({ side: "them", text: "y" }) });
		expect(status).toBe(200);
	});

	it("returns 429 when rate limited", async () => {
		const { status, payload, deps: d } = await call({ message: "hi" }, deps({ rateLimit: async () => false }));
		expect(status).toBe(429);
		expect(payload.error).toBeTypeOf("string");
		expect(d.suggester).not.toHaveBeenCalled();
	});

	it("proceeds when the rate limiter allows", async () => {
		const { status } = await call({ message: "hi" }, deps({ rateLimit: async () => true }));
		expect(status).toBe(200);
	});

	it("returns 502 on LLM failure and logs no message content", async () => {
		const log = vi.spyOn(console, "log").mockImplementation(() => {});
		const failing = vi.fn(async () => {
			throw Object.assign(new Error("boom secret flirt text"), { status: 400, code: "bad_param" });
		});
		const { status, payload } = await call({ message: "secret flirt text" }, deps({ suggester: failing }));
		expect(status).toBe(502);
		expect(payload).toEqual({ error: "LLM request failed" });
		const logged = log.mock.calls.flat().join(" ");
		expect(logged).toContain("llm_error type=Error status=400 code=bad_param");
		expect(logged).not.toContain("secret");
		log.mockRestore();
	});

	it.each([
		{ can_suggest: true, suggestion_1: "", suggestion_2: "b" },
		{ can_suggest: true, suggestion_1: "a" },
		{ can_suggest: true, suggestion_1: null, suggestion_2: 3 },
		{ suggestion_1: "a", suggestion_2: "b" },
		{ can_suggest: "no", suggestion_1: "a", suggestion_2: "b" },
		"garbage",
		undefined,
	])("returns 502 on invalid LLM output (%o)", async (result) => {
		const { status } = await call({ message: "hi" }, deps({ suggester: vi.fn(async () => result) }));
		expect(status).toBe(502);
	});

	it("returns 502 when the LLM is not configured", async () => {
		const d = deps({ llmConfigured: false });
		const { status } = await call({ message: "hi" }, d);
		expect(status).toBe(502);
		expect(d.suggester).not.toHaveBeenCalled();
	});

	it("trims long suggestions to the limit at a word boundary", async () => {
		const long = "You must be a DJ because every time you smile the whole room drops its beat and starts dancing along";
		const { status, payload } = await call({ message: "hi" }, deps({ suggester: vi.fn(async () => ({ can_suggest: true, suggestion_1: long, suggestion_2: "x".repeat(200) })) }));
		expect(status).toBe(200);
		const suggestions = payload.suggestions as string[];
		for (const s of suggestions) expect([...s].length).toBeLessThanOrEqual(MAX_SUGGESTION_CHARS);
		expect(long.startsWith(suggestions[0])).toBe(true);
	});

	it.each([
		["GET", "/suggest", 405],
		["POST", "/", 404],
		["POST", "/other", 404],
		["POST", "/suggest/", 200],
	])("routes %s %s to %i", async (method, path, expected) => {
		const { status } = await call({ message: "hi" }, deps(), { method, path });
		expect(status).toBe(expected);
	});
});

describe("helpers", () => {
	it("compares keys exactly", () => {
		expect(isAuthorized("abc", "abc")).toBe(true);
		expect(isAuthorized("abc", "abd")).toBe(false);
		expect(isAuthorized("abc", "abcd")).toBe(false);
		expect(isAuthorized(null, "abc")).toBe(false);
		expect(isAuthorized("abc", undefined)).toBe(false);
	});

	it("cleans quotes and whitespace", () => {
		expect(cleanSuggestion('  "Hello\n  there"  ')).toBe("Hello there");
		expect(cleanSuggestion(null)).toBe("");
		expect(cleanSuggestion("Right? It\u0019s stuck \u0001f")).toBe("Right? It s stuck f");
		expect(cleanSuggestion("\u0000\u0007")).toBe("");
	});

	it("builds a prompt with the rules, history and message", () => {
		const [system, user] = buildPrompt("Bonsoir", [
			{ side: "me", text: "Salut" },
			{ side: "them", text: "Coucou" },
		]);
		expect(system).toEqual({ role: "system", content: SYSTEM_PROMPT });
		expect(user.role).toBe("user");
		expect(user.content).toContain("[me] Salut\n[them] Coucou");
		expect(user.content.endsWith("Bonsoir\n</message>")).toBe(true);
		for (const rule of ["exactly 2", "same language", "Never explicit", "pressuring", "can_suggest", "what's your name?"]) {
			expect(SYSTEM_PROMPT).toContain(rule);
		}
	});
});
