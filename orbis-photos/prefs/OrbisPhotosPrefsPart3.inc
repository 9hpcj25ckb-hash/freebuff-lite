// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - preference bundle part 3: page building and option sections.

#pragma mark - Interface build

- (void)op_buildInterface {
    for (UIView *view in _contentStack.arrangedSubviews) {
        [_contentStack removeArrangedSubview:view];
        [view removeFromSuperview];
    }
    [_searchSections removeAllObjects];

    UILabel *title = [self op_labelWithText:@"Orbis Photos"
                                       font:[UIFont systemFontOfSize:30.0 weight:UIFontWeightBold]
                                      color:[UIColor whiteColor]];
    UILabel *subtitle = [self op_labelWithText:@"Version 1.2.0 · Shared with the Orbis Photos app"
                                          font:[UIFont systemFontOfSize:13.0 weight:UIFontWeightRegular]
                                         color:[UIColor colorWithWhite:0.62 alpha:1.0]];
    [_contentStack addArrangedSubview:title];
    [_contentStack addArrangedSubview:subtitle];

    _searchField = [[UITextField alloc] init];
    _searchField.attributedPlaceholder = [[NSAttributedString alloc]
        initWithString:@"Search settings"
            attributes:@{ NSForegroundColorAttributeName: [UIColor colorWithWhite:0.50 alpha:1.0] }];
    _searchField.textColor = [UIColor whiteColor];
    _searchField.tintColor = [UIColor whiteColor];
    _searchField.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightRegular];
    _searchField.backgroundColor = [UIColor colorWithWhite:0.10 alpha:1.0];
    _searchField.layer.cornerRadius = 10.0;
    _searchField.layer.borderWidth = 1.0;
    _searchField.layer.borderColor = [UIColor colorWithWhite:0.18 alpha:1.0].CGColor;
    _searchField.clearButtonMode = UITextFieldViewModeWhileEditing;
    _searchField.autocapitalizationType = UITextAutocapitalizationTypeNone;
    _searchField.autocorrectionType = UITextAutocorrectionTypeNo;
    _searchField.spellCheckingType = UITextSpellCheckingTypeNo;
    _searchField.returnKeyType = UIReturnKeyDone;
    _searchField.delegate = self;
    _searchField.accessibilityLabel = @"Search settings";
    [_searchField addTarget:self action:@selector(op_searchChanged:) forControlEvents:UIControlEventEditingChanged];
    UIView *left = [[UIView alloc] initWithFrame:CGRectMake(0.0, 0.0, 36.0, 36.0)];
    UIImageView *glass = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"magnifyingglass"]];
    glass.tintColor = [UIColor colorWithWhite:0.55 alpha:1.0];
    glass.contentMode = UIViewContentModeCenter;
    glass.frame = CGRectMake(11.0, 8.0, 20.0, 20.0);
    [left addSubview:glass];
    _searchField.leftView = left;
    _searchField.leftViewMode = UITextFieldViewModeAlways;
    _searchField.translatesAutoresizingMaskIntoConstraints = NO;
    [_searchField.heightAnchor constraintEqualToConstant:40.0].active = YES;
    [_contentStack addArrangedSubview:_searchField];

    _statusLabel = [self op_labelWithText:@"Changes save at once. No respring needed."
                                     font:[UIFont systemFontOfSize:13.0 weight:UIFontWeightMedium]
                                    color:[UIColor colorWithRed:0.33 green:0.80 blue:0.50 alpha:1.0]];
    [_contentStack addArrangedSubview:_statusLabel];
    [_contentStack setCustomSpacing:10.0 afterView:_statusLabel];

    [self op_buildSidebarSection];
    [self op_buildGridSection];
    [self op_buildOverrideSection];
    [self op_buildLockSection];
    [self op_buildTimingSection];
    [self op_buildThumbnailsSection];
    [self op_buildSharingSection];
    [self op_buildAboutSection];
    [self op_applyFilter];
}

- (void)op_buildSidebarSection {
    [self op_sectionWithTitle:@"Sidebar"
                       footer:@"Hide the sidebar to give the photo grid the full width. The 4/6 column layout stays the same. In the app, use the sidebar button in the top bar, swipe left to hide it, or swipe from the left edge to show it."];
    [self op_switchRowTitle:@"Hide Sidebar"
                        key:OPKeySidebarHidden
                         on:[OPPrefs sidebarHidden]
                    enabled:YES
                     search:@"sidebar hide show full width toggle"];
    [self op_endSection];
}

- (void)op_buildGridSection {
    NSInteger columns = MAX(0, MIN(10, [OPPrefs gridColumns]));
    CGFloat position = (columns <= 0) ? 0.0 : (CGFloat)(columns - 1);
    NSString *value = (columns <= 0) ? @"Auto (4 / 6)"
                                     : [NSString stringWithFormat:@"%ld columns", (long)columns];
    [self op_sectionWithTitle:@"Grid"
                       footer:@"Auto uses 4 columns in portrait and 6 in landscape, like the Photos app. A fixed value from 2 to 10 is used while cells stay at least 64 points wide."];
    [self op_sliderRowTitle:@"Grid Columns"
                        key:OPKeyGridColumns
                        min:0.0
                        max:9.0
                      value:position
                  valueText:value
                     search:@"columns layout grid photos density"];
    [self op_endSection];
}

