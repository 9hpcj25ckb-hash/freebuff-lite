// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - background asset export used by the share sheet and by
// drag-and-drop. Images are decoded at a bounded pixel size (default 2048 px,
// or the original if the user picks Original in Settings); videos stream to
// disk in chunks. Nothing here touches the main thread.

#import <Foundation/Foundation.h>
#import <Photos/Photos.h>

NS_ASSUME_NONNULL_BEGIN

@interface OPAssetExporter : NSObject

// Must be called off the main thread. Returns a file URL in directory, or nil
// with an error. maxDimension 0 means the original file data.
+ (nullable NSURL *)exportAssetSynchronously:(PHAsset *)asset
                                 toDirectory:(NSString *)directory
                                maxDimension:(NSInteger)maxDimension
                                       error:(NSError * _Nullable * _Nullable)outError;

// Runs the export on a bounded background queue (at most two image exports at
// once on the 2 GB device) and reports progress through progress when given.
+ (void)exportAsset:(PHAsset *)asset
        toDirectory:(NSString *)directory
       maxDimension:(NSInteger)maxDimension
           progress:(nullable NSProgress *)progress
         completion:(void (^)(NSURL * _Nullable url, NSError * _Nullable error))completion;

@end

NS_ASSUME_NONNULL_END
