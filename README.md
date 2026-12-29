# Freebuff Lite

Freebuff Lite is a small, free and open-source iOS app for Freebuff. It has
two targets in one repository:

| Target | What it is | Release asset |
| --- | --- | --- |
| `FreebuffLite` | Web wrapper: shows freebuff.com/cloud in a WKWebView | `latest` → `freebuff-lite-unsigned.ipa` |
| `FreebuffLiteNative` | Native SwiftUI client: talks to freebuff.com's workspace cloud API directly | `native-v3` → `freebuff-lite-native-unsigned.ipa` |
| `BuffyAsk` tweak | Rootless SpringBoard tweak plus Settings bundle: two-way Buffy chat (popup with typed replies, compose screen, up to 50 image/video links, GitHub wake-up) and app hijack with an app picker and an above-dock menu (movable window on MacStatusBar&Dock, full screen otherwise) | `buffy-ask-tweak-v2.4` → `com.nirab.buffyasktweak_0.2.4_iphoneos-arm64.deb` |

The two apps are unsigned arm64 IPAs with a minimum of iOS 17.0, made for
TrollStore Lite. No Apple developer account is needed.

## Buffy Ask tweak (BuffyAsk)

A rootless Theos tweak injected into `com.apple.springboard` (package
`com.nirab.buffyasktweak`) plus a settings bundle (`BuffyAskPrefs.bundle`) in
the Settings app. It is for rootless jailbreaks (Dopamine, ElleKit, `/var/jb`).
Version 0.2.4 is a full two-way chat with Buffy plus app hijack: chosen apps
do not open; SpringBoard shows the BuffyAsk settings screen instead, in a
movable window when MacStatusBar&Dock windowing is on and full screen above the
dock otherwise.

### Popup (SpringBoard)

- On load the tweak does one `poll=1&since=12h` lookup on the prompt topic
  (`buffy_ask_nirabkc77` by default). It shows only the newest prompt in that
  window, then keeps one ntfy JSON stream open with `since=<last ntfy message id>`.
- Prompt JSON: `{ "id", "title", "body", "options", "sound", "input" }`.
  `options` is optional (up to 4 buttons). `"input": true` adds a
  "Type your own reply" text field to the alert; with no options it is a plain
  message from Buffy with just a reply box. When `input` is missing, the
  Settings switch "Show 'Type your own reply' box in popups" decides (on by default).
- Option buttons POST `choice: <1-based index>: <label>` with ntfy title
  `buffy popup answer` to `buffy_btw_nirabkc77` (same as v1). Cancel posts nothing.
- Typing a reply and tapping Send creates a GitHub issue in `pt-inbox`:
  body line 1 is `from: pt reply <prompt id>`, then the text. Title is
  `pt: <first 40 chars>`. No labels. If sending fails (no token, bad token,
  network), a small alert says why.
- The last ntfy message id and the last 50 shown prompt ids are stored in the
  `com.nirab.buffyasktweak` defaults suite. Logs: `os_log` subsystem
  `com.nirab.buffyasktweak`.

### Settings > BuffyAsk

- **Message Buffy**: type a message, pick up to 50 images or videos from
  Photos (one `PHPickerViewController` session, `selectionLimit = 50`), tap
  **Send to Buffy**. He can send any time. A new pick replaces the old list.
  The picker loads the exact picked items from Photos (the original PNG, JPEG
  or GIF as they are; HEIC and other photo formats are converted to JPEG).
  The screen shows the picked count ("3 items picked."), one row per item with
  its name and size and a **Remove** button, and **Send to Buffy** turns on as
  soon as there is text or at least one picked item. Send stays off while
  items are loading, and the page sits above the keyboard and its undo / redo /
  paste bar so Send is visible and tappable. The keyboard closes after a pick.
  Media is uploaded from the iPad:
  - Images: JPEG, PNG and GIF upload as they are. HEIC and other photo formats
    are converted to JPEG first.
  - Videos upload as they are (`.mov` / `.mp4`). The screen warns when a video
    is over 200 MB (only the 72h litterbox upload will be tried) or over 1 GB
    (not picked).
  - Host: `litterbox.catbox.moe` with 72h expiry (1 GB limit), falling back to
    `catbox.moe` permanent (200 MB limit) if litterbox fails. Both are free and
    need no account.
  - A spinner and status text show load, upload and GitHub progress
    ("Uploading item 2 of 5: ..."). Items upload one at a time in list order.
    An item that fails to load or upload does not stop the rest: the other
    items still upload and the issue is still sent. The issue body is first
    line `from: pt compose`, then the message text, then one `media: <url>`
    line per uploaded file, then one `media failed: <name>: <reason>` line per
    failed item. If the GitHub call fails, uploaded links are kept and Send
    retries the issue without uploading them again. The result shows the issue
    link, the media link count (or the single link) and the failed item count.
- **GitHub wake-up**: fine-grained token (secure field), owner
  (`9hpcj25ckb-hash`), repo (`pt-inbox`), and **Test connection**. The test
  calls `GET /repos/{owner}/{repo}` and `GET /repos/{owner}/{repo}/issues?per_page=1`
  and reports the result on screen.
