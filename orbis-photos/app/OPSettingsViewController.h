// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - in-app settings screen. Shows the same shared preferences as
// the Settings app page (suite com.nirab.orbisphotos). Every change is written
// at once and needs no respring. Hidden album lock secrets live in the app's
// Keychain, so lock setup, change and removal happen here in the app.

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface OPSettingsViewController : UIViewController

// Set YES when opened from the Settings app page (orbisphotos://lock) to jump
// to the Hidden Album Lock section.
@property (nonatomic, assign) BOOL focusLockOnAppear;

@end

NS_ASSUME_NONNULL_END
