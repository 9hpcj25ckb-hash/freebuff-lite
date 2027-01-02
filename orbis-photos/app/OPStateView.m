// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - centered loading / message state view.

#import "OPStateView.h"

@interface OPStateView ()
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@property (nonatomic, strong) UILabel *label;
@property (nonatomic, strong) UIButton *button;
@end

@implementation OPStateView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;
    self.backgroundColor = [UIColor systemBackgroundColor];

    _spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
    _spinner.color = [UIColor secondaryLabelColor];
    _spinner.translatesAutoresizingMaskIntoConstraints = NO;

    _label = [UILabel new];
    _label.translatesAutoresizingMaskIntoConstraints = NO;
    _label.textAlignment = NSTextAlignmentCenter;
    _label.numberOfLines = 0;
    _label.font = [UIFont systemFontOfSize:16.0 weight:UIFontWeightRegular];
    _label.textColor = [UIColor secondaryLabelColor];

    _button = [UIButton buttonWithType:UIButtonTypeSystem];
    _button.translatesAutoresizingMaskIntoConstraints = NO;
    _button.titleLabel.font = [UIFont systemFontOfSize:16.0 weight:UIFontWeightSemibold];
    [_button addTarget:self action:@selector(op_buttonTapped) forControlEvents:UIControlEventTouchUpInside];
    _button.hidden = YES;

    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[_spinner, _label, _button]];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.axis = UILayoutConstraintAxisVertical;
    stack.alignment = UIStackViewAlignmentCenter;
    stack.spacing = 14.0;
    [self addSubview:stack];

    [NSLayoutConstraint activateConstraints:@[
        [stack.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],
        [stack.centerYAnchor constraintEqualToAnchor:self.centerYAnchor constant:-12.0],
        [stack.leadingAnchor constraintGreaterThanOrEqualToAnchor:self.leadingAnchor constant:28.0],
        [stack.trailingAnchor constraintLessThanOrEqualToAnchor:self.trailingAnchor constant:-28.0],
        [_label.widthAnchor constraintLessThanOrEqualToAnchor:self.widthAnchor constant:-56.0],
    ]];
    return self;
}

- (void)showLoadingWithText:(NSString *)text {
    self.hidden = NO;
    self.label.text = text;
    self.button.hidden = YES;
    self.spinner.hidden = NO;
    [self.spinner startAnimating];
}

- (void)showMessage:(NSString *)text buttonTitle:(NSString *)buttonTitle {
    self.hidden = NO;
    self.label.text = text;
    [self.spinner stopAnimating];
    self.spinner.hidden = YES;
    if (buttonTitle.length) {
        [self.button setTitle:buttonTitle forState:UIControlStateNormal];
        self.button.hidden = NO;
    } else {
        self.button.hidden = YES;
    }
}

- (void)op_buttonTapped {
    if (self.onButtonTap) self.onButtonTap();
}

@end
