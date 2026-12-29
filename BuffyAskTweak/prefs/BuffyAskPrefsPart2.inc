#pragma mark - App hijack settings and app picker

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    [textField resignFirstResponder];
    return YES;
}

- (void)persistHijackSettings {
    if (!_defaults) _defaults = [[NSUserDefaults alloc] initWithSuiteName:BA_DEFAULTS_SUITE];
    [_defaults setBool:_hijackSwitch.isOn forKey:BA_PREF_HIJACK_ENABLED];
    NSArray<NSString *> *sorted = [[_hijackedIDs allObjects] sortedArrayUsingSelector:@selector(compare:)];
    [_defaults setObject:sorted ?: @[] forKey:BA_PREF_HIJACKED_APPS];
    [_defaults synchronize];
}

- (void)updateHijackSwitchStates {
    BOOL master = _hijackSwitch.isOn;
    for (BuffyAskAppItem *item in _allApps) {
        UISwitch *toggle = item.toggle;
        if (toggle == nil) continue;
        toggle.on = [_hijackedIDs containsObject:item.bundleID];
        toggle.enabled = master;
        toggle.alpha = master ? 1.0 : 0.45;
    }
}

- (void)hijackMasterChanged:(UISwitch *)sender {
    [self updateHijackSwitchStates];
    [self persistHijackSettings];
}

- (void)appSwitchChanged:(BuffyAskAppSwitch *)sender {
    NSString *bundleID = sender.bundleID;
    if (bundleID.length == 0) return;
    if (BAHijackIsProtectedBundle(bundleID.UTF8String)) {
        sender.on = NO;
        [self updateHijackSwitchStates];
        return;
    }
    if (sender.isOn) {
        [_hijackedIDs addObject:bundleID];
    } else {
        [_hijackedIDs removeObject:bundleID];
    }
    [self persistHijackSettings];
}

- (void)appSearchChanged:(UITextField *)sender {
    [self reloadAppRows];
}

- (void)loadInstalledApps {
    if (_appsLoading) return;
    _appsLoading = YES;
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSArray<BuffyAskAppItem *> *items = [BuffyAskPrefsListController fetchInstalledApps];
        dispatch_async(dispatch_get_main_queue(), ^{
            BuffyAskPrefsListController *strongSelf = weakSelf;
            if (!strongSelf) return;
            strongSelf->_appsLoading = NO;
            strongSelf->_appsLoaded = YES;
            strongSelf->_allApps = [items mutableCopy];
            [strongSelf updateHijackSwitchStates];
            [strongSelf reloadAppRows];
        });
    });
}

// Reads every installed app (App Store and system) from Launch Services.
+ (NSArray<BuffyAskAppItem *> *)fetchInstalledApps {
    NSMutableArray<BuffyAskAppItem *> *items = [NSMutableArray array];
    @try {
        Class workspaceClass = NSClassFromString(@"LSApplicationWorkspace");
        if (workspaceClass == nil) {
            BAEnsureAppListFrameworkLoaded();
            workspaceClass = NSClassFromString(@"LSApplicationWorkspace");
        }
        if (workspaceClass == nil) return items;
        id workspace = ((id (*)(id, SEL))objc_msgSend)((id)workspaceClass, @selector(defaultWorkspace));
        if (workspace == nil) return items;
        NSArray *proxies = nil;
        if ([workspace respondsToSelector:@selector(allInstalledApplications)]) {
            proxies = ((NSArray *(*)(id, SEL))objc_msgSend)(workspace, @selector(allInstalledApplications));
        } else if ([workspace respondsToSelector:@selector(allApplications)]) {
            proxies = ((NSArray *(*)(id, SEL))objc_msgSend)(workspace, @selector(allApplications));
        }
        if (![proxies isKindOfClass:[NSArray class]]) return items;

        for (id object in proxies) {
            @autoreleasepool {
                @try {
                    LSApplicationProxy *proxy = (LSApplicationProxy *)object;
                    NSString *bundleID = [proxy respondsToSelector:@selector(bundleIdentifier)] ? [proxy bundleIdentifier] : nil;
                    if (![bundleID isKindOfClass:[NSString class]]) continue;
                    NSString *applicationType = [proxy respondsToSelector:@selector(applicationType)] ? [proxy applicationType] : nil;
                    if (![applicationType isKindOfClass:[NSString class]]) applicationType = nil;
                    NSArray *tags = [proxy respondsToSelector:@selector(appTags)] ? [proxy appTags] : nil;
                    int hasHiddenTag = ([tags isKindOfClass:[NSArray class]] && [tags containsObject:@"hidden"]) ? 1 : 0;
                    if (!BAHijackShouldListApp(bundleID.UTF8String, applicationType.UTF8String, hasHiddenTag)) continue;

                    NSString *name = nil;
                    if ([proxy respondsToSelector:@selector(localizedName)]) {
                        id value = [proxy localizedName];
                        if ([value isKindOfClass:[NSString class]] && [(NSString *)value length] > 0) name = (NSString *)value;
                    }
                    if (name.length == 0) name = bundleID;

                    BuffyAskAppItem *item = [[BuffyAskAppItem alloc] init];
                    item.bundleID = bundleID;
                    item.name = name;
                    item.protectedBundle = BAHijackIsProtectedBundle(bundleID.UTF8String) ? YES : NO;
                    [items addObject:item];
                } @catch (NSException *exception) {
                    // Skip a proxy that throws and keep the rest of the list.
                }
            }
        }
    } @catch (NSException *exception) {
        // Return what was collected so far.
    }
    [items sortUsingComparator:^NSComparisonResult(BuffyAskAppItem *a, BuffyAskAppItem *b) {
        NSComparisonResult result = [a.name localizedCaseInsensitiveCompare:b.name];
        if (result != NSOrderedSame) return result;
        return [a.bundleID localizedCaseInsensitiveCompare:b.bundleID];
    }];
    return [items copy];
}

