// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - Photos tab root: pitch-black Finder-style sidebar on the
// left, selected library view in the main content area on the right.

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface OPRootViewController : UIViewController

- (void)op_openSettingsFocusLock:(BOOL)focusLock;

@end

NS_ASSUME_NONNULL_END
