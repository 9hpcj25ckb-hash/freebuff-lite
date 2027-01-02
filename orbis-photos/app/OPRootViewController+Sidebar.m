// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - sidebar hide/show, swipe gestures, settings presentation,
// lock re-check on foreground and Favorites drop handling.

#import "OPRootViewController+Private.h"
#import "OPGridViewController.h"
#import "OPSettingsViewController.h"
#import "OPLockManager.h"
#import "OPLockViewController.h"
#import "OPPrefs.h"
#import "OPCore.h"
#import "OPUtil.h"

#pragma clang diagnostic ignored "-Wobjc-protocol-method-implementation"

@implementation OPRootViewController (OPRootSidebarSupport)

#pragma mark - Sidebar visibility, gestures and settings

- (void)op_setupSidebarToggle {
    UIImage *image = [UIImage systemImageNamed:@"sidebar.left"];
    if (!image) image = [UIImage systemImageNamed:@"line.3.horizontal"];
    self.sidebarToggleItem = [[UIBarButtonItem alloc] initWithImage:image
                                                              style:UIBarButtonItemStylePlain
                                                             target:self
                                                             action:@selector(op_toggleSidebar)];
    [self op_updateToggleAccessibility];
}

- (void)op_updateToggleAccessibility {
    self.sidebarToggleItem.accessibilityLabel = self.sidebarHidden ? @"Show sidebar" : @"Hide sidebar";
    self.sidebarToggleItem.accessibilityHint = self.sidebarHidden ? @"Show the Photos sidebar" : @"Hide the Photos sidebar";
}

- (void)op_setupGestures {
    UIScreenEdgePanGestureRecognizer *edge =
        [[UIScreenEdgePanGestureRecognizer alloc] initWithTarget:self action:@selector(op_edgePanned:)];
    edge.edges = UIRectEdgeLeft;
    edge.delegate = self;
    [self.view addGestureRecognizer:edge];

    UISwipeGestureRecognizer *swipe = [[UISwipeGestureRecognizer alloc] initWithTarget:self action:@selector(op_swipedLeft:)];
    swipe.direction = UISwipeGestureRecognizerDirectionLeft;
    swipe.delegate = self;
    [self.view addGestureRecognizer:swipe];
}

- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gestureRecognizer {
    if ([gestureRecognizer isKindOfClass:[UIScreenEdgePanGestureRecognizer class]]) return self.sidebarHidden;
    if ([gestureRecognizer isKindOfClass:[UISwipeGestureRecognizer class]]) return !self.sidebarHidden;
    return YES;
}

- (void)op_edgePanned:(UIScreenEdgePanGestureRecognizer *)recognizer {
    if (recognizer.state == UIGestureRecognizerStateEnded && self.sidebarHidden) {
        [self op_setSidebarHidden:NO animated:YES persist:YES];
    }
}

- (void)op_swipedLeft:(UISwipeGestureRecognizer *)recognizer {
    if (recognizer.state == UIGestureRecognizerStateEnded && !self.sidebarHidden) {
        [self op_setSidebarHidden:YES animated:YES persist:YES];
    }
}

- (void)op_toggleSidebar {
    [self op_setSidebarHidden:!self.sidebarHidden animated:YES persist:YES];
}

- (void)op_setSidebarHidden:(BOOL)hidden animated:(BOOL)animated persist:(BOOL)persist {
    if (self.sidebarHidden == hidden) {
        [self op_updateToggleAccessibility];
        return;
    }
    self.sidebarHidden = hidden;
    if (persist) {
        self.updatingSidebarPreference = YES;
        [OPPrefs setSidebarHidden:hidden];
        self.updatingSidebarPreference = NO;
    }
    [self op_updateToggleAccessibility];
    if (!hidden) {
        self.sidebar.hidden = NO;
        [self.view setNeedsLayout];
        [self.view layoutIfNeeded];
    }
    if (animated) {
        __weak typeof(self) weakSelf = self;
        [UIView animateWithDuration:0.24
                              delay:0.0
                            options:UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionBeginFromCurrentState
                         animations:^{
            OPRootViewController *strongSelf = weakSelf;
            if (strongSelf) [strongSelf op_layoutForCurrentBounds];
        } completion:^(BOOL finished) {
            (void)finished;
            OPRootViewController *strongSelf = weakSelf;
            if (strongSelf) strongSelf.sidebar.hidden = strongSelf.sidebarHidden;
        }];
        [self.view setNeedsLayout];
    } else {
        [self op_layoutForCurrentBounds];
        self.sidebar.hidden = self.sidebarHidden;
    }
}

