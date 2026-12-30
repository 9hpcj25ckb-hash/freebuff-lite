# Cloud VM

Cloud VM is a small iOS/iPadOS app that shows
[cloud-vm.nirabkca.workers.dev](https://cloud-vm.nirabkca.workers.dev/) in a
fullscreen WKWebView with no browser UI.

It is a native Swift/SwiftUI wrapper. It has no extra frameworks, no
analytics and no outside server. It is made for older iPads such as the
iPad 6 (A10, 2 GB RAM) on iPadOS 17.

Bundle id: `com.nirab.cloudvm`. App name: **Cloud VM**.

## Features

- Fullscreen single WKWebView at https://cloud-vm.nirabkca.workers.dev/
- No address bar, no tabs, no settings button
- Inline video and autoplay without a tap
- Camera and microphone permission requests are granted
- Cookies and localStorage persist between launches
- WebRTC works in the Hyperbeam stream
- The fullscreen API (including the webkit-prefixed element fullscreen) is enabled
- Every page navigation stays inside the app; `target=_blank` links open in
  the same web view
- Safe areas and all four iPad orientations are handled
- Scroll indicators are hidden
- The page stays loaded while switching apps; media is not paused by the app
- A simple retry screen shows if the page fails to load or the server returns
  a 5xx error
- If the web content process stops, the app loads the page again
- On a memory warning the app clears only memory caches, never cookies or
  localStorage
- Stock iPad Safari user agent
- Small shared HTTP cache: 8 MB memory, 64 MB disk

## Install (TrollStore Lite, no Mac, no signing)

Download: [cloud-vm-unsigned.ipa](https://github.com/9hpcj25ckb-hash/freebuff-lite/releases/download/cloud-vm-v1/cloud-vm-unsigned.ipa)

1. Open the download link on the iPad and download `cloud-vm-unsigned.ipa`.
2. Open the **Files** app and go to **Downloads**.
3. Tap the IPA file, then tap **Share**.
4. Choose **TrollStore Lite**.
5. Tap **Install**. The app appears on the Home Screen as **Cloud VM**.

The IPA is unsigned. TrollStore Lite signs it on install. No Apple developer
account is needed. It works on rootless jailbroken devices with TrollStore Lite
and on other devices that use TrollStore.

## Build

The build runs on GitHub Actions, on a macos-15-intel runner. XcodeGen comes
from its prebuilt universal release, so no Homebrew is needed. See
[.github/workflows/cloud-vm.yml](../.github/workflows/cloud-vm.yml).

- A push to the `cloud-vm` branch or a manual run builds the app.
- The workflow runs `xcodegen generate` in `CloudVM/`, then `xcodebuild` with
  `CODE_SIGNING_ALLOWED=NO`, checks the app bundle, packs the app into
  `cloud-vm-unsigned.ipa` with `zip -r -y`, and uploads the IPA to the
  `cloud-vm-v1` release.

To build the Xcode project on a Mac: run `python3 CloudVM/tools/make_icon.py`,
then `cd CloudVM && xcodegen generate`, then open `CloudVM.xcodeproj`.

## Requirements

- iOS / iPadOS 17.0 or newer
- arm64

## Disclaimer

Cloud VM is a personal wrapper for a private Cloud VM site. It is not
affiliated with Hyperbeam or any other service shown in the page.
