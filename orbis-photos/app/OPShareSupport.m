// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - background asset export for the share sheet and drag-and-drop.
//
// The share sheet is presented at once with one OPSShareItemProvider per asset.
// The providers are UIActivityItemProvider subclasses: UIKit calls -item later
// on a background thread after the user picks an activity. Images are fetched
// at a bounded pixel size (default 2048 px, or the original if chosen), encoded
// as JPEG (PNG for screenshots) and written to a file; videos stream to disk in
// chunks. At most two exports run at once to keep memory low on the 2 GB iPad.

#import "OPShareSupport.h"
#import "OPUtil.h"
#import "OPDiag.h"
#import "OPPrefs.h"
#import "OPCore.h"
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <ImageIO/ImageIO.h>

static NSString *OPShareRootDirectory(void) {
    return [NSTemporaryDirectory() stringByAppendingPathComponent:@"OrbisShare"];
}

void OPCleanupShareTmp(void) {
    [[NSFileManager defaultManager] removeItemAtPath:OPShareRootDirectory() error:nil];
}

static NSString *OPNewShareSessionDirectory(void) {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *root = OPShareRootDirectory();
    NSString *session = [root stringByAppendingPathComponent:[[NSUUID UUID] UUIDString]];
    [fm createDirectoryAtPath:session withIntermediateDirectories:YES attributes:nil error:nil];
    return session;
}

static NSError *OPShareError(NSString *message) {
    return [NSError errorWithDomain:@"com.nirab.orbisphotos.share" code:1
                           userInfo:@{NSLocalizedDescriptionKey: message}];
}

static NSString *OPShareExtensionForUTI(NSString *uti, NSString *fallback) {
    if (uti.length) {
        UTType *type = [UTType typeWithIdentifier:uti];
        if (type.preferredFilenameExtension.length) return type.preferredFilenameExtension;
    }
    return fallback;
}

static NSString *OPShareSafeBaseName(NSString *originalName, NSString *fallback) {
    NSString *base = [originalName.lastPathComponent stringByDeletingPathExtension];
    if (!base.length) base = fallback;
    NSCharacterSet *bad = [NSCharacterSet characterSetWithCharactersInString:@"/\\:\n\r\t"];
    base = [[base componentsSeparatedByCharactersInSet:bad] componentsJoinedByString:@"_"];
    if (!base.length) base = fallback;
    return base;
}

static dispatch_semaphore_t OPExportImageLimiter(void) {
    static dispatch_semaphore_t limiter;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ limiter = dispatch_semaphore_create(2); });
    return limiter;
}

static dispatch_semaphore_t OPExportVideoLimiter(void) {
    static dispatch_semaphore_t limiter;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ limiter = dispatch_semaphore_create(1); });
    return limiter;
}

#pragma mark - Export

