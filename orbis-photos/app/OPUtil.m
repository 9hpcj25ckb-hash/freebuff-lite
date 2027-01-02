// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - shared helpers. See OPUtil.h and NOTICE.

#import "OPUtil.h"
#import "OPDiag.h"
#import <PhotosUI/PhotosUI.h>
#import <ImageIO/ImageIO.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

#pragma mark - Main queue

void OPRunOnMain(dispatch_block_t block) {
    if (!block) return;
    if ([NSThread isMainThread]) {
        block();
    } else {
        dispatch_async(dispatch_get_main_queue(), block);
    }
}

#pragma mark - Photo library access

BOOL OPIsAuthorizedStatus(PHAuthorizationStatus status) {
    return status == PHAuthorizationStatusAuthorized || status == PHAuthorizationStatusLimited;
}

void OPRequestPhotoAccess(void (^completion)(BOOL allowed, BOOL limited)) {
    if (!completion) return;
    PHAuthorizationStatus status = [PHPhotoLibrary authorizationStatusForAccessLevel:PHAccessLevelReadWrite];
    OPDiagLog(@"OPRequestPhotoAccess: status=%ld", (long)status);
    if (status == PHAuthorizationStatusNotDetermined) {
        OPDiagLog(@"OPRequestPhotoAccess: requesting ReadWrite access");
        [PHPhotoLibrary requestAuthorizationForAccessLevel:PHAccessLevelReadWrite
                                                   handler:^(PHAuthorizationStatus newStatus) {
            OPDiagLog(@"OPRequestPhotoAccess: reply status=%ld", (long)newStatus);
            BOOL allowed = OPIsAuthorizedStatus(newStatus);
            BOOL limited = (newStatus == PHAuthorizationStatusLimited);
            OPRunOnMain(^{ completion(allowed, limited); });
        }];
    } else {
        BOOL allowed = OPIsAuthorizedStatus(status);
        BOOL limited = (status == PHAuthorizationStatusLimited);
        OPRunOnMain(^{ completion(allowed, limited); });
    }
}

#pragma mark - Image managers and options

PHCachingImageManager *OPThumbnailManager(void) {
    static PHCachingImageManager *manager;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ manager = [PHCachingImageManager new]; });
    return manager;
}

PHImageRequestOptions *OPGridImageOptions(void) {
    PHImageRequestOptions *options = [PHImageRequestOptions new];
    // The grid gets one fast, right-sized thumbnail. It never asks for a full-size image.
    options.deliveryMode = PHImageRequestOptionsDeliveryModeFastFormat;
    options.resizeMode = PHImageRequestOptionsResizeModeExact;
    options.version = PHImageRequestOptionsVersionCurrent;
    // iCloud Photos may fetch the thumbnail; PhotoKit still returns only the requested size.
    options.networkAccessAllowed = YES;
    return options;
}

PHImageRequestOptions *OPViewerImageOptions(void) {
    PHImageRequestOptions *options = [PHImageRequestOptions new];
    options.deliveryMode = PHImageRequestOptionsDeliveryModeOpportunistic;
    options.resizeMode = PHImageRequestOptionsResizeModeExact;
    options.version = PHImageRequestOptionsVersionCurrent;
    options.networkAccessAllowed = YES;
    return options;
}

#pragma mark - Formatting

NSString *OPFormatDuration(NSTimeInterval seconds) {
    if (seconds < 0 || !isfinite(seconds)) seconds = 0;
    long total = lround(seconds);
    long h = total / 3600;
    long m = (total % 3600) / 60;
    long s = total % 60;
    if (h > 0) return [NSString stringWithFormat:@"%ld:%02ld:%02ld", h, m, s];
    return [NSString stringWithFormat:@"%ld:%02ld", m, s];
}

static NSDateFormatter *OPMediumDateFormatter(void) {
    static NSDateFormatter *formatter;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        formatter = [NSDateFormatter new];
        formatter.dateStyle = NSDateFormatterMediumStyle;
        formatter.timeStyle = NSDateFormatterShortStyle;
        formatter.doesRelativeDateFormatting = YES;
    });
    return formatter;
}

