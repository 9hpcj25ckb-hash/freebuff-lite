// BuffyAskHijack.inc
// Included by BuffyAsk.xm: app hijack.
//
// When the master switch and an app's switch are on (Settings > BuffyAsk >
// App hijack), opening that app does not launch it. SpringBoard cancels the
// launch and shows the real BuffyAsk settings screen (the principal class of
// BuffyAskPrefs.bundle, the same controller that Settings > BuffyAsk opens)
// in its own window. If MacStatusBar&Dock windowing is active, the menu is a
// movable window (65 % of the screen, centred, with a title bar that drags it
// and a red close button). If windowing is not active, the menu is the v2.3
// full-screen view with a Done button. If anything fails, the launch is not
// cancelled and the app opens normally.
//
// The window sits at UIWindowLevelAlert + 1, above the iPad dock, the status
// bar and alerts, so the dock can never draw over the menu or take its taps.
// Closing the menu gives the key window back to the window that had it before
// the menu opened (the foreground app's window or the home screen window). It
// never launches an app itself, and the open-request path (SBMainWorkspace, see
// BuffyAskOpenGuard.xm) is filtered too, so a refused launch cannot be
// completed later by SpringBoard or by another tweak's fallback.
//
// Settings come from the shared NSUserDefaults suite com.nirab.buffyasktweak:
//   hijackEnabled (BOOL), hijackedBundleIDs (NSArray<NSString *>).
// Windowing mode comes from MacStatusBar&Dock (read only, never loaded here):
//   suite com.besiktasliseba.macstatusbar, key windowEngine
//   ("aerial", "milkyway", "zetsu" or "stagemanager"), plus its Window API V1
//   export MSBDKeyPilotHomeEnvironmentV1 from MacStatusBarCore.dylib.

#import <objc/runtime.h>
#import <dlfcn.h>
#import "shared/BuffyAskHijackCore.h"

static NSString * const kPrefHijackEnabled = @"hijackEnabled";
static NSString * const kPrefHijackedApps  = @"hijackedBundleIDs";
static NSString * const kHijackController  = @"BuffyAskPrefsListController";
static NSString * const kHijackPrefsBundle = @"BuffyAskPrefs.bundle";
static NSString * const kHijackPrefsExe    = @"BuffyAskPrefs";
static NSString * const kMSBDPrefsDomain   = @"com.besiktasliseba.macstatusbar";
static NSString * const kMSBDEngineKey     = @"windowEngine";
static NSString * const kMSBDCorePath      = @"/var/jb/usr/lib/MacStatusBarAndDock/MacStatusBarCore.dylib";
static NSString * const kMSBDHomeEnvironmentSymbol = @"MSBDKeyPilotHomeEnvironmentV1";
static const CGFloat kHijackCardRadius = 14.0;

// Guards. All hijack work runs on the main thread.
static BOOL sHijackInDecision = NO;        // inside BAHijackInterceptLaunch
static BOOL sHijackPresenting = NO;        // inside BAHijackPresentMenu
static BOOL sHijackPrefsReady = NO;        // Preferences.framework + bundle loaded
static BOOL sHijackPrefsFailed = NO;       // loading failed before; do not retry
static CFAbsoluteTime sHijackLastFailure = 0;
static UIWindow *sHijackWindow = nil;
static UINavigationController *sHijackNav = nil;
static UIWindow *sHijackPreviousKeyWindow = nil;   // key window before the menu opened
static BOOL sHijackWindowed = NO;                  // menu is a movable window (v2.4)
static NSString *sHijackBlockedBundleID = nil;     // bundle of the launch being refused
static CGRect sHijackPanStartFrame = CGRectZero;
static CGPoint sHijackPanStartTouch = CGPointZero;

@class BuffyAskHijackWindowRootController;

@interface BuffyAskHijackPresenter : NSObject
+ (instancetype)shared;
- (void)closeTapped;
- (void)titleBarPanned:(UIPanGestureRecognizer *)gesture;
@end

// Root view of the windowed menu: a rounded card with a title bar at the top
// (red close button, title) and the BuffyAsk navigation controller below it.
@interface BuffyAskHijackWindowRootController : UIViewController
@property (nonatomic, strong) UIViewController *contentController;
@property (nonatomic, strong) UIView *cardView;
@property (nonatomic, strong) UIView *titleBar;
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

#pragma mark - MacStatusBar&Dock windowing detection

