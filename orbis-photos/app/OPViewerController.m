// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - full-screen viewer controller.
//
// Pages are reused through a horizontal paging collection view. Each page
// (OPViewerCell) asks PhotoKit for one image at the screen's pixel size, never
// the full-size original. Buttons and bars live in +Chrome.m, video
// playback in +Video.m, shared private properties in +Private.h.

#import "OPViewerController.h"
#import "OPViewerController+Private.h"
#import "OPInfoViewController.h"
#import "OPEditorViewController.h"
#import "OPUtil.h"
#import "OPDiag.h"
#import "OPViewerCell.h"

static NSString * const kOPViewerCellID = @"OPViewerCell";

#pragma mark - Viewer controller

@interface OPViewerController () <UICollectionViewDataSource, UICollectionViewDelegate,
                                  UICollectionViewDelegateFlowLayout, UIScrollViewDelegate>
@end

@implementation OPViewerController

- (instancetype)initWithAssets:(NSArray<PHAsset *> *)assets
                  initialIndex:(NSUInteger)initialIndex
                  contextTitle:(NSString *)contextTitle {
    self = [super initWithNibName:nil bundle:nil];
    if (!self) return nil;
    _assets = [assets copy] ?: @[];
    _index = _assets.count > 0 ? MIN(initialIndex, _assets.count - 1) : 0;
    _contextTitle = contextTitle.length ? [contextTitle copy] : @"Photos";
    _favoriteOverrides = [NSMutableDictionary dictionary];
    _videoRequestID = PHInvalidImageRequestID;
    _chromeVisible = YES;
    self.modalPresentationStyle = UIModalPresentationFullScreen;
    self.modalTransitionStyle = UIModalTransitionStyleCrossDissolve;
    self.modalPresentationCapturesStatusBarAppearance = YES;
    return self;
}

- (void)dealloc {
    if (_videoRequestID != PHInvalidImageRequestID) {
        [[PHImageManager defaultManager] cancelImageRequest:_videoRequestID];
        _videoRequestID = PHInvalidImageRequestID;
    }
    [_player pause];
}

