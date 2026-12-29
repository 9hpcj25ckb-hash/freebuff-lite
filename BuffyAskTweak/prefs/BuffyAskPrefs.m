// BuffyAskPrefs.m
// Settings > BuffyAsk (PreferenceLoader bundle, rootless).
// One page with custom UIKit views: compose screen (text + image/video picker +
// Send), GitHub token/owner/repo with "Test connection", ntfy prompt topic,
// the "type your own reply" switch, app hijack (master switch + app picker),
// and a Save button.
// Settings are stored in NSUserDefaults suite com.nirab.buffyasktweak, which the
// SpringBoard tweak reads.
//
// The same controller is also shown by the SpringBoard tweak when a hijacked
// app is opened (see BuffyAskHijack.inc), so nothing here may assume it runs
// inside the Settings app.

#import <UIKit/UIKit.h>
#import <PhotosUI/PhotosUI.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import <dlfcn.h>
#import "../shared/BuffyAskHijackCore.h"
#import "BuffyAskNet.h"

// Preferences.framework's list controller. Only UIViewController behavior is used.
@interface PSListController : UIViewController
@end

// Private Launch Services classes. Reached through NSClassFromString so the
// bundle has no link-time dependency on MobileCoreServices.
@interface LSApplicationProxy : NSObject
- (NSString *)bundleIdentifier;
- (NSString *)localizedName;
- (NSString *)applicationType;
- (NSArray *)appTags;
@end

@interface LSApplicationWorkspace : NSObject
+ (instancetype)defaultWorkspace;
- (NSArray *)allInstalledApplications;
- (NSArray *)allApplications;
@end

// Private UIKit app icon lookup. Guarded with respondsToSelector at runtime.
@interface UIImage (BuffyAskApplicationIcon)
+ (UIImage *)_applicationIconImageForBundleIdentifier:(NSString *)bundleIdentifier format:(int)format scale:(CGFloat)scale;
@end

@interface BuffyAskAppItem : NSObject
@property (nonatomic, copy) NSString *bundleID;
@property (nonatomic, copy) NSString *name;
@property (nonatomic, assign) BOOL protectedBundle;
@property (nonatomic, weak) UISwitch *toggle;
@end

@implementation BuffyAskAppItem
@end

@interface BuffyAskAppSwitch : UISwitch
@property (nonatomic, copy) NSString *bundleID;
@end

@implementation BuffyAskAppSwitch
@end

@interface BuffyAskPrefsListController : PSListController <PHPickerViewControllerDelegate, UITextViewDelegate, UITextFieldDelegate>
@end

static NSString *BATrimmed(NSString *text) {
    return [text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
}

// LSApplicationWorkspace lives in MobileCoreServices. It is normally already
// loaded in Settings.
static void BAEnsureAppListFrameworkLoaded(void) {
    if (NSClassFromString(@"LSApplicationWorkspace") != nil) return;
    NSArray<NSString *> *paths = @[
        @"/System/Library/PrivateFrameworks/MobileCoreServices.framework/MobileCoreServices",
        @"/System/Library/Frameworks/MobileCoreServices.framework/MobileCoreServices",
        @"/var/jb/System/Library/PrivateFrameworks/MobileCoreServices.framework/MobileCoreServices",
    ];
    for (NSString *path in paths) {
        if (NSClassFromString(@"LSApplicationWorkspace") != nil) break;
        dlopen(path.UTF8String, RTLD_NOW | RTLD_GLOBAL);
    }
}

// Rounded tile with the first letter, used when the system icon is missing.
static UIImage *BAPlaceholderAppIcon(NSString *name) {
    UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat defaultFormat];
    format.opaque = NO;
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(32.0, 32.0) format:format];
    return [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
        UIBezierPath *path = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(0.0, 0.0, 32.0, 32.0) cornerRadius:7.0];
        [[UIColor tertiarySystemFillColor] setFill];
        [path fill];
        NSString *letter = @"?";
        if (name.length > 0) {
            NSRange first = [name rangeOfComposedCharacterSequenceAtIndex:0];
            letter = [[name substringWithRange:first] uppercaseString];
        }
        NSDictionary<NSAttributedStringKey, id> *attrs = @{
            NSFontAttributeName: [UIFont systemFontOfSize:15.0 weight:UIFontWeightSemibold],
            NSForegroundColorAttributeName: [UIColor secondaryLabelColor],
        };
        CGSize size = [letter sizeWithAttributes:attrs];
        [letter drawAtPoint:CGPointMake((32.0 - size.width) / 2.0, (32.0 - size.height) / 2.0) withAttributes:attrs];
    }];
}

// Real app icon through UIKit's private lookup; placeholder if it is missing.
static UIImage *BAApplicationIcon(NSString *bundleID, NSString *name) {
    UIImage *icon = nil;
    @try {
        SEL selector = NSSelectorFromString(@"_applicationIconImageForBundleIdentifier:format:scale:");
        if (bundleID.length > 0 && [UIImage respondsToSelector:selector]) {
            icon = [UIImage _applicationIconImageForBundleIdentifier:bundleID format:10 scale:UIScreen.mainScreen.scale];
        }
    } @catch (NSException *exception) {
        icon = nil;
    }
    if (icon == nil) icon = BAPlaceholderAppIcon(name);
    return icon;
}

