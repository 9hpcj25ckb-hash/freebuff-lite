# Freebuff Lite

Freebuff Lite is a small, free and open-source iOS app for Freebuff. It has
two targets in one repository:

| Target | What it is | Release asset |
| --- | --- | --- |
| `FreebuffLite` | Web wrapper: shows freebuff.com/cloud in a WKWebView | `latest` → `freebuff-lite-unsigned.ipa` |
| `FreebuffLiteNative` | Native SwiftUI client: talks to freebuff.com's workspace cloud API directly | `native-v3` → `freebuff-lite-native-unsigned.ipa` |
| `BuffyAsk` tweak | Rootless SpringBoard tweak: shows a native alert for Buffy ntfy prompts (Dopamine / ElleKit) | `buffy-ask-tweak-v1` → `com.nirab.buffyasktweak_0.0.1_iphoneos-arm64.deb` |
| `BuffyBlob` tweak | Rootless SpringBoard tweak: long-press the status bar for a blob with Buffy chat, app shortcuts and quick actions | `buffy-blob-v1` → `com.nirab.buffyblobtweak_0.1.0_iphoneos-arm64.deb` |

The two apps are unsigned arm64 IPAs with a minimum of iOS 17.0, made for
TrollStore Lite. No Apple developer account is needed.

## Buffy Ask tweak (BuffyAsk)

A small rootless Theos tweak injected into `com.apple.springboard` (bundle id
`com.nirab.buffyasktweak`). It is for rootless jailbreaks (Dopamine, ElleKit,
`/var/jb`). Topics and the ntfy server are constants at the top of
`BuffyAskTweak/BuffyAsk.xm`.

- On load it does one `poll=1&since=12h` lookup on the ask topic
  (`buffy_ask_nirabkc77`). It shows only the newest prompt in that window,
  then keeps one ntfy JSON stream open with `since=<last ntfy message id>`.
- Each new message is parsed as JSON
  `{ "id", "title", "body", "options", "sound" }`. Up to 4 options are shown
  as a native `UIAlertController` alert (title, body, Cancel) in a high-level
  window (`UIWindowLevelAlert + 100`), so it sits above the open app.
- Tapping an option POSTs `choice: <1-based index>: <label>` with the ntfy
  title `buffy popup answer` to `buffy_btw_nirabkc77`, then closes the alert.
  Cancel posts nothing. A sound and vibrate play when `sound` is true (the
  default; set `"sound": false` to turn it off).
- The last ntfy message id and the last 50 shown prompt ids are stored in the
  `com.nirab.buffyasktweak` defaults suite, so old or repeated prompts are not
  shown twice. Logs go to `os_log` subsystem `com.nirab.buffyasktweak`.
- Install on the iPad: `dpkg -i com.nirab.buffyasktweak_0.0.1_iphoneos-arm64.deb`
  (as root via SSH), then `killall -9 SpringBoard`.

## Buffy Blob tweak (BuffyBlob)

A separate rootless Theos tweak injected into `com.apple.springboard` (bundle
id `com.nirab.buffyblobtweak`). It does not hook or change BuffyAsk. Long-press
for 0.5 s in the top-center hot zone (the middle of the status bar) to open a
dark rounded blob that springs out from the top center. The blob sits in its
own window at `UIWindowLevelAlert + windowLevelExtra` (above all apps, the
status bar and other status bar tweaks). While closed the window covers only
the hot zone, so taps, swipes and notification banners elsewhere work as
before. Tap outside or swipe up to close. No images, no blur, no shadows; only
transform and alpha animations.

Quick actions (all reversible):
- `Dim 25%` sets screen brightness to `brightnessLevel` and remembers the old
  value; the button then reads `Restore` and puts the old value back.
- `Do Not Disturb` toggles DND through the private DoNotDisturb services
  (`DNDModeSelectionService` / `DNDModeAssertionService`, client
  `com.apple.donotdisturb.control-center.module`), like the Control Center
  button. The button shows `DND on` while DND is active.
