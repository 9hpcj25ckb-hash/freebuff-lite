// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - thumbnail grid (all photos or one album).
//
// Design rules taken from MacStatusBar&Dock's Finder (BesiktasliSeba, GPL-3.0):
//  - cells are reused and only the visible window (plus half a screen) is
//    decoded/prepared; scrolling past cancels the work;
//  - thumbnails are requested at the cell's pixel size, never full size;
//  - listing and filtering run off the main thread, UI updates on main.
// See NOTICE for the full credit.
//
// This file holds the controller core: lifecycle, setup, access, the
// thumbnail caching hookup, cell sizing and photo library changes. Loading
// and the state view are in +Loading.m, selection in +Selection.m, search and
// sort in +Query.m, the collection view data source/delegate in +DataSource.m,
// support types in OPGridSupport.m and the cache window in OPThumbnailWindow.m.

#import "OPGridViewController+Private.h"
#import "OPDiag.h"

static NSString * const kOPAssetCellID = @"OPAssetCell";
static NSString * const kOPHeaderID = @"OPDateHeaderView";

@interface OPGridViewController () <PHPhotoLibraryChangeObserver>
@end

@implementation OPGridViewController

- (instancetype)initWithTitle:(NSString *)title {
    self = [super initWithNibName:nil bundle:nil];
    if (!self) return nil;
    _screenTitle = [title copy];
    _sourceAssets = @[];
    _sortedAssets = @[];
    _flatAssets = @[];
    _sections = @[];
    _searchQuery = @"";
    _sortOldestFirst = NO;
    _groupByDate = YES;
    _selectedIDs = [NSMutableOrderedSet orderedSet];
    _thumbnailWindow = [OPThumbnailWindow new];
    return self;
}

- (instancetype)initWithAssetCollection:(PHAssetCollection *)collection title:(NSString *)title {
    self = [self initWithTitle:title];
    if (self) _assetCollection = collection;
    return self;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [[PHPhotoLibrary sharedPhotoLibrary] unregisterChangeObserver:self];
    [self op_stopCaching];
}

- (void)didReceiveMemoryWarning {
    [super didReceiveMemoryWarning];
    // Let go of prepared thumbnails first; data and visible cells stay.
    [self op_stopCaching];
}

#pragma mark - Lifecycle

