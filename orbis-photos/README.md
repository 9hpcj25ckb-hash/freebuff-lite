# Orbis Photos

Orbis Photos is a small, fast Photos app for Nirab's iPad. It is a separate component of this repository and does not change the Freebuff Lite wrapper, Orbis Grove, Buffy Ask, or any other part.

| | |
| --- | --- |
| Device | iPad 6th generation (iPad7,6), iPadOS 17.7.10, rootless Dopamine, 2 GB RAM |
| Package | `com.nirab.orbisphotos_1.2.0_iphoneos-arm64.deb` (`Architecture: iphoneos-arm64`) |
| Bundle | `com.nirab.orbisphotos`, app name **Orbis Photos**, executable `OrbisPhotos` |
| App path | `/var/jb/Applications/OrbisPhotos.app` |
| Settings page | `/var/jb/Library/PreferenceBundles/OrbisPhotosPrefs.bundle` + `/var/jb/Library/PreferenceLoader/Preferences/OrbisPhotos.plist` |
| Photos override | `/var/jb/Library/MobileSubstrate/DynamicLibraries/OrbisPhotos.dylib` + `OrbisPhotos.plist` |
| Built with | Objective-C, UIKit, PhotoKit, Core Image, Metal (Apple system frameworks only) |
| License | GPL-3.0-or-later (`LICENSE`, `NOTICE`) |
| State | Version 1.2.0: Settings page, Photos override tweak, Hidden lock, photo editor, drag and drop, instant share, speed work. Compiled and statically checked; not yet tested on an iPad. |

## Features

### From v1.1 (kept)
- **Photos tab:** Finder-style black sidebar plus a Photos-style main area. Sidebar rows: **Library**, **For You**, **People**, **Places**, **Favorites**, **Recents**, **Search**, **Utilities** (Imports, Duplicates, Hidden, Recently Deleted), **Media Types** (Videos, Live Photos, Screenshots, Slo-mo, Time-lapse, Panoramas), **Shared Albums**; blue rounded selection pill, SF Symbols, hairline dividers, true black. Real PhotoKit views: Library, Places, Favorites, Recents, Hidden, media types, Shared Albums; For You, People, Imports, Duplicates and Recently Deleted show a short message.
- **Main area:** large date header ("30 Dec 2026"), **Years / Months / Days / All Photos**, dense 2 pt grid (4 columns portrait, 6 landscape, or a custom 4/5/6 setting).
- **Albums tab:** Favorites, media type albums and your own albums, black list with posters.
- **Viewer:** swipe, pinch/double-tap zoom (4x), tap to hide bars, video in the system player, favorite, delete (PhotoKit prompt), info, share, Select mode with Select All.
- **Search and sort:** cheap date/kind filter (`july 2024 video`, `favorite`, `screenshot`, `today`), Newest First / Oldest First, limited-access banner and system picker.

### 1. Hide / show the sidebar
- Toggle button in the top-left of the Photo grids; edge-swipe from the left edge shows the sidebar; swipe left on the sidebar hides it.
- Saved in shared preferences (`OPKeySidebarHidden`) and restored at launch and when changed from Settings. The grid gets the full width when hidden; 4/6 columns are kept. The gear button next to the "Photos" sidebar title opens the in-app Settings sheet.

