Unsigned arm64 IPA of Cloud VM, a minimal fullscreen wrapper for
https://cloud-vm.nirabkca.workers.dev/ on iPadOS 17.

- No browser UI: no address bar, no tabs.
- Inline video and autoplay work. Camera and microphone permissions are granted.
- Cookies and localStorage persist between launches.
- The fullscreen API works, including the webkit-prefixed element fullscreen.
- Safe areas, all iPad orientations and rotation are handled.
- A simple retry screen shows if the page fails to load.
- Light on RAM: native SwiftUI + WebKit only, small HTTP cache.

Download: https://github.com/9hpcj25ckb-hash/freebuff-lite/releases/download/cloud-vm-v1/cloud-vm-unsigned.ipa

Install on a jailbroken iPad (TrollStore Lite):
1. Open the download link on the iPad and download cloud-vm-unsigned.ipa.
2. Open the Files app and go to Downloads.
3. Tap the IPA file, then tap Share.
4. Choose TrollStore Lite.
5. Tap Install. The app appears on the Home Screen as Cloud VM.

The IPA is unsigned. TrollStore Lite signs it on install. No Apple developer
account is needed.
