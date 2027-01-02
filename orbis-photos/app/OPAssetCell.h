// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - reused grid thumbnail cell. It only ever receives thumbnails
// sized for one cell; full-size images are never requested here.

#import <UIKit/UIKit.h>
#import <Photos/Photos.h>

NS_ASSUME_NONNULL_BEGIN

@interface OPAssetCell : UICollectionViewCell

@property (nonatomic, copy, readonly, nullable) NSString *assetIdentifier;
@property (nonatomic, assign) BOOL showsSelection;
@property (nonatomic, assign) BOOL selectedForAction;
// Called by VoiceOver activate (double tap) or a hardware keyboard Return.
@property (nonatomic, copy, nullable) void (^onActivate)(void);

- (void)configureWithAsset:(PHAsset *)asset;
// pixelSize is the cell side in points times the screen scale.
- (void)loadThumbnailWithPixelSize:(CGSize)pixelSize;
- (void)cancelThumbnailRequest;

@end

NS_ASSUME_NONNULL_END
