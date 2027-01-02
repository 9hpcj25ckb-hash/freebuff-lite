// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - drag out of the grid and drop into Favorites or an album grid.
//
// Long-press on a photo starts a drag. In Select mode, dragging a selected
// photo drags every selected photo; tapping still opens the viewer, and Select
// mode still works. Drops onto the Favorites grid (or the Favorites smart
// album) favorite the photos; drops onto a user album grid add them to it.

#import "OPGridViewController+Private.h"
#import "OPDiag.h"

@interface OPGridViewController (OPDragDrop) <UICollectionViewDragDelegate, UIDropInteractionDelegate>
@end

@implementation OPGridViewController (OPDragDrop)

#pragma mark - Drag source

- (NSArray<UIDragItem *> *)op_dragItemsForIndexPath:(NSIndexPath *)indexPath {
    PHAsset *asset = [self op_assetAtIndexPath:indexPath];
    if (!asset) return @[];
    if (self.selectMode && [self.selectedIDs containsObject:asset.localIdentifier]) {
        return OPDragItemsForAssets([self op_selectedAssets]);
    }
    return OPDragItemsForAssets(@[asset]);
}

- (NSArray<UIDragItem *> *)collectionView:(UICollectionView *)collectionView
               itemsForBeginningSession:(id<UIDragSession>)session
                            atIndexPath:(NSIndexPath *)indexPath {
    (void)collectionView;
    (void)session;
    NSArray<UIDragItem *> *items = [self op_dragItemsForIndexPath:indexPath];
    OPDiagLog(@"grid drag: begin with %lu item(s)", (unsigned long)items.count);
    return items;
}

- (NSArray<UIDragItem *> *)collectionView:(UICollectionView *)collectionView
                itemsForAddingToSession:(id<UIDragSession>)session
                         withTouchAtPoint:(CGPoint)point {
    (void)collectionView;
    NSIndexPath *indexPath = [self.collectionView indexPathForItemAtPoint:point];
    if (!indexPath) return @[];
    PHAsset *asset = [self op_assetAtIndexPath:indexPath];
    if (!asset) return @[];
    // In Select mode, adding one selected photo adds every other selected one.
    NSArray<PHAsset *> *candidates = @[asset];
    if (self.selectMode && [self.selectedIDs containsObject:asset.localIdentifier]) {
        candidates = [self op_selectedAssets];
    }
    NSMutableArray<UIDragItem *> *items = [NSMutableArray array];
    for (PHAsset *candidate in candidates) {
        BOOL already = NO;
        for (UIDragItem *existing in session.items) {
            if ([existing.localObject isEqual:candidate.localIdentifier]) { already = YES; break; }
        }
        if (!already) [items addObjectsFromArray:OPDragItemsForAssets(@[candidate])];
    }
    return items;
}

- (BOOL)collectionView:(UICollectionView *)collectionView
    dragSessionAllowsMoveOperation:(id<UIDragSession>)session {
    (void)collectionView;
    (void)session;
    // Drags copy photos out to other apps; the originals stay in the library.
    return NO;
}

#pragma mark - Drop destination

- (BOOL)op_gridAcceptsAssetDrops {
    if (self.gridFilter == OPGridFilterFavorites) return YES;
    PHAssetCollection *collection = self.assetCollection;
    if (!collection) return NO;
    if (collection.assetCollectionType == PHAssetCollectionTypeSmartAlbum) {
        return collection.assetCollectionSubtype == PHAssetCollectionSubtypeSmartAlbumFavorites;
    }
    if (collection.assetCollectionType == PHAssetCollectionTypeAlbum) {
        return collection.assetCollectionSubtype != PHAssetCollectionSubtypeAlbumCloudShared;
    }
    return NO;
}

- (BOOL)op_sessionHasAssetIdentifiers:(id<UIDropSession>)session {
    for (UIDragItem *item in session.items) {
        if ([item.localObject isKindOfClass:[NSString class]]) return YES;
    }
    return NO;
}

- (BOOL)dropInteraction:(UIDropInteraction *)interaction canHandleSession:(id<UIDropSession>)session {
    (void)interaction;
    return [self op_gridAcceptsAssetDrops] && [self op_sessionHasAssetIdentifiers:session];
}

- (UIDropProposal *)dropInteraction:(UIDropInteraction *)interaction sessionDidUpdate:(id<UIDropSession>)session {
    (void)interaction;
    BOOL accept = [self op_gridAcceptsAssetDrops] && [self op_sessionHasAssetIdentifiers:session];
    UIDropProposal *proposal = [[UIDropProposal alloc] initWithDropOperation:accept ? UIDropOperationCopy
                                                                                : UIDropOperationForbidden];
    proposal.precise = YES;
    return proposal;
}

- (void)dropInteraction:(UIDropInteraction *)interaction performDrop:(id<UIDropSession>)session {
    (void)interaction;
    if (![self op_gridAcceptsAssetDrops]) return;
    NSMutableArray<NSString *> *identifiers = [NSMutableArray array];
    for (UIDragItem *item in session.items) {
        if ([item.localObject isKindOfClass:[NSString class]]) {
            [identifiers addObject:(NSString *)item.localObject];
        }
    }
    if (identifiers.count == 0) return;
    PHAssetCollection *collection = self.assetCollection;
    BOOL favorites = (self.gridFilter == OPGridFilterFavorites);
    if (!favorites && collection && collection.assetCollectionType == PHAssetCollectionTypeSmartAlbum &&
        collection.assetCollectionSubtype == PHAssetCollectionSubtypeSmartAlbumFavorites) {
        favorites = YES;
    }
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
            OPGridViewController *strongSelf = weakSelf;
            if (!strongSelf || resolved.count == 0) return;
            if (favorites) {
                OPSetFavorite(resolved, YES, ^(BOOL success, NSError *error) {
                    if (success) {
                        UINotificationFeedbackGenerator *feedback = [UINotificationFeedbackGenerator new];
                        [feedback notificationOccurred:UINotificationFeedbackTypeSuccess];
                    } else if (!OPIsUserCancelledError(error)) {
                        OPPresentAlert(strongSelf, @"Couldn't Add to Favorites",
                                       error.localizedDescription ?: @"The photos could not be added to Favorites.");
                    }
                });
            } else if (collection) {
                [[PHPhotoLibrary sharedPhotoLibrary] performChanges:^{
                    PHAssetCollectionChangeRequest *request =
                        [PHAssetCollectionChangeRequest changeRequestForAssetCollection:collection];
                    [request addAssets:resolved];
                } completionHandler:^(BOOL success, NSError *error) {
                    OPRunOnMain(^{
                        if (success) {
                            UINotificationFeedbackGenerator *feedback = [UINotificationFeedbackGenerator new];
                            [feedback notificationOccurred:UINotificationFeedbackTypeSuccess];
                        } else {
                            OPPresentAlert(strongSelf, @"Couldn't Add to Album",
                                           error.localizedDescription ?: @"The photos could not be added to this album.");
                        }
                    });
                }];
            }
        });
    });
}

@end
