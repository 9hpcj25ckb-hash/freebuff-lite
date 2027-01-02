// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - part 3 of OPEditorViewController.m, included by OPEditorViewController.m.

#pragma mark - Done, Cancel and saving

- (void)op_cancelTapped {
    if (self.savingOverlay) return;
    void (^completion)(BOOL, BOOL) = self.onSaved;
    self.onSaved = nil;
    [self dismissViewControllerAnimated:YES completion:^{
        if (completion) completion(NO, NO);
    }];
}

- (void)op_doneTapped {
    if (self.savingOverlay) return;
    if ([self.model isDefault]) {
        [self op_cancelTapped];
        return;
    }
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"Save Edits"
                                                                   message:@"Save Changes keeps the original photo and stores this edit as a new version. Save as Copy creates a new photo and leaves this one untouched."
                                                            preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) weakSelf = self;
    [sheet addAction:[UIAlertAction actionWithTitle:@"Save Changes" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        (void)action;
        [weakSelf op_saveAsCopy:NO];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Save as Copy" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        (void)action;
        [weakSelf op_saveAsCopy:YES];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    UIPopoverPresentationController *popover = sheet.popoverPresentationController;
    if (popover) {
        popover.sourceView = self.doneButton;
        popover.sourceRect = self.doneButton.bounds;
    }
    [self presentViewController:sheet animated:YES completion:nil];
}

- (void)op_showSavingOverlay {
    if (self.savingOverlay) return;
    UIView *overlay = [[UIView alloc] initWithFrame:self.view.bounds];
    overlay.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    overlay.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.72];
    UIActivityIndicatorView *spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleLarge];
    spinner.color = [UIColor whiteColor];
    [spinner startAnimating];
    UILabel *label = [UILabel new];
    label.text = @"Saving full-resolution photo…";
    label.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightMedium];
    label.textColor = [UIColor whiteColor];
    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[spinner, label]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.alignment = UIStackViewAlignmentCenter;
    stack.spacing = 12.0;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [overlay addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [stack.centerXAnchor constraintEqualToAnchor:overlay.centerXAnchor],
        [stack.centerYAnchor constraintEqualToAnchor:overlay.centerYAnchor],
    ]];
    self.savingOverlay = overlay;
    [self.view addSubview:overlay];
}

- (void)op_hideSavingOverlay {
    [self.savingOverlay removeFromSuperview];
    self.savingOverlay = nil;
}

- (void)op_saveAsCopy:(BOOL)asCopy {
    if (self.savingOverlay || !self.asset) return;
    OPDiagLog(@"editor save: start (copy=%d)", asCopy ? 1 : 0);
    [self op_showSavingOverlay];
    PHAsset *asset = self.asset;
    OPEditModel *model = [self.model copy];
    PHContentEditingInputRequestOptions *options = [PHContentEditingInputRequestOptions new];
    options.networkAccessAllowed = YES;
    __weak typeof(self) weakSelf = self;
    [asset requestContentEditingInputWithOptions:options completionHandler:^(PHContentEditingInput *input, NSDictionary *info) {
        (void)info;
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            @autoreleasepool {
                NSError *error = nil;
                BOOL success = NO;
                @try {
                    success = [weakSelf op_performSaveForAsset:asset input:input model:model asCopy:asCopy error:&error];
                } @catch (NSException *exception) {
                    error = [NSError errorWithDomain:@"com.nirab.orbisphotos.editor" code:10
                                            userInfo:@{NSLocalizedDescriptionKey: exception.reason ?: @"The edit could not be saved."}];
                    success = NO;
                }
                OPDiagLog(@"editor save: finished (ok=%d)", success ? 1 : 0);
                NSString *message = error.localizedDescription;
                OPRunOnMain(^{
                    OPEditorViewController *strongSelf = weakSelf;
                    if (!strongSelf) return;
                    [strongSelf op_hideSavingOverlay];
                    if (!success) {
                        OPPresentAlert(strongSelf, @"Couldn't Save", message ?: @"The edit could not be saved. Try again.");
                        return;
                    }
                    void (^completion)(BOOL, BOOL) = strongSelf.onSaved;
                    strongSelf.onSaved = nil;
                    [strongSelf dismissViewControllerAnimated:YES completion:^{
                        if (completion) completion(YES, asCopy);
                    }];
                });
            }
        });
    }];
}

