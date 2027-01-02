// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - albums list (Albums tab, or Shared Albums from the sidebar).
//
// Lists the useful smart albums (Favorites, Videos, Live Photos, Screenshots,
// Slo-mo, Time-lapse, Panoramas) and every album the user made, or only shared
// albums in shared-only mode. Each row shows one small poster thumbnail; the
// list is built on a background queue and is reloaded when the photo library
// changes. The album model and row cell live in OPAlbumsSupport.h/.m.
// The list is pitch black with Finder-like section titles and clean dividers.

#import "OPAlbumsViewController.h"
#import "OPAlbumsSupport.h"
#import "OPGridViewController.h"
#import "OPStateView.h"
#import "OPUtil.h"
#import "OPDiag.h"
#import <PhotosUI/PhotosUI.h>

#pragma mark - Section header

@interface OPAlbumSectionHeaderView : UIView
@property (nonatomic, strong) UILabel *titleLabel;
@end

@implementation OPAlbumSectionHeaderView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;
    self.backgroundColor = [UIColor blackColor];
    _titleLabel = [[UILabel alloc] init];
    _titleLabel.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightSemibold];
    _titleLabel.textColor = [UIColor colorWithWhite:0.55 alpha:1.0];
    _titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    [self addSubview:_titleLabel];
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    self.titleLabel.frame = CGRectMake(20.0, self.bounds.size.height - 24.0,
                                       MAX(0.0, self.bounds.size.width - 40.0), 16.0);
}

@end

#pragma mark - Albums view controller

@interface OPAlbumsViewController () <UITableViewDataSource, UITableViewDelegate, PHPhotoLibraryChangeObserver>

@property (nonatomic, copy) NSArray<OPAlbum *> *smartAlbums;
@property (nonatomic, copy) NSArray<OPAlbum *> *userAlbums;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) OPStateView *stateView;

@property (nonatomic, assign) BOOL sharedOnly;
@property (nonatomic, assign) BOOL loading;
@property (nonatomic, assign) BOOL allowed;
@property (nonatomic, assign) BOOL limited;
@property (nonatomic, assign) BOOL needsAccess;
@property (nonatomic, assign) BOOL requestingAccess;
@property (nonatomic, assign) BOOL needsReload;
@property (nonatomic, assign) NSUInteger loadGeneration;

@end

@implementation OPAlbumsViewController

- (instancetype)initWithNibName:(NSString *)nibNameOrNil bundle:(NSBundle *)nibBundleOrNil {
    self = [super initWithNibName:nibNameOrNil bundle:nibBundleOrNil];
    if (!self) return nil;
    _smartAlbums = @[];
    _userAlbums = @[];
    return self;
}

- (instancetype)initWithSharedAlbumsOnly:(BOOL)sharedOnly {
    self = [self initWithNibName:nil bundle:nil];
    if (self) _sharedOnly = sharedOnly;
    return self;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [[PHPhotoLibrary sharedPhotoLibrary] unregisterChangeObserver:self];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    OPDiagLog(@"OPAlbumsViewController viewDidLoad: start");
    self.view.backgroundColor = [UIColor blackColor];
    self.title = self.sharedOnly ? @"Shared Albums" : @"Albums";
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;

    self.tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.tableView.translatesAutoresizingMaskIntoConstraints = NO;
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.rowHeight = 66.0;
    self.tableView.backgroundColor = [UIColor blackColor];
    self.tableView.separatorColor = OPHairlineColor();
    self.tableView.separatorInset = UIEdgeInsetsMake(0.0, 82.0, 0.0, 0.0);
    self.tableView.sectionHeaderTopPadding = 0.0;
    self.tableView.indicatorStyle = UIScrollViewIndicatorStyleWhite;
    self.tableView.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentAutomatic;
    [self.tableView registerClass:[OPAlbumCell class] forCellReuseIdentifier:kOPAlbumCellID];
    [self.view addSubview:self.tableView];
    [NSLayoutConstraint activateConstraints:@[
        [self.tableView.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [self.tableView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.tableView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.tableView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
    ]];

    self.stateView = [[OPStateView alloc] initWithFrame:CGRectZero];
    self.stateView.translatesAutoresizingMaskIntoConstraints = NO;
    __weak typeof(self) weakSelf = self;
    self.stateView.onButtonTap = ^{
        OPAlbumsViewController *strongSelf = weakSelf;
        if (!strongSelf) return;
        if (strongSelf.needsAccess) {
            NSURL *url = [NSURL URLWithString:UIApplicationOpenSettingsURLString];
            if (url) [[UIApplication sharedApplication] openURL:url options:@{} completionHandler:nil];
        } else if (strongSelf.limited) {
            [strongSelf op_manageLimitedAccess];
        }
    };
    [self.view addSubview:self.stateView];
    UILayoutGuide *guide = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [self.stateView.topAnchor constraintEqualToAnchor:guide.topAnchor],
        [self.stateView.leadingAnchor constraintEqualToAnchor:guide.leadingAnchor],
        [self.stateView.trailingAnchor constraintEqualToAnchor:guide.trailingAnchor],
        [self.stateView.bottomAnchor constraintEqualToAnchor:guide.bottomAnchor],
    ]];

    [[PHPhotoLibrary sharedPhotoLibrary] registerChangeObserver:self];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(op_appWillEnterForeground:)
                                                 name:UIApplicationWillEnterForegroundNotification
                                               object:nil];
    OPDiagLog(@"OPAlbumsViewController viewDidLoad: end");
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self op_refreshAccess];
    if (self.allowed) {
        self.needsReload = NO;
        [self op_reloadAlbums];
    }
}

