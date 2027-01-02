// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - private grid interface shared by its categories.

#import "OPGridViewController.h"
#import "OPGridSupport.h"
#import "OPAssetCell.h"
#import "OPThumbnailCache.h"
#import "OPStateView.h"
#import "OPUtil.h"
#import "OPPrefs.h"
#import "OPCore.h"
#import "OPShareSupport.h"
#import "OPDragDropSupport.h"
#import "OPViewerController.h"
#import <PhotosUI/PhotosUI.h>

NS_ASSUME_NONNULL_BEGIN

@interface OPGridViewController ()

@property (nonatomic, copy) NSString *screenTitle;
@property (nonatomic, strong, nullable) PHAssetCollection *assetCollection;
@property (nonatomic, assign) NSInteger smartAlbumSubtype;   // 0 = none
@property (nonatomic, assign) OPGroupingMode initialViewMode;
@property (nonatomic, assign) OPGridFilter gridFilter;

// Data
@property (nonatomic, strong, nullable) PHFetchResult<PHAsset *> *fetchResult;
@property (nonatomic, copy) NSArray<PHAsset *> *sourceAssets;       // newest first
@property (nonatomic, copy) NSArray<PHAsset *> *sortedAssets;       // sort preference applied
@property (nonatomic, copy) NSArray<PHAsset *> *flatAssets;         // shown (sorted + search filter)
@property (nonatomic, copy) NSArray<OPDisplaySection *> *sections;
@property (nonatomic, assign) NSUInteger loadGeneration;
@property (nonatomic, assign) NSUInteger searchGeneration;
@property (nonatomic, copy) NSString *searchQuery;
@property (nonatomic, strong, nullable) NSArray<PHAsset *> *searchResults;
@property (nonatomic, assign) BOOL loading;
@property (nonatomic, assign) BOOL requestingAccess;
@property (nonatomic, assign) BOOL pendingRefresh;
@property (nonatomic, assign) BOOL allowed;
@property (nonatomic, assign) BOOL limited;
@property (nonatomic, assign) BOOL needsAccess;

// UI
@property (nonatomic, strong) UICollectionView *collectionView;
@property (nonatomic, strong) UICollectionViewFlowLayout *flow;
@property (nonatomic, strong) OPStateView *stateView;
@property (nonatomic, strong) UIView *headerView;
@property (nonatomic, strong) UILabel *dateTitleLabel;
@property (nonatomic, strong) UISegmentedControl *viewModeControl;
@property (nonatomic, strong) UIView *limitedBanner;
@property (nonatomic, strong) NSLayoutConstraint *bannerHeight;
@property (nonatomic, strong) UISearchController *searchController;
@property (nonatomic, strong) UIBarButtonItem *sortItem;
@property (nonatomic, strong) UIBarButtonItem *selectItem;
@property (nonatomic, strong) UIBarButtonItem *selectAllItem;
@property (nonatomic, strong) UIBarButtonItem *doneItem;
@property (nonatomic, strong) UIBarButtonItem *shareItem;
@property (nonatomic, strong) UIBarButtonItem *favoriteItem;
@property (nonatomic, strong) UIBarButtonItem *deleteItem;

// Preferences
@property (nonatomic, assign) BOOL sortOldestFirst;
@property (nonatomic, assign) OPGroupingMode viewMode;

// Selection
@property (nonatomic, assign) BOOL selectMode;
@property (nonatomic, strong) NSMutableOrderedSet<NSString *> *selectedIDs;

// Layout
@property (nonatomic, assign) CGFloat lastLayoutWidth;
@property (nonatomic, assign) NSInteger lastColumnCount;
@property (nonatomic, assign) NSInteger lastThumbQuality;

@end

// Methods implemented in OPGridViewController.m and used by its categories.
@interface OPGridViewController (OPGridInternal)
- (void)op_exitSelectMode;
- (void)op_setupBanner;
- (void)op_setupHeader;
- (void)op_setupCollectionView;
- (void)op_setupStateView;
- (void)op_setupNavItems;
- (void)op_setupSearch;
- (void)op_applyDisplay;
- (void)op_reload;
- (void)op_scrollToTop;
- (void)op_rebuildSorted;
- (void)op_buildSections;
- (void)op_startFetch;
- (void)op_selectionChanged;
- (BOOL)op_flatIndexForIndexPath:(nullable NSIndexPath *)indexPath outIndex:(nullable NSUInteger *)outIndex;
- (PHAsset *)op_assetAtIndexPath:(NSIndexPath *)indexPath;
- (void)op_updateState;
- (void)op_updateBanner;
- (void)op_manageLimitedAccess;
- (void)op_updateHeaderTitle;
- (void)op_applyViewMode:(OPGroupingMode)mode;
- (NSString *)op_defaultHeaderTitle;
- (CGFloat)op_cellSide;
- (CGSize)op_thumbnailTargetSize;
- (void)op_preferencesChanged:(nullable NSNotification *)note;
- (void)op_prefetchAroundOffset:(CGPoint)offset;

// Implemented in OPGridViewController+Selection.m and used by the main file.
- (void)op_updateNavItems;
- (void)op_activateIndexPath:(NSIndexPath *)indexPath;
- (NSArray<PHAsset *> *)op_selectedAssets;

// Implemented in OPGridViewController+Query.m and used by the main file.
- (UIMenu *)op_sortMenu;
- (void)op_runSearch:(NSString *)query resetScroll:(BOOL)resetScroll;
@end

NS_ASSUME_NONNULL_END
