// BuffyAskPrefs.m
// Settings > BuffyAsk (PreferenceLoader bundle, rootless).
// One page with custom UIKit views: compose screen (text + image/video picker +
// Send), GitHub token/owner/repo with "Test connection", ntfy prompt topic,
// the "type your own reply" switch, and a Save button.
// Settings are stored in NSUserDefaults suite com.nirab.buffyasktweak, which the
// SpringBoard tweak reads.

#import <UIKit/UIKit.h>
#import <PhotosUI/PhotosUI.h>
#import "BuffyAskNet.h"

// Preferences.framework's list controller. Only UIViewController behavior is used.
@interface PSListController : UIViewController
@end

@interface BuffyAskPrefsListController : PSListController <PHPickerViewControllerDelegate, UITextViewDelegate>
@end

static NSString *BATrimmed(NSString *text) {
    return [text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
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
    [self buildInterface];
    [self loadSettings];
    [self refreshComposeControls];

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
    [_defaults synchronize];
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
        NSString *msg = [NSString stringWithFormat:@"Video is %.1f MB. The upload limit is 1 GB, so this video was not picked.", (double)size / (1024.0 * 1024.0)];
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