static NSURL *OPExportImage(PHAsset *asset, NSString *directory,
                            NSInteger maxDimension, NSError **outError) {
    NSString *originalName = [PHAssetResource assetResourcesForAsset:asset].firstObject.originalFilename;
    NSString *fallbackName = asset.localIdentifier.length ? [[asset.localIdentifier componentsSeparatedByString:@"/"] firstObject] : @"photo";

    if (maxDimension <= 0) {
        // Original file data (keeps the original format and orientation metadata).
        PHImageRequestOptions *options = [PHImageRequestOptions new];
        options.version = PHImageRequestOptionsVersionCurrent;
        options.deliveryMode = PHImageRequestOptionsDeliveryModeHighQualityFormat;
        options.resizeMode = PHImageRequestOptionsResizeModeNone;
        options.networkAccessAllowed = YES;
        dispatch_semaphore_t semaphore = dispatch_semaphore_create(0);
        __block NSData *imageData = nil;
        __block NSString *dataUTI = nil;
        __block NSError *requestError = nil;
        __block BOOL finished = NO;
        [[PHImageManager defaultManager] requestImageDataAndOrientationForAsset:asset
                                                                         options:options
                                                                   resultHandler:^(NSData *data, NSString *uti,
                                                                                   CGImagePropertyOrientation orientation,
                                                                                   NSDictionary *info) {
            (void)orientation;
            if (finished) return;
            finished = YES;
            imageData = data;
            dataUTI = uti;
            requestError = info[PHImageErrorKey];
            dispatch_semaphore_signal(semaphore);
        }];
        dispatch_semaphore_wait(semaphore, DISPATCH_TIME_FOREVER);
        if (imageData.length == 0) {
            if (outError) *outError = requestError ?: OPShareError(@"The photo data is not available right now.");
            return nil;
        }
        NSString *extension = OPShareExtensionForUTI(dataUTI, @"jpg");
        NSString *name = [OPShareSafeBaseName(originalName, fallbackName) stringByAppendingPathExtension:extension];
        NSString *path = [directory stringByAppendingPathComponent:name];
        NSError *writeError = nil;
        if (![imageData writeToFile:path options:NSDataWritingAtomic error:&writeError]) {
            if (outError) *outError = writeError ?: OPShareError(@"The photo could not be copied.");
            return nil;
        }
        return [NSURL fileURLWithPath:path];
    }

    // Downscaled copy: PhotoKit decodes at the target size, never full size.
    PHImageRequestOptions *options = [PHImageRequestOptions new];
    options.version = PHImageRequestOptionsVersionCurrent;
    options.deliveryMode = PHImageRequestOptionsDeliveryModeHighQualityFormat;
    options.resizeMode = PHImageRequestOptionsResizeModeExact;
    options.networkAccessAllowed = YES;
    CGSize target = CGSizeMake((CGFloat)maxDimension, (CGFloat)maxDimension);
    dispatch_semaphore_t semaphore = dispatch_semaphore_create(0);
    __block UIImage *image = nil;
    __block NSError *requestError = nil;
    __block BOOL finished = NO;
    [[PHImageManager defaultManager] requestImageForAsset:asset
                                               targetSize:target
                                              contentMode:PHImageContentModeAspectFit
                                                  options:options
                                            resultHandler:^(UIImage *result, NSDictionary *info) {
        if (finished) return;
        finished = YES;
        image = result;
        requestError = info[PHImageErrorKey];
        dispatch_semaphore_signal(semaphore);
    }];
    dispatch_semaphore_wait(semaphore, DISPATCH_TIME_FOREVER);
    if (!image) {
        if (outError) *outError = requestError ?: OPShareError(@"The photo is not available right now.");
        return nil;
    }
    BOOL usePNG = (asset.mediaSubtypes & PHAssetMediaSubtypePhotoScreenshot) != 0;
    NSData *data = usePNG ? UIImagePNGRepresentation(image) : UIImageJPEGRepresentation(image, 0.85);
    if (data.length == 0) {
        if (outError) *outError = OPShareError(@"The photo could not be prepared.");
        return nil;
    }
    NSString *extension = usePNG ? @"png" : @"jpg";
    NSString *name = [OPShareSafeBaseName(originalName, fallbackName) stringByAppendingPathExtension:extension];
    NSString *path = [directory stringByAppendingPathComponent:name];
    NSError *writeError = nil;
    if (![data writeToFile:path options:NSDataWritingAtomic error:&writeError]) {
        if (outError) *outError = writeError ?: OPShareError(@"The photo could not be copied.");
        return nil;
    }
    return [NSURL fileURLWithPath:path];
}

static NSURL *OPExportVideo(PHAsset *asset, NSString *directory, NSProgress *progress, NSError **outError) {
    NSArray<PHAssetResource *> *resources = [PHAssetResource assetResourcesForAsset:asset];
    PHAssetResource *resource = nil;
    for (PHAssetResource *candidate in resources) {
        if (candidate.type == PHAssetResourceTypeFullSizeVideo) { resource = candidate; break; }
    }
    if (!resource) {
        for (PHAssetResource *candidate in resources) {
            if (candidate.type == PHAssetResourceTypeVideo) { resource = candidate; break; }
        }
    }
    if (!resource) resource = resources.firstObject;
    if (!resource) {
        if (outError) *outError = OPShareError(@"The video data is not available right now.");
        return nil;
    }

    NSString *originalName = resource.originalFilename;
    NSString *extension = originalName.pathExtension.length ? originalName.pathExtension : @"mov";
    NSString *name = [OPShareSafeBaseName(originalName, asset.localIdentifier) stringByAppendingPathExtension:extension];
    NSString *path = [directory stringByAppendingPathComponent:name];

    NSFileManager *fm = [NSFileManager defaultManager];
    if (![fm createFileAtPath:path contents:nil attributes:nil]) {
        if (outError) *outError = OPShareError(@"The video could not be copied.");
        return nil;
    }
    NSFileHandle *handle = [NSFileHandle fileHandleForWritingAtPath:path];
    if (!handle) {
        [fm removeItemAtPath:path error:nil];
        if (outError) *outError = OPShareError(@"The video could not be copied.");
        return nil;
    }

    PHAssetResourceRequestOptions *options = [PHAssetResourceRequestOptions new];
    options.networkAccessAllowed = YES;
    if (progress) {
        options.progressHandler = ^(double fraction) {
            progress.completedUnitCount = (int64_t)(fraction * 100.0);
        };
    }
    dispatch_semaphore_t semaphore = dispatch_semaphore_create(0);
    __block NSError *requestError = nil;
    __block BOOL writeFailed = NO;
    [[PHAssetResourceManager defaultManager] requestDataForAssetResource:resource
                                                                   options:options
                                                       dataReceivedHandler:^(NSData *data) {
        @try {
            [handle writeData:data];
        } @catch (NSException *exception) {
            (void)exception;
            writeFailed = YES;
        }
    } completionHandler:^(NSError *error) {
        requestError = error;
        dispatch_semaphore_signal(semaphore);
    }];
    dispatch_semaphore_wait(semaphore, DISPATCH_TIME_FOREVER);
    @try {
        [handle closeFile];
    } @catch (NSException *exception) {
        (void)exception;
    }
    if (progress) progress.completedUnitCount = 100;
    if (requestError || writeFailed) {
        [fm removeItemAtPath:path error:nil];
        if (outError) *outError = requestError ?: OPShareError(@"The video could not be copied.");
        return nil;
    }
    return [NSURL fileURLWithPath:path];
}

