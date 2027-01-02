// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - app delegate.
//
// A plain app bundle registered with uicache (see the package's postinst).
// Two tabs: Photos (all photos) and Albums.

#import "OPAppDelegate.h"
#import "OPAlbumsViewController.h"
#import "OPGridViewController.h"
#import "OPUtil.h"
#import "OPDiag.h"

@implementation OPAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    (void)application;
    (void)launchOptions;
    OPDiagLog(@"application:didFinishLaunching: start");

    // Remove files left over from an earlier share, so /tmp does not grow.
    OPCleanupShareTmp();

    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];

    OPGridViewController *photos = [[OPGridViewController alloc] initWithTitle:@"Photos"];
    UINavigationController *photosNav = [[UINavigationController alloc] initWithRootViewController:photos];
    photosNav.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"Photos"
                                                         image:[UIImage systemImageNamed:@"photo"]
                                                 selectedImage:[UIImage systemImageNamed:@"photo.fill"]];

    OPAlbumsViewController *albums = [[OPAlbumsViewController alloc] init];
    UINavigationController *albumsNav = [[UINavigationController alloc] initWithRootViewController:albums];
    albumsNav.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"Albums"
                                                        image:[UIImage systemImageNamed:@"rectangle.stack"]
                                                selectedImage:[UIImage systemImageNamed:@"rectangle.stack.fill"]];

    UITabBarController *tabs = [[UITabBarController alloc] init];
    tabs.viewControllers = @[photosNav, albumsNav];

    self.window.rootViewController = tabs;
    [self.window makeKeyAndVisible];
    OPDiagLog(@"application:didFinishLaunching: done");
    return YES;
}

@end