- (void)viewDidLoad {
    [super viewDidLoad];
    OPDiagLog(@"OPGridViewController viewDidLoad: start");
    self.view.backgroundColor = [UIColor systemBackgroundColor];
    self.navigationItem.title = self.screenTitle;
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;

    [self op_setupBanner];
    [self op_setupCollectionView];
    [self op_setupStateView];
    [self op_setupNavItems];
    [self op_setupSearch];

    [[PHPhotoLibrary sharedPhotoLibrary] registerChangeObserver:self];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(op_appWillEnterForeground:)
                                                 name:UIApplicationWillEnterForegroundNotification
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
    [self op_updateCaching];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    // Stop preparing thumbnails while covered (viewer or another screen).
    [self op_stopCaching];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat width = self.collectionView.bounds.size.width;
    if (width <= 0.0 || fabs(width - self.lastLayoutWidth) <= 0.5) return;
    BOOL firstLayout = (self.lastLayoutWidth <= 0.0);
    [self op_stopCaching];
    self.lastLayoutWidth = width;
    [self.flow invalidateLayout];
    if (!firstLayout && self.sections.count > 0) {
        // New cell size means new thumbnail pixel size: reload visible cells.
        [self.collectionView reloadData];
    }
    [self.collectionView layoutIfNeeded];
    [self op_updateCaching];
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

#pragma mark - Setup

- (void)op_setupCollectionView {
    self.flow = [UICollectionViewFlowLayout new];
    self.flow.minimumInteritemSpacing = 2.0;
    self.flow.minimumLineSpacing = 2.0;
    self.flow.sectionInset = UIEdgeInsetsMake(2.0, 0.0, 16.0, 0.0);

    self.collectionView = [[UICollectionView alloc] initWithFrame:CGRectZero collectionViewLayout:self.flow];
    self.collectionView.translatesAutoresizingMaskIntoConstraints = NO;
    self.collectionView.backgroundColor = [UIColor systemBackgroundColor];
    // Data source and layout delegate methods live in OPGridViewController+DataSource.m.
    self.collectionView.dataSource = (id<UICollectionViewDataSource>)self;
    self.collectionView.delegate = (id<UICollectionViewDelegateFlowLayout>)self;
    self.collectionView.alwaysBounceVertical = YES;
    self.collectionView.showsVerticalScrollIndicator = YES;
    self.collectionView.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentAutomatic;
    [self.collectionView registerClass:[OPAssetCell class] forCellWithReuseIdentifier:kOPAssetCellID];
    [self.collectionView registerClass:[OPDateHeaderView class]
            forSupplementaryViewOfKind:UICollectionElementKindSectionHeader
                   withReuseIdentifier:kOPHeaderID];
    [self.view addSubview:self.collectionView];

    // Selection and opening are handled by our own tap recognizer, so no
    // UICollectionView selection state can drift after a reload or Select All.
    self.collectionView.allowsSelection = NO;
    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self
                                                                          action:@selector(op_collectionTapped:)];
    tap.cancelsTouchesInView = YES;
    [self.collectionView addGestureRecognizer:tap];

    [NSLayoutConstraint activateConstraints:@[
        [self.collectionView.topAnchor constraintEqualToAnchor:self.limitedBanner.bottomAnchor],
        [self.collectionView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.collectionView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.collectionView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
    ]];
}

- (void)op_setupBanner {
    self.limitedBanner = [UIView new];
    self.limitedBanner.translatesAutoresizingMaskIntoConstraints = NO;
    self.limitedBanner.backgroundColor = [UIColor secondarySystemBackgroundColor];
    self.limitedBanner.clipsToBounds = YES;
    self.limitedBanner.hidden = YES;
    // Add the banner to the view before any constraint that links it to self.view.
    [self.view addSubview:self.limitedBanner];

    UILabel *label = [UILabel new];
    label.text = @"Limited photo access";
    label.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightMedium];
    label.textColor = [UIColor secondaryLabelColor];
    label.translatesAutoresizingMaskIntoConstraints = NO;

    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    [button setTitle:@"Manage" forState:UIControlStateNormal];
    button.titleLabel.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightSemibold];
    button.translatesAutoresizingMaskIntoConstraints = NO;
    [button addTarget:self action:@selector(op_manageLimitedAccess) forControlEvents:UIControlEventTouchUpInside];
    button.accessibilityHint = @"Choose which photos Orbis Photos can see";

    [self.limitedBanner addSubview:label];
    [self.limitedBanner addSubview:button];
    [NSLayoutConstraint activateConstraints:@[
        [label.leadingAnchor constraintEqualToAnchor:self.limitedBanner.leadingAnchor constant:14.0],
        [label.centerYAnchor constraintEqualToAnchor:self.limitedBanner.centerYAnchor],
        [button.trailingAnchor constraintEqualToAnchor:self.limitedBanner.trailingAnchor constant:-12.0],
        [button.centerYAnchor constraintEqualToAnchor:self.limitedBanner.centerYAnchor],
        [button.leadingAnchor constraintGreaterThanOrEqualToAnchor:label.trailingAnchor constant:8.0],
        [self.limitedBanner.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.limitedBanner.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
    ]];
    self.bannerHeight = [self.limitedBanner.heightAnchor constraintEqualToConstant:0.0];
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        self.bannerHeight,
        [self.limitedBanner.topAnchor constraintEqualToAnchor:safe.topAnchor],
    ]];
}

- (void)op_setupStateView {
    self.stateView = [[OPStateView alloc] initWithFrame:CGRectZero];
    self.stateView.translatesAutoresizingMaskIntoConstraints = NO;
    __weak typeof(self) weakSelf = self;
    self.stateView.onButtonTap = ^{
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) return;
        if (strongSelf.needsAccess) {
            NSURL *url = [NSURL URLWithString:UIApplicationOpenSettingsURLString];
            if (url) [[UIApplication sharedApplication] openURL:url options:@{} completionHandler:nil];
        } else if (strongSelf.limited) {
            [strongSelf op_manageLimitedAccess];
        }
    };
    [self.view addSubview:self.stateView];
    [NSLayoutConstraint activateConstraints:@[
        [self.stateView.topAnchor constraintEqualToAnchor:self.collectionView.topAnchor],
        [self.stateView.leadingAnchor constraintEqualToAnchor:self.collectionView.leadingAnchor],
        [self.stateView.trailingAnchor constraintEqualToAnchor:self.collectionView.trailingAnchor],
        [self.stateView.bottomAnchor constraintEqualToAnchor:self.collectionView.bottomAnchor],
    ]];
}

