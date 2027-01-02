// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - grid collection view data source and delegate.
//
// Cells are reused, sized to a dense square grid, and only ask the shared
// thumbnail cache for a thumbnail at the cell's exact pixel size. Off-screen
// requests are cancelled in didEndDisplayingCell and on reuse.

#import "OPGridViewController+Private.h"

static NSString * const kOPAssetCellID = @"OPAssetCell";
static NSString * const kOPHeaderID = @"OPDateHeaderView";

@interface OPGridViewController (OPDataSource) <UICollectionViewDataSource, UICollectionViewDelegate,
                                               UICollectionViewDelegateFlowLayout>
@end

@implementation OPGridViewController (OPDataSource)

#pragma mark - UICollectionViewDataSource

- (NSInteger)numberOfSectionsInCollectionView:(UICollectionView *)collectionView {
    (void)collectionView;
    return (NSInteger)self.sections.count;
}

- (NSInteger)collectionView:(UICollectionView *)collectionView numberOfItemsInSection:(NSInteger)section {
    (void)collectionView;
    if (section < 0 || (NSUInteger)section >= self.sections.count) return 0;
    return (NSInteger)self.sections[(NSUInteger)section].range.length;
}

- (UICollectionViewCell *)collectionView:(UICollectionView *)collectionView
                  cellForItemAtIndexPath:(NSIndexPath *)indexPath {
    OPAssetCell *cell = [collectionView dequeueReusableCellWithReuseIdentifier:kOPAssetCellID forIndexPath:indexPath];
    PHAsset *asset = [self op_assetAtIndexPath:indexPath];
    if (!asset) return cell;

    [cell configureWithAsset:asset];
    cell.showsSelection = self.selectMode;
    cell.selectedForAction = (self.selectMode && [self.selectedIDs containsObject:asset.localIdentifier]);
    [cell loadThumbnailWithPixelSize:[self op_thumbnailTargetSize]];

    __weak typeof(self) weakSelf = self;
    NSIndexPath *path = [indexPath copy];
    cell.onActivate = ^{
        OPGridViewController *strongSelf = weakSelf;
        if (strongSelf) [strongSelf op_activateIndexPath:path];
    };
    return cell;
}

- (UICollectionReusableView *)collectionView:(UICollectionView *)collectionView
           viewForSupplementaryElementOfKind:(NSString *)kind
                                 atIndexPath:(NSIndexPath *)indexPath {
    if (![kind isEqualToString:UICollectionElementKindSectionHeader]) return nil;
    OPDateHeaderView *header = (OPDateHeaderView *)[collectionView dequeueReusableSupplementaryViewOfKind:kind
                                                                                       withReuseIdentifier:kOPHeaderID
                                                                                              forIndexPath:indexPath];
    if (indexPath.section >= 0 && (NSUInteger)indexPath.section < self.sections.count) {
        OPDisplaySection *section = self.sections[(NSUInteger)indexPath.section];
        header.label.text = section.showsHeader ? section.title : nil;
    }
    return header;
}

- (CGSize)collectionView:(UICollectionView *)collectionView
                  layout:(UICollectionViewLayout *)collectionViewLayout
referenceSizeForHeaderInSection:(NSInteger)section {
    (void)collectionViewLayout;
    if (section < 0 || (NSUInteger)section >= self.sections.count) return CGSizeZero;
    if (!self.sections[(NSUInteger)section].showsHeader) return CGSizeZero;
    return CGSizeMake(collectionView.bounds.size.width, 42.0);
}

- (CGSize)collectionView:(UICollectionView *)collectionView
                  layout:(UICollectionViewLayout *)collectionViewLayout
  sizeForItemAtIndexPath:(NSIndexPath *)indexPath {
    (void)collectionView;
    (void)collectionViewLayout;
    (void)indexPath;
    CGFloat side = [self op_cellSide];
    return CGSizeMake(side, side);
}

#pragma mark - UICollectionViewDelegate

// Native selection: open the viewer or toggle Select mode, then clear the
// system selection so no highlight is left behind. A long press that turns into
// a drag cancels the touch, so this is not called when a drag starts.
- (void)collectionView:(UICollectionView *)collectionView didSelectItemAtIndexPath:(NSIndexPath *)indexPath {
    [collectionView deselectItemAtIndexPath:indexPath animated:NO];
    [self op_activateIndexPath:indexPath];
}

- (void)collectionView:(UICollectionView *)collectionView
  didEndDisplayingCell:(UICollectionViewCell *)cell
    forItemAtIndexPath:(NSIndexPath *)indexPath {
    (void)collectionView;
    (void)indexPath;
    if ([cell isKindOfClass:[OPAssetCell class]]) [(OPAssetCell *)cell cancelThumbnailRequest];
}

#pragma mark - Prefetching

// Warms the cache for the 24 photos after the visible ones. Runs through the
// same bounded loader as visible cells, so prefetching never competes with the
// cells on screen for long and is dropped when the grid goes away.
- (void)op_prefetchAroundOffset:(CGPoint)offset {
    if (!self.allowed || self.flatAssets.count == 0) return;
    UICollectionView *collectionView = self.collectionView;
    if (!collectionView || collectionView.collectionViewLayout == nil) return;
    CGRect probe = CGRectMake(offset.x, offset.y, MAX(1.0, collectionView.bounds.size.width),
                              MAX(1.0, collectionView.bounds.size.height));
    NSInteger highest = -1;
    for (UICollectionViewLayoutAttributes *attributes in
             [collectionView.collectionViewLayout layoutAttributesForElementsInRect:probe]) {
        if (attributes.representedElementCategory != UICollectionElementCategoryCell) continue;
        NSUInteger flatIndex = 0;
        if ([self op_flatIndexForIndexPath:attributes.indexPath outIndex:&flatIndex]) {
            highest = MAX(highest, (NSInteger)flatIndex);
        }
    }
    if (highest < 0) return;
    NSUInteger start = (NSUInteger)highest + 1;
    if (start >= self.flatAssets.count) {
        [[OPThumbnailCache sharedCache] cancelPrefetch];
        return;
    }
    NSUInteger end = MIN(self.flatAssets.count, start + 24);
    NSArray<PHAsset *> *slice = [self.flatAssets subarrayWithRange:NSMakeRange(start, end - start)];
    [[OPThumbnailCache sharedCache] prefetchAssets:slice pixelSize:[self op_thumbnailTargetSize]];
}

- (void)scrollViewWillEndDragging:(UIScrollView *)scrollView
                     withVelocity:(CGPoint)velocity
              targetContentOffset:(inout CGPoint *)targetContentOffset {
    (void)scrollView;
    (void)velocity;
    if (!targetContentOffset) return;
    [self op_prefetchAroundOffset:*targetContentOffset];
}

- (void)scrollViewDidEndDragging:(UIScrollView *)scrollView willDecelerate:(BOOL)decelerate {
    (void)scrollView;
    if (!decelerate) [self op_prefetchAroundOffset:self.collectionView.contentOffset];
}

- (void)scrollViewDidEndDecelerating:(UIScrollView *)scrollView {
    (void)scrollView;
    [self op_prefetchAroundOffset:self.collectionView.contentOffset];
}

@end