- (void)op_buildOverrideSection {
    NSDictionary<NSString *, NSString *> *appInfo = OPPrefsPhotosAppInfo();
    NSString *name = appInfo[@"name"] ?: @"Photos";
    NSString *bundleID = appInfo[@"bundleID"] ?: @"com.apple.mobileslideshow";
    UIImage *icon = OPPrefsApplicationIcon(bundleID, name);
    [self op_sectionWithTitle:@"Photos App Override"
                       footer:@"When on, opening the Photos app opens Orbis Photos instead. Only com.apple.mobileslideshow is redirected; SpringBoard, Settings and Orbis Photos are never touched. If BuffyAsk is already redirecting Photos (hijackEnabled on and Photos in hijackedBundleIDs), BuffyAsk keeps control. The toggle works at once. After the first install or update, respring once so SpringBoard loads the Orbis tweak. The Orbis app works fully without the tweak."];
    UIView *appRow = [self op_appRowWithName:name bundleID:bundleID icon:icon];
    [self op_registerRow:appRow
              searchText:[NSString stringWithFormat:@"%@ %@ app row icon default Photos", name, bundleID]];
    [self op_switchRowTitle:@"Open Orbis Photos instead of Photos"
                        key:OPKeyPhotoOverrideEnabled
                         on:[OPPrefs photoOverrideEnabled]
                    enabled:YES
                     search:@"override redirect hijack default photos app orbis"];
    [self op_endSection];
}

- (void)op_buildLockSection {
    // The app stores the Keychain secret; lockEnabled in the shared suite means
    // a secret is set (setSecret turns it on, clearLock turns it off).
    BOOL hasSecret = [OPPrefs lockEnabled];
    BOOL pattern = ([OPPrefs lockMode] == 2);
    BOOL alnum = [OPPrefs lockPassAlnum];
    NSString *status = @"Off";
    if (hasSecret) status = pattern ? @"Pattern (set in Orbis Photos)" : @"Passcode (set in Orbis Photos)";
    [self op_sectionWithTitle:@"Hidden Album Lock"
                       footer:@"Passcodes and patterns are created, hashed (salted SHA-256) and kept in the Orbis Photos Keychain, never in a plain plist. The buttons open Orbis Photos, where you set, change or remove the lock and see the one-time recovery code. Keep that code safe: it removes the lock from the lock screen. Recently Deleted is a separate system album and is not locked. While a lock is set, input options here are locked; remove the lock in Orbis Photos to change them."];
    [self op_statusRowTitle:@"Lock Status"
                      value:status
                     search:@"lock status set off passcode pattern hidden album"];
    [self op_buttonRowTitle:@"Set or Change Lock in Orbis Photos"
                        tag:2
                     search:@"lock set change passcode pattern password pin drawing"];
    [self op_buttonRowTitle:@"Remove Lock in Orbis Photos"
                        tag:2
                     search:@"lock remove delete passcode pattern password pin"];
    [self op_segmentRowTitle:@"Lock Type"
                         key:OPKeyLockMode
                       items:@[@"Passcode", @"Pattern"]
                    selected:(pattern ? 1 : 0)
                     enabled:!hasSecret
                      search:@"lock type passcode pattern pin drawing symbol"];
    [self op_switchRowTitle:@"Letters & Numbers"
                        key:OPKeyLockPassAlnum
                         on:alnum
                    enabled:(!hasSecret && !pattern)
                     search:@"alphanumeric letters numbers text passcode"];
    NSInteger length = MAX(4, MIN(8, [OPPrefs lockPassLength]));
    [self op_segmentRowTitle:@"Digits"
                         key:OPKeyLockPassLength
                       items:@[@"4", @"5", @"6", @"7", @"8"]
                    selected:(length - 4)
                     enabled:(!hasSecret && !pattern && !alnum)
                      search:@"digits length numeric passcode pin"];
    NSInteger grid = ([OPPrefs lockPatternGrid] == 4) ? 4 : 3;
    [self op_segmentRowTitle:@"Pattern Grid"
                         key:OPKeyLockPatternGrid
                       items:@[@"3 × 3", @"4 × 4"]
                    selected:(grid == 4 ? 1 : 0)
                     enabled:(!hasSecret && pattern)
                      search:@"pattern grid dots 3x3 4x4 drawing symbol"];
    [self op_endSection];
}