static NSDateFormatter *OPLongDateFormatter(void) {
    static NSDateFormatter *formatter;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        formatter = [NSDateFormatter new];
        formatter.dateStyle = NSDateFormatterLongStyle;
        formatter.timeStyle = NSDateFormatterShortStyle;
        formatter.doesRelativeDateFormatting = NO;
    });
    return formatter;
}

NSString *OPFormatDateMedium(NSDate *date) {
    if (!date) return @"Unknown Date";
    return [OPMediumDateFormatter() stringFromDate:date];
}

NSString *OPFormatDateLong(NSDate *date) {
    if (!date) return @"Unknown";
    return [OPLongDateFormatter() stringFromDate:date];
}

NSDateFormatter *OPDateFormatterWithTemplate(NSString *format) {
    NSDateFormatter *formatter = [NSDateFormatter new];
    formatter.locale = [NSLocale currentLocale];
    [formatter setLocalizedDateFormatFromTemplate:format];
    return formatter;
}

NSString *OPDateSectionTitle(NSDate *date, NSDate *now, NSCalendar *calendar,
                             NSDateFormatter *sameYear, NSDateFormatter *otherYear) {
    if (!date) return @"Unknown Date";
    if ([calendar isDate:date inSameDayAsDate:now]) return @"Today";
    NSDate *yesterday = [calendar dateByAddingUnit:NSCalendarUnitDay value:-1 toDate:now options:0];
    if (yesterday && [calendar isDate:date inSameDayAsDate:yesterday]) return @"Yesterday";
    NSDateComponents *dateYear = [calendar components:NSCalendarUnitYear fromDate:date];
    NSDateComponents *nowYear = [calendar components:NSCalendarUnitYear fromDate:now];
    if (dateYear.year == nowYear.year) return [sameYear stringFromDate:date];
    return [otherYear stringFromDate:date];
}

NSString *OPAssetTypeText(PHAsset *asset) {
    PHAssetMediaSubtype subtypes = asset.mediaSubtypes;
    if (asset.mediaType == PHAssetMediaTypeVideo) {
        if (subtypes & PHAssetMediaSubtypeVideoTimelapse) return @"Time-lapse Video";
        if (subtypes & PHAssetMediaSubtypeVideoHighFrameRate) return @"Slo-mo Video";
        return @"Video";
    }
    if (asset.mediaType == PHAssetMediaTypeImage) {
        if (subtypes & PHAssetMediaSubtypePhotoLive) return @"Live Photo";
        if (subtypes & PHAssetMediaSubtypePhotoScreenshot) return @"Screenshot";
        if (subtypes & PHAssetMediaSubtypePhotoPanorama) return @"Panorama";
        if (subtypes & PHAssetMediaSubtypePhotoHDR) return @"HDR Photo";
        return @"Photo";
    }
    if (asset.mediaType == PHAssetMediaTypeAudio) return @"Audio";
    return @"Item";
}

NSString *OPAssetFilename(PHAsset *asset) {
    NSArray<PHAssetResource *> *resources = [PHAssetResource assetResourcesForAsset:asset];
    NSString *name = resources.firstObject.originalFilename;
    return name.length ? name : @"";
}

NSString *OPAssetAccessibilityLabel(PHAsset *asset) {
    NSMutableArray<NSString *> *parts = [NSMutableArray arrayWithObject:OPAssetTypeText(asset)];
    if (asset.creationDate) [parts addObject:OPFormatDateLong(asset.creationDate)];
    if (asset.mediaType == PHAssetMediaTypeVideo) {
        [parts addObject:[NSString stringWithFormat:@"length %@", OPFormatDuration(asset.duration)]];
    }
    if (asset.isFavorite) [parts addObject:@"Favorite"];
    return [parts componentsJoinedByString:@", "];
}

#pragma mark - Library changes

