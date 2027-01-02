// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - part 2 of OPAlbumsViewController.m, included by OPAlbumsViewController.m.

#pragma mark - Loading

+ (nullable OPAlbum *)op_makeAlbumWithCollection:(PHAssetCollection *)collection {
    PHFetchOptions *options = [PHFetchOptions new];
    options.sortDescriptors = @[[NSSortDescriptor sortDescriptorWithKey:@"creationDate" ascending:NO]];
    PHFetchResult<PHAsset *> *assets = [PHAsset fetchAssetsInAssetCollection:collection options:options];
    if (assets.count == 0) return nil; // Empty albums are not listed.
    OPAlbum *album = [OPAlbum new];
    album.collection = collection;
    album.title = collection.localizedTitle.length ? collection.localizedTitle : @"Album";
    album.count = (NSInteger)assets.count;
    album.poster = assets.firstObject;
    return album;
}

- (void)op_reloadAlbums {
    if (!self.allowed) return;
    NSUInteger generation = ++self.loadGeneration;
    if (self.smartAlbums.count == 0 && self.userAlbums.count == 0) {
        self.loading = YES;
        [self op_updateState];
    }
    BOOL sharedOnly = self.sharedOnly;
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSMutableArray<OPAlbum *> *smart = [NSMutableArray array];
        NSMutableArray<OPAlbum *> *user = [NSMutableArray array];
        @autoreleasepool {
            if (sharedOnly) {
                PHFetchResult<PHAssetCollection *> *sharedCollections =
                    [PHAssetCollection fetchAssetCollectionsWithType:PHAssetCollectionTypeAlbum
                                                             subtype:PHAssetCollectionSubtypeAlbumCloudShared
                                                             options:nil];
                [sharedCollections enumerateObjectsUsingBlock:^(PHAssetCollection *collection, NSUInteger idx, BOOL *stop) {
                    (void)idx;
                    (void)stop;
                    @autoreleasepool {
                        OPAlbum *album = [OPAlbumsViewController op_makeAlbumWithCollection:collection];
                        if (album && album.title.length > 0) [user addObject:album];
                    }
                }];
            } else {
                NSArray<NSNumber *> *smartSubtypes = @[
                    @(PHAssetCollectionSubtypeSmartAlbumFavorites),
                    @(PHAssetCollectionSubtypeSmartAlbumVideos),
                    @(PHAssetCollectionSubtypeSmartAlbumLivePhotos),
                    @(PHAssetCollectionSubtypeSmartAlbumScreenshots),
                    @(PHAssetCollectionSubtypeSmartAlbumSlomoVideos),
                    @(PHAssetCollectionSubtypeSmartAlbumTimelapses),
                    @(PHAssetCollectionSubtypeSmartAlbumPanoramas),
                ];
                for (NSNumber *subtypeNumber in smartSubtypes) {
                    PHAssetCollectionSubtype subtype = (PHAssetCollectionSubtype)subtypeNumber.integerValue;
                    PHAssetCollection *collection =
                        [PHAssetCollection fetchAssetCollectionsWithType:PHAssetCollectionTypeSmartAlbum
                                                                 subtype:subtype
                                                                 options:nil].firstObject;
                    if (!collection) continue;
                    OPAlbum *album = [OPAlbumsViewController op_makeAlbumWithCollection:collection];
                    if (album) [smart addObject:album];
                }

                PHFetchResult<PHAssetCollection *> *userCollections =
                    [PHAssetCollection fetchAssetCollectionsWithType:PHAssetCollectionTypeAlbum
                                                             subtype:PHAssetCollectionSubtypeAny
                                                             options:nil];
                [userCollections enumerateObjectsUsingBlock:^(PHAssetCollection *collection, NSUInteger idx, BOOL *stop) {
                    (void)idx;
                    (void)stop;
                    @autoreleasepool {
                        OPAlbum *album = [OPAlbumsViewController op_makeAlbumWithCollection:collection];
                        if (album && album.title.length > 0) [user addObject:album];
                    }
                }];
            }
            [user sortUsingComparator:^NSComparisonResult(OPAlbum *a, OPAlbum *b) {
                return [a.title localizedCaseInsensitiveCompare:b.title];
            }];
        }
        OPRunOnMain(^{
            OPAlbumsViewController *strongSelf = weakSelf;
            if (!strongSelf || strongSelf.loadGeneration != generation) return;
            strongSelf.loading = NO;
            strongSelf.smartAlbums = [smart copy];
            strongSelf.userAlbums = [user copy];
            [strongSelf.tableView reloadData];
            [strongSelf op_updateState];
        });
    });
}

