#pragma mark - Blob controller

@interface BuffyBlobController : NSObject
+ (instancetype)shared;
- (void)start;
@end

@implementation BuffyBlobController {
    UIWindow *_window;
    UIView *_rootView;
    UIViewController *_rootViewController;
    UIControl *_backdrop;
    BuffyBlobPanelView *_panel;
    UILongPressGestureRecognizer *_longPress;
    UISwipeGestureRecognizer *_swipeUp;
    BuffyBlobConfig *_config;
    NSArray<BuffyBlobShortcut *> *_shortcuts;
    NSUserDefaults *_defaults;
    BOOL _started;
    BOOL _open;
    BOOL _sending;
    NSUInteger _stateGeneration;
    NSUInteger _statusGeneration;
    NSUInteger _sceneRetries;
    BOOL _dndBusy;
    BOOL _dndActive;
    BOOL _dndAvailable;
    BOOL _volumeBusy;
    BOOL _volumeAvailable;
    BOOL _volumeMuted;
    float _currentVolume;
    float _volumeBeforeMute;
    float _brightnessBeforeDim;
}

+ (instancetype)shared {
    static BuffyBlobController *shared;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[BuffyBlobController alloc] init];
    });
    return shared;
}

- (void)persistFloat:(float)value forKey:(NSString *)key {
    if (!_defaults) return;
    [_defaults setFloat:value forKey:key];
    [_defaults synchronize];
}

#pragma mark Start and window

- (void)start {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self start];
        });
        return;
    }
    if (_started) return;
    _started = YES;
    @try {
        _defaults = [[NSUserDefaults alloc] initWithSuiteName:kDefaultsSuite];
        _brightnessBeforeDim = [_defaults floatForKey:@"brightnessBeforeDim"];
        _volumeBeforeMute = [_defaults floatForKey:@"volumeBeforeMute"];
    } @catch (NSException *exception) {
        _defaults = nil;
    }
    _config = [BuffyBlobConfig loadFromDisk];
    BuffyBlobChatService *chat = [BuffyBlobChatService shared];
    [chat updateServer:_config.ntfyServer sendTopic:_config.sendTopic replyTopic:_config.replyTopic sendTitle:_config.sendTitle];
    __weak typeof(self) weakSelf = self;
    chat.onReplyUpdated = ^(NSString *text, BOOL isNew) {
        BuffyBlobController *strongSelf = weakSelf;
        if (!strongSelf) return;
        [strongSelf->_panel setReplyText:text];
        if (isNew && strongSelf->_open) {
            [strongSelf flashStatus:@"Reply received" seconds:2.0];
        }
    };
    chat.onWaitingChanged = ^(BOOL waiting, BOOL receivedReply, BOOL timedOut) {
        BuffyBlobController *strongSelf = weakSelf;
        if (!strongSelf || !strongSelf->_open) return;
        if (timedOut) {
            [strongSelf flashStatus:@"No reply yet" seconds:3.0];
        }
    };
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(sceneDidActivate:)
                                                 name:UISceneDidActivateNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(orientationDidChange:)
                                                 name:UIDeviceOrientationDidChangeNotification
                                               object:nil];
    BBLog("started, config %{public}@", kConfigPath);
    [self ensureWindow];
}

- (UIWindowScene *)bestScene {
    UIWindowScene *inactive = nil;
    UIWindowScene *any = nil;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:[UIWindowScene class]]) continue;
        UIWindowScene *windowScene = (UIWindowScene *)scene;
        if (windowScene.activationState == UISceneActivationStateForegroundActive) return windowScene;
        if (windowScene.activationState == UISceneActivationStateForegroundInactive && !inactive) inactive = windowScene;
        if (!any) any = windowScene;
    }
    return inactive ?: any;
}

- (CGRect)sceneBounds {
    if (_window.windowScene) {
        CGRect bounds = _window.windowScene.coordinateSpace.bounds;
        if (bounds.size.width > 0.0 && bounds.size.height > 0.0) return bounds;
    }
    return UIScreen.mainScreen.bounds;
}

