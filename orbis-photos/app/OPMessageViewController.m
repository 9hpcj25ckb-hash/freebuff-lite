// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - pitch-black message screen for sidebar views that PhotoKit
// does not provide (For You, People, Imports, Duplicates, Recently Deleted).

#import "OPMessageViewController.h"
#import "OPUtil.h"

@interface OPMessageViewController ()
@property (nonatomic, copy) NSString *messageText;
@property (nonatomic, copy) NSString *symbolName;
@end

@implementation OPMessageViewController

- (instancetype)initWithTitle:(NSString *)title symbol:(NSString *)symbol message:(NSString *)message {
    self = [super initWithNibName:nil bundle:nil];
    if (!self) return nil;
    self.title = title;
    _messageText = [message copy];
    _symbolName = [symbol copy];
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor blackColor];
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;

    UIImage *image = [UIImage systemImageNamed:self.symbolName.length ? self.symbolName : @"photo"];
    if (!image) image = [UIImage systemImageNamed:@"photo"];
    UIImageView *iconView = [[UIImageView alloc] initWithImage:image];
    iconView.translatesAutoresizingMaskIntoConstraints = NO;
    iconView.contentMode = UIViewContentModeScaleAspectFit;
    iconView.tintColor = [UIColor colorWithWhite:1.0 alpha:0.34];
    iconView.preferredSymbolConfiguration =
        [UIImageSymbolConfiguration configurationWithPointSize:46.0 weight:UIImageSymbolWeightRegular];

    UILabel *titleLabel = [UILabel new];
    titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    titleLabel.text = self.title;
    titleLabel.font = [UIFont systemFontOfSize:22.0 weight:UIFontWeightBold];
    titleLabel.textColor = [UIColor whiteColor];
    titleLabel.textAlignment = NSTextAlignmentCenter;
    titleLabel.numberOfLines = 0;

    UILabel *messageLabel = [UILabel new];
    messageLabel.translatesAutoresizingMaskIntoConstraints = NO;
    messageLabel.text = self.messageText;
    messageLabel.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightRegular];
    messageLabel.textColor = OPMutedTextColor();
    messageLabel.textAlignment = NSTextAlignmentCenter;
    messageLabel.numberOfLines = 0;

    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[iconView, titleLabel, messageLabel]];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.axis = UILayoutConstraintAxisVertical;
    stack.alignment = UIStackViewAlignmentCenter;
    stack.spacing = 12.0;
    [self.view addSubview:stack];

    [NSLayoutConstraint activateConstraints:@[
        [stack.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [stack.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor constant:-24.0],
        [stack.leadingAnchor constraintGreaterThanOrEqualToAnchor:self.view.leadingAnchor constant:28.0],
        [stack.trailingAnchor constraintLessThanOrEqualToAnchor:self.view.trailingAnchor constant:-28.0],
        [iconView.widthAnchor constraintEqualToConstant:56.0],
        [iconView.heightAnchor constraintEqualToConstant:56.0],
        [messageLabel.widthAnchor constraintLessThanOrEqualToAnchor:self.view.widthAnchor constant:-56.0],
    ]];
}

@end
