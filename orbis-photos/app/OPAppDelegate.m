// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - app delegate.
//
// A plain app bundle registered with uicache (see the package's postinst).
// Two tabs: Photos (sidebar + grid) and Albums. Dark appearance everywhere,
// true black bars and a hairline top divider on the bottom bar.

#import "OPAppDelegate.h"
#import "OPRootViewController.h"
#import "OPAlbumsViewController.h"
#import "OPUtil.h"
#import "OPDiag.h"

@interface OPAppDelegate ()
- (void)op_configureAppearance;
@end

@implementation OPAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    (void)application;
    (void)launchOptions;
    OPDiagLog(@"application:didFinishLaunching: start");

    // Remove files left over from an earlier share, so /tmp does not grow.
    // File work runs off the main thread so launch is never blocked by it.
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        OPCleanupShareTmp();
    });

    [self op_configureAppearance];

    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    self.window.backgroundColor = [UIColor blackColor];
    self.window.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;

    OPRootViewController *photos = [[OPRootViewController alloc] init];
    photos.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"Photos"
                                                      image:[UIImage systemImageNamed:@"photo"]
                                              selectedImage:[UIImage systemImageNamed:@"photo.fill"]];

    OPAlbumsViewController *albums = [[OPAlbumsViewController alloc] init];
    UINavigationController *albumsNav = [[UINavigationController alloc] initWithRootViewController:albums];
    albumsNav.view.backgroundColor = [UIColor blackColor];
    albumsNav.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"Albums"
                                                        image:[UIImage systemImageNamed:@"rectangle.stack"]
                                                selectedImage:[UIImage systemImageNamed:@"rectangle.stack.fill"]];

    UITabBarController *tabs = [[UITabBarController alloc] init];
    tabs.viewControllers = @[photos, albumsNav];
    tabs.view.backgroundColor = [UIColor blackColor];

    self.window.rootViewController = tabs;
    [self.window makeKeyAndVisible];
    OPDiagLog(@"application:didFinishLaunching: done");
    return YES;
}

- (BOOL)application:(UIApplication *)app
            openURL:(NSURL *)url
            options:(NSDictionary<UIApplicationOpenURLOptionsKey, id> *)options {
    (void)app;
    (void)options;
    if (![url.scheme.lowercaseString isEqualToString:@"orbisphotos"]) return NO;
    NSString *host = url.host.lowercaseString ?: @"";
    if ([host isEqualToString:@"lock"] || [host isEqualToString:@"settings"]) {
        [self op_showInAppSettingsFocusLock:[host isEqualToString:@"lock"]];
        return YES;
    }
    return NO;
}

- (void)op_showInAppSettingsFocusLock:(BOOL)focusLock {
    UITabBarController *tabs = (UITabBarController *)self.window.rootViewController;
    if (![tabs isKindOfClass:[UITabBarController class]]) return;
    [tabs.viewControllers enumerateObjectsUsingBlock:^(UIViewController *controller, NSUInteger idx, BOOL *stop) {
        if ([controller isKindOfClass:[OPRootViewController class]]) {
            tabs.selectedIndex = (NSInteger)idx;
            [(OPRootViewController *)controller op_openSettingsFocusLock:focusLock];
            *stop = YES;
        }
    }];
}

- (void)op_configureAppearance {
    UIColor *black = [UIColor blackColor];
    UIColor *muted = OPMutedTextColor();
    UIColor *accent = [UIColor systemBlueColor];

    UINavigationBarAppearance *nav = [[UINavigationBarAppearance alloc] init];
    [nav configureWithOpaqueBackground];
    nav.backgroundColor = black;
    nav.shadowColor = OPHairlineColor();
    nav.titleTextAttributes = @{
        NSForegroundColorAttributeName: [UIColor whiteColor],
        NSFontAttributeName: [UIFont systemFontOfSize:17.0 weight:UIFontWeightSemibold],
    };
    UINavigationBar *navBar = [UINavigationBar appearance];
    navBar.standardAppearance = nav;
    navBar.scrollEdgeAppearance = nav;
    navBar.compactAppearance = nav;
    navBar.tintColor = accent;

    UIFont *tabFont = [UIFont systemFontOfSize:10.0 weight:UIFontWeightMedium];
    UITabBarItemAppearance *tabItem = [[UITabBarItemAppearance alloc] init];
    tabItem.normal.iconColor = muted;
    tabItem.normal.titleTextAttributes = @{
        NSForegroundColorAttributeName: muted,
        NSFontAttributeName: tabFont,
    };
    tabItem.selected.iconColor = accent;
    tabItem.selected.titleTextAttributes = @{
        NSForegroundColorAttributeName: accent,
        NSFontAttributeName: tabFont,
    };
    UITabBarAppearance *tab = [[UITabBarAppearance alloc] init];
    [tab configureWithOpaqueBackground];
    tab.backgroundColor = black;
    tab.shadowColor = OPHairlineColor();
    tab.stackedLayoutAppearance = tabItem;
    tab.inlineLayoutAppearance = tabItem;
    tab.compactInlineLayoutAppearance = tabItem;
    UITabBar *tabBar = [UITabBar appearance];
    tabBar.standardAppearance = tab;
    tabBar.scrollEdgeAppearance = tab;
    tabBar.backgroundColor = black;
    tabBar.tintColor = accent;
    tabBar.unselectedItemTintColor = muted;

    UIToolbarAppearance *tool = [[UIToolbarAppearance alloc] init];
    [tool configureWithOpaqueBackground];
    tool.backgroundColor = black;
    tool.shadowColor = OPHairlineColor();
    UIToolbar *toolbar = [UIToolbar appearance];
    toolbar.standardAppearance = tool;
    toolbar.scrollEdgeAppearance = tool;
    toolbar.compactAppearance = tool;
    toolbar.tintColor = accent;
}

@end
