// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - bounded thumbnail caching window for the grid.

#import "OPThumbnailWindow.h"
#import "OPUtil.h"

@interface OPThumbnailWindow ()
@property (nonatomic, assign) NSRange cachedRange;
@property (nonatomic, assign) CGSize cachedTarget;
@end

@implementation OPThumbnailWindow

- (instancetype)init {
    self = [super init];
    if (!self) return nil;
    _cachedRange = NSMakeRange(NSNotFound, 0);
    _cachedTarget = CGSizeZero;
    return self;
}

- (NSArray<PHAsset *> *)op_assetsInRange:(NSRange)range from:(NSArray<PHAsset *> *)flatAssets {
    if (range.location == NSNotFound || range.length == 0 || range.location >= flatAssets.count) return @[];
    NSUInteger location = range.location;
    NSUInteger length = MIN(range.length, flatAssets.count - location);
    return [flatAssets subarrayWithRange:NSMakeRange(location, length)];
}

- (void)stopWithFlatAssets:(NSArray<PHAsset *> *)flatAssets {
    if (self.cachedRange.location != NSNotFound && self.cachedRange.length > 0) {
        NSArray<PHAsset *> *assets = [self op_assetsInRange:self.cachedRange from:flatAssets];
        if (assets.count > 0) {
            [OPThumbnailManager() stopCachingImagesForAssets:assets
                                                  targetSize:self.cachedTarget
                                                 contentMode:PHImageContentModeAspectFill
                                                     options:OPGridImageOptions()];
        }
    }
    self.cachedRange = NSMakeRange(NSNotFound, 0);
    self.cachedTarget = CGSizeZero;
}

- (void)updateWithCollectionView:(UICollectionView *)collectionView
                      flatAssets:(NSArray<PHAsset *> *)flatAssets
                indexForIndexPath:(NSUInteger (^)(NSIndexPath *indexPath))indexForIndexPath
                          target:(CGSize)target {
    NSUInteger total = flatAssets.count;
    if (!collectionView.window || collectionView.bounds.size.width <= 0.0 || total == 0 || !indexForIndexPath) {
        [self stopWithFlatAssets:flatAssets];
        return;
    }
    BOOL targetChanged = !CGSizeEqualToSize(target, self.cachedTarget);

    CGRect bounds = collectionView.bounds;
    // Half a screen ahead and behind: smooth swiping without caching the library.
    CGRect expanded = CGRectInset(bounds, 0.0, -bounds.size.height * 0.5);
    NSArray<UICollectionViewLayoutAttributes *> *attributes =
        [collectionView.collectionViewLayout layoutAttributesForElementsInRect:expanded];
    NSInteger minIndex = NSIntegerMax;
    NSInteger maxIndex = -1;
    for (UICollectionViewLayoutAttributes *attr in attributes) {
        if (attr.representedElementCategory != UICollectionElementCategoryCell) continue;
        NSUInteger index = indexForIndexPath(attr.indexPath);
        if (index == NSNotFound) continue;
        if ((NSInteger)index < minIndex) minIndex = (NSInteger)index;
        if ((NSInteger)index > maxIndex) maxIndex = (NSInteger)index;
    }
    if (maxIndex < 0) return;

    NSInteger start = MAX(0, minIndex - 4);
    NSInteger end = MIN((NSInteger)total - 1, maxIndex + 4);
    if (end < start) return;
    NSRange want = NSMakeRange((NSUInteger)start, (NSUInteger)(end - start + 1));

    if (!targetChanged && NSEqualRanges(want, self.cachedRange)) return;

    PHCachingImageManager *manager = OPThumbnailManager();
    PHImageRequestOptions *options = OPGridImageOptions();
    NSRange old = self.cachedRange;
    BOOL disjoint = (old.location == NSNotFound || NSMaxRange(want) <= old.location ||
                     want.location >= NSMaxRange(old));

    if (targetChanged || disjoint) {
        if (old.location != NSNotFound && old.length > 0) {
            NSArray<PHAsset *> *removed = [self op_assetsInRange:old from:flatAssets];
            if (removed.count > 0) {
                [manager stopCachingImagesForAssets:removed
                                         targetSize:self.cachedTarget
                                        contentMode:PHImageContentModeAspectFill
                                            options:options];
            }
        }
        NSArray<PHAsset *> *added = [self op_assetsInRange:want from:flatAssets];
        if (added.count > 0) {
            [manager startCachingImagesForAssets:added
                                      targetSize:target
                                     contentMode:PHImageContentModeAspectFill
                                         options:options];
        }
    } else {
        if (want.location < old.location) {
            NSRange add = NSMakeRange(want.location, old.location - want.location);
            NSArray<PHAsset *> *assets = [self op_assetsInRange:add from:flatAssets];
            if (assets.count > 0) {
                [manager startCachingImagesForAssets:assets
                                          targetSize:target
                                         contentMode:PHImageContentModeAspectFill
                                             options:options];
            }
        }
        if (NSMaxRange(want) > NSMaxRange(old)) {
            NSRange add = NSMakeRange(NSMaxRange(old), NSMaxRange(want) - NSMaxRange(old));
            NSArray<PHAsset *> *assets = [self op_assetsInRange:add from:flatAssets];
            if (assets.count > 0) {
                [manager startCachingImagesForAssets:assets
                                          targetSize:target
                                         contentMode:PHImageContentModeAspectFill
                                             options:options];
            }
        }
        if (old.location < want.location) {
            NSUInteger endOld = MIN(want.location, NSMaxRange(old));
            NSRange remove = NSMakeRange(old.location, endOld - old.location);
            NSArray<PHAsset *> *assets = [self op_assetsInRange:remove from:flatAssets];
            if (assets.count > 0) {
                [manager stopCachingImagesForAssets:assets
                                         targetSize:target
                                        contentMode:PHImageContentModeAspectFill
                                            options:options];
            }
        }
        if (NSMaxRange(old) > NSMaxRange(want)) {
            NSUInteger from = MAX(NSMaxRange(want), old.location);
            NSRange remove = NSMakeRange(from, NSMaxRange(old) - from);
            NSArray<PHAsset *> *assets = [self op_assetsInRange:remove from:flatAssets];
            if (assets.count > 0) {
                [manager stopCachingImagesForAssets:assets
                                         targetSize:target
                                        contentMode:PHImageContentModeAspectFill
                                            options:options];
            }
        }
    }
    self.cachedRange = want;
    self.cachedTarget = target;
}

@end
