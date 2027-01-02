// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - native true-black lock screen.

#import "OPLockViewController.h"
#import "OPPatternView.h"
#import "OPPrefs.h"
#import "OPCore.h"
#import "OPUtil.h"

@interface OPLockViewController () <UITextFieldDelegate>
@property (nonatomic, assign) OPLockPurpose purpose;
@property (nonatomic, assign) OPLockMode mode;
@property (nonatomic, assign) BOOL alphanumeric;
@property (nonatomic, assign) NSInteger expectedLength;
@property (nonatomic, assign) BOOL confirmStage;
@property (nonatomic, copy) NSString *firstEntry;
@property (nonatomic, strong) NSMutableString *entered;
@property (nonatomic, strong) OPLockManager *manager;
@property (nonatomic, strong) NSTimer *timer;
@property (nonatomic, strong) UIView *contentView;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *messageLabel;
@property (nonatomic, strong) UIButton *cancelButton;
@property (nonatomic, strong) UIButton *forgotButton;
@property (nonatomic, strong) UIStackView *dotsStack;
@property (nonatomic, strong) NSArray<UIView *> *dots;
@property (nonatomic, strong) UIView *keypad;
@property (nonatomic, strong) NSMutableArray<UIButton *> *keypadButtons;
@property (nonatomic, strong) OPPatternView *patternView;
@property (nonatomic, strong) UITextField *textField;
@property (nonatomic, strong) UIButton *submitButton;
@end

@implementation OPLockViewController

- (instancetype)initWithPurpose:(OPLockPurpose)purpose mode:(OPLockMode)mode {
    self = [super initWithNibName:nil bundle:nil];
    if (!self) return nil;
    _purpose = purpose;
    _mode = (mode == OPLockModePattern) ? OPLockModePattern : OPLockModePasscode;
    _entered = [NSMutableString string];
    _manager = [OPLockManager shared];
    _keypadButtons = [NSMutableArray array];
    _firstEntry = @"";
    self.modalPresentationStyle = UIModalPresentationFullScreen;
    return self;
}

- (void)dealloc {
    [_timer invalidate];
}

- (UIStatusBarStyle)preferredStatusBarStyle { return UIStatusBarStyleLightContent; }

