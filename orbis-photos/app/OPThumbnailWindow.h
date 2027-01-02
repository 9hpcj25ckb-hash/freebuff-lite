// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - bounded thumbnail caching window for the grid.
//
// Only visible cells plus half a screen and 4 items on each side are prepared
// with the shared PHCachingImageManager. Work is stopped when the window
// moves (deltas only) or leaves the screen. This follows the low-memory
// thumbnail window idea of MacStatusBar&Dock's Finder; see NOTICE.

#import <UIKit/UIKit.h>
#import <Photos/Photos.h>

NS_ASSUME_NONNULL_BEGIN

@interface OPThumbnailWindow : NSObject

// indexForIndexPath maps a collection view index path to the flat asset
// index, or NSNotFound when the path is not an asset cell.
- (void)updateWithCollectionView:(UICollectionView *)collectionView
                      flatAssets:(NSArray<PHAsset *> *)flatAssets
                indexForIndexPath:(NSUInteger (^)(NSIndexPath *indexPath))indexForIndexPath
                          target:(CGSize)target;

- (void)stopWithFlatAssets:(NSArray<PHAsset *> *)flatAssets;

@end

NS_ASSUME_NONNULL_END
