"""Source rule checks for Orbis Photos (used by validate_photos.py).

Confirms the low-memory thumbnail rules, the Photos-style sidebar layout, the
pitch-black colors, the kept diagnostics, the GPL headers and the rootless
entitlements file.
"""
from pathlib import Path


def check_sources(c, root):
    app = root / "app"
    for name in ("OPGridViewController.m", "OPGridViewController.h", "OPGridViewController+Private.h",
                 "OPGridViewController+Header.m", "OPGridViewController+Setup.m",
                 "OPGridViewController+DataSource.m",
                 "OPGridViewController+Loading.m", "OPGridViewController+Query.m",
                 "OPGridViewController+Selection.m",
                 "OPViewerController+Private.h", "OPViewerController+Chrome.m",
                 "OPViewerController+Video.m", "OPAlbumsSupport.h", "OPAlbumsSupport.m",
                 "OPAlbumsViewController.h", "OPAlbumsViewController.m",
                 "OPGridSupport.h", "OPGridSupport.m",
                 "OPThumbnailCache.h", "OPThumbnailCache.m",
                 "OPAssetCell.h", "OPAssetCell.m", "OPViewerCell.m",
                 "OPViewerController.m", "OPUtil.m", "OPInfoViewController.m",
                 "OPStateView.m", "OPMessageViewController.h", "OPMessageViewController.m",
                 "OPSidebarView.h", "OPSidebarView.m",
                 "OPRootViewController.h", "OPRootViewController.m",
                 "OPAppDelegate.m", "OPAppDelegate.h",
                 "OPDiag.h", "OPDiag.m"):
        c.check((app / name).is_file(), "source present: " + name)
    c.check(not (app / "OPThumbnailWindow.m").exists(), "old PHCachingImageManager window removed")

    def read_app(name):
        return (app / name).read_text(encoding="utf-8")

    grid = "".join(read_app(name) for name in (
        "OPGridViewController.m", "OPGridViewController+Header.m", "OPGridViewController+Setup.m",
                 "OPGridViewController+DataSource.m",
        "OPGridViewController+Loading.m", "OPGridViewController+Query.m",
        "OPGridViewController+Selection.m", "OPGridSupport.m"))
    cell = read_app("OPAssetCell.m")
    cache = read_app("OPThumbnailCache.m")
    viewer_all = (read_app("OPViewerController.m") + read_app("OPViewerController+Video.m")
                  + read_app("OPViewerCell.m"))
    util = read_app("OPUtil.m")
    albums = (read_app("OPAlbumsViewController.m") + read_app("OPAlbumsViewControllerPart2.inc")
              + read_app("OPAlbumsSupport.m"))
    info = read_app("OPInfoViewController.m")
    sidebar_cell = read_app("OPSidebarView.m")
    root_vc = read_app("OPRootViewController.m")
    share = read_app("OPShareSupport.m")
    sidebar = (sidebar_cell + read_app("OPSidebarView.h") + root_vc
               + read_app("OPRootViewController+Sidebar.m") + read_app("OPRootViewController+Private.h"))
    delegate = read_app("OPAppDelegate.m")
    support = read_app("OPGridSupport.m")

    # Low-memory thumbnail rules (v1.1).
    c.check("PHImageManager defaultManager" not in grid, "grid does not call PHImageManager directly")
    c.check("PHImageManager defaultManager" not in cell, "grid cell does not call PHImageManager directly")
    c.check("PHImageManager defaultManager" in cache, "thumbnail cache requests through PHImageManager")
    c.check("PHCachingImageManager" not in cache and "PHCachingImageManager" not in grid,
            "no separate PHCachingImageManager cache (NSCache only)")
    c.check("requestImageDataAndOrientationForAsset" not in grid
            and "requestImageDataAndOrientationForAsset" not in cell
            and "requestImageDataAndOrientationForAsset" not in cache,
            "grid, cell and cache never request full image data")
    c.check("deliveryMode = PHImageRequestOptionsDeliveryModeOpportunistic" in util
            and "resizeMode = PHImageRequestOptionsResizeModeFast" in util,
            "grid thumbnail options use Opportunistic + Fast")
    c.check("PHImageContentModeAspectFill" in cache and "OPGridImageOptions()" in cache,
            "thumbnail request is aspect-fill with the grid thumbnail options")
    c.check("NSCache" in cache and "localIdentifier" in cache and "op_keyForIdentifier" in cache,
            "thumbnail cache is an NSCache keyed by asset localIdentifier plus size")
    c.check("countLimit" in cache and "totalCostLimit" in cache,
            "thumbnail cache has count and memory cost limits")
    c.check("UIApplicationDidReceiveMemoryWarningNotification" in cache
            and "[[OPThumbnailCache sharedCache] clear]" in grid,
            "thumbnail cache is cleared on memory warnings")
    c.check("requestImageForAsset" in cache and "cancelImageRequest" in cache,
            "thumbnail cache requests and cancels PhotoKit image requests")
    c.check("loadThumbnailWithPixelSize" in cell
            and "[cell loadThumbnailWithPixelSize:[self op_thumbnailTargetSize]]" in grid,
            "grid passes the cell pixel target size to the cell")
    c.check("op_cellSide] * scale" in grid and "displayScale" in grid,
            "thumbnail pixel size is cell side times the screen scale")
    c.check("[OPThumbnailCache sharedCache] imageForAssetIdentifier" in cell,
            "grid cell shows cached thumbnails at once")
    c.check("BOOL degraded" in cell and "placeholderView.hidden = NO" in cell,
            "grid cell shows a placeholder first, then the sharp thumbnail")
    c.check("cancelThumbnailRequest" in cell and "didEndDisplayingCell" in grid,
            "grid cancels thumbnail work on reuse and off-screen")
    c.check("OPFilterAssets" in grid and "OPBuildDisplaySections" in grid,
            "grid search filter and grouping are wired")
    c.check("MIN(2048.0" in viewer_all and "OPViewerImageOptions()" in viewer_all,
            "viewer requests screen-sized images, capped at 2048 px")
    c.check("PHImageContentModeAspectFit" in viewer_all and "cancelImageRequest" in viewer_all,
            "viewer fits the image and cancels off-screen requests")
    c.check("requestPlayerItemForVideo" in viewer_all and "AVPlayerViewController" in viewer_all,
            "video plays through the system player")
    c.check("presentLimitedLibraryPickerFromViewController" in grid
            and "presentLimitedLibraryPickerFromViewController" in albums,
            "limited photo access picker is wired in grid and albums")
    c.check("OPDeleteAssets" in util and "OPSetFavorite" in util, "favorite and delete go through PhotoKit")
    c.check("fetchAssetCollectionsContainingAsset" in info, "info sheet reads album membership")
    c.check("PHAssetResourceManager" in share and "requestDataForAssetResource" in share,
            "share streams video data to disk")

    # Photos-style UI: sidebar, grouping control, true black.
    c.check("UISegmentedControl" in grid
            and all(label in grid for label in ('@"Years"', '@"Months"', '@"Days"', '@"All Photos"')),
            "grid header has the Years / Months / Days / All Photos control")
    c.check(all(token in read_app("OPGridSupport.h") for token in (
        "OPGroupingModeYears", "OPGroupingModeMonths", "OPGroupingModeDays", "OPGroupingModeAll")),
        "grid groups photos by year, month, day or all")
    c.check('OPFixedDateFormatter(@"d MMM yyyy")' in support,
            "day headers use the 30 Dec 2026 date format")
    c.check("UITableView" in sidebar_cell and "OPSidebarCell" in sidebar_cell,
            "sidebar is a Finder-style source list")
    c.check("cornerRadius" in sidebar_cell and "systemBlueColor" in sidebar_cell,
            "sidebar has rounded blue selection pills")
    c.check("OPHairlineColor" in sidebar_cell and "OPHairlineColor" in root_vc
            and "OPHairlineColor" in delegate,
            "sidebar, root divider and bars use hairline dividers")
    for label in ("Library", "For You", "People", "Places", "Favorites", "Recents", "Search",
                  "Utilities", "Imports", "Duplicates", "Hidden", "Recently Deleted",
                  "Media Types", "Shared Albums"):
        c.check('@"%s"' % label in sidebar, "sidebar has row or section: " + label)
    c.check("setSections" in root_vc and "selectedTag" in root_vc and "OPRootViewController" in delegate,
            "root shows the sidebar with a selected row and swaps the main content")
    c.check("PHAssetCollectionSubtypeSmartAlbumVideos" in root_vc
            and "PHAssetCollectionSubtypeSmartAlbumAllHidden" in root_vc
            and "PHAssetCollectionSubtypeAlbumCloudShared" in albums,
            "sidebar media types, Hidden and Shared Albums use PhotoKit collections")
    c.check("initialMode:OPGroupingModeAll" in root_vc, "Recents opens in the flat All Photos grid")
    c.check("autoFocusSearch" in root_vc and "focusSearch" in root_vc and "focusSearch" in grid,
            "sidebar Search row focuses the search field")
    c.check("overrideUserInterfaceStyle = UIUserInterfaceStyleDark" in delegate,
            "window forces dark appearance")
    c.check("UITabBarAppearance" in delegate and 'initWithTitle:@"Photos"' in delegate
            and 'initWithTitle:@"Albums"' in delegate,
            "bottom Photos / Albums bar is kept, with a black tab bar appearance")
    c.check("UINavigationBarAppearance" in delegate and "UIToolbarAppearance" in delegate,
            "navigation and toolbar bars use the black appearance")

    # Pitch black: no system background or grey panel colors anywhere in the app.
    ui_sources = {}
    for path in sorted(list(app.glob("*.[hm]")) + list(app.glob("*.inc"))):
        ui_sources[path.name] = path.read_text(encoding="utf-8")
    banned = ("systemBackgroundColor", "secondarySystemBackgroundColor", "tertiarySystemBackgroundColor",
              "systemGroupedBackgroundColor", "secondarySystemGroupedColor",
              "secondarySystemFillColor", "tertiarySystemFillColor", "quaternarySystemFillColor",
              "systemGrayColor", "systemGray2Color", "systemGray3Color", "systemGray4Color",
              "systemGray5Color", "systemGray6Color")
    ui_text = "\n".join(ui_sources[name] for name in sorted(ui_sources) if not name.startswith("OPDiag"))
    for bad in banned:
        c.check(bad not in ui_text, "no system background/grey panel color: " + bad)
    for name in ("OPGridViewController.m", "OPSidebarView.m", "OPRootViewController.m", "OPAppDelegate.m",
                 "OPStateView.m", "OPMessageViewController.m", "OPAlbumsViewController.m",
                 "OPAlbumsSupport.m", "OPInfoViewController.m", "OPViewerController.m", "OPViewerCell.m"):
        c.check("[UIColor blackColor]" in ui_sources.get(name, ""), "true black background in " + name)

    # Diagnostics kept from v1.0.1.
    c.check("viewDidLoad: start" in read_app("OPGridViewController.m")
            and "viewDidLoad: end" in read_app("OPGridViewController.m")
            and "op_refreshAccess: before" in read_app("OPGridViewController.m")
            and "op_refreshAccess: after" in read_app("OPGridViewController.m"),
            "grid viewDidLoad and op_refreshAccess milestones are logged")
    c.check("OPDiagInstallExceptionHandler" in read_app("main.m")
            and "NSSetUncaughtExceptionHandler" in read_app("OPDiag.m")
            and "orbis-crash.log" in read_app("OPDiag.m"),
            "uncaught exception handler writes orbis-crash.log")
    c.check("OPDiagLog" in read_app("OPAlbumsViewController.m") and "OPDiagLog" in util
            and "OPDiagLog" in delegate,
            "milestone logging is present in albums and OPRequestPhotoAccess")

    # Entitlements for rootless SpringBoard launch.
    ent_path = root / "packaging" / "entitlements.plist"
    ent_text = ent_path.read_text(encoding="utf-8") if ent_path.is_file() else ""
    for key in ("platform-application", "com.apple.private.security.no-sandbox",
                "com.apple.private.security.container-required",
                "com.apple.private.security.storage.AppBundles",
                "com.apple.private.security.storage.AppDataContainers",
                "application-identifier", "keychain-access-groups"):
        c.check(key in ent_text, "entitlements file has " + key)

    # License and credit.
    license_path = root / "LICENSE"
    notice_path = root / "NOTICE"
    lic_ok = license_path.is_file() and "GNU GENERAL PUBLIC LICENSE" in license_path.read_text(encoding="utf-8") \
        and "Version 3, 29 June 2007" in license_path.read_text(encoding="utf-8")
    c.check(lic_ok, "GPL-3.0 license text is present")
    notice = notice_path.read_text(encoding="utf-8") if notice_path.is_file() else ""
    c.check("MacStatusBarAndDock" in notice and "BesiktasliSeba" in notice and "GPL-3.0-or-later" in notice,
            "NOTICE credits MacStatusBarAndDock and states GPL-3.0-or-later")

    for path in sorted(list(app.glob("*.[hm]")) + list(app.glob("*.inc"))):
        text = path.read_text(encoding="utf-8")
        c.check("SPDX-License-Identifier: GPL-3.0-or-later" in text, "GPL header in " + path.name)
    for folder, pattern in (("shared", "*.[hm]"), ("prefs", "*.inc"), ("tweak", "*.m")):
        for path in sorted((root / folder).glob(pattern)):
            text = path.read_text(encoding="utf-8")
            c.check("SPDX-License-Identifier: GPL-3.0-or-later" in text,
                    "GPL header in " + folder + "/" + path.name)
    for rel in ("prefs/OrbisPhotosPrefs.m", "tests/test_core.c"):
        text = (root / rel).read_text(encoding="utf-8")
        c.check("SPDX-License-Identifier: GPL-3.0-or-later" in text, "GPL header in " + rel)
