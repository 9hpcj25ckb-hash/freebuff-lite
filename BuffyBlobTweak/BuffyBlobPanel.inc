#pragma mark - Blob panel view

static UIColor *BBAccentColor(void) {
    return [UIColor colorWithRed:0.24 green:0.47 blue:0.96 alpha:1.0];
}

static UIColor *BBPillIdleColor(void) {
    return [UIColor colorWithWhite:1.0 alpha:0.13];
}

@interface BuffyBlobTextField : UITextField
@property (nonatomic, assign) UIEdgeInsets textInsets;
@end

@implementation BuffyBlobTextField
- (CGRect)textRectForBounds:(CGRect)bounds {
    return [super textRectForBounds:UIEdgeInsetsInsetRect(bounds, self.textInsets)];
}
- (CGRect)editingRectForBounds:(CGRect)bounds {
    return [super editingRectForBounds:UIEdgeInsetsInsetRect(bounds, self.textInsets)];
}
- (CGRect)placeholderRectForBounds:(CGRect)bounds {
    return [super placeholderRectForBounds:UIEdgeInsetsInsetRect(bounds, self.textInsets)];
}
@end

@interface BuffyBlobPanelView : UIView <UITextFieldDelegate>
@property (nonatomic, copy) void (^onSend)(NSString *text);
@property (nonatomic, copy) void (^onAppTap)(BuffyBlobShortcut *shortcut);
@property (nonatomic, copy) void (^onBrightnessTap)(void);
@property (nonatomic, copy) void (^onDNDTap)(void);
@property (nonatomic, copy) void (^onVolumeTap)(void);
@property (nonatomic, copy) void (^onTalkTap)(void);
- (void)setShowsInlineChat:(BOOL)inlineChat;
- (void)setReplyText:(NSString *)text;
- (void)setStatusText:(NSString *)text;
- (void)setShortcuts:(NSArray<BuffyBlobShortcut *> *)shortcuts;
- (void)setBrightnessActive:(BOOL)active title:(NSString *)title;
- (void)setDNDActive:(BOOL)active available:(BOOL)available;
- (void)setVolumeMuted:(BOOL)muted available:(BOOL)available;
- (void)setChatInputEnabled:(BOOL)enabled;
- (NSString *)chatInputText;
- (void)clearChatInput;
- (void)dismissKeyboard;
- (CGSize)preferredSizeForScreenWidth:(CGFloat)screenWidth;
@end

@implementation BuffyBlobPanelView {
    UILabel *_titleLabel;
    UILabel *_statusLabel;
    UIView *_replyContainer;
    UILabel *_replyLabel;
    BuffyBlobTextField *_inputField;
    UIButton *_sendButton;
    UIButton *_talkButton;
    NSMutableArray<UIButton *> *_appButtons;
    UIButton *_brightnessButton;
    UIButton *_dndButton;
    UIButton *_volumeButton;
    NSArray<BuffyBlobShortcut *> *_shortcuts;
    BOOL _showsInlineChat;
}

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        _showsInlineChat = YES;
        _appButtons = [NSMutableArray array];
        self.backgroundColor = [UIColor colorWithRed:0.075 green:0.078 blue:0.095 alpha:0.985];
        self.layer.cornerRadius = 34.0;
        self.layer.cornerCurve = kCACornerCurveContinuous;
        self.layer.borderWidth = 0.5;
        self.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.10].CGColor;
        self.clipsToBounds = YES;
        [self buildSubviews];
    }
    return self;
}

