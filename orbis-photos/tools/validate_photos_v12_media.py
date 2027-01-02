"""v1.2 media and UI feature checks for Orbis Photos: lazy share sheet, Core Image
editor, drag and drop, speed work, in-app settings and URL scheme."""
from pathlib import Path


def check_v12_media(c, root):
    app = root / "app"

    def read_app(name):
        return (app / name).read_text(encoding="utf-8")

    new_app = ("OPLockManager.h", "OPLockManager.m", "OPPatternView.h", "OPPatternView.m",
               "OPLockViewController.h", "OPLockViewController.m",
               "OPShareSupport.h", "OPShareSupport.m",
               "OPEditorModel.h", "OPEditorModel.m", "OPEditorCropView.h", "OPEditorCropView.m",
               "OPEditorViewController.h", "OPEditorViewController+Private.h",
               "OPEditorViewController.m", "OPEditorViewController+Panels.m",
               "OPSettingsViewController.h", "OPSettingsViewController+Private.h",
               "OPSettingsViewController.m", "OPSettingsViewController+Rows.m",
               "OPDragDropSupport.h", "OPDragDropSupport.m", "OPGridViewController+DragDrop.m",
               "OPRootViewController+Private.h", "OPRootViewController+Sidebar.m")
    for name in new_app:
        c.check((app / name).is_file(), "v1.2 source present: " + name)
    for rel in ("shared/OPCore.h", "shared/OPPrefs.h", "shared/OPPrefs.m", "tests/test_core.c",
                "prefs/OrbisPhotosPrefs.m", "prefs/OrbisPhotosPrefsPart1.inc",
                "prefs/OrbisPhotosPrefsPart2.inc", "prefs/OrbisPhotosPrefsPart3.inc",
                "prefs/OrbisPhotosPrefsPart4.inc", "prefs/Resources/Info.plist",
                "prefs/Preferences/OrbisPhotos.plist", "tweak/OPSpringBoardTweak.m",
                "tweak/OrbisPhotos.plist", "tools/build_photos.py", "tools/validate_photos.py",
                "tools/validate_photos_sources.py", "tools/validate_photos_v12.py"):
        c.check((root / rel).is_file(), "v1.2 file present: " + rel)
    c.check((root / "VERSION").read_text(encoding="utf-8").strip() == "1.2.2", "VERSION is 1.2.2")

    grid = "".join(read_app(name) for name in (
        "OPGridViewController.m", "OPGridViewController+Header.m", "OPGridViewController+Setup.m",
        "OPGridViewController+DataSource.m", "OPGridViewController+Loading.m",
        "OPGridViewController+Query.m", "OPGridViewController+Selection.m",
        "OPGridViewController+DragDrop.m", "OPGridSupport.m"))
    cache = read_app("OPThumbnailCache.m")
    util = read_app("OPUtil.m")
    sidebar_cell = read_app("OPSidebarView.m")
    root_vc = read_app("OPRootViewController.m")
    root_sidebar = read_app("OPRootViewController+Sidebar.m")
    root_all = root_vc + root_sidebar + read_app("OPRootViewController+Private.h")
    delegate = read_app("OPAppDelegate.m")
    albums = read_app("OPAlbumsViewController.m") + read_app("OPAlbumsViewControllerPart2.inc")
    viewer = read_app("OPViewerController.m")
    viewer_chrome = read_app("OPViewerController+Chrome.m")
    viewer_private = read_app("OPViewerController+Private.h")
    share = read_app("OPShareSupport.m") + read_app("OPShareSupportPart2.inc")
    lock_manager = read_app("OPLockManager.m")
    lock_vc = (read_app("OPLockViewController.m") + read_app("OPLockViewControllerPart2.inc")
               + read_app("OPLockViewControllerPart3.inc") + read_app("OPPatternView.m"))
    editor_model = (read_app("OPEditorModel.m") + read_app("OPEditorModelPart2.inc")
                    + read_app("OPEditorModelPart3.inc"))
    editor_vc = (read_app("OPEditorViewController.m") + read_app("OPEditorViewControllerPart2.inc")
                 + read_app("OPEditorViewControllerPart3.inc") + read_app("OPEditorViewController+Panels.m")
                 + read_app("OPEditorViewController+PanelsPart2.inc"))
    editor_all = editor_model + editor_vc + read_app("OPEditorCropView.m")
    editor_private = read_app("OPEditorViewController+Private.h")
    settings_all = (read_app("OPSettingsViewController.m") + read_app("OPSettingsViewController+Rows.m")
                    + read_app("OPSettingsViewController+Private.h") + read_app("OPSettingsViewController.h"))
    drag_support = read_app("OPDragDropSupport.m")
    grid_drag = read_app("OPGridViewController+DragDrop.m")
    prefs_all = "".join((root / "prefs" / name).read_text(encoding="utf-8") for name in (
        "OrbisPhotosPrefs.m", "OrbisPhotosPrefsPart1.inc", "OrbisPhotosPrefsPart2.inc",
        "OrbisPhotosPrefsPart3.inc", "OrbisPhotosPrefsPart4.inc"))
    tweak_all = (root / "tweak" / "OPSpringBoardTweak.m").read_text(encoding="utf-8")
    shared_all = "".join((root / "shared" / name).read_text(encoding="utf-8") for name in (
        "OPCore.h", "OPPrefs.h", "OPPrefs.m"))
    tests_c = (root / "tests" / "test_core.c").read_text(encoding="utf-8")
    ent_text = (root / "packaging" / "entitlements.plist").read_text(encoding="utf-8")

    # ---- Share sheet speed ----
    c.check("UIActivityItemProvider" in share and "OPShareItemProvider" in share
            and "- (id)item {" in share and "OPAssetExporter" in share,
            "share uses a lazy UIActivityItemProvider and OPAssetExporter")
    c.check("dispatch_get_global_queue" in share and "PHImageManager defaultManager" in share
            and "requestImageDataAndOrientationForAsset" in share and "UIActivityViewController" in share,
            "share sheet is presented at once and image export runs on a background queue")
    c.check("OPShareHelper shareAssets" in grid and "OPShareHelper shareAssets" in viewer,
            "grid and viewer use the instant share helper")
    c.check("requestImageForAsset" in share and "targetSize" in share,
            "shared images are downsized to the configured maximum size")
    c.check("OPShareHelper" in share and "OPShareHelper" in read_app("OPUtil.h"),
            "share helper is declared for the grid and viewer")

    # ---- Photo editor ----
    c.check("CIFilter" in editor_model and "CIContext" in editor_model and "CIPhotoEffect" in editor_model
            and "CIExposureAdjust" in editor_model and "CIAreaAverage" in editor_model
            and "CIVignette" in editor_model and "CITemperatureAndTint" in editor_model,
            "editor adjustments and filters use Core Image")
    for label in ("Exposure", "Brilliance", "Highlights", "Shadows", "Contrast", "Brightness",
                  "Black Point", "Saturation", "Vibrance", "Warmth", "Tint", "Sharpness",
                  "Definition", "Vignette", "Noise Reduction"):
        c.check('@"%s"' % label in editor_model, "editor adjustment: " + label)
    editor_vc_main = read_app("OPEditorViewController.m")
    c.check("OPEditorSharedContext" in editor_model and "contextWithCGContext" in editor_model
            and "contextWithMTLDevice" not in editor_model and "OPEditorRenderQueue" in editor_model
            and "OPEditorRenderQueue" in editor_vc and "dispatch_async(OPEditorRenderQueue()" in editor_vc
            and "dispatch_get_global_queue" in editor_vc and "OPEditorRenderImage" in editor_model
            and "drawImage:" in editor_model and "OPEditorSharedContext();" not in editor_vc_main,
            "editor renders on a CPU CGContext Core Image surface made lazily on the render queue, never in editor open")
    c.check("editor viewDidLoad: start" in editor_vc_main and "editor vdl 1: background" in editor_vc_main
            and "editor vdl 10: chrome ready" in editor_vc_main and "editor viewDidLoad: end" in editor_vc_main
            and "editor viewDidLoad exception:" in editor_vc_main and "editor op_loadPreview exception:" in editor_vc_main
            and "OPDiagLog(@\"editor context: creating" in editor_model,
            "editor viewDidLoad logs every setup step, catches exceptions and logs Core Image context creation")
    c.check("sourceUIImage" in editor_vc and "plain photo shown" in editor_vc
            and "imageView.image = result" in editor_vc
            and "contextWithCGContext" in editor_model and "CGImageDestinationCreateWithURL" in editor_vc
            and "writeJPEGRepresentationOfImage" not in editor_vc and "createCGImage" not in editor_vc,
            "editor shows the plain PhotoKit photo first; saving renders into its own CPU bitmap and writes JPEG with ImageIO")
    c.check("op_editCurrent" in viewer and "presentedViewController" in viewer
            and "dispatch_async(dispatch_get_main_queue()" in viewer and "OPDiagLog" in viewer,
            "Edit is presented on the next main-queue turn with a double-presentation guard and logs")
    c.check("OPEditorCropView" in editor_all and "cropRect" in editor_all and "straighten" in editor_all
            and "perspectiveH" in editor_all and "perspectiveV" in editor_all
            and "quarterTurns" in editor_all and "flipHorizontal" in editor_all,
            "editor has crop, straighten, rotate, flip and perspective")
    c.check("OPEditorModeAdjust" in editor_private and "OPEditorModeFilters" in editor_private
            and "OPEditorModeCrop" in editor_private and "UISlider" in editor_vc
            and "UICollectionView" in editor_vc,
            "editor has the Photos-style Adjust / Filters / Crop tabs with sliders and filter thumbnails")
    c.check("autoEnhanceWithImage" in editor_all and "op_autoTapped" in editor_vc,
            "editor has auto-enhance")
    c.check("PHContentEditingOutput" in editor_vc and "PHContentEditingInput" in editor_vc
            and "PHAdjustmentData" in editor_vc and "creationRequestForAssetFromImageAtFileURL" in editor_vc
            and "Save Changes" in editor_vc and "Save as Copy" in editor_vc,
            "editor saves non-destructively to the photo and can save a copy")
    c.check("OPEditorViewController" in viewer and "op_editCurrent" in viewer
            and "editButton" in viewer_private and "editButton" in viewer_chrome,
            "viewer has an Edit button that opens the editor")

    # ---- Drag and drop ----
    c.check("UIDragItem" in drag_support and "NSItemProvider" in drag_support
            and "registerFileRepresentationForTypeIdentifier" in drag_support
            and "UTTypeJPEG" in drag_support and "UTTypePNG" in drag_support
            and "UTTypeQuickTimeMovie" in drag_support and "localObject" in drag_support,
            "drag items carry lazy NSItemProvider file representations and the asset id")
    setup_src = read_app("OPGridViewController+Setup.m")
    c.check("collectionView:itemsForBeginningDragSession:" in grid_drag
            and "itemsForBeginningDragSession:(id<UIDragSession>)session" in grid_drag
            and "itemsForAddingToDragSession:(id<UIDragSession>)session" in grid_drag
            and "itemsForBeginningSession:" not in grid_drag and "itemsForAddingToSession:" not in grid_drag
            and "op_selectedAssets" in grid_drag and "OPDragItemsForAssets" in grid_drag
            and "dragSessionWillBegin:" in grid_drag and "dragSessionDidEnd:" in grid_drag
            and "grid drag: begin with" in grid_drag and "grid drag: session willBegin" in grid_drag
            and "grid drag: didLift" in grid_drag,
            "grid drag delegate uses the SDK drag-session selectors, drags all selected photos in Select mode and logs willBegin/didLift")
    c.check("dragInteractionEnabled = YES" in setup_src
            and "self.collectionView.dragDelegate = (id<UICollectionViewDragDelegate>)self" in setup_src
            and "allowsSelection = YES" in setup_src and "UIDropInteraction" in setup_src,
            "collection view drag interaction is enabled with the grid as drag delegate")
    c.check("allowsSelection = YES" in read_app("OPGridViewController+Setup.m")
            and "cancelsTouchesInView" not in read_app("OPGridViewController+Setup.m")
            and "op_collectionTapped" not in grid and "op_collectionTapped" not in read_app("OPGridViewController+Private.h")
            and "didSelectItemAtIndexPath" in read_app("OPGridViewController+DataSource.m")
            and "setSelected:" in read_app("OPAssetCell.m") and "setHighlighted:" in read_app("OPAssetCell.m"),
            "grid uses native selection (no custom tap recognizer) so the drag long press can start; cells ignore system selection dimming")
    c.check("UIScrollViewDecelerationRateFast" in read_app("OPGridViewController+Setup.m") and "delaysContentTouches = NO" in read_app("OPGridViewController+Setup.m"),
            "grid scroll and taps feel snappier")
    c.check("UIDropInteractionDelegate" in sidebar_cell and "onDropAssets" in sidebar_cell
            and "canDropOnItem" in sidebar_cell and "onDropAssets" in root_sidebar
            and "OPSetFavorite" in root_sidebar,
            "sidebar rows accept photo drops (Favorites)")
    c.check("UIDropInteractionDelegate" in albums and "PHAssetCollectionChangeRequest" in albums
            and "OPSetFavorite" in albums,
            "albums list accepts drops onto user albums and Favorites")
    c.check("PHAssetCollectionChangeRequest" in grid_drag and "OPSetFavorite" in grid_drag
            and "UIDropOperationCopy" in grid_drag
            and "UIDropInteraction" in read_app("OPGridViewController+Setup.m"),
            "album and Favorites grids accept drops")
    c.check("OPSetFavorite" in util and "OPDeleteAssets" in util,
            "favorite and delete still go through PhotoKit helpers")

    # ---- Speed / smoothness ----
    c.check("prefetchAssets" in cache and "cancelPrefetch" in cache and "kOPPrefetchConcurrency" in cache
            and "applyCacheLimitFromPrefs" in cache and "OPPrefs cacheMB" in cache,
            "thumbnail cache has bounded prefetching and a preference-driven memory limit")
    c.check("op_prefetchAroundOffset" in grid and "scrollViewWillEndDragging" in grid
            and "scrollViewDidEndDecelerating" in grid and "prefetchAssets" in grid
            and "cancelPrefetch" in grid,
            "grid prefetches the next screenful while scrolling and cancels when replaced")
    c.check("OPPrefs thumbQuality" in util and "PHImageRequestOptionsDeliveryModeHighQualityFormat" in util,
            "thumbnail quality preference switches PhotoKit delivery/resize modes")
    c.check("op_preferencesChanged" in read_app("OPGridViewController.m")
            and "op_preferencesChanged" in cache,
            "grid and cache react to preference changes without respring")
    c.check("reloadFromDisk" in shared_all and "dispatch_once" in (root / "shared" / "OPPrefs.m").read_text(encoding="utf-8")
            and "dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0)" in delegate
            and "layoutIfNeeded" not in read_app("OPGridViewController+Loading.m"),
            "preferences are cached per process, launch cleanup runs off main, and grid reloads do not force a synchronous layout pass")
    c.check("UIBlurEffectStyleSystemUltraThinMaterialDark" in viewer and "OPAddHoverLift" in viewer_chrome
            and "OPAddHoverLift" in editor_all and "OPHairlineColor" in viewer
            and "UIHoverGestureRecognizer" in sidebar_cell,
            "subtle macOS chrome: translucent viewer bars, hairlines, pointer hover and press states")
    c.check("prefetchAssets" in read_app("OPThumbnailCache.h")
            and "applyCacheLimitFromPrefs" in read_app("OPThumbnailCache.h"),
            "thumbnail cache exposes prefetch and cache limit methods")

    # ---- In-app settings and URL scheme ----
    c.check("OPSettingsViewController" in root_sidebar             and "focusLockOnAppear" in root_all + settings_all
            and "UIModalPresentationFormSheet" in root_sidebar,
            "gear button opens the in-app settings sheet")
    c.check("openURL" in delegate and "orbisphotos" in delegate
            and "op_openSettingsFocusLock" in delegate and "orbisphotos" in read_app("Info.plist"),
            "orbisphotos://lock and orbisphotos://settings open in-app settings")
    c.check("Hide Sidebar" in settings_all and "Open Orbis Photos instead of Photos" in settings_all
            and "Thumbnail Quality" in settings_all and "Share Photo Size" in settings_all
            and "Lock Type" in settings_all,
            "in-app settings covers every Orbis option")
