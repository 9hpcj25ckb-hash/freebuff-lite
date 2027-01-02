// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - grid header: big date title and the Years / Months / Days /
// All Photos segmented control, plus the title update while scrolling.

#import "OPGridViewController+Private.h"

static const CGFloat OPHeaderHeight = 86.0;

@implementation OPGridViewController (OPHeader)

- (void)op_setupHeader {
    self.headerView = [UIView new];
    self.headerView.translatesAutoresizingMaskIntoConstraints = NO;
    self.headerView.backgroundColor = [UIColor blackColor];
    [self.view addSubview:self.headerView];

    self.dateTitleLabel = [UILabel new];
    self.dateTitleLabel.font = [UIFont systemFontOfSize:26.0 weight:UIFontWeightSemibold];
    self.dateTitleLabel.textColor = [UIColor whiteColor];
    self.dateTitleLabel.adjustsFontSizeToFitWidth = YES;
    self.dateTitleLabel.minimumScaleFactor = 0.55;
    self.dateTitleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    self.dateTitleLabel.text = [self op_defaultHeaderTitle];
    [self.headerView addSubview:self.dateTitleLabel];

    self.viewModeControl = [[UISegmentedControl alloc] initWithItems:@[@"Years", @"Months", @"Days", @"All Photos"]];
    self.viewModeControl.selectedSegmentIndex = (NSInteger)self.viewMode;
    self.viewModeControl.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.06];
    self.viewModeControl.selectedSegmentTintColor = [UIColor colorWithWhite:1.0 alpha:0.20];
    NSDictionary<NSAttributedStringKey, id> *normalText = @{
        NSForegroundColorAttributeName: [UIColor colorWithWhite:0.72 alpha:1.0],
        NSFontAttributeName: [UIFont systemFontOfSize:12.5 weight:UIFontWeightMedium],
    };
    NSDictionary<NSAttributedStringKey, id> *selectedText = @{
        NSForegroundColorAttributeName: [UIColor whiteColor],
        NSFontAttributeName: [UIFont systemFontOfSize:12.5 weight:UIFontWeightSemibold],
    };
    [self.viewModeControl setTitleTextAttributes:normalText forState:UIControlStateNormal];
    [self.viewModeControl setTitleTextAttributes:selectedText forState:UIControlStateSelected];
    self.viewModeControl.accessibilityLabel = @"Photo grouping";
    [self.viewModeControl addTarget:self
                             action:@selector(op_viewModeChanged:)
                   forControlEvents:UIControlEventValueChanged];
    [self.headerView addSubview:self.viewModeControl];

    [NSLayoutConstraint activateConstraints:@[
        [self.headerView.topAnchor constraintEqualToAnchor:self.limitedBanner.bottomAnchor],
        [self.headerView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.headerView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.headerView.heightAnchor constraintEqualToConstant:OPHeaderHeight],
    ]];
}

- (void)op_viewModeChanged:(UISegmentedControl *)sender {
    [self op_applyViewMode:(OPGroupingMode)sender.selectedSegmentIndex];
}

- (void)op_applyViewMode:(OPGroupingMode)mode {
    if (mode < OPGroupingModeYears || mode > OPGroupingModeAll) return;
    if (self.selectMode) [self op_exitSelectMode];
    self.viewMode = mode;
    if (self.viewModeControl.selectedSegmentIndex != (NSInteger)mode) {
        self.viewModeControl.selectedSegmentIndex = (NSInteger)mode;
    }
    [self op_buildSections];
    [self op_reload];
    [self op_scrollToTop];
    [self op_updateHeaderTitle];
}

- (NSString *)op_defaultHeaderTitle {
    if (self.viewMode == OPGroupingModeAll) return @"All Photos";
    return self.screenTitle.length ? self.screenTitle : @"Photos";
}

- (void)op_updateHeaderTitle {
    NSString *title = nil;
    if (self.viewMode == OPGroupingModeAll) {
        title = @"All Photos";
    } else if (self.sections.count > 0) {
        NSInteger topSection = NSIntegerMax;
        for (NSIndexPath *indexPath in self.collectionView.indexPathsForVisibleItems) {
            if (indexPath.section < topSection) topSection = indexPath.section;
        }
        if (topSection >= 0 && (NSUInteger)topSection < self.sections.count) {
            title = self.sections[(NSUInteger)topSection].title;
        }
    }
    if (title.length == 0) title = [self op_defaultHeaderTitle];
    if (![self.dateTitleLabel.text isEqualToString:title]) self.dateTitleLabel.text = title;
}

@end
