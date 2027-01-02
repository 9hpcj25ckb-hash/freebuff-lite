// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - grid view setup: limited-access banner, collection view,
// state view, navigation items and search bar. All views are added to the
// hierarchy before constraints that link them to the root view.

#import "OPGridViewController+Private.h"

static NSString * const kOPAssetCellID = @"OPAssetCell";
static NSString * const kOPHeaderID = @"OPDateHeaderView";

@implementation OPGridViewController (OPSetup)

- (void)op_setupBanner {
    self.limitedBanner = [UIView new];
    self.limitedBanner.translatesAutoresizingMaskIntoConstraints = NO;
    self.limitedBanner.backgroundColor = [UIColor blackColor];
    self.limitedBanner.clipsToBounds = YES;
    self.limitedBanner.hidden = YES;
    // Add the banner to the view before any constraint that links it to self.view.
    [self.view addSubview:self.limitedBanner];

    UILabel *label = [UILabel new];
    label.text = @"Limited photo access";
    label.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightMedium];
    label.textColor = [UIColor colorWithWhite:0.86 alpha:1.0];
    label.translatesAutoresizingMaskIntoConstraints = NO;

    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    [button setTitle:@"Manage" forState:UIControlStateNormal];
    button.titleLabel.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightSemibold];
    button.tintColor = [UIColor systemBlueColor];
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

- (void)op_setupCollectionView {
    self.flow = [UICollectionViewFlowLayout new];
    self.flow.minimumInteritemSpacing = 2.0;
    self.flow.minimumLineSpacing = 2.0;
    self.flow.sectionInset = UIEdgeInsetsMake(2.0, 2.0, 28.0, 2.0);

    self.collectionView = [[UICollectionView alloc] initWithFrame:CGRectZero collectionViewLayout:self.flow];
    self.collectionView.translatesAutoresizingMaskIntoConstraints = NO;
    self.collectionView.backgroundColor = [UIColor blackColor];
    // Data source and layout delegate methods live in OPGridViewController+DataSource.m.
    self.collectionView.dataSource = (id<UICollectionViewDataSource>)self;
    self.collectionView.delegate = (id<UICollectionViewDelegateFlowLayout>)self;
    self.collectionView.alwaysBounceVertical = YES;
    self.collectionView.decelerationRate = UIScrollViewDecelerationRateFast;
    self.collectionView.delaysContentTouches = NO;
    self.collectionView.showsVerticalScrollIndicator = YES;
    self.collectionView.indicatorStyle = UIScrollViewIndicatorStyleWhite;
    self.collectionView.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentAutomatic;
    // Drag out to other apps or Orbis targets. The collection view's built-in
    // drag interaction owns the long press; the drag delegate in
    // OPGridViewController+DragDrop.m implements the SDK's required selector
    // collectionView:itemsForBeginningDragSession:atIndexPath: (the old code
    // used the wrong selector name, so UIKit never started a drag session).
    self.collectionView.dragInteractionEnabled = YES;
    self.collectionView.dragDelegate = (id<UICollectionViewDragDelegate>)self;
    [self.collectionView addInteraction:[[UIDropInteraction alloc] initWithDelegate:(id<UIDropInteractionDelegate>)self]];
    [self.collectionView registerClass:[OPAssetCell class] forCellWithReuseIdentifier:kOPAssetCellID];
    [self.collectionView registerClass:[OPDateHeaderView class]
            forSupplementaryViewOfKind:UICollectionElementKindSectionHeader
                   withReuseIdentifier:kOPHeaderID];
    [self.view addSubview:self.collectionView];

    // Taps go through UIKit's native selection path (didSelectItemAtIndexPath),
    // which does not fight the drag interaction's long press. Selecting a cell
    // is undone at once in the delegate and OPAssetCell ignores the visual
    // selected/highlighted states, so only our Select mode draws a checkmark.
    // No custom tap recognizer is added here: the old one swallowed touches
    // and stopped the system drag long press from ever starting.
    self.collectionView.allowsSelection = YES;
    self.collectionView.allowsMultipleSelection = NO;

    [NSLayoutConstraint activateConstraints:@[
        [self.collectionView.topAnchor constraintEqualToAnchor:self.headerView.bottomAnchor],
        [self.collectionView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.collectionView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.collectionView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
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
    self.sortItem.accessibilityLabel = @"Sort";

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
    bar.searchBarStyle = UISearchBarStyleMinimal;
    bar.barStyle = UIBarStyleBlack;
    bar.tintColor = [UIColor whiteColor];
    bar.autocapitalizationType = UITextAutocapitalizationTypeNone;
    bar.autocorrectionType = UITextAutocorrectionTypeNo;
    bar.spellCheckingType = UITextSpellCheckingTypeNo;
    bar.searchTextField.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.12];
    bar.searchTextField.textColor = [UIColor whiteColor];
    bar.searchTextField.tintColor = [UIColor whiteColor];
    self.navigationItem.searchController = self.searchController;
    self.navigationItem.hidesSearchBarWhenScrolling = NO;
    self.definesPresentationContext = YES;
}

@end
