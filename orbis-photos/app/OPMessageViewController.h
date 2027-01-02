// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - pitch-black message screen for sidebar views that PhotoKit
// does not provide (For You, People, Imports, Duplicates, Recently Deleted).

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface OPMessageViewController : UIViewController

- (instancetype)initWithTitle:(NSString *)title symbol:(NSString *)symbol message:(NSString *)message;

@end

NS_ASSUME_NONNULL_END
