// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - bounded in-memory thumbnail cache and PhotoKit thumbnail loader.
// Thumbnails are keyed by asset localIdentifier plus pixel size and are only
// ever requested at a cell-sized pixel target, never at full resolution.

#import <UIKit/UIKit.h>
#import <Photos/Photos.h>

NS_ASSUME_NONNULL_BEGIN

@interface OPThumbnailCache : NSObject

+ (instancetype)sharedCache;

// Key: asset localIdentifier + pixel size. Only sharp (final) thumbnails are stored.
- (nullable UIImage *)imageForAssetIdentifier:(NSString *)identifier pixelSize:(CGSize)pixelSize;
- (void)setImage:(UIImage *)image forAssetIdentifier:(NSString *)identifier pixelSize:(CGSize)pixelSize;

// One opportunistic, fast-resize request at the given pixel size. The result
// block runs on the main queue and can be called twice: first with a fast
// degraded thumbnail, then with the sharp thumbnail. It never asks for the
// full-size original, and the final image is stored in the cache.
- (PHImageRequestID)requestThumbnailForAsset:(PHAsset *)asset
                                   pixelSize:(CGSize)pixelSize
                                      result:(void (^)(UIImage * _Nullable image, BOOL degraded))result;
- (void)cancelRequest:(PHImageRequestID)requestID;

// Warms the cache for the next screenful of photos while the user scrolls.
// At most four requests run at once, already cached photos are skipped, and a
// new call replaces the previous prefetch. Safe to call from the main thread.
- (void)prefetchAssets:(NSArray<PHAsset *> *)assets pixelSize:(CGSize)pixelSize;
- (void)cancelPrefetch;

// Applies the cache size chosen in Settings (16-128 MB, default 48 MB).
- (void)applyCacheLimitFromPrefs;

- (void)clear;

@end

NS_ASSUME_NONNULL_END
