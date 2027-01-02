// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - grid collection view data source and delegate.
//
// Cells are reused, sized to a square grid, and only ask PhotoKit for a
// thumbnail at the cell's pixel size. The thumbnail cache window lives in
// OPThumbnailWindow.m; selection lives in OPGridViewController+Selection.m.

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
    [cell loadThumbnailWithManager:OPThumbnailManager() targetSize:[self op_thumbnailTargetSize]];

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
    return CGSizeMake(collectionView.bounds.size.width, 40.0);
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

- (void)collectionView:(UICollectionView *)collectionView
  didEndDisplayingCell:(UICollectionViewCell *)cell
    forItemAtIndexPath:(NSIndexPath *)indexPath {
    (void)collectionView;
    (void)indexPath;
    if ([cell isKindOfClass:[OPAssetCell class]]) [(OPAssetCell *)cell cancelThumbnailRequest];
}

@end