- (void)op_appWillEnterForeground:(NSNotification *)note {
    (void)note;
    [self op_refreshAccess];
    if (self.allowed) [self op_reloadAlbums];
}

#pragma mark - Access

- (void)op_refreshAccess {
    PHAuthorizationStatus status = [PHPhotoLibrary authorizationStatusForAccessLevel:PHAccessLevelReadWrite];
    BOOL allowed = OPIsAuthorizedStatus(status);
    self.allowed = allowed;
    self.limited = (status == PHAuthorizationStatusLimited);
    self.needsAccess = (!allowed && status != PHAuthorizationStatusNotDetermined);

    if (allowed) {
        [self op_updateLimitedFooter];
    } else if (status == PHAuthorizationStatusNotDetermined) {
        if (!self.requestingAccess) {
            self.requestingAccess = YES;
            __weak typeof(self) weakSelf = self;
            OPRequestPhotoAccess(^(BOOL granted, BOOL limited) {
                (void)limited;
                OPAlbumsViewController *strongSelf = weakSelf;
                if (!strongSelf) return;
                strongSelf.requestingAccess = NO;
                [strongSelf op_refreshAccess];
                if (granted) [strongSelf op_reloadAlbums];
            });
        }
    } else {
        self.loadGeneration++;
        self.loading = NO;
        self.smartAlbums = @[];
        self.userAlbums = @[];
        [self op_updateLimitedFooter];
        [self.tableView reloadData];
    }
    [self op_updateState];
}

- (void)op_updateLimitedFooter {
    if (!(self.allowed && self.limited)) {
        self.tableView.tableFooterView = nil;
        return;
    }
    UIView *footer = [[UIView alloc] initWithFrame:CGRectMake(0.0, 0.0, self.tableView.bounds.size.width, 56.0)];
    footer.backgroundColor = [UIColor blackColor];
    footer.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    [button setTitle:@"Limited photo access · Manage" forState:UIControlStateNormal];
    button.titleLabel.font = [UIFont systemFontOfSize:14.0 weight:UIFontWeightMedium];
    button.tintColor = [UIColor systemBlueColor];
    button.backgroundColor = [UIColor blackColor];
    button.frame = footer.bounds;
    button.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    button.accessibilityHint = @"Choose which photos Orbis Photos can see";
    [button addTarget:self action:@selector(op_manageLimitedAccess) forControlEvents:UIControlEventTouchUpInside];
    [footer addSubview:button];
    self.tableView.tableFooterView = footer;
}

- (void)op_manageLimitedAccess {
    if (@available(iOS 14.0, *)) {
        __weak typeof(self) weakSelf = self;
        [[PHPhotoLibrary sharedPhotoLibrary]
            presentLimitedLibraryPickerFromViewController:self
                                         completionHandler:^(NSArray<NSString *> *addedAssetLocalIdentifiers) {
            (void)addedAssetLocalIdentifiers;
            OPRunOnMain(^{
                OPAlbumsViewController *strongSelf = weakSelf;
                if (!strongSelf) return;
                [strongSelf op_refreshAccess];
                if (strongSelf.allowed) [strongSelf op_reloadAlbums];
            });
        }];
    }
}

