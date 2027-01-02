// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - thumbnail grid (all photos, one album, or one sidebar view).
//
// Design rules taken from MacStatusBar&Dock's Finder (BesiktasliSeba, GPL-3.0):
//  - cells are reused and only visible cells request thumbnails;
//  - scrolling past cancels the request for the cell that went away;
//  - thumbnails are requested at the cell's pixel size, never full size;
//  - listing and filtering run off the main thread, UI updates on main.
// See NOTICE for the full credit.
//
// This file holds the controller core: lifecycle, setup, access, the header
// with the big date title and the Years/Months/Days/All Photos control, and
// cell sizing. Loading and the state view are in +Loading.m, selection in
// +Selection.m, search and sort in +Query.m, the collection view data source
// and delegate in +DataSource.m, support types in OPGridSupport.m and the
// thumbnail cache in OPThumbnailCache.m.

#import "OPGridViewController+Private.h"
#import "OPDiag.h"

@interface OPGridViewController () <PHPhotoLibraryChangeObserver>
@end

@implementation OPGridViewController

- (instancetype)initWithTitle:(NSString *)title {
    return [self initWithTitle:title initialMode:OPGroupingModeDays filter:OPGridFilterAll];
}

- (instancetype)initWithTitle:(NSString *)title
                  initialMode:(OPGroupingMode)mode
                       filter:(OPGridFilter)filter {
    self = [super initWithNibName:nil bundle:nil];
    if (!self) return nil;
    _screenTitle = [title copy] ?: @"Photos";
    _initialViewMode = mode;
    _viewMode = mode;
    _gridFilter = filter;
    _smartAlbumSubtype = 0;
    _sourceAssets = @[];
    _sortedAssets = @[];
    _flatAssets = @[];
    _sections = @[];
    _searchQuery = @"";
    _sortOldestFirst = NO;
    _selectedIDs = [NSMutableOrderedSet orderedSet];
    _lastColumnCount = -1;
    _lastThumbQuality = -1;
    return self;
}

- (instancetype)initWithAssetCollection:(PHAssetCollection *)collection title:(NSString *)title {
    self = [self initWithTitle:title initialMode:OPGroupingModeDays filter:OPGridFilterAll];
    if (self) _assetCollection = collection;
    return self;
}

- (instancetype)initWithSmartAlbumSubtype:(PHAssetCollectionSubtype)subtype title:(NSString *)title {
    self = [self initWithTitle:title initialMode:OPGroupingModeDays filter:OPGridFilterAll];
    if (self) _smartAlbumSubtype = (NSInteger)subtype;
    return self;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [[PHPhotoLibrary sharedPhotoLibrary] unregisterChangeObserver:self];
}

- (void)didReceiveMemoryWarning {
    [super didReceiveMemoryWarning];
    // Drop cached thumbnails first; visible cells keep their images.
    [[OPThumbnailCache sharedCache] clear];
}

#pragma mark - Lifecycle

- (void)viewDidLoad {
    [super viewDidLoad];
    OPDiagLog(@"OPGridViewController viewDidLoad: start");
    self.view.backgroundColor = [UIColor blackColor];
    self.navigationItem.title = self.screenTitle;
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;

    [self op_setupBanner];
    [self op_setupHeader];
    [self op_setupCollectionView];
    [self op_setupStateView];
    [self op_setupNavItems];
    [self op_setupSearch];

    self.lastColumnCount = OPColumnsForRequest((int)[OPPrefs gridColumns], self.view.bounds.size.width,
                                               self.view.bounds.size.height);
    self.lastThumbQuality = [OPPrefs thumbQuality];
    [[OPThumbnailCache sharedCache] applyCacheLimitFromPrefs];

    [[PHPhotoLibrary sharedPhotoLibrary] registerChangeObserver:self];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(op_appWillEnterForeground:)
                                                 name:UIApplicationWillEnterForegroundNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(op_preferencesChanged:)
                                                 name:OPPreferencesDidChangeNotification
                                               object:nil];

    [self op_refreshAccess];
    OPDiagLog(@"OPGridViewController viewDidLoad: end");
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self op_updateNavItems];
    [self op_refreshAccess];
    if (self.allowed && self.pendingRefresh) {
        self.pendingRefresh = NO;
        [self op_startFetch];
    }
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if (self.autoFocusSearch) {
        self.autoFocusSearch = NO;
        [self focusSearch];
    }
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat viewWidth = self.view.bounds.size.width;
    self.dateTitleLabel.frame = CGRectMake(14.0, 4.0, MAX(0.0, viewWidth - 28.0), 38.0);
    CGFloat controlWidth = MIN(360.0, MAX(0.0, viewWidth - 28.0));
    self.viewModeControl.frame = CGRectMake(14.0, 45.0, controlWidth, 28.0);

    CGFloat width = self.collectionView.bounds.size.width;
    if (width <= 0.0 || fabs(width - self.lastLayoutWidth) <= 0.5) return;
    BOOL firstLayout = (self.lastLayoutWidth <= 0.0);
    self.lastLayoutWidth = width;
    [self.flow invalidateLayout];
    if (!firstLayout && self.sections.count > 0) {
        // New cell size means new thumbnail pixel size: reload visible cells.
        // Layout happens on the next pass (no synchronous layoutIfNeeded), so
        // opening or hiding the sidebar does not stall the animation.
        [self.collectionView reloadData];
    }
    [self op_updateHeaderTitle];
}