- (void)ensureWindow {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self ensureWindow];
        });
        return;
    }
    if (_window) return;
    if (!_config) _config = [BuffyBlobConfig loadFromDisk];
    UIWindowScene *scene = [self bestScene];
    if (!scene) {
        if (_sceneRetries < 40) {
            _sceneRetries += 1;
            __weak typeof(self) weakSelf = self;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                [weakSelf ensureWindow];
            });
        }
        return;
    }
    UIWindow *window = nil;
    @try {
        window = [[UIWindow alloc] initWithWindowScene:scene];
        window.windowLevel = UIWindowLevelAlert + _config.windowLevelExtra;
        window.backgroundColor = [UIColor clearColor];
        window.opaque = NO;
        UIViewController *root = [[UIViewController alloc] init];
        root.view.backgroundColor = [UIColor clearColor];
        window.rootViewController = root;
        _window = window;
        _rootView = root.view;
        _rootViewController = root;
        [self buildOverlayViews];
        [self applyHotZoneFrame];
        // Visible but not key: it only catches touches in the hot zone.
        window.hidden = NO;
        BBLog("hot-zone window ready, level %.0f", (double)window.windowLevel);
    } @catch (NSException *exception) {
        BBLog("window creation failed: %{public}@", exception.reason ?: @"unknown");
        window.hidden = YES;
        _window = nil;
        _rootView = nil;
        _rootViewController = nil;
    }
}

- (void)applyHotZoneFrame {
    if (!_window || !_config) return;
    CGRect screen = [self sceneBounds];
    CGFloat width = MIN(MAX(_config.hotZoneWidth, 44.0), screen.size.width);
    CGFloat height = MIN(MAX(_config.hotZoneHeight, 16.0), screen.size.height);
    CGFloat x = screen.origin.x + (screen.size.width - width) / 2.0 + _config.hotZoneCenterXOffset;
    CGFloat y = screen.origin.y + _config.hotZoneTop;
    x = MAX(screen.origin.x, MIN(x, CGRectGetMaxX(screen) - width));
    y = MAX(screen.origin.y, MIN(y, CGRectGetMaxY(screen) - height));
    _window.frame = CGRectMake(x, y, width, height);
    BBLog("hot zone origin %.0f,%.0f size %.0fx%.0f (screen %.0fx%.0f)",
          x, y, width, height, screen.size.width, screen.size.height);
}

- (void)buildOverlayViews {
    _backdrop = [[UIControl alloc] initWithFrame:CGRectZero];
    _backdrop.backgroundColor = [UIColor clearColor];
    _backdrop.hidden = YES;
    [_backdrop addTarget:self action:@selector(handleBackdropTap) forControlEvents:UIControlEventTouchUpInside];
    [_rootView addSubview:_backdrop];

    _panel = [[BuffyBlobPanelView alloc] initWithFrame:CGRectZero];
    _panel.hidden = YES;
    [_rootView addSubview:_panel];

    __weak typeof(self) weakSelf = self;
    _panel.onSend = ^(NSString *text) {
        [weakSelf handleSendText:text];
    };
    _panel.onAppTap = ^(BuffyBlobShortcut *shortcut) {
        [weakSelf handleAppTap:shortcut];
    };
    _panel.onBrightnessTap = ^{
        [weakSelf handleBrightnessTap];
    };
    _panel.onDNDTap = ^{
        [weakSelf handleDNDTap];
    };
    _panel.onVolumeTap = ^{
        [weakSelf handleVolumeTap];
    };
    _panel.onTalkTap = ^{
        [weakSelf handleTalkTap];
    };

    _longPress = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(handleLongPress:)];
    _longPress.minimumPressDuration = 0.5;
    _longPress.allowableMovement = 14.0;
    _longPress.numberOfTouchesRequired = 1;
    _longPress.cancelsTouchesInView = YES;
    [_rootView addGestureRecognizer:_longPress];

    _swipeUp = [[UISwipeGestureRecognizer alloc] initWithTarget:self action:@selector(handleSwipeUp:)];
    _swipeUp.direction = UISwipeGestureRecognizerDirectionUp;
    _swipeUp.enabled = NO;
    [_rootView addGestureRecognizer:_swipeUp];
}

