# Freebuff Lite

Freebuff Lite is a small, free and open-source iOS app that shows
[freebuff.com/cloud](https://freebuff.com/cloud) in a fullscreen WKWebView.

It is a native Swift/SwiftUI wrapper. It has no Flutter, no extra frameworks,
no analytics and no outside server. The binary is small, so it is light on RAM
and on the WebKit renderer. It is made for older iPads such as the iPad 6
(A10, 2 GB RAM) on iPadOS 17.

## Features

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
- Speed scripts for the renderer:
  - document start: CSS that removes animations, transitions, smooth scrolling,
    backdrop blur, box shadows and text shadows
  - document end: images get `loading="lazy"` and `decoding="async"`
  - media needs a user action to play
  - a WebKit content rule list blocks common ad and tracker domains
    (doubleclick.net, googlesyndication.com, google-analytics.com,
    googletagmanager.com, hotjar.com, mixpanel.com, segment.io, facebook.net)
  - on a memory warning the app clears only the memory cache and fetch cache,
    never cookies or localStorage
  - if the web content process stops, the app reloads the page
  - media pauses when the app goes to the background
  - a stock iPad Safari user agent string
- Small shared HTTP cache: 8 MB memory, 64 MB disk
- Settings button (gear) with an "Block ads and trackers" toggle, on by
  default. Turn it off if the site needs ad scripts.

## Install (TrollStore Lite, no Mac, no signing)

1. Open the [Releases](../../releases) page on GitHub.
2. Download `freebuff-lite-unsigned.ipa`.
3. Open the file in the **Files** app.
4. Tap **Share**, then choose **TrollStore Lite**.
5. Tap **Install**. The app appears as **Freebuff Lite**.

The IPA is unsigned. TrollStore Lite signs it on install. No Apple developer
account is needed. It works on rootless jailbroken devices with TrollStore Lite
and on other devices that use TrollStore.

## Build

The build runs only on GitHub Actions, on a free macOS runner.
See [.github/workflows/ios.yml](.github/workflows/ios.yml).

- A push to `main` or a manual run publishes the IPA to the `latest` release.
- A push of a tag like `v1.0.0` publishes the IPA to that tag's release.
- The workflow runs `xcodegen generate`, then `xcodebuild` with
  `CODE_SIGNING_ALLOWED=NO`, then packs the app into
  `freebuff-lite-unsigned.ipa` with `zip -r -y`, then uploads the IPA as a
  release asset.

To build the Xcode project on a Mac (not needed for releases): run
`xcodegen generate`, then open `FreebuffLite.xcodeproj`.

## Requirements

- iOS / iPadOS 17.0 or newer
- arm64

## Disclaimer

Freebuff Lite is unofficial and is not affiliated with, endorsed by, or
connected to Freebuff. It only shows the public website in a system web view.
All trademarks belong to their owners.

## License

MIT
