// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - album model and album list cell.

#import <UIKit/UIKit.h>
#import <Photos/Photos.h>

NS_ASSUME_NONNULL_BEGIN

extern NSString * const kOPAlbumCellID;

@interface OPAlbum : NSObject
@property (nonatomic, strong) PHAssetCollection *collection;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, assign) NSInteger count;
@property (nonatomic, strong, nullable) PHAsset *poster;
@end

@interface OPAlbumCell : UITableViewCell
- (void)configureWithAlbum:(OPAlbum *)album manager:(PHCachingImageManager *)manager;
- (void)cancelPosterRequest;
@end

NS_ASSUME_NONNULL_END