- (void)reloadAppRows {
    for (UIView *view in [_appListStack.arrangedSubviews copy]) {
        [_appListStack removeArrangedSubview:view];
        [view removeFromSuperview];
    }
    if (!_appsLoaded) {
        _appListStatusLabel.text = @"Loading installed apps...";
        return;
    }
    NSString *query = BATrimmed(_appSearchField.text ?: @"");
    NSMutableArray<BuffyAskAppItem *> *filtered = [NSMutableArray array];
    for (BuffyAskAppItem *item in _allApps) {
        if (query.length == 0
            || [item.name rangeOfString:query options:NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch].location != NSNotFound
            || [item.bundleID rangeOfString:query options:NSCaseInsensitiveSearch].location != NSNotFound) {
            [filtered addObject:item];
        }
    }
    _filteredApps = filtered;
    if (_allApps.count == 0) {
        _appListStatusLabel.text = @"No installed apps found.";
        return;
    }
    if (filtered.count == 0) {
        _appListStatusLabel.text = [NSString stringWithFormat:@"No apps match \"%@\".", query];
        return;
    }
    _appListStatusLabel.text = [NSString stringWithFormat:@"%lu apps installed. Use the switch next to an app to choose it.", (unsigned long)_allApps.count];
    for (BuffyAskAppItem *item in filtered) {
        UIView *row = [self rowForAppItem:item];
        if (row != nil) [_appListStack addArrangedSubview:row];
    }
}

