// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - Finder-style pitch-black sidebar (Photos source list).
//
// Finder influence: a quiet source list with small SF Symbol icons, rounded
// blue selection pills, hairline dividers and compact section titles. The
// background stays true #000000; text and dividers stay legible.

#import "OPSidebarView.h"
#import "OPUtil.h"

#pragma mark - Model

@interface OPSidebarItem ()
@property (nonatomic, assign, readwrite) NSInteger tag;
@property (nonatomic, copy, readwrite) NSString *title;
@property (nonatomic, copy, readwrite) NSString *symbol;
@end

@implementation OPSidebarItem

+ (instancetype)itemWithTag:(NSInteger)tag title:(NSString *)title symbol:(NSString *)symbol {
    OPSidebarItem *item = [OPSidebarItem new];
    item.tag = tag;
    item.title = title;
    item.symbol = symbol;
    return item;
}

@end

@implementation OPSidebarSection

+ (instancetype)sectionWithTitle:(NSString *)headerTitle
                           items:(NSArray<OPSidebarItem *> *)items
              showsDividerBefore:(BOOL)showsDividerBefore {
    OPSidebarSection *section = [OPSidebarSection new];
    section.headerTitle = headerTitle;
    section.items = items ?: @[];
    section.showsDividerBefore = showsDividerBefore;
    return section;
}

@end

#pragma mark - Row cell

@interface OPSidebarCell : UITableViewCell
@property (nonatomic, strong) UIView *pillView;
@property (nonatomic, strong) UIImageView *iconView;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, assign) BOOL dropHighlighted;
@property (nonatomic, assign) BOOL selectedForSidebar;
@property (nonatomic, assign) BOOL hovered;
- (void)configureWithItem:(OPSidebarItem *)item selected:(BOOL)selected;
@end

@implementation OPSidebarCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
    if (!self) return nil;
    self.backgroundColor = [UIColor blackColor];
    self.contentView.backgroundColor = [UIColor blackColor];
    self.selectionStyle = UITableViewCellSelectionStyleNone;

    _pillView = [[UIView alloc] init];
    _pillView.backgroundColor = [UIColor systemBlueColor];
    _pillView.layer.cornerRadius = 9.0;
    _pillView.clipsToBounds = YES;
    _pillView.hidden = YES;
    [self.contentView addSubview:_pillView];

    _iconView = [[UIImageView alloc] init];
    _iconView.contentMode = UIViewContentModeScaleAspectFit;
    _iconView.preferredSymbolConfiguration =
        [UIImageSymbolConfiguration configurationWithPointSize:15.0 weight:UIImageSymbolWeightMedium];
    _iconView.tintColor = [UIColor systemBlueColor];
    [self.contentView addSubview:_iconView];

    _titleLabel = [[UILabel alloc] init];
    _titleLabel.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightMedium];
    _titleLabel.textColor = [UIColor colorWithWhite:0.92 alpha:1.0];
    _titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    [self.contentView addSubview:_titleLabel];

    UIHoverGestureRecognizer *hover = [[UIHoverGestureRecognizer alloc] initWithTarget:self
                                                                               action:@selector(op_hoverChanged:)];
    [self addGestureRecognizer:hover];
    return self;
}

- (void)op_hoverChanged:(UIHoverGestureRecognizer *)recognizer {
    BOOL inside = (recognizer.state == UIGestureRecognizerStateBegan ||
                   recognizer.state == UIGestureRecognizerStateChanged);
    if (self.hovered == inside) return;
    self.hovered = inside;
    [self op_updateAppearanceForSelected:self.selectedForSidebar];
}

- (void)configureWithItem:(OPSidebarItem *)item selected:(BOOL)selected {
    UIImage *image = [UIImage systemImageNamed:item.symbol];
    if (!image) image = [UIImage systemImageNamed:@"photo"];
    self.iconView.image = image;
    self.titleLabel.text = item.title;
    self.accessibilityLabel = item.title;
    BOOL highlighted = self.dropHighlighted;
    self.dropHighlighted = NO;
    [self op_applySelected:selected];
    self.dropHighlighted = highlighted;
    if (highlighted) [self op_updateAppearanceForSelected:selected];
}

- (void)setDropHighlighted:(BOOL)dropHighlighted {
    if (_dropHighlighted == dropHighlighted) return;
    _dropHighlighted = dropHighlighted;
    [self op_updateAppearanceForSelected:self.selectedForSidebar];
}

