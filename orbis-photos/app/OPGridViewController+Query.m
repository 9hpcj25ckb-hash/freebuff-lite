// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - grid search and sort/group controls.
// Filtering runs on a background queue; the UI updates on the main queue.

#import "OPGridViewController+Private.h"

@interface OPGridViewController (OPQuery) <UISearchResultsUpdating>
@end

@implementation OPGridViewController (OPQuery)

#pragma mark - Search

- (void)updateSearchResultsForSearchController:(UISearchController *)searchController {
    NSString *query = [searchController.searchBar.text stringByTrimmingCharactersInSet:
                       [NSCharacterSet whitespaceAndNewlineCharacterSet]];
    [self op_applySearchQuery:query ?: @""];
}

- (void)op_applySearchQuery:(NSString *)query {
    if (query == nil) query = @"";
    if ([query isEqualToString:self.searchQuery]) return;
    self.searchQuery = query;
    if (self.selectMode) [self op_exitSelectMode];

    if (query.length == 0) {
        self.searchGeneration++;
        self.searchResults = nil;
        [self op_applyDisplay];
        [self op_reload];
        [self op_scrollToTop];
        return;
    }
    [self op_runSearch:query resetScroll:YES];
}

- (void)op_runSearch:(NSString *)query resetScroll:(BOOL)resetScroll {
    NSUInteger generation = ++self.searchGeneration;
    NSArray<PHAsset *> *base = self.sortedAssets ?: @[];
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSArray<PHAsset *> *results = OPFilterAssets(base, query);
        OPRunOnMain(^{
            OPGridViewController *strongSelf = weakSelf;
            if (!strongSelf || strongSelf.searchGeneration != generation) return;
            strongSelf.searchResults = results;
            [strongSelf op_applyDisplay];
            [strongSelf op_reload];
            if (resetScroll) [strongSelf op_scrollToTop];
        });
    });
}

#pragma mark - Sort and grouping

- (UIMenu *)op_sortMenu {
    __weak typeof(self) weakSelf = self;
    UIAction *newest = [UIAction actionWithTitle:@"Newest First" image:nil identifier:nil handler:^(__kindof UIAction *action) {
        (void)action;
        OPGridViewController *strongSelf = weakSelf;
        if (!strongSelf) return;
        strongSelf.sortOldestFirst = NO;
        [strongSelf op_sortPreferenceChanged];
    }];
    newest.state = self.sortOldestFirst ? UIMenuElementStateOff : UIMenuElementStateOn;

    UIAction *oldest = [UIAction actionWithTitle:@"Oldest First" image:nil identifier:nil handler:^(__kindof UIAction *action) {
        (void)action;
        OPGridViewController *strongSelf = weakSelf;
        if (!strongSelf) return;
        strongSelf.sortOldestFirst = YES;
        [strongSelf op_sortPreferenceChanged];
    }];
    oldest.state = self.sortOldestFirst ? UIMenuElementStateOn : UIMenuElementStateOff;

    UIAction *group = [UIAction actionWithTitle:@"Group by Date" image:nil identifier:nil handler:^(__kindof UIAction *action) {
        (void)action;
        OPGridViewController *strongSelf = weakSelf;
        if (!strongSelf) return;
        strongSelf.groupByDate = !strongSelf.groupByDate;
        [strongSelf op_sortMenu];
        if (strongSelf.selectMode) [strongSelf op_exitSelectMode];
        [strongSelf op_buildSections];
        [strongSelf op_reload];
        [strongSelf op_scrollToTop];
    }];
    group.state = self.groupByDate ? UIMenuElementStateOn : UIMenuElementStateOff;

    return [UIMenu menuWithTitle:@"" children:@[newest, oldest, group]];
}

- (void)op_sortPreferenceChanged {
    self.sortItem.menu = [self op_sortMenu];
    if (self.selectMode) [self op_exitSelectMode];
    [self op_rebuildSorted];
    if (self.searchQuery.length > 0) {
        self.searchResults = nil;
        [self op_runSearch:self.searchQuery resetScroll:YES];
    } else {
        [self op_applyDisplay];
        [self op_reload];
        [self op_scrollToTop];
    }
}

@end