- (void)op_appWillEnterForeground:(NSNotification *)note {
    (void)note;
    [self op_refreshAccess];
    if (self.allowed && self.fetchResult && self.view.window) {
        // Quiet refresh: keep the current grid on screen until the new list is ready.
        [self op_startFetch];
    } else if (self.allowed) {
        self.pendingRefresh = YES;
    }
}

#pragma mark - Search focus

- (void)focusSearch {
    __weak typeof(self) weakSelf = self;
    OPRunOnMain(^{
        OPGridViewController *strongSelf = weakSelf;
        if (!strongSelf) return;
        strongSelf.searchController.active = YES;
        [strongSelf.searchController.searchBar becomeFirstResponder];
    });
}

- (void)prepareForRemoval {
    @try {
        if (self.searchController.active) self.searchController.active = NO;
        [self.searchController.searchBar resignFirstResponder];
        [[OPThumbnailCache sharedCache] cancelPrefetch];
    } @catch (NSException *exception) {
        (void)exception;
    }
}

#pragma mark - Settings changes

- (void)op_preferencesChanged:(NSNotification *)note {
    (void)note;
    [[OPThumbnailCache sharedCache] applyCacheLimitFromPrefs];
    NSInteger desired = OPColumnsForRequest((int)[OPPrefs gridColumns], self.view.bounds.size.width,
                                            self.view.bounds.size.height);
    NSInteger quality = [OPPrefs thumbQuality];
    if (desired == self.lastColumnCount && quality == self.lastThumbQuality) return;
    BOOL qualityChanged = (quality != self.lastThumbQuality);
    self.lastColumnCount = desired;
    self.lastThumbQuality = quality;
    if (qualityChanged) [[OPThumbnailCache sharedCache] clear];
    // Force op_cellSide to use the collection view width and the new column count.
    self.lastLayoutWidth = 0.0;
    for (UICollectionViewCell *cell in [self.collectionView visibleCells]) {
        if ([cell isKindOfClass:[OPAssetCell class]]) [(OPAssetCell *)cell cancelThumbnailRequest];
    }
    [self.flow invalidateLayout];
    [self.collectionView reloadData];
    [self.collectionView layoutIfNeeded];
    [self op_updateHeaderTitle];
    [self.view setNeedsLayout];
    [self op_prefetchAroundOffset:self.collectionView.contentOffset];
}

#pragma mark - Access

- (void)op_refreshAccess {
    PHAuthorizationStatus status = [PHPhotoLibrary authorizationStatusForAccessLevel:PHAccessLevelReadWrite];
    OPDiagLog(@"OPGridViewController op_refreshAccess: before (status=%ld)", (long)status);
    BOOL allowed = OPIsAuthorizedStatus(status);
    self.limited = (status == PHAuthorizationStatusLimited);
    self.needsAccess = (!allowed && status != PHAuthorizationStatusNotDetermined);
    self.allowed = allowed;
    [self op_updateBanner];

    if (allowed) {
        if (!self.fetchResult && !self.loading) [self op_startFetch];
    } else if (status == PHAuthorizationStatusNotDetermined) {
        if (!self.requestingAccess) {
            self.requestingAccess = YES;
            __weak typeof(self) weakSelf = self;
            OPRequestPhotoAccess(^(BOOL granted, BOOL limited) {
                (void)granted;
                (void)limited;
                __strong typeof(weakSelf) strongSelf = weakSelf;
                if (!strongSelf) return;
                strongSelf.requestingAccess = NO;
                [strongSelf op_refreshAccess];
            });
        }
    } else {
        // Denied or restricted: drop the grid and explain what to do.
        self.loadGeneration++;
        self.searchGeneration++;
        self.fetchResult = nil;
        self.sourceAssets = @[];
        self.sortedAssets = @[];
        self.searchResults = nil;
        self.flatAssets = @[];
        self.sections = @[];
        self.loading = NO;
        self.pendingRefresh = NO;
        if (self.selectMode) [self op_exitSelectMode];
        [self op_reload];
    }
    [self op_updateState];
    OPDiagLog(@"OPGridViewController op_refreshAccess: after (allowed=%d limited=%d needsAccess=%d)",
              self.allowed ? 1 : 0, self.limited ? 1 : 0, self.needsAccess ? 1 : 0);
}