// Calls MacStatusBar&Dock's Window API V1 home-environment export when its
// core library is already loaded in SpringBoard. dlopen with RTLD_NOLOAD only
// checks for the library; it never loads it. Returns 1 Home Screen, 2 App
// Switcher, 3 an app, -1 when the library or export is absent or the call
// failed, -2 when the device is locked.
static int BAHijackMSBDHomeEnvironment(void) {
    static int (*homeEnvironment)(void) = NULL;
    static void *coreHandle = NULL;
    if (homeEnvironment == NULL) {
        homeEnvironment = (int (*)(void))dlsym(RTLD_DEFAULT, kMSBDHomeEnvironmentSymbol.UTF8String);
        if (homeEnvironment == NULL) {
            if (coreHandle == NULL) {
                coreHandle = dlopen(kMSBDCorePath.UTF8String, RTLD_LAZY | RTLD_NOLOAD);
            }
            if (coreHandle != NULL) {
                homeEnvironment = (int (*)(void))dlsym(coreHandle, kMSBDHomeEnvironmentSymbol.UTF8String);
            }
        }
    }
    if (homeEnvironment == NULL) return -1;
    int environment = -1;
    @try {
        environment = homeEnvironment();
    } @catch (NSException *exception) {
        environment = -1;
    }
    return environment;
}

static NSString *BAHijackMSBDWindowEngine(void) {
    NSString *engine = nil;
    @try {
        CFStringRef value = (CFStringRef)CFPreferencesCopyValue((__bridge CFStringRef)kMSBDEngineKey,
                                                                (__bridge CFStringRef)kMSBDPrefsDomain,
                                                                kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        if (value != NULL) {
            if (CFGetTypeID(value) == CFStringGetTypeID()) engine = [(__bridge NSString *)value copy];
            CFRelease(value);
        }
    } @catch (NSException *exception) {
        engine = nil;
    }
    return engine;
}

// YES when MacStatusBar&Dock windowing is active: its core library answers the
// Window API V1 call and its windowEngine preference names a real engine.
// Anything else keeps the full-screen menu.
static BOOL BAHijackWindowingActive(void) {
    if (![NSThread isMainThread]) return NO;
    NSString *engine = BAHijackMSBDWindowEngine();
    int engineAvailable = BAHijackWindowingEngineAvailable(engine.UTF8String);
    int environment = BAHijackMSBDHomeEnvironment();
    BOOL windowed = BAHijackWindowingAvailable(engineAvailable, environment) ? YES : NO;
    BASLog("hijack: windowing check engine=%{public}@ (usable %d) homeEnvironment %d -> %{public}@",
           engine.length > 0 ? engine : @"(unset)", engineAvailable, environment,
           windowed ? @"windowed" : @"full screen");
    return windowed;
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

// The window that is key before the menu opens (the foreground app's window or
// the home screen window). nil when no window reports key.
static UIWindow *BAHijackCurrentKeyWindow(void) {
    UIWindow *key = nil;
    @try {
        for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
            if (![scene isKindOfClass:[UIWindowScene class]]) continue;
            for (UIWindow *candidate in ((UIWindowScene *)scene).windows) {
                if (candidate.hidden) continue;
                if (candidate.windowLevel >= BAHIJACK_WINDOW_LEVEL) continue;
                if (candidate.isKeyWindow) {
                    key = candidate;
                    break;
                }
            }
            if (key != nil) break;
        }
    } @catch (NSException *exception) {
        key = nil;
    }
    return key;
}

// The scene of the previous key window comes first, so the menu opens in the
// scene that is already showing the foreground app (or the home screen) and
// never activates another scene. Falls back to the foreground-active scene,
// then to any window scene.
static UIWindowScene *BAHijackPreferredWindowScene(UIWindow *previousKeyWindow) {
    UIWindowScene *first = nil;
    if (previousKeyWindow.windowScene != nil) return previousKeyWindow.windowScene;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:[UIWindowScene class]]) continue;
        if (scene.activationState == UISceneActivationStateForegroundActive) return (UIWindowScene *)scene;
        if (first == nil) first = (UIWindowScene *)scene;
    }
    return first;
}

