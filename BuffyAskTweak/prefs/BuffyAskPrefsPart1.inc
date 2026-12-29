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
#import "../shared/BuffyAskMediaCore.h"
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

// One picked image or video of the compose screen (up to 50 per pick).
@interface BuffyAskMediaItem : NSObject
@property (nonatomic, copy) NSString *filePath;
@property (nonatomic, copy) NSString *filename;
@property (nonatomic, copy) NSString *mimeType;
@property (nonatomic, copy) NSString *summary;
@property (nonatomic, copy) NSString *uploadedURL;
@end

@implementation BuffyAskMediaItem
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
    UIStackView *_mediaListStack;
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
    NSMutableArray<BuffyAskMediaItem *> *_mediaItems;
    NSMutableArray<NSString *> *_loadFailures;     // "media failed: ..." lines of items that could not be loaded
    NSMutableArray<NSString *> *_uploadFailures;   // "media failed: ..." lines of items that failed to upload
    NSUInteger _pendingLoads;
    BOOL _composeBusy;
    BOOL _mediaLoading;
    NSUInteger _pickToken;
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
    _mediaItems = [NSMutableArray array];
    _loadFailures = [NSMutableArray array];
    _uploadFailures = [NSMutableArray array];
    [self buildInterface];
    [self loadSettings];
    [self refreshComposeControls];
    [self loadInstalledApps];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    for (BuffyAskMediaItem *item in _mediaItems) {
        if (item.filePath.length > 0) [[NSFileManager defaultManager] removeItemAtPath:item.filePath error:NULL];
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
    _scrollView = [[UIScrollView alloc] init];
    _scrollView.translatesAutoresizingMaskIntoConstraints = NO;
    _scrollView.alwaysBounceVertical = YES;
    _scrollView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    [self.view addSubview:_scrollView];
    // Keep the page above the keyboard and its shortcuts bar (undo / redo /
    // paste), so the media label, the status text and the Send button stay
    // visible and tappable while typing and right after a photo pick.
    [NSLayoutConstraint activateConstraints:@[
        [_scrollView.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [_scrollView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_scrollView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_scrollView.bottomAnchor constraintEqualToAnchor:self.view.keyboardLayoutGuide.topAnchor],
    ]];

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
    [stack addArrangedSubview:[self hintLabel:@"Send Buffy a message any time. It arrives as a GitHub issue in pt-inbox and wakes Buffy. You can add up to 50 images or videos at once."]];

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

    _pickButton = [self buttonWithTitle:@"Pick up to 50 images or videos from Photos" primary:NO action:@selector(pickTapped)];
    [stack addArrangedSubview:_pickButton];

    _mediaLabel = [self statusLabel];
    _mediaLabel.text = @"No media picked.";
    _mediaLabel.textColor = [UIColor secondaryLabelColor];
    [stack addArrangedSubview:_mediaLabel];

    _mediaListStack = [[UIStackView alloc] init];
    _mediaListStack.axis = UILayoutConstraintAxisVertical;
    _mediaListStack.spacing = 6.0;
    [stack addArrangedSubview:_mediaListStack];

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
    [stack addArrangedSubview:[self hintLabel:@"SpringBoard and Settings (this app) are protected and cannot be picked. Done (or the red close button when the menu opens as a window) closes the hijack menu. If the menu cannot load, the app opens normally."]];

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