#pragma mark - Lifecycle

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor blackColor];

    self.flow = [UICollectionViewFlowLayout new];
    self.flow.scrollDirection = UICollectionViewScrollDirectionHorizontal;
    self.flow.minimumLineSpacing = 0.0;
    self.flow.minimumInteritemSpacing = 0.0;

    self.collectionView = [[UICollectionView alloc] initWithFrame:self.view.bounds
                                             collectionViewLayout:self.flow];
    self.collectionView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.collectionView.backgroundColor = [UIColor blackColor];
    self.collectionView.dataSource = self;
    self.collectionView.delegate = self;
    self.collectionView.pagingEnabled = YES;
    self.collectionView.showsHorizontalScrollIndicator = NO;
    self.collectionView.showsVerticalScrollIndicator = NO;
    self.collectionView.alwaysBounceHorizontal = YES;
    self.collectionView.alwaysBounceVertical = NO;
    self.collectionView.scrollsToTop = NO;
    self.collectionView.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    [self.collectionView registerClass:[OPViewerCell class] forCellWithReuseIdentifier:kOPViewerCellID];
    [self.view addSubview:self.collectionView];

    // Subtle macOS-style translucent bars over the photo. The blur views are
    // small, added once, and stay behind the buttons.
    self.topBar = [UIView new];
    self.topBar.backgroundColor = [UIColor clearColor];
    self.topBar.clipsToBounds = YES;
    [self.view addSubview:self.topBar];
    self.topBarBlur = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterialDark]];
    self.topBarBlur.userInteractionEnabled = NO;
    [self.topBar addSubview:self.topBarBlur];

    self.backButton = [self op_makeBackButton];
    [self.topBar addSubview:self.backButton];

    self.titleLabel = [UILabel new];
    self.titleLabel.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightSemibold];
    self.titleLabel.textColor = [UIColor whiteColor];
    self.titleLabel.textAlignment = NSTextAlignmentCenter;
    self.titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    [self.topBar addSubview:self.titleLabel];

    self.heartButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.heartButton.tintColor = [UIColor whiteColor];
    [self.heartButton addTarget:self action:@selector(op_toggleFavorite) forControlEvents:UIControlEventTouchUpInside];
    OPAddHoverLift(self.heartButton);
    [self.topBar addSubview:self.heartButton];
    self.topBarHairline = [UIView new];
    self.topBarHairline.backgroundColor = OPHairlineColor();
    self.topBarHairline.userInteractionEnabled = NO;
    [self.topBar addSubview:self.topBarHairline];

    self.bottomBar = [UIView new];
    self.bottomBar.backgroundColor = [UIColor clearColor];
    self.bottomBar.clipsToBounds = YES;
    [self.view addSubview:self.bottomBar];
    self.bottomBarBlur = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterialDark]];
    self.bottomBarBlur.userInteractionEnabled = NO;
    [self.bottomBar addSubview:self.bottomBarBlur];

    self.shareButton = [self op_makeBottomButtonWithTitle:@"Share"
                                                  symbol:@"square.and.arrow.up"
                                                  action:@selector(op_shareCurrent)];
    self.editButton = [self op_makeBottomButtonWithTitle:@"Edit"
                                                  symbol:@"slider.horizontal.3"
                                                  action:@selector(op_editCurrent)];
    self.infoButton = [self op_makeBottomButtonWithTitle:@"Info"
                                                 symbol:@"info.circle"
                                                 action:@selector(op_showInfo)];
    self.deleteButton = [self op_makeBottomButtonWithTitle:@"Delete"
                                                   symbol:@"trash"
                                                   action:@selector(op_deleteCurrent)];
    [self.bottomBar addSubview:self.shareButton];
    [self.bottomBar addSubview:self.editButton];
    [self.bottomBar addSubview:self.infoButton];
    [self.bottomBar addSubview:self.deleteButton];
    self.bottomBarHairline = [UIView new];
    self.bottomBarHairline.backgroundColor = OPHairlineColor();
    self.bottomBarHairline.userInteractionEnabled = NO;
    [self.bottomBar addSubview:self.bottomBarHairline];

    [self op_applyChromeAnimated:NO];
    [self op_updateChromeForCurrentAsset];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGSize size = self.view.bounds.size;
    if (size.width <= 0.0 || size.height <= 0.0) return;

    self.collectionView.frame = self.view.bounds;

    CGFloat safeTop = self.view.safeAreaInsets.top;
    CGFloat safeBottom = self.view.safeAreaInsets.bottom;
    CGFloat topHeight = safeTop + 48.0;
    CGFloat bottomHeight = safeBottom + 56.0;
    self.topBar.frame = CGRectMake(0.0, 0.0, size.width, topHeight);
    self.bottomBar.frame = CGRectMake(0.0, size.height - bottomHeight, size.width, bottomHeight);
    self.topBarBlur.frame = self.topBar.bounds;
    self.bottomBarBlur.frame = self.bottomBar.bounds;
    CGFloat hair = 1.0 / MAX(1.0, self.traitCollection.displayScale);
    self.topBarHairline.frame = CGRectMake(0.0, topHeight - hair, size.width, hair);
    self.bottomBarHairline.frame = CGRectMake(0.0, 0.0, size.width, hair);

    if (!CGSizeEqualToSize(size, self.lastLayoutSize)) {
        self.lastLayoutSize = size;
        self.flow.itemSize = size;
        [self.collectionView.collectionViewLayout invalidateLayout];
        [self.collectionView layoutIfNeeded];
        [self.collectionView setContentOffset:CGPointMake((CGFloat)self.index * size.width, 0.0) animated:NO];
    }

    CGFloat heartSize = 44.0;
    CGFloat heartX = MAX(0.0, size.width - heartSize - 6.0);
    self.heartButton.frame = CGRectMake(heartX, safeTop + 2.0, heartSize, 44.0);

    CGFloat backMaxWidth = MIN(320.0, size.width * 0.34);
    CGSize backFit = [self.backButton sizeThatFits:CGSizeMake(backMaxWidth, 44.0)];
    CGFloat backWidth = MIN(backMaxWidth, MAX(44.0, ceil(backFit.width)));
    self.backButton.frame = CGRectMake(4.0, safeTop + 2.0, backWidth, 44.0);

    CGFloat titleX = CGRectGetMaxX(self.backButton.frame) + 8.0;
    CGFloat titleWidth = MAX(0.0, heartX - 8.0 - titleX);
    self.titleLabel.frame = CGRectMake(titleX, safeTop + 2.0, titleWidth, 44.0);

    CGFloat rowHeight = 48.0;
    CGFloat buttonWidth = size.width / 4.0;
    self.shareButton.frame = CGRectMake(0.0, 4.0, buttonWidth, rowHeight);
    self.editButton.frame = CGRectMake(buttonWidth, 4.0, buttonWidth, rowHeight);
    self.infoButton.frame = CGRectMake(buttonWidth * 2.0, 4.0, buttonWidth, rowHeight);
    self.deleteButton.frame = CGRectMake(buttonWidth * 3.0, 4.0, buttonWidth, rowHeight);
}

