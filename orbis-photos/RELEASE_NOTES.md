# Orbis Photos v1.2.0

The big feature release for Nirab's iPad (iPad 6th gen, iPadOS 17.7.10, rootless Dopamine, `/var/jb`). It keeps the v1.1 pitch-black Photos-style layout and adds a Settings app page, an optional Photos override, a Hidden album lock, a Core Image photo editor, drag and drop, instant sharing and speed work.

- **Asset:** `com.nirab.orbisphotos_1.2.0_iphoneos-arm64.deb` (`Architecture: iphoneos-arm64`)
- **App:** `com.nirab.orbisphotos` in `/var/jb/Applications/OrbisPhotos.app`
- **Settings page:** `/var/jb/Library/PreferenceBundles/OrbisPhotosPrefs.bundle` + `/var/jb/Library/PreferenceLoader/Preferences/OrbisPhotos.plist` (Settings → **Orbis Photos**)
- **Photos override:** `/var/jb/Library/MobileSubstrate/DynamicLibraries/OrbisPhotos.dylib` + `OrbisPhotos.plist` (SpringBoard only)
- **Built by:** `.github/workflows/orbis-photos.yml` on `macos-15` (`xcrun --sdk iphoneos clang`, `ldid-procursus`, pure-Python `.deb` packer)
- **License:** GPL-3.0-or-later. Credit: MacStatusBar&Dock (BesiktasliSeba, GPL-3.0). See `orbis-photos/NOTICE`.
- **Docs:** [orbis-photos/README.md](https://github.com/9hpcj25ckb-hash/freebuff-lite/blob/main/orbis-photos/README.md)

## Changes in 1.2.0

### 1. Hide / show the sidebar
- New sidebar toggle button in the top bar of the Photo grids (top-left), edge-swipe from the left edge to show the sidebar, swipe left on the sidebar to hide it.
- State is saved in the shared preferences and restored at launch and when changed from Settings. The hidden sidebar gives the full width to the grid; 4 columns portrait / 6 landscape (and the custom column setting) are kept.

### 2. Settings app page (BuffyAsk-style) + in-app Settings
- **Settings → Orbis Photos** preference bundle: true black page with its own scroll stack, BuffyAsk-style layout, search field ("Search settings"), Photos app row (name, icon, bundle id read from `LSApplicationWorkspace`), and a note that values save at once with no respring (a respring is needed once after install for the SpringBoard tweak).
- Also a gear button in the app sidebar opens the same settings sheet in-app. Lock setup, change and removal live in the app because the lock secret is in the app's Keychain.
- Every option: hide sidebar, "Open Orbis Photos instead of Photos" (override), Hidden album lock type (Off / 4 or 6 digit passcode / passcode + letters / 3×3 or 4×4 pattern), auto-lock grace period, thumbnail quality, share photo size, memory cache limit, lock/recovery actions.

### 3. SpringBoard tweak: Photos opens Orbis Photos
- Runtime hook (no Theos) in SpringBoard for the same launch paths BuffyAsk uses (`SBUIController`, `SBApplication`, `SBMainWorkspace`), with a refusal block result so the Photos request is cancelled, then Orbis Photos is opened.
- Toggle in Settings. If BuffyAsk's own Photos hijack is on (`com.nirab.buffyasktweak` → `hijackEnabled` / `hijackedBundleIDs`), Orbis does not redirect, so BuffyAsk stays in charge. SpringBoard, Settings and Orbis itself are never redirected. All hooks use `@try/@catch` and fall back to the original implementation; a 0.75 s cooldown avoids loops.

### 4. Hidden album lock
- Lock the Hidden sidebar row with a passcode (4–6 digits), alphanumeric passcode, or 3×3 / 4×4 pattern (iOS-style pattern view with shake on error).
- Secret is stored as a salted SHA-256 hash in the Keychain (`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`), never in plain text. Wrong attempts add a delay (5 tries → 1 min, 7 → 5 min, 9+ → 15 min, capped), with a countdown; constant-time compare.
- One-time recovery code shown when the lock is set (hash stored in Keychain). Forgotten flow accepts the recovery code, clears the lock, and explains how to reset. Change lock (verify current first) and Remove Lock (verify current) in Settings.
- Grace period after leaving the app (default 30 s), can require the lock every time. Lock screen is true black.

### 5. Instant share sheet
- `UIActivityItemProvider` subclass: the share sheet opens at once with the selected photos/videos; each item is prepared lazily off the main thread when the chosen activity asks for it (`-item`).
- Images: downsized to the chosen "Share Photo Size" (default 2048 px, Original option) with PhotoKit target sizing; PNG for screenshots, JPEG otherwise. Videos: `PHAssetResourceManager` streamed to disk in chunks. Temp share folders are cleaned at launch and after use.
- Simplification: `UIActivityItemProvider` has no public progress callback in the iOS 16.5 SDK, so there is no progress bar inside the sheet.

### 6. Photo editor (Core Image)
- Edit button in the viewer. Three Photos-style tabs: **Adjust**, **Filters**, **Crop**.
- **Adjust:** 15 sliders — Exposure, Brilliance, Highlights, Shadows, Contrast, Brightness, Black Point, Saturation, Vibrance, Warmth, Tint, Sharpness, Definition, Vignette, Noise Reduction — plus Auto enhance (analyzes the image with `CIAreaAverage`).
- **Filters:** original + Photo Effect presets (Mono, Tonal, Noir, Fade, Chrome, Process, Transfer, Instant, Dramatic, Silvertone, Vivid, Vivid Warm, Vivid Cool, Dramatic Warm, Dramatic Cool, Mono Dramatic) with thumbnails.
- **Crop:** crop handles, straighten slider (±45°), rotate 90°, flip horizontal, horizontal/vertical perspective sliders, reset.
- Previews render off the main thread on a shared Metal-backed `CIContext`; only the latest request renders.
- **Save Changes** writes a non-destructive edit back to the photo (`PHContentEditingInput`/`PHContentEditingOutput` + `PHAdjustmentData`, original kept as a new version). **Save as Copy** creates a new photo (`creationRequestForAssetFromImageAtFileURL:`) and leaves the original untouched.
- Approximations: Brilliance and Definition use Core Image composites; positive Highlights is clamped/blended (no negative-highlight local tone map); Noise Reduction is a light `CINoiseReduction`.

### 7. Drag and drop
- Long-press a photo in the grid to drag it; in Select mode the whole selection drags together (`itemsForBeginningSession` + `itemsForAddingToSession`).
- Drag items use lazy `NSItemProvider` file representations (JPEG/PNG/MOV via `OPAssetExporter`), so items can drop into other apps (Files, Photos, Messages, etc.).
- Drops inside Orbis: Favorites (sidebar row and album row), Favorites grid, and user album rows/grids (adds with `PHAssetCollectionChangeRequest`). Drop highlights and a "drop to add" indicator.
- Simplification: internal drops go to Favorites and your own albums only; smart albums and views without a mutable PhotoKit collection are not drop targets.

### 8. Speed work
- Thumbnail prefetching around the visible range (`prefetchAssets`), bounded concurrency (4), cancelled when the scroll position changes or a reload starts.
- Configurable thumbnail quality (Fast / Balanced / Sharp) and in-memory cache limit (24 / 48 / 96 MB from Settings, applied live to the `NSCache`).
- Preference changes are picked up live via `NSUserDefaultsDidChangeNotification` (no respring).
- Share sheet presented before any export work; full-size decode/export never runs on the main thread; editor preview rendering and saving run on background queues.

### Kept from v1.1 / v1.0.1
- Pitch-black `#000000` UI everywhere, no system grey background colors; Finder-style sidebar; big date headers; Years / Months / Days / All Photos; 2 pt dense grid (4/6 columns); viewer zoom, favorite, delete, info, video; Select mode; search; sort; limited-access banner; rootless `iphoneos-arm64` payload; `ldid` signing with no `_CodeSignature`; `OPDiag.*` → `orbis-crash.log`.

## BuffyAsk compatibility (assumptions)
- BuffyAsk prefs are read from suite `com.nirab.buffyasktweak`: `hijackEnabled` (BOOL) and `hijackedBundleIDs` (NSArray of bundle ids, confirmed in the BuffyAsk source in this repo). The tweak also tolerates an `NSSet`, a single `NSString` or an `NSDictionary`.
- If BuffyAsk is not installed, the keys are absent and Orbis behaves as if BuffyAsk is not hijacking Photos.
- If BuffyAsk hijacks Photos, Orbis does not redirect and does not interfere with BuffyAsk's own hooks. The tweak loads only into `com.apple.springboard`.

## What to check first on the iPad

1. **Install** the `.deb` in Filza (or `dpkg -i`). Respring once (or reboot userspace) so PreferenceLoader and the SpringBoard tweak load. Open **Settings → Orbis Photos**: black page, Photos app row, search field, toggles; change a setting and reopen the app; it should apply without a respring.
2. **Sidebar:** tap the new top-left toggle button; edge-swipe from the left edge to show; swipe left on the sidebar to hide; rotate and relaunch to check that the state and 4/6 columns are kept. Tap the gear button to open in-app Settings.
3. **Photos override:** turn ON "Open Orbis Photos instead of Photos", then open the Photos app icon. Orbis Photos should open instead. Turn it OFF and verify Photos opens normally. With BuffyAsk installed and its Photos hijack ON, Orbis must stay out of the way. Also check Settings and Orbis itself still open normally.
4. **Hidden lock:** in Settings (in-app or deep link), choose a lock type, set a passcode/pattern, save the recovery code shown once. Open **Hidden** in Orbis: the lock appears. Try wrong entries (shake, delay countdown), then the correct one. Background the app past the grace period and return: it should ask again. Test Forgot → recovery code, Change lock (verifies current), Remove lock (verifies current).
5. **Share speed:** in the grid select 30+ photos → Share. The share sheet should appear at once; pick Save to Files or AirDrop and wait for items to be written. Try the different "Share Photo Size" values in Settings.
6. **Editor:** open a photo → Edit. Try the 15 sliders, Auto, Filters (thumbnails), Crop (drag handles, straighten, rotate, flip, perspective). Save Changes (reopen the photo and check the edit persists; original version kept) and Save as Copy (new photo appears; original unchanged).
7. **Drag and drop:** long-press a photo and drag it (a) to another app in Split View / Slide Over, (b) onto the Favorites sidebar row, (c) onto a user album row. In Select mode drag several photos together. Check drop highlights.
8. **Scrolling:** scroll a large library fast; thumbnails should fill in without blocking; change Thumbnail Quality and Cache Limit in Settings and scroll again.
9. If anything crashes, send `orbis-crash.log`:

```sh
find /var/mobile/Containers/Data/Application -name orbis-crash.log 2>/dev/null
# or, if the app has no container temp path:
ls -l /tmp/orbis-crash.log 2>/dev/null
```

## Untested on device

v1.2.0 compiles, is statically validated (606 checks, plus 64 shared-core unit checks) and is packaged, but it has **not been run on an iPad**. Everything above — the Settings bundle, SpringBoard hook, Keychain lock, lock UI, share sheet timing, editor rendering/saving, drag and drop, prefetch smoothness and all performance claims — still needs a real test on the device. No 30+ photo timing or 60 fps measurement was possible here.

## Known simplifications

- `UIActivityItemProvider` offers no progress API in the iOS 16.5 SDK; no in-sheet progress bar.
- Editor: Brilliance/Definition are Core Image approximations; positive Highlights is clamped rather than a full local tone map; Noise Reduction is a light filter.
- Internal drop targets are Favorites and user albums only.
- Recently Deleted stays a message screen (v1.1) and is not lock-gated; only the Hidden view is locked.
- Lock secret setup/change/remove is done in the app; the Settings app page deep-links to the lock section via `orbisphotos://lock`.
- The prefs bundle reads `lockEnabled` as a proxy for "lock secret set" because the Keychain is only reachable from the app.
- Local Linux/Zig builds patch the prefs bundle Mach-O file type to `MH_BUNDLE`; the release build uses xcrun clang with a real `-bundle` link, so the release binary differs from a local build.

Previous releases (`orbis-photos-v1.1.0`, `orbis-photos-v1.0.1`, `orbis-photos-v1.0`, `orbis-v1.4` and earlier) and the iOS wrapper workflow are untouched.