- (void)sceneDidActivate:(NSNotification *)notification {
    dispatch_async(dispatch_get_main_queue(), ^{
        [self ensureWindow];
        if (self->_window && !self->_open) {
            [self applyHotZoneFrame];
        }
    });
}

- (void)orientationDidChange:(NSNotification *)notification {
    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        BuffyBlobController *strongSelf = weakSelf;
        if (!strongSelf || !strongSelf->_window) return;
        if (strongSelf->_open) {
            strongSelf->_window.frame = [strongSelf sceneBounds];
            strongSelf->_rootView.frame = strongSelf->_window.bounds;
            strongSelf->_backdrop.frame = strongSelf->_rootView.bounds;
            [strongSelf layoutPanel];
        } else {
            [strongSelf applyHotZoneFrame];
        }
    });
}

#pragma mark Gestures

- (void)handleLongPress:(UILongPressGestureRecognizer *)gesture {
    if (gesture.state == UIGestureRecognizerStateBegan && !_open) {
        [self openBlob];
    }
}

- (void)handleSwipeUp:(UISwipeGestureRecognizer *)gesture {
    if (_open) {
        [self closeBlob];
    }
}

- (void)handleBackdropTap {
    if (_open) {
        [self closeBlob];
    }
}

#pragma mark Open and close

- (void)layoutPanel {
    if (!_panel || !_rootView) return;
    CGRect bounds = _rootView.bounds;
    CGSize size = [_panel preferredSizeForScreenWidth:bounds.size.width];
    _panel.bounds = CGRectMake(0.0, 0.0, size.width, size.height);
    _panel.center = CGPointMake(CGRectGetMidX(bounds), kBuffyBlobTopGap + size.height / 2.0);
}

- (void)layoutPanelIfSizeChanged {
    if (!_open || !_panel) return;
    CGSize size = [_panel preferredSizeForScreenWidth:_rootView.bounds.size.width];
    if (fabs(size.width - CGRectGetWidth(_panel.bounds)) > 0.5 || fabs(size.height - CGRectGetHeight(_panel.bounds)) > 0.5) {
        [self layoutPanel];
    }
}

- (void)applyShortcutsToPanel {
    NSArray<BuffyBlobShortcut *> *shortcuts = [[BuffyBlobApps shared] shortcutsForEntries:_config.appEntries];
    _shortcuts = shortcuts;
    [_panel setShortcuts:shortcuts];
}