// Runs on a background queue. Builds the full-size render and saves it with
// PhotoKit: a non-destructive edit (PHContentEditingOutput) or a new asset.
- (BOOL)op_performSaveForAsset:(PHAsset *)asset
                         input:(PHContentEditingInput *)input
                         model:(OPEditModel *)model
                        asCopy:(BOOL)asCopy
                         error:(NSError **)outError {
    NSError *(^makeError)(NSString *) = ^NSError *(NSString *message) {
        return [NSError errorWithDomain:@"com.nirab.orbisphotos.editor" code:11
                               userInfo:@{NSLocalizedDescriptionKey: message}];
    };
    if (!input || !input.fullSizeImageURL) {
        if (outError) *outError = makeError(@"The photo is not available for editing right now. Check your internet connection if it is in iCloud.");
        return NO;
    }
    if (!OPEditorSharedContext()) {
        if (outError) *outError = makeError(@"The photo editor is not ready. Close the editor and try again.");
        return NO;
    }
    CIImage *full = [CIImage imageWithContentsOfURL:input.fullSizeImageURL options:nil];
    if (!full) {
        if (outError) *outError = makeError(@"The full-size photo could not be opened.");
        return NO;
    }
    if (input.fullSizeImageOrientation != 0) {
        full = [full imageByApplyingOrientation:(int)input.fullSizeImageOrientation];
    }
    CIImage *rendered = [model renderedImage:full];
    CGRect extent = rendered.extent;
    if (CGRectIsEmpty(extent) || CGRectIsInfinite(extent) ||
        extent.size.width < 1.0 || extent.size.height < 1.0) {
        if (outError) *outError = makeError(@"The edited photo is empty. Change the crop and try again.");
        return NO;
    }

    NSURL *writeURL = nil;
    NSString *tempPath = nil;

    if (asCopy) {
        NSString *directory = [NSTemporaryDirectory() stringByAppendingPathComponent:@"OrbisEdit"];
        [[NSFileManager defaultManager] createDirectoryAtPath:directory withIntermediateDirectories:YES attributes:nil error:nil];
        tempPath = [directory stringByAppendingPathComponent:
                    [NSString stringWithFormat:@"%@.jpg", [[NSUUID UUID] UUIDString]]];
        writeURL = [NSURL fileURLWithPath:tempPath];
    } else {
        PHContentEditingOutput *output = [[PHContentEditingOutput alloc] initWithContentEditingInput:input];
        writeURL = output.renderedContentURL;
        NSError *writeError = nil;
        if (!writeURL || ![self op_writeImage:rendered toURL:writeURL error:&writeError]) {
            if (outError) *outError = writeError ?: makeError(@"The edited photo could not be written.");
            return NO;
        }
        output.adjustmentData = [[PHAdjustmentData alloc] initWithFormatIdentifier:@"com.nirab.orbisphotos.editor"
                                                                     formatVersion:@"1.0"
                                                                              data:[model adjustmentDataRepresentation]];
        dispatch_semaphore_t semaphore = dispatch_semaphore_create(0);
        __block BOOL changeOK = NO;
        __block NSError *changeError = nil;
        [[PHPhotoLibrary sharedPhotoLibrary] performChanges:^{
            PHAssetChangeRequest *change = [PHAssetChangeRequest changeRequestForAsset:asset];
            change.contentEditingOutput = output;
        } completionHandler:^(BOOL success, NSError *error) {
            changeOK = success;
            changeError = error;
            dispatch_semaphore_signal(semaphore);
        }];
        dispatch_semaphore_wait(semaphore, DISPATCH_TIME_FOREVER);
        if (!changeOK) {
            if (outError) *outError = changeError ?: makeError(@"The photo could not be saved.");
            return NO;
        }
        return YES;
    }

    NSError *writeError = nil;
    BOOL wrote = [self op_writeImage:rendered toURL:writeURL error:&writeError];
    if (!wrote) {
        if (tempPath) [[NSFileManager defaultManager] removeItemAtPath:tempPath error:nil];
        if (outError) *outError = writeError ?: makeError(@"The edited copy could not be written.");
        return NO;
    }
    dispatch_semaphore_t semaphore = dispatch_semaphore_create(0);
    __block BOOL changeOK = NO;
    __block NSError *changeError = nil;
    [[PHPhotoLibrary sharedPhotoLibrary] performChanges:^{
        [PHAssetChangeRequest creationRequestForAssetFromImageAtFileURL:writeURL];
    } completionHandler:^(BOOL success, NSError *error) {
        changeOK = success;
        changeError = error;
        dispatch_semaphore_signal(semaphore);
    }];
    dispatch_semaphore_wait(semaphore, DISPATCH_TIME_FOREVER);
    if (tempPath) [[NSFileManager defaultManager] removeItemAtPath:tempPath error:nil];
    if (!changeOK) {
        if (outError) *outError = changeError ?: makeError(@"The copy could not be added to your library.");
        return NO;
    }
    return YES;
}

