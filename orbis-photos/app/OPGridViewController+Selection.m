// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - grid selection: tap handling, Select mode and toolbar actions.

#import "OPGridViewController+Private.h"

@implementation OPGridViewController (OPSelection)

#pragma mark - Selection

- (void)op_collectionTapped:(UITapGestureRecognizer *)recognizer {
    if (recognizer.state != UIGestureRecognizerStateEnded) return;
    CGPoint point = [recognizer locationInView:self.collectionView];
    NSIndexPath *indexPath = [self.collectionView indexPathForItemAtPoint:point];
    if (!indexPath) return;
    [self op_activateIndexPath:indexPath];
}

- (void)op_activateIndexPath:(NSIndexPath *)indexPath {
    PHAsset *asset = [self op_assetAtIndexPath:indexPath];
    if (!asset) return;
    if (self.selectMode) {
        OPAssetCell *cell = (OPAssetCell *)[self.collectionView cellForItemAtIndexPath:indexPath];
        if ([self.selectedIDs containsObject:asset.localIdentifier]) {
            [self.selectedIDs removeObject:asset.localIdentifier];
            cell.selectedForAction = NO;
        } else {
            [self.selectedIDs addObject:asset.localIdentifier];
            cell.selectedForAction = YES;
        }
        [self op_selectionChanged];
        return;
    }
    NSUInteger index = 0;
    if (![self op_flatIndexForIndexPath:indexPath outIndex:&index]) return;
    OPViewerController *viewer = [[OPViewerController alloc] initWithAssets:self.flatAssets
                                                              initialIndex:index
                                                              contextTitle:self.screenTitle];
    viewer.modalPresentationStyle = UIModalPresentationFullScreen;
    [self presentViewController:viewer animated:YES completion:nil];
}

- (void)op_enterSelectMode {
    if (self.flatAssets.count == 0 || !self.allowed) return;
    self.selectMode = YES;
    [self op_updateNavItems];
    [self op_syncVisibleSelection];
    [self op_selectionChanged];
}

- (void)op_exitSelectMode {
    if (!self.selectMode) return;
    self.selectMode = NO;
    [self.selectedIDs removeAllObjects];
    for (NSIndexPath *ip in [self.collectionView indexPathsForVisibleItems]) {
        OPAssetCell *cell = (OPAssetCell *)[self.collectionView cellForItemAtIndexPath:ip];
        cell.showsSelection = NO;
        cell.selectedForAction = NO;
    }
    [self op_updateNavItems];
}

- (void)op_toggleSelectAll {
    if (self.flatAssets.count == 0) return;
    if (self.selectedIDs.count == self.flatAssets.count) {
        [self.selectedIDs removeAllObjects];
    } else {
        for (PHAsset *asset in self.flatAssets) [self.selectedIDs addObject:asset.localIdentifier];
    }
    [self op_syncVisibleSelection];
    [self op_selectionChanged];
}

- (void)op_syncVisibleSelection {
    if (!self.selectMode) return;
    for (NSIndexPath *ip in [self.collectionView indexPathsForVisibleItems]) {
        PHAsset *asset = [self op_assetAtIndexPath:ip];
        OPAssetCell *cell = (OPAssetCell *)[self.collectionView cellForItemAtIndexPath:ip];
        if (!asset || !cell) continue;
        cell.showsSelection = YES;
        cell.selectedForAction = [self.selectedIDs containsObject:asset.localIdentifier];
    }
}

- (NSArray<PHAsset *> *)op_selectedAssets {
    if (self.selectedIDs.count == 0) return @[];
    NSMutableArray<PHAsset *> *assets = [NSMutableArray arrayWithCapacity:self.selectedIDs.count];
    for (PHAsset *asset in self.flatAssets) {
        if ([self.selectedIDs containsObject:asset.localIdentifier]) {
            [assets addObject:asset];
            if (assets.count == self.selectedIDs.count) break;
        }
    }
    return assets;
}