#pragma mark - Photo library changes

- (void)photoLibraryDidChange:(PHChange *)changeInstance {
    (void)changeInstance;
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        OPAlbumsViewController *strongSelf = weakSelf;
        if (!strongSelf) return;
        if (!strongSelf.allowed) {
            [strongSelf op_refreshAccess];
            return;
        }
        if (strongSelf.view.window == nil) {
            strongSelf.needsReload = YES;
            return;
        }
        [strongSelf op_reloadAlbums];
    });
}

#pragma mark - Table

- (NSArray<OPAlbum *> *)op_albumsForSection:(NSInteger)section {
    if (self.smartAlbums.count > 0) {
        return section == 0 ? self.smartAlbums : self.userAlbums;
    }
    return self.userAlbums;
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    (void)tableView;
    NSInteger count = 0;
    if (self.smartAlbums.count > 0) count++;
    if (self.userAlbums.count > 0) count++;
    return count;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView;
    return (NSInteger)[self op_albumsForSection:section].count;
}

- (NSString *)op_sectionTitleForSection:(NSInteger)section {
    if (self.sharedOnly) return @"Shared Albums";
    if (self.smartAlbums.count > 0 && section == 0) return @"Media Types";
    return @"My Albums";
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
    (void)tableView;
    (void)section;
    return 44.0;
}

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    (void)tableView;
    OPAlbumSectionHeaderView *header = [[OPAlbumSectionHeaderView alloc] initWithFrame:CGRectZero];
    header.titleLabel.text = [[self op_sectionTitleForSection:section] uppercaseString];
    return header;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    OPAlbumCell *cell = (OPAlbumCell *)[tableView dequeueReusableCellWithIdentifier:kOPAlbumCellID
                                                                       forIndexPath:indexPath];
    NSArray<OPAlbum *> *albums = [self op_albumsForSection:indexPath.section];
    if (indexPath.row >= 0 && (NSUInteger)indexPath.row < albums.count) {
        [cell configureWithAlbum:albums[(NSUInteger)indexPath.row]];
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    NSArray<OPAlbum *> *albums = [self op_albumsForSection:indexPath.section];
    if (indexPath.row < 0 || (NSUInteger)indexPath.row >= albums.count) return;
    OPAlbum *album = albums[(NSUInteger)indexPath.row];
    OPGridViewController *grid = [[OPGridViewController alloc] initWithAssetCollection:album.collection
                                                                                 title:album.title];
    [self.navigationController pushViewController:grid animated:YES];
}

- (void)tableView:(UITableView *)tableView
  didEndDisplayingCell:(UITableViewCell *)cell
    forRowAtIndexPath:(NSIndexPath *)indexPath {
    (void)tableView;
    (void)indexPath;
    if ([cell isKindOfClass:[OPAlbumCell class]]) [(OPAlbumCell *)cell cancelPosterRequest];
}


#pragma mark - Drag and drop onto albums

- (nullable OPAlbum *)op_dropAlbumForSession:(id<UIDropSession>)session {
    if (self.sharedOnly) return nil;
    CGPoint point = [session locationInView:self.tableView];
    if (!CGRectContainsPoint(self.tableView.bounds, point)) return nil;
    NSIndexPath *indexPath = [self.tableView indexPathForRowAtPoint:point];
    if (!indexPath) return nil;
    NSArray<OPAlbum *> *albums = [self op_albumsForSection:indexPath.section];
    if (indexPath.row < 0 || (NSUInteger)indexPath.row >= albums.count) return nil;
    OPAlbum *album = albums[(NSUInteger)indexPath.row];
    if (![self op_canDropOnAlbum:album]) return nil;
    return album;
}

