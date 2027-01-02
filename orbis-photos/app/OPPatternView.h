// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - 3x3 / 4x4 pattern lock drawing view (touch and mouse-free iOS).

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface OPPatternView : UIView

@property (nonatomic, assign) NSInteger gridSize;   // 3 or 4
@property (nonatomic, assign) BOOL inputEnabled;
// Called with "p3:0,1,2,5" (or "p4:...") when a touch ends with 4+ dots.
@property (nonatomic, copy, nullable) void (^onPatternComplete)(NSString *pattern);

- (void)resetPattern;
- (void)shake;

@end

NS_ASSUME_NONNULL_END
