#pragma mark - Picking media

- (void)pickTapped {
    [self.view endEditing:YES];
    if (_composeBusy || _mediaLoading) return;
    PHPickerConfiguration *config = [[PHPickerConfiguration alloc] init];
    config.filter = [PHPickerFilter anyFilterMatchingSubfilters:@[ [PHPickerFilter imagesFilter], [PHPickerFilter videosFilter] ]];
    config.selectionLimit = 1;
    // Load the picked item as it is (no transcoding by the picker), so the
    // uploaded file is exactly the photo the user picked.
    config.preferredAssetRepresentationMode = PHPickerConfigurationAssetRepresentationModeCurrent;
    PHPickerViewController *picker = [[PHPickerViewController alloc] initWithConfiguration:config];
    picker.delegate = self;
    [self presentViewController:picker animated:YES completion:nil];
}

// Concrete type identifiers the provider can load for this item, in the
// provider's order (the original file first: PNG, JPEG, HEIC...), with the
// abstract public.image as the last fallback. Loading a concrete type makes
// sure the data is the picked item itself.
- (NSArray<NSString *> *)imageTypeIdentifiersForProvider:(NSItemProvider *)provider {
    NSMutableArray<NSString *> *types = [NSMutableArray array];
    for (NSString *type in provider.registeredTypeIdentifiers) {
        if (![type isKindOfClass:[NSString class]] || type.length == 0) continue;
        if ([type isEqualToString:@"public.movie"] || [type isEqualToString:@"public.video"]) continue;
        if ([type rangeOfString:@"live-photo"].location != NSNotFound) continue;
        if (![types containsObject:type]) [types addObject:type];
    }
    if (![types containsObject:@"public.image"]) [types addObject:@"public.image"];
    return types;
}

// Tries each type identifier in turn until the provider returns data.
static void BALoadImageData(NSItemProvider *provider, NSArray<NSString *> *types, NSUInteger index, void (^completion)(NSData *data, NSError *error)) {
    if (index >= types.count) {
        NSError *failure = [NSError errorWithDomain:@"BuffyAskPicker" code:1 userInfo:@{ NSLocalizedDescriptionKey: @"Could not load that image from Photos." }];
        completion(nil, failure);
        return;
    }
    NSString *type = types[index];
    [provider loadDataRepresentationForTypeIdentifier:type completionHandler:^(NSData *data, NSError *error) {
        if (data.length > 0) {
            completion(data, nil);
            return;
        }
        BALoadImageData(provider, types, index + 1, completion);
    }];
}

- (void)picker:(PHPickerViewController *)picker didFinishPicking:(NSArray<PHPickerResult *> *)results {
    [picker dismissViewControllerAnimated:YES completion:nil];
    if (_composeBusy) return;
    if (results.count == 0) return; // Cancelled: keep the current message and media.
    PHPickerResult *result = results.firstObject;
    NSItemProvider *provider = result.itemProvider;
    if (provider == nil) {
        [self setStatusLabel:_composeStatusLabel text:@"Could not read that item from Photos." error:YES];
        return;
    }
    NSString *suggested = provider.suggestedName;

    // A new pick replaces the old one. Bump the token so a slow load from an
    // earlier pick can never overwrite this pick's file.
    _pickToken += 1;
    NSUInteger token = _pickToken;
    [self clearPickedMedia];
    _mediaLoading = YES;
    [self refreshComposeControls];

    if ([provider hasItemConformingToTypeIdentifier:@"public.image"]) {
        [self setStatusLabel:_composeStatusLabel text:@"Loading image..." error:NO];
        NSArray<NSString *> *types = [self imageTypeIdentifiersForProvider:provider];
        __weak typeof(self) weakSelf = self;
        BALoadImageData(provider, types, 0, ^(NSData *data, NSError *error) {
            dispatch_async(dispatch_get_main_queue(), ^{
                BuffyAskPrefsListController *strongSelf = weakSelf;
                if (!strongSelf || strongSelf->_pickToken != token) return;
                [strongSelf ingestImageData:data error:error suggestedName:suggested token:token];
            });
        });
    } else if ([provider hasItemConformingToTypeIdentifier:@"public.movie"]) {
        [self setStatusLabel:_composeStatusLabel text:@"Loading video..." error:NO];
        __weak typeof(self) weakSelf = self;
        [provider loadFileRepresentationForTypeIdentifier:@"public.movie" completionHandler:^(NSURL *url, NSError *error) {
            // The provider removes the file when this handler returns, so copy it now.
            NSString *destPath = nil;
            NSError *copyError = nil;
            if (url) {
                NSString *ext = url.pathExtension.length > 0 ? url.pathExtension.lowercaseString : @"mov";
                destPath = [NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"buffyask-video-%@.%@", [NSUUID UUID].UUIDString, ext]];
                if (![[NSFileManager defaultManager] copyItemAtURL:url toURL:[NSURL fileURLWithPath:destPath] error:&copyError]) {
                    [[NSFileManager defaultManager] removeItemAtPath:destPath error:NULL];
                    destPath = nil;
                }
            }
            dispatch_async(dispatch_get_main_queue(), ^{
                BuffyAskPrefsListController *strongSelf = weakSelf;
                if (!strongSelf || strongSelf->_pickToken != token) {
                    if (destPath) [[NSFileManager defaultManager] removeItemAtPath:destPath error:NULL];
                    return;
                }
                if (error || !destPath) {
                    strongSelf->_mediaLoading = NO;
                    [strongSelf refreshComposeControls];
                    NSString *message = error.localizedDescription ?: copyError.localizedDescription ?: @"Could not load that video.";
                    [strongSelf setStatusLabel:strongSelf->_composeStatusLabel text:message error:YES];
                    return;
                }
                [strongSelf ingestVideoAtPath:destPath suggestedName:suggested token:token];
            });
        }];
    } else {
        _mediaLoading = NO;
        [self refreshComposeControls];
        [self setStatusLabel:_composeStatusLabel text:@"That item is not an image or video." error:YES];
    }
}