- `Mute` sets the media volume (`Audio/Video`) to 0 and remembers the old
  value with `AVSystemController`; the button then reads `Unmute` and puts it
  back.

Buffy chat:
- Type in the message field (or set `"chatInputStyle": "alert"` to use a
  system alert with a text field instead) and tap Send or the keyboard Send
  key.
- Send POSTs the text as a plain message to the send topic with the ntfy
  title `sendTitle` (`buffy blob chat`). The status line shows `Sent ✓` for
  2 s, then `Waiting for Buffy...`.
- The blob holds one ntfy JSON stream open on the reply topic (in the
  background, non-blocking) for up to 180 s. A new reply replaces the reply
  text in the blob. Each time the blob opens it does one quick `poll=1`
  lookup so replies that arrived while it was closed show up too. The last
  reply id and text are kept in the `com.nirab.buffyblobtweak` defaults suite.

Config: `/var/mobile/Library/Preferences/com.nirab.buffyblobtweak.json`.
The tweak writes a default copy on first load. Edit it over SSH with
`nano /var/mobile/Library/Preferences/com.nirab.buffyblobtweak.json`.
`BuffyBlobTweak/config.example.json` is the same default.

| Field | Default | Meaning |
| --- | --- | --- |
| `ntfyServer` | `https://ntfy.sh` | ntfy server base URL |
| `sendTopic` | `buffy_btw_nirabkc77` | topic for messages typed in the blob |
| `replyTopic` | `buffy_blob_reply_nirabkc77` | topic the blob listens on for a reply |
| `sendTitle` | `buffy blob chat` | ntfy `Title` header for sent messages (ASCII only) |
| `hotZone.width` | `132` | hot zone width in points |
| `hotZone.height` | `30` | hot zone height in points |
| `hotZone.top` | `0` | hot zone distance from the top edge in points |
| `hotZone.centerXOffset` | `0` | shifts the hot zone from screen center (negative = left, positive = right) |
| `windowLevelExtra` | `100` | added to `UIWindowLevelAlert` (2000) for the blob window |
| `chatInputStyle` | `inline` | `inline` text field inside the blob, or `alert` for a system alert with a text field |
| `brightnessLevel` | `0.25` | brightness used by the Dim button (0.05 to 1.0) |
| `apps` | Safari, Notes, Settings, Files, Photos | 1 to 5 shortcuts; each entry is a bundle id string, a display name string, or `{"bundleID": "...", "name": "..."}` |

Notes:
- `apps`, topics, `sendTitle`, `chatInputStyle` and `brightnessLevel` are
  re-read every time the blob opens. `hotZone` and `windowLevelExtra` are
  applied when the tweak loads, so respring after changing them.
- Keep the hot zone small so MacStatusBar&Dock keeps its status bar items and
  dock. The defaults cover only a 132 x 30 pt patch in the horizontal center.
  If the long press does not open the blob (another status bar tweak sits
  above it), raise `windowLevelExtra` (for example to 5000) and respring.
- Display-name entries are matched against installed app names through
  `LSApplicationWorkspace`. Bundle ids open directly through
  `LSApplicationWorkspace openApplicationWithBundleID:` with a SpringBoard
  `launchApplicationWithIdentifier:` fallback.
- Install: `dpkg -i com.nirab.buffyblobtweak_0.1.0_iphoneos-arm64.deb`, then
  `killall -9 SpringBoard`. Logs: `log show --last 2m --predicate
  'subsystem == "com.nirab.buffyblobtweak"'`.
- Test a reply from a computer: `curl -X POST https://ntfy.sh/buffy_blob_reply_nirabkc77 -H 'Title: buffy blob reply' -d 'Hello from Buffy'`.

## Native app (FreebuffLiteNative)

Bundle id: `com.nirab.freebuffnative`. SwiftUI UI; the workspace API is called
with URLSession. A WKWebView is used only for the sign-in page.

What it does:

