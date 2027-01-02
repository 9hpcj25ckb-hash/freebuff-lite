// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - shared helpers. See OPUtil.h and NOTICE.

#import "OPUtil.h"
#import "OPDiag.h"
#import "OPPrefs.h"
#import <PhotosUI/PhotosUI.h>
#import <ImageIO/ImageIO.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <objc/runtime.h>

#pragma mark - Main queue

void OPRunOnMain(dispatch_block_t block) {
    if (!block) return;
    if ([NSThread isMainThread]) {
        block();
    } else {
        dispatch_async(dispatch_get_main_queue(), block);
    }
}

#pragma mark - Pointer hover

@interface OPHoverLiftTarget : NSObject
@property (nonatomic, weak) UIView *view;
- (void)op_hoverChanged:(UIHoverGestureRecognizer *)recognizer;
@end

@implementation OPHoverLiftTarget

- (void)op_hoverChanged:(UIHoverGestureRecognizer *)recognizer {
    UIView *view = self.view;
    if (!view) return;
    BOOL inside = (recognizer.state == UIGestureRecognizerStateBegan ||
                   recognizer.state == UIGestureRecognizerStateChanged);
    [UIView animateWithDuration:0.14
                          delay:0.0
                        options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction
                     animations:^{
        view.transform = inside ? CGAffineTransformMakeScale(1.04, 1.04) : CGAffineTransformIdentity;
    } completion:nil];
}

@end

void OPAddHoverLift(UIView *view) {
    if (!view) return;
    OPHoverLiftTarget *target = [OPHoverLiftTarget new];
    target.view = view;
    UIHoverGestureRecognizer *hover = [[UIHoverGestureRecognizer alloc] initWithTarget:target
                                                                                action:@selector(op_hoverChanged:)];
    [view addGestureRecognizer:hover];
    objc_setAssociatedObject(view, "OPHoverLiftTarget", target, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

#pragma mark - Theme

UIColor *OPHairlineColor(void) {
    // A thin, legible divider on true black.
    return [UIColor colorWithWhite:1.0 alpha:0.12];
}

UIColor *OPMutedTextColor(void) {
    return [UIColor colorWithWhite:0.62 alpha:1.0];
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

#pragma mark - Image options

PHImageRequestOptions *OPGridImageOptions(void) {
    // Quality preference (Settings > Orbis Photos > Thumbnails):
    //   0 Fast     = Opportunistic + Fast (default, lightest)
    //   1 Balanced = Opportunistic + Exact (sharp edges, quick first paint)
    //   2 Sharp    = HighQualityFormat + Exact (sharpest, slowest)
    // The three option sets never change after creation, so they are built once
    // and shared by every thumbnail request and prefetch (fewer allocations
    // while scrolling).
    static PHImageRequestOptions *fastOptions;
    static PHImageRequestOptions *balancedOptions;
    static PHImageRequestOptions *sharpOptions;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        fastOptions = [PHImageRequestOptions new];
        // Opportunistic: PhotoKit first sends a small fast thumbnail, then the
        // sharp one at the requested pixel size. Fast resize keeps it quick.
        fastOptions.deliveryMode = PHImageRequestOptionsDeliveryModeOpportunistic;
        fastOptions.resizeMode = PHImageRequestOptionsResizeModeFast;
        balancedOptions = [PHImageRequestOptions new];
        balancedOptions.deliveryMode = PHImageRequestOptionsDeliveryModeOpportunistic;
        balancedOptions.resizeMode = PHImageRequestOptionsResizeModeExact;
        sharpOptions = [PHImageRequestOptions new];
        sharpOptions.deliveryMode = PHImageRequestOptionsDeliveryModeHighQualityFormat;
        sharpOptions.resizeMode = PHImageRequestOptionsResizeModeExact;
        for (PHImageRequestOptions *options in @[fastOptions, balancedOptions, sharpOptions]) {
            options.version = PHImageRequestOptionsVersionCurrent;
            // iCloud Photos may fetch the thumbnail; PhotoKit still returns only the requested size.
            options.networkAccessAllowed = YES;
        }
    });
    NSInteger quality = [OPPrefs thumbQuality];
    if (quality >= 2) return sharpOptions;
    if (quality == 1) return balancedOptions;
    return fastOptions;
}

PHImageRequestOptions *OPViewerImageOptions(void) {
    static PHImageRequestOptions *options;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        options = [PHImageRequestOptions new];
        options.deliveryMode = PHImageRequestOptionsDeliveryModeOpportunistic;
        options.resizeMode = PHImageRequestOptionsResizeModeExact;
        options.version = PHImageRequestOptionsVersionCurrent;
        options.networkAccessAllowed = YES;
    });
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
