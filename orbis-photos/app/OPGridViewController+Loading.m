// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - grid loading, sorting and state view updates.
//
// The asset list is collected off the main thread, sorted in memory, and
// applied on main. The grid stays on screen during quiet refreshes.

#import "OPGridViewController+Private.h"

@interface OPGridViewController (OPLoading)
@end

@implementation OPGridViewController (OPLoading)

#pragma mark - Loading and display

- (void)op_startFetch {
    if (!self.allowed) return;
    PHFetchOptions *options = [PHFetchOptions new];
    options.sortDescriptors = @[[NSSortDescriptor sortDescriptorWithKey:@"creationDate" ascending:NO]];
    PHFetchResult<PHAsset *> *result = nil;
    if (self.assetCollection) {
        result = [PHAsset fetchAssetsInAssetCollection:self.assetCollection options:options];
    } else if (self.smartAlbumSubtype != 0) {
        PHAssetCollection *smart =
            [PHAssetCollection fetchAssetCollectionsWithType:PHAssetCollectionTypeSmartAlbum
                                                     subtype:(PHAssetCollectionSubtype)self.smartAlbumSubtype
                                                     options:nil].firstObject;
        if (smart) result = [PHAsset fetchAssetsInAssetCollection:smart options:options];
    } else {
        result = [PHAsset fetchAssetsWithOptions:options];
    }
    self.fetchResult = result;
    [self op_enumerateFetchResult:result];
}

- (void)op_enumerateFetchResult:(PHFetchResult<PHAsset *> *)result {
    NSUInteger generation = ++self.loadGeneration;
    if (self.flatAssets.count == 0) {
        self.loading = YES;
        [self op_updateState];
    }
    OPGridFilter filter = self.gridFilter;
    BOOL locationOnly = (filter == OPGridFilterWithLocation);
    BOOL favoritesOnly = (filter == OPGridFilterFavorites);
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSUInteger capacity = result ? MIN(result.count, (NSUInteger)4096) : 0;
        NSMutableArray<PHAsset *> *assets = [NSMutableArray arrayWithCapacity:capacity];
        @autoreleasepool {
            [result enumerateObjectsUsingBlock:^(PHAsset *asset, NSUInteger idx, BOOL *stop) {
                (void)idx;
                (void)stop;
                if (locationOnly && asset.location == nil) return;
                if (favoritesOnly && !asset.isFavorite) return;
                [assets addObject:asset];
            }];
        }
        OPRunOnMain(^{
            OPGridViewController *strongSelf = weakSelf;
            if (!strongSelf || strongSelf.loadGeneration != generation) return;
            strongSelf.loading = NO;
            strongSelf.needsAccess = NO;
            strongSelf.sourceAssets = assets;
            [strongSelf op_rebuildSorted];
            if (strongSelf.searchQuery.length > 0) {
                strongSelf.searchResults = nil;
                [strongSelf op_runSearch:strongSelf.searchQuery resetScroll:NO];
            } else {
                strongSelf.searchGeneration++;
                strongSelf.searchResults = nil;
                [strongSelf op_applyDisplay];
                [strongSelf op_reload];
            }
        });
    });
}

- (void)op_rebuildSorted {
    if (self.sortOldestFirst) {
        self.sortedAssets = [[self.sourceAssets reverseObjectEnumerator] allObjects];
    } else {
        self.sortedAssets = self.sourceAssets ?: @[];
    }
}

- (void)op_applyDisplay {
    if (self.searchQuery.length == 0) {
        self.flatAssets = self.sortedAssets ?: @[];
    } else {
        self.flatAssets = self.searchResults ?: @[];
    }
    [self op_buildSections];
    [self op_pruneSelection];
}

- (void)op_pruneSelection {
    if (self.selectedIDs.count == 0) return;
    NSMutableSet<NSString *> *present = [NSMutableSet set];
    for (PHAsset *asset in self.flatAssets) [present addObject:asset.localIdentifier];
    for (NSString *identifier in [self.selectedIDs array]) {
        if (![present containsObject:identifier]) [self.selectedIDs removeObject:identifier];
    }
}

- (void)op_buildSections {
    self.sections = OPBuildDisplaySections(self.flatAssets, self.viewMode);
}

- (void)op_reload {
    for (UICollectionViewCell *cell in [self.collectionView visibleCells]) {
        if ([cell isKindOfClass:[OPAssetCell class]]) [(OPAssetCell *)cell cancelThumbnailRequest];
    }
    // No forced synchronous layout pass here: the grid lays out on the next
    // runloop turn, so a big library reload does not block the main thread.
    [self.collectionView reloadData];
    if (self.selectMode) [self op_selectionChanged];
    [self op_updateState];
    [self op_updateHeaderTitle];
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        OPGridViewController *strongSelf = weakSelf;
        if (!strongSelf) return;
        [strongSelf op_prefetchAroundOffset:strongSelf.collectionView.contentOffset];
    });
}

- (void)op_scrollToTop {
    CGFloat top = -self.collectionView.adjustedContentInset.top;
    [self.collectionView setContentOffset:CGPointMake(0.0, top) animated:NO];
}

- (void)op_updateState {
    [self op_updateBanner];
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
    if (self.flatAssets.count == 0) {
        if (self.loading) {
            [self.stateView showLoadingWithText:@"Loading Photos…"];
        } else if (self.searchQuery.length > 0) {
            [self.stateView showMessage:@"No Results\nTry a year, a month, or a type like video or favorite."
                             buttonTitle:nil];
        } else if (self.assetCollection || self.smartAlbumSubtype != 0) {
            [self.stateView showMessage:@"No Photos\nThis album is empty." buttonTitle:nil];
        } else if (self.limited) {
            [self.stateView showMessage:@"No Photos Selected\nChoose photos to show in Orbis Photos."
                             buttonTitle:@"Choose Photos"];
        } else {
            [self.stateView showMessage:@"No Photos\nPhotos you take or save appear here." buttonTitle:nil];
        }
        self.stateView.hidden = NO;
        return;
    }
    self.stateView.hidden = YES;
}

@end