// Decides JPEG/PNG/GIF as is, converts HEIC and other photo formats to JPEG.
- (void)ingestImageData:(NSData *)data error:(NSError *)error suggestedName:(NSString *)suggested token:(NSUInteger)token {
    if (error || data.length == 0) {
        _mediaLoading = NO;
        [self refreshComposeControls];
        [self setStatusLabel:_composeStatusLabel text:(error.localizedDescription ?: @"Could not load that image.") error:YES];
        return;
    }
    [self setStatusLabel:_composeStatusLabel text:@"Preparing image..." error:NO];
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        const unsigned char *bytes = (const unsigned char *)data.bytes;
        NSUInteger len = data.length;
        NSData *outData = data;
        const char *directExt = BAMediaDirectImageExtension(bytes, (size_t)len);
        NSString *ext = directExt ? [NSString stringWithUTF8String:directExt] : nil;
        if (ext == nil) {
            // HEIC/HEIF and other formats: convert to JPEG.
            UIImage *image = [UIImage imageWithData:data];
            outData = image ? UIImageJPEGRepresentation(image, 0.9) : nil;
            ext = @"jpg";
        }
        NSString *mime = [NSString stringWithUTF8String:BAMediaMIMEForExtension(ext.UTF8String)];
        char nameBuffer[256];
        NSString *filename = nil;
        if (BAMediaBuildFilename(suggested.UTF8String, "photo", ext.UTF8String, nameBuffer, sizeof(nameBuffer))) {
            filename = [NSString stringWithUTF8String:nameBuffer];
        }
        if (filename.length == 0) filename = [NSString stringWithFormat:@"photo.%@", ext];
        NSString *tmpPath = [NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"buffyask-media-%@.%@", [NSUUID UUID].UUIDString, ext]];
        BOOL written = outData.length > 0 && [outData writeToFile:tmpPath atomically:YES];
        dispatch_async(dispatch_get_main_queue(), ^{
            BuffyAskPrefsListController *strongSelf = weakSelf;
            if (!strongSelf || strongSelf->_pickToken != token) {
                if (written) [[NSFileManager defaultManager] removeItemAtPath:tmpPath error:NULL];
                return;
            }
            if (!written) {
                strongSelf->_mediaLoading = NO;
                [strongSelf refreshComposeControls];
                [strongSelf setStatusLabel:strongSelf->_composeStatusLabel text:@"Could not prepare that image (out of memory or disk space)." error:YES];
                return;
            }
            double mb = (double)outData.length / (1024.0 * 1024.0);
            NSString *kind = [ext isEqualToString:@"jpg"] ? @"Image (sent as JPEG)" : @"Image";
            NSString *summary = [NSString stringWithFormat:@"%@: %@ (%.2f MB)", kind, filename, mb];
            [strongSelf adoptMediaAtPath:tmpPath filename:filename mime:mime summary:summary];
        });
    });
}