@implementation BuffyAskPrefsListController {
    UIScrollView *_scrollView;

    UITextView *_composeView;
    UILabel *_composePlaceholder;
    UIButton *_pickButton;
    UILabel *_mediaLabel;
    UIButton *_sendButton;
    UIActivityIndicatorView *_composeSpinner;
    UILabel *_composeStatusLabel;

    UITextField *_tokenField;
    UITextField *_ownerField;
    UITextField *_repoField;
    UIButton *_testButton;
    UIActivityIndicatorView *_testSpinner;
    UILabel *_testStatusLabel;

    UITextField *_topicField;
    UISwitch *_replySwitch;
    UIButton *_saveButton;
    UILabel *_saveStatusLabel;

    UISwitch *_hijackSwitch;
    UITextField *_appSearchField;
    UIStackView *_appListStack;
    UILabel *_appListStatusLabel;
    NSMutableArray<BuffyAskAppItem *> *_allApps;
    NSMutableArray<BuffyAskAppItem *> *_filteredApps;
    NSMutableSet<NSString *> *_hijackedIDs;
    NSMutableDictionary<NSString *, UIImage *> *_appIconCache;
    BOOL _appsLoaded;
    BOOL _appsLoading;

    NSUserDefaults *_defaults;
    NSURL *_mediaFileURL;
    NSString *_mediaFilename;
    NSString *_mediaMIME;
    NSString *_uploadedURL;
    BOOL _composeBusy;
    BOOL _testBusy;
}

#pragma mark - Lifecycle

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"BuffyAsk";
    self.view.backgroundColor = [UIColor systemGroupedBackgroundColor];
    _defaults = [[NSUserDefaults alloc] initWithSuiteName:BA_DEFAULTS_SUITE];
    _hijackedIDs = [NSMutableSet set];
    _appIconCache = [NSMutableDictionary dictionary];
    [self buildInterface];
    [self loadSettings];
    [self refreshComposeControls];
    [self loadInstalledApps];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(keyboardWillChange:)
                                                 name:UIKeyboardWillChangeFrameNotification
                                               object:nil];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    if (_mediaFileURL) {
        [[NSFileManager defaultManager] removeItemAtURL:_mediaFileURL error:NULL];
    }
}

// Keep the list controller's table empty: this page is drawn by buildInterface.
- (NSArray *)specifiers {
    return @[];
}

#pragma mark - UI helpers

- (UILabel *)headerLabel:(NSString *)text {
    UILabel *label = [[UILabel alloc] init];
    label.text = text;
    label.font = [UIFont preferredFontForTextStyle:UIFontTextStyleHeadline];
    label.numberOfLines = 0;
    return label;
}

- (UILabel *)hintLabel:(NSString *)text {
    UILabel *label = [[UILabel alloc] init];
    label.text = text;
    label.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    label.textColor = [UIColor secondaryLabelColor];
    label.numberOfLines = 0;
    return label;
}

- (UILabel *)fieldLabel:(NSString *)text {
    UILabel *label = [[UILabel alloc] init];
    label.text = text;
    label.font = [UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];
    label.textColor = [UIColor secondaryLabelColor];
    label.numberOfLines = 0;
    return label;
}

- (UILabel *)statusLabel {
    UILabel *label = [[UILabel alloc] init];
    label.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    label.textColor = [UIColor labelColor];
    label.numberOfLines = 0;
    return label;
}

- (UITextField *)textFieldWithPlaceholder:(NSString *)placeholder secure:(BOOL)secure {
    UITextField *field = [[UITextField alloc] init];
    field.placeholder = placeholder;
    field.secureTextEntry = secure;
    field.borderStyle = UITextBorderStyleRoundedRect;
    field.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    field.adjustsFontForContentSizeCategory = YES;
    field.autocorrectionType = UITextAutocorrectionTypeNo;
    field.autocapitalizationType = UITextAutocapitalizationTypeNone;
    field.spellCheckingType = UITextSpellCheckingTypeNo;
    field.clearButtonMode = UITextFieldViewModeWhileEditing;
    field.returnKeyType = UIReturnKeyDone;
    [field.heightAnchor constraintGreaterThanOrEqualToConstant:38.0].active = YES;
    return field;
}

- (UIStackView *)labeledField:(NSString *)title field:(UITextField *)field {
    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[ [self fieldLabel:title], field ]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 4.0;
    return stack;
}

