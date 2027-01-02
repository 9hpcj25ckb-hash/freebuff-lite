// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - Photos tab root: pitch-black Finder-style sidebar on the
// left, selected library view in the main content area on the right.
//
// The sidebar is 232 pt wide in portrait and 256 pt in landscape and can be
// hidden with the top bar button or a swipe (state is remembered). Each row picks
// a real PhotoKit view (Library, Places, Favorites, Recents, Hidden, media
// types, shared albums). Views that PhotoKit does not offer show a short,
// honest message instead of fake data.

#import "OPRootViewController.h"
#import "OPSidebarView.h"
#import "OPGridViewController.h"
#import "OPAlbumsViewController.h"
#import "OPMessageViewController.h"
#import "OPSettingsViewController.h"
#import "OPLockManager.h"
#import "OPLockViewController.h"
#import "OPPrefs.h"
#import "OPCore.h"
#import "OPUtil.h"

#import "OPRootViewController+Private.h"

#pragma clang diagnostic ignored "-Wincomplete-implementation"

@implementation OPRootViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor blackColor];

    self.sidebar = [[OPSidebarView alloc] initWithFrame:CGRectZero];
    __weak typeof(self) weakSelf = self;
    self.sidebar.onSelect = ^(OPSidebarItem *item) {
        OPRootViewController *strongSelf = weakSelf;
        if (strongSelf) [strongSelf op_activateItem:item];
    };
    [self.view addSubview:self.sidebar];

    self.divider = [[UIView alloc] initWithFrame:CGRectZero];
    self.divider.backgroundColor = OPHairlineColor();
    [self.view addSubview:self.divider];

    self.contentContainer = [[UIView alloc] initWithFrame:CGRectZero];
    self.contentContainer.backgroundColor = [UIColor blackColor];
    self.contentContainer.clipsToBounds = YES;
    [self.view addSubview:self.contentContainer];

    self.contentNav = [[UINavigationController alloc] init];
    self.contentNav.view.backgroundColor = [UIColor blackColor];
    self.contentNav.toolbarHidden = YES;
    [self addChildViewController:self.contentNav];
    self.contentNav.view.frame = self.contentContainer.bounds;
    self.contentNav.view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.contentContainer addSubview:self.contentNav.view];
    [self.contentNav didMoveToParentViewController:self];

    self.sidebarHidden = [OPPrefs sidebarHidden];
    [self op_setupSidebarToggle];
    [self op_setupGestures];
    [self op_setupSidebarActions];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(op_preferencesChanged:)
                                                 name:OPPreferencesDidChangeNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(op_appDidBecomeActive:)
                                                 name:UIApplicationDidBecomeActiveNotification
                                               object:nil];

    NSArray<OPSidebarSection *> *sections = [OPRootViewController op_sidebarSections];
    [self.sidebar setSections:sections selectedTag:OPSidebarTagLibrary];
    [self op_showItem:[OPRootViewController op_itemForTag:OPSidebarTagLibrary inSections:sections]];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    [self op_layoutForCurrentBounds];
}

#pragma mark - Sidebar model

