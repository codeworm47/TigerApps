# NightClubChat — Requirements

## 1. Purpose
A mobile app for loud places (night clubs, parties) where people can't hear each other. Two people talk by **passing one phone back and forth**: one types, the screen shows the message in big, playful text, and the other person replies with a tap. The app suggests flirty replies.

## 2. Tech Stack
| Layer | Choice |
|---|---|
| Mobile | Flutter (iOS + Android), single codebase |
| Data | Firebase: Firestore (chats/messages) + Anonymous Auth |
| Suggestions API | Cloudflare Workers in **TypeScript** (module syntax, `export default { fetch }`), managed with `wrangler` + `npm` (`package.json`, `wrangler.jsonc`) |
| LLM | Called directly with `fetch`, no SDK/LangChain, using structured outputs (`response_format: json_schema`, strict). Provider is configurable: OpenAI (default), Groq or Cerebras (all OpenAI-compatible Chat Completions), or Workers AI via the `AI` binding |
| Config | Secrets `APP_KEY` and the active provider's key (`OPENAI_API_KEY` / `GROQ_API_KEY` / `CEREBRAS_API_KEY`) via `wrangler secret put`; vars `LLM_PROVIDER`, `LLM_MODEL`, `LLM_REASONING_EFFORT`, `LLM_MAX_TOKENS`, `LLM_HEDGE_MS`, set by the deploy script; read from `env`. Default: OpenAI `gpt-6-luna` with `reasoning_effort: none` (OpenAI nano models are retired; don't use them) |

### 2.1 Backend Choices (verified by measurement)
- Latency is the top priority (see NFR-3). End-to-end time is dominated by the LLM call; the Worker itself must add almost nothing.
- TypeScript instead of Python Workers: the Python Worker (Pyodide + LangChain, 36 MB bundle) measured 0.5–0.85s cold starts and needed runtime workarounds. The TypeScript Worker is ~13 KB, cold-starts in ~70 ms end to end, and adds ~40 ms on warm requests.
- No LangChain/SDK: one `fetch` per request keeps CPU and startup minimal; structured outputs guarantee the response shape.
- Hedging (`LLM_HEDGE_MS` > 0): if the LLM hasn't answered within that many ms, a second identical request is started and the first answer wins (the other is aborted). It also retries once on a fast failure. Off (`0`) by default; enable only when benchmarks show it cuts the tail.
- AWS Lambda was considered and rejected: worse cold starts (unless paying for provisioned concurrency) and single-region hosting.

## 3. Repo Layout
```
NightClubChat/
  docs/                       # specs (this file)
  nightclubchat.mobileapps/   # Flutter app
  nightclubchat.backend/      # Cloudflare Python Worker + deploy script
```
- **All** backend code, config, tests and scripts live under `nightclubchat.backend/`.
- **All** Flutter code and mobile config live under `nightclubchat.mobileapps/`.
- Nothing outside these folders except docs in `docs/`.

## 4. Core Concepts
- **Chat**: one conversation with one person, on one device.
- **Message**: text + `side` (`me` = phone owner, `them` = the other person). Sides alternate by default.
- **Turn**: after a message is shown, the phone is handed to the other side, who replies.

## 5. Functional Requirements

### FR-1 Chat List
- FR-1.1 Shows all chats, newest activity first: title, last message preview, relative time.
- FR-1.2 Title defaults to the chat's start time (e.g. "Sat 01:42"); user can rename.
- FR-1.3 "New chat" button opens an empty Chat view.
- FR-1.4 Tap a chat → opens its Chat view with full history.
- FR-1.5 Swipe to delete a chat (with confirm).
- FR-1.6 Chats ended with "NOT interested" show a subtle "ended" badge.

### FR-2 Chat View — Compose
- FR-2.1 Single text input + Send button. Empty/whitespace input can't be sent.
- FR-2.2 Max message length: 200 chars.

### FR-3 Chat View — Display
- FR-3.1 On send, the latest message is shown full-screen-ish in the style of §7.1. Font auto-scales to fit; minimum ~40pt.
- FR-3.2 Below the message, 4 reply options (for the person now holding the phone):
  1. AI suggestion #1
  2. AI suggestion #2
  3. "Type your own answer" → opens the text input
  4. **"NOT interested"** — red button
- FR-3.3 Tapping option 1 or 2 sends it as the reply (same display flow, sides swap).
- FR-3.4 Options 1–2 show a loading shimmer while fetching; on error/timeout (5s) they are hidden with a small "retry" control. If the API returns no suggestions (empty array, see FR-5), options 1–2 are hidden without a retry control. Options 3–4 are always available.
- FR-3.5 "NOT interested" adds a final system message, marks the chat `ended`, and shows a friendly closing screen. The user may still continue later (reopens the chat).
- FR-3.6 Previous messages are scrollable above/behind the current display, in a normal chat-bubble layout (`me` right, `them` left).

### FR-4 History & Continue
- FR-4.1 Opening an existing chat shows history like a standard chat app and the input to continue.
- FR-4.2 Data is persisted in Firestore and works offline (Firestore offline cache).

