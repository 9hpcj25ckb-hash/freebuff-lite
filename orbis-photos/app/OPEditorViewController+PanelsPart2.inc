// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - part 2 of OPEditorViewController+Panels.m, included by OPEditorViewController+Panels.m.

#pragma mark - Filters

- (void)op_prepareFilterThumbnailsIfNeeded {
    if (self.filterThumbsStarted || !self.sourcePreviewImage) return;
    self.filterThumbsStarted = YES;
    CIImage *source = self.sourcePreviewImage;
    NSArray<NSString *> *names = [self.filterNames copy];
    __weak typeof(self) weakSelf = self;
    dispatch_async(OPEditorRenderQueue(), ^{
        @autoreleasepool {
            CIContext *context = OPEditorSharedContext();
            if (!context) return;
            CGRect extent = source.extent;
            CGFloat side = MAX(extent.size.width, extent.size.height);
            CGFloat scale = side > 160.0 ? (160.0 / side) : 1.0;
            CIImage *small = scale < 1.0
                ? [source imageByApplyingTransform:CGAffineTransformMakeScale(scale, scale)]
                : source;
            for (NSInteger i = 0; i < (NSInteger)names.count; i++) {
                @autoreleasepool {
                    UIImage *thumb = nil;
                    @try {
                        OPEditModel *temp = [OPEditModel new];
                        temp.filterIndex = i;
                        CIImage *output = [temp colorAdjustedImage:small];
                        CGRect outExtent = output.extent;
                        if (outExtent.size.width >= 1.0 && outExtent.size.height >= 1.0 &&
                            !CGRectIsInfinite(outExtent) && !CGRectIsEmpty(outExtent)) {
                            CGImageRef cg = [context createCGImage:output fromRect:outExtent];
                            if (cg) {
                                thumb = [UIImage imageWithCGImage:cg];
                                CGImageRelease(cg);
                            }
                        }
                    } @catch (NSException *exception) {
                        (void)exception;
                    }
                    if (!thumb) continue;
                    OPRunOnMain(^{
                        OPEditorViewController *strongSelf = weakSelf;
                        if (!strongSelf) return;
                        strongSelf.filterThumbnails[@(i)] = thumb;
                        if (strongSelf.mode == OPEditorModeFilters &&
                            [strongSelf.filterCollection numberOfItemsInSection:0] > i) {
                            NSIndexPath *path = [NSIndexPath indexPathForItem:i inSection:0];
                            [strongSelf.filterCollection reloadItemsAtIndexPaths:@[path]];
                        }
                    });
                }
            }
        }
    });
}

- (NSInteger)collectionView:(UICollectionView *)collectionView numberOfItemsInSection:(NSInteger)section {
    (void)collectionView;
    (void)section;
    return (NSInteger)self.filterNames.count;
}

- (UICollectionViewCell *)collectionView:(UICollectionView *)collectionView
                  cellForItemAtIndexPath:(NSIndexPath *)indexPath {
    OPFilterCell *cell = (OPFilterCell *)[collectionView dequeueReusableCellWithReuseIdentifier:@"OPFilterCell"
                                                                                   forIndexPath:indexPath];
    if (indexPath.item < 0 || indexPath.item >= (NSInteger)self.filterNames.count) return cell;
    NSInteger index = indexPath.item;
    [cell configureWithName:self.filterNames[(NSUInteger)index]
                      image:self.filterThumbnails[@(index)]
                   selected:(self.model.filterIndex == index)];
    return cell;
}

- (CGSize)collectionView:(UICollectionView *)collectionView
                  layout:(UICollectionViewLayout *)collectionViewLayout
  sizeForItemAtIndexPath:(NSIndexPath *)indexPath {
    (void)collectionView;
    (void)collectionViewLayout;
    (void)indexPath;
    return CGSizeMake(82.0, 112.0);
}

- (void)collectionView:(UICollectionView *)collectionView didSelectItemAtIndexPath:(NSIndexPath *)indexPath {
    (void)collectionView;
    if (indexPath.item < 0 || indexPath.item >= (NSInteger)self.filterNames.count) return;
    self.model.filterIndex = indexPath.item;
    [self.filterCollection reloadData];
    [self op_requestRender];
}

#pragma mark - Crop actions

- (void)op_updateGeometryLabels {
    self.straightenValueLabel.text = [NSString stringWithFormat:@"%+ld°", (long)lround(self.model.straighten)];
    self.perspectiveHValueLabel.text = [NSString stringWithFormat:@"%+ld", (long)lround(self.model.perspectiveH * 100.0)];
    self.perspectiveVValueLabel.text = [NSString stringWithFormat:@"%+ld", (long)lround(self.model.perspectiveV * 100.0)];
}

- (void)op_syncGeometryControls {
    self.straightenSlider.value = (float)self.model.straighten;
    self.perspectiveHSlider.value = (float)self.model.perspectiveH;
    self.perspectiveVSlider.value = (float)self.model.perspectiveV;
    [self op_updateGeometryLabels];
    self.cropOverlay.cropRectNormalized = self.model.cropRect;
}

- (void)op_straightenChanged:(UISlider *)sender {
    self.model.straighten = (CGFloat)sender.value;
    [self op_updateGeometryLabels];
    [self op_requestRender];
}

- (void)op_perspectiveHChanged:(UISlider *)sender {
    self.model.perspectiveH = (CGFloat)sender.value;
    [self op_updateGeometryLabels];
    [self op_requestRender];
}

- (void)op_perspectiveVChanged:(UISlider *)sender {
    self.model.perspectiveV = (CGFloat)sender.value;
    [self op_updateGeometryLabels];
    [self op_requestRender];
}

- (void)op_cropButtonTapped:(UIButton *)sender {
    CGRect crop = self.model.cropRect;
    switch (sender.tag) {
        case 0: // Rotate 90 degrees clockwise; keep the crop box over the same content.
            self.model.quarterTurns = (self.model.quarterTurns + 1) % 4;
            self.model.cropRect = CGRectMake(1.0 - (crop.origin.y + crop.size.height),
                                             crop.origin.x, crop.size.height, crop.size.width);
            break;
        case 1: // Flip horizontally.
            self.model.flipHorizontal = !self.model.flipHorizontal;
            crop.origin.x = 1.0 - (crop.origin.x + crop.size.width);
            self.model.cropRect = crop;
            break;
        case 2: // Flip vertically.
            self.model.flipVertical = !self.model.flipVertical;
            crop.origin.y = 1.0 - (crop.origin.y + crop.size.height);
            self.model.cropRect = crop;
            break;
        case 3: // Reset all geometry (crop, straighten, perspective, rotate, flips).
            [self.model resetGeometry];
            break;
        default:
            break;
    }
    [self op_syncGeometryControls];
    [self op_requestRender];
}

@end
