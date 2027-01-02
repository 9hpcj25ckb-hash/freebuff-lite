// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - one full-screen viewer page: zoomable image, play button,
// spinner and error label. Each page asks PhotoKit for one screen-sized image
// (never the full-size original) and cancels it when the page leaves the screen.

#import <UIKit/UIKit.h>
#import <Photos/Photos.h>

NS_ASSUME_NONNULL_BEGIN

@interface OPViewerCell : UICollectionViewCell

@property (nonatomic, copy, readonly, nullable) NSString *assetIdentifier;
@property (nonatomic, copy, nullable) void (^onSingleTap)(void);
@property (nonatomic, copy, nullable) void (^onPlay)(void);

- (void)configureWithAsset:(PHAsset *)asset targetSize:(CGSize)targetSize;
- (void)cancelImageRequest;
- (void)setPlayLoading:(BOOL)loading;

@end

NS_ASSUME_NONNULL_END