@implementation OPAssetExporter

+ (nullable NSURL *)exportAssetSynchronously:(PHAsset *)asset
                                 toDirectory:(NSString *)directory
                                maxDimension:(NSInteger)maxDimension
                                       error:(NSError **)outError {
    if (!asset || directory.length == 0) {
        if (outError) *outError = OPShareError(@"Nothing to export.");
        return nil;
    }
    if ([NSThread isMainThread]) {
        if (outError) *outError = OPShareError(@"Export must run off the main thread.");
        return nil;
    }
    @try {
        [[NSFileManager defaultManager] createDirectoryAtPath:directory
                                  withIntermediateDirectories:YES attributes:nil error:nil];
        NSInteger limit = OPShareMaxDimension((int)maxDimension);
        if (asset.mediaType == PHAssetMediaTypeVideo) {
            dispatch_semaphore_wait(OPExportVideoLimiter(), DISPATCH_TIME_FOREVER);
            NSURL *url = nil;
            @try {
                url = OPExportVideo(asset, directory, nil, outError);
            } @finally {
                dispatch_semaphore_signal(OPExportVideoLimiter());
            }
            return url;
        }
        dispatch_semaphore_wait(OPExportImageLimiter(), DISPATCH_TIME_FOREVER);
        NSURL *url = nil;
        @try {
            url = OPExportImage(asset, directory, limit, outError);
        } @finally {
            dispatch_semaphore_signal(OPExportImageLimiter());
        }
        return url;
    } @catch (NSException *exception) {
        if (outError) *outError = OPShareError(exception.reason ?: @"The item could not be prepared.");
        return nil;
    }
}

+ (void)exportAsset:(PHAsset *)asset
        toDirectory:(NSString *)directory
       maxDimension:(NSInteger)maxDimension
           progress:(NSProgress *)progress
         completion:(void (^)(NSURL *, NSError *))completion {
    if (!completion) return;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSURL *url = [self exportAssetSynchronously:asset
                                        toDirectory:directory
                                       maxDimension:maxDimension
                                              error:NULL];
        completion(url, url ? nil : OPShareError(@"The item could not be prepared."));
    });
}

@end

#pragma mark - Share item provider

@interface OPShareItemProvider : UIActivityItemProvider
@property (nonatomic, strong) PHAsset *asset;
@property (nonatomic, copy) NSString *directory;
@property (nonatomic, assign) NSInteger maxDimension;
@property (nonatomic, copy) NSString *placeholderPath;
@end

@implementation OPShareItemProvider

- (instancetype)initWithAsset:(PHAsset *)asset
                   directory:(NSString *)directory
                 maxDimension:(NSInteger)maxDimension
            placeholderPath:(NSString *)placeholderPath {
    self = [super initWithPlaceholderItem:[NSURL fileURLWithPath:placeholderPath]];
    if (!self) return nil;
    _asset = asset;
    _directory = [directory copy];
    _maxDimension = maxDimension;
    _placeholderPath = [placeholderPath copy];
    return self;
}

// Called by UIKit on a background thread only after the user picks an activity.
- (id)item {
    @try {
        NSError *error = nil;
        NSURL *url = [OPAssetExporter exportAssetSynchronously:self.asset
                                                  toDirectory:self.directory
                                                 maxDimension:self.maxDimension
                                                        error:&error];
        if (url) return url;
        OPDiagLog(@"share provider: export failed: %@", error.localizedDescription ?: @"unknown");
    } @catch (NSException *exception) {
        OPDiagLog(@"share provider: exception: %@", exception.reason ?: @"unknown");
    }
    // Never return nil from UIActivityItemProvider. A failed export keeps the
    // sheet alive; the activity reports its own error for the empty file.
    return [NSURL fileURLWithPath:self.placeholderPath];
}

@end

#include "OPShareSupportPart2.inc"