- **Popups**: ntfy prompt topic and the "type your own reply" switch.
- **App hijack**: master switch (**Turn on app hijack**), a search field and an
  **Apps** list of every installed app (App Store and system) from Launch
  Services (`LSApplicationWorkspace -allInstalledApplications`), sorted by
  name, with icon, display name, bundle id and a switch on each row. System
  apps tagged `hidden` and non-app bundle types are skipped. SpringBoard and
  Settings show as **Protected** and have no switch.
- **Save settings** stores everything in `NSUserDefaults` suite
  `com.nirab.buffyasktweak` (`/var/mobile/Library/Preferences/com.nirab.buffyasktweak.plist`).
  The tweak reads the token, owner, repo and switch for every popup right away,
  and picks up a new prompt topic within 20 seconds. No respring is needed.
  App hijack switches save at once when tapped (keys `hijackEnabled` and
  `hijackedBundleIDs`).

### App hijack

- Turn on **Turn on app hijack**, then turn on the switch next to an app.
  Keys: `hijackEnabled` (BOOL) and `hijackedBundleIDs` (array of bundle ids)
  in the `com.nirab.buffyasktweak` suite. Changes take effect at once; no
  respring is needed.
- When a chosen app is opened, the SpringBoard tweak hooks the launch paths
  (`SBUIController -activateApplication:fromIcon:location:activationSettings:actions:`,
  `SBApplication -icon:launchFromLocation:context:`,
  `SBApplication -launchFromIcon:location:context:`,
  `SpringBoard -launchApplicationWithIdentifier:suspended:` and
  `SBMainWorkspace -_handleOpenApplicationRequest:options:activationSettings:origin:withResult:`),
  cancels the launch and shows the real BuffyAsk settings screen (the
  principal class of `BuffyAskPrefs.bundle`, `BuffyAskPrefsListController`, the
  same controller as Settings > BuffyAsk) in its own window. It does not open
  the Settings app. Home screen icons, dock icons, links and other tweaks'
  opens use the same decision; an open request refused at `SBMainWorkspace` is
  answered with a failure, so nothing is left pending to launch later.
- v2.4 launch fix: the tweak never launches an app itself. The menu opens in
  the scene of the window that was key before the tap (the foreground app's
  window or the home screen window), and closing the menu makes that same
  window key again, so the app that was in front stays in front. Opening the
  menu or closing it launches no app (no FaceTime or other app); the tapped
  app stays closed.
- Windowing (MacStatusBar&Dock): when `MacStatusBarCore` is loaded in
  SpringBoard, answers its Window API V1 call `MSBDKeyPilotHomeEnvironmentV1`
  (1 Home Screen, 2 App Switcher, 3 an app) and the MacStatusBar&Dock
  preference `windowEngine` (suite `com.besiktasliseba.macstatusbar`) is
  `aerial`, `milkyway`, `zetsu` or `stagemanager`, the menu and its compose
  page open as a movable window: 65 % of the screen (for example 702x527 on a
  1080x810 screen), centred, rounded corners, a 44 pt title bar with the title
  "BuffyAsk", a red close button and drag by the title bar (at least 80 pt of
  the title bar stays on screen). MacStatusBar&Dock is only read, never loaded
  or changed by this tweak.
- Window level: the menu window is at `UIWindowLevelAlert + 1` (2001) in both
  forms, above the iPad dock, the status bar and alerts, so the dock cannot
  show over the menu or take its taps. Without windowing the full-screen
  fallback is the v2.3 menu: foreground scene, opaque, covers the screen
  including the dock area, takes all touches, **Done** in the navigation bar.
  With windowing the red title-bar button closes it.