- (void)op_setupNavItems {
    self.selectItem = [[UIBarButtonItem alloc] initWithTitle:@"Select"
                                                       style:UIBarButtonItemStylePlain
                                                      target:self
                                                      action:@selector(op_enterSelectMode)];
    self.selectItem.accessibilityLabel = @"Select photos";
    self.doneItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone
                                                                 target:self
                                                                 action:@selector(op_exitSelectMode)];
    self.selectAllItem = [[UIBarButtonItem alloc] initWithTitle:@"Select All"
                                                          style:UIBarButtonItemStylePlain
                                                         target:self
                                                         action:@selector(op_toggleSelectAll)];
    self.selectAllItem.enabled = NO;

    UIImage *sortImage = [UIImage systemImageNamed:@"line.3.horizontal.decrease.circle"];
    if (sortImage) {
        self.sortItem = [[UIBarButtonItem alloc] initWithImage:sortImage menu:[self op_sortMenu]];
    } else {
        self.sortItem = [[UIBarButtonItem alloc] initWithTitle:@"Sort" menu:[self op_sortMenu]];
    }
    self.sortItem.accessibilityLabel = @"Sort and group";

    self.shareItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAction
                                                                   target:self
                                                                   action:@selector(op_shareSelected:)];
    self.shareItem.accessibilityLabel = @"Share";
    self.favoriteItem = [[UIBarButtonItem alloc] initWithTitle:@"Favorite"
                                                         style:UIBarButtonItemStylePlain
                                                        target:self
                                                        action:@selector(op_favoriteSelected:)];
    self.deleteItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemTrash
                                                                    target:self
                                                                    action:@selector(op_deleteSelected:)];
    self.deleteItem.accessibilityLabel = @"Delete";

    UIBarButtonItem *flex = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemFlexibleSpace
                                                                          target:nil
                                                                          action:nil];
    self.toolbarItems = @[flex, self.shareItem, flex, self.favoriteItem, flex, self.deleteItem, flex];
    [self op_updateNavItems];
}

- (void)op_setupSearch {
    self.searchController = [[UISearchController alloc] initWithSearchResultsController:nil];
    // The UISearchResultsUpdating method lives in OPGridViewController+Query.m.
    self.searchController.searchResultsUpdater = (id<UISearchResultsUpdating>)self;
    self.searchController.obscuresBackgroundDuringPresentation = NO;
    self.searchController.hidesNavigationBarDuringPresentation = NO;
    UISearchBar *bar = self.searchController.searchBar;
    bar.placeholder = @"Search year, month, or type";
    bar.autocapitalizationType = UITextAutocapitalizationTypeNone;
    bar.autocorrectionType = UITextAutocorrectionTypeNo;
    bar.spellCheckingType = UITextSpellCheckingTypeNo;
    self.navigationItem.searchController = self.searchController;
    self.navigationItem.hidesSearchBarWhenScrolling = NO;
    self.definesPresentationContext = YES;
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

#pragma mark - Collection helpers and caching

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
    CGFloat width = self.lastLayoutWidth > 0.0 ? self.lastLayoutWidth : self.view.bounds.size.width;
    if (width <= 0.0) width = 768.0; // iPad 9.7" portrait fallback before first layout
    NSInteger columns = (NSInteger)floor(width / 170.0);
    columns = MAX(2, MIN(8, columns));
    CGFloat spacing = self.flow.minimumInteritemSpacing;
    CGFloat side = floor((width - spacing * (CGFloat)(columns - 1)) / (CGFloat)columns);
    return MAX(44.0, side);
}

- (CGSize)op_thumbnailTargetSize {
    CGFloat scale = self.traitCollection.displayScale > 0.0 ? self.traitCollection.displayScale : 2.0;
    CGFloat pixels = ceil([self op_cellSide] * scale);
    return CGSizeMake(pixels, pixels);
}

- (void)op_stopCaching {
    [self.thumbnailWindow stopWithFlatAssets:self.flatAssets];
}

- (void)op_updateCaching {
    if (!self.allowed) return;
    __weak typeof(self) weakSelf = self;
    [self.thumbnailWindow updateWithCollectionView:self.collectionView
                                        flatAssets:self.flatAssets
                                 indexForIndexPath:^NSUInteger(NSIndexPath *indexPath) {
        OPGridViewController *strongSelf = weakSelf;
        if (!strongSelf) return NSNotFound;
        NSUInteger index = NSNotFound;
        if (![strongSelf op_flatIndexForIndexPath:indexPath outIndex:&index]) return NSNotFound;
        return index;
    }
                              target:[self op_thumbnailTargetSize]];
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
    [self op_updateCaching];
}

@end