- (void)op_selectionChanged {
    NSUInteger count = self.selectedIDs.count;
    if (self.selectMode) {
        self.navigationItem.title = count > 0
            ? [NSString stringWithFormat:@"%lu Selected", (unsigned long)count]
            : @"Select Photos";
        BOOL all = (count > 0 && count == self.flatAssets.count);
        self.selectAllItem.title = all ? @"Deselect All" : @"Select All";
        self.selectAllItem.enabled = (self.flatAssets.count > 0);
    } else {
        self.selectItem.enabled = (self.flatAssets.count > 0);
        self.sortItem.enabled = (self.flatAssets.count > 0);
    }

    BOOL hasSelection = (count > 0);
    NSArray<PHAsset *> *selectedAssets = hasSelection ? [self op_selectedAssets] : @[];
    BOOL allFavorite = (selectedAssets.count > 0);
    for (PHAsset *asset in selectedAssets) {
        if (!asset.isFavorite) { allFavorite = NO; break; }
    }
    self.favoriteItem.title = (hasSelection && allFavorite) ? @"Unfavorite" : @"Favorite";

    for (UIBarButtonItem *item in self.toolbarItems) {
        if (item.target == self) item.enabled = hasSelection;
    }
    self.deleteItem.tintColor = hasSelection ? [UIColor systemRedColor] : nil;
}

- (void)op_updateNavItems {
    if (self.selectMode) {
        self.navigationItem.title = self.selectedIDs.count > 0
            ? [NSString stringWithFormat:@"%lu Selected", (unsigned long)self.selectedIDs.count]
            : @"Select Photos";
        self.navigationItem.leftBarButtonItem = self.selectAllItem;
        self.navigationItem.rightBarButtonItems = @[self.doneItem];
    } else {
        self.navigationItem.title = self.screenTitle;
        // Root grids get the sidebar toggle; pushed album grids keep the back button.
        self.navigationItem.leftBarButtonItem = self.sidebarToggleItem;
        self.navigationItem.rightBarButtonItems = @[self.selectItem, self.sortItem];
    }
    self.navigationController.toolbarHidden = !self.selectMode;
    [self op_selectionChanged];
}

#pragma mark - Selection actions

- (void)op_shareSelected:(UIBarButtonItem *)sender {
    NSArray<PHAsset *> *assets = [self op_selectedAssets];
    if (assets.count == 0) return;
    [OPShareHelper shareAssets:assets fromController:self sourceView:nil sourceItem:sender];
}

- (void)op_favoriteSelected:(id)sender {
    (void)sender;
    NSArray<PHAsset *> *assets = [self op_selectedAssets];
    if (assets.count == 0) return;
    BOOL target = NO;
    for (PHAsset *asset in assets) {
        if (!asset.isFavorite) { target = YES; break; }
    }
    // Disable the toolbar while the system prompt/change is in flight.
    for (UIBarButtonItem *item in self.toolbarItems) {
        if (item.target == self) item.enabled = NO;
    }
    __weak typeof(self) weakSelf = self;
    OPSetFavorite(assets, target, ^(BOOL success, NSError *error) {
        OPGridViewController *strongSelf = weakSelf;
        if (!strongSelf) return;
        if (success) {
            [strongSelf op_exitSelectMode];
            [strongSelf op_startFetch];
        } else {
            [strongSelf op_selectionChanged];
            if (!OPIsUserCancelledError(error)) {
                OPPresentAlert(strongSelf, target ? @"Couldn't Favorite" : @"Couldn't Unfavorite",
                               error.localizedDescription);
            }
        }
    });
}

- (void)op_deleteSelected:(id)sender {
    (void)sender;
    NSArray<PHAsset *> *assets = [self op_selectedAssets];
    if (assets.count == 0) return;
    // PhotoKit shows the system confirmation and handles Recently Deleted.
    for (UIBarButtonItem *item in self.toolbarItems) {
        if (item.target == self) item.enabled = NO;
    }
    __weak typeof(self) weakSelf = self;
    OPDeleteAssets(assets, ^(BOOL success, NSError *error) {
        OPGridViewController *strongSelf = weakSelf;
        if (!strongSelf) return;
        if (success) {
            [strongSelf op_exitSelectMode];
            [strongSelf op_startFetch];
        } else {
            [strongSelf op_selectionChanged];
            if (!OPIsUserCancelledError(error)) {
                NSString *message = error.localizedDescription;
                if (strongSelf.limited) {
                    message = @"With limited photo access, only selected photos can be deleted. Allow full access in Settings to delete more.";
                }
                OPPresentAlert(strongSelf, @"Couldn't Delete", message);
            }
        }
    });
}

@end