+ (NSArray<OPSidebarSection *> *)op_sidebarSections {
    OPSidebarSection *top = [OPSidebarSection sectionWithTitle:nil items:@[
        [OPSidebarItem itemWithTag:OPSidebarTagLibrary title:@"Library" symbol:@"photo.on.rectangle"],
        [OPSidebarItem itemWithTag:OPSidebarTagForYou title:@"For You" symbol:@"sparkles"],
        [OPSidebarItem itemWithTag:OPSidebarTagPeople title:@"People" symbol:@"person.2"],
        [OPSidebarItem itemWithTag:OPSidebarTagPlaces title:@"Places" symbol:@"map"],
    ] showsDividerBefore:NO];

    OPSidebarSection *shortcuts = [OPSidebarSection sectionWithTitle:nil items:@[
        [OPSidebarItem itemWithTag:OPSidebarTagFavorites title:@"Favorites" symbol:@"heart"],
        [OPSidebarItem itemWithTag:OPSidebarTagRecents title:@"Recents" symbol:@"clock"],
        [OPSidebarItem itemWithTag:OPSidebarTagSearch title:@"Search" symbol:@"magnifyingglass"],
    ] showsDividerBefore:YES];

    OPSidebarSection *utilities = [OPSidebarSection sectionWithTitle:@"Utilities" items:@[
        [OPSidebarItem itemWithTag:OPSidebarTagImports title:@"Imports" symbol:@"square.and.arrow.down"],
        [OPSidebarItem itemWithTag:OPSidebarTagDuplicates title:@"Duplicates" symbol:@"square.on.square"],
        [OPSidebarItem itemWithTag:OPSidebarTagHidden title:@"Hidden" symbol:@"eye.slash"],
        [OPSidebarItem itemWithTag:OPSidebarTagRecentlyDeleted title:@"Recently Deleted" symbol:@"trash"],
    ] showsDividerBefore:YES];

    OPSidebarSection *media = [OPSidebarSection sectionWithTitle:@"Media Types" items:@[
        [OPSidebarItem itemWithTag:OPSidebarTagVideos title:@"Videos" symbol:@"video"],
        [OPSidebarItem itemWithTag:OPSidebarTagLivePhotos title:@"Live Photos" symbol:@"livephoto"],
        [OPSidebarItem itemWithTag:OPSidebarTagScreenshots title:@"Screenshots" symbol:@"camera.viewfinder"],
        [OPSidebarItem itemWithTag:OPSidebarTagSlomo title:@"Slo-mo" symbol:@"slowmo"],
        [OPSidebarItem itemWithTag:OPSidebarTagTimelapse title:@"Time-lapse" symbol:@"timelapse"],
        [OPSidebarItem itemWithTag:OPSidebarTagPanoramas title:@"Panoramas" symbol:@"pano"],
    ] showsDividerBefore:YES];

    OPSidebarSection *shared = [OPSidebarSection sectionWithTitle:nil items:@[
        [OPSidebarItem itemWithTag:OPSidebarTagSharedAlbums title:@"Shared Albums" symbol:@"rectangle.stack.badge.person.crop"],
    ] showsDividerBefore:YES];

    return @[top, shortcuts, utilities, media, shared];
}

+ (nullable OPSidebarItem *)op_itemForTag:(NSInteger)tag inSections:(NSArray<OPSidebarSection *> *)sections {
    for (OPSidebarSection *section in sections) {
        for (OPSidebarItem *item in section.items) {
            if (item.tag == tag) return item;
        }
    }
    return nil;
}

#pragma mark - Selection

- (void)op_activateItem:(OPSidebarItem *)item {
    if (!item) return;
    if (item.tag == self.selectedTag) {
        if (item.tag == OPSidebarTagSearch) [self op_focusSearch];
        return;
    }
    if (item.tag == OPSidebarTagHidden) {
        OPLockManager *lock = [OPLockManager shared];
        if ([lock requiresUnlock]) {
            [self op_requestHiddenUnlockWithFallbackToLibrary:NO];
            return;
        }
        // Same app session, unlocked earlier, left Hidden and came back:
        // ask once whether to lock again now or stay unlocked until the app closes.
        if ([lock isLockActive] && self.hiddenUnlockedThisSession &&
            self.hiddenLeftSinceUnlock && !self.hiddenRelockPromptAnswered) {
            [self op_askHiddenRelockForItem:item];
            return;
        }
    } else if (self.selectedTag == OPSidebarTagHidden && self.hiddenUnlockedThisSession) {
        // Leaving Hidden marks the return trip for the same-session question.
        self.hiddenLeftSinceUnlock = YES;
    }
    [self op_showItem:item];
    [self.sidebar selectTag:item.tag];
}