- (void)op_updateState {
    if (self.needsAccess) {
        [self.stateView showMessage:@"Orbis Photos needs access to your photos.\nAllow Photos access in Settings."
                         buttonTitle:@"Open Settings"];
        self.stateView.hidden = NO;
        return;
    }
    if (!self.allowed) {
        [self.stateView showLoadingWithText:@"Opening Photo Library…"];
        self.stateView.hidden = NO;
        return;
    }
    if (self.smartAlbums.count == 0 && self.userAlbums.count == 0) {
        if (self.loading) {
            [self.stateView showLoadingWithText:@"Loading Albums…"];
        } else if (self.sharedOnly) {
            [self.stateView showMessage:@"No Shared Albums\nAlbums you share or join in Photos appear here."
                             buttonTitle:nil];
        } else {
            [self.stateView showMessage:@"No Albums\nAlbums you create in Photos appear here." buttonTitle:nil];
        }
        self.stateView.hidden = NO;
        return;
    }
    self.stateView.hidden = YES;
}

#pragma mark - Loading

+ (nullable OPAlbum *)op_makeAlbumWithCollection:(PHAssetCollection *)collection {
    PHFetchOptions *options = [PHFetchOptions new];
    options.sortDescriptors = @[[NSSortDescriptor sortDescriptorWithKey:@"creationDate" ascending:NO]];
    PHFetchResult<PHAsset *> *assets = [PHAsset fetchAssetsInAssetCollection:collection options:options];
    if (assets.count == 0) return nil; // Empty albums are not listed.
    OPAlbum *album = [OPAlbum new];
    album.collection = collection;
    album.title = collection.localizedTitle.length ? collection.localizedTitle : @"Album";
    album.count = (NSInteger)assets.count;
    album.poster = assets.firstObject;
    return album;
}

- (void)op_reloadAlbums {
    if (!self.allowed) return;
    NSUInteger generation = ++self.loadGeneration;
    if (self.smartAlbums.count == 0 && self.userAlbums.count == 0) {
        self.loading = YES;
        [self op_updateState];
    }
    BOOL sharedOnly = self.sharedOnly;
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSMutableArray<OPAlbum *> *smart = [NSMutableArray array];
        NSMutableArray<OPAlbum *> *user = [NSMutableArray array];
        @autoreleasepool {
            if (sharedOnly) {
                PHFetchResult<PHAssetCollection *> *sharedCollections =
                    [PHAssetCollection fetchAssetCollectionsWithType:PHAssetCollectionTypeAlbum
                                                             subtype:PHAssetCollectionSubtypeAlbumCloudShared
                                                             options:nil];
                [sharedCollections enumerateObjectsUsingBlock:^(PHAssetCollection *collection, NSUInteger idx, BOOL *stop) {
                    (void)idx;
                    (void)stop;
                    @autoreleasepool {
                        OPAlbum *album = [OPAlbumsViewController op_makeAlbumWithCollection:collection];
                        if (album && album.title.length > 0) [user addObject:album];
                    }
                }];
            } else {
                NSArray<NSNumber *> *smartSubtypes = @[
                    @(PHAssetCollectionSubtypeSmartAlbumFavorites),
                    @(PHAssetCollectionSubtypeSmartAlbumVideos),
                    @(PHAssetCollectionSubtypeSmartAlbumLivePhotos),
                    @(PHAssetCollectionSubtypeSmartAlbumScreenshots),
                    @(PHAssetCollectionSubtypeSmartAlbumSlomoVideos),
                    @(PHAssetCollectionSubtypeSmartAlbumTimelapses),
                    @(PHAssetCollectionSubtypeSmartAlbumPanoramas),
                ];
                for (NSNumber *subtypeNumber in smartSubtypes) {
                    PHAssetCollectionSubtype subtype = (PHAssetCollectionSubtype)subtypeNumber.integerValue;
                    PHAssetCollection *collection =
                        [PHAssetCollection fetchAssetCollectionsWithType:PHAssetCollectionTypeSmartAlbum
                                                                 subtype:subtype
                                                                 options:nil].firstObject;
                    if (!collection) continue;
                    OPAlbum *album = [OPAlbumsViewController op_makeAlbumWithCollection:collection];
                    if (album) [smart addObject:album];
                }

                PHFetchResult<PHAssetCollection *> *userCollections =
                    [PHAssetCollection fetchAssetCollectionsWithType:PHAssetCollectionTypeAlbum
                                                             subtype:PHAssetCollectionSubtypeAny
                                                             options:nil];
                [userCollections enumerateObjectsUsingBlock:^(PHAssetCollection *collection, NSUInteger idx, BOOL *stop) {
                    (void)idx;
                    (void)stop;
                    @autoreleasepool {
                        OPAlbum *album = [OPAlbumsViewController op_makeAlbumWithCollection:collection];
                        if (album && album.title.length > 0) [user addObject:album];
                    }
                }];
            }
            [user sortUsingComparator:^NSComparisonResult(OPAlbum *a, OPAlbum *b) {
                return [a.title localizedCaseInsensitiveCompare:b.title];
            }];
        }
        OPRunOnMain(^{
            OPAlbumsViewController *strongSelf = weakSelf;
            if (!strongSelf || strongSelf.loadGeneration != generation) return;
            strongSelf.loading = NO;
            strongSelf.smartAlbums = [smart copy];
            strongSelf.userAlbums = [user copy];
            [strongSelf.tableView reloadData];
            [strongSelf op_updateState];
        });
    });
}

