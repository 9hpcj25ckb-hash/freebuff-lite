# Orbis Photos v1.2.1

Fix release for Nirab's iPad (iPad 6th gen, iPadOS 17.7.10, rootless Dopamine, `/var/jb`). It fixes the six problems found in v1.2.0 on the device and keeps every v1.2.0 feature. Pitch black, light on RAM, same bundle `com.nirab.orbisphotos`.

- **Asset:** `com.nirab.orbisphotos_1.2.1_iphoneos-arm64.deb` (`Architecture: iphoneos-arm64`)
- **App:** `com.nirab.orbisphotos` in `/var/jb/Applications/OrbisPhotos.app`
- **Settings page:** `/var/jb/Library/PreferenceBundles/OrbisPhotosPrefs.bundle` + `/var/jb/Library/PreferenceLoader/Preferences/OrbisPhotos.plist` (Settings → **Orbis Photos**)
- **Photos override:** `/var/jb/Library/MobileSubstrate/DynamicLibraries/OrbisPhotos.dylib` + `OrbisPhotos.plist` (SpringBoard only)
- **Built by:** `.github/workflows/orbis-photos.yml` on `macos-15` (`xcrun --sdk iphoneos clang`, `ldid-procursus`, pure-Python `.deb` packer)
- **License:** GPL-3.0-or-later. Credit: MacStatusBar&Dock (BesiktasliSeba, GPL-3.0). See `orbis-photos/NOTICE`.
- **Docs:** [orbis-photos/README.md](https://github.com/9hpcj25ckb-hash/freebuff-lite/blob/main/orbis-photos/README.md)

## Changes in 1.2.1

### 1. Crash on Edit (viewer → editor)
- Core Image work no longer uses a Metal `CIContext` on a background queue. That path is known to crash on iPadOS 17 with A10/A12/A13 iPads. The editor now uses a CPU (software) `CIContext` with an RGBA8 working format, which also keeps intermediate memory low on the 2 GB iPad.
- The context is created once on the main thread in the editor's `viewDidLoad`, before any background render can ask for it.
- All preview renders, filter thumbnails and Auto-enhance analysis run in order on one dedicated serial queue (no overlapping Core Image jobs, no shared global queue).
- Renders wrap Core Image in `@try/@catch` and check for a nil context; the crop rect is checked for empty/infinite extents before `createCGImage`.
- Preview renders are capped at 1024 px and Auto-enhance analysis now runs off the main thread.
- The Edit button presents on the next main-queue turn, refuses a second presentation, and logs `viewer op_editCurrent`, `editor viewDidLoad`, `op_loadPreview` and `editor save` milestones to `orbis-crash.log` (so a remaining problem is easy to locate).
- The duplicate class extension in the editor controller was removed.

### 2. Drag and drop did not start
- Root cause: the grid added its own `UITapGestureRecognizer` with `cancelsTouchesInView = YES` and turned off native selection. That recognizer swallowed the long press before UIKit's drag interaction could start.
- The custom tap recognizer is removed. The grid uses native selection (`allowsSelection = YES` + `collectionView:didSelectItemAtIndexPath:`), deselects at once, and `OPAssetCell` ignores UIKit's selected/highlighted visual states so only Select mode draws a checkmark.
- Long press now lifts a photo and starts a drag to other apps; Select mode drags the whole selection, and dragging an extra selected photo adds the rest; the drag is a copy (originals stay in the library).
- Orbis drop targets stay the same: Favorites sidebar row, Favorites grid, and user album rows/grids.

### 3. Smaller pattern grid and passcode UI
- Pattern pad is compact and centered: max 320 pt for 3×3 and 288 pt for 4×4 (was edge to edge), with smaller dots, thinner rings and lines, and a smaller shake.
- Numeric passcode keypad is compact and centered: 70×52 pt keys (was 78×58), smaller gaps, 14 pt dots, smaller digits. Alphanumeric field and submit button are also narrower and shorter.
- Same 3×3 / 4×4 layouts and all lock features are kept.

### 4. Hidden lock: no more timed re-lock only
- The timed grace-period re-lock is removed (from the lock manager and from both Settings pages). Hidden stays unlocked until Orbis Photos closes, unless you lock it again.
- After you unlock Hidden, leave it, and come back in the same app session, Orbis asks once: **Lock Again Now** (default, bold) or **Keep Unlocked This Session**.
  - Lock Again Now: Hidden is locked again at once, the lock screen opens, and the question comes back on a later return in the same session.
  - Keep Unlocked This Session: remembered for the rest of the app session; leaving and returning to Hidden does not ask again.
- A new app session always asks for the passcode or pattern.
- Passcode, pattern, recovery code, wrong-attempt delays, change and remove lock are unchanged. The "Hidden Lock Behavior" section in Settings explains the rule.

### 5. Speed
- Preferences are cached per process (`OPPrefs` reuses one `NSUserDefaults` instance and reloads on app foreground / when Settings opens) instead of creating a defaults object and synchronizing on every thumbnail request.
- Grid thumbnail and viewer image options are built once and reused.
- Grid reloads no longer force a synchronous `layoutIfNeeded`; prefetch starts on the next runloop turn. The grid lays out once instead of blocking the main thread on large libraries.
- Grid scrolling uses fast deceleration and `delaysContentTouches = NO`; cell layer shadows were removed (fewer off-screen passes while scrolling).
- Opening the sidebar no longer forces a pre-layout pass, so it slides in with the grid; grid width changes skip the synchronous layout pass.
- Launch runs the share temp cleanup off the main thread.
- Auto-enhance analysis and filter thumbnails run on the editor's serial background queue.

### 6. Subtle macOS feel (pitch black, RAM-light)
- Typography: SF hierarchy with semibold titles (17 pt navigation, 26 pt grid date title, 22 pt sidebar title, 12.5–13 pt segmented controls, smaller semibold sidebar headers).
- Sidebar: macOS source-list selection (quiet translucent pill, accent-colored icons, white semibold text), faint hover pill under the pointer, hairline dividers.
- Viewer: subtle dark blur behind the top and bottom bars (two small `UIVisualEffectView`s), crisp hairline separators, pointer hover lift on toolbar buttons.
- Editor: hairline top bar and panel dividers, thinner segmented control, quiet translucent chips/pills and Auto button instead of the chunky blue fills, hover lift on buttons and chips.
- Grid header segmented control restyled to a quieter macOS-like control; native toolbar icons, menus, context menus, form sheets and corner radii are kept consistent (8–12 pt).
- iPad pointer hover lift (`UIHoverGestureRecognizer`) on sidebar rows, viewer buttons, editor buttons/chips, grid/settings controls where it helps; touch press states come from the native button configuration.
- No gradients, no new backgrounds: every surface stays true `#000000`.

### Kept from v1.2.0 / v1.1
- Settings app page and in-app Settings; Photos override tweak (BuffyAsk-aware); Hidden lock (Keychain salted SHA-256, recovery code, delays); Core Image editor with Adjust / Filters / Crop, Save Changes and Save as Copy; drag and drop; lazy share sheet with size option; sidebar toggle and gestures; pitch-black `#000000` UI; rootless `iphoneos-arm64` payload; `ldid` signing with no `_CodeSignature`; `OPDiag.*` → `orbis-crash.log`; GPL-3.0-or-later.

## What to check first on the iPad (v1.2.1)

1. **Edit:** open a photo in the viewer → tap **Edit**. The editor should open every time. Try a slider, Auto, Filters (thumbnails appear), Crop, then Done → Save Changes or Save as Copy. If anything still fails, check `orbis-crash.log` for the `viewer op_editCurrent` / `editor ...` lines.
2. **Drag and drop:** long-press a photo in the grid; it should lift and drag. Drop it into another app (Split View), onto the **Favorites** sidebar row, and onto a user album (Albums tab or album grid). In Select mode select several photos, long-press one and drag the group.
3. **Lock UI:** set a pattern or passcode lock and open Hidden. The 3×3 / 4×4 pad and the keypad should be much smaller and centered.
4. **Lock behavior:** unlock Hidden, go to Library, then return to Hidden in the same session. The alert should ask **Lock Again Now** / **Keep Unlocked This Session**. Test both choices. Close the app fully (or respring) and open Hidden: it must ask again. Confirm the recovery code still works.
5. **Speed:** open the app, scroll a large library, toggle the sidebar, open the viewer, and open Share with many photos selected. Check that nothing blocks the UI.
6. **Look:** check the viewer bars' translucency, hairlines, sidebar selection/hover (with a trackpad or mouse if possible), editor chips and header control. Pitch black should stay everywhere.
7. **Settings:** open Settings → Orbis Photos and the in-app gear sheet. "Unlock Timing" is gone; "Hidden Lock Behavior" explains the new rule. Version shows 1.2.1.

Crash log:

```sh
find /var/mobile/Containers/Data/Application -name orbis-crash.log 2>/dev/null
# or, if the app has no container temp path:
ls -l /tmp/orbis-crash.log 2>/dev/null
```

## Untested on device

v1.2.1 compiles, passes the shared-core tests and is statically validated, but it has **not been run on an iPad**. The Edit crash fix in particular is based on static analysis and a known iPadOS 17 Core Image/Metal issue on A10 iPads; only Nirab's test can confirm the editor now opens. Drag and drop, the new lock behavior, the compact lock UI, the speed changes and the visual changes also need a real test on the device. No timing or frame-rate measurement was possible here.

## Known simplifications

- Editor: Brilliance/Definition are Core Image approximations; positive Highlights is clamped rather than a full local tone map; Noise Reduction is a light filter. The preview renders on the CPU renderer (stable, lower memory, a little slower per slider move than Metal on a fast device).
- Internal drop targets are Favorites and user albums only; smart albums and views without a mutable PhotoKit collection are not drop targets.
- "Session" means one app process lifetime: the choice lasts until Orbis Photos is closed or terminated. Backgrounding the app does not lock Hidden.
- Recently Deleted stays a message screen and is not lock-gated; only the Hidden view is locked.
- Lock secret setup/change/remove is done in the app; the Settings app page deep-links to the lock section via `orbisphotos://lock`.
- The prefs bundle reads `lockEnabled` as a proxy for "lock secret set" because the Keychain is only reachable from the app.
- `UIActivityItemProvider` offers no progress API in the iOS 16.5 SDK; no in-sheet progress bar.
- Local Linux/Zig builds patch the prefs bundle Mach-O file type to `MH_BUNDLE`; the release build uses xcrun clang with a real `-bundle` link, so the release binary differs from a local build.

Previous releases (`orbis-photos-v1.2.0`, `orbis-photos-v1.1.0`, `orbis-photos-v1.0.1`, `orbis-photos-v1.0`, `orbis-v1.4` and earlier) and the iOS wrapper workflow are untouched.