void OPSetFavorite(NSArray<PHAsset *> *assets, BOOL favorite,
                   void (^completion)(BOOL, NSError *)) {
    if (assets.count == 0) {
        if (completion) OPRunOnMain(^{ completion(YES, nil); });
        return;
    }
    [[PHPhotoLibrary sharedPhotoLibrary] performChanges:^{
        for (PHAsset *asset in assets) {
            PHAssetChangeRequest *request = [PHAssetChangeRequest changeRequestForAsset:asset];
            request.favorite = favorite;
        }
    } completionHandler:^(BOOL success, NSError *error) {
        if (completion) OPRunOnMain(^{ completion(success, error); });
    }];
}

void OPDeleteAssets(NSArray<PHAsset *> *assets,
                    void (^completion)(BOOL, NSError *)) {
    if (assets.count == 0) {
        if (completion) OPRunOnMain(^{ completion(YES, nil); });
        return;
    }
    [[PHPhotoLibrary sharedPhotoLibrary] performChanges:^{
        [PHAssetChangeRequest deleteAssets:assets];
    } completionHandler:^(BOOL success, NSError *error) {
        if (completion) OPRunOnMain(^{ completion(success, error); });
    }];
}

BOOL OPIsUserCancelledError(NSError *error) {
    if (!error) return NO;
    if (error.code == NSUserCancelledError) return YES;
    if ([error.domain isEqualToString:NSCocoaErrorDomain] && error.code == NSUserCancelledError) return YES;
    return NO;
}

void OPPresentAlert(UIViewController *presenter, NSString *title, NSString *message) {
    if (!presenter) return;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title
                                                                   message:message
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    [presenter presentViewController:alert animated:YES completion:nil];
}

#pragma mark - Sharing

static NSString *OPShareRootDirectory(void) {
    return [NSTemporaryDirectory() stringByAppendingPathComponent:@"OrbisShare"];
}

void OPCleanupShareTmp(void) {
    NSFileManager *fm = [NSFileManager defaultManager];
    [fm removeItemAtPath:OPShareRootDirectory() error:nil];
}

static NSString *OPExtensionForUTI(NSString *uti, NSString *fallback) {
    if (uti.length) {
        UTType *type = [UTType typeWithIdentifier:uti];
        if (type.preferredFilenameExtension.length) return type.preferredFilenameExtension;
    }
    return fallback;
}

static NSString *OPSafeFileBaseName(NSString *originalName, NSString *fallback) {
    NSString *base = [originalName.lastPathComponent stringByDeletingPathExtension];
    if (!base.length) base = fallback;
    NSCharacterSet *bad = [NSCharacterSet characterSetWithCharactersInString:@"/\\:\n\r\t"];
    base = [[base componentsSeparatedByCharactersInSet:bad] componentsJoinedByString:@"_"];
    if (!base.length) base = fallback;
    return base;
}

static NSError *OPShareError(NSString *message) {
    return [NSError errorWithDomain:@"com.nirab.orbisphotos.share"
                               code:1
                           userInfo:@{NSLocalizedDescriptionKey: message}];
}

// Writes the current version of an image to a temporary file. One image is in
// memory at a time, and only after the user asks to share it.
static NSURL *OPExportImage(PHAsset *asset, NSString *directory, NSError **outError) {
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
        // HighQualityFormat delivers one result; ignore any stray progressive callback.
        if (finished) return;
        finished = YES;
        imageData = data;
        dataUTI = uti;
        requestError = info[PHImageErrorKey];
        dispatch_semaphore_signal(semaphore);
    }];
    dispatch_semaphore_wait(semaphore, DISPATCH_TIME_FOREVER);

    if (imageData.length == 0) {
        if (outError) {
            *outError = requestError ?: OPShareError(@"The photo data is not available right now.");
        }
        return nil;
    }

    NSString *originalName = [PHAssetResource assetResourcesForAsset:asset].firstObject.originalFilename;
    NSString *extension = OPExtensionForUTI(dataUTI, @"jpg");
    NSString *name = [OPSafeFileBaseName(originalName, asset.localIdentifier) stringByAppendingPathExtension:extension];
    NSString *path = [directory stringByAppendingPathComponent:name];
    NSError *writeError = nil;
    if (![imageData writeToFile:path options:NSDataWritingAtomic error:&writeError]) {
        if (outError) *outError = writeError ?: OPShareError(@"The photo could not be copied.");
        return nil;
    }
    return [NSURL fileURLWithPath:path];
}

