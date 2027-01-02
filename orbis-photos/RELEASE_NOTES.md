# Orbis Photos v1.0.0

A new, separate, GPL-3.0 app for Nirab's iPad (iPad 6th gen, iPadOS 17.7.10, rootless Dopamine, `/var/jb`): a hyper-lightweight Photos browser built with UIKit and PhotoKit.

- **Asset:** `com.nirab.orbisphotos_1.0.0_iphoneos-arm64.deb` (`Architecture: iphoneos-arm64`, payload in `/var/jb/Applications/OrbisPhotos.app`)
- **Built by:** `.github/workflows/orbis-photos.yml` on `macos-15` (`xcrun --sdk iphoneos clang`, ad-hoc `codesign`, pure-Python `.deb` packer)
- **License:** GPL-3.0-or-later. Credit: MacStatusBar&Dock (BesiktasliSeba, GPL-3.0). See `orbis-photos/NOTICE`.
- **Docs:** [orbis-photos/README.md](https://github.com/9hpcj25ckb-hash/freebuff-lite/blob/main/orbis-photos/README.md)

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

## Install (Filza)

1. Download `com.nirab.orbisphotos_1.0.0_iphoneos-arm64.deb` on the iPad.
2. Open it in Filza and tap **Install**.
3. The postinst runs `/var/jb/usr/bin/uicache -p /var/jb/Applications/OrbisPhotos.app`. If the icon is missing, run that command in a root terminal or respring.
4. Open **Orbis Photos** and allow Photos access.

Sileo does not install a standalone `.deb` directly; use Filza for this file. A small flat Sileo repo can be added later if wanted.

## Untested on device

This release is built and statically validated, but it has not been run on an iPad yet. To check on the device: Filza install and Home Screen icon; Photos permission prompt and limited access; grid scrolling, memory and smoothness; viewer swipe, zoom and rotation; favorite and delete prompts; share sheet; video playback; info; search; album refresh after edits.

Previous releases (`orbis-v1.4` and earlier, wrapper releases) and the iOS wrapper workflow are untouched.
