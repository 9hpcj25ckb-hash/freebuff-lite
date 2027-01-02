// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - part 2 of OPEditorViewController.m, included by OPEditorViewController.m.

#pragma mark - Preview loading and rendering

- (void)op_loadPreview {
    if (!self.asset) return;
    OPDiagLog(@"editor op_loadPreview: start");
    [self.spinner startAnimating];
    self.loadingLabel.hidden = NO;
    self.doneButton.enabled = NO;
    self.doneButton.alpha = 0.4;
    PHImageRequestOptions *options = [PHImageRequestOptions new];
    options.version = PHImageRequestOptionsVersionCurrent;
    options.deliveryMode = PHImageRequestOptionsDeliveryModeHighQualityFormat;
    options.resizeMode = PHImageRequestOptionsResizeModeExact;
    options.networkAccessAllowed = YES;
    __weak typeof(self) weakSelf = self;
    [[PHImageManager defaultManager] requestImageForAsset:self.asset
                                               targetSize:CGSizeMake(1600.0, 1600.0)
                                              contentMode:PHImageContentModeAspectFit
                                                  options:options
                                            resultHandler:^(UIImage *result, NSDictionary *info) {
        (void)info;
        OPRunOnMain(^{
            OPEditorViewController *strongSelf = weakSelf;
            if (!strongSelf) return;
            [strongSelf.spinner stopAnimating];
            if (!result || !result.CGImage) {
                strongSelf.loadingLabel.text = @"Couldn't load this photo right now.";
                strongSelf.loadingLabel.hidden = NO;
                return;
            }
            strongSelf.loadingLabel.hidden = YES;
            strongSelf.doneButton.enabled = YES;
            strongSelf.doneButton.alpha = 1.0;
            @try {
                strongSelf.sourcePreviewImage = [CIImage imageWithCGImage:result.CGImage];
            } @catch (NSException *exception) {
                OPDiagLog(@"editor op_loadPreview exception: %@", exception.reason ?: @"unknown");
                strongSelf.sourcePreviewImage = nil;
            }
            [strongSelf op_requestRender];
            OPDiagLog(@"editor op_loadPreview: ready");
        });
    }];
}

- (void)op_requestRender {
    if (!self.sourcePreviewImage) return;
    self.renderPending = YES;
    [self op_startNextRender];
}

- (void)op_startNextRender {
    if (self.renderInFlight || !self.renderPending || !self.sourcePreviewImage) return;
    self.renderPending = NO;
    self.renderInFlight = YES;
    NSInteger generation = ++self.renderGeneration;
    OPEditModel *model = [self.model copy];
    OPEditorMode mode = self.mode;
    CIImage *source = self.sourcePreviewImage;
    __weak typeof(self) weakSelf = self;
    dispatch_async(OPEditorRenderQueue(), ^{
        @autoreleasepool {
            UIImage *image = nil;
            @try {
                CIContext *context = OPEditorSharedContext();
                if (context) {
                    CIImage *color = [model colorAdjustedImage:source];
                    CIImage *output = [model geometryAdjustedImage:color applyCrop:(mode != OPEditorModeCrop)];
                    CGRect extent = output.extent;
                    CGFloat side = MAX(extent.size.width, extent.size.height);
                    if (side > 1.0 && !CGRectIsInfinite(extent) && !CGRectIsEmpty(extent)) {
                        CGFloat scale = side > 1024.0 ? (1024.0 / side) : 1.0;
                        CIImage *scaled = scale < 1.0
                            ? [output imageByApplyingTransform:CGAffineTransformMakeScale(scale, scale)]
                            : output;
                        CGRect scaledExtent = scaled.extent;
                        CGImageRef cg = [context createCGImage:scaled fromRect:scaledExtent];
                        if (cg) {
                            image = [UIImage imageWithCGImage:cg];
                            CGImageRelease(cg);
                        }
                    }
                }
            } @catch (NSException *exception) {
                OPDiagLog(@"editor preview render exception: %@", exception.reason ?: @"unknown");
            }
            OPRunOnMain(^{
                OPEditorViewController *strongSelf = weakSelf;
                if (!strongSelf) return;
                strongSelf.renderInFlight = NO;
                if (image && strongSelf.renderGeneration == generation) {
                    [strongSelf op_applyPreviewImage:image];
                }
                [strongSelf op_startNextRender];
            });
        }
    });
}

- (void)op_applyPreviewImage:(UIImage *)image {
    if (!image) return;
    self.imageView.image = image;
    [self op_updateCropOverlayFrame];
}

- (void)op_updateCropOverlayFrame {
    if (!self.cropOverlay) return;
    UIImage *image = self.imageView.image;
    CGRect bounds = self.cropOverlay.bounds;
    if (!image || image.size.width <= 0.0 || image.size.height <= 0.0 ||
        bounds.size.width <= 0.0 || bounds.size.height <= 0.0) {
        self.cropOverlay.imageFrame = CGRectZero;
        return;
    }
    CGFloat scale = MIN(bounds.size.width / image.size.width, bounds.size.height / image.size.height);
    CGFloat width = image.size.width * scale;
    CGFloat height = image.size.height * scale;
    self.cropOverlay.imageFrame = CGRectMake(floor((bounds.size.width - width) / 2.0),
                                             floor((bounds.size.height - height) / 2.0),
                                             width, height);
}

#pragma mark - Mode

- (void)op_modeChanged {
    OPEditorMode mode = (OPEditorMode)self.modeControl.selectedSegmentIndex;
    if (mode < OPEditorModeAdjust || mode > OPEditorModeCrop) mode = OPEditorModeAdjust;
    self.mode = mode;
    [self op_updatePanelsVisibility];
    self.cropOverlay.hidden = (mode != OPEditorModeCrop);
    self.cropOverlay.userInteractionEnabled = (mode == OPEditorModeCrop);
    if (mode == OPEditorModeCrop) {
        self.cropOverlay.cropRectNormalized = self.model.cropRect;
        [self op_syncGeometryControls];
    }
    if (mode == OPEditorModeFilters) [self op_prepareFilterThumbnailsIfNeeded];
    if (mode == OPEditorModeAdjust) [self op_refreshAdjustmentUI];
    [self op_requestRender];
}