- (void)openBlob {
    if (_open || !_window || !_panel) return;
    _open = YES;
    _stateGeneration += 1;
    _sending = NO;
    _config = [BuffyBlobConfig loadFromDisk];
    BuffyBlobChatService *chat = [BuffyBlobChatService shared];
    [chat updateServer:_config.ntfyServer sendTopic:_config.sendTopic replyTopic:_config.replyTopic sendTitle:_config.sendTitle];

    _longPress.enabled = NO;
    _window.frame = [self sceneBounds];
    _rootView.frame = _window.bounds;
    _backdrop.hidden = NO;
    _backdrop.frame = _rootView.bounds;

    [_panel setShowsInlineChat:[_config.chatInputStyle isEqualToString:@"inline"]];
    [self applyShortcutsToPanel];
    NSString *cachedReply = [chat cachedReplyText];
    [_panel setReplyText:(cachedReply.length > 0 ? cachedReply : nil)];
    _panel.hidden = NO;
    [self layoutPanel];
    CGFloat panelHeight = CGRectGetHeight(_panel.bounds);
    _panel.alpha = 0.0;
    _panel.transform = CGAffineTransformConcat(CGAffineTransformMakeTranslation(0.0, -(1.0 - 0.18) * panelHeight / 2.0), CGAffineTransformMakeScale(0.18, 0.18));
    if (!_window.isKeyWindow) {
        [_window makeKeyAndVisible];
    }
    _swipeUp.enabled = YES;

    __weak typeof(self) weakSelf = self;
    [UIView animateWithDuration:0.14 delay:0.0 options:(UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionAllowUserInteraction) animations:^{
        BuffyBlobController *strongSelf = weakSelf;
        if (strongSelf) strongSelf->_panel.alpha = 1.0;
    } completion:nil];
    [UIView animateWithDuration:0.42 delay:0.0 usingSpringWithDamping:0.74 initialSpringVelocity:0.5 options:(UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState) animations:^{
        BuffyBlobController *strongSelf = weakSelf;
        if (strongSelf) strongSelf->_panel.transform = CGAffineTransformIdentity;
    } completion:nil];

    [_panel setChatInputEnabled:YES];
    _dndBusy = NO;
    _dndActive = NO;
    _dndAvailable = YES;
    [_panel setDNDActive:NO available:YES];
    _volumeBusy = NO;
    _volumeAvailable = YES;
    _volumeMuted = NO;
    [_panel setVolumeMuted:NO available:YES];
    [self updateBrightnessControls];

    _statusGeneration += 1;
    [_panel setStatusText:[self steadyStatusText]];

    // Non-blocking refresh of reply, DND state, volume and app names.
    [chat refreshLatestReply];
    if ([chat isAwaitingReply]) {
        [chat beginWaitingForReply];
    }
    [self refreshDNDState];
    [[BuffyBlobAudio shared] queryVolumeWithCompletion:^(float volume, BOOL available) {
        BuffyBlobController *strongSelf = weakSelf;
        if (!strongSelf || !strongSelf->_open || strongSelf->_volumeBusy) return;
        strongSelf->_volumeAvailable = available;
        strongSelf->_currentVolume = volume;
        strongSelf->_volumeMuted = available ? (volume <= 0.001f) : NO;
        [strongSelf->_panel setVolumeMuted:strongSelf->_volumeMuted available:available];
    }];
    [[BuffyBlobApps shared] refreshCatalogIfNeededWithCompletion:^{
        BuffyBlobController *strongSelf = weakSelf;
        if (!strongSelf || !strongSelf->_open) return;
        [strongSelf applyShortcutsToPanel];
        [strongSelf layoutPanelIfSizeChanged];
    }];
    BBLog("blob opened");
}

- (void)closeBlob {
    if (!_open) return;
    _open = NO;
    _stateGeneration += 1;
    [_panel dismissKeyboard];
    [[BuffyBlobChatService shared] stopWaiting];
    _swipeUp.enabled = NO;
    _longPress.enabled = NO;
    CGFloat panelHeight = CGRectGetHeight(_panel.bounds);
    CGAffineTransform outTransform = CGAffineTransformConcat(CGAffineTransformMakeTranslation(0.0, -(1.0 - 0.86) * panelHeight / 2.0 - 6.0), CGAffineTransformMakeScale(0.86, 0.86));
    NSUInteger generation = _stateGeneration;
    __weak typeof(self) weakSelf = self;
    [UIView animateWithDuration:0.18 delay:0.0 options:UIViewAnimationOptionCurveEaseIn animations:^{
        BuffyBlobController *strongSelf = weakSelf;
        if (!strongSelf) return;
        strongSelf->_panel.transform = outTransform;
        strongSelf->_panel.alpha = 0.0;
    } completion:^(BOOL finished) {
        BuffyBlobController *strongSelf = weakSelf;
        if (!strongSelf || strongSelf->_stateGeneration != generation) return;
        [strongSelf finishClose];
    }];
    BBLog("blob closing");
}

- (void)finishClose {
    _panel.hidden = YES;
    _panel.transform = CGAffineTransformIdentity;
    _panel.alpha = 1.0;
    _backdrop.hidden = YES;
    _backdrop.frame = CGRectZero;
    if (!_window) {
        _longPress.enabled = YES;
        return;
    }
    // Hide the key window so SpringBoard's own window gets key status again,
    // then show the small hot-zone window again without making it key.
    _window.hidden = YES;
    [self applyHotZoneFrame];
    NSUInteger generation = _stateGeneration;
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        BuffyBlobController *strongSelf = weakSelf;
        if (!strongSelf || strongSelf->_open || !strongSelf->_window) return;
        if (strongSelf->_stateGeneration != generation) return;
        strongSelf->_window.hidden = NO;
        strongSelf->_longPress.enabled = YES;
    });
}