- (UIButton *)buttonWithTitle:(NSString *)title primary:(BOOL)primary action:(SEL)action {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    UIButtonConfiguration *config = primary ? [UIButtonConfiguration filledButtonConfiguration] : [UIButtonConfiguration grayButtonConfiguration];
    config.title = title;
    config.cornerStyle = UIButtonConfigurationCornerStyleMedium;
    config.titleTextAttributesTransformer = ^NSDictionary<NSAttributedStringKey, id> *(NSDictionary<NSAttributedStringKey, id> *incoming) {
        NSMutableDictionary<NSAttributedStringKey, id> *out = [incoming mutableCopy];
        out[NSFontAttributeName] = [UIFont preferredFontForTextStyle:UIFontTextStyleHeadline];
        return out;
    };
    button.configuration = config;
    [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    [button.heightAnchor constraintGreaterThanOrEqualToConstant:44.0].active = YES;
    return button;
}

- (UIActivityIndicatorView *)spinner {
    UIActivityIndicatorView *spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
    spinner.hidesWhenStopped = YES;
    return spinner;
}

- (UIStackView *)statusRowWithSpinner:(UIActivityIndicatorView *)spinner label:(UILabel *)label {
    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[ spinner, label ]];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.alignment = UIStackViewAlignmentTop;
    row.spacing = 8.0;
    return row;
}

- (void)setStatusLabel:(UILabel *)label text:(NSString *)text error:(BOOL)isError {
    label.text = text;
    label.textColor = isError ? [UIColor systemRedColor] : [UIColor labelColor];
}

#pragma mark - Interface