#pragma mark - Lifecycle

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor blackColor];
    self.alphanumeric = (self.mode == OPLockModePasscode) && [OPPrefs lockPassAlnum];
    self.expectedLength = [OPPrefs lockPassLength];

    self.cancelButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.cancelButton setTitle:@"Cancel" forState:UIControlStateNormal];
    self.cancelButton.titleLabel.font = [UIFont systemFontOfSize:16.0 weight:UIFontWeightMedium];
    self.cancelButton.tintColor = [UIColor whiteColor];
    self.cancelButton.accessibilityLabel = @"Cancel";
    [self.cancelButton addTarget:self action:@selector(op_cancelTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.cancelButton];

    self.titleLabel = [UILabel new];
    self.titleLabel.font = [UIFont systemFontOfSize:20.0 weight:UIFontWeightSemibold];
    self.titleLabel.textColor = [UIColor whiteColor];
    self.titleLabel.textAlignment = NSTextAlignmentCenter;
    [self.view addSubview:self.titleLabel];

    self.messageLabel = [UILabel new];
    self.messageLabel.font = [UIFont systemFontOfSize:13.5 weight:UIFontWeightRegular];
    self.messageLabel.textColor = OPMutedTextColor();
    self.messageLabel.textAlignment = NSTextAlignmentCenter;
    self.messageLabel.numberOfLines = 0;
    [self.view addSubview:self.messageLabel];

    self.contentView = [UIView new];
    self.contentView.backgroundColor = [UIColor blackColor];
    [self.view addSubview:self.contentView];

    if (self.mode == OPLockModePattern) {
        [self op_buildPattern];
    } else if (self.alphanumeric) {
        [self op_buildTextField];
    } else {
        [self op_buildDots];
        [self op_buildKeypad];
    }

    self.forgotButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.forgotButton setTitle:@"Forgot passcode or pattern?" forState:UIControlStateNormal];
    self.forgotButton.titleLabel.font = [UIFont systemFontOfSize:13.5 weight:UIFontWeightMedium];
    [self.forgotButton setTitleColor:[UIColor systemBlueColor] forState:UIControlStateNormal];
    self.forgotButton.accessibilityLabel = @"Forgot passcode or pattern";
    [self.forgotButton addTarget:self action:@selector(op_forgotTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.forgotButton];
    self.forgotButton.hidden = !(self.purpose == OPLockPurposeUnlock && [self.manager hasRecoveryCode]);

    [self op_updateForStage];
    [self op_updateForBlockedState];
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if (self.alphanumeric && self.textField && !self.textField.isFirstResponder) {
        [self.textField becomeFirstResponder];
    }
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [self.timer invalidate];
    self.timer = nil;
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat width = self.view.bounds.size.width;
    CGFloat height = self.view.bounds.size.height;
    CGFloat safeTop = self.view.safeAreaInsets.top;
    CGFloat safeBottom = self.view.safeAreaInsets.bottom;

    self.cancelButton.frame = CGRectMake(10.0, safeTop + 4.0, 86.0, 44.0);
    self.titleLabel.frame = CGRectMake(100.0, safeTop + 12.0, MAX(0.0, width - 200.0), 30.0);
    self.messageLabel.frame = CGRectMake(24.0, safeTop + 44.0, MAX(0.0, width - 48.0), 46.0);

    CGFloat forgotHeight = self.forgotButton.hidden ? 0.0 : 46.0;
    CGFloat contentTop = safeTop + 96.0;
    CGFloat contentBottom = height - safeBottom - forgotHeight - 8.0;
    CGFloat contentHeight = MAX(1.0, contentBottom - contentTop);
    self.contentView.frame = CGRectMake(0.0, contentTop, width, contentHeight);
    self.forgotButton.frame = CGRectMake(0.0, height - safeBottom - forgotHeight + 2.0, width, 40.0);

    CGRect bounds = self.contentView.bounds;
    if (self.patternView) {
        // Compact, centered pattern pad: about 320 pt for 3x3 and 288 pt for
        // 4x4 on iPad, smaller than the old edge-to-edge pad but still comfy.
        CGFloat maxSide = (self.patternView.gridSize == 4) ? 288.0 : 320.0;
        CGFloat side = MIN(maxSide, MIN(width - 120.0, contentHeight - 24.0));
        side = MAX(180.0, side);
        self.patternView.frame = CGRectMake(floor((bounds.size.width - side) / 2.0),
                                            floor((bounds.size.height - side) / 2.0), side, side);
    } else if (self.textField) {
        CGFloat fieldWidth = MIN(380.0, width - 64.0);
        self.textField.frame = CGRectMake(floor((bounds.size.width - fieldWidth) / 2.0), 14.0, fieldWidth, 48.0);
        self.submitButton.frame = CGRectMake(floor((bounds.size.width - 200.0) / 2.0), 70.0, 200.0, 44.0);
    } else {
        // Compact centered numeric keypad.
        CGFloat dotsHeight = 26.0;
        self.dotsStack.frame = CGRectMake(0.0, 6.0, bounds.size.width, dotsHeight);
        CGFloat buttonWidth = 70.0;
        CGFloat buttonHeight = 52.0;
        CGFloat gapX = 20.0;
        CGFloat gapY = 10.0;
        CGFloat padWidth = buttonWidth * 3.0 + gapX * 2.0;
        CGFloat padHeight = buttonHeight * 4.0 + gapY * 3.0;
        CGFloat top = 6.0 + dotsHeight + 14.0;
        top = MAX(top, floor((bounds.size.height - padHeight) / 2.0) + 6.0);
        self.keypad.frame = CGRectMake(floor((bounds.size.width - padWidth) / 2.0), top, padWidth, padHeight);
        for (NSUInteger i = 0; i < self.keypadButtons.count; i++) {
            NSUInteger row = i / 3;
            NSUInteger column = i % 3;
            self.keypadButtons[i].frame = CGRectMake((CGFloat)column * (buttonWidth + gapX),
                                                     (CGFloat)row * (buttonHeight + gapY),
                                                     buttonWidth, buttonHeight);
        }
    }
}

#pragma mark - Building blocks

- (void)op_buildDots {
    self.dotsStack = [[UIStackView alloc] init];
    self.dotsStack.axis = UILayoutConstraintAxisHorizontal;
    self.dotsStack.alignment = UIStackViewAlignmentCenter;
    self.dotsStack.distribution = UIStackViewDistributionEqualSpacing;
    NSMutableArray<UIView *> *dots = [NSMutableArray array];
    for (NSInteger i = 0; i < 8; i++) {
        UIView *dot = [[UIView alloc] initWithFrame:CGRectMake(0.0, 0.0, 14.0, 14.0)];
        dot.layer.cornerRadius = 7.0;
        dot.layer.borderWidth = 1.5;
        dot.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.55].CGColor;
        dot.backgroundColor = [UIColor clearColor];
        [dot.widthAnchor constraintEqualToConstant:14.0].active = YES;
        [dot.heightAnchor constraintEqualToConstant:14.0].active = YES;
        [dots addObject:dot];
        [self.dotsStack addArrangedSubview:dot];
    }
    self.dots = dots;
    [self.contentView addSubview:self.dotsStack];
    [self op_updateDots];
}