#pragma mark - Photo library changes

- (void)photoLibraryDidChange:(PHChange *)changeInstance {
    (void)changeInstance;
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        OPAlbumsViewController *strongSelf = weakSelf;
        if (!strongSelf) return;
        if (!strongSelf.allowed) {
            [strongSelf op_refreshAccess];
            return;
        }
        if (strongSelf.view.window == nil) {
            strongSelf.needsReload = YES;
            return;
        }
        [strongSelf op_reloadAlbums];
    });
}

#pragma mark - Table

- (NSArray<OPAlbum *> *)op_albumsForSection:(NSInteger)section {
    if (self.smartAlbums.count > 0) {
        return section == 0 ? self.smartAlbums : self.userAlbums;
    }
    return self.userAlbums;
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    (void)tableView;
    NSInteger count = 0;
    if (self.smartAlbums.count > 0) count++;
    if (self.userAlbums.count > 0) count++;
    return count;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView;
    return (NSInteger)[self op_albumsForSection:section].count;
}

- (NSString *)op_sectionTitleForSection:(NSInteger)section {
    if (self.sharedOnly) return @"Shared Albums";
    if (self.smartAlbums.count > 0 && section == 0) return @"Media Types";
    return @"My Albums";
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
    (void)tableView;
    (void)section;
    return 44.0;
}

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    (void)tableView;
    OPAlbumSectionHeaderView *header = [[OPAlbumSectionHeaderView alloc] initWithFrame:CGRectZero];
    header.titleLabel.text = [[self op_sectionTitleForSection:section] uppercaseString];
    return header;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    OPAlbumCell *cell = (OPAlbumCell *)[tableView dequeueReusableCellWithIdentifier:kOPAlbumCellID
                                                                       forIndexPath:indexPath];
    NSArray<OPAlbum *> *albums = [self op_albumsForSection:indexPath.section];
    if (indexPath.row >= 0 && (NSUInteger)indexPath.row < albums.count) {
        [cell configureWithAlbum:albums[(NSUInteger)indexPath.row]];
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    NSArray<OPAlbum *> *albums = [self op_albumsForSection:indexPath.section];
    if (indexPath.row < 0 || (NSUInteger)indexPath.row >= albums.count) return;
    OPAlbum *album = albums[(NSUInteger)indexPath.row];
    OPGridViewController *grid = [[OPGridViewController alloc] initWithAssetCollection:album.collection
                                                                                 title:album.title];
    [self.navigationController pushViewController:grid animated:YES];
}

- (void)tableView:(UITableView *)tableView
  didEndDisplayingCell:(UITableViewCell *)cell
    forRowAtIndexPath:(NSIndexPath *)indexPath {
    (void)tableView;
    (void)indexPath;
    if ([cell isKindOfClass:[OPAlbumCell class]]) [(OPAlbumCell *)cell cancelPosterRequest];
}

@end