- (void)viewDidDisappear:(BOOL)animated {
    [super viewDidDisappear:animated];
    if (self.isBeingDismissed || self.presentingViewController == nil) {
        if (self.videoRequestID != PHInvalidImageRequestID) {
            [[PHImageManager defaultManager] cancelImageRequest:self.videoRequestID];
            self.videoRequestID = PHInvalidImageRequestID;
        }
        [self.player pause];
    }
}

- (BOOL)prefersStatusBarHidden {
    return !self.chromeVisible;
}

- (UIStatusBarStyle)preferredStatusBarStyle {
    return UIStatusBarStyleLightContent;
}

- (BOOL)prefersHomeIndicatorAutoHidden {
    return !self.chromeVisible;
}

#pragma mark - Paging

- (void)op_scrollToIndex:(NSUInteger)index animated:(BOOL)animated {
    if (self.assets.count == 0) return;
    if (index >= self.assets.count) index = self.assets.count - 1;
    self.index = index;
    CGFloat width = self.collectionView.bounds.size.width;
    if (width > 0.0) {
        [self.collectionView setContentOffset:CGPointMake((CGFloat)index * width, 0.0) animated:animated];
    }
    [self op_updateChromeForCurrentAsset];
}

- (void)op_syncIndexFromScroll {
    CGFloat width = self.collectionView.bounds.size.width;
    if (width <= 0.0 || self.assets.count == 0) return;
    NSInteger page = (NSInteger)lround(self.collectionView.contentOffset.x / width);
    page = MAX(0, MIN((NSInteger)self.assets.count - 1, page));
    if ((NSUInteger)page != self.index) {
        self.index = (NSUInteger)page;
        [self op_updateChromeForCurrentAsset];
    }
}

- (void)scrollViewDidEndDecelerating:(UIScrollView *)scrollView {
    if (scrollView != self.collectionView) return;
    [self op_syncIndexFromScroll];
}

- (void)scrollViewDidEndDragging:(UIScrollView *)scrollView willDecelerate:(BOOL)decelerate {
    if (scrollView != self.collectionView) return;
    if (!decelerate) [self op_syncIndexFromScroll];
}

- (void)scrollViewDidEndScrollingAnimation:(UIScrollView *)scrollView {
    if (scrollView != self.collectionView) return;
    [self op_syncIndexFromScroll];
}

#pragma mark - Actions