### FR-5 Suggestions API
- `POST /suggest`
- Request:
  ```json
  { "message": "string", "history": [{"side": "me|them", "text": "string"}] }
  ```
  `history` = up to the last 6 messages, optional.
- Response `200`:
  ```json
  { "suggestions": ["string", "string"] }
  ```
  or, when no reply can naturally be suggested:
  ```json
  { "suggestions": [] }
  ```
- Errors: `400` invalid input, `401` missing/wrong `X-App-Key`, `429` rate limited, `502` LLM failure. Body: `{ "error": "string" }`.
- Rules:
  - Suggest only when a reply is naturally suggestible. If a natural reply needs a personal fact that only the replier knows (e.g. "what's your name?", age, where they're from, job, phone number/social handle, relationship status), return an empty array: the other person must answer themselves.
  - Otherwise exactly 2 suggestions, each ≤ 80 chars, playful and flirtatious, never explicit, offensive or pressuring, never inventing personal facts about the replier.
  - Reply in the same language as `message`.
  - Use structured output (see 2.1) to guarantee the shape.
  - Low token budget (`max_tokens` ~100), temperature ~0.9.
  - Stateless; no storage of user text; no logging of message content. Responses may be cached in memory (LRU, bounded item count) under a hash of the request, never the text itself.
  - CORS not required (mobile only). Requires a shared `X-App-Key` header (secret `APP_KEY`).

## 6. Data Model (Firestore)
```
users/{uid}/chats/{chatId}
  title: string
  createdAt, updatedAt: timestamp
  status: "active" | "ended"
  lastMessage: string
users/{uid}/chats/{chatId}/messages/{messageId}
  text: string
  side: "me" | "them" | "system"
  source: "typed" | "suggestion" | "system"
  createdAt: timestamp
```
- Security rules: a user can read/write only under `users/{their uid}`.

## 7. Non-Functional
- NFR-1 Dark theme by default (club lighting); high contrast; large tap targets (≥ 56pt).
- NFR-2 Keep screen awake while in Chat view.
- NFR-3 Suggestions p95 latency < 3s. Latency is the top backend priority: no cold starts, minimal per-request overhead, fastest viable LLM provider.
- NFR-4 No sign-up flow; anonymous auth is silent on first launch.
- NFR-5 Portrait only.

### 7.1 Visual Style (Chat view)
Audience: mostly guys showing the screen to a girl they want to impress. The screen she sees must feel **flirty, glamorous, playful and eye-catching**: think stylish nightlife, never cheesy or explicit.
- **Palette**: deep black/plum background with animated gradient glows in hot pink, magenta, violet, plus gold/rose-gold accents.
- **Message text**: large, bold, rounded display font (e.g. Google Fonts *Baloo 2* / *Fredoka*) with a soft neon glow. Must stay readable at arm's length under strobe lights.
- **Motion**: message pops in with a springy bounce and a burst of sparkles/hearts; subtle floating particles in the background; light haptic on send/tap.
- **Reply options**: glossy glass-style pill buttons with gradient borders; AI suggestions get a small ✨ marker. "Type your own answer" is outlined; "NOT interested" is solid red, but its wording and closing screen stay friendly and graceful.
- **Feel**: confident, fun, a little cheeky. Animations stay short (< 600ms) and never block input.
- Chat List can be calmer but uses the same palette and font.

## 8. Backend Delivery (implementor agent)
The backend agent has full access to the Cloudflare CLI (`wrangler`) and owns implementation, deployment and verification end to end.

1. Implement the Worker and unit tests (mock the LLM) under `nightclubchat.backend/`.
2. Provide a deploy script (e.g. `deploy.sh`) that deploys and sets the `LLM_*` vars; it must never contain secret values.
3. Run locally with `npx wrangler dev` and pass the tests (`npm test`, Vitest with the Workers runtime).
4. Deploy with `./deploy.sh` (`wrangler deploy`) and record the Worker URL in `nightclubchat.backend/README.md`.
5. Secrets:
   - `APP_KEY`: the agent generates a random value itself, sets it with `wrangler secret put APP_KEY` (piped, never echoed), keeps it only in a gitignored `.dev.vars`, and tells the user where it is.
   - LLM provider keys (`OPENAI_API_KEY`, `GROQ_API_KEY`, `CEREBRAS_API_KEY`): the agent **must not** ask for them in chat or write them to any file, log or command line. It gives the user the exact command to run in **their own terminal** (e.g. `cd nightclubchat.backend && npx wrangler secret put OPENAI_API_KEY`, input is hidden), then waits until the user confirms.
6. Run smoke tests against the **deployed** URL: valid request → `200` with 2 suggestions; personal question (e.g. "What's your name?") → `200` with `[]`; no `X-App-Key` → `401`; empty message → `400`. Check that latency meets NFR-3.
7. Report back with the URL, test results and any remaining issues. The task is done only when the deployed smoke tests pass.

## 9. Out of Scope (v1)
Accounts/sign-in, multi-device sync between two phones, push notifications, media/voice messages, i18n of the UI (UI is English; messages may be any language).

## 10. Open Questions
- App icon and branding assets.
