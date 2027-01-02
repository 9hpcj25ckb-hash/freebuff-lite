// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - part 2 of OPLockViewController.m, included by OPLockViewController.m.

#pragma mark - State text

- (NSString *)op_hintText {
    if (self.purpose == OPLockPurposeVerify) {
        return self.mode == OPLockModePattern ? @"Draw your current pattern to continue."
                                              : @"Enter your current passcode to continue.";
    }
    if (self.mode == OPLockModePattern) {
        return self.confirmStage ? @"Draw the same pattern again to confirm."
                                 : @"Connect at least 4 dots. Lift your finger when done.";
    }
    if (self.alphanumeric) {
        return self.confirmStage ? @"Enter the same passcode again to confirm."
                                 : @"Use at least 4 letters or numbers.";
    }
    return self.confirmStage ? @"Enter the same digits again to confirm."
                             : @"Use 4 to 8 digits. Tap the check mark when done.";
}

- (void)op_updateForStage {
    NSString *title = nil;
    if (self.purpose == OPLockPurposeSet) {
        if (self.mode == OPLockModePattern) title = self.confirmStage ? @"Confirm Pattern" : @"Draw a Pattern";
        else title = self.confirmStage ? @"Confirm Passcode" : @"Create a Passcode";
    } else if (self.purpose == OPLockPurposeVerify) {
        title = (self.mode == OPLockModePattern) ? @"Enter Current Pattern" : @"Enter Current Passcode";
    } else {
        title = (self.mode == OPLockModePattern) ? @"Enter Pattern" : @"Enter Passcode";
    }
    self.titleLabel.text = title;
    self.titleLabel.accessibilityLabel = title;

    BOOL showCheck = (self.purpose == OPLockPurposeSet);
    if (self.keypadButtons.count > 9) {
        UIButton *check = self.keypadButtons[9];
        check.hidden = !showCheck;
        check.enabled = showCheck && self.entered.length >= 4;
    }
    if (self.submitButton) {
        NSString *buttonTitle = @"Next";
        if (self.purpose == OPLockPurposeSet) buttonTitle = self.confirmStage ? @"Confirm" : @"Next";
        else if (self.purpose == OPLockPurposeVerify) buttonTitle = @"Verify";
        else buttonTitle = @"Unlock";
        [self.submitButton setTitle:buttonTitle forState:UIControlStateNormal];
    }
    [self op_updateDots];
    [self op_setMessage:[self op_hintText] error:NO];
}

- (void)op_setMessage:(NSString *)text error:(BOOL)isError {
    self.messageLabel.text = text ?: @"";
    self.messageLabel.textColor = isError ? [UIColor systemRedColor] : OPMutedTextColor();
}

- (void)op_setInputEnabled:(BOOL)enabled {
    for (UIButton *button in self.keypadButtons) {
        BOOL isCheck = (button.tag == 9);
        button.enabled = enabled && (!isCheck || self.purpose == OPLockPurposeSet);
        button.alpha = button.enabled ? 1.0 : 0.4;
    }
    self.patternView.inputEnabled = enabled;
    self.textField.enabled = enabled;
    self.submitButton.enabled = enabled && [self op_isTextEntryReady];
    self.submitButton.alpha = self.submitButton.enabled ? 1.0 : 0.4;
}

- (void)op_updateForBlockedState {
    NSTimeInterval remaining = [self.manager blockedRemainingSeconds];
    if (remaining > 0.0) {
        [self op_setInputEnabled:NO];
        [self op_showBlockedMessage:remaining];
        [self op_startTimer];
    } else {
        [self op_setInputEnabled:YES];
    }
}

- (void)op_showBlockedMessage:(NSTimeInterval)remaining {
    NSInteger seconds = (NSInteger)ceil(remaining);
    if (seconds < 1) seconds = 1;
    [self op_setMessage:[NSString stringWithFormat:@"Too many attempts. Try again in %ld s.", (long)seconds] error:YES];
}

- (void)op_startTimer {
    if (self.timer) return;
    __weak typeof(self) weakSelf = self;
    self.timer = [NSTimer scheduledTimerWithTimeInterval:0.5 repeats:YES block:^(NSTimer *timer) {
        (void)timer;
        OPLockViewController *strongSelf = weakSelf;
        if (!strongSelf) return;
        NSTimeInterval remaining = [strongSelf.manager blockedRemainingSeconds];
        if (remaining > 0.0) {
            [strongSelf op_showBlockedMessage:remaining];
            return;
        }
        [strongSelf.timer invalidate];
        strongSelf.timer = nil;
        if (strongSelf.purpose != OPLockPurposeSet || strongSelf.confirmStage) {
            [strongSelf op_setMessage:[strongSelf op_hintText] error:NO];
        }
        [strongSelf op_setInputEnabled:YES];
    }];
}

#pragma mark - Shake

- (void)op_shake {
    UINotificationFeedbackGenerator *feedback = [[UINotificationFeedbackGenerator alloc] init];
    [feedback notificationOccurred:UINotificationFeedbackTypeError];
    if (self.patternView) {
        [self.patternView shake];
        return;
    }
    CAKeyframeAnimation *animation = [CAKeyframeAnimation animationWithKeyPath:@"transform.translation.x"];
    animation.values = @[@0.0, @-18.0, @18.0, @-13.0, @13.0, @-7.0, @7.0, @0.0];
    animation.duration = 0.42;
    animation.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
    [self.contentView.layer addAnimation:animation forKey:@"OPLockShake"];
}

- (void)op_failedAttempt:(NSString *)baseMessage {
    [self op_shake];
    NSTimeInterval remaining = [self.manager blockedRemainingSeconds];
    if (remaining > 0.0) {
        [self op_setInputEnabled:NO];
        [self op_showBlockedMessage:remaining];
        [self op_startTimer];
        return;
    }
    NSInteger fails = [OPPrefs lockFailCount];
    NSInteger left = OP_LOCK_FREE_ATTEMPTS - fails;
    NSString *message = baseMessage;
    if (left == 1) message = [NSString stringWithFormat:@"%@ 1 more try before a wait.", baseMessage];
    else if (left > 1) message = [NSString stringWithFormat:@"%@ %ld tries before a wait.", baseMessage, (long)left];
    [self op_setMessage:message error:YES];
}