// Renders the full-size edited image into its own Quartz bitmap through a CPU
// CIContext bound to that bitmap, then writes a JPEG with ImageIO. No GPU
// destination and no Metal CIContext are involved.
- (BOOL)op_writeImage:(CIImage *)image
                toURL:(NSURL *)url
                error:(NSError **)outError {
    NSError *(^fail)(NSString *) = ^NSError *(NSString *message) {
        return [NSError errorWithDomain:@"com.nirab.orbisphotos.editor" code:12
                               userInfo:@{NSLocalizedDescriptionKey: message}];
    };
    if (!image || !url) {
        if (outError) *outError = fail(@"The edited photo could not be written.");
        return NO;
    }
    CGRect extent = image.extent;
    if (CGRectIsEmpty(extent) || CGRectIsInfinite(extent)) {
        if (outError) *outError = fail(@"The edited photo is empty. Change the crop and try again.");
        return NO;
    }
    size_t width = (size_t)ceil(extent.size.width);
    size_t height = (size_t)ceil(extent.size.height);
    if (width < 1 || height < 1 || width > 8192 || height > 8192) {
        if (outError) *outError = fail(@"This photo is too large to save from the editor.");
        return NO;
    }
    CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef bitmap = NULL;
    if (space) {
        bitmap = CGBitmapContextCreate(NULL, width, height, 8, width * 4, space,
                                       kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
        CGColorSpaceRelease(space);
    }
    if (!bitmap) {
        if (outError) *outError = fail(@"The edited photo could not be written.");
        return NO;
    }
    OPDiagLog(@"editor save: rendering %zux%zu on a CPU CGContext", width, height);
    @try {
        NSDictionary<CIContextOption, id> *contextOptions = @{kCIContextCacheIntermediates: @NO};
        CIContext *context = [CIContext contextWithCGContext:bitmap options:contextOptions];
        if (context) {
            [context drawImage:image
                        inRect:CGRectMake(0.0, 0.0, (CGFloat)width, (CGFloat)height)
                      fromRect:extent];
        }
    } @catch (NSException *exception) {
        OPDiagLog(@"editor save render exception: %@", exception.reason ?: @"?");
    }
    CGImageRef cg = CGBitmapContextCreateImage(bitmap);
    CGContextRelease(bitmap);
    if (!cg) {
        if (outError) *outError = fail(@"The edited photo could not be written.");
        return NO;
    }
    BOOL ok = NO;
    NSDictionary *destOptions = @{(__bridge NSString *)kCGImageDestinationLossyCompressionQuality: @0.92};
    CGImageDestinationRef destination = CGImageDestinationCreateWithURL((__bridge CFURLRef)url,
                                                                         CFSTR("public.jpeg"), 1, NULL);
    if (destination) {
        CGImageDestinationAddImage(destination, cg, (__bridge CFDictionaryRef)destOptions);
        ok = CGImageDestinationFinalize(destination);
        CFRelease(destination);
    }
    CGImageRelease(cg);
    if (!ok && outError) *outError = fail(@"The edited photo could not be written.");
    return ok;
}

@end