// Creates the menu window. *outWindowed is YES for the v2.4 movable window
// (MacStatusBar&Dock windowing active and a usable frame), NO for the v2.3
// full-screen menu (fallback).
static UIWindow *BAHijackCreateWindow(BOOL *outWindowed) {
    if (outWindowed) *outWindowed = NO;
    BOOL windowed = BAHijackWindowingActive();
    UIWindowScene *windowScene = BAHijackPreferredWindowScene(sHijackPreviousKeyWindow);
    UIWindow *window = nil;
    if (windowScene != nil) {
        window = [[UIWindow alloc] initWithWindowScene:windowScene];
        CGRect sceneBounds = windowScene.coordinateSpace.bounds;
        if (CGRectIsEmpty(sceneBounds)) sceneBounds = UIScreen.mainScreen.bounds;
        if (windowed) {
            double x = 0.0, y = 0.0, w = 0.0, h = 0.0;
            if (BAHijackWindowedFrame(sceneBounds.size.width, sceneBounds.size.height, &x, &y, &w, &h)) {
                window.frame = CGRectMake(x, y, w, h);
                // Same high level as the full-screen menu: above the dock.
                window.windowLevel = MAX(BAHIJACK_WINDOW_LEVEL, UIWindowLevelAlert + 1.0);
                // Clear outside the rounded card so the app behind stays visible.
                window.backgroundColor = [UIColor clearColor];
                window.opaque = NO;
                window.clipsToBounds = NO;
                window.layer.masksToBounds = NO;
                window.layer.shadowColor = [UIColor blackColor].CGColor;
                window.layer.shadowOpacity = 0.35f;
                window.layer.shadowRadius = 18.0;
                window.layer.shadowOffset = CGSizeMake(0.0, 8.0);
                if (outWindowed) *outWindowed = YES;
                return window;
            }
            BASLog("hijack: windowed frame not usable for %.0fx%.0f; using full screen",
                   sceneBounds.size.width, sceneBounds.size.height);
        }
        window.frame = sceneBounds;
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
    UIWindow *previous = sHijackPreviousKeyWindow;
    BOOL wasWindowed = sHijackWindowed;
    NSString *blocked = sHijackBlockedBundleID;
    sHijackWindow = nil;
    sHijackNav = nil;
    sHijackPreviousKeyWindow = nil;
    sHijackWindowed = NO;
    sHijackBlockedBundleID = nil;
    if (window == nil) return;
    [window endEditing:YES];
    window.hidden = YES;
    window.rootViewController = nil;
    // Give the key window back to the window that had it before the menu
    // opened. Nothing is launched here: the foreground app (or the home
    // screen) simply stays in front.
    UIWindow *restored = nil;
    if (previous != nil && previous != window && !previous.hidden && previous.windowScene != nil) {
        [previous makeKeyWindow];
        restored = previous;
    } else {
        // Walk the window scenes instead of the deprecated UIApplication.windows
        // and pick the top window at normal level, never a higher overlay.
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
        if (fallback != nil) {
            [fallback makeKeyWindow];
            restored = fallback;
        }
    }
    BASLog("hijack: %{public}@ menu closed (blocked %{public}@), key window restored to %{public}@",
           wasWindowed ? @"windowed" : @"full-screen", blocked ?: @"(none)",
           restored ? NSStringFromClass([restored class]) : @"(none)");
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
                sHijackPreviousKeyWindow = BAHijackCurrentKeyWindow();
                BOOL windowed = NO;
                UIWindow *window = BAHijackCreateWindow(&windowed);
                if (window != nil) {
                    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:controller];
                    nav.modalPresentationStyle = UIModalPresentationFullScreen;
                    nav.view.backgroundColor = [UIColor systemBackgroundColor];
                    if (windowed) {
                        // Title bar with the red close button instead of the
                        // navigation bar and its Done button.
                        nav.navigationBarHidden = YES;
                        BuffyAskHijackWindowRootController *root = [[BuffyAskHijackWindowRootController alloc] init];
                        root.contentController = nav;
                        window.rootViewController = root;
                    } else {
                        nav.navigationBarHidden = NO;
                        nav.view.frame = window.bounds;
                        nav.view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
                        UIBarButtonItem *done = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone
                                                                                               target:[BuffyAskHijackPresenter shared]
                                                                                               action:@selector(closeTapped)];
                        controller.navigationItem.rightBarButtonItem = done;
                        window.rootViewController = nav;
                    }
                    // Track the window before showing it, so a failure while
                    // laying it out can always be cleaned up below.
                    sHijackWindow = window;
                    sHijackNav = nav;
                    sHijackWindowed = windowed;
                    [window makeKeyAndVisible];
                    shown = YES;
                    if (!windowed) {
                        __weak UINavigationController *weakNav = nav;
                        UIBarButtonItem *doneItem = controller.navigationItem.rightBarButtonItem;
                        dispatch_async(dispatch_get_main_queue(), ^{
                            UINavigationController *strongNav = weakNav;
                            if (strongNav != nil && sHijackNav == strongNav) {
                                strongNav.navigationBarHidden = NO;
                                strongNav.topViewController.navigationItem.rightBarButtonItem = doneItem;
                            }
                        });
                    }
                    BASLog("hijack: BuffyAsk menu shown (%{public}@) frame %{public}@",
                           windowed ? @"window" : @"full screen", NSStringFromCGRect(window.frame));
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
        sHijackPreviousKeyWindow = nil;
        sHijackWindowed = NO;
        if (window != nil) {
            window.hidden = YES;
            window.rootViewController = nil;
        }
    }
    return shown;
}