#pragma mark Status line

- (NSString *)steadyStatusText {
    return [[BuffyBlobChatService shared] isAwaitingReply] ? @"Waiting for Buffy..." : @"";
}

- (void)flashStatus:(NSString *)text seconds:(NSTimeInterval)seconds {
    if (!_panel) return;
    _statusGeneration += 1;
    NSUInteger generation = _statusGeneration;
    [_panel setStatusText:(text ?: @"")];
    if (seconds <= 0.0) return;
    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(seconds * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        BuffyBlobController *strongSelf = weakSelf;
        if (!strongSelf || strongSelf->_statusGeneration != generation) return;
        [strongSelf->_panel setStatusText:[strongSelf steadyStatusText]];
    });
}

#pragma mark Chat

- (void)handleSendText:(NSString *)rawText {
    if (_sending) return;
    NSString *text = BBTrimmedString(rawText);
    if (text.length == 0) return;
    _sending = YES;
    [_panel setChatInputEnabled:NO];
    [self flashStatus:@"Sending..." seconds:0.0];
    __weak typeof(self) weakSelf = self;
    [[BuffyBlobChatService shared] sendMessage:text completion:^(BOOL ok, NSInteger httpStatus) {
        BuffyBlobController *strongSelf = weakSelf;
        if (!strongSelf) return;
        strongSelf->_sending = NO;
        [strongSelf->_panel setChatInputEnabled:YES];
        if (!strongSelf->_open) return;
        if (ok) {
            [strongSelf->_panel clearChatInput];
            [strongSelf flashStatus:@"Sent ✓" seconds:2.0];
        } else {
            NSString *message = httpStatus > 0 ? [NSString stringWithFormat:@"Send failed (HTTP %ld)", (long)httpStatus] : @"Send failed";
            [strongSelf flashStatus:message seconds:3.0];
        }
    }];
}

- (void)handleTalkTap {
    if (!_rootViewController || _rootViewController.presentedViewController != nil) return;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Talk to Buffy" message:nil preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *textField) {
        textField.placeholder = @"Message Buffy...";
        textField.returnKeyType = UIReturnKeySend;
        textField.autocapitalizationType = UITextAutocapitalizationTypeSentences;
    }];
    __weak typeof(self) weakSelf = self;
    __weak UIAlertController *weakAlert = alert;
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Send" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        UITextField *field = weakAlert.textFields.firstObject;
        NSString *text = BBTrimmedString(field.text);
        if (text.length > 0) {
            [weakSelf handleSendText:text];
        }
    }]];
    [_rootViewController presentViewController:alert animated:YES completion:nil];
}

#pragma mark App shortcuts

- (void)handleAppTap:(BuffyBlobShortcut *)shortcut {
    if (!shortcut) return;
    if (shortcut.bundleID.length == 0) {
        [self flashStatus:[NSString stringWithFormat:@"App not found: %@", shortcut.title ?: @"?"] seconds:2.5];
        return;
    }
    NSString *bundleID = [shortcut.bundleID copy];
    [self closeBlob];
    [[BuffyBlobApps shared] openBundleID:bundleID completion:^(BOOL ok) {
        if (!ok) BBLog("could not open app %{public}@", bundleID);
    }];
}

#pragma mark Brightness

- (void)updateBrightnessControls {
    CGFloat level = _config ? _config.brightnessLevel : 0.25;
    CGFloat brightness = UIScreen.mainScreen.brightness;
    BOOL dimmed = fabs(brightness - level) < 0.02;
    NSInteger percent = (NSInteger)lround(level * 100.0);
    NSString *title = dimmed ? @"Restore" : [NSString stringWithFormat:@"Dim %ld%%", (long)percent];
    [_panel setBrightnessActive:dimmed title:title];
}