### 2. Settings app page and in-app Settings
- **Settings → Orbis Photos** preference bundle: true black page, BuffyAsk-style self-managed scroll stack, search field, Photos app row (name, icon, bundle id from `LSApplicationWorkspace`), and a note that values save at once with no respring (respring once after install for the tweak).
- The in-app gear Settings sheet shares the same `NSUserDefaults` suite `com.nirab.orbisphotos` through `OPPrefs`.
- Options: Hide Sidebar, Open Orbis Photos instead of Photos, Lock Type (Off / 4 or 6 digits / passcode + letters / 3×3 or 4×4 pattern), Auto-Lock grace (Immediately, 15 s, 30 s, 1 min, 5 min), Thumbnail Quality (Fast / Balanced / Sharp), Share Photo Size (Original, 1536, 2048, 3072 px), Memory Cache (24 / 48 / 96 MB), Set/Change Lock, Remove Lock.
- Lock setup, change and removal happen in the app (the lock secret is in the app's Keychain). The Settings app page deep-links to that section with `orbisphotos://lock`; `orbisphotos://settings` opens Settings too.

### 3. SpringBoard tweak: Photos opens Orbis Photos
- Runtime hook (plain clang, `method_setImplementation`, no Theos) in SpringBoard for the launch paths BuffyAsk uses: `SBUIController activateApplication`, `SBApplication icon:launchFromLocation:context:`, `SBApplication launchFromIcon:location:context:`, SpringBoard `launchApplicationWithIdentifier:suspended:`, and `SBMainWorkspace _handleOpenApplicationRequest:options:activationSettings:origin:withResult:`.
- A refusal block result cancels the Photos request; then Orbis Photos opens through `LSApplicationWorkspace` (URL fallback). 0.75 s cooldown avoids loops. Every hook is wrapped in `@try/@catch` and falls back to the saved original. Logs with `os_log` subsystem `com.nirab.orbisphotos`.
- Never redirects SpringBoard, Settings or Orbis itself. Toggle in Settings.
- **BuffyAsk compatibility (assumed keys):** suite `com.nirab.buffyasktweak`, `hijackEnabled` (BOOL), `hijackedBundleIDs` (NSArray of bundle ids; also tolerates NSSet, NSString or NSDictionary). If BuffyAsk hijacks `com.apple.mobileslideshow`, Orbis does not redirect and does not interfere with BuffyAsk's hooks. If BuffyAsk is not installed, the keys are absent and Orbis redirects when its toggle is on.

### 4. Hidden album lock
- Locks the **Hidden** sidebar row. Types: 4–6 digit passcode, alphanumeric passcode, 3×3 or 4×4 pattern (iOS-style `OPPatternView`, shake on error).
- Secret is a salted SHA-256 hash in the Keychain (`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`), never plain text; constant-time compare.
- Wrong attempts add a delay: 5 tries → 1 min, 7 → 5 min, 9+ → 15 min (capped), with live countdown and disabled input.
- One-time recovery code shown when the lock is set; only its hash is stored in the Keychain. Forgot flow accepts the recovery code, clears the lock, and explains how to reset.
- Grace period after leaving the app (default 30 s; "Immediately" option). Change lock and Remove lock verify the current secret first. True black lock screen.

### 5. Instant share sheet
- Lazy `UIActivityItemProvider` subclasses: the share sheet opens immediately; each item is prepared off the main thread when the chosen activity asks (`-item`).
- Images: downsized to "Share Photo Size" with PhotoKit target sizing (PNG for screenshots, JPEG otherwise). Videos: `PHAssetResourceManager` streamed to disk in chunks. Temp folders are cleaned at launch and after use.
- Simplification: `UIActivityItemProvider` has no public progress callback in the iOS 16.5 SDK; there is no progress bar inside the sheet.

### 6. Photo editor (Core Image)
- **Edit** button in the viewer opens the editor with **Adjust**, **Filters** and **Crop** tabs.
- **Adjust (15 sliders):** Exposure, Brilliance, Highlights, Shadows, Contrast, Brightness, Black Point, Saturation, Vibrance, Warmth, Tint, Sharpness, Definition, Vignette, Noise Reduction, plus **Auto** enhance (`CIAreaAverage`).
- **Filters:** Original plus Photo Effect presets (Mono, Tonal, Noir, Fade, Chrome, Process, Transfer, Instant, Dramatic, Silvertone, Vivid, Vivid Warm, Vivid Cool, Dramatic Warm, Dramatic Cool, Mono Dramatic) with thumbnails.
- **Crop:** drag handles, straighten ±45°, rotate 90°, flip horizontal, horizontal/vertical perspective, reset.
- Previews render off the main thread on a shared Metal-backed `CIContext`; only the latest request renders.
- **Save Changes:** non-destructive write-back (`PHContentEditingInput`/`PHContentEditingOutput` + `PHAdjustmentData`), original kept as a version. **Save as Copy:** new photo via `creationRequestForAssetFromImageAtFileURL:`, original untouched.
- Approximations: Brilliance and Definition use Core Image composites; positive Highlights is clamped/blended (no negative-highlight local tone map); Noise Reduction is a light `CINoiseReduction`.

### 7. Drag and drop
- Long-press a photo in the grid to drag it; in Select mode the whole selection drags together (`itemsForBeginningSession` + `itemsForAddingToSession`).
- Items use lazy `NSItemProvider` file representations (JPEG / PNG / MOV via `OPAssetExporter`) so they drop into other apps (Files, Photos, Messages, Split View / Slide Over).
- Drops inside Orbis: Favorites sidebar row and album row, Favorites grid, and user album rows/grids (`PHAssetCollectionChangeRequest`), with drop highlights.
- Simplification: internal drops go to Favorites and your own albums only; smart albums and views without a mutable PhotoKit collection are not drop targets.

### 8. Speed work
- Thumbnail prefetching around the visible range (`prefetchAssets`), bounded to 4 concurrent requests, cancelled when scrolling moves on or a reload starts.
- Thumbnail quality setting (Fast / Balanced / Sharp) changes PhotoKit delivery/resize modes; cache limit setting (24 / 48 / 96 MB) applies live to the `NSCache`.
- Preference changes arrive through `NSUserDefaultsDidChangeNotification`; no respring.
- Share sheet opens before any export work; full-size decode/export, editor preview rendering and saving run on background queues.

## Controls

| Where | Action | Result |
| --- | --- | --- |
| Top bar / edges | Sidebar button, edge swipe right, swipe left on sidebar | Hide or show the sidebar |
| Sidebar | Gear button; tap a row | In-app Settings; library view (Hidden asks for the lock) |
| Sidebar / album rows / album grid | Drop dragged photos | Add to Favorites or that user album |
| Grid | Tap; long-press; Select mode | Viewer; drag a photo; drag the whole selection |
| Header | Years / Months / Days / All Photos | Change grid grouping |
| Viewer / Editor | Edit; Adjust / Filters / Crop; Done | Editor; sliders, presets, crop; Save Changes or Save as Copy |
| Viewer / Video | Heart, Share, Info, Delete; Play | Favorite, instant share, info, delete prompt; system player |

## How it stays light (2 GB RAM)

- **Grid thumbnails:** cell side × screen scale, AspectFill, `Opportunistic` + `Fast` (`HighQualityFormat` + `Exact` when Thumbnail Quality is Sharp). The grid, cell and cache never request full image data in the grid.
- **Placeholder then sharp:** grey photo symbol, fast image, sharp image. `NSCache` keyed by asset id + pixel size (default 48 MB, 24–96 MB setting), cleared on memory warnings; requests cancel on reuse, off screen and reload.
- **Prefetch:** up to 4 thumbnail requests for the next screenful, cancelled when the scroll range changes.
- **Viewer:** one screen-sized image per page, capped at 2048 px, cancelled off screen.
- **Lists and services:** PhotoKit fetches enumerated once off main; sorting, grouping, search, share, drag export, editor render/save all off main.
- **No extra weight:** no third-party libraries, web views, background timers, analytics or network code of our own.

## Install

### Filza (recommended, does not need a repo)
1. Download `com.nirab.orbisphotos_1.2.0_iphoneos-arm64.deb` from the release page (or copy it with SSH/SFTP).
2. Open it in Filza and tap **Install**. The postinst runs `/var/jb/usr/bin/uicache -p /var/jb/Applications/OrbisPhotos.app`.
3. **Respring once** (or reboot userspace) so PreferenceLoader shows **Orbis Photos** in Settings and the SpringBoard tweak loads.
4. Open **Orbis Photos** and allow Photos access.

Terminal alternative:

```sh
scp com.nirab.orbisphotos_1.2.0_iphoneos-arm64.deb root@<ipad-ip>:/var/mobile/
ssh root@<ipad-ip> '/var/jb/usr/bin/dpkg -i /var/mobile/com.nirab.orbisphotos_1.2.0_iphoneos-arm64.deb'
```

### Updates, removal and permissions
- Install a newer `.deb` the same way; the bundle id stays the same. Remove in Sileo's Installed list or Filza; postrm unregisters the app bundle, the prefs bundle and tweak files are removed with the package. A respring clears the Settings entry and tweak.
- PhotoKit asks for access on first launch: **Allow Full Access** or **Select Photos…** (limited). With limited access a banner shows and **Manage** opens the system picker. Deletes show PhotoKit's own prompt. Hidden album access is gated by Orbis's own lock only after the photo library permission is granted.

## Build

### Release (GitHub Actions, macOS)
Actions → **Orbis Photos release** → Run workflow. Inputs: `tag` (default `orbis-photos-v1.2.0`) and `title`. The workflow compiles and runs `tests/test_core.c` (64 checks), checks out the repo and installs `ldid-procursus`, runs `python3 orbis-photos/tools/build_photos.py --toolchain xcrun --clean` on `macos-15` (app + prefs bundle + tweak, then `ldid` signing), runs `validate_photos.py`, then creates or updates the release with `--latest=false` and uploads the `.deb`. The workflow is manual only, so it never overlaps with `ios.yml`.

### Local check build (Linux, Zig)
```sh
python3 orbis-photos/tools/build_photos.py --toolchain zig
python3 orbis-photos/tools/validate_photos.py \
  orbis-photos/dist/com.nirab.orbisphotos_1.2.0_iphoneos-arm64.deb
```
Needs the local toolchain in `orbis-photos/.toolchain` (`zig-bin`, `ldid`, `sdks/iPhoneOS16.5.sdk`), which is not committed. Local builds are for compile/package checks only; the release binary comes from the macOS workflow and is not byte-identical.

### Version
Edit `orbis-photos/VERSION` only. It is written into the app and prefs Info.plist values, the package `control` file and the `.deb` name.

## Files

| Path | What it is |
| --- | --- |
| `app/Info.plist` | App plist (iPad, iPadOS 15+, dark style, icons, Photos usage text, `orbisphotos://` URL scheme) |
| `app/main.m`, `OPAppDelegate.*`, `OPDiag.*` | Entry point, dark two-tab window, URL handling, diagnostics (`orbis-crash.log`) |
| `app/OPUtil.*`, `OPRootViewController.*` (+Private, +Sidebar), `OPSidebarView.*` | Theme/access/helpers; Photos tab root with sidebar toggle, gestures, lock gate, settings, drops |
| `app/OPGridViewController.*` (+Header, +Setup, +DataSource, +Loading, +Query, +Selection, +DragDrop, +Private), `OPGridSupport.*`, `OPAssetCell.*` | Grid, headers, loading, search, selection, drag and drop, prefetch, cells |
| `app/OPThumbnailCache.*`, `OPStateView.*`, `OPMessageViewController.*`, `OPInfoViewController.*` | Thumbnail cache/prefetch; black state, message and info views |
| `app/OPAlbumsViewController.*` (+Part2.inc), `OPAlbumsSupport.*` | Albums list, posters, album/Favorites drops |
| `app/OPViewerController.*` (+Private, +Chrome, +Video), `OPViewerCell.*` | Viewer with zoom, chrome, video and Edit button |
| `app/OPShareSupport.*` (+Part2.inc), `OPDragDropSupport.*` | Lazy `UIActivityItemProvider` share, image/video export, lazy drag items |
| `app/OPEditorModel.*`, `OPEditorCropView.*`, `OPEditorViewController.*` (+Private, +Panels, +Part2/+Part3 inc) | Editor state, 15 adjustments, filters, geometry, auto enhance, crop overlay, editor UI, Save Changes / Save as Copy |
| `app/OPLockManager.*`, `OPPatternView.*`, `OPLockViewController.*` (+Part2, +Part3 inc) | Keychain salted SHA-256 lock, pattern view, passcode/pattern lock screen, delays |
| `app/OPSettingsViewController.*` (+Private, +Rows) | In-app Settings sheet: every option, lock setup/change/remove |
| `shared/OPCore.h`, `OPPrefs.*`, `tests/test_core.c` | Shared pure-C rules (override, columns, lock, share size), prefs suite `com.nirab.orbisphotos`, 64 unit checks |
| `prefs/OrbisPhotosPrefs.m` (+Part1..4 inc), `Resources/Info.plist`, `Preferences/OrbisPhotos.plist` | Settings app bundle (BuffyAsk-style true-black PSListController) and PreferenceLoader registration |
| `tweak/OPSpringBoardTweak.m` (+Part2.inc), `OrbisPhotos.plist` | SpringBoard Photos override tweak (runtime hooks, BuffyAsk-aware) |
| `packaging/control`, `postinst`, `postrm`, `entitlements.plist` | Package metadata, scripts, rootless + Keychain entitlements |
| `tools/build_photos.py`, `mkdeb.py`, `make_icon.py`, `validate_photos*.py` | Build (zig/xcrun) for app/prefs/tweak/.deb, packer, icon generator, validators |
| `LICENSE`, `NOTICE`, `VERSION` | GPL-3.0-or-later text, credit, version (1.2.0) |

## What was checked, and what was not

Checked locally (Linux, Zig + ldid + pure-Python packer):
- all app sources compile to an arm64 Mach-O with no errors and no warnings from our files; prefs bundle and tweak compile and are signed with their identifiers;
- `tests/test_core.c`: 64 checks, 0 failed;
- ldid signs the app with identifier `com.nirab.orbisphotos`, the rootless entitlements, plus `application-identifier` and `keychain-access-groups`; no `_CodeSignature` folder;
- the `.deb` has the expected control fields, payload paths, md5sums, app plist with `orbisphotos://` URL scheme, icons, Mach-O checks for app/prefs/tweak, PreferenceLoader plist, tweak filter, and the validator (606 checks) confirms every v1.2 feature marker in the sources;
- `dpkg-deb` reads the package (`-I`, `-c`, `-x`).

Not yet tested on an iPad (version 1.2.0):
- install, respring, Settings app page loading, PreferenceLoader icon and live preference changes;
- SpringBoard Photos override (with and without BuffyAsk), and the safety/cooldown/fallback paths;
- Hidden lock setup, unlock, wrong attempts, delays, grace re-lock, recovery, change and remove, and Keychain behavior;
- sidebar toggle button, gestures, persistence, gear sheet and rotation;
- share sheet speed with 30+ photos, export sizes, video export, temp cleanup;
- editor preview smoothness, all 15 adjustments, filters, crop/straighten/perspective, auto enhance, Save Changes and Save as Copy;
- drag and drop to other apps, Favorites and albums, long press and multi-select drag;
- scroll smoothness, prefetch behavior, cache limit changes, memory use on the 2 GB iPad;
- every v1.1 feature (sidebar rows, headers, viewer, albums, search, limited access).

To test over SSH I need the host/IP, port, user and key or password saved as a project secret (not in a file or chat). Otherwise install from Filza and report what works or fails.

## License and credit

GPL-3.0-or-later. Orbis Photos is a new work; its low-memory and Finder-style patterns follow MacStatusBar&Dock (BesiktasliSeba, GPL-3.0). The Settings app page follows the BuffyAsk preference-bundle pattern in this repository. See `LICENSE` and `NOTICE`. This folder's GPL license does not change the license of other parts of the repository.