#pragma mark - Launch hook decision

// Answers a SpringBoard open-request result block with a failure, so a refused
// open request at SBMainWorkspace ends cleanly instead of launching the app or
// waiting forever. The block signature is read at runtime (the same way
// MacStatusBar&Dock refuses an open request on iPadOS 15-18). Returns YES when
// a failure was delivered; NO when the block was not understood (then the
// caller lets SpringBoard handle the request normally). Not static: the
// SBMainWorkspace hook in BuffyAskOpenGuard.xm calls it.
struct BAHijackBlockLiteral {
    void *isa;
    int flags;
    int reserved;
    void *invoke;
    const char **descriptor;
};

BOOL BAHijackRefuseOpenResult(id block) {
    if (block == nil) return NO;
    Class blockClass = NSClassFromString(@"NSBlock");
    if (blockClass == nil || ![block isKindOfClass:blockClass]) return NO;
    struct BAHijackBlockLiteral *literal = (__bridge struct BAHijackBlockLiteral *)block;
    if (!(literal->flags & (1 << 30))) return NO;     // no signature
    const char *sig = literal->descriptor[(literal->flags & (1 << 25)) ? 4 : 2];
    if (sig == NULL) return NO;
    NSMethodSignature *signature = nil;
    @try {
        signature = [NSMethodSignature signatureWithObjCTypes:sig];
    } @catch (NSException *exception) {
        return NO;
    }
    if (signature == nil || signature.methodReturnType == NULL || signature.methodReturnType[0] != 'v') return NO;
    NSUInteger count = signature.numberOfArguments - 1;
    NSError *error = [NSError errorWithDomain:@"com.nirab.buffyasktweak" code:1
                                     userInfo:@{ NSLocalizedDescriptionKey: @"The app was not opened." }];
    @try {
        if (count == 0) {
            ((void (^)(void))block)();
            return YES;
        }
        const char *first = [signature getArgumentTypeAtIndex:1];
        if (count == 1) {
            if (first[0] == '@') {
                ((void (^)(id))block)(error);
                return YES;
            }
            if (first[0] == 'B' || first[0] == 'c') {
                ((void (^)(BOOL))block)(NO);
                return YES;
            }
            return NO;
        }
        if (count == 2) {
            const char *second = [signature getArgumentTypeAtIndex:2];
            if ((first[0] == 'B' || first[0] == 'c') && second[0] == '@') {
                ((void (^)(BOOL, id))block)(NO, error);
                return YES;
            }
        }
    } @catch (NSException *exception) {
        return NO;
    }
    return NO;
}

// Called by every launch hook (icon taps, app launch calls and SpringBoard's
// open-request path). Returns YES when the launch must be cancelled (the menu
// is on screen or was just shown). Returns NO when the caller should call
// %orig, so the app opens normally when the feature is off, the bundle is not
// chosen, or the menu could not be shown. Not static: BuffyAskOpenGuard.xm
// calls it.
BOOL BAHijackInterceptLaunch(NSString *bundleID) {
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
                sHijackBlockedBundleID = [bundleID copy];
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
    BASLog("hijack: hooks installed (SBUIController %d, SBApplication %d, SpringBoard %d, SBMainWorkspace %d)",
           objc_getClass("SBUIController") != NULL,
           objc_getClass("SBApplication") != NULL,
           objc_getClass("SpringBoard") != NULL,
           objc_getClass("SBMainWorkspace") != NULL);
}

#pragma mark - Presenter (Done / close button / title bar drag target)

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
// Drags the windowed menu by its title bar. Touch positions are read in the
// window's superview space, which does not move with the window.
- (void)titleBarPanned:(UIPanGestureRecognizer *)gesture {
    UIWindow *window = sHijackWindow;
    if (window == nil) return;
    UIView *space = window.superview;
    if (space == nil) return;
    if (gesture.state == UIGestureRecognizerStateBegan) {
        sHijackPanStartFrame = window.frame;
        sHijackPanStartTouch = [gesture locationInView:space];
        return;
    }
    if (gesture.state != UIGestureRecognizerStateChanged) return;
    CGPoint point = [gesture locationInView:space];
    CGRect frame = sHijackPanStartFrame;
    if (frame.size.width <= 0.0 || frame.size.height <= 0.0) return;
    CGRect screen = window.windowScene.coordinateSpace.bounds;
    if (CGRectIsEmpty(screen)) screen = UIScreen.mainScreen.bounds;
    double x = frame.origin.x + (point.x - sHijackPanStartTouch.x);
    double y = frame.origin.y + (point.y - sHijackPanStartTouch.y);
    double nx = x, ny = y;
    BAHijackClampWindowOrigin(x, y, frame.size.width, frame.size.height,
                              screen.size.width, screen.size.height, &nx, &ny);
    window.frame = CGRectMake(nx, ny, frame.size.width, frame.size.height);
}
@end

