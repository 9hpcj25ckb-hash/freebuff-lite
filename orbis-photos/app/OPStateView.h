// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - centered loading / message state view.

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface OPStateView : UIView

@property (nonatomic, copy, nullable) void (^onButtonTap)(void);

- (void)showLoadingWithText:(NSString *)text;
- (void)showMessage:(NSString *)text buttonTitle:(nullable NSString *)buttonTitle;

@end

NS_ASSUME_NONNULL_END
