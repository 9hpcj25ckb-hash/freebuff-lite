# Freebuff Lite

Freebuff Lite is a small, free and open-source iOS app for Freebuff. It has
two targets in one repository:

| Target | What it is | Release asset |
| --- | --- | --- |
| `FreebuffLite` | Web wrapper: shows freebuff.com/cloud in a WKWebView | `latest` -> `freebuff-lite-unsigned.ipa` |
| `FreebuffLiteNative` | Native SwiftUI client (no WebView): talks to Freebuff's API directly | `native-v1` -> `freebuff-lite-native-unsigned.ipa` |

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
- Sidebar with Buffy, Code, and Chat sections and per-section chat lists.
  Chats are stored on the device (`Application Support/FreebuffLiteNative/chats.json`).
- Chat view with bubbles, model label, Markdown rendering (headings, bold,
  italic, inline code, fenced code blocks with copy, lists, quotes, links),
  a stop button, reasoning panel, and a look close to the official app.
- Real replies stream token by token over Freebuff's OpenAI-compatible
  endpoint with a free-mode session. There are no fake or mock replies.

Endpoints used (all from the public source at
[CodebuffAI/freebuff](https://github.com/CodebuffAI/freebuff), MIT):

| Purpose | Endpoint |
| --- | --- |
| Start browser login | `POST https://freebuff.com/api/auth/cli/code` |
| Poll login | `GET https://freebuff.com/api/auth/cli/status` |
| Check saved token | `GET https://www.codebuff.com/api/v1/me` |
| Read free session | `GET https://www.codebuff.com/api/v1/freebuff/session` |
| Admit free session | `POST https://www.codebuff.com/api/v1/freebuff/session/admission` (`x-freebuff-model`, `x-freebuff-wallet-spend-limit: session`) |
| Stream reply | `POST https://www.codebuff.com/api/v1/chat/completions` (SSE, `Authorization: Bearer <token>`) |

Request body for completions follows the SDK (`sdk/src/impl/llm.ts`,
`packages/llm-providers/src/openai-compatible/chat/*`): `model` (free model
id), `messages` (system prompt starting with the public Freebuff root opening
"You are Buffy, the coding agent behind Freebuff."), `provider:
{data_collection: "deny"}`, `codebuff_metadata: {run_id, client_id,
cost_mode: "free"}`, `stream: true`, `stream_options: {include_usage: true}`.
Free models offered: DeepSeek V4 Flash (default), MiMo 2.5, GLM 5.3 Flash and
GPT-6 Luna, from `FREE_MODE_AGENT_MODELS` in the public source.

### Coverage and limits

- Covered: sign in, list local chats in Buffy / Code / Chat sections, open a
  chat, send a message, stream a real reply with Markdown, stop a reply.
- The Buffy / Code / Chat sections all use the same completion endpoint; the
  section selects the system prompt. They are not Freebuff Cloud sessions.
- Freebuff Cloud chat sync (reading or writing the chats on your Freebuff
  account) and its live run stream are server-only code and are not in the
  public source, so the native app does not use them.
- No tools (web search, file edits, command runs), no attachments, no voice.
  The system prompt tells the model that it has no tools.
- Only free-mode models are offered. If Freebuff refuses a model or a free
  session, the app shows the server's error in the chat. You can pick another
  model and try again.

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
  publishes it to release `native-v1`.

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
