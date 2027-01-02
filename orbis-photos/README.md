# Orbis Photos

Orbis Photos is a small, fast Photos app for Nirab's iPad. It is a new,
separate component of this repository. It does not change the Freebuff Lite
wrapper, Orbis Grove, Buffy Ask, or any other part.

| | |
| --- | --- |
| Device | iPad 6th generation (iPad7,6), iPadOS 17.7.10, rootless Dopamine, 2 GB RAM |
| Package | `com.nirab.orbisphotos_1.1.0_iphoneos-arm64.deb` (`Architecture: iphoneos-arm64`) |
| Bundle | `com.nirab.orbisphotos`, app name **Orbis Photos**, executable `OrbisPhotos` |
| Install path | `/var/jb/Applications/OrbisPhotos.app` |
| Built with | Objective-C, UIKit, PhotoKit (Apple system frameworks only) |
| License | GPL-3.0-or-later (`LICENSE`, `NOTICE`) |
| State | Version 1.1.0: Photos-style sidebar layout, pitch-black UI, sharp fast cached thumbnails. Compiled and statically checked; not yet tested on an iPad. |

## Features

- **Photos tab:** Finder-style black sidebar plus a Photos-style main area.
  - Sidebar: **Library**, **For You**, **People**, **Places**, **Favorites**,
    **Recents**, **Search**, **Utilities** (Imports, Duplicates, Hidden,
    Recently Deleted), **Media Types** (Videos, Live Photos, Screenshots,
    Slo-mo, Time-lapse, Panoramas), **Shared Albums**. Blue rounded selection
    pill, SF Symbol icons, hairline dividers, true black background.
  - Main area: large date header ("30 Dec 2026"), segmented row **Years /
    Months / Days / All Photos**, dense grid (4 columns portrait, 6 landscape).
  - Real PhotoKit views: Library, Places (location), Favorites, Recents,
    Hidden, media types, Shared Albums. For You, People, Imports, Duplicates
    and Recently Deleted show a short message because PhotoKit does not
    provide them.
- **Albums tab:** Favorites, Videos, Live Photos, Screenshots, Slo-mo,
  Time-lapse and Panoramas, plus your own albums. Black list, Finder-like
  section titles, one small poster thumbnail per row.
- **Viewer:** tap a photo to open it full screen. Swipe left or right. Pinch
  or double-tap to zoom (up to 4x). Tap once to hide or show the bars.
- **Video:** tap the play button. The system player plays the video. Tap Done
  to go back.
- **Favorite and delete:** heart button in the viewer; Favorite and Delete in
  Select mode. PhotoKit shows its own confirmation prompt.
- **Select many:** Select, tap photos, then Share, Favorite, or Delete.
  Select All and Deselect All.
- **Share / Open in:** the system share sheet (Save to Files, AirDrop, other
  apps). Photos are copied to a temp file off the main thread; videos stream
  to disk in chunks.
- **Info:** date, modified date, dimensions, type, duration, favorite state,
  location (if any), filename, and album count.
- **Sort:** Newest First, Oldest First. Grouping is the Years / Months / Days /
  All Photos control.
- **Search:** cheap filter by date or kind. No image analysis, no index.
- **Limited photo access:** a banner and a Manage button open the system
  limited-library picker.

### Search words

Type a year (`2025`), a month (`july`, `7`), a day (`12`), `today`,
`yesterday`, or a kind: `video`, `photo`, `favorite`, `live`, `screenshot`,
`panorama`, `hdr`, `slomo`, `timelapse`. Words combine (`july 2024 video`).
Search runs on a background queue over the loaded asset list. It never reads
image contents.

## Controls

| Where | Action | Result |
| --- | --- | --- |
| Sidebar | Tap a row | Show that library view in the main area |
| Sidebar | Search | Focus the search field |
| Header | Years / Months / Days / All Photos | Change how the grid is grouped |
| Grid | Tap a photo | Open the viewer |
| Grid | Select, then tap photos | Mark photos; toolbar shows Share, Favorite, Delete |
| Grid | Sort button | Newest First or Oldest First |
| Grid | Search field | Filter by date/kind |
| Viewer | Swipe left or right | Next or previous photo |
| Viewer | Pinch or double-tap | Zoom in or out (double-tap again to fit) |
| Viewer | Tap once | Hide or show the bars and status bar |
| Viewer | Heart | Favorite or unfavorite |
| Viewer | Share, Info, Delete | Share sheet, info sheet, delete with system prompt |
| Video | Play button | System player; Done closes it |

## How it stays light (2 GB RAM)

