# Android TV Helper

Small helper APK for Nirab's Skyworth SWTV-21AE Android TV. It lets Buffy (cloud) send shell commands to the TV over a reverse SSH tunnel.

## What it does

- One screen with a big START/STOP button (works with the TV remote).
- START runs a foreground service that:
  - serves `GET/POST http://127.0.0.1:8787/run?cmd=...` with header `X-Token: <token>`, runs the command with `sh -c` as the app user (no root), returns stdout+stderr as plain text, timeout 20 s.
  - opens a reverse SSH tunnel with JSch to `mobile@a.pinggy.io:443`, remote forward `-R0:127.0.0.1:8787`.
  - reads the public `https://...pinggy...` URL from the Pinggy output.
  - POSTs `{"url":"...","token":"..."}` to `https://ntfy.sh/buffy_ntv_nirabkc77` with title `tv tunnel` on every new tunnel URL.
  - reconnects on drop, holds WiFi and a wake lock, and restarts on boot if it was enabled.
- Token: 32-char random hex string, generated once, stored in SharedPreferences.

## Build and release

The GitHub Actions workflow `.github/workflows/android-tv-helper.yml` builds the release APK and uploads it as `tv-helper.apk` to the release tag `tv-helper-v1`.

The signing keystore `tv-helper.p12` is a throwaway self-signed key checked in for sideloading (password `tvhelper`, alias `tvhelper`). It is not for Play Store use.

## Install on the TV

1. Download `tv-helper.apk` from https://github.com/9hpcj25ckb-hash/freebuff-lite/releases/download/tv-helper-v1/tv-helper.apk
2. Copy it to the TV (USB drive or `adb install` if ADB is enabled) and install it. Allow install from unknown sources.
3. Open **TV Helper** and press **START**. Allow the notification permission if asked.
4. Keep the TV awake while it is used. The tunnel expires after about 60 minutes (Pinggy free limit) and the app reconnects with a new URL, which is published to ntfy again.

## API

```
GET http://<public-url>/run?cmd=<url-encoded command>
X-Token: <token>
```

or POST with `cmd=<url-encoded command>` in the body, or the raw command as the body.