- (BOOL)op_canDropOnAlbum:(OPAlbum *)album {
    if (self.sharedOnly) return NO;
    PHAssetCollection *collection = album.collection;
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

- (void)op_setDropTargetPath:(nullable NSIndexPath *)indexPath {
    if ((self.dropTargetPath == nil && indexPath == nil) ||
        [self.dropTargetPath isEqual:indexPath]) return;
    if (self.dropTargetPath != nil) {
        UITableViewCell *oldCell = [self.tableView cellForRowAtIndexPath:self.dropTargetPath];
        if (oldCell) {
            oldCell.backgroundColor = [UIColor blackColor];
            oldCell.contentView.backgroundColor = [UIColor blackColor];
        }
    }
    self.dropTargetPath = indexPath;
    if (indexPath != nil) {
        UITableViewCell *cell = [self.tableView cellForRowAtIndexPath:indexPath];
        if (cell) {
            UIColor *highlight = [UIColor colorWithRed:0.12 green:0.48 blue:1.0 alpha:0.30];
            cell.backgroundColor = highlight;
            cell.contentView.backgroundColor = highlight;
        }
    }
}

- (BOOL)dropInteraction:(UIDropInteraction *)interaction canHandleSession:(id<UIDropSession>)session {
    (void)interaction;
    return !self.sharedOnly && [self op_sessionHasAssetIdentifiers:session];
}

- (UIDropProposal *)dropInteraction:(UIDropInteraction *)interaction sessionDidUpdate:(id<UIDropSession>)session {
    (void)interaction;
    OPAlbum *album = [self op_dropAlbumForSession:session];
    if (album) {
        CGPoint point = [session locationInView:self.tableView];
        NSIndexPath *indexPath = [self.tableView indexPathForRowAtPoint:point];
        [self op_setDropTargetPath:indexPath];
        UIDropProposal *proposal = [[UIDropProposal alloc] initWithDropOperation:UIDropOperationCopy];
        proposal.precise = YES;
        return proposal;
    }
    [self op_setDropTargetPath:nil];
    return [[UIDropProposal alloc] initWithDropOperation:UIDropOperationForbidden];
}

- (void)dropInteraction:(UIDropInteraction *)interaction sessionDidExit:(id<UIDropSession>)session {
    (void)interaction;
    (void)session;
    [self op_setDropTargetPath:nil];
}

- (void)dropInteraction:(UIDropInteraction *)interaction performDrop:(id<UIDropSession>)session {
    (void)interaction;
    OPAlbum *album = [self op_dropAlbumForSession:session];
    NSMutableArray<NSString *> *identifiers = [NSMutableArray array];
    for (UIDragItem *item in session.items) {
        if ([item.localObject isKindOfClass:[NSString class]]) {
            [identifiers addObject:(NSString *)item.localObject];
        }
    }
    [self op_setDropTargetPath:nil];
    if (!album || identifiers.count == 0) return;
    PHAssetCollection *collection = album.collection;
    BOOL favorites = (collection.assetCollectionType == PHAssetCollectionTypeSmartAlbum &&
                      collection.assetCollectionSubtype == PHAssetCollectionSubtypeSmartAlbumFavorites);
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
            OPAlbumsViewController *strongSelf = weakSelf;
            if (!strongSelf || resolved.count == 0) return;
            if (favorites) {
                OPSetFavorite(resolved, YES, ^(BOOL success, NSError *error) {
                    if (success) {
                        UINotificationFeedbackGenerator *feedback = [UINotificationFeedbackGenerator new];
                        [feedback notificationOccurred:UINotificationFeedbackTypeSuccess];
                        [strongSelf op_reloadAlbums];
                    } else if (!OPIsUserCancelledError(error)) {
                        OPPresentAlert(strongSelf, @"Couldn't Add to Favorites",
                                       error.localizedDescription ?: @"The photos could not be added to Favorites.");
                    }
                });
            } else {
                [[PHPhotoLibrary sharedPhotoLibrary] performChanges:^{
                    PHAssetCollectionChangeRequest *request =
                        [PHAssetCollectionChangeRequest changeRequestForAssetCollection:collection];
                    [request addAssets:resolved];
                } completionHandler:^(BOOL success, NSError *error) {
                    OPRunOnMain(^{
                        if (success) {
                            UINotificationFeedbackGenerator *feedback = [UINotificationFeedbackGenerator new];
                            [feedback notificationOccurred:UINotificationFeedbackTypeSuccess];
                            [strongSelf op_reloadAlbums];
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