- (UIView *)rowForAppItem:(BuffyAskAppItem *)item {
    UIView *row = [[UIView alloc] init];
    row.backgroundColor = [UIColor secondarySystemBackgroundColor];
    row.layer.cornerRadius = 10.0;
    row.layoutMargins = UIEdgeInsetsMake(8.0, 10.0, 8.0, 10.0);

    UIImage *icon = _appIconCache[item.bundleID];
    if (icon == nil) {
        icon = BAApplicationIcon(item.bundleID, item.name);
        if (icon != nil) _appIconCache[item.bundleID] = icon;
    }
    UIImageView *iconView = [[UIImageView alloc] initWithImage:icon];
    iconView.contentMode = UIViewContentModeScaleAspectFit;
    iconView.layer.cornerRadius = 7.0;
    iconView.layer.masksToBounds = YES;
    iconView.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [iconView.widthAnchor constraintEqualToConstant:32.0],
        [iconView.heightAnchor constraintEqualToConstant:32.0],
    ]];

    UILabel *nameLabel = [[UILabel alloc] init];
    nameLabel.text = item.name;
    nameLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    nameLabel.textColor = [UIColor labelColor];
    nameLabel.numberOfLines = 1;
    nameLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    [nameLabel setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];

    UILabel *idLabel = [[UILabel alloc] init];
    idLabel.text = item.bundleID;
    idLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleCaption2];
    idLabel.textColor = [UIColor secondaryLabelColor];
    idLabel.numberOfLines = 1;
    idLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;
    [idLabel setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];

    UIStackView *textStack = [[UIStackView alloc] initWithArrangedSubviews:@[ nameLabel, idLabel ]];
    textStack.axis = UILayoutConstraintAxisVertical;
    textStack.spacing = 2.0;
    textStack.alignment = UIStackViewAlignmentLeading;
    [textStack setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [textStack setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];

    UIView *trailing = nil;
    if (item.protectedBundle) {
        UILabel *protectedLabel = [[UILabel alloc] init];
        protectedLabel.text = @"Protected";
        protectedLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
        protectedLabel.textColor = [UIColor secondaryLabelColor];
        protectedLabel.textAlignment = NSTextAlignmentRight;
        [protectedLabel setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        [protectedLabel setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        item.toggle = nil;
        trailing = protectedLabel;
    } else {
        BuffyAskAppSwitch *toggle = [[BuffyAskAppSwitch alloc] init];
        toggle.bundleID = item.bundleID;
        toggle.on = [_hijackedIDs containsObject:item.bundleID];
        toggle.enabled = _hijackSwitch.isOn;
        toggle.alpha = _hijackSwitch.isOn ? 1.0 : 0.45;
        [toggle addTarget:self action:@selector(appSwitchChanged:) forControlEvents:UIControlEventValueChanged];
        [toggle setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        [toggle setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        item.toggle = toggle;
        trailing = toggle;
    }

    UIStackView *rowStack = [[UIStackView alloc] initWithArrangedSubviews:@[ iconView, textStack, trailing ]];
    rowStack.axis = UILayoutConstraintAxisHorizontal;
    rowStack.alignment = UIStackViewAlignmentCenter;
    rowStack.spacing = 10.0;
    rowStack.translatesAutoresizingMaskIntoConstraints = NO;
    [row addSubview:rowStack];
    [NSLayoutConstraint activateConstraints:@[
        [rowStack.topAnchor constraintEqualToAnchor:row.layoutMarginsGuide.topAnchor],
        [rowStack.bottomAnchor constraintEqualToAnchor:row.layoutMarginsGuide.bottomAnchor],
        [rowStack.leadingAnchor constraintEqualToAnchor:row.layoutMarginsGuide.leadingAnchor],
        [rowStack.trailingAnchor constraintEqualToAnchor:row.layoutMarginsGuide.trailingAnchor],
    ]];
    return row;
}

#pragma mark - Compose state

- (void)updateComposeSpinner {
    if (_composeBusy || _mediaLoading) {
        if (!_composeSpinner.isAnimating) [_composeSpinner startAnimating];
    } else {
        if (_composeSpinner.isAnimating) [_composeSpinner stopAnimating];
    }
}

- (void)updateMediaSummary {
    char buffer[64];
    if (BAMediaPickedSummary((int)_mediaItems.count, buffer, sizeof(buffer))) {
        _mediaLabel.text = [NSString stringWithUTF8String:buffer];
    }
    _mediaLabel.textColor = _mediaItems.count > 0 ? [UIColor labelColor] : [UIColor secondaryLabelColor];
}

- (void)refreshComposeControls {
    NSString *text = BATrimmed(_composeView.text ?: @"");
    _composePlaceholder.hidden = (_composeView.text.length > 0);
    BOOL wasEnabled = _sendButton.enabled;
    BOOL canSend = BAMediaCanSend(text.length > 0 ? 1 : 0,
                                  _mediaItems.count > 0 ? 1 : 0,
                                  _composeBusy ? 1 : 0,
                                  _mediaLoading ? 1 : 0) ? YES : NO;
    _sendButton.enabled = canSend;
    _pickButton.enabled = !_composeBusy && !_mediaLoading;
    _sendButton.alpha = _sendButton.enabled ? 1.0 : 0.5;
    _pickButton.alpha = _pickButton.enabled ? 1.0 : 0.5;
    [self updateComposeSpinner];
    // When typing turns Send on, bring the button above the keyboard and its
    // shortcuts bar so it is clearly visible and tappable.
    if (canSend && !wasEnabled && _composeView.isFirstResponder) {
        [self scrollSendButtonIntoViewAfterDelay];
    }
}

// Scrolls the page so the Send button sits fully inside the visible area above
// the keyboard and its shortcuts bar.
- (void)scrollSendButtonIntoView {
    if (!_sendButton || !_scrollView) return;
    [self.view layoutIfNeeded];
    CGRect rect = [_sendButton convertRect:_sendButton.bounds toView:_scrollView];
    rect = CGRectInset(rect, 0.0, -16.0);
    [_scrollView scrollRectToVisible:rect animated:YES];
}

- (void)scrollSendButtonIntoViewAfterDelay {
    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [weakSelf scrollSendButtonIntoView];
    });
}

- (void)setComposeBusy:(BOOL)busy {
    _composeBusy = busy;
    [self updateComposeSpinner];
    [self refreshComposeControls];
}

- (void)textViewDidChange:(UITextView *)textView {
    [self refreshComposeControls];
}

#pragma mark - Picked media list

- (void)reloadMediaRows {
    for (UIView *view in [_mediaListStack.arrangedSubviews copy]) {
        [_mediaListStack removeArrangedSubview:view];
        [view removeFromSuperview];
    }
    BOOL editable = !_composeBusy && !_mediaLoading;
    NSUInteger index = 0;
    for (BuffyAskMediaItem *item in _mediaItems) {
        UIView *row = [[UIView alloc] init];
        row.backgroundColor = [UIColor secondarySystemBackgroundColor];
        row.layer.cornerRadius = 10.0;
        row.layoutMargins = UIEdgeInsetsMake(6.0, 10.0, 6.0, 6.0);

        UILabel *label = [[UILabel alloc] init];
        label.text = item.uploadedURL.length > 0 ? [item.summary stringByAppendingString:@" (uploaded)"] : item.summary;
        label.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
        label.textColor = [UIColor labelColor];
        label.numberOfLines = 0;
        [label setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];

        UIButton *remove = [UIButton buttonWithType:UIButtonTypeSystem];
        remove.tag = (NSInteger)index;
        [remove setTitle:@"Remove" forState:UIControlStateNormal];
        remove.titleLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
        remove.tintColor = [UIColor systemRedColor];
        remove.enabled = editable;
        remove.alpha = editable ? 1.0 : 0.5;
        [remove addTarget:self action:@selector(removeMediaItemTapped:) forControlEvents:UIControlEventTouchUpInside];
        [remove setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        [remove setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

        UIStackView *rowStack = [[UIStackView alloc] initWithArrangedSubviews:@[ label, remove ]];
        rowStack.axis = UILayoutConstraintAxisHorizontal;
        rowStack.alignment = UIStackViewAlignmentCenter;
        rowStack.spacing = 8.0;
        rowStack.translatesAutoresizingMaskIntoConstraints = NO;
        [row addSubview:rowStack];
        [NSLayoutConstraint activateConstraints:@[
            [rowStack.topAnchor constraintEqualToAnchor:row.layoutMarginsGuide.topAnchor],
            [rowStack.bottomAnchor constraintEqualToAnchor:row.layoutMarginsGuide.bottomAnchor],
            [rowStack.leadingAnchor constraintEqualToAnchor:row.layoutMarginsGuide.leadingAnchor],
            [rowStack.trailingAnchor constraintEqualToAnchor:row.layoutMarginsGuide.trailingAnchor],
        ]];
        [_mediaListStack addArrangedSubview:row];
        index++;
    }
}

- (void)removeMediaItemTapped:(UIButton *)sender {
    [self.view endEditing:YES];
    if (_composeBusy || _mediaLoading) return;
    NSInteger index = sender.tag;
    if (index < 0 || (NSUInteger)index >= _mediaItems.count) return;
    BuffyAskMediaItem *item = _mediaItems[(NSUInteger)index];
    if (item.filePath.length > 0) [[NSFileManager defaultManager] removeItemAtPath:item.filePath error:NULL];
    [_mediaItems removeObjectAtIndex:(NSUInteger)index];
    [self reloadMediaRows];
    [self updateMediaSummary];
    [self refreshComposeControls];
    if (_mediaItems.count == 0) {
        [self setStatusLabel:_composeStatusLabel text:@"No media picked." error:NO];
    }
}

- (void)clearPickedMedia {
    for (BuffyAskMediaItem *item in _mediaItems) {
        if (item.filePath.length > 0) [[NSFileManager defaultManager] removeItemAtPath:item.filePath error:NULL];
    }
    [_mediaItems removeAllObjects];
    [_loadFailures removeAllObjects];
    [_uploadFailures removeAllObjects];
    _pendingLoads = 0;
    _mediaLoading = NO;
    [self reloadMediaRows];
    [self updateMediaSummary];
    [self refreshComposeControls];
}
