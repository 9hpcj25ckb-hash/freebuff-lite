// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - true-black in-app settings: sidebar, grid columns, Photos
// override, Hidden album lock, thumbnail quality/cache, share size.

#import "OPSettingsViewController.h"
#import "OPLockManager.h"
#import "OPLockViewController.h"
#import "OPPrefs.h"
#import "OPCore.h"
#import "OPSettingsViewController+Private.h"
#import "OPLockManager.h"
#import "OPLockViewController.h"

#pragma clang diagnostic ignored "-Wprotocol"

#pragma mark - Settings controller

@implementation OPSettingsViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor blackColor];
    self.title = @"Orbis Photos";
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    UIBarButtonItem *done = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone
                                                                          target:self
                                                                          action:@selector(op_done)];
    self.navigationItem.rightBarButtonItem = done;

    self.tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleInsetGrouped];
    self.tableView.translatesAutoresizingMaskIntoConstraints = NO;
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.backgroundColor = [UIColor blackColor];
    self.tableView.separatorColor = OPHairlineColor();
    self.tableView.sectionHeaderTopPadding = 18.0;
    self.tableView.indicatorStyle = UIScrollViewIndicatorStyleWhite;
    self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    [self.view addSubview:self.tableView];
    [NSLayoutConstraint activateConstraints:@[
        [self.tableView.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [self.tableView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.tableView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.tableView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
    ]];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [OPPrefs reloadFromDisk];
    [self.tableView reloadData];
}

- (void)tableView:(UITableView *)tableView willDisplayHeaderView:(UIView *)view forSection:(NSInteger)section {
    (void)tableView;
    (void)section;
    if ([view isKindOfClass:[UITableViewHeaderFooterView class]]) {
        UITableViewHeaderFooterView *header = (UITableViewHeaderFooterView *)view;
        header.textLabel.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightSemibold];
        header.textLabel.textColor = [UIColor colorWithWhite:0.56 alpha:1.0];
    }
}

- (void)tableView:(UITableView *)tableView willDisplayFooterView:(UIView *)view forSection:(NSInteger)section {
    (void)tableView;
    (void)section;
    if ([view isKindOfClass:[UITableViewHeaderFooterView class]]) {
        UITableViewHeaderFooterView *footer = (UITableViewHeaderFooterView *)view;
        footer.textLabel.font = [UIFont systemFontOfSize:12.5 weight:UIFontWeightRegular];
        footer.textLabel.textColor = [UIColor colorWithWhite:0.52 alpha:1.0];
    }
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if (self.focusLockOnAppear) {
        self.focusLockOnAppear = NO;
        NSIndexPath *path = [NSIndexPath indexPathForRow:0 inSection:OPSettingsSectionLock];
        [self.tableView scrollToRowAtIndexPath:path atScrollPosition:UITableViewScrollPositionMiddle animated:YES];
    }
}

- (void)op_done {
    [self dismissViewControllerAnimated:YES completion:nil];
}

#pragma mark - Table data

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    (void)tableView;
    return OPSettingsSectionCount;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView;
    switch ((OPSettingsSection)section) {
        case OPSettingsSectionLock:
            return [[OPLockManager shared] hasSecret] ? 3 : 2;
        case OPSettingsSectionLockOptions:
            return 4;
        case OPSettingsSectionLockBehavior:
            return 0;
        case OPSettingsSectionThumbnails:
            return 2;
        case OPSettingsSectionAbout:
            return 1;
        default:
            return 1;
    }
}

- (nullable NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    (void)tableView;
    switch ((OPSettingsSection)section) {
        case OPSettingsSectionSidebar: return @"Sidebar";
        case OPSettingsSectionGrid: return @"Grid";
        case OPSettingsSectionOverride: return @"Photos App Override";
        case OPSettingsSectionLock: return @"Hidden Album Lock";
        case OPSettingsSectionLockOptions: return @"Lock Type and Input";
        case OPSettingsSectionLockBehavior: return @"Hidden Lock Behavior";
        case OPSettingsSectionThumbnails: return @"Thumbnails and Cache";
        case OPSettingsSectionSharing: return @"Sharing and Drag";
        case OPSettingsSectionAbout: return @"About";
        default: return nil;
    }
}

