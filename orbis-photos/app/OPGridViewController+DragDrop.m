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

// Adds the photos for an indexPath to an existing drag. In Select mode,
// touching one selected photo adds every other selected photo that is not
// already in the drag.
- (NSArray<UIDragItem *> *)op_dragItemsForAddingToPath:(NSIndexPath *)indexPath
                                              session:(id<UIDragSession>)session {
    if (!indexPath || !session) return @[];
    PHAsset *asset = [self op_assetAtIndexPath:indexPath];
    if (!asset) return @[];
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

// UICollectionViewDragDelegate. The SDK selectors are
// collectionView:itemsForBeginningDragSession:atIndexPath: (required) and
// collectionView:itemsForAddingToDragSession:atIndexPath:point: (optional).
// v1.2.1 used the wrong selector names (the old "begin" / "adding" spellings),
// so UIKit never found the required method and no drag session ever started.
- (NSArray<UIDragItem *> *)collectionView:(UICollectionView *)collectionView
               itemsForBeginningDragSession:(id<UIDragSession>)session
                                atIndexPath:(NSIndexPath *)indexPath {
    (void)collectionView;
    (void)session;
    NSArray<UIDragItem *> *items = [self op_dragItemsForIndexPath:indexPath];
    OPDiagLog(@"grid drag: begin with %lu item(s)", (unsigned long)items.count);
    return items ?: @[];
}

- (NSArray<UIDragItem *> *)collectionView:(UICollectionView *)collectionView
                itemsForAddingToDragSession:(id<UIDragSession>)session
                                atIndexPath:(NSIndexPath *)indexPath
                                      point:(CGPoint)point {
    (void)collectionView;
    (void)point;
    NSArray<UIDragItem *> *items = [self op_dragItemsForAddingToPath:indexPath session:session];
    OPDiagLog(@"grid drag: add touch -> %lu item(s)", (unsigned long)items.count);
    return items ?: @[];
}

- (void)collectionView:(UICollectionView *)collectionView dragSessionWillBegin:(id<UIDragSession>)session {
    (void)collectionView;
    OPDiagLog(@"grid drag: session willBegin with %lu item(s)", (unsigned long)session.items.count);
}

- (void)collectionView:(UICollectionView *)collectionView dragSessionDidEnd:(id<UIDragSession>)session {
    (void)collectionView;
    (void)session;
    OPDiagLog(@"grid drag: didLift and session ended");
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
    OPDiagLog(@"grid drop: performDrop with %lu item(s)", (unsigned long)session.items.count);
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
