// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - preference bundle part 2: controller lifecycle and row builders.

@implementation OrbisPhotosPrefsListController

#pragma mark - Lifecycle

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Orbis Photos";
    self.view.backgroundColor = [UIColor blackColor];
    if (@available(iOS 13.0, *)) self.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    _searchSections = [NSMutableArray array];

    _scrollView = [UIScrollView new];
    _scrollView.translatesAutoresizingMaskIntoConstraints = NO;
    _scrollView.backgroundColor = [UIColor blackColor];
    _scrollView.alwaysBounceVertical = YES;
    _scrollView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    _scrollView.indicatorStyle = UIScrollViewIndicatorStyleWhite;
    [self.view addSubview:_scrollView];

    _contentStack = [[UIStackView alloc] init];
    _contentStack.axis = UILayoutConstraintAxisVertical;
    _contentStack.spacing = 16.0;
    _contentStack.translatesAutoresizingMaskIntoConstraints = NO;
    [_scrollView addSubview:_contentStack];

    UILayoutGuide *content = _scrollView.contentLayoutGuide;
    UILayoutGuide *frame = _scrollView.frameLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [_scrollView.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [_scrollView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_scrollView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_scrollView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [_contentStack.topAnchor constraintEqualToAnchor:content.topAnchor constant:16.0],
        [_contentStack.bottomAnchor constraintEqualToAnchor:content.bottomAnchor constant:-36.0],
        [_contentStack.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:16.0],
        [_contentStack.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-16.0],
        [_contentStack.widthAnchor constraintEqualToAnchor:frame.widthAnchor constant:-32.0],
    ]];
    os_log(OPOrbisPrefsLog(), "OrbisPhotosPrefs viewDidLoad");
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self op_buildInterface];
}

// Keep the list controller's table empty: this page is drawn by op_buildInterface.
- (NSArray *)specifiers {
    return @[];
}

#pragma mark - Small view helpers

- (UILabel *)op_labelWithText:(NSString *)text font:(UIFont *)font color:(UIColor *)color {
    UILabel *label = [[UILabel alloc] init];
    label.text = text;
    label.font = font;
    label.textColor = color;
    label.numberOfLines = 0;
    label.translatesAutoresizingMaskIntoConstraints = NO;
    return label;
}

- (UIStackView *)op_sectionWithTitle:(NSString *)title footer:(nullable NSString *)footer {
    UIStackView *section = [[UIStackView alloc] init];
    section.axis = UILayoutConstraintAxisVertical;
    section.spacing = 8.0;
    section.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *header = [self op_labelWithText:[title uppercaseString]
                                        font:[UIFont systemFontOfSize:12.5 weight:UIFontWeightSemibold]
                                       color:[UIColor colorWithWhite:0.60 alpha:1.0]];
    [section addArrangedSubview:header];

    UIStackView *rows = [[UIStackView alloc] init];
    rows.axis = UILayoutConstraintAxisVertical;
    rows.spacing = 8.0;
    [section addArrangedSubview:rows];
    if (footer.length > 0) {
        UILabel *footerLabel = [self op_labelWithText:footer
                                                 font:[UIFont systemFontOfSize:12.5 weight:UIFontWeightRegular]
                                                color:[UIColor colorWithWhite:0.56 alpha:1.0]];
        [section addArrangedSubview:footerLabel];
        [section setCustomSpacing:2.0 afterView:rows];
    }

    NSMutableDictionary *info = [NSMutableDictionary dictionary];
    info[@"view"] = section;
    info[@"rows"] = [NSMutableArray array];
    [_searchSections addObject:info];
    // Add the finished section to the page stack (rows are added to it later
    // by the row builders while _currentRowsStack points at this section).
    [_contentStack addArrangedSubview:section];
    _currentSectionInfo = info;
    _currentRowsStack = rows;
    return section;
}

- (void)op_endSection {
    _currentSectionInfo = nil;
    _currentRowsStack = nil;
}

- (void)op_registerRow:(UIView *)row searchText:(NSString *)text {
    [_currentRowsStack addArrangedSubview:row];
    NSMutableArray *rows = _currentSectionInfo[@"rows"];
    [rows addObject:@{ @"view": row, @"text": (text ?: @"").lowercaseString }];
}

- (UIView *)op_rowContainer {
    UIView *row = [[UIView alloc] init];
    row.backgroundColor = [UIColor colorWithWhite:0.08 alpha:1.0];
    row.layer.cornerRadius = 12.0;
    row.layer.borderWidth = 1.0;
    row.layer.borderColor = [UIColor colorWithWhite:0.15 alpha:1.0].CGColor;
    row.translatesAutoresizingMaskIntoConstraints = NO;
    return row;
}