- (void)buildInterface {
    _scrollView = [[UIScrollView alloc] initWithFrame:self.view.bounds];
    _scrollView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _scrollView.alwaysBounceVertical = YES;
    _scrollView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    [self.view addSubview:_scrollView];

    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(dismissKeyboard)];
    tap.cancelsTouchesInView = NO;
    [_scrollView addGestureRecognizer:tap];

    UIStackView *stack = [[UIStackView alloc] init];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 12.0;
    stack.layoutMargins = UIEdgeInsetsMake(16.0, 16.0, 32.0, 16.0);
    stack.layoutMarginsRelativeArrangement = YES;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [_scrollView addSubview:stack];

    [NSLayoutConstraint activateConstraints:@[
        [stack.topAnchor constraintEqualToAnchor:_scrollView.contentLayoutGuide.topAnchor],
        [stack.leadingAnchor constraintEqualToAnchor:_scrollView.contentLayoutGuide.leadingAnchor],
        [stack.trailingAnchor constraintEqualToAnchor:_scrollView.contentLayoutGuide.trailingAnchor],
        [stack.bottomAnchor constraintEqualToAnchor:_scrollView.contentLayoutGuide.bottomAnchor],
        [stack.widthAnchor constraintEqualToAnchor:_scrollView.frameLayoutGuide.widthAnchor],
    ]];

    // ---- Compose ----
    [stack addArrangedSubview:[self headerLabel:@"Message Buffy"]];
    [stack addArrangedSubview:[self hintLabel:@"Send Buffy a message any time. It arrives as a GitHub issue in pt-inbox and wakes Buffy. You can add one image or video."]];

    _composeView = [[UITextView alloc] init];
    _composeView.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    _composeView.adjustsFontForContentSizeCategory = YES;
    _composeView.backgroundColor = [UIColor secondarySystemBackgroundColor];
    _composeView.textColor = [UIColor labelColor];
    _composeView.layer.cornerRadius = 10.0;
    _composeView.layer.borderWidth = 1.0;
    _composeView.layer.borderColor = [UIColor separatorColor].CGColor;
    _composeView.textContainerInset = UIEdgeInsetsMake(10.0, 8.0, 10.0, 8.0);
    _composeView.delegate = self;
    _composeView.translatesAutoresizingMaskIntoConstraints = NO;
    [_composeView.heightAnchor constraintEqualToConstant:120.0].active = YES;
    [stack addArrangedSubview:_composeView];

    _composePlaceholder = [[UILabel alloc] init];
    _composePlaceholder.text = @"Type your message...";
    _composePlaceholder.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    _composePlaceholder.textColor = [UIColor placeholderTextColor];
    _composePlaceholder.userInteractionEnabled = NO;
    _composePlaceholder.translatesAutoresizingMaskIntoConstraints = NO;
    [_composeView addSubview:_composePlaceholder];
    [NSLayoutConstraint activateConstraints:@[
        [_composePlaceholder.leadingAnchor constraintEqualToAnchor:_composeView.leadingAnchor constant:13.0],
        [_composePlaceholder.topAnchor constraintEqualToAnchor:_composeView.topAnchor constant:10.0],
    ]];

    _pickButton = [self buttonWithTitle:@"Pick image or video from Photos" primary:NO action:@selector(pickTapped)];
    [stack addArrangedSubview:_pickButton];

    _mediaLabel = [self statusLabel];
    _mediaLabel.text = @"No media picked.";
    _mediaLabel.textColor = [UIColor secondaryLabelColor];
    [stack addArrangedSubview:_mediaLabel];

    _sendButton = [self buttonWithTitle:@"Send to Buffy" primary:YES action:@selector(sendTapped)];
    [stack addArrangedSubview:_sendButton];

    _composeSpinner = [self spinner];
    _composeStatusLabel = [self statusLabel];
    [stack addArrangedSubview:[self statusRowWithSpinner:_composeSpinner label:_composeStatusLabel]];

    // ---- GitHub ----
    [stack addArrangedSubview:[self headerLabel:@"GitHub wake-up (pt-inbox)"]];
    [stack addArrangedSubview:[self hintLabel:@"Typed replies and Send create an issue in this repo. A GitHub alert on new issues wakes Buffy. Make a fine-grained token for this repo with Issues: Read and write, then paste it here."]];

    _tokenField = [self textFieldWithPlaceholder:@"github_pat_..." secure:YES];
    [stack addArrangedSubview:[self labeledField:@"Token (secure field)" field:_tokenField]];
    _ownerField = [self textFieldWithPlaceholder:BA_DEFAULT_GITHUB_OWNER secure:NO];
    [stack addArrangedSubview:[self labeledField:@"Owner" field:_ownerField]];
    _repoField = [self textFieldWithPlaceholder:BA_DEFAULT_GITHUB_REPO secure:NO];
    [stack addArrangedSubview:[self labeledField:@"Repo" field:_repoField]];

    _testButton = [self buttonWithTitle:@"Test connection" primary:NO action:@selector(testTapped)];
    [stack addArrangedSubview:_testButton];

    _testSpinner = [self spinner];
    _testStatusLabel = [self statusLabel];
    [stack addArrangedSubview:[self statusRowWithSpinner:_testSpinner label:_testStatusLabel]];

    // ---- Prompts ----
    [stack addArrangedSubview:[self headerLabel:@"Popups"]];
    _topicField = [self textFieldWithPlaceholder:BA_DEFAULT_PROMPT_TOPIC secure:NO];
    [stack addArrangedSubview:[self labeledField:@"ntfy prompt topic" field:_topicField]];

    _replySwitch = [[UISwitch alloc] init];
    _replySwitch.on = YES;
    [_replySwitch setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [_replySwitch setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    UILabel *switchLabel = [self fieldLabel:@"Show \"Type your own reply\" box in popups"];
    UIStackView *switchRow = [[UIStackView alloc] initWithArrangedSubviews:@[ switchLabel, _replySwitch ]];
    switchRow.axis = UILayoutConstraintAxisHorizontal;
    switchRow.alignment = UIStackViewAlignmentCenter;
    switchRow.spacing = 12.0;
    [stack addArrangedSubview:switchRow];
    [stack addArrangedSubview:[self hintLabel:@"This is the default. A prompt JSON with \"input\": true always shows the reply box, and \"input\": false hides it."]];

    // ---- App hijack ----
    [stack addArrangedSubview:[self headerLabel:@"App hijack"]];
    [stack addArrangedSubview:[self hintLabel:@"When this is on, opening a chosen app shows this BuffyAsk screen instead of the app. Apps you do not choose open as usual."]];

    _hijackSwitch = [[UISwitch alloc] init];
    [_hijackSwitch addTarget:self action:@selector(hijackMasterChanged:) forControlEvents:UIControlEventValueChanged];
    [_hijackSwitch setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [_hijackSwitch setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    UILabel *hijackSwitchLabel = [self fieldLabel:@"Turn on app hijack"];
    UIStackView *hijackSwitchRow = [[UIStackView alloc] initWithArrangedSubviews:@[ hijackSwitchLabel, _hijackSwitch ]];
    hijackSwitchRow.axis = UILayoutConstraintAxisHorizontal;
    hijackSwitchRow.alignment = UIStackViewAlignmentCenter;
    hijackSwitchRow.spacing = 12.0;
    [stack addArrangedSubview:hijackSwitchRow];
    [stack addArrangedSubview:[self hintLabel:@"SpringBoard and Settings (this app) are protected and cannot be picked. The Done button closes the hijack menu. If the menu cannot load, the app opens normally."]];

    [stack addArrangedSubview:[self headerLabel:@"Apps"]];
    _appListStatusLabel = [self hintLabel:@"Loading installed apps..."];
    [stack addArrangedSubview:_appListStatusLabel];

    _appSearchField = [self textFieldWithPlaceholder:@"Search apps" secure:NO];
    _appSearchField.autocapitalizationType = UITextAutocapitalizationTypeNone;
    _appSearchField.autocorrectionType = UITextAutocorrectionTypeNo;
    _appSearchField.spellCheckingType = UITextSpellCheckingTypeNo;
    _appSearchField.clearButtonMode = UITextFieldViewModeAlways;
    _appSearchField.returnKeyType = UIReturnKeyDone;
    _appSearchField.delegate = self;
    [_appSearchField addTarget:self action:@selector(appSearchChanged:) forControlEvents:UIControlEventEditingChanged];
    [stack addArrangedSubview:_appSearchField];

    _appListStack = [[UIStackView alloc] init];
    _appListStack.axis = UILayoutConstraintAxisVertical;
    _appListStack.spacing = 6.0;
    [stack addArrangedSubview:_appListStack];

    _saveButton = [self buttonWithTitle:@"Save settings" primary:NO action:@selector(saveTapped)];
    [stack addArrangedSubview:_saveButton];
    _saveStatusLabel = [self statusLabel];
    [stack addArrangedSubview:_saveStatusLabel];

    [stack addArrangedSubview:[self hintLabel:@"Changes save to the tweak settings. New popups use the token, repo and switch at once. A new prompt topic starts within 20 seconds. No respring is needed."]];
}

#pragma mark - Settings load/save

- (void)loadSettings {
    _tokenField.text = [_defaults stringForKey:BA_PREF_GITHUB_TOKEN] ?: @"";
    NSString *owner = [_defaults stringForKey:BA_PREF_GITHUB_OWNER];
    _ownerField.text = owner.length > 0 ? owner : BA_DEFAULT_GITHUB_OWNER;
    NSString *repo = [_defaults stringForKey:BA_PREF_GITHUB_REPO];
    _repoField.text = repo.length > 0 ? repo : BA_DEFAULT_GITHUB_REPO;
    NSString *topic = [_defaults stringForKey:BA_PREF_PROMPT_TOPIC];
    _topicField.text = topic.length > 0 ? topic : BA_DEFAULT_PROMPT_TOPIC;
    id stored = [_defaults objectForKey:BA_PREF_SHOW_REPLY_BOX];
    _replySwitch.on = [stored isKindOfClass:[NSNumber class]] ? [(NSNumber *)stored boolValue] : YES;
    id hijackStored = [_defaults objectForKey:BA_PREF_HIJACK_ENABLED];
    _hijackSwitch.on = [hijackStored isKindOfClass:[NSNumber class]] ? [(NSNumber *)hijackStored boolValue] : NO;
    [_hijackedIDs removeAllObjects];
    id storedApps = [_defaults objectForKey:BA_PREF_HIJACKED_APPS];
    if ([storedApps isKindOfClass:[NSArray class]]) {
        for (id item in (NSArray *)storedApps) {
            if ([item isKindOfClass:[NSString class]] && [(NSString *)item length] > 0) {
                [_hijackedIDs addObject:item];
            }
        }
    }
    [self updateHijackSwitchStates];
}

- (void)saveSettings {
    NSString *token = BATrimmed(_tokenField.text ?: @"");
    NSString *owner = BATrimmed(_ownerField.text ?: @"");
    NSString *repo = BATrimmed(_repoField.text ?: @"");
    NSString *topic = BATrimmed(_topicField.text ?: @"");
    if (owner.length == 0) owner = BA_DEFAULT_GITHUB_OWNER;
    if (repo.length == 0) repo = BA_DEFAULT_GITHUB_REPO;
    if (topic.length == 0) topic = BA_DEFAULT_PROMPT_TOPIC;
    _ownerField.text = owner;
    _repoField.text = repo;
    _topicField.text = topic;

    if (!_defaults) _defaults = [[NSUserDefaults alloc] initWithSuiteName:BA_DEFAULTS_SUITE];
    [_defaults setObject:token forKey:BA_PREF_GITHUB_TOKEN];
    [_defaults setObject:owner forKey:BA_PREF_GITHUB_OWNER];
    [_defaults setObject:repo forKey:BA_PREF_GITHUB_REPO];
    [_defaults setObject:topic forKey:BA_PREF_PROMPT_TOPIC];
    [_defaults setBool:_replySwitch.isOn forKey:BA_PREF_SHOW_REPLY_BOX];
    [self persistHijackSettings];
}

- (void)saveTapped {
    [self.view endEditing:YES];
    [self saveSettings];
    [self setStatusLabel:_saveStatusLabel text:@"Saved." error:NO];
}

- (void)dismissKeyboard {
    [self.view endEditing:YES];
}

- (void)keyboardWillChange:(NSNotification *)notification {
    CGRect endFrame = [notification.userInfo[UIKeyboardFrameEndUserInfoKey] CGRectValue];
    CGRect inView = [self.view convertRect:endFrame fromView:nil];
    CGFloat overlap = MAX(0.0, CGRectGetMaxY(self.view.bounds) - CGRectGetMinY(inView));
    _scrollView.contentInset = UIEdgeInsetsMake(0.0, 0.0, overlap, 0.0);
    _scrollView.scrollIndicatorInsets = _scrollView.contentInset;
}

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

- (void)refreshComposeControls {
    NSString *text = BATrimmed(_composeView.text ?: @"");
    _composePlaceholder.hidden = (_composeView.text.length > 0);
    _sendButton.enabled = !_composeBusy && (text.length > 0 || _mediaFileURL != nil);
    _pickButton.enabled = !_composeBusy;
    _sendButton.alpha = _sendButton.enabled ? 1.0 : 0.5;
    _pickButton.alpha = _pickButton.enabled ? 1.0 : 0.5;
}

- (void)setComposeBusy:(BOOL)busy {
    _composeBusy = busy;
    if (busy) {
        [_composeSpinner startAnimating];
    } else {
        [_composeSpinner stopAnimating];
    }
    [self refreshComposeControls];
}

- (void)textViewDidChange:(UITextView *)textView {
    [self refreshComposeControls];
}

- (void)clearPickedMedia {
    if (_mediaFileURL) {
        [[NSFileManager defaultManager] removeItemAtURL:_mediaFileURL error:NULL];
    }
    _mediaFileURL = nil;
    _mediaFilename = nil;
    _mediaMIME = nil;
    _uploadedURL = nil;
    _mediaLabel.text = @"No media picked.";
    _mediaLabel.textColor = [UIColor secondaryLabelColor];
    [self refreshComposeControls];
}

#pragma mark - Picking media

- (void)pickTapped {
    [self.view endEditing:YES];
    if (_composeBusy) return;
    PHPickerConfiguration *config = [[PHPickerConfiguration alloc] init];
    config.filter = [PHPickerFilter anyFilterMatchingSubfilters:@[ [PHPickerFilter imagesFilter], [PHPickerFilter videosFilter] ]];
    config.selectionLimit = 1;
    PHPickerViewController *picker = [[PHPickerViewController alloc] initWithConfiguration:config];
    picker.delegate = self;
    [self presentViewController:picker animated:YES completion:nil];
}

- (void)picker:(PHPickerViewController *)picker didFinishPicking:(NSArray<PHPickerResult *> *)results {
    [picker dismissViewControllerAnimated:YES completion:nil];
    if (_composeBusy) return;
    if (results.count == 0) return;
    NSItemProvider *provider = results.firstObject.itemProvider;
    NSString *suggested = provider.suggestedName;

    if ([provider hasItemConformingToTypeIdentifier:@"public.image"]) {
        [self setStatusLabel:_composeStatusLabel text:@"Loading image..." error:NO];
        __weak typeof(self) weakSelf = self;
        [provider loadDataRepresentationForTypeIdentifier:@"public.image" completionHandler:^(NSData *data, NSError *error) {
            dispatch_async(dispatch_get_main_queue(), ^{
                BuffyAskPrefsListController *strongSelf = weakSelf;
                if (!strongSelf) return;
                [strongSelf ingestImageData:data error:error suggestedName:suggested];
            });
        }];
    } else if ([provider hasItemConformingToTypeIdentifier:@"public.movie"]) {
        [self setStatusLabel:_composeStatusLabel text:@"Loading video..." error:NO];
        __weak typeof(self) weakSelf = self;
        [provider loadFileRepresentationForTypeIdentifier:@"public.movie" completionHandler:^(NSURL *url, NSError *error) {
            // The provider removes the file when this handler returns, so copy it now.
            NSString *destPath = nil;
            NSError *copyError = nil;
            if (url) {
                NSString *ext = url.pathExtension.length > 0 ? url.pathExtension.lowercaseString : @"mov";
                destPath = [NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"buffyask-video-%@.%@", [NSUUID UUID].UUIDString, ext]];
                if (![[NSFileManager defaultManager] copyItemAtURL:url toURL:[NSURL fileURLWithPath:destPath] error:&copyError]) {
                    [[NSFileManager defaultManager] removeItemAtPath:destPath error:NULL];
                    destPath = nil;
                }
            }
            dispatch_async(dispatch_get_main_queue(), ^{
                BuffyAskPrefsListController *strongSelf = weakSelf;
                if (!strongSelf) {
                    if (destPath) [[NSFileManager defaultManager] removeItemAtPath:destPath error:NULL];
                    return;
                }
                if (error || !destPath) {
                    NSString *message = error.localizedDescription ?: copyError.localizedDescription ?: @"Could not load that video.";
                    [strongSelf setStatusLabel:strongSelf->_composeStatusLabel text:message error:YES];
                    return;
                }
                [strongSelf ingestVideoAtPath:destPath suggestedName:suggested];
            });
        }];
    } else {
        [self setStatusLabel:_composeStatusLabel text:@"That item is not an image or video." error:YES];
    }
}

// Decides JPEG/PNG/GIF as is, converts HEIC and other photo formats to JPEG.
- (void)ingestImageData:(NSData *)data error:(NSError *)error suggestedName:(NSString *)suggested {
    if (error || data.length == 0) {
        [self setStatusLabel:_composeStatusLabel text:(error.localizedDescription ?: @"Could not load that image.") error:YES];
        return;
    }
    [self setStatusLabel:_composeStatusLabel text:@"Preparing image..." error:NO];
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        const unsigned char *bytes = (const unsigned char *)data.bytes;
        NSUInteger len = data.length;
        BOOL isJPEG = (len > 3 && bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF);
        BOOL isPNG = (len > 8 && bytes[0] == 0x89 && bytes[1] == 0x50 && bytes[2] == 0x4E && bytes[3] == 0x47);
        BOOL isGIF = (len > 6 && bytes[0] == 'G' && bytes[1] == 'I' && bytes[2] == 'F' && bytes[3] == '8');
        NSData *outData = data;
        NSString *ext = isJPEG ? @"jpg" : (isPNG ? @"png" : (isGIF ? @"gif" : nil));
        NSString *mime = isJPEG ? @"image/jpeg" : (isPNG ? @"image/png" : (isGIF ? @"image/gif" : nil));
        if (!ext) {
            // HEIC/HEIF and other formats: convert to JPEG.
            UIImage *image = [UIImage imageWithData:data];
            outData = image ? UIImageJPEGRepresentation(image, 0.9) : nil;
            ext = @"jpg";
            mime = @"image/jpeg";
        }
        NSString *base = [[suggested ?: @"photo" lastPathComponent] stringByDeletingPathExtension];
        if (base.length == 0) base = @"photo";
        NSString *filename = [NSString stringWithFormat:@"%@.%@", base, ext];
        NSString *tmpPath = [NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"buffyask-media-%@.%@", [NSUUID UUID].UUIDString, ext]];
        BOOL written = outData.length > 0 && [outData writeToFile:tmpPath atomically:YES];
        dispatch_async(dispatch_get_main_queue(), ^{
            BuffyAskPrefsListController *strongSelf = weakSelf;
            if (!strongSelf) {
                if (written) [[NSFileManager defaultManager] removeItemAtPath:tmpPath error:NULL];
                return;
            }
            if (!written) {
                [strongSelf setStatusLabel:strongSelf->_composeStatusLabel text:@"Could not prepare that image (out of memory or disk space)." error:YES];
                return;
            }
            double mb = (double)outData.length / (1024.0 * 1024.0);
            NSString *kind = [ext isEqualToString:@"jpg"] ? @"Image (sent as JPEG)" : @"Image";
            NSString *summary = [NSString stringWithFormat:@"%@: %@ (%.2f MB)", kind, filename, mb];
            [strongSelf adoptMediaAtPath:tmpPath filename:filename mime:mime summary:summary];
        });
    });
}