- (void)handleBrightnessTap {
    UIScreen *screen = UIScreen.mainScreen;
    CGFloat level = _config ? _config.brightnessLevel : 0.25;
    CGFloat brightness = screen.brightness;
    NSInteger percent = (NSInteger)lround(level * 100.0);
    if (fabs(brightness - level) < 0.02) {
        CGFloat restore = _brightnessBeforeDim > 0.05f ? _brightnessBeforeDim : 0.5f;
        if (fabs(restore - level) < 0.02) restore = 0.5f;
        screen.brightness = restore;
        [self updateBrightnessControls];
        [self flashStatus:@"Brightness restored" seconds:2.0];
    } else {
        _brightnessBeforeDim = (float)brightness;
        [self persistFloat:_brightnessBeforeDim forKey:@"brightnessBeforeDim"];
        screen.brightness = level;
        [self updateBrightnessControls];
        [self flashStatus:[NSString stringWithFormat:@"Brightness %ld%%", (long)percent] seconds:2.0];
    }
}

#pragma mark Do Not Disturb

- (void)refreshDNDState {
    __weak typeof(self) weakSelf = self;
    [[BuffyBlobDND shared] queryActiveWithCompletion:^(BOOL active, BOOL available) {
        BuffyBlobController *strongSelf = weakSelf;
        if (!strongSelf || strongSelf->_dndBusy) return;
        strongSelf->_dndActive = active;
        strongSelf->_dndAvailable = available;
        [strongSelf->_panel setDNDActive:active available:available];
    }];
}

- (void)handleDNDTap {
    if (_dndBusy) return;
    if (!_dndAvailable) {
        [self flashStatus:@"DND not available" seconds:2.0];
        return;
    }
    BOOL target = !_dndActive;
    _dndBusy = YES;
    __weak typeof(self) weakSelf = self;
    [[BuffyBlobDND shared] setActive:target completion:^(BOOL ok, BOOL available) {
        BuffyBlobController *strongSelf = weakSelf;
        if (!strongSelf) return;
        strongSelf->_dndBusy = NO;
        strongSelf->_dndAvailable = available;
        if (ok) {
            strongSelf->_dndActive = target;
            [strongSelf->_panel setDNDActive:target available:available];
            [strongSelf flashStatus:(target ? @"Do Not Disturb on" : @"Do Not Disturb off") seconds:2.0];
            // Confirm the real state shortly after the change.
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                BuffyBlobController *innerSelf = weakSelf;
                if (innerSelf && !innerSelf->_dndBusy) [innerSelf refreshDNDState];
            });
        } else {
            [strongSelf flashStatus:(available ? @"DND change failed" : @"DND not available") seconds:2.5];
        }
    }];
}

#pragma mark Volume

- (void)handleVolumeTap {
    if (_volumeBusy) return;
    if (!_volumeAvailable) {
        [self flashStatus:@"Volume not available" seconds:2.0];
        return;
    }
    BOOL mute = !_volumeMuted;
    float target;
    if (mute) {
        _volumeBeforeMute = _currentVolume;
        if (_volumeBeforeMute > 0.01f) {
            [self persistFloat:_volumeBeforeMute forKey:@"volumeBeforeMute"];
        }
        target = 0.0f;
    } else {
        target = _volumeBeforeMute > 0.01f ? _volumeBeforeMute : 0.5f;
    }
    _volumeBusy = YES;
    __weak typeof(self) weakSelf = self;
    [[BuffyBlobAudio shared] setVolume:target completion:^(BOOL ok, float applied) {
        BuffyBlobController *strongSelf = weakSelf;
        if (!strongSelf) return;
        strongSelf->_volumeBusy = NO;
        if (!ok) {
            [strongSelf flashStatus:@"Volume change failed" seconds:2.5];
            return;
        }
        strongSelf->_currentVolume = applied;
        strongSelf->_volumeMuted = (applied <= 0.001f);
        strongSelf->_volumeAvailable = YES;
        [strongSelf->_panel setVolumeMuted:strongSelf->_volumeMuted available:YES];
        [strongSelf flashStatus:(mute ? @"Muted" : @"Volume restored") seconds:2.0];
    }];
}

@end

#pragma mark - Tweak entry point

%ctor {
    @autoreleasepool {
        dispatch_async(dispatch_get_main_queue(), ^{
            BBLog("loaded");
            [[BuffyBlobController shared] start];
        });
    }
}