- (void)op_askHiddenRelockForItem:(OPSidebarItem *)item {
    if (self.presentedViewController) return;
    // Keep the sidebar on the view that is actually shown while the question is up.
    NSArray<OPSidebarSection *> *sections = [OPRootViewController op_sidebarSections];
    [self.sidebar setSections:sections selectedTag:self.selectedTag];
    __weak typeof(self) weakSelf = self;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Lock Hidden Again?"
                                                                   message:@"You unlocked Hidden in this session. Lock it again now, or keep it unlocked until Orbis Photos closes. A new session always asks for your passcode or pattern."
                                                            preferredStyle:UIAlertControllerStyleAlert];
    UIAlertAction *lockAction = [UIAlertAction actionWithTitle:@"Lock Again Now"
                                                         style:UIAlertActionStyleDefault
                                                       handler:^(UIAlertAction *action) {
        (void)action;
        OPRootViewController *strongSelf = weakSelf;
        if (!strongSelf) return;
        strongSelf.hiddenRelockPromptAnswered = YES;
        strongSelf.hiddenLeftSinceUnlock = NO;
        strongSelf.hiddenUnlockedThisSession = NO;
        [[OPLockManager shared] lockNow];
        NSArray<OPSidebarSection *> *fresh = [OPRootViewController op_sidebarSections];
        [strongSelf.sidebar setSections:fresh selectedTag:strongSelf.selectedTag];
        [strongSelf op_requestHiddenUnlockWithFallbackToLibrary:NO];
    }];
    UIAlertAction *keepAction = [UIAlertAction actionWithTitle:@"Keep Unlocked This Session"
                                                         style:UIAlertActionStyleDefault
                                                       handler:^(UIAlertAction *action) {
        (void)action;
        OPRootViewController *strongSelf = weakSelf;
        if (!strongSelf) return;
        // Remembered for the rest of this app session: no more questions.
        strongSelf.hiddenRelockPromptAnswered = YES;
        strongSelf.hiddenLeftSinceUnlock = NO;
        [strongSelf op_showItem:item];
        [strongSelf.sidebar selectTag:item.tag];
    }];
    [alert addAction:lockAction];
    [alert addAction:keepAction];
    // Default (bold) choice: lock again, the safer option.
    if (@available(iOS 9.0, *)) alert.preferredAction = lockAction;
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)op_requestHiddenUnlockWithFallbackToLibrary:(BOOL)fallbackToLibrary {
    if (self.presentedViewController) return;
    OPLockViewController *lock = [[OPLockViewController alloc] initWithPurpose:OPLockPurposeUnlock
                                                                          mode:[OPPrefs lockMode]];
    __weak typeof(self) weakSelf = self;
    lock.completion = ^(BOOL success, NSString *recoveryCode, BOOL lockCleared) {
        (void)recoveryCode;
        OPRootViewController *strongSelf = weakSelf;
        if (!strongSelf) return;
        NSArray<OPSidebarSection *> *sections = [OPRootViewController op_sidebarSections];
        if (!success) {
            NSInteger restoreTag = fallbackToLibrary ? OPSidebarTagLibrary : strongSelf.selectedTag;
            [strongSelf.sidebar setSections:sections selectedTag:restoreTag];
            if (fallbackToLibrary) {
                OPSidebarItem *library = [OPRootViewController op_itemForTag:OPSidebarTagLibrary inSections:sections];
                if (library) [strongSelf op_showItem:library];
            }
            return;
        }
        // Unlocked for this app session; the first return to Hidden asks once.
        strongSelf.hiddenUnlockedThisSession = YES;
        strongSelf.hiddenLeftSinceUnlock = NO;
        strongSelf.hiddenRelockPromptAnswered = NO;
        if (strongSelf.selectedTag == OPSidebarTagHidden) {
            [strongSelf.sidebar setSections:sections selectedTag:OPSidebarTagHidden];
        } else {
            OPSidebarItem *hidden = [OPRootViewController op_itemForTag:OPSidebarTagHidden inSections:sections];
            if (hidden) {
                [strongSelf op_showItem:hidden];
                [strongSelf.sidebar selectTag:hidden.tag];
            }
        }
        if (lockCleared) {
            dispatch_async(dispatch_get_main_queue(), ^{
                OPPresentAlert(strongSelf, @"Lock Removed",
                               @"Your recovery code removed the Hidden album lock. You can set a new passcode or pattern in Orbis Photos settings.");
            });
        }
    };
    [self presentViewController:lock animated:YES completion:nil];
}

- (void)op_showItem:(OPSidebarItem *)item {
    if (!item) return;
    self.selectedTag = item.tag;
    UIViewController *old = self.contentNav.topViewController;
    if ([old isKindOfClass:[OPGridViewController class]]) [(OPGridViewController *)old prepareForRemoval];
    UIViewController *controller = [self op_viewControllerForItem:item];
    [self op_attachSidebarToggleToController:controller];
    self.contentNav.toolbarHidden = YES;
    [self.contentNav setViewControllers:@[controller] animated:NO];
}