- **Sign in at freebuff.com.** The primary sign-in opens
  `https://freebuff.com/login` in an in-app WKWebView (Safari-like user agent,
  popups kept in the same web view). After sign-in, the freebuff.com session
  cookies (`__Secure-next-auth.session-token` etc.) are copied into the shared
  HTTP cookie store and saved in the Keychain (`CookieStore`), so URLSession
  sends the same session as the web app. Workspace auth is confirmed with
  `GET /api/workspace/auth`. An optional browser-code sign-in (the Freebuff CLI
  flow: `POST /api/auth/cli/code`, `GET /api/auth/cli/status`) is kept as a
  fallback; that token is sent as `Authorization: Bearer` only when no web
  session cookie is stored.
- **Cloud chats are fully editable.** Saved Freebuff Cloud chats are listed in
  the Code and Chat sections (pinned first, archived and side chats left out;
  project mode `chat` → Chat, other projects and device-execution chats →
  Code). Opening a chat loads its runs and events from
  `/api/workspace/cloud/history/...` and shows the transcript (text, reasoning,
  tool names). Follow-ups send through the same path as the web app:
  `POST /api/workspace/cloud/sends` (base64 envelope, `x-freebuff-cloud-questions: 1`,
  `x-freebuff-body-encoding: base64`), then the reply streams from
  `GET /api/workspace/cloud/runs/{runId}/stream?after=<id>`
  (`Accept: text/event-stream`) with fallback polling
  `GET /api/workspace/cloud/runs/{runId}?after=<id>`. Stop calls
  `POST /api/workspace/cloud/runs/{runId}/cancel`. Active runs are re-attached
  when a chat is opened.
- **Real Buffy.** `GET /api/workspace/cloud/buffy?tz=<tz>` gives the real Buffy
  thread id (`chatId`, onboarding). The thread loads through the same history,
  send, stream and cancel endpoints (workspace id = Buffy chat id). If
  onboarding is at the `greeting` stage and the thread has no runs yet,
  `POST /api/workspace/cloud/buffy/greet?tz=<tz>` seeds the greeting run, the
  same as the web app. The separate local "Hey, I'm Buffy" chat from v2 is
  removed; the mascot panel is only the empty state before the greeting
  arrives.
- **Live model picker.** `GET /api/workspace/models` is fetched with the
  session. Only rows with `access == "open"` and an `opensAt` that has already
  passed are offered (locked and coming-soon models are hidden); they are
  sorted by `sortOrder`. `handle` is the wire model and `key` is the picker /
  admission key (`catalog` is true for `m-` + 10 hex keys). The list is cached
  in `Application Support/FreebuffLiteNative/models.json`; built-in models are
  shown only if the list cannot be fetched and nothing is cached.
- **Settings.** A gear in the sidebar header opens Settings:
  - **General** — account from `/api/workspace/auth`, default model picker,
    refresh account / model list, app version, sign out.
  - **Appearance** — System / Light / Dark theme for the whole app.
  - **Notifications** — local "Reply alerts" (a notification when a reply
    finishes in the background). Desktop-only notification settings are not
    shown.
  - **Storage** — cached chat count, cache size, clear cached chats, clear
    model cache.
  - **Buffy** — thread status, thread id, onboarding stage, refresh, open chat.
  - **Usage** — `GET /api/web/freebuff-session` (daily Freebucks meter in
    hours, 1 hour = 5 Freebucks; balance; session status / model / end time;
    plan and tier windows) and `GET /api/web/usage-summary` (streaks, active
    days, recent messages / tokens, lifetime days / tokens).
- Chat view with bubbles, Markdown (headings, bold, italic, inline and fenced
  code with copy, lists, quotes, links), reasoning panel, tool note, copy
  button, Stop, and error display with Try again. One reply streams at a time.
- Cloud chat list and opened transcripts are cached on the device
  (`Application Support/FreebuffLiteNative/cloud-chats.json`); old v2 local
  chats (`chats.json`) are deleted on launch.

### Endpoints used by the native app