- (void)op_switchRowTitle:(NSString *)title
                      key:(NSString *)key
                       on:(BOOL)on
                  enabled:(BOOL)enabled
                 search:(NSString *)extra {
    UIView *row = [self op_rowContainer];
    UILabel *label = [self op_labelWithText:title
                                       font:[UIFont systemFontOfSize:15.0 weight:UIFontWeightMedium]
                                      color:enabled ? [UIColor whiteColor] : [UIColor colorWithWhite:0.5 alpha:1.0]];
    [label setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];

    OPOrbisSwitch *toggle = [[OPOrbisSwitch alloc] initWithFrame:CGRectMake(0.0, 0.0, 51.0, 31.0)];
    toggle.prefKey = key;
    toggle.on = on;
    toggle.enabled = enabled;
    toggle.onTintColor = [UIColor systemBlueColor];
    toggle.accessibilityLabel = title;
    toggle.translatesAutoresizingMaskIntoConstraints = NO;
    [toggle addTarget:self action:@selector(op_switchChanged:) forControlEvents:UIControlEventValueChanged];
    if (!enabled) toggle.alpha = 0.5;
    [row addSubview:label];
    [row addSubview:toggle];
    [NSLayoutConstraint activateConstraints:@[
        [label.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:14.0],
        [label.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
        [label.topAnchor constraintGreaterThanOrEqualToAnchor:row.topAnchor constant:10.0],
        [label.bottomAnchor constraintLessThanOrEqualToAnchor:row.bottomAnchor constant:-10.0],
        [toggle.leadingAnchor constraintGreaterThanOrEqualToAnchor:label.trailingAnchor constant:10.0],
        [toggle.trailingAnchor constraintEqualToAnchor:row.trailingAnchor constant:-12.0],
        [toggle.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
        [row.heightAnchor constraintGreaterThanOrEqualToConstant:50.0],
    ]];
    [self op_registerRow:row searchText:[NSString stringWithFormat:@"%@ %@", title, extra ?: @""]];
}

- (void)op_segmentRowTitle:(NSString *)title
                       key:(NSString *)key
                     items:(NSArray<NSString *> *)items
                  selected:(NSInteger)selected
                   enabled:(BOOL)enabled
                    search:(NSString *)extra {
    UIView *row = [self op_rowContainer];
    UILabel *label = [self op_labelWithText:title
                                       font:[UIFont systemFontOfSize:14.5 weight:UIFontWeightMedium]
                                      color:enabled ? [UIColor whiteColor] : [UIColor colorWithWhite:0.5 alpha:1.0]];
    OPOrbisSegmented *control = [[OPOrbisSegmented alloc] initWithItems:items];
    control.prefKey = key;
    control.selectedSegmentIndex = (selected >= 0 && selected < (NSInteger)items.count) ? selected : UISegmentedControlNoSegment;
    control.enabled = enabled;
    control.accessibilityLabel = title;
    control.translatesAutoresizingMaskIntoConstraints = NO;
    [control addTarget:self action:@selector(op_segmentChanged:) forControlEvents:UIControlEventValueChanged];
    if (!enabled) control.alpha = 0.45;
    [row addSubview:label];
    [row addSubview:control];
    [NSLayoutConstraint activateConstraints:@[
        [label.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:14.0],
        [label.trailingAnchor constraintEqualToAnchor:row.trailingAnchor constant:-14.0],
        [label.topAnchor constraintEqualToAnchor:row.topAnchor constant:11.0],
        [control.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:14.0],
        [control.trailingAnchor constraintEqualToAnchor:row.trailingAnchor constant:-14.0],
        [control.topAnchor constraintEqualToAnchor:label.bottomAnchor constant:8.0],
        [control.heightAnchor constraintEqualToConstant:32.0],
        [control.bottomAnchor constraintEqualToAnchor:row.bottomAnchor constant:-12.0],
    ]];
    [self op_registerRow:row searchText:[NSString stringWithFormat:@"%@ %@ %@", title, extra ?: @"",
                                        [items componentsJoinedByString:@" "]]];
}

- (void)op_sliderRowTitle:(NSString *)title
                      key:(NSString *)key
                      min:(CGFloat)minValue
                      max:(CGFloat)maxValue
                    value:(CGFloat)value
                valueText:(NSString *)valueText
                   search:(NSString *)extra {
    UIView *row = [self op_rowContainer];
    UILabel *label = [self op_labelWithText:title
                                       font:[UIFont systemFontOfSize:14.5 weight:UIFontWeightMedium]
                                      color:[UIColor whiteColor]];
    UILabel *valueLabel = [self op_labelWithText:valueText
                                            font:[UIFont monospacedDigitSystemFontOfSize:13.5 weight:UIFontWeightMedium]
                                           color:[UIColor colorWithWhite:0.66 alpha:1.0]];
    valueLabel.textAlignment = NSTextAlignmentRight;
    [valueLabel setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    OPOrbisSlider *slider = [[OPOrbisSlider alloc] init];
    slider.prefKey = key;
    slider.opValueLabel = valueLabel;
    slider.minimumValue = (float)minValue;
    slider.maximumValue = (float)maxValue;
    slider.value = (float)value;
    slider.continuous = NO;
    slider.minimumTrackTintColor = [UIColor systemBlueColor];
    slider.maximumTrackTintColor = [UIColor colorWithWhite:0.26 alpha:1.0];
    slider.accessibilityLabel = title;
    slider.translatesAutoresizingMaskIntoConstraints = NO;
    [slider addTarget:self action:@selector(op_sliderChanged:) forControlEvents:UIControlEventValueChanged];
    [row addSubview:label];
    [row addSubview:valueLabel];
    [row addSubview:slider];
    [NSLayoutConstraint activateConstraints:@[
        [label.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:14.0],
        [label.topAnchor constraintEqualToAnchor:row.topAnchor constant:11.0],
        [valueLabel.trailingAnchor constraintEqualToAnchor:row.trailingAnchor constant:-14.0],
        [valueLabel.centerYAnchor constraintEqualToAnchor:label.centerYAnchor],
        [valueLabel.leadingAnchor constraintGreaterThanOrEqualToAnchor:label.trailingAnchor constant:8.0],
        [slider.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:14.0],
        [slider.trailingAnchor constraintEqualToAnchor:row.trailingAnchor constant:-14.0],
        [slider.topAnchor constraintEqualToAnchor:label.bottomAnchor constant:8.0],
        [slider.bottomAnchor constraintEqualToAnchor:row.bottomAnchor constant:-8.0],
    ]];
    [self op_registerRow:row searchText:[NSString stringWithFormat:@"%@ %@", title, extra ?: @""]];
}

- (void)op_buttonRowTitle:(NSString *)title tag:(NSInteger)tag search:(NSString *)extra {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    [button setTitle:title forState:UIControlStateNormal];
    button.titleLabel.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightSemibold];
    button.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
    button.contentEdgeInsets = UIEdgeInsetsMake(12.0, 14.0, 12.0, 14.0);
    button.tintColor = [UIColor systemBlueColor];
    button.backgroundColor = [UIColor colorWithWhite:0.08 alpha:1.0];
    button.layer.cornerRadius = 12.0;
    button.layer.borderWidth = 1.0;
    button.layer.borderColor = [UIColor colorWithWhite:0.15 alpha:1.0].CGColor;
    button.tag = tag;
    button.accessibilityHint = @"Opens Orbis Photos";
    [button addTarget:self action:@selector(op_buttonTapped:) forControlEvents:UIControlEventTouchUpInside];
    [button.heightAnchor constraintGreaterThanOrEqualToConstant:50.0].active = YES;
    [self op_registerRow:button searchText:[NSString stringWithFormat:@"%@ %@", title, extra ?: @""]];
}

- (UIView *)op_appRowWithName:(NSString *)name bundleID:(NSString *)bundleID icon:(UIImage *)icon {
    UIView *row = [self op_rowContainer];
    UIImageView *iconView = [[UIImageView alloc] initWithImage:icon];
    iconView.contentMode = UIViewContentModeScaleAspectFit;
    iconView.layer.cornerRadius = 8.0;
    iconView.clipsToBounds = YES;
    iconView.translatesAutoresizingMaskIntoConstraints = NO;
    UILabel *nameLabel = [self op_labelWithText:name
                                           font:[UIFont systemFontOfSize:16.0 weight:UIFontWeightSemibold]
                                          color:[UIColor whiteColor]];
    UILabel *idLabel = [self op_labelWithText:bundleID
                                         font:[UIFont monospacedSystemFontOfSize:11.5 weight:UIFontWeightRegular]
                                        color:[UIColor colorWithWhite:0.62 alpha:1.0]];
    UIStackView *textStack = [[UIStackView alloc] initWithArrangedSubviews:@[nameLabel, idLabel]];
    textStack.axis = UILayoutConstraintAxisVertical;
    textStack.spacing = 2.0;
    textStack.translatesAutoresizingMaskIntoConstraints = NO;
    [row addSubview:iconView];
    [row addSubview:textStack];
    [NSLayoutConstraint activateConstraints:@[
        [iconView.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:14.0],
        [iconView.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
        [iconView.widthAnchor constraintEqualToConstant:36.0],
        [iconView.heightAnchor constraintEqualToConstant:36.0],
        [iconView.topAnchor constraintGreaterThanOrEqualToAnchor:row.topAnchor constant:10.0],
        [textStack.leadingAnchor constraintEqualToAnchor:iconView.trailingAnchor constant:12.0],
        [textStack.trailingAnchor constraintEqualToAnchor:row.trailingAnchor constant:-12.0],
        [textStack.topAnchor constraintEqualToAnchor:row.topAnchor constant:10.0],
        [textStack.bottomAnchor constraintEqualToAnchor:row.bottomAnchor constant:-10.0],
    ]];
    return row;
}
