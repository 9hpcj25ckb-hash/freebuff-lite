# Orbis Photos v1.0.1

Fix for the instant crash on Home Screen launch, plus a small launch crash log for diagnosis. Same separate, GPL-3.0 app for Nirab's iPad (iPad 6th gen, iPadOS 17.7.10, rootless Dopamine, `/var/jb`): a hyper-lightweight Photos browser built with UIKit and PhotoKit.

- **Asset:** `com.nirab.orbisphotos_1.0.1_iphoneos-arm64.deb` (`Architecture: iphoneos-arm64`, payload in `/var/jb/Applications/OrbisPhotos.app`)
- **Built by:** `.github/workflows/orbis-photos.yml` on `macos-15` (`xcrun --sdk iphoneos clang`, signed with `ldid-procursus`, pure-Python `.deb` packer)
- **License:** GPL-3.0-or-later. Credit: MacStatusBar&Dock (BesiktasliSeba, GPL-3.0). See `orbis-photos/NOTICE`.
- **Docs:** [orbis-photos/README.md](https://github.com/9hpcj25ckb-hash/freebuff-lite/blob/main/orbis-photos/README.md)

## Changes in 1.0.1

- **Launch crash fix:** in `OPGridViewController` `op_setupBanner`, the banner was not yet added to `self.view` when constraints between the banner and `self.view` were activated. Auto Layout raises an exception for anchors with no common ancestor, so the app aborted during `viewDidLoad`. The banner is now added to the view before any constraint that links it to `self.view`.
- **Rootless signing:** the release is now signed with `ldid-procursus` on the executable instead of `codesign` on the bundle. It embeds `platform-application`, `com.apple.private.security.no-sandbox`, `com.apple.private.security.container-required` (false), `com.apple.private.security.storage.AppBundles` and `com.apple.private.security.storage.AppDataContainers`, the same set working rootless apps use. There is no `_CodeSignature` folder.
- **Info.plist:** added `NSPhotoLibraryAddUsageDescription` (needed by PhotoKit for favorite and delete changes).
- **Diagnostics (temporary):** `main.m` installs `NSSetUncaughtExceptionHandler`, which writes the exception name, reason and `callStackSymbols` to `NSTemporaryDirectory()/orbis-crash.log` and to stderr. Short milestone lines go to the same file: start of `main`, after `application:didFinishLaunching`, `OPGridViewController` `viewDidLoad` start/end, before/after `op_refreshAccess`, `OPRequestPhotoAccess`, and `OPAlbumsViewController` `viewDidLoad`.

### Reading the crash log over SSH

The file is `orbis-crash.log` in the app's temp directory:

```sh
find /var/mobile/Containers/Data/Application -name orbis-crash.log 2>/dev/null
# or, if the app has no container temp path:
ls -l /tmp/orbis-crash.log 2>/dev/null
```

A plain launch should log `main: start`, `application:didFinishLaunching: start/done`, `OPGridViewController viewDidLoad: start`, `op_refreshAccess` before/after, then `viewDidLoad: end`.

## Features

- **Photos tab:** thumbnail grid of all photos and videos, grouped by day; newest or oldest first; grouping on or off.
- **Albums tab:** Favorites, Videos, Live Photos, Screenshots, Slo-mo, Time-lapse and Panoramas, plus your own albums; one small poster per row.
- **Viewer:** full screen, swipe between photos, pinch or double-tap zoom (4x), tap to hide or show the bars, favorite, delete (system prompt), share / open in, info sheet, video play in the system player.
- **Select mode:** select many (or all), then Share, Favorite, or Delete.
- **Search:** cheap date/type filter (year, month, day, today, yesterday, video, photo, favorite, live, screenshot, panorama, hdr, slomo, timelapse). No image analysis, no index.
- **Limited access:** banner and Manage button open the system limited-library picker.

## Low-memory rules

- **Grid thumbnails only:** cell-sized (about 343 px), `FastFormat` + `Exact`, `PHCachingImageManager` with a visible + half-screen ± 4 item window. Work stops off window, on tab switch and on memory warnings. Requests cancel on cell reuse and off screen.
- **Viewer:** one screen-sized image per page (capped at 2048 px), `PHImageManager.defaultManager` (not the grid cache). Off-screen pages cancel their request.
- **Background work:** listing, sorting, grouping, search, album counts and posters run on background queues.
- **Videos:** poster frame + duration badge in the grid; player item on demand.
- **Share:** one asset at a time; videos stream to temp files in chunks; temp folder is cleaned at launch.

## Install (dpkg over SSH or Filza)

1. Download `com.nirab.orbisphotos_1.0.1_iphoneos-arm64.deb` on the iPad or copy it over SSH.
2. Install it with `dpkg -i` or open it in Filza and tap **Install**.
3. The postinst runs `/var/jb/usr/bin/uicache -p /var/jb/Applications/OrbisPhotos.app`. If the icon is missing, run `uicache -a` or respring.
4. Open **Orbis Photos** and allow Photos access.

Sileo does not install a standalone `.deb` directly; use Filza or `dpkg` for this file. A small flat Sileo repo can be added later if wanted.

## Untested on device

v1.0.1 is built and statically validated, but it has not been run on an iPad yet. Please install it, launch it, and share `orbis-crash.log` if it still aborts.

Previous releases (`orbis-v1.4` and earlier, wrapper releases) and the iOS wrapper workflow are untouched.