- (void)op_updateDots {
    if (!self.dotsStack) return;
    NSInteger count = 8;
    if (self.purpose == OPLockPurposeSet) {
        count = (self.confirmStage && self.firstEntry.length >= 4) ? (NSInteger)self.firstEntry.length : 8;
    } else if (!self.alphanumeric) {
        count = MAX(4, MIN(8, self.expectedLength));
    }
    count = MAX(4, MIN(8, count));
    [self.dotsStack setHidden:NO];
    for (NSInteger i = 0; i < (NSInteger)self.dots.count; i++) {
        UIView *dot = self.dots[(NSUInteger)i];
        dot.hidden = (i >= count);
        BOOL filled = (i < (NSInteger)self.entered.length);
        dot.backgroundColor = filled ? [UIColor whiteColor] : [UIColor clearColor];
        dot.layer.borderColor = (filled ? [UIColor whiteColor] : [UIColor colorWithWhite:1.0 alpha:0.55]).CGColor;
    }
}

- (void)op_buildKeypad {
    self.keypad = [UIView new];
    self.keypad.backgroundColor = [UIColor blackColor];
    NSArray<NSString *> *titles = @[@"1", @"2", @"3", @"4", @"5", @"6", @"7", @"8", @"9", @"", @"0", @""];
    for (NSUInteger i = 0; i < titles.count; i++) {
        UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
        button.tag = (NSInteger)i;
        button.tintColor = [UIColor whiteColor];
        button.titleLabel.font = [UIFont systemFontOfSize:26.0 weight:UIFontWeightMedium];
        button.layer.cornerRadius = 26.0;
        if (i == 11) {
            UIImageSymbolConfiguration *config =
                [UIImageSymbolConfiguration configurationWithPointSize:20.0 weight:UIImageSymbolWeightMedium];
            [button setImage:[UIImage systemImageNamed:@"delete.left" withConfiguration:config] forState:UIControlStateNormal];
            button.accessibilityLabel = @"Delete";
            [button addTarget:self action:@selector(op_deleteTapped) forControlEvents:UIControlEventTouchUpInside];
        } else if (i == 9) {
            // Bottom-left: Next/Confirm check mark when creating a passcode; blank when unlocking.
            UIImageSymbolConfiguration *config =
                [UIImageSymbolConfiguration configurationWithPointSize:20.0 weight:UIImageSymbolWeightSemibold];
            [button setImage:[UIImage systemImageNamed:@"checkmark" withConfiguration:config] forState:UIControlStateNormal];
            button.accessibilityLabel = @"Next";
            button.tintColor = [UIColor systemBlueColor];
            [button addTarget:self action:@selector(op_nextTapped) forControlEvents:UIControlEventTouchUpInside];
        } else {
            [button setTitle:titles[i] forState:UIControlStateNormal];
            [button addTarget:self action:@selector(op_digitTapped:) forControlEvents:UIControlEventTouchUpInside];
            button.accessibilityLabel = titles[i];
        }
        [self.keypadButtons addObject:button];
        [self.keypad addSubview:button];
    }
    [self.contentView addSubview:self.keypad];
}

- (void)op_buildPattern {
    self.patternView = [[OPPatternView alloc] initWithFrame:CGRectZero];
    self.patternView.gridSize = [OPPrefs lockPatternGrid];
    __weak typeof(self) weakSelf = self;
    self.patternView.onPatternComplete = ^(NSString *pattern) {
        OPLockViewController *strongSelf = weakSelf;
        if (strongSelf) [strongSelf op_patternEntered:pattern];
    };
    [self.contentView addSubview:self.patternView];
}

- (void)op_buildTextField {
    self.textField = [[UITextField alloc] init];
    self.textField.backgroundColor = [UIColor colorWithWhite:0.10 alpha:1.0];
    self.textField.textColor = [UIColor whiteColor];
    self.textField.tintColor = [UIColor whiteColor];
    self.textField.font = [UIFont systemFontOfSize:18.0 weight:UIFontWeightMedium];
    self.textField.textAlignment = NSTextAlignmentCenter;
    self.textField.secureTextEntry = YES;
    self.textField.autocapitalizationType = UITextAutocapitalizationTypeNone;
    self.textField.autocorrectionType = UITextAutocorrectionTypeNo;
    self.textField.spellCheckingType = UITextSpellCheckingTypeNo;
    self.textField.layer.cornerRadius = 10.0;
    self.textField.returnKeyType = UIReturnKeyDone;
    self.textField.delegate = self;
    self.textField.placeholder = @"Passcode";
    self.textField.accessibilityLabel = @"Passcode";
    [self.textField addTarget:self action:@selector(op_textChanged) forControlEvents:UIControlEventEditingChanged];
    [self.contentView addSubview:self.textField];

    self.submitButton = [UIButton buttonWithType:UIButtonTypeSystem];
    UIButtonConfiguration *config = [UIButtonConfiguration filledButtonConfiguration];
    config.cornerStyle = UIButtonConfigurationCornerStyleMedium;
    config.baseForegroundColor = [UIColor whiteColor];
    config.baseBackgroundColor = [UIColor systemBlueColor];
    self.submitButton.configuration = config;
    [self.submitButton addTarget:self action:@selector(op_nextTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.contentView addSubview:self.submitButton];
    [self op_textChanged];
}

#include "OPLockViewControllerPart2.inc"
#include "OPLockViewControllerPart3.inc"