- (void)op_updateBanner {
    BOOL show = (self.allowed && self.limited);
    self.bannerHeight.constant = show ? 36.0 : 0.0;
    self.limitedBanner.hidden = !show;
}

- (void)op_manageLimitedAccess {
    if (@available(iOS 14.0, *)) {
        [[PHPhotoLibrary sharedPhotoLibrary] presentLimitedLibraryPickerFromViewController:self];
    }
}

#pragma mark - Collection helpers and sizing

- (BOOL)op_flatIndexForIndexPath:(NSIndexPath *)indexPath outIndex:(NSUInteger *)outIndex {
    if (!indexPath || indexPath.section < 0 || (NSUInteger)indexPath.section >= self.sections.count) return NO;
    OPDisplaySection *section = self.sections[(NSUInteger)indexPath.section];
    if (indexPath.item < 0 || (NSUInteger)indexPath.item >= section.range.length) return NO;
    NSUInteger index = section.range.location + (NSUInteger)indexPath.item;
    if (index >= self.flatAssets.count) return NO;
    if (outIndex) *outIndex = index;
    return YES;
}

- (PHAsset *)op_assetAtIndexPath:(NSIndexPath *)indexPath {
    NSUInteger index = 0;
    if (![self op_flatIndexForIndexPath:indexPath outIndex:&index]) return nil;
    return self.flatAssets[index];
}

- (CGFloat)op_cellSide {
    CGFloat width = self.collectionView.bounds.size.width;
    if (width <= 0.0) width = self.view.bounds.size.width;
    if (width <= 0.0) width = 535.0; // iPad portrait next to the sidebar, before first layout
    CGFloat spacing = self.flow.minimumInteritemSpacing;
    CGFloat inset = self.flow.sectionInset.left + self.flow.sectionInset.right;
    // Auto (0) gives 4 columns in portrait and 6 in landscape; a fixed setting
    // is honored as long as cells stay at least 64 pt wide.
    NSInteger columns = OPColumnsForRequest((int)[OPPrefs gridColumns], self.view.bounds.size.width,
                                            self.view.bounds.size.height);
    NSInteger maxColumns = (NSInteger)floor((width - inset + spacing) / (64.0 + spacing));
    if (maxColumns < 1) maxColumns = 1;
    columns = MAX(1, MIN(columns, maxColumns));
    CGFloat side = floor((width - inset - spacing * (CGFloat)(columns - 1)) / (CGFloat)columns);
    return MAX(44.0, side);
}

- (CGSize)op_thumbnailTargetSize {
    // Cell size in points times the screen scale: the exact pixel size of the cell.
    CGFloat scale = self.traitCollection.displayScale > 0.0 ? self.traitCollection.displayScale : 2.0;
    CGFloat pixels = ceil([self op_cellSide] * scale);
    return CGSizeMake(pixels, pixels);
}

#pragma mark - Photo library changes

- (void)photoLibraryDidChange:(PHChange *)changeInstance {
    (void)changeInstance;
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        OPGridViewController *strongSelf = weakSelf;
        if (!strongSelf) return;
        if (!strongSelf.allowed) {
            [strongSelf op_refreshAccess];
            return;
        }
        if (strongSelf.view.window == nil) {
            strongSelf.pendingRefresh = YES;
            return;
        }
        [strongSelf op_startFetch];
    });
}

- (void)scrollViewDidScroll:(UIScrollView *)scrollView {
    (void)scrollView;
    [self op_updateHeaderTitle];
}

@end
