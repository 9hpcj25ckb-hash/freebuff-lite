// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - info sheet for one photo or video.

#import <UIKit/UIKit.h>
#import <Photos/Photos.h>

NS_ASSUME_NONNULL_BEGIN

@interface OPInfoViewController : UIViewController

- (instancetype)initWithAsset:(PHAsset *)asset;

@end

NS_ASSUME_NONNULL_END