@implementation BuffyAskHijackWindowRootController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor clearColor];

    _cardView = [[UIView alloc] init];
    _cardView.backgroundColor = [UIColor systemBackgroundColor];
    _cardView.layer.cornerRadius = kHijackCardRadius;
    _cardView.layer.cornerCurve = kCACornerCurveContinuous;
    _cardView.layer.masksToBounds = YES;
    [self.view addSubview:_cardView];

    if (_contentController != nil) {
        [self addChildViewController:_contentController];
        [_cardView addSubview:_contentController.view];
        [_contentController didMoveToParentViewController:self];
    }

    _titleBar = [[UIView alloc] init];
    _titleBar.backgroundColor = [UIColor secondarySystemBackgroundColor];
    [_cardView addSubview:_titleBar];

    UIView *hairline = [[UIView alloc] init];
    hairline.backgroundColor = [UIColor separatorColor];
    hairline.tag = 101;
    [_titleBar addSubview:hairline];

    UIButton *close = [UIButton buttonWithType:UIButtonTypeSystem];
    close.tag = 102;
    [close setImage:[UIImage systemImageNamed:@"xmark.circle.fill"] forState:UIControlStateNormal];
    close.tintColor = [UIColor systemRedColor];
    close.accessibilityLabel = @"Close";
    [close addTarget:[BuffyAskHijackPresenter shared] action:@selector(closeTapped) forControlEvents:UIControlEventTouchUpInside];
    [_titleBar addSubview:close];

    UILabel *title = [[UILabel alloc] init];
    title.tag = 103;
    title.text = @"BuffyAsk";
    title.font = [UIFont preferredFontForTextStyle:UIFontTextStyleHeadline];
    title.textColor = [UIColor labelColor];
    title.textAlignment = NSTextAlignmentCenter;
    title.lineBreakMode = NSLineBreakByTruncatingTail;
    [_titleBar addSubview:title];

    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:[BuffyAskHijackPresenter shared] action:@selector(titleBarPanned:)];
    pan.maximumNumberOfTouches = 1;
    [_titleBar addGestureRecognizer:pan];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGRect bounds = self.view.bounds;
    _cardView.frame = bounds;
    CGFloat barHeight = BAHIJACK_TITLEBAR_HEIGHT;
    CGFloat width = bounds.size.width;
    _titleBar.frame = CGRectMake(0.0, 0.0, width, barHeight);
    UIView *hairline = [_titleBar viewWithTag:101];
    CGFloat hairlineHeight = 1.0 / UIScreen.mainScreen.scale;
    hairline.frame = CGRectMake(0.0, barHeight - hairlineHeight, width, hairlineHeight);
    UIButton *close = (UIButton *)[_titleBar viewWithTag:102];
    close.frame = CGRectMake(2.0, 0.0, barHeight, barHeight);
    UILabel *title = (UILabel *)[_titleBar viewWithTag:103];
    title.frame = CGRectMake(barHeight, 0.0, MAX(0.0, width - 2.0 * barHeight), barHeight);
    _contentController.view.frame = CGRectMake(0.0, barHeight, width, MAX(0.0, bounds.size.height - bahHeight));

    UIWindow *window = self.view.window;
    if (window != nil) {
        window.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:bounds cornerRadius:kHijackCardRadius].CGPath;
        // After a rotation, keep the title bar on screen.
        CGRect screen = window.windowScene.coordinateSpace.bounds;
        if (CGRectIsEmpty(screen)) screen = UIScreen.mainScreen.bounds;
        CGRect frame = window.frame;
        if (frame.size.width > 0.0 && frame.size.height > 0.0) {
            double nx = frame.origin.x, ny = frame.origin.y;
            BAHijackClampWindowOrigin(frame.origin.x, frame.origin.y, frame.size.width, frame.size.height,
                                      screen.size.width, screen.size.height, &nx, &ny);
            if (nx != frame.origin.x || ny != frame.origin.y) {
                window.frame = CGRectMake(nx, ny, frame.size.width, frame.size.height);
            }
        }
    }
}

@end
