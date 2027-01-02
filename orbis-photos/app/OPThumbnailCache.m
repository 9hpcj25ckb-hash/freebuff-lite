// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - bounded in-memory thumbnail cache and PhotoKit thumbnail loader.
//
// The grid and album rows share one NSCache. A cache key is the asset
// localIdentifier plus the requested pixel size, so a rotated layout or a
// different grid density asks for its own sharp thumbnail. The cache size is
// chosen in Settings (default 48 MB, 500 entries) and is emptied on memory
// warnings. Prefetching loads the next screenful at cell size with a small
// concurrency cap so it never starves the visible cells.

#import "OPThumbnailCache.h"
#import "OPPrefs.h"
#import "OPUtil.h"

static const NSUInteger kOPPrefetchConcurrency = 4;
static const NSUInteger kOPPrefetchBatchLimit = 48;

static CGSize OPNormalizedPixelSize(CGSize size) {
    CGFloat width = ceil(size.width);
    CGFloat height = ceil(size.height);
    if (width < 1.0) width = 1.0;
    if (height < 1.0) height = 1.0;
    return CGSizeMake(width, height);
}

@interface OPThumbnailCache ()
@property (nonatomic, strong) NSCache<NSString *, UIImage *> *cache;
// Prefetch state, only touched on the main queue.
@property (nonatomic, strong) NSMutableArray<PHAsset *> *prefetchQueue;
@property (nonatomic, strong) NSMutableSet<NSNumber *> *prefetchActive;
@property (nonatomic, strong) NSMutableDictionary<NSNumber *, NSNumber *> *prefetchRequestIDs;
@property (nonatomic, assign) NSUInteger nextPrefetchToken;
@property (nonatomic, assign) NSUInteger prefetchGeneration;
@property (nonatomic, assign) CGSize prefetchPixelSize;
@end

@implementation OPThumbnailCache

+ (instancetype)sharedCache {
    static OPThumbnailCache *cache;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ cache = [OPThumbnailCache new]; });
    return cache;
}

- (instancetype)init {
    self = [super init];
    if (!self) return nil;
    _cache = [NSCache new];
    _cache.name = @"OrbisPhotos.Thumbnails";
    _cache.countLimit = 500;
    _prefetchQueue = [NSMutableArray array];
    _prefetchActive = [NSMutableSet set];
    _prefetchRequestIDs = [NSMutableDictionary dictionary];
    _nextPrefetchToken = 1;
    _prefetchGeneration = 0;
    [self applyCacheLimitFromPrefs];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(op_memoryWarning:)
                                                 name:UIApplicationDidReceiveMemoryWarningNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(op_preferencesChanged:)
                                                 name:OPPreferencesDidChangeNotification
                                               object:nil];
    return self;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)op_memoryWarning:(NSNotification *)note {
    (void)note;
    [self clear];
}

- (void)op_preferencesChanged:(NSNotification *)note {
    (void)note;
    OPRunOnMain(^{ [self applyCacheLimitFromPrefs]; });
}

- (void)applyCacheLimitFromPrefs {
    NSInteger megabytes = [OPPrefs cacheMB];
    if (megabytes < 16) megabytes = 16;
    if (megabytes > 128) megabytes = 128;
    self.cache.totalCostLimit = (NSUInteger)megabytes * 1024u * 1024u;
}

- (void)clear {
    [self.cache removeAllObjects];
    if ([NSThread isMainThread]) {
        [self cancelPrefetch];
    } else {
        __weak typeof(self) weakSelf = self;
        dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf cancelPrefetch]; });
    }
}

- (NSString *)op_keyForIdentifier:(NSString *)identifier pixelSize:(CGSize)pixelSize {
    CGSize size = OPNormalizedPixelSize(pixelSize);
    return [NSString stringWithFormat:@"%@|%.0fx%.0f", identifier, size.width, size.height];
}

- (UIImage *)imageForAssetIdentifier:(NSString *)identifier pixelSize:(CGSize)pixelSize {
    if (identifier.length == 0) return nil;
    return [self.cache objectForKey:[self op_keyForIdentifier:identifier pixelSize:pixelSize]];
}

- (void)setImage:(UIImage *)image forAssetIdentifier:(NSString *)identifier pixelSize:(CGSize)pixelSize {
    if (!image || identifier.length == 0) return;
    CGImageRef cg = image.CGImage;
    NSUInteger cost = 0;
    if (cg) {
        cost = CGImageGetBytesPerRow(cg) * CGImageGetHeight(cg);
    } else {
        CGFloat scale = image.scale > 0.0 ? image.scale : 1.0;
        cost = (NSUInteger)(image.size.width * scale * image.size.height * scale * 4.0);
    }
    if (cost == 0) cost = 1;
    [self.cache setObject:image forKey:[self op_keyForIdentifier:identifier pixelSize:pixelSize] cost:cost];
}