- (void)op_layoutForCurrentBounds {
    CGFloat width = self.view.bounds.size.width;
    CGFloat height = self.view.bounds.size.height;
    if (width <= 0.0 || height <= 0.0) return;
    CGFloat fullWidth = (width > height) ? 256.0 : 232.0;
    fullWidth = MIN(fullWidth, floor(width * 0.40));
    CGFloat hair = 1.0 / MAX(1.0, self.traitCollection.displayScale);
    CGFloat sidebarWidth = self.sidebarHidden ? 0.0 : fullWidth;
    self.sidebar.frame = CGRectMake(0.0, 0.0, sidebarWidth, height);
    self.divider.frame = CGRectMake(sidebarWidth, 0.0, self.sidebarHidden ? 0.0 : hair, height);
    CGFloat contentX = sidebarWidth + (self.sidebarHidden ? 0.0 : hair);
    self.contentContainer.frame = CGRectMake(contentX, 0.0, MAX(0.0, width - contentX), height);
    self.contentNav.view.frame = self.contentContainer.bounds;
}

- (void)op_attachSidebarToggleToController:(UIViewController *)controller {
    if ([controller isKindOfClass:[OPGridViewController class]]) {
        ((OPGridViewController *)controller).sidebarToggleItem = self.sidebarToggleItem;
    } else {
        controller.navigationItem.leftBarButtonItem = self.sidebarToggleItem;
    }
}

- (void)op_preferencesChanged:(NSNotification *)note {
    (void)note;
    if (self.updatingSidebarPreference) return;
    BOOL hidden = [OPPrefs sidebarHidden];
    if (hidden != self.sidebarHidden) [self op_setSidebarHidden:hidden animated:YES persist:NO];
}

- (void)op_appWillResignActive:(NSNotification *)note {
    (void)note;
    [[OPLockManager shared] noteAppDidEnterBackground];
}

- (void)op_appDidBecomeActive:(NSNotification *)note {
    (void)note;
    [[OPLockManager shared] noteAppDidBecomeActive];
    // Pick up sidebar changes made from the Settings app.
    if (!self.updatingSidebarPreference) {
        BOOL hidden = [OPPrefs sidebarHidden];
        if (hidden != self.sidebarHidden) [self op_setSidebarHidden:hidden animated:NO persist:NO];
    }
    // Hidden album re-locks after the grace period when the app returns.
    if (self.selectedTag == OPSidebarTagHidden && [[OPLockManager shared] requiresUnlock] &&
        !self.presentedViewController) {
        [self op_requestHiddenUnlockWithFallbackToLibrary:YES];
    }
}

- (void)op_setupSidebarActions {
    __weak typeof(self) weakSelf = self;
    self.sidebar.onSettings = ^{
        OPRootViewController *strongSelf = weakSelf;
        if (strongSelf) [strongSelf op_openSettings];
    };
    self.sidebar.canDropOnItem = ^BOOL(OPSidebarItem *item) {
        return item.tag == OPSidebarTagFavorites;
    };
    self.sidebar.onDropAssets = ^(NSArray<PHAsset *> *assets, OPSidebarItem *item) {
        OPRootViewController *strongSelf = weakSelf;
        if (!strongSelf || item.tag != OPSidebarTagFavorites || assets.count == 0) return;
        [strongSelf op_addAssetsToFavorites:assets];
    };
}

- (void)op_addAssetsToFavorites:(NSArray<PHAsset *> *)assets {
    __weak typeof(self) weakSelf = self;
    OPSetFavorite(assets, YES, ^(BOOL success, NSError *error) {
        OPRootViewController *strongSelf = weakSelf;
        if (!strongSelf) return;
        if (success) {
            UINotificationFeedbackGenerator *feedback = [[UINotificationFeedbackGenerator alloc] init];
            [feedback notificationOccurred:UINotificationFeedbackTypeSuccess];
        } else if (!OPIsUserCancelledError(error)) {
            OPPresentAlert(strongSelf, @"Couldn't Add to Favorites",
                           error.localizedDescription ?: @"The photos could not be added to Favorites.");
        }
    });
}

- (void)op_openSettings {
    [self op_openSettingsFocusLock:NO];
}

- (void)op_openSettingsFocusLock:(BOOL)focusLock {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!self.isViewLoaded) (void)self.view;
        if (self.presentedViewController) return;
        OPSettingsViewController *settings = [[OPSettingsViewController alloc] init];
        settings.focusLockOnAppear = focusLock;
        UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:settings];
        nav.modalPresentationStyle = UIModalPresentationFormSheet;
        nav.preferredContentSize = CGSizeMake(540.0, 660.0);
        [self presentViewController:nav animated:YES completion:nil];
    });
}

@end