// Streams the original video to a temporary file in chunks, so even a large
// video never sits in memory.
static NSURL *OPExportVideo(PHAsset *asset, NSString *directory, NSError **outError) {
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
    NSString *name = [OPSafeFileBaseName(originalName, asset.localIdentifier) stringByAppendingPathExtension:extension];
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

    if (requestError || writeFailed) {
        [fm removeItemAtPath:path error:nil];
        if (outError) *outError = requestError ?: OPShareError(@"The video could not be copied.");
        return nil;
    }
    return [NSURL fileURLWithPath:path];
}

@implementation OPShareHelper

+ (void)shareAssets:(NSArray<PHAsset *> *)assets
     fromController:(UIViewController *)controller
         sourceView:(UIView *)sourceView
         sourceItem:(UIBarButtonItem *)sourceItem {
    if (assets.count == 0 || !controller) return;

    static BOOL preparing = NO;
    if (preparing) return;
    preparing = YES;

    UIView *overlay = [[UIView alloc] initWithFrame:controller.view.bounds];
    overlay.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    overlay.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.28];
    UIActivityIndicatorView *spinner = [[UIActivityIndicatorView alloc]
        initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleLarge];
    spinner.color = [UIColor whiteColor];
    spinner.center = CGPointMake(CGRectGetMidX(overlay.bounds), CGRectGetMidY(overlay.bounds));
    spinner.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin |
                               UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleBottomMargin;
    [spinner startAnimating];
    [overlay addSubview:spinner];
    [controller.view addSubview:overlay];

    NSArray<PHAsset *> *snapshot = [assets copy];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSFileManager *fm = [NSFileManager defaultManager];
        NSString *root = OPShareRootDirectory();
        [fm removeItemAtPath:root error:nil];
        NSString *session = [root stringByAppendingPathComponent:[[NSUUID UUID] UUIDString]];
        [fm createDirectoryAtPath:session withIntermediateDirectories:YES attributes:nil error:nil];

        NSMutableArray<NSURL *> *urls = [NSMutableArray array];
        NSString *failureMessage = nil;
        for (NSUInteger i = 0; i < snapshot.count; i++) {
            @autoreleasepool {
                PHAsset *asset = snapshot[i];
                NSString *directory = [session stringByAppendingPathComponent:[NSString stringWithFormat:@"%lu", (unsigned long)i]];
                [fm createDirectoryAtPath:directory withIntermediateDirectories:YES attributes:nil error:nil];
                NSError *error = nil;
                NSURL *url = nil;
                if (asset.mediaType == PHAssetMediaTypeVideo) {
                    url = OPExportVideo(asset, directory, &error);
                } else {
                    url = OPExportImage(asset, directory, &error);
                }
                if (url) {
                    [urls addObject:url];
                } else if (error && !failureMessage) {
                    failureMessage = error.localizedDescription;
                }
            }
        }

        NSArray<NSURL *> *prepared = [urls copy];
        OPRunOnMain(^{
            [overlay removeFromSuperview];
            preparing = NO;
            if (prepared.count == 0) {
                OPPresentAlert(controller, @"Couldn't Share",
                               failureMessage.length ? failureMessage
                                                     : @"The items could not be prepared. Try again.");
                return;
            }
            UIActivityViewController *activity =
                [[UIActivityViewController alloc] initWithActivityItems:prepared applicationActivities:nil];
            UIPopoverPresentationController *popover = activity.popoverPresentationController;
            if (popover) {
                if (sourceItem) {
                    popover.barButtonItem = sourceItem;
                } else if (sourceView) {
                    popover.sourceView = sourceView;
                    popover.sourceRect = sourceView.bounds;
                } else {
                    popover.sourceView = controller.view;
                    popover.sourceRect = CGRectMake(CGRectGetMidX(controller.view.bounds),
                                                    CGRectGetMidY(controller.view.bounds), 1.0, 1.0);
                    popover.permittedArrowDirections = 0;
                }
            }
            [controller presentViewController:activity animated:YES completion:nil];
        });
    });
}

@end