- (PHImageRequestID)requestThumbnailForAsset:(PHAsset *)asset
                                   pixelSize:(CGSize)pixelSize
                                      result:(void (^)(UIImage * _Nullable, BOOL))result {
    if (!asset) return PHInvalidImageRequestID;
    CGSize size = OPNormalizedPixelSize(pixelSize);
    NSString *identifier = asset.localIdentifier;
    __weak typeof(self) weakSelf = self;
    return [[PHImageManager defaultManager] requestImageForAsset:asset
                                                      targetSize:size
                                                     contentMode:PHImageContentModeAspectFill
                                                         options:OPGridImageOptions()
                                                   resultHandler:^(UIImage * _Nullable image, NSDictionary * _Nullable info) {
        if (!image) return;
        if ([info[PHImageCancelledKey] boolValue]) return;
        BOOL degraded = [info[PHImageResultIsDegradedKey] boolValue];
        if (!degraded) {
            OPThumbnailCache *strongSelf = weakSelf;
            [strongSelf setImage:image forAssetIdentifier:identifier pixelSize:size];
        }
        if (!result) return;
        OPRunOnMain(^{ result(image, degraded); });
    }];
}

- (void)cancelRequest:(PHImageRequestID)requestID {
    if (requestID == PHInvalidImageRequestID) return;
    [[PHImageManager defaultManager] cancelImageRequest:requestID];
}

#pragma mark - Prefetch

- (void)prefetchAssets:(NSArray<PHAsset *> *)assets pixelSize:(CGSize)pixelSize {
    if (![NSThread isMainThread]) {
        NSArray<PHAsset *> *copy = [assets copy];
        CGSize size = pixelSize;
        __weak typeof(self) weakSelf = self;
        dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf prefetchAssets:copy pixelSize:size]; });
        return;
    }
    [self cancelPrefetch];
    CGSize size = OPNormalizedPixelSize(pixelSize);
    self.prefetchPixelSize = size;
    for (PHAsset *asset in assets) {
        if (self.prefetchQueue.count >= kOPPrefetchBatchLimit) break;
        NSString *identifier = asset.localIdentifier;
        if (identifier.length == 0) continue;
        if ([self.cache objectForKey:[self op_keyForIdentifier:identifier pixelSize:size]]) continue;
        [self.prefetchQueue addObject:asset];
    }
    [self op_pumpPrefetch];
}

- (void)op_pumpPrefetch {
    while (self.prefetchActive.count < kOPPrefetchConcurrency && self.prefetchQueue.count > 0) {
        PHAsset *asset = self.prefetchQueue.firstObject;
        [self.prefetchQueue removeObjectAtIndex:0];
        CGSize size = self.prefetchPixelSize;
        NSString *identifier = asset.localIdentifier;
        NSUInteger generation = self.prefetchGeneration;
        NSNumber *token = @(self.nextPrefetchToken++);
        [self.prefetchActive addObject:token];
        __weak typeof(self) weakSelf = self;
        PHImageRequestID requestID =
            [[PHImageManager defaultManager] requestImageForAsset:asset
                                                        targetSize:size
                                                       contentMode:PHImageContentModeAspectFill
                                                           options:OPGridImageOptions()
                                                     resultHandler:^(UIImage * _Nullable image, NSDictionary * _Nullable info) {
            BOOL cancelled = [info[PHImageCancelledKey] boolValue];
            BOOL degraded = [info[PHImageResultIsDegradedKey] boolValue];
            if (!cancelled && degraded && image) return;
            UIImage *finalImage = cancelled ? nil : image;
            OPRunOnMain(^{
                [weakSelf op_prefetchFinishedToken:token
                                             image:finalImage
                                        identifier:identifier
                                              size:size
                                        generation:generation];
            });
        }];
        BOOL stillActive = [self.prefetchActive containsObject:token];
        if (stillActive) {
            self.prefetchRequestIDs[token] = @(requestID);
        } else {
            // The handler already ran (for example a synchronous cache hit) and
            // cleaned up; keep the finished request id out of the cancel table.
            [self.prefetchRequestIDs removeObjectForKey:token];
        }
    }
}

- (void)op_prefetchFinishedToken:(NSNumber *)token
                           image:(nullable UIImage *)image
                      identifier:(NSString *)identifier
                            size:(CGSize)size
                      generation:(NSUInteger)generation {
    if (![NSThread isMainThread]) {
        OPRunOnMain(^{
            [self op_prefetchFinishedToken:token image:image identifier:identifier size:size generation:generation];
        });
        return;
    }
    BOOL wasActive = [self.prefetchActive containsObject:token];
    [self.prefetchActive removeObject:token];
    [self.prefetchRequestIDs removeObjectForKey:token];
    if (wasActive && image && generation == self.prefetchGeneration && identifier.length > 0) {
        [self setImage:image forAssetIdentifier:identifier pixelSize:size];
    }
    [self op_pumpPrefetch];
}

- (void)cancelPrefetch {
    if (![NSThread isMainThread]) {
        __weak typeof(self) weakSelf = self;
        dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf cancelPrefetch]; });
        return;
    }
    self.prefetchGeneration++;
    [self.prefetchQueue removeAllObjects];
    NSArray<NSNumber *> *requestIDs = self.prefetchRequestIDs.allValues;
    [self.prefetchRequestIDs removeAllObjects];
    [self.prefetchActive removeAllObjects];
    for (NSNumber *requestID in requestIDs) {
        PHImageRequestID identifier = (PHImageRequestID)requestID.unsignedLongLongValue;
        if (identifier != PHInvalidImageRequestID) {
            [[PHImageManager defaultManager] cancelImageRequest:identifier];
        }
    }
}

@end
