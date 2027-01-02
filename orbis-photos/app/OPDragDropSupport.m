// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - drag item providers. Files are prepared lazily, only when the
// drop destination loads the item, and always off the main thread.

#import "OPDragDropSupport.h"
#import "OPShareSupport.h"
#import "OPPrefs.h"
#import "OPUtil.h"
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

static NSString *OPDragFileName(PHAsset *asset) {
    NSString *base = [[asset.localIdentifier componentsSeparatedByString:@"/"] firstObject] ?: @"Photo";
    NSMutableString *clean = [NSMutableString stringWithCapacity:base.length];
    NSCharacterSet *allowed = [NSCharacterSet alphanumericCharacterSet];
    for (NSUInteger i = 0; i < base.length && clean.length < 24; i++) {
        unichar character = [base characterAtIndex:i];
        if ([allowed characterIsMember:character]) [clean appendFormat:@"%C", character];
    }
    if (clean.length == 0) [clean appendString:@"Photo"];
    NSString *extension = @"jpg";
    if (asset.mediaType == PHAssetMediaTypeVideo) {
        extension = @"mov";
    } else if ((asset.mediaSubtypes & PHAssetMediaSubtypePhotoScreenshot) != 0) {
        extension = @"png";
    }
    return [NSString stringWithFormat:@"Orbis-%@.%@", clean, extension];
}

NSArray<UIDragItem *> *OPDragItemsForAssets(NSArray<PHAsset *> *assets) {
    NSMutableArray<UIDragItem *> *items = [NSMutableArray arrayWithCapacity:assets.count];
    for (PHAsset *asset in assets) {
        if (!asset || asset.localIdentifier.length == 0) continue;
        BOOL isVideo = (asset.mediaType == PHAssetMediaTypeVideo);
        BOOL isScreenshot = (asset.mediaSubtypes & PHAssetMediaSubtypePhotoScreenshot) != 0;
        NSString *typeIdentifier = isVideo ? UTTypeQuickTimeMovie.identifier
                                           : (isScreenshot ? UTTypePNG.identifier : UTTypeJPEG.identifier);
        NSString *fileName = OPDragFileName(asset);
        NSInteger maxDimension = (NSInteger)[OPPrefs shareMaxDimension];
        NSItemProvider *provider = [[NSItemProvider alloc] init];
        provider.suggestedName = fileName.stringByDeletingPathExtension;
        [provider registerFileRepresentationForTypeIdentifier:typeIdentifier
                                                  fileOptions:0
                                                   visibility:NSItemProviderRepresentationVisibilityAll
                                                  loadHandler:^NSProgress * _Nullable(
                                                      void (^completion)(NSURL * _Nullable url, BOOL coordinated, NSError * _Nullable error)) {
            NSProgress *progress = [NSProgress progressWithTotalUnitCount:100];
            NSString *directory = [NSTemporaryDirectory()
                stringByAppendingPathComponent:[NSString stringWithFormat:@"OrbisDrag/%@", NSUUID.UUID.UUIDString]];
            [OPAssetExporter exportAsset:asset
                             toDirectory:directory
                            maxDimension:maxDimension
                                progress:progress
                              completion:^(NSURL *url, NSError *error) {
                completion(url, NO, error);
            }];
            return progress;
        }];
        UIDragItem *item = [[UIDragItem alloc] initWithItemProvider:provider];
        item.localObject = asset.localIdentifier;
        [items addObject:item];
    }
    return items;
}