- Closing the menu restores the key window that had it before (the foreground
  app's window, else the home screen window). The feature can also be turned
  off inside the menu.
- Safety: `com.apple.springboard` and `com.apple.Preferences` (Settings) are
  never hijacked, even if they appear in the defaults list. Only the main
  thread presents the menu. Every hook is wrapped in `@try/@catch`. If
  `Preferences.framework` or `BuffyAskPrefs.bundle` cannot be loaded or the
  menu cannot be shown, the launch is not cancelled and the app opens
  normally.
- The hijack rules (including the windowing engine check, window frame and drag
  clamp) are plain C in `BuffyAskTweak/shared/BuffyAskHijackCore.h` so they run
  in the CI test `tools/test_hijack_logic.c` without a device.

### GitHub route

Every typed popup reply and every compose message is a
`POST https://api.github.com/repos/9hpcj25ckb-hash/pt-inbox/issues` with the
token from Settings. A GitHub alert on new issues in `pt-inbox` wakes Buffy.
Issue body format:

```
from: pt compose        (or: from: pt reply <prompt id>)

<message text>

media: https://litter.catbox.moe/xxxxxx.jpg
media: https://litter.catbox.moe/yyyyyy.png
media failed: IMG_2024.heic: Upload failed. litterbox: HTTP 500. catbox: HTTP 500.
```

Token: create a fine-grained personal access token (GitHub → Settings →
Developer settings → Fine-grained tokens) with Repository access to
`9hpcj25ckb-hash/pt-inbox` and permission **Issues: Read and write** (Metadata:
Read is added automatically). Paste it in Settings > BuffyAsk, tap **Test
connection**, then **Save settings**.

### Files and install

- `BuffyAskTweak/BuffyAsk.xm` (SpringBoard tweak, includes `BuffyAskListener.inc` and `BuffyAskHijack.inc`, plus the icon and launch hijack hooks)
- `BuffyAskTweak/BuffyAskOpenGuard.xm` (second hook file: `SBMainWorkspace` open-request guard for hijacked apps)
- `BuffyAskTweak/BuffyAskHijack.inc` (hijack menu presenter: loads `Preferences.framework` and `BuffyAskPrefs.bundle` on demand; movable window with title bar when MacStatusBar&Dock windowing is active, full-screen fallback above the dock, key window restore, open-request refusal)
- `BuffyAskTweak/shared/BuffyAskHijackCore.h` (hijack and app-list filter rules, hijack window level, windowing engine check, windowed frame and drag clamp, plain C)
- `BuffyAskTweak/shared/BuffyAskMediaCore.h` (compose media rules: image type, file name, upload name, Send button state, 50-item limit, picked count text, failure lines, plain C)
- `BuffyAskTweak/prefs/BuffyAskPrefs.m` (includes `BuffyAskPrefsPart1.inc`, `BuffyAskPrefsPart2.inc`, `BuffyAskPrefsPart3.inc`), `BuffyAskNet.h/.m` (settings bundle: compose, GitHub, popups, app hijack and app picker)
- `BuffyAskTweak/prefs/Resources/Info.plist`, `icon.png`, `icon@2x.png`, `icon@3x.png`
- `BuffyAskTweak/layout/Library/PreferenceLoader/Preferences/BuffyAsk.plist`
- `tools/test_ask_package.py` (deb checks, also run in CI)
- `tools/test_hijack_logic.c` (app hijack rule checks, compiled and run in CI)
- `tools/test_media_logic.c` (compose media rule checks, compiled and run in CI)

The deb depends on `preferenceloader` (PreferenceLoader). The PreferenceLoader
entry sets `isController = true`, `detail = BuffyAskPrefsListController` and
`icon = icon.png`; without `isController`, PreferenceLoader does not load the
bundle as a controller screen, so no working BuffyAsk row appears in Settings.
The bundle `Info.plist` has `NSPrincipalClass = BuffyAskPrefsListController`
and carries the three icon files.

Install on the iPad: `dpkg -i com.nirab.buffyasktweak_0.2.4_iphoneos-arm64.deb`
(as root via SSH), then `killall -9 SpringBoard`. The deb installs the tweak
under `/var/jb/Library/MobileSubstrate/DynamicLibraries/` (filter:
`com.apple.springboard` only), the settings bundle under
`/var/jb/Library/PreferenceBundles/BuffyAskPrefs.bundle/` and the settings entry
under `/var/jb/Library/PreferenceLoader/Preferences/BuffyAsk.plist`.
Open Settings and scroll down the Settings list to **BuffyAsk**.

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

The `buffy-ask-tweak` job runs on `macos-15-intel` with GNU make and xz from
Homebrew, a prebuilt Procursus `ldid` and Theos with the iOS 16.5 SDK. It
builds the rootless `BuffyAsk` tweak and its settings bundle (`make package
FINALPACKAGE=1 THEOS_PACKAGE_SCHEME=rootless`) and uploads the `.deb` as an
artifact. The `buffy-ask-test` job runs on `ubuntu-latest`, downloads the
artifact, compiles and runs `tools/test_hijack_logic.c` (hijack rules, app
picker filter, hijack window level, windowing engine check, windowed frame and
drag clamp) and `tools/test_media_logic.c` (image type, file name, upload name,
Send button state, 50-item limit, picked count text, failure lines and
should-send rule), runs `tools/test_ask_package.py` on the `.deb` (control
fields, file list, SpringBoard-only filter, arm64 binaries, preference bundle
plists, the PreferenceLoader entry keys (`isController`, `icon`), bundle icons,
embedded endpoints, hook selectors, app picker strings, photo picker selectors,
the window level symbol, the v2.4 open-request hook, MacStatusBar&Dock windowing
names and multi-image strings), and publishes the `.deb` to release
`buffy-ask-tweak-v2.4` (`--latest=false`).
The app jobs skip pushes of `buffy-*` tags so a tweak release holds only its
`.deb`.

To build on a Mac: run `xcodegen generate`, then open
`FreebuffLite.xcodeproj` and use the `FreebuffLiteNative` scheme. For the
tweak: `cd BuffyAskTweak && make package FINALPACKAGE=1
THEOS_PACKAGE_SCHEME=rootless` with Theos installed.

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
