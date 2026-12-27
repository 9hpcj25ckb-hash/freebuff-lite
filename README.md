# Freebuff Lite

Freebuff Lite is a small, free and open-source iOS app for Freebuff. It has
two targets in one repository:

| Target | What it is | Release asset |
| --- | --- | --- |
| `FreebuffLite` | Web wrapper: shows freebuff.com/cloud in a WKWebView | `latest` → `freebuff-lite-unsigned.ipa` |
| `FreebuffLiteNative` | Native SwiftUI client (no WebView): talks to Freebuff's API directly | `native-v2` → `freebuff-lite-native-unsigned.ipa` |

Both are unsigned arm64 IPAs with a minimum of iOS 17.0, made for TrollStore
Lite. No Apple developer account is needed.

## Native app (FreebuffLiteNative)

Bundle id: `com.nirab.freebuffnative`. Built with SwiftUI only, no WebView.

What it does:

- Signs in with the same browser login as the Freebuff CLI: the app asks
  `POST https://freebuff.com/api/auth/cli/code` for a login code, opens the
  returned `loginUrl` in Safari (inside the app, `SFSafariViewController`), and
  polls `GET https://freebuff.com/api/auth/cli/status` until the browser
  login is approved. The bearer token is kept in the device Keychain.
- Sidebar with Buffy, Code, and Chat sections. It shows the saved Freebuff
  Cloud chats from your account (real titles, projects, times; pinned first;
  archived and side chats are left out) together with chats stored on this
  device. Cloud chats are classified like the official app: no project →
  Chat, project mode `chat` → Chat, other projects and device-execution chats
  → Code.
- A saved Cloud chat opens read-only with its full message history: the chat,
  its runs, and each run's events are read from the Cloud history API and
  turned into user and assistant messages (text, reasoning, tool names used).
  The Cloud chat list and opened transcripts are cached on the device
  (`Application Support/FreebuffLiteNative/cloud-chats.json`).
- New chats in Buffy, Code, and Chat and their replies use the same free flow
  as the Freebuff CLI: a real agent run is created first
  (`POST /api/v1/agent-runs` with the base3 root for the model), a free
  session is admitted, then the reply streams token by token from
  `/api/v1/chat/completions` with the run id and session instance id. There
  are no fake or mock replies.
- Chat view with bubbles, model label, Markdown rendering (headings, bold,
  italic, inline code, fenced code blocks with copy, lists, quotes, links),
  a stop button, reasoning panel, and a look close to the official app.

