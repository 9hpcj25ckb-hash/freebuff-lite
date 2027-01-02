# Orbis Photos v1.1.0

Photos-style redesign with a Finder-style sidebar, a pitch-black interface and a rebuilt sharp, fast thumbnail pipeline. Same separate, GPL-3.0 app for Nirab's iPad (iPad 6th gen, iPadOS 17.7.10, rootless Dopamine, `/var/jb`): a hyper-lightweight Photos browser built with UIKit and PhotoKit.

- **Asset:** `com.nirab.orbisphotos_1.1.0_iphoneos-arm64.deb` (`Architecture: iphoneos-arm64`, payload in `/var/jb/Applications/OrbisPhotos.app`)
- **Built by:** `.github/workflows/orbis-photos.yml` on `macos-15` (`xcrun --sdk iphoneos clang`, signed with `ldid-procursus`, pure-Python `.deb` packer)
- **License:** GPL-3.0-or-later. Credit: MacStatusBar&Dock (BesiktasliSeba, GPL-3.0). See `orbis-photos/NOTICE`.
- **Docs:** [orbis-photos/README.md](https://github.com/9hpcj25ckb-hash/freebuff-lite/blob/main/orbis-photos/README.md)

## Changes in 1.1.0

### Photos-style layout with a Finder-style sidebar

- **Split layout:** the Photos tab now has a persistent black sidebar on the left (232 pt in portrait, 256 pt in landscape) and the main grid on the right. It adapts on rotation without a collapse button.
- **Sidebar:** "Photos" title, then rows in this order: Library, For You, People, Places, Favorites, Recents, Search, Utilities (Imports, Duplicates, Hidden, Recently Deleted), Media Types (Videos, Live Photos, Screenshots, Slo-mo, Time-lapse, Panoramas), Shared Albums. Finder influence: SF Symbol icons, rounded blue selection pill with white icon and text, hairline dividers, small grey section titles, true black background.
- **Real views:** Library (all photos and videos), Places (photos with a location), Favorites, Recents (newest first, flat All Photos grid), Hidden (smart album), each media type (smart album), Shared Albums (iCloud shared albums, then tap an album). Search focuses the search field. For You, People, Imports, Duplicates and Recently Deleted show a short message because PhotoKit does not provide them; nothing is faked.
- **Main header:** large date title that follows the top group while scrolling (for example "30 Dec 2026"), plus the segmented row Years / Months / Days / All Photos. Day headers are "30 Dec 2026", month headers "December 2026", year headers "2026". All Photos is one flat grid with no headers.
- **Dense grid:** 2 pt gaps, 2 pt outer margin, 2 pt header spacing; 4 columns in portrait and 6 in landscape on the 9.7" iPad (cells about 131 pt and 125 pt, down from about 190 pt). Large date section headers inside the grid.
- **Bottom bar:** Photos / Albums tab bar is kept, with a black background, hairline top divider and blue selected item. Albums list is restyled black with Finder-like uppercase section titles, clean dividers and 52 pt rounded posters.
- **Kept features:** thumbnail grid, albums, viewer with swipe and pinch/double-tap zoom (4x), favorite, delete, share / open in, info, video in the system player, Select mode with Select All, date/type search, sort Newest First / Oldest First, limited-access banner and picker.

### Pitch black

- Background, sidebar, header, grid, albums list, state view, info sheet, navigation bar, toolbar and tab bar use true `#000000`. No system grey or washed-out background panels.
- Text stays legible: white titles and labels, 62% grey secondary text, 12% white hairline dividers. Dark appearance is forced in `Info.plist` (`UIUserInterfaceStyle = Dark`) and on the window (`overrideUserInterfaceStyle`).

### Sharp, fast thumbnails (the blurry and slow fix)

- **Right pixels:** the grid asks PhotoKit for a thumbnail at the actual cell side in points times the screen scale (about 262 px in portrait, 250 px in landscape), `AspectFill`.
- **Better delivery:** `deliveryMode = Opportunistic`, `resizeMode = Fast` (v1.0 used FastFormat, which delivered only the low-quality fast image). PhotoKit can now send a fast thumbnail first, then the sharp one.
- **Placeholder first:** a cell shows a small grey photo symbol on black, then the fast image if it arrives, then the sharp image replaces it.
- **In-memory cache:** one `NSCache` keyed by asset `localIdentifier` plus pixel size. Final (sharp) thumbnails only. Limits: 500 entries and 48 MB decoded size; cleared on memory warnings. Cache hits paint immediately with no PhotoKit request.
- **Cancellation:** requests cancel when a cell scrolls off screen (`didEndDisplayingCell`), is reused (`prepareForReuse`), or the grid reloads. Album posters (112 px) use the same cache and cancel the same way.
- **Nothing full-size in the grid:** the grid, cell and cache never call `requestImageDataAndOrientationForAsset`; the shared `PHCachingImageManager` window was removed (the cache replaces it). The viewer is unchanged: one screen-sized image per page, capped at 2048 px, cancelled off screen.

### Signing, diagnostics and fixes

- **Same rootless signing as v1.0.1:** `ldid-procursus` with `packaging/entitlements.plist` (the same 5 entitlements), bundle id `com.nirab.orbisphotos`, no `_CodeSignature` folder.
- **Diagnostics kept:** `OPDiag.*` still installs `NSSetUncaughtExceptionHandler` and writes milestones and exceptions to `NSTemporaryDirectory()/orbis-crash.log` and stderr. The log stays short (only screen setup and access checks; no timers or per-cell lines).
- **Crash checks:** every new view adds its subviews before constraints; the v1.0.1 banner constraint order stays fixed; the grid header and sidebar use frame layout in `layoutSubviews` / `viewDidLayoutSubviews`.

## What to check first on the iPad

1. Install with Filza or `dpkg -i`, then open Orbis Photos. Library should show the black sidebar with **Library** highlighted in blue and a dense grid filling with sharp thumbnails; small photo symbols may show for a moment first.
2. Scroll fast. Thumbnails should stay sharp and fill in quickly; they should not look blurry like v1.0.
3. Rotate the iPad. The sidebar stays; the grid changes from 4 to 6 columns and thumbnails refill at the new size.
4. Tap sidebar rows: Favorites, Places, Recents, Hidden, Videos, Screenshots, Shared Albums. For You, People, Imports, Duplicates and Recently Deleted should show a short message.
5. Tap Years / Months / Days / All Photos and scroll: the big date title should change ("2026", "December 2026", "30 Dec 2026", "All Photos").
6. Check the black: sidebar, grid, header, albums, info sheet and bottom bar should all be pure black, with readable white/grey text.
7. Open a photo: swipe, pinch/double-tap zoom, heart, delete prompt, share, info, video play. Try Select mode and Search ("july 2024", "video", "favorite"), and the limited-access banner if applicable.
8. If anything crashes, send `orbis-crash.log`:

```sh
find /var/mobile/Containers/Data/Application -name orbis-crash.log 2>/dev/null
# or, if the app has no container temp path:
ls -l /tmp/orbis-crash.log 2>/dev/null
```

## Untested on device

v1.1.0 compiles, is statically validated (310 checks) and is packaged, but it has not been run on an iPad. The layout, colours, thumbnail sharpness, scrolling speed, rotation and all interactions above still need a real test on the device.

Previous releases (`orbis-photos-v1.0.1`, `orbis-photos-v1.0`, `orbis-v1.4` and earlier) and the iOS wrapper workflow are untouched.