- (void)op_closeTapped {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)op_toggleFavorite {
    PHAsset *asset = [self op_currentAsset];
    if (!asset || self.changingFavorite) return;
    BOOL before = [self op_isFavorite:asset];
    BOOL target = !before;
    NSString *identifier = asset.localIdentifier;
    // Optimistic heart, then confirm with PhotoKit (which shows its own prompt
    // when the change needs one).
    self.favoriteOverrides[identifier] = @(target);
    [self op_updateChromeForCurrentAsset];
    self.changingFavorite = YES;
    self.heartButton.enabled = NO;
    __weak typeof(self) weakSelf = self;
    OPSetFavorite(@[asset], target, ^(BOOL success, NSError *error) {
        OPViewerController *strongSelf = weakSelf;
        if (!strongSelf) return;
        strongSelf.changingFavorite = NO;
        strongSelf.heartButton.enabled = YES;
        if (success) {
            [strongSelf op_updateChromeForCurrentAsset];
        } else {
            if (before) {
                strongSelf.favoriteOverrides[identifier] = @(before);
            } else {
                [strongSelf.favoriteOverrides removeObjectForKey:identifier];
            }
            [strongSelf op_updateChromeForCurrentAsset];
            if (!OPIsUserCancelledError(error)) {
                OPPresentAlert(strongSelf,
                               target ? @"Couldn't Favorite" : @"Couldn't Unfavorite",
                               error.localizedDescription);
            }
        }
    });
}

- (void)op_deleteCurrent {
    PHAsset *asset = [self op_currentAsset];
    if (!asset || self.deleting) return;
    self.deleting = YES;
    self.deleteButton.enabled = NO;
    __weak typeof(self) weakSelf = self;
    // PhotoKit shows the system delete confirmation.
    OPDeleteAssets(@[asset], ^(BOOL success, NSError *error) {
        OPViewerController *strongSelf = weakSelf;
        if (!strongSelf) return;
        strongSelf.deleting = NO;
        strongSelf.deleteButton.enabled = YES;
        if (!success) {
            if (!OPIsUserCancelledError(error)) {
                NSString *message = error.localizedDescription ?: @"The photo could not be deleted.";
                PHAuthorizationStatus status =
                    [PHPhotoLibrary authorizationStatusForAccessLevel:PHAccessLevelReadWrite];
                if (status == PHAuthorizationStatusLimited) {
                    message = @"With limited photo access, only some photos can be deleted. Allow full access in Settings to delete more.";
                }
                OPPresentAlert(strongSelf, @"Couldn't Delete", message);
            }
            return;
        }
        NSUInteger oldIndex = strongSelf.index;
        NSMutableArray<PHAsset *> *remaining = [strongSelf.assets mutableCopy];
        [remaining removeObjectIdenticalTo:asset];
        [strongSelf.favoriteOverrides removeObjectForKey:asset.localIdentifier];
        if (remaining.count == 0) {
            [strongSelf dismissViewControllerAnimated:YES completion:nil];
            return;
        }
        NSUInteger newIndex = MIN(oldIndex, remaining.count - 1);
        strongSelf.assets = [remaining copy];
        strongSelf.index = newIndex;
        [strongSelf.collectionView reloadData];
        [strongSelf.collectionView layoutIfNeeded];
        [strongSelf op_scrollToIndex:newIndex animated:NO];
    });
}

- (void)op_shareCurrent {
    PHAsset *asset = [self op_currentAsset];
    if (!asset) return;
    [OPShareHelper shareAssets:@[asset]
                fromController:self
                    sourceView:self.shareButton
                    sourceItem:nil];
}

- (void)op_editCurrent {
    PHAsset *asset = [self op_currentAsset];
    if (!asset || asset.mediaType != PHAssetMediaTypeImage) return;
    if (self.presentedViewController) return;
    OPDiagLog(@"viewer op_editCurrent: opening editor");
    __weak typeof(self) weakSelf = self;
    // Present on the next main-queue turn so the button's touch event is fully
    // finished before the full-screen editor takes over.
    dispatch_async(dispatch_get_main_queue(), ^{
        OPViewerController *strongSelf = weakSelf;
        if (!strongSelf || strongSelf.presentedViewController) return;
        OPEditorViewController *editor = [[OPEditorViewController alloc] initWithAsset:asset];
        editor.onSaved = ^(BOOL saved, BOOL asCopy) {
            (void)asCopy;
            OPViewerController *innerSelf = weakSelf;
            if (!innerSelf || !saved) return;
            [innerSelf op_reloadCurrentPage];
        };
        OPDiagLog(@"viewer op_editCurrent: presenting editor");
        [strongSelf presentViewController:editor animated:YES completion:^{
            OPDiagLog(@"viewer op_editCurrent: editor presented");
        }];
    });
}