The low-memory patterns come from MacStatusBar&Dock's Finder: reuse cells,
cancel work that scrolls away, and list files off the main thread. See
`NOTICE` for the credit.

- **Grid thumbnails only:** `OPThumbnailCache` calls
  `PHImageManager requestImageForAsset` with the cell side in points times the
  screen scale (about 262 px portrait, 250 px landscape), AspectFill,
  `Opportunistic` + `Fast`. The grid, cell and cache never request full-size
  image data.
- **Placeholder then sharp:** each cell shows a small grey photo symbol on
  black; the fast degraded image may paint first; the sharp image replaces it.
- **Bounded cache:** one `NSCache` keyed by asset `localIdentifier` plus pixel
  size, 500 entries and 48 MB decoded cost. It is cleared on memory warnings.
  Cache hits paint at once. Album posters (112 px) share the cache.
- **Cancellation:** requests cancel on cell reuse, in `didEndDisplayingCell`,
  and before a grid reload. Album posters cancel the same way.
- **Viewer:** one image per page, requested at screen pixel size and capped
  at 2048 px on the long side. Pages that leave the screen cancel their
  request. It uses `PHImageManager.defaultManager` and never the grid cache.
- **Lists:** `PHFetchResult` is enumerated once per refresh on a background
  queue into a plain asset array. Sorting, grouping and search run off the
  main thread. A quiet refresh keeps the old grid on screen until the new
  list is ready.
- **Videos:** the grid uses a poster frame and a duration badge. Playback
  asks PhotoKit for a player item on demand.
- **Sharing:** one asset at a time. Images write data to a temp file; videos
  stream chunks with `PHAssetResourceManager`. The temp folder is removed at
  launch.
- **Albums:** counts and posters are built on a background queue; posters are
  112 px thumbnails.
- **No extra weight:** no third-party libraries, no web views, no background
  timers, no analytics, no network code of our own.

## Changes in 1.1.0

- **Photos-style layout:** persistent black sidebar (232 pt portrait, 256 pt
  landscape) and main grid; big date header that follows the top group;
  Years / Months / Days / All Photos segmented control; large in-grid date
  headers ("30 Dec 2026", "December 2026", "2026"); dense 2 pt grid with
  4 columns portrait and 6 landscape; black Photos / Albums bottom bar.
- **Finder-style sidebar:** icon rows, rounded blue selection pill, hairline
  dividers, small grey section titles, true black background. Rows: Library,
  For You, People, Places, Favorites, Recents, Search, Utilities (Imports,
  Duplicates, Hidden, Recently Deleted), Media Types (Videos, Live Photos,
  Screenshots, Slo-mo, Time-lapse, Panoramas), Shared Albums.
- **Pitch black:** all backgrounds, bars and sheets use `#000000`; text is
  white or 62% grey; dividers are 12% white hairlines; dark style is forced
  in `Info.plist` and on the window. No system grey panels.
- **Thumbnail fix:** target size matches the real cell size at screen scale;
  `Opportunistic` + `Fast` instead of `FastFormat`; in-memory `NSCache` keyed
  by asset id plus size; placeholder first, then sharp; cancel off-screen;
  cache cleared on memory warning. The old `PHCachingImageManager` window
  (`OPThumbnailWindow.*`) was removed.
- **Kept:** viewer zoom, favorite, delete, share, info, video, Select mode,
  albums, search, sort, limited-access picker, rootless ldid signing with the
  same entitlements, and the temporary launch diagnostics (`OPDiag.*`,
  `orbis-crash.log`).

### Changes in 1.0.1 (kept)

- **Launch crash fix:** in `OPGridViewController` `op_setupBanner`, the
  limited-access banner is added to `self.view` before constraints linking it
  to `self.view`.
- **Rootless signing:** `ldid-procursus` with `packaging/entitlements.plist`
  (`platform-application`, `com.apple.private.security.no-sandbox`,
  `com.apple.private.security.container-required` false,
  `com.apple.private.security.storage.AppBundles`,
  `com.apple.private.security.storage.AppDataContainers`). No
  `_CodeSignature` folder.
- **Info.plist:** `NSPhotoLibraryAddUsageDescription`.
- **Diagnostics (temporary):** `OPDiag.*` installs
  `NSSetUncaughtExceptionHandler` and writes the exception name, reason and
  `callStackSymbols` to `NSTemporaryDirectory()/orbis-crash.log` and stderr.
  Milestones: start of `main`, after `application:didFinishLaunching`,
  `OPGridViewController` `viewDidLoad` start/end, before/after
  `op_refreshAccess`, `OPRequestPhotoAccess`, and `OPAlbumsViewController`
  `viewDidLoad`. Read it over SSH with
  `find /var/mobile/Containers/Data/Application -name orbis-crash.log` (or
  check `/tmp/orbis-crash.log`).

