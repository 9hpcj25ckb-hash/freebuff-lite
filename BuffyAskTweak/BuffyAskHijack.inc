// BuffyAskHijack.inc
// Included by BuffyAsk.xm: app hijack.
//
// When the master switch and an app's switch are on (Settings > BuffyAsk >
// App hijack), opening that app does not launch it. SpringBoard cancels the
// launch and shows the real BuffyAsk settings screen (the principal class of
// BuffyAskPrefs.bundle, the same controller that Settings > BuffyAsk opens)
// full screen in its own window. A Done button closes it and returns to the
// home screen. If anything fails, the launch is not cancelled and the app
// opens normally.
//
// The window sits at UIWindowLevelAlert + 1, above the iPad dock, the status
// bar and alerts, so the dock can never draw over the menu or take its taps.
//
// Settings come from the shared NSUserDefaults suite com.nirab.buffyasktweak:
//   hijackEnabled (BOOL), hijackedBundleIDs (NSArray<NSString *>).

#import <objc/runtime.h>
#import <dlfcn.h>
#import "shared/BuffyAskHijackCore.h"

static NSString * const kPrefHijackEnabled = @"hijackEnabled";
static NSString * const kPrefHijackedApps  = @"hijackedBundleIDs";
static NSString * const kHijackController  = @"BuffyAskPrefsListController";
static NSString * const kHijackPrefsBundle = @"BuffyAskPrefs.bundle";
static NSString * const kHijackPrefsExe    = @"BuffyAskPrefs";

// Guards. All hijack work runs on the main thread.
static BOOL sHijackInDecision = NO;        // inside BAHijackInterceptLaunch
static BOOL sHijackPresenting = NO;        // inside BAHijackPresentMenu
static BOOL sHijackPrefsReady = NO;        // Preferences.framework + bundle loaded
static BOOL sHijackPrefsFailed = NO;       // loading failed before; do not retry
static CFAbsoluteTime sHijackLastFailure = 0;
static UIWindow *sHijackWindow = nil;
static UINavigationController *sHijackNav = nil;

@interface BuffyAskHijackPresenter : NSObject
+ (instancetype)shared;
- (void)closeTapped;
@end

#pragma mark - Hijack settings

static BOOL BAHijackMasterEnabled(void) {
    BOOL enabled = NO;
    @try {
        NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:kDefaultsSuite];
        id stored = [defaults objectForKey:kPrefHijackEnabled];
        if ([stored isKindOfClass:[NSNumber class]]) enabled = [(NSNumber *)stored boolValue];
    } @catch (NSException *exception) {
        enabled = NO;
    }
    return enabled;
}

static NSArray<NSString *> *BAHijackedBundleIDs(void) {
    NSMutableArray<NSString *> *ids = [NSMutableArray array];
    @try {
        NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:kDefaultsSuite];
        id stored = [defaults objectForKey:kPrefHijackedApps];
        if ([stored isKindOfClass:[NSArray class]]) {
            for (id item in (NSArray *)stored) {
                if (![item isKindOfClass:[NSString class]]) continue;
                NSString *bundleID = [(NSString *)item stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
                if (bundleID.length > 0 && ![ids containsObject:bundleID]) [ids addObject:bundleID];
            }
        }
    } @catch (NSException *exception) {
        // No list: nothing is hijacked.
    }
    return [ids copy];
}

static BOOL BAHijackShouldInterceptBundle(NSString *bundleID) {
    if (![bundleID isKindOfClass:[NSString class]] || bundleID.length == 0) return NO;
    const char *bid = bundleID.UTF8String;
    if (BAHijackIsProtectedBundle(bid)) return NO;
    if (!BAHijackMasterEnabled()) return NO;
    NSArray<NSString *> *ids = BAHijackedBundleIDs();
    for (NSString *candidate in ids) {
        const char *one[1] = { candidate.UTF8String };
        if (BAHijackShouldIntercept(bid, 1, one, 1)) return YES;
    }
    return NO;
}

#pragma mark - Loading the BuffyAsk settings screen