- (void)op_updateAppearanceForSelected:(BOOL)selected {
    // macOS source list feel: a quiet translucent pill for the selected row,
    // accent-colored icons, and a faint hover pill under the pointer.
    if (selected) {
        self.pillView.hidden = NO;
        self.pillView.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.12];
        self.iconView.tintColor = [UIColor systemBlueColor];
        self.titleLabel.textColor = [UIColor whiteColor];
        self.titleLabel.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightSemibold];
    } else if (self.dropHighlighted) {
        self.pillView.hidden = NO;
        self.pillView.backgroundColor = [UIColor colorWithRed:0.12 green:0.48 blue:1.0 alpha:0.38];
        self.iconView.tintColor = [UIColor whiteColor];
        self.titleLabel.textColor = [UIColor whiteColor];
        self.titleLabel.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightSemibold];
    } else if (self.hovered) {
        self.pillView.hidden = NO;
        self.pillView.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.06];
        self.iconView.tintColor = [UIColor systemBlueColor];
        self.titleLabel.textColor = [UIColor whiteColor];
        self.titleLabel.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightMedium];
    } else {
        self.pillView.hidden = YES;
        self.pillView.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.12];
        self.iconView.tintColor = [UIColor systemBlueColor];
        self.titleLabel.textColor = [UIColor colorWithWhite:0.92 alpha:1.0];
        self.titleLabel.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightMedium];
    }
    UIAccessibilityTraits traits = UIAccessibilityTraitButton;
    if (selected) traits |= UIAccessibilityTraitSelected;
    self.accessibilityTraits = traits;
}

- (void)op_applySelected:(BOOL)selected {
    self.selectedForSidebar = selected;
    [self op_updateAppearanceForSelected:selected];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat width = self.contentView.bounds.size.width;
    CGFloat height = self.contentView.bounds.size.height;
    self.pillView.frame = CGRectMake(10.0, 3.0, MAX(0.0, width - 20.0), MAX(0.0, height - 6.0));
    self.iconView.frame = CGRectMake(26.0, floor((height - 20.0) / 2.0), 20.0, 20.0);
    self.titleLabel.frame = CGRectMake(54.0, 0.0, MAX(0.0, width - 54.0 - 12.0), height);
}

@end

#pragma mark - Section header

@interface OPSidebarHeaderView : UIView
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UIView *divider;
@property (nonatomic, assign) BOOL showsDivider;
@end

@implementation OPSidebarHeaderView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;
    self.backgroundColor = [UIColor blackColor];
    _divider = [[UIView alloc] init];
    _divider.backgroundColor = OPHairlineColor();
    [self addSubview:_divider];
    _titleLabel = [[UILabel alloc] init];
    _titleLabel.font = [UIFont systemFontOfSize:11.0 weight:UIFontWeightSemibold];
    _titleLabel.textColor = [UIColor colorWithWhite:0.48 alpha:1.0];
    _titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    [self addSubview:_titleLabel];
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat width = self.bounds.size.width;
    CGFloat height = self.bounds.size.height;
    CGFloat hair = 1.0 / MAX(1.0, self.traitCollection.displayScale);
    if (self.showsDivider) {
        CGFloat y = self.titleLabel.hidden ? floor((height - hair) / 2.0) : 0.0;
        self.divider.frame = CGRectMake(16.0, y, MAX(0.0, width - 32.0), hair);
    } else {
        self.divider.frame = CGRectZero;
    }
    if (!self.titleLabel.hidden) {
        self.titleLabel.frame = CGRectMake(20.0, height - 22.0, MAX(0.0, width - 40.0), 16.0);
    } else {
        self.titleLabel.frame = CGRectZero;
    }
}

@end

#pragma mark - Sidebar view

@interface OPSidebarView () <UITableViewDataSource, UITableViewDelegate, UIDropInteractionDelegate>
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UIButton *settingsButton;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, copy) NSArray<OPSidebarSection *> *sections;
@property (nonatomic, assign) NSInteger selectedTag;
@property (nonatomic, assign) NSInteger dropTargetTag;
@end