- (void)op_reloadCurrentPage {
    PHAsset *asset = [self op_currentAsset];
    if (!asset) return;
    NSIndexPath *indexPath = [NSIndexPath indexPathForItem:(NSInteger)self.index inSection:0];
    OPViewerCell *cell = (OPViewerCell *)[self.collectionView cellForItemAtIndexPath:indexPath];
    if (cell) [cell configureWithAsset:asset targetSize:[self op_viewerTargetSize]];
}

- (void)op_showInfo {
    PHAsset *asset = [self op_currentAsset];
    if (!asset) return;
    OPInfoViewController *info = [[OPInfoViewController alloc] initWithAsset:asset];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:info];
    nav.modalPresentationStyle = UIModalPresentationFormSheet;
    nav.preferredContentSize = CGSizeMake(420.0, 520.0);
    [self presentViewController:nav animated:YES completion:nil];
}

#pragma mark - Collection view

- (CGSize)op_viewerTargetSize {
    CGSize size = self.collectionView.bounds.size;
    if (size.width <= 0.0 || size.height <= 0.0) size = self.view.bounds.size;
    CGFloat scale = self.traitCollection.displayScale > 0.0 ? self.traitCollection.displayScale : 2.0;
    // One screen image, capped at 2048 px on the long side to keep memory low.
    CGFloat width = MIN(2048.0, ceil(size.width * scale));
    CGFloat height = MIN(2048.0, ceil(size.height * scale));
    return CGSizeMake(MAX(1.0, width), MAX(1.0, height));
}

- (NSInteger)collectionView:(UICollectionView *)collectionView numberOfItemsInSection:(NSInteger)section {
    (void)collectionView;
    (void)section;
    return (NSInteger)self.assets.count;
}

- (CGSize)collectionView:(UICollectionView *)collectionView
                  layout:(UICollectionViewLayout *)collectionViewLayout
  sizeForItemAtIndexPath:(NSIndexPath *)indexPath {
    (void)collectionViewLayout;
    (void)indexPath;
    CGSize size = collectionView.bounds.size;
    return (size.width > 0.0 && size.height > 0.0) ? size : self.view.bounds.size;
}

- (UICollectionViewCell *)collectionView:(UICollectionView *)collectionView
                  cellForItemAtIndexPath:(NSIndexPath *)indexPath {
    OPViewerCell *cell = (OPViewerCell *)[collectionView dequeueReusableCellWithReuseIdentifier:kOPViewerCellID
                                                                                  forIndexPath:indexPath];
    if (indexPath.item < 0 || indexPath.item >= (NSInteger)self.assets.count) return cell;
    PHAsset *asset = self.assets[(NSUInteger)indexPath.item];
    [cell configureWithAsset:asset targetSize:[self op_viewerTargetSize]];

    __weak typeof(self) weakSelf = self;
    __weak OPViewerCell *weakCell = cell;
    cell.onSingleTap = ^{
        OPViewerController *strongSelf = weakSelf;
        if (strongSelf) [strongSelf op_toggleChromeAnimated:YES];
    };
    cell.onPlay = ^{
        OPViewerController *strongSelf = weakSelf;
        OPViewerCell *strongCell = weakCell;
        if (strongSelf && strongCell.assetIdentifier) {
            [strongSelf op_playAssetWithIdentifier:strongCell.assetIdentifier];
        }
    };
    return cell;
}

- (void)collectionView:(UICollectionView *)collectionView
  didEndDisplayingCell:(UICollectionViewCell *)cell
    forItemAtIndexPath:(NSIndexPath *)indexPath {
    (void)collectionView;
    (void)indexPath;
    if ([cell isKindOfClass:[OPViewerCell class]]) [(OPViewerCell *)cell cancelImageRequest];
}

@end