- (void)ingestVideoAtPath:(NSString *)path suggestedName:(NSString *)suggested {
    NSDictionary *attrs = [[NSFileManager defaultManager] attributesOfItemAtPath:path error:NULL];
    unsigned long long size = [(NSNumber *)attrs[NSFileSize] unsignedLongLongValue];
    if (size == 0) {
        [[NSFileManager defaultManager] removeItemAtPath:path error:NULL];
        [self setStatusLabel:_composeStatusLabel text:@"That video is empty." error:YES];
        return;
    }
    if (size > BA_LITTERBOX_MAX_BYTES) {
        [[NSFileManager defaultManager] removeItemAtPath:path error:NULL];
        double limMB = (double)BA_LITTERBOX_MAX_BYTES / (1024.0 * 1024.0);
        NSString *msg = [NSString stringWithFormat:@"Video is %.1f MB. The upload limit is %.0f MB, so this video was not picked.", (double)size / (1024.0 * 1024.0), limMB];
        [self setStatusLabel:_composeStatusLabel text:msg error:YES];
        return;
    }
    NSString *ext = path.pathExtension.length > 0 ? path.pathExtension.lowercaseString : @"mov";
    NSString *mime = @"video/quicktime";
    if ([ext isEqualToString:@"mp4"] || [ext isEqualToString:@"m4v"]) mime = @"video/mp4";
    NSString *base = [[suggested ?: @"video" lastPathComponent] stringByDeletingPathExtension];
    if (base.length == 0) base = @"video";
    NSString *filename = [NSString stringWithFormat:@"%@.%@", base, ext];
    double mb = (double)size / (1024.0 * 1024.0);
    NSString *summary = [NSString stringWithFormat:@"Video: %@ (%.1f MB)", filename, mb];
    if (size > BA_CATBOX_MAX_BYTES) {
        summary = [summary stringByAppendingString:@" - over 200 MB: only litterbox (72h) will be tried."];
    }
    [self adoptMediaAtPath:path filename:filename mime:mime summary:summary];
}

