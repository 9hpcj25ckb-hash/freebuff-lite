// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - bounded in-memory thumbnail cache and PhotoKit thumbnail loader.
//
// The grid and album rows share one NSCache. A cache key is the asset
// localIdentifier plus the requested pixel size, so a rotated layout or a
// different grid density asks for its own sharp thumbnail. The cache is small
// (about 48 MB, 500 entries) and is emptied on memory warnings.

#import "OPThumbnailCache.h"
#import "OPUtil.h"

static CGSize OPNormalizedPixelSize(CGSize size) {
    CGFloat width = ceil(size.width);
    CGFloat height = ceil(size.height);
    if (width < 1.0) width = 1.0;
    if (height < 1.0) height = 1.0;
    return CGSizeMake(width, height);
}

@interface OPThumbnailCache ()
@property (nonatomic, strong) NSCache<NSString *, UIImage *> *cache;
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
    // About 48 MB of decoded thumbnails on a 2 GB device. NSCache also evicts
    // objects by itself when memory is tight.
    _cache.totalCostLimit = 48 * 1024 * 1024;
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(op_memoryWarning:)
                                                 name:UIApplicationDidReceiveMemoryWarningNotification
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

- (void)clear {
    [self.cache removeAllObjects];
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

@end