All requests go to `https://freebuff.com` and carry the freebuff.com session
cookies (`credentials` equivalent: shared `HTTPCookieStorage`) and
`x-fb-timezone`. History requests add `x-freebuff-device-chats: 1` when the
bearer fallback is used.

| Purpose | Endpoint |
| --- | --- |
| Workspace auth / account | `GET /api/workspace/auth` |
| Model catalog | `GET /api/workspace/models` |
| Cloud projects | `GET /api/workspace/cloud/history/projects?limit=50` |
| Cloud chats | `GET /api/workspace/cloud/history/chats?limit=50` |
| One cloud chat | `GET /api/workspace/cloud/history/chats/{id}` |
| Cloud runs | `GET /api/workspace/cloud/history/chats/{id}/runs?limit=50` |
| Cloud run events | `GET /api/workspace/cloud/history/runs/{runId}/events?limit=500` |
| Chat attachment (instance / session / project) | `GET /api/workspace/cloud/history/chats/{id}/attachment` |
| Send message | `POST /api/workspace/cloud/sends` |
| Stream run | `GET /api/workspace/cloud/runs/{runId}/stream?after=<id>` |
| Poll run (fallback) | `GET /api/workspace/cloud/runs/{runId}?after=<id>` |
| Cancel run | `POST /api/workspace/cloud/runs/{runId}/cancel` |
| Buffy thread | `GET /api/workspace/cloud/buffy?tz=<tz>` |
| Buffy greeting run | `POST /api/workspace/cloud/buffy/greet?tz=<tz>` |
| Free session / Freebucks / plan | `GET /api/web/freebuff-session` |
| Usage summary | `GET /api/web/usage-summary` |
| Browser-code login (fallback) | `POST /api/auth/cli/code`, `GET /api/auth/cli/status` |
| Check fallback token | `GET https://www.codebuff.com/api/v1/me?fields=id,email,name` |

### Coverage and limits

- Covered: in-app freebuff.com sign-in; list cloud chats; open chats with full
  history; send follow-ups and stream replies; Stop; re-attach to an active
  run; real Buffy thread with history and greeting; live model list with only
  open models; Settings (General, Appearance, Notifications, Storage, Buffy,
  Usage); sign out; local reply alerts.
- Workspace endpoints are cookie-authed on freebuff.com. Whether they also
  accept the CLI browser-code bearer token is unverified; the app checks that
  after browser-code sign-in and asks you to use the freebuff.com sign-in if
  the workspace refuses it.
- No attachments or voice input. Desktop-only web preferences (wallpaper,
  web notification toggles, wallet top-up, account linking, devices) are not
  in this app; those controls are hidden rather than shown as dead buttons.
- The web app can run tools in the cloud (the transcript shows tool names as a
  short note); local/device execution and project file editing are not built
  into this client.
- Unofficial client. Not affiliated with Freebuff.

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
  publishes it to release `native-v3` (`--latest=false`, so `latest` stays the
  web wrapper).

The `buffy-ask-tweak` job installs Theos and the iOS 16.5 SDK, builds the
rootless `BuffyAsk` tweak (`make package FINALPACKAGE=1
THEOS_PACKAGE_SCHEME=rootless`), and publishes the `.deb` to release
`buffy-ask-tweak-v1` (`--latest=false`).

The `buffy-blob-tweak` job does the same for `BuffyBlobTweak`, runs
`tools/test_blob_package.py` on the built `.deb` (control fields, file list,
SpringBoard-only filter, arm64 dylib, default settings, example config), and
publishes the `.deb` to release `buffy-blob-v1` (`--latest=false`). The app
jobs skip pushes of `buffy-*` tags so a tweak release holds only its `.deb`.

To build on a Mac: run `xcodegen generate`, then open
`FreebuffLite.xcodeproj` and use the `FreebuffLiteNative` scheme. For the
tweaks: `cd BuffyAskTweak && make package FINALPACKAGE=1
THEOS_PACKAGE_SCHEME=rootless` (or `cd BuffyBlobTweak` for BuffyBlob) with
Theos installed.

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