- (UIButton *)pillButtonWithTitle:(NSString *)title action:(SEL)action {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
    [button setTitle:title forState:UIControlStateNormal];
    [button setTitleColor:[UIColor colorWithWhite:0.96 alpha:1.0] forState:UIControlStateNormal];
    button.titleLabel.font = [UIFont systemFontOfSize:14.0 weight:UIFontWeightMedium];
    button.titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    button.titleLabel.adjustsFontSizeToFitWidth = YES;
    button.titleLabel.minimumScaleFactor = 0.72;
    button.backgroundColor = BBPillIdleColor();
    button.layer.cornerRadius = 12.0;
    button.layer.cornerCurve = kCACornerCurveContinuous;
    button.clipsToBounds = YES;
    [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    [button addTarget:self action:@selector(pillTouchDown:) forControlEvents:UIControlEventTouchDown];
    [button addTarget:self action:@selector(pillTouchUp:) forControlEvents:(UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel)];
    return button;
}

- (void)buildSubviews {
    _titleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _titleLabel.text = @"Buffy";
    _titleLabel.font = [UIFont systemFontOfSize:16.0 weight:UIFontWeightSemibold];
    _titleLabel.textColor = [UIColor colorWithWhite:0.96 alpha:1.0];
    [self addSubview:_titleLabel];

    _statusLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _statusLabel.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightMedium];
    _statusLabel.textColor = [UIColor colorWithWhite:0.58 alpha:1.0];
    _statusLabel.textAlignment = NSTextAlignmentRight;
    _statusLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    _statusLabel.text = @"";
    [self addSubview:_statusLabel];

    _replyContainer = [[UIView alloc] initWithFrame:CGRectZero];
    _replyContainer.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.09];
    _replyContainer.layer.cornerRadius = 14.0;
    _replyContainer.layer.cornerCurve = kCACornerCurveContinuous;
    _replyContainer.clipsToBounds = YES;
    [self addSubview:_replyContainer];

    _replyLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _replyLabel.font = [UIFont systemFontOfSize:14.0];
    _replyLabel.numberOfLines = 3;
    _replyLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    [_replyContainer addSubview:_replyLabel];
    [self setReplyText:nil];

    _inputField = [[BuffyBlobTextField alloc] initWithFrame:CGRectZero];
    _inputField.textInsets = UIEdgeInsetsMake(0.0, 12.0, 0.0, 12.0);
    _inputField.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.13];
    _inputField.layer.cornerRadius = 19.0;
    _inputField.layer.cornerCurve = kCACornerCurveContinuous;
    _inputField.clipsToBounds = YES;
    _inputField.borderStyle = UITextBorderStyleNone;
    _inputField.textColor = [UIColor colorWithWhite:0.96 alpha:1.0];
    _inputField.tintColor = BBAccentColor();
    _inputField.font = [UIFont systemFontOfSize:15.0];
    _inputField.attributedPlaceholder = [[NSAttributedString alloc] initWithString:@"Message Buffy..." attributes:@{ NSForegroundColorAttributeName: [UIColor colorWithWhite:0.5 alpha:1.0] }];
    _inputField.returnKeyType = UIReturnKeySend;
    _inputField.enablesReturnKeyAutomatically = YES;
    _inputField.autocapitalizationType = UITextAutocapitalizationTypeSentences;
    _inputField.autocorrectionType = UITextAutocorrectionTypeDefault;
    _inputField.clearButtonMode = UITextFieldViewModeNever;
    _inputField.delegate = self;
    [self addSubview:_inputField];

    _sendButton = [self pillButtonWithTitle:@"Send" action:@selector(sendTapped)];
    _sendButton.backgroundColor = BBAccentColor();
    [_sendButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [self addSubview:_sendButton];

    _talkButton = [self pillButtonWithTitle:@"Talk to Buffy" action:@selector(talkTapped)];
    _talkButton.backgroundColor = BBAccentColor();
    [_talkButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    _talkButton.hidden = YES;
    [self addSubview:_talkButton];

    _brightnessButton = [self pillButtonWithTitle:@"Dim 25%" action:@selector(brightnessTapped)];
    [self addSubview:_brightnessButton];
    _dndButton = [self pillButtonWithTitle:@"Do Not Disturb" action:@selector(dndTapped)];
    [self addSubview:_dndButton];
    _volumeButton = [self pillButtonWithTitle:@"Mute" action:@selector(volumeTapped)];
    [self addSubview:_volumeButton];
}

#pragma mark Panel actions

- (void)pillTouchDown:(UIButton *)button {
    button.alpha = 0.55;
}

- (void)pillTouchUp:(UIButton *)button {
    button.alpha = button.enabled ? 1.0 : 0.6;
}

- (void)sendTapped {
    NSString *text = [self chatInputText];
    if (text.length == 0) return;
    if (self.onSend) self.onSend(text);
}

- (void)talkTapped {
    if (self.onTalkTap) self.onTalkTap();
}

- (void)brightnessTapped {
    if (self.onBrightnessTap) self.onBrightnessTap();
}

- (void)dndTapped {
    if (self.onDNDTap) self.onDNDTap();
}

- (void)volumeTapped {
    if (self.onVolumeTap) self.onVolumeTap();
}

- (void)appTapped:(UIButton *)sender {
    NSUInteger index = (NSUInteger)sender.tag;
    if (index < _shortcuts.count && self.onAppTap) {
        self.onAppTap(_shortcuts[index]);
    }
}

#pragma mark UITextFieldDelegate

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    [self sendTapped];
    [textField resignFirstResponder];
    return YES;
}

#pragma mark Panel state

- (void)setShowsInlineChat:(BOOL)inlineChat {
    if (_showsInlineChat == inlineChat) return;
    _showsInlineChat = inlineChat;
    _inputField.hidden = !inlineChat;
    _sendButton.hidden = !inlineChat;
    _talkButton.hidden = inlineChat;
    [self setNeedsLayout];
}

- (void)setReplyText:(NSString *)text {
    if (text.length > 0) {
        _replyLabel.textColor = [UIColor colorWithWhite:0.94 alpha:1.0];
        _replyLabel.text = text;
    } else {
        _replyLabel.textColor = [UIColor colorWithWhite:0.5 alpha:1.0];
        _replyLabel.text = @"No reply yet. Type a message and Buffy will answer here.";
    }
}

- (void)setStatusText:(NSString *)text {
    _statusLabel.text = text ?: @"";
}