- (void)adoptMediaAtPath:(NSString *)path filename:(NSString *)filename mime:(NSString *)mime summary:(NSString *)summary {
    if (_mediaFileURL) {
        [[NSFileManager defaultManager] removeItemAtURL:_mediaFileURL error:NULL];
    }
    _mediaFileURL = [NSURL fileURLWithPath:path];
    _mediaFilename = [filename copy];
    _mediaMIME = [mime copy];
    _uploadedURL = nil;
    _mediaLabel.text = summary;
    _mediaLabel.textColor = [UIColor labelColor];
    [self setStatusLabel:_composeStatusLabel text:@"Media ready. Tap Send to Buffy." error:NO];
    [self refreshComposeControls];
}

#pragma mark - Sending

- (void)sendTapped {
    [self.view endEditing:YES];
    if (_composeBusy) return;
    [self saveSettings];

    NSString *token = BATrimmed(_tokenField.text ?: @"");
    NSString *text = BATrimmed(_composeView.text ?: @"");
    if (text.length == 0 && !_mediaFileURL) {
        [self setStatusLabel:_composeStatusLabel text:@"Type a message or pick an image or video first." error:YES];
        return;
    }
    if (token.length == 0) {
        [self setStatusLabel:_composeStatusLabel text:@"No GitHub token. Paste a token in the GitHub section, tap Test connection, then Send." error:YES];
        return;
    }

    [self setComposeBusy:YES];
    if (_mediaFileURL && _uploadedURL.length == 0) {
        NSString *path = _mediaFileURL.path;
        NSString *filename = _mediaFilename ?: @"file";
        NSString *mime = _mediaMIME ?: @"application/octet-stream";
        __weak typeof(self) weakSelf = self;
        BAUploadMedia(path, filename, mime, ^(NSString *message) {
            BuffyAskPrefsListController *strongSelf = weakSelf;
            if (!strongSelf) return;
            [strongSelf setStatusLabel:strongSelf->_composeStatusLabel text:message error:NO];
        }, ^(BOOL ok, NSString *url, BOOL permanent, NSString *errorMessage) {
            BuffyAskPrefsListController *strongSelf = weakSelf;
            if (!strongSelf) return;
            if (!ok) {
                [strongSelf setStatusLabel:strongSelf->_composeStatusLabel text:(errorMessage ?: @"Upload failed.") error:YES];
                [strongSelf setComposeBusy:NO];
                return;
            }
            strongSelf->_uploadedURL = [url copy];
            [strongSelf createIssueForText:text mediaURL:url token:token];
        });
    } else {
        [self createIssueForText:text mediaURL:_uploadedURL token:token];
    }
}