Endpoints used (all from the public source at
[CodebuffAI/freebuff](https://github.com/CodebuffAI/freebuff), MIT):

| Purpose | Endpoint | Headers and notes |
| --- | --- | --- |
| Start browser login | `POST https://freebuff.com/api/auth/cli/code` | JSON body `{fingerprintId}` |
| Poll login | `GET https://freebuff.com/api/auth/cli/status` | query `fingerprintId`, `fingerprintHash`, `expiresAt` |
| Check saved token | `GET https://www.codebuff.com/api/v1/me?fields=id,email,name` | `Authorization: Bearer <token>` |
| Read free session | `GET https://www.codebuff.com/api/v1/freebuff/session` | `Authorization`, `x-freebuff-client-version: 0.2.39`, `x-freebuff-multi-session: 1`, `x-freebuff-purchase-continuity: 1`, `x-freebuff-instance-id: cli:<uuid>`, `x-freebuff-heartbeat: 1`, `x-freebuff-include-unused-rate-limits: 1` |
| Admit free session | `POST https://www.codebuff.com/api/v1/freebuff/session/admission` | above plus `x-freebuff-desktop-attempt-id: <uuid>`, `x-freebuff-model: <model id>`, `x-freebuff-wallet-spend-limit: session` |
| End free session | `DELETE https://www.codebuff.com/api/v1/freebuff/session/attempt` | `Authorization`, `x-freebuff-client-version`, multi-session and purchase-continuity flags, `x-freebuff-instance-id`, `x-freebuff-desktop-attempt-id` |
| Start a run | `POST https://www.codebuff.com/api/v1/agent-runs` | body `{action: "START", agentId, ancestorRunIds: []}` → `runId` |
| Finish a run | `POST https://www.codebuff.com/api/v1/agent-runs` | body `{action: "FINISH", runId, status, totalSteps, directCredits: 0, totalCredits: 0, steps: []}` |
| Stream reply | `POST https://www.codebuff.com/api/v1/chat/completions` | SSE; `Authorization`, `Accept: text/event-stream`, `x-freebuff-sse-gzip-recovery: 1`, `x-freebuff-client-version: 0.2.39` |
| Cloud projects | `GET https://www.codebuff.com/api/v1/cloud/history/projects?limit=50` | `Authorization`, `x-freebuff-device-chats: 1`; follows `nextCursor` |
| Cloud chat list | `GET https://www.codebuff.com/api/v1/cloud/history/chats?limit=50` | same headers; follows `nextCursor` |
| One Cloud chat | `GET https://www.codebuff.com/api/v1/cloud/history/chats/{id}` | same headers |
| Cloud runs | `GET https://www.codebuff.com/api/v1/cloud/history/chats/{id}/runs?limit=50` | same headers; follows `nextCursor` |
| Cloud run events | `GET https://www.codebuff.com/api/v1/cloud/history/runs/{runId}/events?limit=500` | same headers; follows `nextCursor` |

Request body for completions follows the CLI and SDK (`sdk/src/impl/llm.ts`,
`cli/src/hooks/use-send-message.ts`): `model` (free model id), `messages`
(system prompt starting with the public Freebuff root opening "You are Buffy,
the coding agent behind Freebuff."), `provider: {data_collection: "deny"}`,
`codebuff_metadata: {run_id, client_id, cost_mode: "free",
freebuff_instance_id: "cli:<uuid>", freebuff_multi_session: "1", surface:
"cli"}`, `stream: true`, `stream_options: {include_usage: true}`.

The free models and the agent run each one uses in fallback mode
(`FREEBUFF_CLI_BASE3_AGENT_ID_BY_MODEL`, `CLI_HARNESS = 'base3'`):

| Model id | Model | Agent id |
| --- | --- | --- |
| `deepseek/deepseek-v4-flash` | DeepSeek V4 Flash (default) | `base3-free-deepseek-flash` |
| `mimo/mimo-v2.5` | MiMo 2.5 | `base3-free-mimo` |
| `z-ai/glm-5.3-flash` | GLM 5.3 Flash | `base3-free-glm-5-3-flash` |
| `openai/gpt-6-luna` | GPT-6 Luna | `base3-free-luna-6` |

### Coverage and limits

- Covered: sign in; list saved Freebuff Cloud chats in the Buffy / Code / Chat
  sections; open a saved Cloud chat with its full transcript; refresh the
  Cloud list; start a new chat in Buffy, Code, or Chat; send a message; stream
  a real reply with Markdown; stop a reply.
- Saved Cloud chats are **read-only** in this app. The live Cloud send/stream
  endpoints that the official clients use are server-only code and are not in
  the public source, and the server refuses `/api/v1/cloud/*` calls that are
  not from a signed-in Cloud client. So this is the second option: Cloud
  history is loaded read-only, and new messages use the real free CLI flow
  (agent run + free session + completions) in chats stored on this device.
- The Buffy row opens a free chat with Buffy. The official Buffy cloud thread
  itself is not reachable from the public API, for the same reason.
- No tools (web search, file edits, command runs), no attachments, no voice.
  The system prompt tells the model that it has no tools. A Cloud transcript
  shows which tools the official client used as a short note.
- Only free-mode models are offered. If Freebuff refuses a model or a free
  session, the app shows the server's status, code, and message in the chat.
  You can pick another model and try again.

### Install (TrollStore Lite, no Mac, no signing)

1. Open the [Releases](../../releases) page on GitHub.
2. Download `freebuff-lite-native-unsigned.ipa` (native app) or
   `freebuff-lite-unsigned.ipa` (web wrapper).
3. Open the file in the **Files** app.
4. Tap **Share**, then choose **TrollStore Lite**.
5. Tap **Install**. The app appears as **Freebuff Lite**.

### Build

The build runs on GitHub Actions on a free macOS runner
([.github/workflows/ios.yml](.github/workflows/ios.yml)). A push to `main`
runs two jobs:

- `build` builds the `FreebuffLite` wrapper and publishes it to release
  `latest` (a tag push like `v1.0.0` publishes to that tag instead).
- `native` runs `xcodegen generate`, builds `FreebuffLiteNative` with
  `CODE_SIGNING_ALLOWED=NO`, packs `freebuff-lite-native-unsigned.ipa`, and
  publishes it to release `native-v2`.

To build on a Mac: run `xcodegen generate`, then open
`FreebuffLite.xcodeproj` and use the `FreebuffLiteNative` scheme.

## Web wrapper (FreebuffLite)

The original wrapper shows [freebuff.com/cloud](https://freebuff.com/cloud)
in a fullscreen WKWebView. It has no Flutter, no extra frameworks, no
analytics and no outside server.

- Fullscreen single WKWebView at https://freebuff.com/cloud
- Cookies and localStorage persist between launches, so login is kept
- Login works with email or GitHub OAuth. Google sign-in does not work in any
  WKWebView (Google blocks it with `disallowed_useragent`). Use email or GitHub.
- freebuff.com, github.com and google.com links stay in the app.
  Other web links open in Safari. `mailto:`, `tel:` and other schemes go to
  the system handler.
- `target=_blank` links and popups load in the same web view
- Swipe back navigation
- Thin loading bar and a retry view on failure
- Speed scripts for the renderer (no animations or blur, lazy images, media
  needs a user action, ad and tracker blocklist, memory-warning cache clear,
  reload on web content crash, media pauses in background, stock iPad Safari
  user agent)
- Small shared HTTP cache: 8 MB memory, 64 MB disk
- Settings button (gear) with an "Block ads and trackers" toggle, on by
  default

## Requirements

- iOS / iPadOS 17.0 or newer
- arm64

## Disclaimer

Freebuff Lite is unofficial and is not affiliated with, endorsed by, or
connected to Freebuff. All trademarks belong to their owners.

## License

MIT