- (nullable NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    (void)tableView;
    switch ((OPSettingsSection)section) {
        case OPSettingsSectionSidebar:
            return @"Hide the sidebar to give the photo grid the full width. The 4/6 column layout stays the same. You can also tap the sidebar button in the top bar, swipe left to hide it, and swipe from the left edge to show it again.";
        case OPSettingsSectionGrid:
            return @"Auto uses 4 columns in portrait and 6 in landscape, like the Photos app. A fixed value from 2 to 10 is used while cells stay at least 64 points wide.";
        case OPSettingsSectionOverride:
            return @"When on, opening the Photos app (com.apple.mobileslideshow) opens Orbis Photos instead. Only Photos is redirected; SpringBoard, Settings and Orbis Photos are never touched. If BuffyAsk is already redirecting Photos (hijackEnabled on and Photos in hijackedBundleIDs), BuffyAsk keeps control. The toggle works at once. After the first install or update, respring once so SpringBoard loads the Orbis Photos tweak. Orbis works fully without the tweak.";
        case OPSettingsSectionLock:
            return @"The Hidden album in Orbis Photos asks for your passcode or pattern. The secret is hashed with a random salt (SHA-256) and stored in the device Keychain, never in a plain plist. When you set a lock, Orbis shows a one-time 8-character recovery code. Keep it safe: enter it from \"Forgot passcode or pattern?\" on the lock screen to remove the lock. There is no other recovery. To change the lock type, remove the lock and set a new one. Recently Deleted is a separate system album and is not locked.";
        case OPSettingsSectionLockOptions:
            return @"After 4 wrong attempts, each further wrong attempt adds a 30 second wait, up to 5 minutes. Type and input options are locked while a secret is set; remove the lock to change them.";
        case OPSettingsSectionLockBehavior:
            return @"There is no timed re-lock. After you unlock Hidden, it stays unlocked while you use Orbis Photos. If you leave Hidden and come back in the same app session, Orbis asks once: Lock Again Now, or Keep Unlocked This Session. Keeping it unlocked is remembered until Orbis Photos closes; a new session always asks for your passcode or pattern. Lock Again Now asks again the next time you open Hidden.";
        case OPSettingsSectionThumbnails:
            return @"Fast uses small, fast thumbnails and is best for the 2 GB iPad. Balanced waits for sharper thumbnails. Sharp asks PhotoKit for high quality thumbnails. Cache size is the memory used for thumbnails; the cache also empties on memory warnings.";
        case OPSettingsSectionSharing:
            return @"Photos you share or drag are resized in the background to this size (JPEG; PNG for screenshots). 2048 px is sharp on iPad and keeps the share sheet instant. Choose Original to share the untouched file. Videos are shared as the original file.";
        case OPSettingsSectionAbout:
            return @"Changes save at once and need no respring. The same options are in the Settings app: Settings > Orbis Photos. The app, the Settings page and the SpringBoard tweak share preferences in com.nirab.orbisphotos.";
        default:
            return nil;
    }
}

#pragma mark - Actions

- (void)op_switchChanged:(OPKeySwitch *)sender {
    NSString *key = sender.prefKey;
    if ([key isEqualToString:OPKeySidebarHidden]) {
        [OPPrefs setSidebarHidden:sender.isOn];
    } else if ([key isEqualToString:OPKeyPhotoOverrideEnabled]) {
        [OPPrefs setPhotoOverrideEnabled:sender.isOn];
    } else if ([key isEqualToString:OPKeyLockPassAlnum]) {
        if ([[OPLockManager shared] hasSecret]) {
            [self.tableView reloadData];
            return;
        }
        [OPPrefs setLockPassAlnum:sender.isOn];
        [self.tableView reloadData];
    }
}

- (void)op_segmentChanged:(UISegmentedControl *)sender {
    switch (sender.tag) {
        case OPSegmentTagLockType:
            if ([[OPLockManager shared] hasSecret]) break;
            [OPPrefs setLockMode:(sender.selectedSegmentIndex == 0 ? 1 : 2)];
            [self.tableView reloadData];
            break;
        case OPSegmentTagDigits:
            [OPPrefs setLockPassLength:4 + sender.selectedSegmentIndex];
            break;
        case OPSegmentTagPatternGrid:
            [OPPrefs setLockPatternGrid:(sender.selectedSegmentIndex == 0 ? 3 : 4)];
            [self.tableView reloadData];
            break;
        case OPSegmentTagThumbQuality:
            [OPPrefs setThumbQuality:OPThumbQualityClamped((int)sender.selectedSegmentIndex)];
            break;
        case OPSegmentTagShareSize: {
            NSArray<NSNumber *> *values = @[@0, @1024, @2048, @4096];
            NSInteger index = sender.selectedSegmentIndex;
            if (index >= 0 && index < (NSInteger)values.count) {
                [OPPrefs setShareMaxDimension:values[(NSUInteger)index].integerValue];
            }
            break;
        }
        default:
            break;
    }
}

