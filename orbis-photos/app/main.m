// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - entry point.

#import <UIKit/UIKit.h>
#import "OPAppDelegate.h"
#import "OPDiag.h"

int main(int argc, char *argv[]) {
    @autoreleasepool {
        OPDiagInstallExceptionHandler();
        OPDiagLog(@"main: start");
        int result = UIApplicationMain(argc, argv, nil, NSStringFromClass([OPAppDelegate class]));
        OPDiagLog(@"main: UIApplicationMain returned %d", result);
        return result;
    }
}