- (UIViewController *)op_viewControllerForItem:(OPSidebarItem *)item {
    switch (item.tag) {
        case OPSidebarTagLibrary:
            return [[OPGridViewController alloc] initWithTitle:@"Library"
                                                   initialMode:OPGroupingModeDays
                                                        filter:OPGridFilterAll];
        case OPSidebarTagForYou:
            return [[OPMessageViewController alloc]
                initWithTitle:@"For You"
                       symbol:@"sparkles"
                      message:@"For You is not in Orbis Photos.\nUse Library, Favorites, or Search to find your photos."];
        case OPSidebarTagPeople:
            return [[OPMessageViewController alloc]
                initWithTitle:@"People"
                       symbol:@"person.2"
                      message:@"People is not available.\nOrbis Photos does not scan faces. Your photos stay private and light."];
        case OPSidebarTagPlaces:
            return [[OPGridViewController alloc] initWithTitle:@"Places"
                                                   initialMode:OPGroupingModeDays
                                                        filter:OPGridFilterWithLocation];
        case OPSidebarTagFavorites:
            return [[OPGridViewController alloc] initWithTitle:@"Favorites"
                                                   initialMode:OPGroupingModeDays
                                                        filter:OPGridFilterFavorites];
        case OPSidebarTagRecents:
            return [[OPGridViewController alloc] initWithTitle:@"Recents"
                                                   initialMode:OPGroupingModeAll
                                                        filter:OPGridFilterAll];
        case OPSidebarTagSearch: {
            OPGridViewController *grid = [[OPGridViewController alloc] initWithTitle:@"Search"
                                                                         initialMode:OPGroupingModeDays
                                                                              filter:OPGridFilterAll];
            grid.autoFocusSearch = YES;
            return grid;
        }
        case OPSidebarTagImports:
            return [[OPMessageViewController alloc]
                initWithTitle:@"Imports"
                       symbol:@"square.and.arrow.down"
                      message:@"Imports is not available.\nOrbis Photos does not track imported photos separately. They appear in Library."];
        case OPSidebarTagDuplicates:
            return [[OPMessageViewController alloc]
                initWithTitle:@"Duplicates"
                       symbol:@"square.on.square"
                      message:@"Duplicates is not available.\nOrbis Photos does not scan for duplicate photos."];
        case OPSidebarTagHidden:
            return [[OPGridViewController alloc] initWithSmartAlbumSubtype:PHAssetCollectionSubtypeSmartAlbumAllHidden
                                                                     title:@"Hidden"];
        case OPSidebarTagRecentlyDeleted:
            return [[OPMessageViewController alloc]
                initWithTitle:@"Recently Deleted"
                       symbol:@"trash"
                      message:@"Recently Deleted is not available.\nOpen Photos to view or recover deleted items."];
        case OPSidebarTagVideos:
            return [[OPGridViewController alloc] initWithSmartAlbumSubtype:PHAssetCollectionSubtypeSmartAlbumVideos
                                                                     title:@"Videos"];
        case OPSidebarTagLivePhotos:
            return [[OPGridViewController alloc] initWithSmartAlbumSubtype:PHAssetCollectionSubtypeSmartAlbumLivePhotos
                                                                     title:@"Live Photos"];
        case OPSidebarTagScreenshots:
            return [[OPGridViewController alloc] initWithSmartAlbumSubtype:PHAssetCollectionSubtypeSmartAlbumScreenshots
                                                                     title:@"Screenshots"];
        case OPSidebarTagSlomo:
            return [[OPGridViewController alloc] initWithSmartAlbumSubtype:PHAssetCollectionSubtypeSmartAlbumSlomoVideos
                                                                     title:@"Slo-mo"];
        case OPSidebarTagTimelapse:
            return [[OPGridViewController alloc] initWithSmartAlbumSubtype:PHAssetCollectionSubtypeSmartAlbumTimelapses
                                                                     title:@"Time-lapse"];
        case OPSidebarTagPanoramas:
            return [[OPGridViewController alloc] initWithSmartAlbumSubtype:PHAssetCollectionSubtypeSmartAlbumPanoramas
                                                                     title:@"Panoramas"];
        case OPSidebarTagSharedAlbums:
            return [[OPAlbumsViewController alloc] initWithSharedAlbumsOnly:YES];
        default:
            return [[OPMessageViewController alloc] initWithTitle:item.title
                                                           symbol:@"photo"
                                                          message:@"This view is not available."];
    }
}

- (void)op_focusSearch {
    UIViewController *top = self.contentNav.topViewController;
    if ([top isKindOfClass:[OPGridViewController class]]) [(OPGridViewController *)top focusSearch];
}

@end