- (void)op_sliderChanged:(UISlider *)sender {
    UITableViewCell *view = (UITableViewCell *)sender.superview;
    while (view && ![view isKindOfClass:[UITableViewCell class]]) view = (UITableViewCell *)view.superview;
    OPSliderCell *cell = [view isKindOfClass:[OPSliderCell class]] ? (OPSliderCell *)view : nil;
    if (sender.tag == OPSliderTagColumns) {
        NSInteger position = (NSInteger)lround(sender.value);
        position = MAX(0, MIN(9, position));
        sender.value = (CGFloat)position;
        NSInteger columns = (position == 0) ? 0 : (position + 1);
        [OPPrefs setGridColumns:columns];
        cell.opValueLabel.text = [self op_columnsDetailForColumns:columns];
    } else if (sender.tag == OPSliderTagCache) {
        NSInteger megabytes = (NSInteger)lround(sender.value / 8.0) * 8;
        megabytes = OPCacheMBClamped((int)megabytes);
        sender.value = (CGFloat)megabytes;
        [OPPrefs setCacheMB:megabytes];
        cell.opValueLabel.text = [NSString stringWithFormat:@"%ld MB", (long)megabytes];
    }
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == OPSettingsSectionLock && indexPath.row >= 1) {
        if (indexPath.row == 1) {
            if ([[OPLockManager shared] hasSecret]) {
                [self op_changeLock];
            } else {
                [self op_presentSetLockWithMode:(OPLockMode)[OPPrefs lockMode]];
            }
        } else if (indexPath.row == 2) {
            [self op_removeLock];
        }
    }
}

#pragma mark - Lock flows

- (void)op_presentSetLockWithMode:(OPLockMode)mode {
    OPLockViewController *lock = [[OPLockViewController alloc] initWithPurpose:OPLockPurposeSet mode:mode];
    __weak typeof(self) weakSelf = self;
    lock.completion = ^(BOOL success, NSString *recoveryCode, BOOL lockCleared) {
        (void)lockCleared;
        OPSettingsViewController *strongSelf = weakSelf;
        if (!strongSelf) return;
        [strongSelf.tableView reloadData];
        if (success) [strongSelf op_showRecoveryCode:recoveryCode];
    };
    [self presentViewController:lock animated:YES completion:nil];
}

- (void)op_changeLock {
    OPLockMode mode = (OPLockMode)[OPPrefs lockMode];
    OPLockViewController *verify = [[OPLockViewController alloc] initWithPurpose:OPLockPurposeVerify mode:mode];
    __weak typeof(self) weakSelf = self;
    verify.completion = ^(BOOL success, NSString *recoveryCode, BOOL lockCleared) {
        (void)recoveryCode;
        (void)lockCleared;
        OPSettingsViewController *strongSelf = weakSelf;
        if (!strongSelf || !success) return;
        dispatch_async(dispatch_get_main_queue(), ^{
            [strongSelf op_presentSetLockWithMode:mode];
        });
    };
    [self presentViewController:verify animated:YES completion:nil];
}

- (void)op_removeLock {
    OPLockMode mode = (OPLockMode)[OPPrefs lockMode];
    OPLockViewController *verify = [[OPLockViewController alloc] initWithPurpose:OPLockPurposeVerify mode:mode];
    __weak typeof(self) weakSelf = self;
    verify.completion = ^(BOOL success, NSString *recoveryCode, BOOL lockCleared) {
        (void)recoveryCode;
        OPSettingsViewController *strongSelf = weakSelf;
        if (!strongSelf || !success || lockCleared) return;
        NSError *error = nil;
        if ([[OPLockManager shared] clearLockWithError:&error]) {
            [strongSelf.tableView reloadData];
            OPPresentAlert(strongSelf, @"Lock Removed", @"The Hidden album no longer asks for a passcode or pattern.");
        } else {
            OPPresentAlert(strongSelf, @"Couldn't Remove Lock",
                           error.localizedDescription ?: @"The Keychain item could not be removed.");
        }
    };
    [self presentViewController:verify animated:YES completion:nil];
}

- (void)op_showRecoveryCode:(nullable NSString *)code {
    if (code.length == 0) return;
    NSString *message = [NSString stringWithFormat:
        @"This recovery code is shown only once. Write it down and keep it safe.\n\n%@\n\nIf you forget your passcode or pattern, tap \"Forgot passcode or pattern?\" on the lock screen and enter this code. It removes the lock so you can open Hidden and set a new one.",
        code];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Save Your Recovery Code"
                                                                   message:message
                                                            preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"Copy Code" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        (void)action;
        [UIPasteboard generalPasteboard].string = code;
        __weak OPSettingsViewController *weakCopySelf = weakSelf;
        dispatch_async(dispatch_get_main_queue(), ^{
            OPSettingsViewController *strongSelf = weakCopySelf;
            if (strongSelf) OPPresentAlert(strongSelf, @"Copied", @"The recovery code is on the clipboard.");
        });
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Done" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

@end
