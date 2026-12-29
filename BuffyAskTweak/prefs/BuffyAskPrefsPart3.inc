#pragma mark - Picking media

- (void)pickTapped {
    [self.view endEditing:YES];
    if (_composeBusy || _mediaLoading) return;
    PHPickerConfiguration *config = [[PHPickerConfiguration alloc] init];
    config.filter = [PHPickerFilter anyFilterMatchingSubfilters:@[ [PHPickerFilter imagesFilter], [PHPickerFilter videosFilter] ]];
    // One picker session takes up to 50 images or videos (v2.4).
    config.selectionLimit = BAMEDIA_MAX_ITEMS;
    // Load the picked items as they are (no transcoding by the picker), so the
    // uploaded files are exactly the photos the user picked.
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

#pragma mark - Loading picked items

// Display name of an item for status text and failure lines ("IMG_2024.heic").
- (NSString *)displayNameForProvider:(NSItemProvider *)provider index:(NSUInteger)index {
    NSString *suggested = provider.suggestedName;
    if (suggested.length > 0) return suggested;
    return [NSString stringWithFormat:@"item %lu", (unsigned long)(index + 1)];
}

// One picked item has finished: either adopted into _mediaItems or recorded in
// _loadFailures. _pendingLoads reaches 0 when every result of the pick session
// is handled; then the list, the count and the Send button are updated.
- (void)finishPickerLoadWithToken:(NSUInteger)token {
    if (_pickToken != token) return;
    _pendingLoads = _pendingLoads > 0 ? _pendingLoads - 1 : 0;
    if (_pendingLoads > 0) {
        NSUInteger done = _mediaItems.count + _loadFailures.count;
        NSUInteger total = done + _pendingLoads;
        [self setStatusLabel:_composeStatusLabel text:[NSString stringWithFormat:@"Loading %lu of %lu...", (unsigned long)done, (unsigned long)total] error:NO];
        [self refreshComposeControls];
        return;
    }
    _mediaLoading = NO;
    [self.view endEditing:YES];
    [self reloadMediaRows];
    [self updateMediaSummary];
    if (_mediaItems.count > 0) {
        NSMutableString *message = [NSMutableString stringWithString:@"Media ready. Tap Send to Buffy."];
        if (_loadFailures.count > 0) {
            [message appendFormat:@" %lu item(s) could not be loaded and will be listed in the issue.", (unsigned long)_loadFailures.count];
        }
        [self setStatusLabel:_composeStatusLabel text:message error:_loadFailures.count > 0];
    } else if (_loadFailures.count > 0) {
        [self setStatusLabel:_composeStatusLabel text:@"No items could be loaded from Photos." error:YES];
    }
    [self refreshComposeControls];
    [self scrollSendButtonIntoViewAfterDelay];
}

- (void)pickerLoadFailedWithName:(NSString *)name reason:(NSString *)reason token:(NSUInteger)token {
    if (_pickToken != token) return;
    NSString *cleanName = name.length > 0 ? name : @"item";
    char lineBuffer[400];
    NSString *line = nil;
    if (BAMediaFailureLine(cleanName.UTF8String, (reason ?: @"Could not load that item from Photos.").UTF8String, lineBuffer, sizeof(lineBuffer))) {
        line = [NSString stringWithUTF8String:lineBuffer];
    }
    if (line.length > 0) [_loadFailures addObject:line];
    [self finishPickerLoadWithToken:token];
}

- (void)picker:(PHPickerViewController *)picker didFinishPicking:(NSArray<PHPickerResult *> *)results {
    [picker dismissViewControllerAnimated:YES completion:nil];
    if (_composeBusy) return;
    if (results.count == 0) return; // Cancelled: keep the current message and media.
    NSArray<PHPickerResult *> *chosen = results;
    if (chosen.count > BAMEDIA_MAX_ITEMS) {
        chosen = [chosen subarrayWithRange:NSMakeRange(0, BAMEDIA_MAX_ITEMS)];
    }
    // A new pick replaces the old list. Bump the token so a slow load from an
    // earlier pick can never add to this pick's list.
    _pickToken += 1;
    NSUInteger token = _pickToken;
    [self clearPickedMedia];
    _mediaLoading = YES;
    _pendingLoads = chosen.count;
    [self setStatusLabel:_composeStatusLabel text:[NSString stringWithFormat:@"Loading %lu of %lu...", 0UL, (unsigned long)chosen.count] error:NO];
    [self refreshComposeControls];
    for (NSUInteger i = 0; i < chosen.count; i++) {
        [self loadPickerResult:chosen[i] index:i token:token];
    }
}

// Loads one result of the pick session: image data (PNG/JPEG/GIF as is, other
// formats converted to JPEG later) or a video file copy. Every path ends in
// adoptMediaAtPath: or pickerLoadFailedWithName:reason:token:.
- (void)loadPickerResult:(PHPickerResult *)result index:(NSUInteger)index token:(NSUInteger)token {
    NSItemProvider *provider = result.itemProvider;
    NSString *name = [self displayNameForProvider:provider index:index];
    if (provider == nil) {
        [self pickerLoadFailedWithName:name reason:@"Could not read that item from Photos." token:token];
        return;
    }
    __weak typeof(self) weakSelf = self;
    if ([provider hasItemConformingToTypeIdentifier:@"public.image"]) {
        NSArray<NSString *> *types = [self imageTypeIdentifiersForProvider:provider];
        BALoadImageData(provider, types, 0, ^(NSData *data, NSError *error) {
            dispatch_async(dispatch_get_main_queue(), ^{
                BuffyAskPrefsListController *strongSelf = weakSelf;
                if (!strongSelf || strongSelf->_pickToken != token) return;
                [strongSelf ingestImageData:data error:error suggestedName:name token:token];
            });
        });
    } else if ([provider hasItemConformingToTypeIdentifier:@"public.movie"]) {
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
                    NSString *message = error.localizedDescription ?: copyError.localizedDescription ?: @"Could not load that video.";
                    [strongSelf pickerLoadFailedWithName:name reason:message token:token];
                    return;
                }
                [strongSelf ingestVideoAtPath:destPath suggestedName:name token:token];
            });
        }];
    } else {
        [self pickerLoadFailedWithName:name reason:@"That item is not an image or video." token:token];
    }
}