// Loads Preferences.framework (for PSListController) when needed, then the
// BuffyAskPrefs.bundle binary. Returns YES when the controller class exists.
static BOOL BAHijackLoadPrefs(void) {
    if (sHijackPrefsReady) return YES;
    if (sHijackPrefsFailed) return NO;

    @try {
        if (NSClassFromString(@"PSListController") == nil) {
            NSArray<NSString *> *frameworkPaths = @[
                @"/var/jb/System/Library/PrivateFrameworks/Preferences.framework/Preferences",
                @"/System/Library/PrivateFrameworks/Preferences.framework/Preferences",
            ];
            for (NSString *path in frameworkPaths) {
                if (NSClassFromString(@"PSListController") != nil) break;
                void *handle = dlopen(path.UTF8String, RTLD_NOW | RTLD_GLOBAL);
                if (handle == NULL) handle = dlopen(path.UTF8String, RTLD_LAZY | RTLD_GLOBAL);
                if (handle != NULL) {
                    BASLog("hijack: loaded Preferences from %{public}@", path);
                } else {
                    const char *reason = dlerror();
                    BASLog("hijack: Preferences not loaded from %{public}@: %{public}@", path,
                           reason ? [NSString stringWithUTF8String:reason] : @"unknown");
                }
            }
        }
        if (NSClassFromString(@"PSListController") == nil) {
            BASLog("hijack: PSListController is not available");
            sHijackPrefsFailed = YES;
            return NO;
        }

        NSArray<NSString *> *bundlePaths = @[
            @"/var/jb/Library/PreferenceBundles/BuffyAskPrefs.bundle",
            @"/Library/PreferenceBundles/BuffyAskPrefs.bundle",
        ];
        NSString *executablePath = nil;
        for (NSString *bundlePath in bundlePaths) {
            NSString *candidate = [bundlePath stringByAppendingPathComponent:kHijackPrefsExe];
            if ([[NSFileManager defaultManager] fileExistsAtPath:candidate]) {
                executablePath = candidate;
                break;
            }
        }
        if (executablePath == nil) {
            BASLog("hijack: %{public}@ not found", kHijackPrefsBundle);
            sHijackPrefsFailed = YES;
            return NO;
        }

        void *handle = dlopen(executablePath.UTF8String, RTLD_NOW | RTLD_GLOBAL);
        if (handle == NULL) {
            const char *reason = dlerror();
            BASLog("hijack: settings bundle load failed: %{public}@",
                   reason ? [NSString stringWithUTF8String:reason] : @"unknown");
            sHijackPrefsFailed = YES;
            return NO;
        }
        if (NSClassFromString(kHijackController) == nil) {
            BASLog("hijack: %{public}@ class not found after load", kHijackController);
            sHijackPrefsFailed = YES;
            return NO;
        }
        sHijackPrefsReady = YES;
        BASLog("hijack: settings bundle loaded");
        return YES;
    } @catch (NSException *exception) {
        BASLog("hijack: prefs load exception: %{public}@", exception.reason ?: @"unknown");
        sHijackPrefsFailed = YES;
        return NO;
    }
}

#pragma mark - Showing and closing the menu

static UIWindow *BAHijackCreateWindow(void) {
    UIWindowScene *windowScene = nil;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:[UIWindowScene class]]) continue;
        if (scene.activationState == UISceneActivationStateForegroundActive) {
            windowScene = (UIWindowScene *)scene;
            break;
        }
        if (windowScene == nil) windowScene = (UIWindowScene *)scene;
    }
    UIWindow *window = nil;
    if (windowScene != nil) {
        window = [[UIWindow alloc] initWithWindowScene:windowScene];
        window.frame = windowScene.coordinateSpace.bounds;
        if (CGRectIsEmpty(window.frame)) window.frame = UIScreen.mainScreen.bounds;
    } else {
        window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    }
    // Above the iPad dock, the status bar and alerts: the dock lives in a
    // SpringBoard window below alert level, so at alert level + 1 it can no
    // longer draw over the menu, cover the Done button or take its touches.
    window.windowLevel = MAX(BAHIJACK_WINDOW_LEVEL, UIWindowLevelAlert + 1.0);
    // Full screen, opaque and independent of the home screen's appearance.
    window.backgroundColor = [UIColor systemBackgroundColor];
    window.opaque = YES;
    window.clipsToBounds = YES;
    return window;
}

static void BAHijackCloseMenu(void) {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            BAHijackCloseMenu();
        });
        return;
    }
    UIWindow *window = sHijackWindow;
    sHijackWindow = nil;
    sHijackNav = nil;
    if (window == nil) return;
    [window endEditing:YES];
    window.hidden = YES;
    window.rootViewController = nil;
    // Give the key window back to SpringBoard's own home screen window. Walk
    // the window scenes instead of the deprecated UIApplication.windows and
    // pick the top window at normal level, never a higher overlay.
    UIWindow *fallback = nil;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:[UIWindowScene class]]) continue;
        UIWindowScene *windowScene = (UIWindowScene *)scene;
        for (UIWindow *candidate in windowScene.windows) {
            if (candidate == window || candidate.hidden) continue;
            if (candidate.windowLevel > UIWindowLevelNormal) continue;
            if (fallback == nil || candidate.windowLevel > fallback.windowLevel) fallback = candidate;
        }
    }
    if (fallback != nil) [fallback makeKeyWindow];
    BASLog("hijack: menu closed");
}