- (void)op_buildTimingSection {
    NSInteger grace = [OPPrefs lockGraceSeconds];
    NSArray<NSNumber *> *values = @[@15, @30, @60, @300];
    NSInteger index = 2;
    for (NSUInteger i = 0; i < values.count; i++) {
        if (values[i].integerValue == grace) { index = (NSInteger)i; break; }
    }
    [self op_sectionWithTitle:@"Unlock Timing"
                       footer:@"After you unlock, Hidden stays unlocked while you use Orbis Photos. When you come back after this time, Orbis asks again. After 4 wrong attempts, each further wrong attempt adds a 30 second wait, up to 5 minutes."];
    [self op_segmentRowTitle:@"Ask Again After"
                         key:OPKeyLockGraceSeconds
                       items:@[@"15 s", @"30 s", @"60 s", @"5 min"]
                    selected:index
                     enabled:YES
                      search:@"grace timeout ask again minutes unlock session"];
    [self op_endSection];
}

- (void)op_buildThumbnailsSection {
    [self op_sectionWithTitle:@"Thumbnails & Cache"
                       footer:@"Fast uses small, fast thumbnails and suits the 2 GB iPad. Balanced waits for sharper thumbnails. Sharp asks PhotoKit for high quality thumbnails. Cache size is the thumbnail memory (16-128 MB); the cache also clears on memory warnings."];
    [self op_segmentRowTitle:@"Thumbnail Quality"
                         key:OPKeyThumbQuality
                       items:@[@"Fast", @"Balanced", @"Sharp"]
                    selected:OPThumbQualityClamped((int)[OPPrefs thumbQuality])
                     enabled:YES
                      search:@"thumbnail quality cache sharpness images"];
    NSInteger megabytes = OPCacheMBClamped((int)[OPPrefs cacheMB]);
    [self op_sliderRowTitle:@"Cache Size"
                        key:OPKeyCacheMB
                        min:16.0
                        max:128.0
                      value:(CGFloat)megabytes
                  valueText:[NSString stringWithFormat:@"%ld MB", (long)megabytes]
                     search:@"cache memory mb size thumbnails"];
    [self op_endSection];
}

- (void)op_buildSharingSection {
    NSArray<NSNumber *> *values = @[@0, @1024, @2048, @4096];
    NSInteger stored = [OPPrefs shareMaxDimension];
    NSInteger index = 2;
    for (NSUInteger i = 0; i < values.count; i++) {
        if (values[i].integerValue == stored) { index = (NSInteger)i; break; }
    }
    [self op_sectionWithTitle:@"Sharing & Drag"
                       footer:@"Photos you share or drag are resized in the background to this size (JPEG; PNG for screenshots). 2048 px is sharp on iPad and keeps the share sheet instant. Choose Original for the untouched file. Videos are shared as the original file."];
    [self op_segmentRowTitle:@"Share Photo Size"
                         key:OPKeyShareMaxDimension
                       items:@[@"Original", @"1024", @"2048", @"4096"]
                    selected:index
                     enabled:YES
                      search:@"share drag size resolution original 1024 2048 4096"];
    [self op_endSection];
}

- (void)op_buildAboutSection {
    [self op_sectionWithTitle:@"About"
                       footer:@"The app, this Settings page and the SpringBoard tweak share preferences in com.nirab.orbisphotos. The app works fully when the tweak is not loaded."];
    [self op_statusRowTitle:@"Version" value:@"1.2.0" search:@"about version build"];
    [self op_buttonRowTitle:@"Open Orbis Photos" tag:1 search:@"open launch orbis photos app"];
    [self op_endSection];
}

- (UIView *)op_statusRowTitle:(NSString *)title value:(NSString *)value search:(NSString *)extra {
    UIView *row = [self op_rowContainer];
    UILabel *left = [self op_labelWithText:title
                                      font:[UIFont systemFontOfSize:15.0 weight:UIFontWeightMedium]
                                     color:[UIColor whiteColor]];
    UILabel *right = [self op_labelWithText:value
                                       font:[UIFont systemFontOfSize:13.5 weight:UIFontWeightRegular]
                                      color:[UIColor colorWithWhite:0.66 alpha:1.0]];
    right.textAlignment = NSTextAlignmentRight;
    [right setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [right setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [row addSubview:left];
    [row addSubview:right];
    [NSLayoutConstraint activateConstraints:@[
        [left.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:14.0],
        [left.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
        [left.topAnchor constraintGreaterThanOrEqualToAnchor:row.topAnchor constant:10.0],
        [right.leadingAnchor constraintGreaterThanOrEqualToAnchor:left.trailingAnchor constant:8.0],
        [right.trailingAnchor constraintEqualToAnchor:row.trailingAnchor constant:-14.0],
        [right.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
        [right.topAnchor constraintGreaterThanOrEqualToAnchor:row.topAnchor constant:10.0],
        [row.heightAnchor constraintGreaterThanOrEqualToConstant:50.0],
    ]];
    [self op_registerRow:row searchText:[NSString stringWithFormat:@"%@ %@ %@", title, value, extra ?: @""]];
    return row;
}