## Install

### Filza (recommended, does not need a repo)

1. On the iPad, download the release asset
   `com.nirab.orbisphotos_1.1.0_iphoneos-arm64.deb` from the release page
   (or copy it to the iPad with SSH/SFTP).
2. Open the `.deb` in Filza (for example from Downloads) and tap **Install**.
3. Wait for the installer to finish. The postinst runs
   `/var/jb/usr/bin/uicache -p /var/jb/Applications/OrbisPhotos.app`.
4. If the icon does not show, run
   `/var/jb/usr/bin/uicache -p /var/jb/Applications/OrbisPhotos.app` in a
   root terminal, or respring.
5. Open **Orbis Photos** on the Home Screen. Allow Photos access when iPadOS
   asks.

Terminal (SSH) alternative:

```sh
scp com.nirab.orbisphotos_1.1.0_iphoneos-arm64.deb root@<ipad-ip>:/var/mobile/
ssh root@<ipad-ip> '/var/jb/usr/bin/dpkg -i /var/mobile/com.nirab.orbisphotos_1.1.0_iphoneos-arm64.deb'
```

### Sileo

Sileo does not install a single local `.deb` file directly. Use Filza for
this file. A Sileo source needs a flat repo (`Packages`, `Packages.gz`,
`Release`, `debs/` and an icon). That is not set up yet. Ask if you want it
added to GitHub Pages later.

### Updates and removal

- Install a newer `.deb` the same way. The app keeps its Photos permission
  because the bundle id stays the same.
- Remove it in Sileo's Installed list or Filza. The postrm asks uicache to
  forget the bundle; a respring also clears the icon.

### Permissions

- First launch asks for Photos access (PhotoKit). **Allow Full Access** shows
  all photos. **Select Photos…** gives limited access.
- With limited access, a banner says "Limited photo access" and has a
  **Manage** button. The button opens the system picker.
- Deletes show PhotoKit's own confirmation. Deleted items go to Recently
  Deleted.
- With limited access, only selected photos are visible and can be deleted.

## Build

### Release (GitHub Actions, macOS)

Actions → **Orbis Photos release** → Run workflow. Inputs: `tag` (default
`orbis-photos-v1.1.0`) and `title`. The workflow:

1. checks out the repository;
2. installs `ldid-procursus` with Homebrew;
3. runs `python3 orbis-photos/tools/build_photos.py --toolchain xcrun --clean`
   on `macos-15` (`xcrun --sdk iphoneos clang`, then `ldid -S
   packaging/entitlements.plist -Icom.nirab.orbisphotos`);
4. runs `validate_photos.py` on the `.deb`;
5. creates or updates the release with `--latest=false`, uploads the `.deb`,
   and prints the release URL.

The workflow is manual only, so it never overlaps with `ios.yml`.

### Local check build (Linux, Zig)

```sh
python3 orbis-photos/tools/build_photos.py --toolchain zig
python3 orbis-photos/tools/validate_photos.py \
  orbis-photos/dist/com.nirab.orbisphotos_1.1.0_iphoneos-arm64.deb
```

This needs the local toolchain in `orbis-photos/.toolchain` (`zig-bin`,
`ldid`, `sdks/iPhoneOS16.5.sdk`). It is not committed (see `.gitignore`).
The local build is for compile and package checks only. Release builds come
from the macOS workflow, so the local binary and the release binary are not
byte-identical.

### Version

Edit `orbis-photos/VERSION` only. The build script writes it into
`Info.plist`, the package `control` file, and the `.deb` name.

## Files

