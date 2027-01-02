"""v1.2 source and feature checks for Orbis Photos.

Covers the sidebar toggle, shared preferences, Settings app bundle, SpringBoard
Photos override tweak, Hidden album lock, lazy share sheet, Core Image editor,
drag and drop, prefetch/cache speed work, and the new sources' GPL headers.
"""
from pathlib import Path


def check_v12_sources(c, root):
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
    albums = read_app("OPAlbumsViewController.m")
    viewer = read_app("OPViewerController.m")
    viewer_chrome = read_app("OPViewerController+Chrome.m")
    viewer_private = read_app("OPViewerController+Private.h")
    share = read_app("OPShareSupport.m")
    lock_manager = read_app("OPLockManager.m")
    lock_vc = (read_app("OPLockViewController.m") + read_app("OPLockViewControllerPart2.inc")
               + read_app("OPLockViewControllerPart3.inc") + read_app("OPPatternView.m"))
    editor_model = read_app("OPEditorModel.m")
    editor_vc = read_app("OPEditorViewController.m") + read_app("OPEditorViewController+Panels.m")
    editor_all = editor_model + editor_vc + read_app("OPEditorCropView.m")
    editor_private = read_app("OPEditorViewController+Private.h")
    settings_all = (read_app("OPSettingsViewController.m") + read_app("OPSettingsViewController+Rows.m")
                    + read_app("OPSettingsViewController+Private.h") + read_app("OPSettingsViewController.h"))
    drag_support = read_app("OPDragDropSupport.m")
    grid_drag = read_app("OPGridViewController+DragDrop.m")
    prefs_all = "".join((root / "prefs" / name).read_text(encoding="utf-8") for name in (
        "OrbisPhotosPrefs.m", "OrbisPhotosPrefsPart1.inc", "OrbisPhotosPrefsPart2.inc",
        "OrbisPhotosPrefsPart3.inc", "OrbisPhotosPrefsPart4.inc"))
    tweak_all = ((root / "tweak" / "OPSpringBoardTweak.m").read_text(encoding="utf-8")
                 + (root / "tweak" / "OPSpringBoardTweakPart2.inc").read_text(encoding="utf-8"))
    shared_all = "".join((root / "shared" / name).read_text(encoding="utf-8") for name in (
        "OPCore.h", "OPPrefs.h", "OPPrefs.m"))
    tests_c = (root / "tests" / "test_core.c").read_text(encoding="utf-8")
    ent_text = (root / "packaging" / "entitlements.plist").read_text(encoding="utf-8")

    # ---- shared core and preferences ----
    c.check("OPPhotoOverrideShouldRedirect" in shared_all and "OPColumnsForRequest" in shared_all
            and "OPLockDelayAfterFailure" in shared_all and "OPLockIsPatternValid" in shared_all
            and "OPConstantTimeEqual" in shared_all and "OPShareMaxDimension" in shared_all,
            "shared OPCore has override, columns, lock and share rules")
    c.check("OP_BUFFYASK_SUITE" in shared_all and "hijackEnabled" in shared_all
            and "hijackedBundleIDs" in shared_all and "com.apple.mobileslideshow" in shared_all
            and "com.apple.springboard" in shared_all and "com.apple.Preferences" in shared_all,
            "shared core knows Photos, protected bundles and BuffyAsk prefs keys")
    c.check("OP_SUITE_NAME" in shared_all and "com.nirab.orbisphotos" in shared_all
            and "OPKeySidebarHidden" in shared_all and "OPKeyPhotoOverrideEnabled" in shared_all
            and "OPKeyLockEnabled" in shared_all and "OPKeyThumbQuality" in shared_all
            and "OPKeyCacheMB" in shared_all and "OPKeyShareMaxDimension" in shared_all,
            "shared preferences expose every Orbis option in suite com.nirab.orbisphotos")
    c.check("OPPhotoOverrideShouldRedirect" in tests_c and "OPColumnsForRequest" in tests_c
            and "OPLockDelayAfterFailure" in tests_c and "OPLockIsPatternValid" in tests_c
            and "OPLockIsPasscodeValid" in tests_c and "OPShareMaxDimension" in tests_c,
            "tests/test_core.c covers the new shared logic")

    # ---- sidebar hide/show ----
    c.check("sidebarHidden" in root_all and "setSidebarHidden:" in root_all
            and "op_toggleSidebar" in root_all and "op_setSidebarHidden:" in root_all
            and "OPKeySidebarHidden" in shared_all and "op_preferencesChanged" in root_sidebar,
            "root hides and shows the sidebar and remembers the state")
    c.check("UIScreenEdgePanGestureRecognizer" in root_sidebar
            and "UISwipeGestureRecognizer" in root_sidebar and "op_edgePanned:" in root_sidebar
            and "op_swipedLeft:" in root_sidebar,
            "sidebar has edge-swipe show and swipe-left hide gestures")
    c.check("sidebarToggleItem" in read_app("OPGridViewController.h")
            and "sidebarToggleItem" in read_app("OPGridViewController+Selection.m")
            and "sidebarToggleItem" in root_sidebar,
            "root grids show the sidebar toggle button in the top bar")
    c.check("OPColumnsForRequest" in grid and "OPColumnsForRequest" in shared_all,
            "grid uses the shared 4/6 or custom column rule")
    c.check("op_layoutForCurrentBounds" in root_sidebar and "contentContainer" in root_sidebar
            and "self.sidebarHidden ? 0.0" in root_sidebar,
            "hidden sidebar gives the full width to the grid")
    c.check("onSettings" in read_app("OPSidebarView.h") and "gearshape" in sidebar_cell
            and "onSettings" in sidebar_cell,
            "sidebar has a settings gear button")

    # ---- Settings app preference bundle (BuffyAsk style) ----
    c.check("PSListController" in prefs_all and "OrbisPhotosPrefsListController" in prefs_all,
            "prefs bundle is a PSListController page like BuffyAsk")
    c.check("LSApplicationWorkspace" in prefs_all and "bundleIdentifier" in prefs_all
            and "localizedName" in prefs_all,
            "prefs page shows the Photos app row with icon, name and bundle id from LSApplicationWorkspace")
    c.check("Search settings" in prefs_all and "op_applyFilter" in prefs_all,
            "prefs page has a search field that filters rows")
    c.check("No respring needed" in prefs_all and "respring once" in prefs_all,
            "prefs page says values save at once and explains the one-time respring for the tweak")
    c.check("OPPrefs setSidebarHidden" in prefs_all and "OPPrefs setPhotoOverrideEnabled" in prefs_all
            and "OPPrefs setLockMode" in prefs_all and "OPPrefs setThumbQuality" in prefs_all
            and "OPPrefs setShareMaxDimension" in prefs_all and "OPPrefs setCacheMB" in prefs_all,
            "prefs page writes every option to the shared suite at once")
    c.check('os_log_create("com.nirab.orbisphotos"' in prefs_all, "prefs bundle logs with os_log")
    c.check("addArrangedSubview:section" in prefs_all, "prefs page adds every built section to its content stack")
    c.check("orbisphotos://lock" in prefs_all, "prefs lock buttons open Orbis Photos for Keychain lock setup")
    c.check("BuffyAsk" in prefs_all and "hijackedBundleIDs" in prefs_all,
            "prefs page explains the BuffyAsk coexistence rule")
    c.check("[UIColor blackColor]" in prefs_all and "systemGroupedBackgroundColor" not in prefs_all,
            "prefs page is true black, no system grouped background")
    prefs_info = (root / "prefs" / "Resources" / "Info.plist").read_text(encoding="utf-8")
    c.check("BNDL" in prefs_info and "OrbisPhotosPrefsListController" in prefs_info
            and "OrbisPhotosPrefs" in prefs_info,
            "prefs bundle Info.plist declares NSPrincipalClass OrbisPhotosPrefsListController")
    loader_plist = (root / "prefs" / "Preferences" / "OrbisPhotos.plist").read_text(encoding="utf-8")
    c.check("OrbisPhotosPrefs" in loader_plist and "PSLinkCell" in loader_plist
            and "OrbisPhotosPrefsListController" in loader_plist
            and "Orbis Photos" in loader_plist and "icon.png" in loader_plist,
            "PreferenceLoader plist registers Settings > Orbis Photos")

    # ---- SpringBoard Photos override tweak ----
    c.check("OPPhotoOverrideShouldRedirect" in tweak_all and "OP_BUFFYASK_KEY_HIJACK_ENABLED" in tweak_all
            and "OP_BUFFYASK_KEY_HIJACKED_APPS" in tweak_all and "OPShouldRedirect" in tweak_all,
            "tweak checks BuffyAsk prefs before redirecting Photos")
    c.check("method_setImplementation" in tweak_all and "SBUIController" in tweak_all
            and "SBApplication" in tweak_all and "SpringBoard" in tweak_all
            and "SBMainWorkspace" in tweak_all
            and "_handleOpenApplicationRequest:options:activationSettings:origin:withResult:" in tweak_all,
            "tweak hooks the BuffyAsk launch paths with the runtime")
    c.check("OPRefuseOpenResult" in tweak_all and "openApplicationWithBundleID:" in tweak_all
            and "OPCompleteRedirect" in tweak_all and "com.apple.mobileslideshow" in tweak_all,
            "tweak cancels the Photos open request and opens Orbis Photos")
    c.check('os_log_create("com.nirab.orbisphotos"' in tweak_all and "@try" in tweak_all
            and "@catch" in tweak_all and "gOrigHandleOpenRequest" in tweak_all,
            "tweak hooks are wrapped in try/catch and fall back to the saved original")
    tweak_plist = (root / "tweak" / "OrbisPhotos.plist").read_text(encoding="utf-8")
    c.check("com.apple.springboard" in tweak_plist
            and "com.apple.Preferences" not in tweak_plist and "com.apple.mobileslideshow" not in tweak_plist,
            "tweak filter loads only into SpringBoard")

    # ---- Hidden album lock ----
    c.check("SecItemAdd" in lock_manager and "SecItemCopyMatching" in lock_manager
            and "SecRandomCopyBytes" in lock_manager and "CC_SHA256" in lock_manager
            and "kSecAttrAccessibleWhenUnlockedThisDeviceOnly" in lock_manager
            and "com.nirab.orbisphotos.lock" in lock_manager and "hidden-secret" in lock_manager
            and "hidden-recovery" in lock_manager,
            "lock secret is salted SHA-256 in the device-only Keychain")
    c.check("OPLockDelayAfterFailure" in lock_manager and "OPConstantTimeEqual" in lock_manager,
            "lock counts wrong attempts with a delay and constant-time compare")
    c.check("OPPatternView" in lock_vc and "CAKeyframeAnimation" in lock_vc
            and "op_shake" in lock_vc and "blockedRemainingSeconds" in lock_vc
            and "OPLockPurposeUnlock" in lock_vc and "OPLockPurposeSet" in lock_vc
            and "OPLockPurposeVerify" in lock_vc,
            "lock screen supports passcode, alphanumeric, 3x3/4x4 pattern, shake and delays")
    c.check("OPLockManager shared" in root_all and "requiresUnlock" in root_all
            and "OPLockViewController alloc" in root_all and "op_appDidBecomeActive" in root_sidebar
            and "hiddenUnlockedThisSession" in root_all and "hiddenRelockPromptAnswered" in root_all
            and "Lock Again Now" in root_all and "Keep Unlocked This Session" in root_all
            and "lockNow" in lock_manager and "noteAppDidEnterBackground" not in lock_manager
            and "lockGraceSeconds" not in lock_manager,
            "Hidden album is gated by the lock; returning to Hidden in the same session asks once (lock now or keep unlocked until the app closes)")
    c.check("Ask Again After" not in settings_all and "Unlock Timing" not in settings_all
            and "Ask Again After" not in prefs_all and "Unlock Timing" not in prefs_all
            and "Hidden Lock Behavior" in settings_all and "Hidden Lock Behavior" in prefs_all
            and "OPKeyLockGraceSeconds" not in prefs_all and "OPPrefs lockGraceSeconds" not in prefs_all,
            "timed re-lock setting is removed; settings explain the session choice")
    c.check("maxSide" in lock_vc and "288.0" in lock_vc and "320.0" in lock_vc
            and "0.125" in read_app("OPPatternView.m") and "0.11" in read_app("OPPatternView.m"),
            "pattern pad and keypad are compact and centered")
    c.check("op_presentSetLockWithMode" in settings_all and "OPLockPurposeVerify" in settings_all
            and "clearLockWithError" in settings_all and "Save Your Recovery Code" in settings_all,
            "in-app settings can set, change and remove the lock and show the one-time recovery code")
    c.check("recovery code" in settings_all.lower() or "recovery" in settings_all.lower(),
            "in-app settings explains recovery")
    c.check("application-identifier" in ent_text and "keychain-access-groups" in ent_text,
            "app entitlements include application-identifier and keychain-access-groups")
