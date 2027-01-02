// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - private root interface shared by OPRootViewController.m and
// OPRootViewController+Sidebar.m.

#import "OPRootViewController.h"
#import "OPSidebarView.h"

NS_ASSUME_NONNULL_BEGIN

@interface OPRootViewController () <UIGestureRecognizerDelegate>
@property (nonatomic, strong) OPSidebarView *sidebar;
@property (nonatomic, strong) UIView *divider;
@property (nonatomic, strong) UIView *contentContainer;
@property (nonatomic, strong) UINavigationController *contentNav;
@property (nonatomic, assign) NSInteger selectedTag;
@property (nonatomic, assign) BOOL sidebarHidden;
@property (nonatomic, assign) BOOL updatingSidebarPreference;
// Hidden unlock state for this app session (no timed re-lock).
@property (nonatomic, assign) BOOL hiddenUnlockedThisSession;
@property (nonatomic, assign) BOOL hiddenLeftSinceUnlock;
@property (nonatomic, assign) BOOL hiddenRelockPromptAnswered;
@property (nonatomic, strong) UIBarButtonItem *sidebarToggleItem;
@end

@interface OPRootViewController (OPRootHelpers)
+ (NSArray<OPSidebarSection *> *)op_sidebarSections;
+ (nullable OPSidebarItem *)op_itemForTag:(NSInteger)tag inSections:(NSArray<OPSidebarSection *> *)sections;
- (void)op_requestHiddenUnlockWithFallbackToLibrary:(BOOL)fallbackToLibrary;
- (void)op_askHiddenRelockForItem:(OPSidebarItem *)item;
@end

@interface OPRootViewController (OPRootSidebarSupport)
- (void)op_setupSidebarToggle;
- (void)op_updateToggleAccessibility;
- (void)op_setupGestures;
- (void)op_edgePanned:(UIScreenEdgePanGestureRecognizer *)recognizer;
- (void)op_swipedLeft:(UISwipeGestureRecognizer *)recognizer;
- (void)op_toggleSidebar;
- (void)op_setSidebarHidden:(BOOL)hidden animated:(BOOL)animated persist:(BOOL)persist;
- (void)op_layoutForCurrentBounds;
- (void)op_attachSidebarToggleToController:(UIViewController *)controller;
- (void)op_preferencesChanged:(NSNotification *)note;
- (void)op_appDidBecomeActive:(NSNotification *)note;
- (void)op_setupSidebarActions;
- (void)op_addAssetsToFavorites:(NSArray<PHAsset *> *)assets;
- (void)op_openSettings;
@end

NS_ASSUME_NONNULL_END
