// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - part 3 of OPLockViewController.m, included by OPLockViewController.m.

#pragma mark - Entry actions

- (void)op_clearEntry {
    [self.entered setString:@""];
    self.textField.text = @"";
    [self.patternView resetPattern];
    [self op_updateDots];
    if (self.purpose == OPLockPurposeSet && self.keypadButtons.count > 9) {
        self.keypadButtons[9].enabled = NO;
    }
    if (self.submitButton) [self op_textChanged];
}

- (void)op_digitTapped:(UIButton *)sender {
    if (sender.tag < 0 || sender.tag > 9) return;
    if (self.entered.length >= 8) return;
    NSString *digit = [NSString stringWithFormat:@"%ld", (long)sender.tag];
    [self.entered appendString:digit];
    [self op_updateDots];
    if (self.purpose == OPLockPurposeSet) {
        if (self.keypadButtons.count > 9) self.keypadButtons[9].enabled = (self.entered.length >= 4);
        return;
    }
    NSInteger expected = MAX(4, MIN(8, self.expectedLength));
    if (self.entered.length == (NSUInteger)expected) {
        [self op_submitSecret:[self.entered copy]];
    }
}

- (void)op_deleteTapped {
    if (self.entered.length == 0) return;
    [self.entered deleteCharactersInRange:NSMakeRange(self.entered.length - 1, 1)];
    [self op_updateDots];
    if (self.purpose == OPLockPurposeSet && self.keypadButtons.count > 9) {
        self.keypadButtons[9].enabled = (self.entered.length >= 4);
    }
}

- (void)op_nextTapped {
    if ([self.manager blockedRemainingSeconds] > 0.0) return;
    if (self.alphanumeric || self.textField) {
        [self op_alnumSubmit];
        return;
    }
    if (self.purpose == OPLockPurposeSet) {
        [self op_advanceSetWithDigits:[self.entered copy]];
    } else {
        [self op_submitSecret:[self.entered copy]];
    }
}

- (void)op_advanceSetWithDigits:(NSString *)secret {
    if (!OPLockIsPasscodeValid(secret.UTF8String, secret.length, 0)) {
        [self op_failedAttempt:@"Use 4 to 8 digits."];
        return;
    }
    if (!self.confirmStage) {
        self.firstEntry = secret;
        self.confirmStage = YES;
        [self op_clearEntry];
        [self op_updateForStage];
        return;
    }
    if (![secret isEqualToString:self.firstEntry]) {
        self.confirmStage = NO;
        self.firstEntry = @"";
        [self op_clearEntry];
        [self op_updateForStage];
        [self op_failedAttempt:@"Passcodes do not match. Start again."];
        return;
    }
    [self op_submitSecret:secret];
}

- (void)op_patternEntered:(NSString *)pattern {
    if ([self.manager blockedRemainingSeconds] > 0.0) {
        [self.patternView resetPattern];
        return;
    }
    if (!OPLockIsPatternValid(pattern.UTF8String)) {
        [self op_failedAttempt:@"Connect at least 4 dots."];
        [self.patternView resetPattern];
        return;
    }
    if (self.purpose == OPLockPurposeSet) {
        if (!self.confirmStage) {
            self.firstEntry = pattern;
            self.confirmStage = YES;
            [self.patternView resetPattern];
            [self op_updateForStage];
            return;
        }
        if (![pattern isEqualToString:self.firstEntry]) {
            self.confirmStage = NO;
            self.firstEntry = @"";
            [self.patternView resetPattern];
            [self op_updateForStage];
            [self op_failedAttempt:@"Patterns do not match. Start again."];
            return;
        }
        [self op_submitSecret:pattern];
        return;
    }
    [self op_submitSecret:pattern];
}

- (void)op_textChanged {
    if (!self.submitButton) return;
    self.submitButton.enabled = ([self.manager blockedRemainingSeconds] <= 0.0) && [self op_isTextEntryReady];
    self.submitButton.alpha = self.submitButton.enabled ? 1.0 : 0.4;
}

- (BOOL)op_isTextEntryReady {
    NSString *text = self.textField.text ?: @"";
    if (self.purpose == OPLockPurposeSet) {
        return OPLockIsPasscodeValid(text.UTF8String, text.length, 1) ? YES : NO;
    }
    return text.length > 0;
}