- (void)setShortcuts:(NSArray<BuffyBlobShortcut *> *)shortcuts {
    for (UIButton *button in _appButtons) {
        [button removeFromSuperview];
    }
    [_appButtons removeAllObjects];
    _shortcuts = [shortcuts copy];
    NSUInteger index = 0;
    for (BuffyBlobShortcut *shortcut in _shortcuts) {
        if (index >= kMaxApps) break;
        UIButton *button = [self pillButtonWithTitle:(shortcut.title ?: @"?") action:@selector(appTapped:)];
        button.tag = (NSInteger)index;
        [self addSubview:button];
        [_appButtons addObject:button];
        index += 1;
    }
    [self setNeedsLayout];
}

- (void)styleButton:(UIButton *)button active:(BOOL)active enabled:(BOOL)enabled {
    button.enabled = enabled;
    button.alpha = enabled ? 1.0 : 0.6;
    button.backgroundColor = !enabled ? [UIColor colorWithWhite:1.0 alpha:0.06] : (active ? BBAccentColor() : BBPillIdleColor());
    UIColor *titleColor = [UIColor colorWithWhite:(enabled ? 0.96 : 0.42) alpha:1.0];
    [button setTitleColor:titleColor forState:UIControlStateNormal];
}

- (void)setBrightnessActive:(BOOL)active title:(NSString *)title {
    [_brightnessButton setTitle:(title ?: @"Dim 25%") forState:UIControlStateNormal];
    [self styleButton:_brightnessButton active:active enabled:YES];
}

- (void)setDNDActive:(BOOL)active available:(BOOL)available {
    NSString *title = available ? (active ? @"DND on" : @"Do Not Disturb") : @"DND n/a";
    [_dndButton setTitle:title forState:UIControlStateNormal];
    [self styleButton:_dndButton active:active enabled:available];
}

- (void)setVolumeMuted:(BOOL)muted available:(BOOL)available {
    NSString *title = available ? (muted ? @"Unmute" : @"Mute") : @"Volume n/a";
    [_volumeButton setTitle:title forState:UIControlStateNormal];
    [self styleButton:_volumeButton active:muted enabled:available];
}

- (void)setChatInputEnabled:(BOOL)enabled {
    _inputField.enabled = enabled;
    _sendButton.enabled = enabled;
    _sendButton.alpha = enabled ? 1.0 : 0.5;
}

- (NSString *)chatInputText {
    NSString *text = _inputField.text ?: @"";
    return [text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
}

- (void)clearChatInput {
    _inputField.text = @"";
}

- (void)dismissKeyboard {
    [_inputField resignFirstResponder];
}

#pragma mark Panel layout

- (CGSize)preferredSizeForScreenWidth:(CGFloat)screenWidth {
    CGFloat width = MIN(460.0, screenWidth - 24.0);
    if (width < 280.0) width = 280.0;
    CGFloat height = 12.0 + 20.0 + 8.0 + 66.0 + 8.0 + 38.0 + 10.0;
    if (_appButtons.count > 0) height += 40.0 + 8.0;
    height += 40.0 + 14.0;
    return CGSizeMake(width, height);
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat width = self.bounds.size.width;
    CGFloat pad = 16.0;
    CGFloat gap = 8.0;
    CGFloat contentWidth = MAX(0.0, width - 2.0 * pad);
    CGFloat y = 12.0;

    _titleLabel.frame = CGRectMake(pad, y - 1.0, 120.0, 22.0);
    _statusLabel.frame = CGRectMake(pad + 128.0, y, MAX(0.0, contentWidth - 128.0), 20.0);
    y += 20.0 + 8.0;

    _replyContainer.frame = CGRectMake(pad, y, contentWidth, 66.0);
    _replyLabel.frame = CGRectMake(12.0, 8.0, MAX(0.0, contentWidth - 24.0), 50.0);
    y += 66.0 + 8.0;

    if (_showsInlineChat) {
        CGFloat sendWidth = 64.0;
        _inputField.frame = CGRectMake(pad, y, MAX(0.0, contentWidth - sendWidth - gap), 38.0);
        _sendButton.frame = CGRectMake(pad + contentWidth - sendWidth, y, sendWidth, 38.0);
        _talkButton.frame = CGRectZero;
    } else {
        _talkButton.frame = CGRectMake(pad, y, contentWidth, 38.0);
        _inputField.frame = CGRectZero;
        _sendButton.frame = CGRectZero;
    }
    y += 38.0 + 10.0;

    NSUInteger count = _appButtons.count;
    if (count > 0) {
        CGFloat buttonWidth = floor((contentWidth - gap * (CGFloat)(count - 1)) / (CGFloat)count);
        CGFloat x = pad;
        for (UIButton *button in _appButtons) {
            button.frame = CGRectMake(x, y, buttonWidth, 40.0);
            x += buttonWidth + gap;
        }
        y += 40.0 + 8.0;
    }

    CGFloat actionWidth = floor((contentWidth - 2.0 * gap) / 3.0);
    _brightnessButton.frame = CGRectMake(pad, y, actionWidth, 40.0);
    _dndButton.frame = CGRectMake(pad + actionWidth + gap, y, actionWidth, 40.0);
    _volumeButton.frame = CGRectMake(pad + 2.0 * (actionWidth + gap), y, actionWidth, 40.0);
}

@end

#include "BuffyBlobChat.inc"
