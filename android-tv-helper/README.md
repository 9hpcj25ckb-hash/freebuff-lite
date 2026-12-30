# Android TV Helper (v2)

Small helper APK for Nirab's Skyworth SWTV-21AE Android TV (Android 11, 1280x720). It lets Buffy (cloud) control and read the TV over a reverse SSH tunnel, using only normal Android APIs (no root, no shell tools).

## What it does

- One screen with a big START/STOP button and three one-time permission buttons: **Allow overlay**, **Enable accessibility**, **Allow screen capture**. The token and v2.0 are shown under the buttons.
- START runs a foreground service (START_STICKY) that:
  - serves HTTP on `127.0.0.1:8787` (all requests need header `X-Token: <token>`).
  - opens a reverse SSH tunnel with JSch to `mobile@a.pinggy.io:443`, remote forward `-R0:127.0.0.1:8787`.
  - reads the public `https://...pinggy...` URL and POSTs to `https://ntfy.sh/buffy_ntv_nirabkc77` with title `tv tunnel` and JSON body:
    `{"url":"...","token":"...","version":"2.0","overlay":true,"accessibility":true,"capture":true,"uptime":1234,"dim":0}`.
    It publishes again when a permission state changes while the tunnel is up.
  - reconnects on drop, holds WiFi and a wake lock, restarts on boot and after a package update if it was enabled, and restarts its service when the app is opened once after an update.
- Token: 32-char random hex string, generated once, stored in SharedPreferences (kept from v1).

## Endpoints

| Endpoint | What it does |
| --- | --- |
| `/run?cmd=...` | Shell command (`sh -c`, app uid), same as v1. POST body `cmd=...` or raw command. |
| `/notify?title=...&text=...&secs=...` | Big banner overlay over other apps. OK/Back closes it. Default 10 s. `/notify?clear=1` clears it. Needs overlay permission. |
| `/dim?level=N` | Black overlay, N = 0..100 (100 nearly black), 0 clears. Needs overlay permission. Cleared on boot. |
| `/key?k=home\|back\|up\|down\|left\|right\|ok\|playpause\|next\|prev\|volup\|voldown\|mute` | Remote keys. home/back/up/down/left/right/ok need accessibility; media/volume use AudioManager. |
| `/type?text=...` | Sets text on the focused editable field via accessibility. |
| `/screen` | Dumps visible text of all windows and the foreground package (accessibility). |
| `/apps` | Lists launchable apps as `package \| label`. |
| `/open?pkg=com.example` | Starts an app with `FLAG_ACTIVITY_NEW_TASK`. |
| `/open?settings=wifi\|picture\|display\|sound\|storage` | Opens the matching system settings screen, best effort. `/open?settings=list` shows what resolves. |
| `/vol?get=1` or `/vol?set=N` | Media volume via AudioManager. |
| `/shot` | PNG screenshot via MediaProjection (needs "Allow screen capture" once). |
| `/log` | Last 200 log lines. |
| `/remote?token=<token>` | Small self-contained web remote (dpad, OK, home, back, volume, media, dim slider, banner box, type box, screenshot, screen text). Works in iPad/phone browsers through the tunnel URL. |

Errors are returned as plain text starting with `ERROR: ...`.

## Build and release

The GitHub Actions workflow `.github/workflows/android-tv-helper.yml` builds the release APK and uploads `tv-helper-v2.apk` to the release tag `tv-helper-v2`.

The signing keystore `tv-helper.p12` is the same throwaway self-signed key as v1 (password `tvhelper`, alias `tvhelper`), so v2 installs over v1. It is not for Play Store use.

## Install on the TV (v2 over v1)

1. Download `tv-helper-v2.apk` from https://github.com/9hpcj25ckb-hash/freebuff-lite/releases/download/tv-helper-v2/tv-helper-v2.apk
2. Install it over v1 (allow install from unknown sources; settings and token are kept).
3. Open **TV Helper**.
4. Press **Allow overlay** and turn on **Display over other apps** for TV Helper.
5. Press **Enable accessibility**, choose **TV Helper remote** and turn it on.
6. Press **Allow screen capture** and accept the system dialog.
7. Press **START** if the service is not already running. The new URL and state go to ntfy.
8. For the web remote, open `https://<tunnel-url>/remote?token=<token>` on a phone/iPad (the page also asks for the token).

The Pinggy free tunnel expires after about 60 minutes; the app reconnects with a new URL and publishes it to ntfy again.

## Not included on purpose

Root, the real picture backlight (it belongs to a system-uid service), silent installs, anything needing a computer or adb, WiFi channel switching that needs system permissions.
