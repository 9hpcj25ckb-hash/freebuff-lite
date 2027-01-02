// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - info sheet for one photo or video. All values come from
// PhotoKit metadata; no image data is loaded here.

#import "OPInfoViewController.h"
#import "OPUtil.h"

@interface OPInfoViewController () <UITableViewDataSource>

@property (nonatomic, strong) PHAsset *asset;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, copy) NSArray<NSString *> *sectionTitles;
@property (nonatomic, copy) NSArray<NSArray<NSArray<NSString *> *> *> *sections; // rows: @[title, value]

@end

@implementation OPInfoViewController

- (instancetype)initWithAsset:(PHAsset *)asset {
    self = [super initWithNibName:nil bundle:nil];
    if (!self) return nil;
    _asset = asset;
    self.title = @"Info";
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor blackColor];
    self.navigationItem.rightBarButtonItem =
        [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone
                                                       target:self
                                                       action:@selector(op_doneTapped)];

    self.tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.tableView.translatesAutoresizingMaskIntoConstraints = NO;
    self.tableView.dataSource = self;
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 46.0;
    self.tableView.allowsSelection = NO;
    self.tableView.backgroundColor = [UIColor blackColor];
    self.tableView.separatorColor = OPHairlineColor();
    self.tableView.separatorInset = UIEdgeInsetsMake(0.0, 16.0, 0.0, 0.0);
    self.tableView.sectionHeaderTopPadding = 0.0;
    [self.view addSubview:self.tableView];

    UILayoutGuide *guide = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [self.tableView.topAnchor constraintEqualToAnchor:guide.topAnchor],
        [self.tableView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.tableView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.tableView.bottomAnchor constraintEqualToAnchor:guide.bottomAnchor],
    ]];

    [self op_buildInitialRows];
    [self op_loadExtraMetadata];
}

- (void)op_doneTapped {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)op_buildInitialRows {
    PHAsset *asset = self.asset;
    if (!asset) return;

    NSMutableArray<NSArray<NSString *> *> *detailRows = [NSMutableArray array];
    [detailRows addObject:@[@"Date", OPFormatDateLong(asset.creationDate)]];
    NSDate *modified = asset.modificationDate;
    [detailRows addObject:@[@"Modified", modified ? OPFormatDateLong(modified) : @"Unknown"]];
    [detailRows addObject:@[@"Dimensions",
                            [NSString stringWithFormat:@"%lu × %lu",
                             (unsigned long)asset.pixelWidth, (unsigned long)asset.pixelHeight]]];
    [detailRows addObject:@[@"Type", OPAssetTypeText(asset)]];
    if (asset.mediaType == PHAssetMediaTypeVideo) {
        [detailRows addObject:@[@"Duration", OPFormatDuration(asset.duration)]];
    }
    [detailRows addObject:@[@"Favorite", asset.isFavorite ? @"Yes" : @"No"]];
    if (asset.location) {
        CLLocationCoordinate2D coordinate = asset.location.coordinate;
        [detailRows addObject:@[@"Location",
                                [NSString stringWithFormat:@"%.4f, %.4f",
                                 coordinate.latitude, coordinate.longitude]]];
    }

    // Filename and album list come from PhotoKit on a background queue.
    NSArray<NSArray<NSString *> *> *fileRows = @[@[@"Filename", @"…"], @[@"Albums", @"…"]];
    self.sectionTitles = @[@"Details", @"File"];
    self.sections = @[detailRows, fileRows];
    [self.tableView reloadData];
}

- (void)op_loadExtraMetadata {
    PHAsset *asset = self.asset;
    if (!asset) return;
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSString *filename = @"";
        NSInteger albumCount = 0;
        @autoreleasepool {
            filename = OPAssetFilename(asset);
            PHFetchResult<PHAssetCollection *> *albums =
                [PHAssetCollection fetchAssetCollectionsContainingAsset:asset
                                                               withType:PHAssetCollectionTypeAlbum
                                                                options:nil];
            albumCount = (NSInteger)albums.count;
        }
        OPRunOnMain(^{
            OPInfoViewController *strongSelf = weakSelf;
            if (!strongSelf) return;
            [strongSelf op_applyFilename:filename albumCount:albumCount];
        });
    });
}

- (void)op_applyFilename:(NSString *)filename albumCount:(NSInteger)albumCount {
    if (self.sections.count < 2) return;
    NSString *name = filename.length ? filename : @"Unknown";
    NSString *albumsText = albumCount <= 0
        ? @"None"
        : (albumCount == 1 ? @"1 album" : [NSString stringWithFormat:@"%ld albums", (long)albumCount]);
    NSMutableArray<NSArray<NSArray<NSString *> *> *> *sections = [self.sections mutableCopy];
    sections[1] = @[@[@"Filename", name], @[@"Albums", albumsText]];
    self.sections = sections;
    [self.tableView reloadData];
}

#pragma mark - Table

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    (void)tableView;
    return (NSInteger)self.sections.count;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView;
    return (NSInteger)self.sections[(NSUInteger)section].count;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    (void)tableView;
    return self.sectionTitles[(NSUInteger)section];
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString * const cellID = @"OPInfoCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cellID];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:cellID];
    }
    cell.backgroundColor = [UIColor blackColor];
    cell.contentView.backgroundColor = [UIColor blackColor];
    NSArray<NSString *> *row = self.sections[(NSUInteger)indexPath.section][(NSUInteger)indexPath.row];
    cell.textLabel.text = row[0];
    cell.textLabel.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightMedium];
    cell.textLabel.textColor = [UIColor whiteColor];
    cell.detailTextLabel.text = row[1];
    cell.detailTextLabel.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightRegular];
    cell.detailTextLabel.textColor = OPMutedTextColor();
    cell.detailTextLabel.numberOfLines = 0;
    cell.detailTextLabel.lineBreakMode = NSLineBreakByCharWrapping;
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    return cell;
}

- (void)tableView:(UITableView *)tableView willDisplayHeaderView:(UIView *)view forSection:(NSInteger)section {
    (void)tableView;
    (void)section;
    if (![view isKindOfClass:[UITableViewHeaderFooterView class]]) return;
    UITableViewHeaderFooterView *header = (UITableViewHeaderFooterView *)view;
    header.contentView.backgroundColor = [UIColor blackColor];
    header.textLabel.textColor = [UIColor colorWithWhite:0.55 alpha:1.0];
    header.textLabel.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightSemibold];
}

@end