| Path | What it is |
| --- | --- |
| `app/Info.plist` | App bundle plist (iPad only, iPadOS 15.0+, dark style, icons, Photos usage text) |
| `app/main.m`, `app/OPAppDelegate.*` | Entry point, dark appearance, two-tab window, black tab bar |
| `app/OPDiag.*` | Temporary launch diagnostics: uncaught exception handler and milestone log (`orbis-crash.log`) |
| `app/OPUtil.*` | Theme colors, access, image options, formatters, favorite/delete, share helper |
| `app/OPRootViewController.*` | Photos tab root: sidebar + content navigation, sidebar model, view mapping |
| `app/OPSidebarView.*` | Pitch-black Finder-style sidebar: title, icon rows, blue selection pill, dividers, section titles |
| `app/OPMessageViewController.*` | Black message screen for sidebar views PhotoKit does not provide |
| `app/OPThumbnailCache.*` | NSCache + PhotoKit thumbnail loader (Opportunistic + Fast, keyed by asset id and pixel size) |
| `app/OPGridViewController.*` | Grid core: lifecycle, setup, access, big date header, grouping control, cell sizing |
| `app/OPGridViewController+Private.h` | Private grid interface shared by its categories |
| `app/OPGridViewController+Header.m` | Grid header: big date title and Years / Months / Days / All Photos control |
| `app/OPGridViewController+Setup.m` | Grid setup: banner, collection view, state view, nav items, search bar |
| `app/OPGridViewController+DataSource.m` | Grid data source and layout delegate |
| `app/OPGridViewController+Loading.m` | Off-main asset loading, sorting, state view updates |
| `app/OPGridViewController+Query.m` | Grid search and sort controls |
| `app/OPGridViewController+Selection.m` | Grid selection: taps, Select mode, toolbar actions |
| `app/OPGridSupport.*` | Year/month/day sections, date header view, cheap search filter |
| `app/OPAssetCell.*` | Reused grid cell (placeholder, cached sharp thumbnail, badges, heart, select mark) |
| `app/OPAlbumsViewController.*` | Albums tab and Shared Albums list |
| `app/OPAlbumsSupport.*` | Album model and album row cell (small cached poster thumbnail) |
| `app/OPViewerController.*`, `+Private.h` | Full-screen pager, bars, favorite, delete, share, info |
| `app/OPViewerController+Chrome.m` | Viewer buttons and top/bottom bar chrome |
| `app/OPViewerController+Video.m` | Video playback and system player wrapper |
| `app/OPViewerCell.*` | One viewer page: zoom, single/double tap, spinner, play button |
| `app/OPInfoViewController.*` | Info sheet (black) |
| `app/OPStateView.*` | Loading and message view (black) |
| `packaging/control`, `postinst`, `postrm` | Debian package metadata and scripts |
| `packaging/entitlements.plist` | Rootless SpringBoard entitlements for ldid signing |
| `tools/build_photos.py` | Build script (zig or xcrun) |
| `tools/mkdeb.py` | Pure-Python `.deb` writer (ar + tar.gz + md5sums) |
| `tools/make_icon.py` | Pure-Python icon generator (named icon sizes in `ICON_SPECS`) |
| `tools/validate_photos.py` | Package validator |
| `tools/validate_photos_sources.py` | Source rule checks used by the validator |
| `LICENSE`, `NOTICE` | GPL-3.0-or-later text and third-party credit |
| `VERSION` | Package version (1.1.0) |

## What was checked, and what was not

Checked locally (Linux, Zig 0.15.1 + ldid + pure-Python packer):

- all app sources compile to an arm64 Mach-O with no errors and no warnings
  from our files;
- ldid signs the executable with identifier `com.nirab.orbisphotos` and the
  rootless entitlements in `packaging/entitlements.plist`; the package has no
  `_CodeSignature` folder;
- the `.deb` has the expected control fields, payload paths, md5sums, app
  plist, PNG icons and Mach-O checks;
- the validator (310 checks) confirms the new rules in the source: NSCache
  keyed by asset id plus pixel size with count/cost limits and memory-warning
  clear, Opportunistic + Fast thumbnails at cell side × screen scale,
  cancellation off screen, no full-size requests in the grid, viewer capped
  at 2048 px, sidebar rows and Years/Months/Days/All Photos control present,
  no system grey background colors, black backgrounds, dark style, and the
  kept diagnostics;
- `dpkg-deb` reads the package (`-I`, `-c`, `-x`).

Not yet tested on an iPad (version 1.1.0):

- install, postinst, Home Screen launch from SpringBoard, and the crash log;
- the new sidebar layout, blue selection state, big date header, Years /
  Months / Days / All Photos control, and portrait/landscape rotation;
- thumbnail sharpness, scroll speed, memory use and cache behavior on a real
  library;
- every sidebar row (Library, Places, Favorites, Recents, Hidden, media
  types, Shared Albums, Search focus, message screens);
- viewer swipe, pinch zoom, double-tap zoom and bar toggle;
- favorite and delete prompts, share sheet, video playback, info sheet;
- search, sort, album list and refresh after edits.

To test on the iPad over SSH, I need the host or IP, port, user, and a key or
password saved as a project secret (not in a file or chat). Otherwise, install
from Filza and report what works or fails.

## License and credit

GPL-3.0-or-later. Orbis Photos is a new work; its low-memory and Finder-style
patterns follow MacStatusBar&Dock (BesiktasliSeba, GPL-3.0). See `LICENSE` and
`NOTICE`. The GPL license of this folder does not change the license of other
parts of this repository.