@implementation OPSidebarView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;
    self.backgroundColor = [UIColor blackColor];
    self.clipsToBounds = YES;
    _sections = @[];
    _dropTargetTag = NSNotFound;

    _titleLabel = [[UILabel alloc] init];
    _titleLabel.text = @"Photos";
    _titleLabel.font = [UIFont systemFontOfSize:22.0 weight:UIFontWeightBold];
    _titleLabel.textColor = [UIColor whiteColor];
    _titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    [self addSubview:_titleLabel];

    _settingsButton = [UIButton buttonWithType:UIButtonTypeSystem];
    UIImage *gear = [UIImage systemImageNamed:@"gearshape"];
    if (gear) {
        _settingsButton.configuration = nil;
        [_settingsButton setImage:gear forState:UIControlStateNormal];
    } else {
        [_settingsButton setTitle:@"Settings" forState:UIControlStateNormal];
    }
    _settingsButton.tintColor = [UIColor colorWithWhite:0.86 alpha:1.0];
    _settingsButton.accessibilityLabel = @"Orbis Photos settings";
    _settingsButton.frame = CGRectMake(0.0, 0.0, 40.0, 40.0);
    [_settingsButton addTarget:self action:@selector(op_settingsTapped) forControlEvents:UIControlEventTouchUpInside];
    OPAddHoverLift(_settingsButton);
    [self addSubview:_settingsButton];

    _tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleGrouped];
    _tableView.backgroundColor = [UIColor blackColor];
    _tableView.separatorStyle = UITableViewCellSeparatorStyleNone;
    _tableView.rowHeight = 36.0;
    _tableView.sectionHeaderTopPadding = 0.0;
    _tableView.showsVerticalScrollIndicator = YES;
    _tableView.indicatorStyle = UIScrollViewIndicatorStyleWhite;
    _tableView.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    _tableView.dataSource = self;
    _tableView.delegate = self;
    _tableView.sectionFooterHeight = 0.0;
    [_tableView registerClass:[OPSidebarCell class] forCellReuseIdentifier:@"OPSidebarCell"];
    [self addSubview:_tableView];
    UIDropInteraction *drop = [[UIDropInteraction alloc] initWithDelegate:self];
    [self addInteraction:drop];
    return self;
}

- (void)op_settingsTapped {
    if (self.onSettings) self.onSettings();
}

- (void)setSections:(NSArray<OPSidebarSection *> *)sections selectedTag:(NSInteger)tag {
    self.sections = sections ?: @[];
    self.selectedTag = tag;
    [self.tableView reloadData];
}

- (void)selectTag:(NSInteger)tag {
    if (self.selectedTag == tag) return;
    self.selectedTag = tag;
    [self op_updateVisibleSelection];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat top = self.safeAreaInsets.top;
    CGFloat bottom = self.safeAreaInsets.bottom;
    CGFloat width = self.bounds.size.width;
    CGFloat height = self.bounds.size.height;
    self.titleLabel.frame = CGRectMake(20.0, top + 8.0, MAX(0.0, width - 64.0), 32.0);
    self.settingsButton.frame = CGRectMake(MAX(0.0, width - 48.0), top + 4.0, 40.0, 40.0);
    CGFloat tableTop = top + 48.0;
    self.tableView.frame = CGRectMake(0.0, tableTop, width, MAX(0.0, height - tableTop - bottom));
}

#pragma mark - Table

- (nullable OPSidebarItem *)op_itemAtIndexPath:(NSIndexPath *)indexPath {
    if (!indexPath || indexPath.section < 0 || (NSUInteger)indexPath.section >= self.sections.count) return nil;
    OPSidebarSection *section = self.sections[(NSUInteger)indexPath.section];
    if (indexPath.row < 0 || (NSUInteger)indexPath.row >= section.items.count) return nil;
    return section.items[(NSUInteger)indexPath.row];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    (void)tableView;
    return (NSInteger)self.sections.count;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView;
    if (section < 0 || (NSUInteger)section >= self.sections.count) return 0;
    return (NSInteger)self.sections[(NSUInteger)section].items.count;
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
    (void)tableView;
    if (section < 0 || (NSUInteger)section >= self.sections.count) return 0.0;
    OPSidebarSection *model = self.sections[(NSUInteger)section];
    if (model.headerTitle.length > 0) return 36.0;
    return model.showsDividerBefore ? 12.0 : 4.0;
}

- (nullable UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    (void)tableView;
    if (section < 0 || (NSUInteger)section >= self.sections.count) return nil;
    OPSidebarSection *model = self.sections[(NSUInteger)section];
    OPSidebarHeaderView *header = [[OPSidebarHeaderView alloc] initWithFrame:CGRectZero];
    header.showsDivider = model.showsDividerBefore;
    header.titleLabel.text = model.headerTitle;
    header.titleLabel.hidden = (model.headerTitle.length == 0);
    return header;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    OPSidebarCell *cell = (OPSidebarCell *)[tableView dequeueReusableCellWithIdentifier:@"OPSidebarCell" forIndexPath:indexPath];
    OPSidebarItem *item = [self op_itemAtIndexPath:indexPath];
    if (item) {
        [cell configureWithItem:item selected:(item.tag == self.selectedTag)];
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:NO];
    OPSidebarItem *item = [self op_itemAtIndexPath:indexPath];
    if (!item) return;
    BOOL changed = (item.tag != self.selectedTag);
    if (changed) {
        self.selectedTag = item.tag;
        [self op_updateVisibleSelection];
    }
    if (self.onSelect) self.onSelect(item);
}

