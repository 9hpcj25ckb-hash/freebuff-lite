// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - full-screen photo and video viewer.

#import <UIKit/UIKit.h>
#import <Photos/Photos.h>

NS_ASSUME_NONNULL_BEGIN

@interface OPViewerController : UIViewController

// assets: the photos to swipe through (the grid's current visible order).
// initialIndex: index of the photo to show first.
// contextTitle: shown next to the back button, for example "Photos" or an album name.
- (instancetype)initWithAssets:(NSArray<PHAsset *> *)assets
                  initialIndex:(NSUInteger)initialIndex
                  contextTitle:(NSString *)contextTitle;

@end

NS_ASSUME_NONNULL_END