- (void)ingestVideoAtPath:(NSString *)path suggestedName:(NSString *)suggested token:(NSUInteger)token {
    (void)token;
    NSDictionary *attrs = [[NSFileManager defaultManager] attributesOfItemAtPath:path error:NULL];
    unsigned long long size = [(NSNumber *)attrs[NSFileSize] unsignedLongLongValue];
    if (size == 0) {
        [[NSFileManager defaultManager] removeItemAtPath:path error:NULL];
        _mediaLoading = NO;
        [self refreshComposeControls];
        [self setStatusLabel:_composeStatusLabel text:@"That video is empty." error:YES];
        return;
    }
    if (size > BA_LITTERBOX_MAX_BYTES) {
        [[NSFileManager defaultManager] removeItemAtPath:path error:NULL];
        double limMB = (double)BA_LITTERBOX_MAX_BYTES / (1024.0 * 1024.0);
        NSString *msg = [NSString stringWithFormat:@"Video is %.1f MB. The upload limit is %.0f MB, so this video was not picked.", (double)size / (1024.0 * 1024.0), limMB];
        _mediaLoading = NO;
        [self refreshComposeControls];
        [self setStatusLabel:_composeStatusLabel text:msg error:YES];
        return;
    }
    NSString *ext = path.pathExtension.length > 0 ? path.pathExtension.lowercaseString : @"mov";
    NSString *mime = [NSString stringWithUTF8String:BAMediaMIMEForExtension(ext.UTF8String)];
    char nameBuffer[256];
    NSString *filename = nil;
    if (BAMediaBuildFilename(suggested.UTF8String, "video", ext.UTF8String, nameBuffer, sizeof(nameBuffer))) {
        filename = [NSString stringWithUTF8String:nameBuffer];
    }
    if (filename.length == 0) filename = [NSString stringWithFormat:@"video.%@", ext];
    double mb = (double)size / (1024.0 * 1024.0);
    NSString *summary = [NSString stringWithFormat:@"Video: %@ (%.1f MB)", filename, mb];
    if (size > BA_CATBOX_MAX_BYTES) {
        summary = [summary stringByAppendingString:@" - over 200 MB: only litterbox (72h) will be tried."];
    }
    [self adoptMediaAtPath:path filename:filename mime:mime summary:summary];
}

- (void)adoptMediaAtPath:(NSString *)path filename:(NSString *)filename mime:(NSString *)mime summary:(NSString *)summary {
    if (_mediaFileURL) {
        [[NSFileManager defaultManager] removeItemAtURL:_mediaFileURL error:NULL];
    }
    _mediaFileURL = [NSURL fileURLWithPath:path];
    _mediaFilename = [filename copy];
    _mediaMIME = [mime copy];
    _uploadedURL = nil;
    _mediaLoading = NO;
    _mediaLabel.text = summary;
    _mediaLabel.textColor = [UIColor labelColor];
    [self setStatusLabel:_composeStatusLabel text:@"Media ready. Tap Send to Buffy." error:NO];
    // The pick is done: put the keyboard (and its shortcuts bar) away so the
    // picked file name, the status and the Send button are all fully visible.
    [self.view endEditing:YES];
    [self refreshComposeControls];
    [self scrollSendButtonIntoViewAfterDelay];
}

#pragma mark - Sending

- (void)sendTapped {
    [self.view endEditing:YES];
    if (_composeBusy) return;
    if (_mediaLoading) {
        [self setStatusLabel:_composeStatusLabel text:@"Wait for the picked photo or video to finish loading." error:YES];
        return;
    }
    [self saveSettings];

    NSString *token = BATrimmed(_tokenField.text ?: @"");
    NSString *text = BATrimmed(_composeView.text ?: @"");
    if (text.length == 0 && !_mediaFileURL) {
        [self setStatusLabel:_composeStatusLabel text:@"Type a message or pick an image or video first." error:YES];
        return;
    }
    if (token.length == 0) {
        [self setStatusLabel:_composeStatusLabel text:@"No GitHub token. Paste a token in the GitHub section, tap Test connection, then Send." error:YES];
        return;
    }

    [self setComposeBusy:YES];
    if (_mediaFileURL && _uploadedURL.length == 0) {
        NSString *path = _mediaFileURL.path;
        NSString *filename = _mediaFilename ?: @"file";
        NSString *mime = _mediaMIME ?: @"application/octet-stream";
        __weak typeof(self) weakSelf = self;
        BAUploadMedia(path, filename, mime, ^(NSString *message) {
            BuffyAskPrefsListController *strongSelf = weakSelf;
            if (!strongSelf) return;
            [strongSelf setStatusLabel:strongSelf->_composeStatusLabel text:message error:NO];
        }, ^(BOOL ok, NSString *url, BOOL permanent, NSString *errorMessage) {
            BuffyAskPrefsListController *strongSelf = weakSelf;
            if (!strongSelf) return;
            if (!ok) {
                [strongSelf setStatusLabel:strongSelf->_composeStatusLabel text:(errorMessage ?: @"Upload failed.") error:YES];
                [strongSelf setComposeBusy:NO];
                return;
            }
            strongSelf->_uploadedURL = [url copy];
            [strongSelf createIssueForText:text mediaURL:url token:token];
        });
    } else {
        [self createIssueForText:text mediaURL:_uploadedURL token:token];
    }
}