- (void)op_updateVisibleSelection {
    for (NSIndexPath *indexPath in self.tableView.indexPathsForVisibleRows) {
        OPSidebarCell *cell = (OPSidebarCell *)[self.tableView cellForRowAtIndexPath:indexPath];
        if (![cell isKindOfClass:[OPSidebarCell class]]) continue;
        OPSidebarItem *item = [self op_itemAtIndexPath:indexPath];
        if (item) [cell configureWithItem:item selected:(item.tag == self.selectedTag)];
    }
}


#pragma mark - Drag and drop onto rows

- (nullable OPSidebarItem *)op_itemForDropSession:(id<UIDropSession>)session {
    if (!self.onDropAssets || !self.canDropOnItem) return nil;
    CGPoint point = [session locationInView:self.tableView];
    if (!CGRectContainsPoint(self.tableView.bounds, point)) return nil;
    NSIndexPath *indexPath = [self.tableView indexPathForRowAtPoint:point];
    if (!indexPath) return nil;
    return [self op_itemAtIndexPath:indexPath];
}

- (void)op_setDropTargetTag:(NSInteger)tag {
    if (self.dropTargetTag == tag) return;
    self.dropTargetTag = tag;
    for (NSIndexPath *indexPath in self.tableView.indexPathsForVisibleRows) {
        OPSidebarCell *cell = (OPSidebarCell *)[self.tableView cellForRowAtIndexPath:indexPath];
        if (![cell isKindOfClass:[OPSidebarCell class]]) continue;
        OPSidebarItem *item = [self op_itemAtIndexPath:indexPath];
        cell.dropHighlighted = (item != nil && item.tag == tag);
    }
}

- (BOOL)dropInteraction:(UIDropInteraction *)interaction canHandleSession:(id<UIDropSession>)session {
    (void)interaction;
    if (!self.onDropAssets || !self.canDropOnItem) return NO;
    for (UIDragItem *item in session.items) {
        if ([item.localObject isKindOfClass:[NSString class]]) return YES;
    }
    return NO;
}

- (UIDropProposal *)dropInteraction:(UIDropInteraction *)interaction sessionDidUpdate:(id<UIDropSession>)session {
    (void)interaction;
    OPSidebarItem *item = [self op_itemForDropSession:session];
    if (item && self.canDropOnItem && self.canDropOnItem(item)) {
        [self op_setDropTargetTag:item.tag];
        UIDropProposal *proposal = [[UIDropProposal alloc] initWithDropOperation:UIDropOperationCopy];
        proposal.precise = YES;
        return proposal;
    }
    [self op_setDropTargetTag:NSNotFound];
    return [[UIDropProposal alloc] initWithDropOperation:UIDropOperationForbidden];
}

- (void)dropInteraction:(UIDropInteraction *)interaction sessionDidExit:(id<UIDropSession>)session {
    (void)interaction;
    (void)session;
    [self op_setDropTargetTag:NSNotFound];
}

- (void)dropInteraction:(UIDropInteraction *)interaction performDrop:(id<UIDropSession>)session {
    (void)interaction;
    OPSidebarItem *item = [self op_itemForDropSession:session];
    NSMutableArray<NSString *> *identifiers = [NSMutableArray array];
    for (UIDragItem *dragItem in session.items) {
        if ([dragItem.localObject isKindOfClass:[NSString class]]) {
            [identifiers addObject:(NSString *)dragItem.localObject];
        }
    }
    [self op_setDropTargetTag:NSNotFound];
    if (!item || identifiers.count == 0 || !self.onDropAssets) return;
    NSArray<NSString *> *wanted = [identifiers copy];
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSMutableArray<PHAsset *> *assets = [NSMutableArray array];
        PHFetchResult<PHAsset *> *result = [PHAsset fetchAssetsWithLocalIdentifiers:wanted options:nil];
        [result enumerateObjectsUsingBlock:^(PHAsset *asset, NSUInteger idx, BOOL *stop) {
            (void)idx;
            (void)stop;
            if (asset) [assets addObject:asset];
        }];
        NSArray<PHAsset *> *resolved = [assets copy];
        OPRunOnMain(^{
            OPSidebarView *strongSelf = weakSelf;
            if (strongSelf && strongSelf.onDropAssets && resolved.count > 0) {
                strongSelf.onDropAssets(resolved, item);
            }
        });
    });
}

@end