static BOOL BAHijackPresentMenu(void) {
    if (![NSThread isMainThread]) return NO;
    if (sHijackNav != nil) return YES; // already open
    if (sHijackPresenting) return NO;
    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
    if (sHijackLastFailure > 0 && (now - sHijackLastFailure) < 2.0) return NO;

    sHijackPresenting = YES;
    BOOL shown = NO;
    @try {
        if (BAHijackLoadPrefs()) {
            Class controllerClass = NSClassFromString(kHijackController);
            id instance = controllerClass ? [[controllerClass alloc] init] : nil;
            if ([instance isKindOfClass:[UIViewController class]]) {
                UIViewController *controller = (UIViewController *)instance;
                UIWindow *window = BAHijackCreateWindow();
                if (window != nil) {
                    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:controller];
                    nav.navigationBarHidden = NO;
                    nav.modalPresentationStyle = UIModalPresentationFullScreen;
                    nav.view.backgroundColor = [UIColor systemBackgroundColor];
                    nav.view.frame = window.bounds;
                    nav.view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
                    UIBarButtonItem *done = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone
                                                                                           target:[BuffyAskHijackPresenter shared]
                                                                                           action:@selector(closeTapped)];
                    controller.navigationItem.rightBarButtonItem = done;
                    window.rootViewController = nav;
                    // Track the window before showing it, so a failure while
                    // laying it out can always be cleaned up below.
                    sHijackWindow = window;
                    sHijackNav = nav;
                    [window makeKeyAndVisible];
                    shown = YES;
                    __weak UINavigationController *weakNav = nav;
                    UIBarButtonItem *doneItem = done;
                    dispatch_async(dispatch_get_main_queue(), ^{
                        UINavigationController *strongNav = weakNav;
                        if (strongNav != nil && sHijackNav == strongNav) {
                            strongNav.navigationBarHidden = NO;
                            strongNav.topViewController.navigationItem.rightBarButtonItem = doneItem;
                        }
                    });
                    BASLog("hijack: BuffyAsk menu shown");
                }
            }
        }
    } @catch (NSException *exception) {
        BASLog("hijack: present exception: %{public}@", exception.reason ?: @"unknown");
        shown = NO;
    }
    sHijackPresenting = NO;

    if (!shown) {
        sHijackLastFailure = now;
        UIWindow *window = sHijackWindow;
        sHijackWindow = nil;
        sHijackNav = nil;
        if (window != nil) {
            window.hidden = YES;
            window.rootViewController = nil;
        }
    }
    return shown;
}

#pragma mark - Launch hook decision

// Called by every launch hook. Returns YES when the launch must be cancelled
// (the menu is on screen). Returns NO when the caller should call %orig, so
// the app opens normally when the feature is off, the bundle is not chosen,
// or the menu could not be shown.
static BOOL BAHijackInterceptLaunch(NSString *bundleID) {
    BOOL handled = NO;
    if (sHijackInDecision) return NO;
    sHijackInDecision = YES;
    @try {
        if (![NSThread isMainThread]) {
            handled = NO; // never touch UI off the main thread; let the app open
        } else if (BAHijackShouldInterceptBundle(bundleID)) {
            if (sHijackNav != nil) {
                // The menu is already on screen; keep the app closed.
                BASLog("hijack: %{public}@ blocked (menu already open)", bundleID);
                handled = YES;
            } else if (BAHijackPresentMenu()) {
                BASLog("hijack: %{public}@ blocked, showing BuffyAsk menu", bundleID);
                handled = YES;
            } else {
                BASLog("hijack: %{public}@ menu failed; launching app normally", bundleID);
                handled = NO;
            }
        }
    } @catch (NSException *exception) {
        BASLog("hijack: decision exception: %{public}@", exception.reason ?: @"unknown");
        handled = NO;
    }
    sHijackInDecision = NO;
    return handled;
}

static void BAHijackSetup(void) {
    BASLog("hijack: hooks installed (SBUIController %d, SBApplication %d, SpringBoard %d)",
           objc_getClass("SBUIController") != NULL,
           objc_getClass("SBApplication") != NULL,
           objc_getClass("SpringBoard") != NULL);
}

#pragma mark - Presenter (Done button target)

@implementation BuffyAskHijackPresenter
+ (instancetype)shared {
    static BuffyAskHijackPresenter *shared;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[BuffyAskHijackPresenter alloc] init];
    });
    return shared;
}
- (void)closeTapped {
    BAHijackCloseMenu();
}
@end