- (void)op_alnumSubmit {
    NSString *text = self.textField.text ?: @"";
    if (self.purpose == OPLockPurposeSet) {
        if (!OPLockIsPasscodeValid(text.UTF8String, text.length, 1)) {
            [self op_failedAttempt:@"Use at least 4 letters or numbers."];
            return;
        }
        if (!self.confirmStage) {
            self.firstEntry = [text copy];
            self.confirmStage = YES;
            self.textField.text = @"";
            [self op_updateForStage];
            [self.textField becomeFirstResponder];
            return;
        }
        if (![text isEqualToString:self.firstEntry]) {
            self.confirmStage = NO;
            self.firstEntry = @"";
            self.textField.text = @"";
            [self op_updateForStage];
            [self op_failedAttempt:@"Passcodes do not match. Start again."];
            return;
        }
        [self.view endEditing:YES];
        [self op_submitSecret:[text copy]];
        return;
    }
    if (text.length == 0) return;
    [self.view endEditing:YES];
    [self op_submitSecret:[text copy]];
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    (void)textField;
    [self op_nextTapped];
    return NO;
}

#pragma mark - Submit

- (void)op_submitSecret:(NSString *)secret {
    if ([self.manager blockedRemainingSeconds] > 0.0) {
        [self op_updateForBlockedState];
        return;
    }
    if (self.purpose == OPLockPurposeSet) {
        NSError *error = nil;
        NSString *recovery = nil;
        if ([self.manager setSecret:secret mode:self.mode error:&error recoveryCode:&recovery]) {
            [self op_finishSuccess:YES recoveryCode:recovery lockCleared:NO];
        } else {
            self.confirmStage = NO;
            self.firstEntry = @"";
            [self op_clearEntry];
            [self op_updateForStage];
            [self op_failedAttempt:error.localizedDescription ?: @"The lock could not be saved."];
        }
        return;
    }
    if ([self.manager verifySecret:secret]) {
        if (self.purpose == OPLockPurposeUnlock) [self.manager noteUnlocked];
        [self op_finishSuccess:YES recoveryCode:nil lockCleared:NO];
        return;
    }
    NSString *base = (self.mode == OPLockModePattern) ? @"Wrong pattern." : @"Wrong passcode.";
    [self op_clearEntry];
    [self op_failedAttempt:base];
}

- (void)op_finishSuccess:(BOOL)success recoveryCode:(NSString *)recovery lockCleared:(BOOL)cleared {
    [self.timer invalidate];
    self.timer = nil;
    OPLockCompletion completion = self.completion;
    self.completion = nil;
    __weak typeof(self) weakSelf = self;
    [self dismissViewControllerAnimated:YES completion:^{
        OPLockViewController *strongSelf = weakSelf;
        (void)strongSelf;
        if (completion) completion(success, recovery, cleared);
    }];
}

#pragma mark - Recovery and cancel

- (void)op_forgotTapped {
    if ([self.manager blockedRemainingSeconds] > 0.0) {
        [self op_updateForBlockedState];
        return;
    }
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Use Recovery Code"
                                                                   message:@"Enter the recovery code you wrote down when you created the lock. A correct code removes the lock so you can open Hidden and set a new one in Settings."
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = @"ABCD-EFGH";
        field.autocapitalizationType = UITextAutocapitalizationTypeAllCharacters;
        field.autocorrectionType = UITextAutocorrectionTypeNo;
        field.secureTextEntry = YES;
    }];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Unlock" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        (void)action;
        OPLockViewController *strongSelf = weakSelf;
        if (!strongSelf) return;
        NSString *code = alert.textFields.firstObject.text ?: @"";
        if (![strongSelf.manager verifyRecoveryCode:code]) {
            [strongSelf op_failedAttempt:@"Wrong recovery code."];
            [strongSelf op_updateForBlockedState];
            return;
        }
        NSError *error = nil;
        [strongSelf.manager clearLockWithError:&error];
        [strongSelf.manager noteUnlocked];
        [strongSelf op_finishSuccess:YES recoveryCode:nil lockCleared:YES];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)op_cancelTapped {
    [self.view endEditing:YES];
    [self.timer invalidate];
    self.timer = nil;
    OPLockCompletion completion = self.completion;
    self.completion = nil;
    [self dismissViewControllerAnimated:YES completion:^{
        if (completion) completion(NO, nil, NO);
    }];
}

@end
