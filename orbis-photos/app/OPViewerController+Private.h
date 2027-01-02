// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - private viewer interface shared by its categories.

#import "OPViewerController.h"
#import <AVFoundation/AVFoundation.h>
#import <Photos/Photos.h>
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@class OPPlayerViewController;

@interface OPViewerController ()

@property (nonatomic, copy) NSArray<PHAsset *> *assets;
@property (nonatomic, assign) NSUInteger index;
@property (nonatomic, copy) NSString *contextTitle;

@property (nonatomic, strong) UICollectionView *collectionView;
@property (nonatomic, strong) UICollectionViewFlowLayout *flow;
@property (nonatomic, strong) UIView *topBar;
@property (nonatomic, strong) UIView *bottomBar;
@property (nonatomic, strong) UIVisualEffectView *topBarBlur;
@property (nonatomic, strong) UIVisualEffectView *bottomBarBlur;
@property (nonatomic, strong) UIView *topBarHairline;
@property (nonatomic, strong) UIView *bottomBarHairline;
@property (nonatomic, strong) UIButton *backButton;
@property (nonatomic, strong) UIButton *heartButton;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UIButton *shareButton;
@property (nonatomic, strong) UIButton *editButton;
@property (nonatomic, strong) UIButton *infoButton;
@property (nonatomic, strong) UIButton *deleteButton;

@property (nonatomic, assign) BOOL chromeVisible;
@property (nonatomic, assign) CGSize lastLayoutSize;
@property (nonatomic, assign) BOOL changingFavorite;
@property (nonatomic, assign) BOOL deleting;
@property (nonatomic, strong) NSMutableDictionary<NSString *, NSNumber *> *favoriteOverrides;

@property (nonatomic, strong, nullable) AVPlayer *player;
@property (nonatomic, strong, nullable) OPPlayerViewController *playerVC;
@property (nonatomic, assign) PHImageRequestID videoRequestID;

@end

// Implemented in OPViewerController+Chrome.m and used by the main file.
@interface OPViewerController (OPViewerInternal)
- (UIButton *)op_makeBackButton;
- (UIButton *)op_makeBottomButtonWithTitle:(NSString *)title symbol:(NSString *)symbol action:(SEL)action;
- (void)op_toggleChromeAnimated:(BOOL)animated;
- (void)op_applyChromeAnimated:(BOOL)animated;
- (PHAsset *)op_currentAsset;
- (BOOL)op_isFavorite:(PHAsset *)asset;
- (void)op_updateChromeForCurrentAsset;
// Implemented in OPViewerController+Video.m and used by the main file.
- (void)op_playAssetWithIdentifier:(NSString *)identifier;
@end

NS_ASSUME_NONNULL_END