- (void)createIssueForText:(NSString *)text mediaURL:(NSString *)mediaURL token:(NSString *)token {
    if (_composeBusy == NO) [self setComposeBusy:YES];
    NSString *owner = BATrimmed(_ownerField.text ?: @"");
    NSString *repo = BATrimmed(_repoField.text ?: @"");
    if (owner.length == 0) owner = BA_DEFAULT_GITHUB_OWNER;
    if (repo.length == 0) repo = BA_DEFAULT_GITHUB_REPO;
    [self setStatusLabel:_composeStatusLabel text:[NSString stringWithFormat:@"Creating GitHub issue in %@/%@...", owner, repo] error:NO];

    NSString *body = BAGitHubIssueBody(@"from: pt compose", text, mediaURL.length > 0 ? @[ mediaURL ] : nil);
    NSString *title = BAGitHubIssueTitle(text, mediaURL.length > 0 ? @"media" : @"message");
    __weak typeof(self) weakSelf = self;
    BAGitHubCreateIssue(token, owner, repo, title, body, ^(BOOL ok, NSString *issueURL, NSString *errorMessage) {
        BuffyAskPrefsListController *strongSelf = weakSelf;
        if (!strongSelf) return;
        if (ok) {
            NSMutableString *message = [NSMutableString stringWithString:@"Sent to Buffy."];
            if (issueURL.length > 0) [message appendFormat:@"\nIssue: %@", issueURL];
            if (mediaURL.length > 0) [message appendFormat:@"\nMedia link: %@", mediaURL];
            [strongSelf setStatusLabel:strongSelf->_composeStatusLabel text:message error:NO];
            strongSelf->_composeView.text = @"";
            [strongSelf clearPickedMedia];
            [strongSelf setComposeBusy:NO];
            [strongSelf textViewDidChange:strongSelf->_composeView];
        } else {
            NSMutableString *message = [NSMutableString stringWithFormat:@"Not sent: %@", errorMessage ?: @"unknown error"];
            if (mediaURL.length > 0) [message appendFormat:@"\nMedia was uploaded: %@", mediaURL];
            [strongSelf setStatusLabel:strongSelf->_composeStatusLabel text:message error:YES];
            [strongSelf setComposeBusy:NO];
        }
    });
}

#pragma mark - GitHub test

- (void)testTapped {
    [self.view endEditing:YES];
    if (_testBusy) return;
    [self saveSettings];
    _testBusy = YES;
    _testButton.enabled = NO;
    _testButton.alpha = 0.5;
    [_testSpinner startAnimating];
    [self setStatusLabel:_testStatusLabel text:@"Checking GitHub..." error:NO];

    NSString *token = BATrimmed(_tokenField.text ?: @"");
    NSString *owner = BATrimmed(_ownerField.text ?: @"");
    NSString *repo = BATrimmed(_repoField.text ?: @"");
    __weak typeof(self) weakSelf = self;
    BAGitHubTestConnection(token, owner, repo, ^(BOOL ok, NSString *message) {
        BuffyAskPrefsListController *strongSelf = weakSelf;
        if (!strongSelf) return;
        strongSelf->_testBusy = NO;
        strongSelf->_testButton.enabled = YES;
        strongSelf->_testButton.alpha = 1.0;
        [strongSelf->_testSpinner stopAnimating];
        [strongSelf setStatusLabel:strongSelf->_testStatusLabel text:message error:!ok];
    });
}

@end