// Decides JPEG/PNG/GIF as is, converts HEIC and other photo formats to JPEG.
- (void)ingestImageData:(NSData *)data error:(NSError *)error suggestedName:(NSString *)suggested token:(NSUInteger)token {
    if (error || data.length == 0) {
        NSString *reason = error.localizedDescription ?: @"Could not load that image from Photos.";
        [self pickerLoadFailedWithName:suggested reason:reason token:token];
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
                [strongSelf pickerLoadFailedWithName:suggested reason:@"Could not prepare that image (out of memory or disk space)." token:token];
                return;
            }
            double mb = (double)outData.length / (1024.0 * 1024.0);
            NSString *kind = [ext isEqualToString:@"jpg"] ? @"Image (sent as JPEG)" : @"Image";
            NSString *summary = [NSString stringWithFormat:@"%@: %@ (%.2f MB)", kind, filename, mb];
            [strongSelf adoptMediaAtPath:tmpPath filename:filename mime:mime summary:summary token:token];
        });
    });
}

- (void)ingestVideoAtPath:(NSString *)path suggestedName:(NSString *)suggested token:(NSUInteger)token {
    NSDictionary *attrs = [[NSFileManager defaultManager] attributesOfItemAtPath:path error:NULL];
    unsigned long long size = [(NSNumber *)attrs[NSFileSize] unsignedLongLongValue];
    if (size == 0) {
        [[NSFileManager defaultManager] removeItemAtPath:path error:NULL];
        [self pickerLoadFailedWithName:suggested reason:@"That video is empty." token:token];
        return;
    }
    if (size > BA_LITTERBOX_MAX_BYTES) {
        [[NSFileManager defaultManager] removeItemAtPath:path error:NULL];
        double limMB = (double)BA_LITTERBOX_MAX_BYTES / (1024.0 * 1024.0);
        NSString *msg = [NSString stringWithFormat:@"Video is %.1f MB. The upload limit is %.0f MB, so this video was not picked.", (double)size / (1024.0 * 1024.0), limMB];
        [self pickerLoadFailedWithName:suggested reason:msg token:token];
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
    [self adoptMediaAtPath:path filename:filename mime:mime summary:summary token:token];
}

- (void)adoptMediaAtPath:(NSString *)path filename:(NSString *)filename mime:(NSString *)mime summary:(NSString *)summary token:(NSUInteger)token {
    if (_pickToken != token) {
        [[NSFileManager defaultManager] removeItemAtPath:path error:NULL];
        return;
    }
    BuffyAskMediaItem *item = [[BuffyAskMediaItem alloc] init];
    item.filePath = path;
    item.filename = filename;
    item.mimeType = mime;
    item.summary = summary;
    item.uploadedURL = nil;
    [_mediaItems addObject:item];
    [self finishPickerLoadWithToken:token];
}

#pragma mark - Sending

- (void)sendTapped {
    [self.view endEditing:YES];
    if (_composeBusy) return;
    if (_mediaLoading) {
        [self setStatusLabel:_composeStatusLabel text:@"Wait for the picked photos or videos to finish loading." error:YES];
        return;
    }
    [self saveSettings];

    NSString *token = BATrimmed(_tokenField.text ?: @"");
    NSString *text = BATrimmed(_composeView.text ?: @"");
    if (text.length == 0 && _mediaItems.count == 0) {
        [self setStatusLabel:_composeStatusLabel text:@"Type a message or pick images or videos first." error:YES];
        return;
    }
    if (token.length == 0) {
        [self setStatusLabel:_composeStatusLabel text:@"No GitHub token. Paste a token in the GitHub section, tap Test connection, then Send." error:YES];
        return;
    }

    [self setComposeBusy:YES];
    [_uploadFailures removeAllObjects];
    [self reloadMediaRows];
    [self uploadNextMediaFromIndex:0 text:text token:token pickToken:_pickToken];
}

// Uploads the items that have no link yet, one at a time in list order, then
// creates the issue. A failed item adds a "media failed: ..." line and the
// remaining items still upload. Items that already have a link (retry after an
// issue error) are skipped.
- (void)uploadNextMediaFromIndex:(NSUInteger)startIndex text:(NSString *)text token:(NSString *)token pickToken:(NSUInteger)pickToken {
    NSUInteger index = startIndex;
    while (index < _mediaItems.count && _mediaItems[index].uploadedURL.length > 0) index++;
    if (index >= _mediaItems.count) {
        [self createIssueForText:text token:token pickToken:pickToken];
        return;
    }
    BuffyAskMediaItem *item = _mediaItems[index];
    NSUInteger total = _mediaItems.count;
    [self setStatusLabel:_composeStatusLabel text:[NSString stringWithFormat:@"Uploading item %lu of %lu: %@", (unsigned long)(index + 1), (unsigned long)total, item.filename] error:NO];
    __weak typeof(self) weakSelf = self;
    BAUploadMedia(item.filePath, item.filename, item.mimeType, ^(NSString *message) {
        BuffyAskPrefsListController *strongSelf = weakSelf;
        if (!strongSelf || strongSelf->_pickToken != pickToken) return;
        [strongSelf setStatusLabel:strongSelf->_composeStatusLabel text:message error:NO];
    }, ^(BOOL ok, NSString *url, BOOL permanent, NSString *errorMessage) {
        BuffyAskPrefsListController *strongSelf = weakSelf;
        if (!strongSelf || strongSelf->_pickToken != pickToken) return;
        if (ok && url.length > 0) {
            item.uploadedURL = [url copy];
        } else {
            char lineBuffer[400];
            if (BAMediaFailureLine(item.filename.UTF8String, (errorMessage ?: @"Upload failed.").UTF8String, lineBuffer, sizeof(lineBuffer))) {
                [strongSelf->_uploadFailures addObject:[NSString stringWithUTF8String:lineBuffer]];
            }
        }
        [strongSelf reloadMediaRows];
        [strongSelf uploadNextMediaFromIndex:index + 1 text:text token:token pickToken:pickToken];
    });
}

- (void)createIssueForText:(NSString *)text token:(NSString *)token pickToken:(NSUInteger)pickToken {
    if (_pickToken != pickToken) return;
    NSMutableArray<NSString *> *urls = [NSMutableArray array];
    for (BuffyAskMediaItem *item in _mediaItems) {
        if (item.uploadedURL.length > 0) [urls addObject:item.uploadedURL];
    }
    NSMutableArray<NSString *> *failureLines = [NSMutableArray arrayWithArray:_loadFailures];
    [failureLines addObjectsFromArray:_uploadFailures];

    if (!BAMediaShouldCreateIssue(text.length > 0 ? 1 : 0, (int)urls.count)) {
        // No text and no uploaded media left: do not create an empty issue.
        NSMutableString *message = [NSMutableString stringWithString:@"Not sent: no media could be uploaded."];
        for (NSString *line in failureLines) [message appendFormat:@"\n%@", line];
        [self setStatusLabel:_composeStatusLabel text:message error:YES];
        [self setComposeBusy:NO];
        return;
    }

    if (_composeBusy == NO) [self setComposeBusy:YES];
    NSString *owner = BATrimmed(_ownerField.text ?: @"");
    NSString *repo = BATrimmed(_repoField.text ?: @"");
    if (owner.length == 0) owner = BA_DEFAULT_GITHUB_OWNER;
    if (repo.length == 0) repo = BA_DEFAULT_GITHUB_REPO;
    [self setStatusLabel:_composeStatusLabel text:[NSString stringWithFormat:@"Creating GitHub issue in %@/%@...", owner, repo] error:NO];

    NSString *body = BAGitHubIssueBody(@"from: pt compose", text, urls, failureLines);
    NSString *fallback = urls.count > 0 ? @"media" : (failureLines.count > 0 ? @"media failed" : @"message");
    NSString *title = BAGitHubIssueTitle(text, fallback);
    __weak typeof(self) weakSelf = self;
    BAGitHubCreateIssue(token, owner, repo, title, body, ^(BOOL ok, NSString *issueURL, NSString *errorMessage) {
        BuffyAskPrefsListController *strongSelf = weakSelf;
        if (!strongSelf) return;
        if (ok) {
            NSMutableString *message = [NSMutableString stringWithString:@"Sent to Buffy."];
            if (issueURL.length > 0) [message appendFormat:@"\nIssue: %@", issueURL];
            if (urls.count == 1) [message appendFormat:@"\nMedia link: %@", urls.firstObject];
            else if (urls.count > 1) [message appendFormat:@"\nMedia links: %lu (one media: line each in the issue)", (unsigned long)urls.count];
            if (failureLines.count > 0) [message appendFormat:@"\nFailed items: %lu (listed in the issue)", (unsigned long)failureLines.count];
            [strongSelf setStatusLabel:strongSelf->_composeStatusLabel text:message error:failureLines.count > 0];
            strongSelf->_composeView.text = @"";
            [strongSelf clearPickedMedia];
            [strongSelf setComposeBusy:NO];
            [strongSelf textViewDidChange:strongSelf->_composeView];
        } else {
            NSMutableString *message = [NSMutableString stringWithFormat:@"Not sent: %@", errorMessage ?: @"unknown error"];
            if (urls.count > 0) {
                [message appendFormat:@"\n%lu media link(s) are uploaded and kept. Tap Send to try the issue again.", (unsigned long)urls.count];
            }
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
