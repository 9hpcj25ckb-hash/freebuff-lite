// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - thumbnail grid (all photos or one album).

#import <UIKit/UIKit.h>
#import <Photos/Photos.h>

NS_ASSUME_NONNULL_BEGIN

@interface OPGridViewController : UIViewController

// All photos and videos in the library ("Photos" tab).
- (instancetype)initWithTitle:(NSString *)title;

// One album or smart album.
- (instancetype)initWithAssetCollection:(PHAssetCollection *)collection title:(NSString *)title;

@end

NS_ASSUME_NONNULL_END
