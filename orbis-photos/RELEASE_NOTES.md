# Orbis Photos v1.2.2

Fix release for Nirab's iPad (iPad 6th gen, iPadOS 17.7.10, rootless Dopamine, `/var/jb`). It fixes the two problems still open from the v1.2.1 device test. Everything else from v1.2.1 is kept, including the compact pattern/passcode lock UI that Nirab confirmed fixed.

- **Asset:** `com.nirab.orbisphotos_1.2.2_iphoneos-arm64.deb` (`Architecture: iphoneos-arm64`)
- **App:** `com.nirab.orbisphotos` in `/var/jb/Applications/OrbisPhotos.app`
- **Settings page:** `/var/jb/Library/PreferenceBundles/OrbisPhotosPrefs.bundle` + `/var/jb/Library/PreferenceLoader/Preferences/OrbisPhotos.plist` (Settings → **Orbis Photos**)
- **Photos override:** `/var/jb/Library/MobileSubstrate/DynamicLibraries/OrbisPhotos.dylib` + `OrbisPhotos.plist` (SpringBoard only)
- **Built by:** `.github/workflows/orbis-photos.yml` on `macos-15` (`xcrun --sdk iphoneos clang`, `ldid-procursus`, pure-Python `.deb` packer)
- **License:** GPL-3.0-or-later. Credit: MacStatusBar&Dock (BesiktasliSeba, GPL-3.0). See `orbis-photos/NOTICE`.
- **Docs:** [orbis-photos/README.md](https://github.com/9hpcj25ckb-hash/freebuff-lite/blob/main/orbis-photos/README.md)

## Changes in 1.2.2

### 1. Edit crash on open (viewer → editor)

The v1.2.1 device log ended at `editor viewDidLoad: start`. The only non-UIKit call in that window was `OPEditorSharedContext()`, the Core Image context prewarm. The v1.2.1 "CPU" context was not CPU on iPad: the iOS SDK header says `kCIContextUseSoftwareRenderer` applies to **macOS only** and is ignored on iOS. So v1.2.1 still created a normal GPU CIContext on the main thread inside `viewDidLoad`.

- **The editor no longer touches Core Image when it opens.** `viewDidLoad` builds the chrome, logs every step, and loads the photo from PhotoKit. The photo is shown as a plain `UIImage`. No CIContext, no filter, no render is needed to open Edit.
- **CPU Core Image surface, made on demand.** When a slider, filter, crop, Auto or Save first needs a render, the editor makes one reusable 1024×1024 RGBA8 Quartz bitmap and a `CIContext` bound to it with `+[CIContext contextWithCGContext:options:]` (the CPU/Quartz route). It is created lazily on the editor's serial render queue, never on the main thread and never during open.
- **No GPU destination anywhere in the editor.** Previews, filter thumbnails and Auto luminance use `[context drawImage:inRect:fromRect:]` into that bitmap and read the pixels back. Saving renders the full-size image into its own Quartz bitmap through a second `contextWithCGContext:` context and writes the JPEG with ImageIO (`CGImageDestinationCreateWithURL`), instead of `writeJPEGRepresentationOfImage:` / `createCGImage:`. `contextWithMTLDevice:` is not used.
- **Plain photo first, render only when needed.** With the default model (no edits yet) the preview shows the plain PhotoKit photo, so opening Edit and switching tabs never starts a render. Returning every slider to zero shows the plain photo again.
- **Nothing can throw the app out of `viewDidLoad`.** `viewDidLoad` and `op_loadPreview` are wrapped in `@try/@catch`; an unexpected exception is logged and the editor stays up.
- **Step-by-step log lines for the next test.** In `orbis-crash.log` you now see:
  `editor viewDidLoad: start` → `editor vdl 1: background` → `editor vdl 2: top bar` → `editor vdl 3: preview container` → `editor vdl 4: crop overlay` → `editor vdl 5: spinner and label` → `editor vdl 6: mode control` → `editor vdl 7: panel` → `editor vdl 8: build panels` → `editor vdl 9: panels visibility` → `editor vdl 10: chrome ready` → `editor viewDidLoad: end` → `editor op_loadPreview: start` → `editor op_loadPreview: photo arrived` → `editor op_loadPreview: plain photo shown` → `editor op_loadPreview: ready`.
  If a render is ever needed, the helper logs `editor context: creating (CPU CGContext)`, `editor context: ready (CPU CGContext)` or `editor context: unavailable`, and `editor save: rendering WxH on a CPU CGContext` for saves.

### 2. Drag and drop did not start on long press

**Root cause found.** `UICollectionViewDragDelegate`'s required Objective-C selector is `collectionView:itemsForBeginningDragSession:atIndexPath:`. v1.2.0 and v1.2.1 implemented `collectionView:itemsForBeginningSession:atIndexPath:` and `collectionView:itemsForAddingToSession:withTouchAtPoint:` — the wrong selector names. UIKit did not find the required method on the drag delegate, so it never started a drag session; the long press did nothing and the touch fell through to a tap.

- The grid now implements the real SDK selectors: `collectionView:itemsForBeginningDragSession:atIndexPath:` (required) and `collectionView:itemsForAddingToDragSession:atIndexPath:point:` (adding more photos to an existing drag), plus `collectionView:dragSessionWillBegin:` and `collectionView:dragSessionDidEnd:`.
- The collection view's built-in drag interaction is enabled (`dragInteractionEnabled = YES`, `dragDelegate = self`), so the native lift preview comes from UIKit. There is no custom long-press recognizer and no second drag interaction to compete with it.
- **Single photo:** long-press a thumbnail, it lifts, drag it out to another app (Split View), onto the **Favorites** sidebar row, onto the Favorites grid, or onto a user album (Albums list or album grid).
- **Multi-select:** in Select mode, long-press any selected photo and the whole selection drags together; dragging another selected photo adds the rest. The drag is a copy; originals stay in the library.
- **New log lines** in `orbis-crash.log`: `grid drag: begin with N item(s)`, `grid drag: session willBegin with N item(s)`, `grid drag: add touch -> N item(s)` (adding items), `grid drag: didLift and session ended`, and `grid drop: performDrop with N item(s)` at a grid drop.

### Kept from v1.2.1 (confirmed or unchanged)

- **Compact pattern and passcode lock UI** (confirmed fixed by Nirab; untouched in 1.2.2).
- Hidden lock: no timed re-lock; same-session return asks **Lock Again Now** / **Keep Unlocked This Session** once; new session always asks; recovery code and delays work as before.
- Cached preferences, lighter grid reloads, snappier sidebar, fast deceleration, launch cleanup off main.
- macOS feel: SF hierarchy, translucent viewer bars, hairlines, pointer hover lift, quieter controls; pitch black `#000000`.
- Settings app page and in-app Settings; Photos override tweak; share sheet; sidebar; albums; viewer; rootless `iphoneos-arm64` payload; `ldid` signing with no `_CodeSignature`; `OPDiag.*` → `orbis-crash.log`; GPL-3.0-or-later.

## What to check first on the iPad (v1.2.2)

1. **Edit open:** open a photo → tap **Edit**. The editor should open every time with the photo visible, no crash, no lag. If anything still fails, read the new `editor ...` lines in `orbis-crash.log` — the last line shows the exact step.
2. **Edit render:** move Exposure or another slider (the photo should change live), tap **Auto**, open **Filters** (thumbnails fill in), open **Crop** (rotate, flip, straighten). If the app stops at the first edit, the log will show `editor context: creating (CPU CGContext)` as the last line; if it shows `editor context: ready (CPU CGContext)`, rendering itself is at fault and the next log line narrows it.
3. **Save:** Done → **Save Changes** (keeps original as a version) and Done → **Save as Copy** (new photo). Both should finish and close the editor.
4. **Drag single:** in Library, long-press a photo. It should lift. Drop it on another app in Split View, onto the **Favorites** row in the sidebar, and onto a user album in the Albums tab.
5. **Drag multi:** Select → pick 3–4 photos → long-press one selected photo → drag the group onto a user album. Then repeat with one more selected photo to add it to the drag.
   If a long press still does nothing, the log should now contain `grid drag: begin with ...`. If that line is missing, the long press never reached the drag delegate. If it is present but no `grid drag: session willBegin` follows, UIKit refused the session.
6. **Quick regression:** Hidden lock pattern/passcode still compact (unchanged); Hidden re-lock question on return; Settings shows version 1.2.2.

Crash log:

```sh
find /var/mobile/Containers/Data/Application -name orbis-crash.log 2>/dev/null
# or, if the app has no container temp path:
ls -l /tmp/orbis-crash.log 2>/dev/null
```

## Untested on device

v1.2.2 compiles with no warnings from the app sources, passes the shared-core tests (64 checks), passes the static validator (617 checks) and the release `.deb` from CI passes the validator again. It has **not been run on an iPad**. The Edit fix removes Core Image from editor open entirely and moves all rendering to a CPU Quartz bitmap context; only Nirab's test can confirm that Core Image context creation works on his iPadOS 17 / A10 setup. The drag fix is based on the SDK header selector mismatch, which is a definite bug, but the lift, drops to other apps, sidebar/album drops and multi-select drag still need a real test. No timing or frame-rate measurement was possible here.

## Known simplifications

- Editor: Brilliance/Definition are Core Image approximations; positive Highlights is clamped rather than a full local tone map; Noise Reduction is a light filter. Previews render on the CPU Quartz surface at up to 1024 px and the full-size save renders into its own bitmap, so editing a very large photo uses that bitmap's memory (RGBA8, 4 bytes per pixel) for the save only.
- If the CPU Core Image context cannot be created on a device, the editor still opens and shows the photo, but sliders/filters/Save report that the editor is not available instead of producing an edit.
- Filter thumbnails are created the first time the Filters tab is opened.
- Internal drop targets are Favorites and user albums only; smart albums and views without a mutable PhotoKit collection are not drop targets.
- "Session" means one app process lifetime: the Hidden choice lasts until Orbis Photos is closed or terminated. Backgrounding the app does not lock Hidden.
- Recently Deleted stays a message screen and is not lock-gated; only the Hidden view is locked.
- Lock secret setup/change/remove is done in the app; the Settings app page deep-links to the lock section via `orbisphotos://lock`.
- The prefs bundle reads `lockEnabled` as a proxy for "lock secret set" because the Keychain is only reachable from the app.
- `UIActivityItemProvider` offers no progress API in the iOS 16.5 SDK; no in-sheet progress bar.
- Local Linux/Zig builds patch the prefs bundle Mach-O file type to `MH_BUNDLE`; the release build uses xcrun clang with a real `-bundle` link, so the release binary differs from a local build.

Previous releases (`orbis-photos-v1.2.1`, `orbis-photos-v1.2.0`, `orbis-photos-v1.1.0`, `orbis-photos-v1.0.1`, `orbis-photos-v1.0`, `orbis-v1.4` and earlier) and the iOS wrapper workflow are untouched.