- (void)createIssueForText:(NSString *)text mediaURL:(NSString *)mediaURL token:(NSString *)token {
    if (_composeBusy == NO) [self setComposeBusy:YES];
    NSString *owner = BATrimmed(_ownerField.text ?: @"");
    NSString *repo = BATrimmed(_repoField.text ?: @"");
    if (owner.length == 0) owner = BA_DEFAULT_GITHUB_OWNER;
    if (repo.length == 0) repo = BA_DEFAULT_GITHUB_REPO;
    [self setStatusLabel:_composeStatusLabel text:[NSString stringWithFormat:@"Creating GitHub issue in %@/%@...", owner, repo] error:NO];

    NSString *body = BAGitHubIssueBody(@"from: pt compose", text, mediaURL.length > 0 ? @[ mediaURL ] : nil);
    NSString *title = BAGitHubIssueTitle(text, mediaURL.length > 0 ? @"media" : @"message");
    __weak typeof(self) weakSelf = self;
    BAGitHubCreateIssue(token, owner, repo, title, body, ^(BOOL ok, NSString *issueURL, NSString *errorMessage) {
        BuffyAskPrefsListController *strongSelf = weakSelf;
        if (!strongSelf) return;
        if (ok) {
            NSMutableString *message = [NSMutableString stringWithString:@"Sent to Buffy."];
            if (issueURL.length > 0) [message appendFormat:@"\nIssue: %@", issueURL];
            if (mediaURL.length > 0) [message appendFormat:@"\nMedia link: %@", mediaURL];
            [strongSelf setStatusLabel:strongSelf->_composeStatusLabel text:message error:NO];
            strongSelf->_composeView.text = @"";
            [strongSelf clearPickedMedia];
            [strongSelf setComposeBusy:NO];
            [strongSelf textViewDidChange:strongSelf->_composeView];
        } else {
            NSMutableString *message = [NSMutableString stringWithFormat:@"Not sent: %@", errorMessage ?: @"unknown error"];
            if (mediaURL.length > 0) [message appendFormat:@"\nMedia was uploaded: %@", mediaURL];
            [strongSelf setStatusLabel:strongSelf->_composeStatusLabel text:message error:YES];
            [strongSelf setComposeBusy:NO];
        }
    });
}

#pragma mark - GitHub test

- (void)testTapped {
    [self.view endEditing:YES];
    if (_testBusy) return;
    [self saveSettings];
    _testBusy = YES;
    _testButton.enabled = NO;
    _testButton.alpha = 0.5;
    [_testSpinner startAnimating];
    [self setStatusLabel:_testStatusLabel text:@"Checking GitHub..." error:NO];

    NSString *token = BATrimmed(_tokenField.text ?: @"");
    NSString *owner = BATrimmed(_ownerField.text ?: @"");
    NSString *repo = BATrimmed(_repoField.text ?: @"");
    __weak typeof(self) weakSelf = self;
    BAGitHubTestConnection(token, owner, repo, ^(BOOL ok, NSString *message) {
        BuffyAskPrefsListController *strongSelf = weakSelf;
        if (!strongSelf) return;
        strongSelf->_testBusy = NO;
        strongSelf->_testButton.enabled = YES;
        strongSelf->_testButton.alpha = 1.0;
        [strongSelf->_testSpinner stopAnimating];
        [strongSelf setStatusLabel:strongSelf->_testStatusLabel text:message error:!ok];
    });
}

@end
