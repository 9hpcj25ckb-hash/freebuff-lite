// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - preference bundle part 4: search, saved actions and opening
// the Orbis Photos app for Keychain lock setup.

#pragma mark - Search

- (void)op_searchChanged:(UITextField *)sender {
    [self op_applyFilter];
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    [textField resignFirstResponder];
    return YES;
}

- (BOOL)textFieldShouldClear:(UITextField *)textField {
    (void)textField;
    dispatch_async(dispatch_get_main_queue(), ^{ [self op_applyFilter]; });
    return YES;
}

- (void)op_applyFilter {
    NSString *trimmed = [_searchField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    NSString *query = trimmed.lowercaseString ?: @"";
    for (NSDictionary *section in _searchSections) {
        NSArray<NSDictionary *> *rows = section[@"rows"];
        NSInteger visible = 0;
        for (NSDictionary *row in rows) {
            UIView *view = row[@"view"];
            NSString *text = row[@"text"];
            BOOL match = (query.length == 0) || ([text rangeOfString:query].location != NSNotFound);
            view.hidden = !match;
            if (match) visible++;
        }
        UIView *sectionView = section[@"view"];
        sectionView.hidden = (query.length > 0 && visible == 0);
    }
}

#pragma mark - Actions

- (void)op_setSavedStatusForOverride:(BOOL)overrideToggle {
    if (overrideToggle) {
        _statusLabel.text = @"Saved. No respring needed for this toggle. After the first install or update, respring once so SpringBoard loads the Photos override tweak.";
    } else {
        _statusLabel.text = @"Saved. No respring needed.";
    }
}

- (void)op_rebuildKeepingSearch {
    NSString *query = [_searchField.text copy];
    [self op_buildInterface];
    _searchField.text = query;
    [self op_applyFilter];
}

- (void)op_switchChanged:(OPOrbisSwitch *)sender {
    NSString *key = sender.prefKey ?: @"";
    BOOL on = sender.isOn;
    if ([key isEqualToString:OPKeySidebarHidden]) {
        [OPPrefs setSidebarHidden:on];
        [self op_setSavedStatusForOverride:NO];
    } else if ([key isEqualToString:OPKeyPhotoOverrideEnabled]) {
        [OPPrefs setPhotoOverrideEnabled:on];
        [self op_setSavedStatusForOverride:YES];
    } else if ([key isEqualToString:OPKeyLockPassAlnum]) {
        if ([OPPrefs lockEnabled]) {
            [self op_rebuildKeepingSearch];
            return;
        }
        [OPPrefs setLockPassAlnum:on];
        [self op_rebuildKeepingSearch];
        [self op_setSavedStatusForOverride:NO];
    }
    os_log(OPOrbisPrefsLog(), "saved switch %{public}s = %{public}d", key.UTF8String, on ? 1 : 0);
}

- (void)op_segmentChanged:(OPOrbisSegmented *)sender {
    NSString *key = sender.prefKey ?: @"";
    NSInteger index = sender.selectedSegmentIndex;
    if ([key isEqualToString:OPKeyLockMode]) {
        if ([OPPrefs lockEnabled]) {
            [self op_rebuildKeepingSearch];
            return;
        }
        [OPPrefs setLockMode:(index == 1 ? 2 : 1)];
        [self op_rebuildKeepingSearch];
        [self op_setSavedStatusForOverride:NO];
    } else if ([key isEqualToString:OPKeyLockPassLength]) {
        if (![OPPrefs lockEnabled]) [OPPrefs setLockPassLength:4 + MAX(0, MIN(4, index))];
        [self op_setSavedStatusForOverride:NO];
    } else if ([key isEqualToString:OPKeyLockPatternGrid]) {
        if (![OPPrefs lockEnabled]) [OPPrefs setLockPatternGrid:(index == 1 ? 4 : 3)];
        [self op_setSavedStatusForOverride:NO];
    } else if ([key isEqualToString:OPKeyLockGraceSeconds]) {
        NSArray<NSNumber *> *values = @[@15, @30, @60, @300];
        if (index >= 0 && index < (NSInteger)values.count) {
            [OPPrefs setLockGraceSeconds:values[(NSUInteger)index].integerValue];
        }
        [self op_setSavedStatusForOverride:NO];
    } else if ([key isEqualToString:OPKeyThumbQuality]) {
        [OPPrefs setThumbQuality:OPThumbQualityClamped((int)index)];
        [self op_setSavedStatusForOverride:NO];
    } else if ([key isEqualToString:OPKeyShareMaxDimension]) {
        NSArray<NSNumber *> *values = @[@0, @1024, @2048, @4096];
        if (index >= 0 && index < (NSInteger)values.count) {
            [OPPrefs setShareMaxDimension:values[(NSUInteger)index].integerValue];
        }
        [self op_setSavedStatusForOverride:NO];
    }
    os_log(OPOrbisPrefsLog(), "saved segment %{public}s = %{public}ld", key.UTF8String, (long)index);
}

- (void)op_sliderChanged:(OPOrbisSlider *)sender {
    NSString *key = sender.prefKey ?: @"";
    if ([key isEqualToString:OPKeyGridColumns]) {
        NSInteger position = MAX(0, MIN(9, (NSInteger)llround(sender.value)));
        sender.value = (float)position;
        NSInteger columns = (position == 0) ? 0 : (position + 1);
        [OPPrefs setGridColumns:columns];
        sender.opValueLabel.text = (columns <= 0) ? @"Auto (4 / 6)"
                                                  : [NSString stringWithFormat:@"%ld columns", (long)columns];
        [self op_setSavedStatusForOverride:NO];
    } else if ([key isEqualToString:OPKeyCacheMB]) {
        NSInteger megabytes = (NSInteger)llround(sender.value / 8.0) * 8;
        megabytes = OPCacheMBClamped((int)megabytes);
        sender.value = (float)megabytes;
        [OPPrefs setCacheMB:megabytes];
        sender.opValueLabel.text = [NSString stringWithFormat:@"%ld MB", (long)megabytes];
        [self op_setSavedStatusForOverride:NO];
    }
    os_log(OPOrbisPrefsLog(), "saved slider %{public}s = %{public}.1f", key.UTF8String, sender.value);
}

- (void)op_buttonTapped:(UIButton *)sender {
    if (sender.tag == 2) {
        [self op_openOrbisURLString:@"orbisphotos://lock"];
    } else {
        [self op_openOrbisURLString:@"orbisphotos://settings"];
    }
}

- (void)op_openOrbisURLString:(NSString *)urlString {
    NSURL *url = [NSURL URLWithString:urlString];
    UIApplication *application = [UIApplication sharedApplication];
    os_log(OPOrbisPrefsLog(), "opening %{public}s", urlString.UTF8String);
    if (url && [application canOpenURL:url]) {
        __weak typeof(self) weakSelf = self;
        [application openURL:url options:@{} completionHandler:^(BOOL success) {
            if (!success) {
                dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf op_openOrbisInWorkspace]; });
            }
        }];
        return;
    }
    [self op_openOrbisInWorkspace];
}

- (void)op_openOrbisInWorkspace {
    OPEnsureAppListFrameworkLoaded();
    Class workspaceClass = NSClassFromString(@"LSApplicationWorkspace");
    SEL defaultSel = NSSelectorFromString(@"defaultWorkspace");
    SEL openSel = NSSelectorFromString(@"openApplicationWithBundleID:");
    id workspace = (workspaceClass && [workspaceClass respondsToSelector:defaultSel])
        ? ((id (*)(id, SEL))objc_msgSend)(workspaceClass, defaultSel)
        : nil;
    if (workspace && [workspace respondsToSelector:openSel]) {
        ((void (*)(id, SEL, id))objc_msgSend)(workspace, openSel, @"com.nirab.orbisphotos");
        return;
    }
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Orbis Photos Is Not Installed"
                                                                   message:@"Install Orbis Photos to open the app and change the Hidden album lock."
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

@end
