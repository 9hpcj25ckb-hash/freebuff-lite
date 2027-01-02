// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - editor panels: adjustment chips and slider, filter thumbnails
// and crop/straighten/perspective controls.

#import "OPEditorViewController+Private.h"

#pragma mark - Filter cell

@implementation OPFilterCell

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;
    self.backgroundColor = [UIColor blackColor];
    self.contentView.backgroundColor = [UIColor blackColor];
    _thumbView = [[UIImageView alloc] initWithFrame:CGRectMake(5.0, 4.0, 72.0, 72.0)];
    _thumbView.contentMode = UIViewContentModeScaleAspectFill;
    _thumbView.clipsToBounds = YES;
    _thumbView.layer.cornerRadius = 6.0;
    _thumbView.backgroundColor = [UIColor colorWithWhite:0.10 alpha:1.0];
    _thumbView.accessibilityIgnoresInvertColors = YES;
    [self.contentView addSubview:_thumbView];
    _nameLabel = [[UILabel alloc] initWithFrame:CGRectMake(0.0, 80.0, 82.0, 28.0)];
    _nameLabel.font = [UIFont systemFontOfSize:10.5 weight:UIFontWeightMedium];
    _nameLabel.textAlignment = NSTextAlignmentCenter;
    _nameLabel.numberOfLines = 2;
    _nameLabel.textColor = [UIColor colorWithWhite:0.72 alpha:1.0];
    [self.contentView addSubview:_nameLabel];
    return self;
}

- (void)configureWithName:(NSString *)name image:(UIImage *)image selected:(BOOL)selected {
    self.nameLabel.text = name;
    if (image) self.thumbView.image = image;
    self.thumbView.layer.borderWidth = selected ? 2.0 : 0.0;
    self.thumbView.layer.borderColor = [UIColor whiteColor].CGColor;
    self.nameLabel.textColor = selected ? [UIColor whiteColor] : [UIColor colorWithWhite:0.70 alpha:1.0];
    self.nameLabel.font = [UIFont systemFontOfSize:10.5 weight:(selected ? UIFontWeightSemibold : UIFontWeightMedium)];
    self.accessibilityLabel = name;
    self.accessibilityTraits = selected ? (UIAccessibilityTraitButton | UIAccessibilityTraitSelected) : UIAccessibilityTraitButton;
}

@end

#pragma mark - Panels category

@interface OPEditorViewController (OPPanels) <UICollectionViewDataSource, UICollectionViewDelegateFlowLayout>
@end

@implementation OPEditorViewController (OPPanels)

#pragma mark - Build

- (void)op_buildPanels {
    // ---- Adjust ----
    self.adjustPanel = [UIView new];
    self.adjustPanel.backgroundColor = [UIColor blackColor];
    [self.panel addSubview:self.adjustPanel];

    self.autoButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.autoButton setTitle:@"Auto" forState:UIControlStateNormal];
    self.autoButton.titleLabel.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightMedium];
    [self.autoButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    self.autoButton.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.14];
    self.autoButton.layer.cornerRadius = 15.0;
    self.autoButton.accessibilityLabel = @"Auto enhance";
    [self.autoButton addTarget:self action:@selector(op_autoTapped) forControlEvents:UIControlEventTouchUpInside];
    OPAddHoverLift(self.autoButton);
    [self.adjustPanel addSubview:self.autoButton];

    self.chipsScroll = [[UIScrollView alloc] init];
    self.chipsScroll.showsHorizontalScrollIndicator = NO;
    self.chipsScroll.alwaysBounceHorizontal = YES;
    self.chipsScroll.backgroundColor = [UIColor blackColor];
    [self.adjustPanel addSubview:self.chipsScroll];

    UIFont *chipFont = [UIFont systemFontOfSize:13.0 weight:UIFontWeightMedium];
    for (NSInteger i = 0; i < OPAdjustmentCount; i++) {
        NSString *title = [OPEditModel titleForAdjustment:(OPAdjustment)i];
        UIButton *chip = [UIButton buttonWithType:UIButtonTypeSystem];
        [chip setTitle:title forState:UIControlStateNormal];
        chip.titleLabel.font = chipFont;
        [chip setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        chip.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.08];
        chip.layer.cornerRadius = 15.0;
        chip.tag = i;
        chip.accessibilityLabel = title;
        [chip addTarget:self action:@selector(op_chipTapped:) forControlEvents:UIControlEventTouchUpInside];
        OPAddHoverLift(chip);
        [self.chipsScroll addSubview:chip];
        [self.chipButtons addObject:chip];
    }

    self.adjustNameLabel = [UILabel new];
    self.adjustNameLabel.font = [UIFont systemFontOfSize:14.0 weight:UIFontWeightSemibold];
    self.adjustNameLabel.textColor = [UIColor whiteColor];
    [self.adjustPanel addSubview:self.adjustNameLabel];

    self.adjustValueLabel = [UILabel new];
    self.adjustValueLabel.font = [UIFont monospacedDigitSystemFontOfSize:13.0 weight:UIFontWeightMedium];
    self.adjustValueLabel.textColor = OPMutedTextColor();
    self.adjustValueLabel.textAlignment = NSTextAlignmentRight;
    [self.adjustPanel addSubview:self.adjustValueLabel];

    self.adjustResetButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.adjustResetButton setTitle:@"Reset" forState:UIControlStateNormal];
    self.adjustResetButton.titleLabel.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightMedium];
    [self.adjustResetButton setTitleColor:[UIColor systemBlueColor] forState:UIControlStateNormal];
    [self.adjustResetButton addTarget:self action:@selector(op_adjustResetTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.adjustPanel addSubview:self.adjustResetButton];

    self.adjustSlider = [[UISlider alloc] init];
    self.adjustSlider.continuous = YES;
    self.adjustSlider.minimumTrackTintColor = [UIColor whiteColor];
    self.adjustSlider.maximumTrackTintColor = [UIColor colorWithWhite:0.22 alpha:1.0];
    [self.adjustSlider addTarget:self action:@selector(op_adjustSliderChanged:) forControlEvents:UIControlEventValueChanged];
    [self.adjustPanel addSubview:self.adjustSlider];

    UILabel *hint = [UILabel new];
    hint.tag = 9101;
    hint.text = @"Drag a slider. Changes show live and save only when you tap Done.";
    hint.font = [UIFont systemFontOfSize:11.5 weight:UIFontWeightRegular];
    hint.textColor = OPMutedTextColor();
    hint.textAlignment = NSTextAlignmentCenter;
    [self.adjustPanel addSubview:hint];

    // ---- Filters ----
    UICollectionViewFlowLayout *flow = [UICollectionViewFlowLayout new];
    flow.scrollDirection = UICollectionViewScrollDirectionHorizontal;
    flow.itemSize = CGSizeMake(82.0, 112.0);
    flow.minimumLineSpacing = 8.0;
    flow.minimumInteritemSpacing = 8.0;
    flow.sectionInset = UIEdgeInsetsMake(8.0, 10.0, 8.0, 10.0);
    self.filterCollection = [[UICollectionView alloc] initWithFrame:CGRectZero collectionViewLayout:flow];
    self.filterCollection.backgroundColor = [UIColor blackColor];
    self.filterCollection.dataSource = self;
    self.filterCollection.delegate = self;
    self.filterCollection.showsHorizontalScrollIndicator = NO;
    self.filterCollection.alwaysBounceHorizontal = YES;
    [self.filterCollection registerClass:[OPFilterCell class] forCellWithReuseIdentifier:@"OPFilterCell"];
    [self.panel addSubview:self.filterCollection];

    // ---- Crop ----
    self.cropPanel = [UIView new];
    self.cropPanel.backgroundColor = [UIColor blackColor];
    [self.panel addSubview:self.cropPanel];

    NSArray<NSString *> *cropTitles = @[@"Rotate", @"Flip H", @"Flip V", @"Reset"];
    for (NSUInteger i = 0; i < cropTitles.count; i++) {
        UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
        [button setTitle:cropTitles[i] forState:UIControlStateNormal];
        button.titleLabel.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightMedium];
        [button setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        button.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.10];
        button.layer.cornerRadius = 8.0;
        button.tag = (NSInteger)i;
        [button addTarget:self action:@selector(op_cropButtonTapped:) forControlEvents:UIControlEventTouchUpInside];
        OPAddHoverLift(button);
        [self.cropPanel addSubview:button];
        [self.cropButtons addObject:button];
    }

    UIFont *rowFont = [UIFont systemFontOfSize:13.0 weight:UIFontWeightMedium];
    NSArray<NSString *> *rowTitles = @[@"Straighten", @"Perspective H", @"Perspective V"];
    for (NSUInteger i = 0; i < rowTitles.count; i++) {
        UILabel *name = [UILabel new];
        name.tag = 9200 + (NSInteger)i;
        name.text = rowTitles[i];
        name.font = rowFont;
        name.textColor = [UIColor colorWithWhite:0.84 alpha:1.0];
        [self.cropPanel addSubview:name];

        UILabel *value = [UILabel new];
        value.tag = 9210 + (NSInteger)i;
        value.font = [UIFont monospacedDigitSystemFontOfSize:12.5 weight:UIFontWeightMedium];
        value.textColor = OPMutedTextColor();
        value.textAlignment = NSTextAlignmentRight;
        [self.cropPanel addSubview:value];

        UISlider *slider = [[UISlider alloc] init];
        slider.tag = 9220 + (NSInteger)i;
        slider.continuous = YES;
        slider.minimumTrackTintColor = [UIColor whiteColor];
        slider.maximumTrackTintColor = [UIColor colorWithWhite:0.22 alpha:1.0];
        if (i == 0) {
            slider.minimumValue = -45.0;
            slider.maximumValue = 45.0;
            self.straightenSlider = slider;
            self.straightenValueLabel = value;
            [slider addTarget:self action:@selector(op_straightenChanged:) forControlEvents:UIControlEventValueChanged];
        } else if (i == 1) {
            slider.minimumValue = -1.0;
            slider.maximumValue = 1.0;
            self.perspectiveHSlider = slider;
            self.perspectiveHValueLabel = value;
            [slider addTarget:self action:@selector(op_perspectiveHChanged:) forControlEvents:UIControlEventValueChanged];
        } else {
            slider.minimumValue = -1.0;
            slider.maximumValue = 1.0;
            self.perspectiveVSlider = slider;
            self.perspectiveVValueLabel = value;
            [slider addTarget:self action:@selector(op_perspectiveVChanged:) forControlEvents:UIControlEventValueChanged];
        }
        [self.cropPanel addSubview:slider];
    }
    [self op_refreshAdjustmentUI];
    [self op_syncGeometryControls];
}

- (void)op_layoutPanels {
    CGFloat width = self.panel.bounds.size.width;
    if (width <= 0.0) return;
    CGFloat height = 214.0;
    self.adjustPanel.frame = CGRectMake(0.0, 0.0, width, height);
    self.filterCollection.frame = CGRectMake(0.0, 0.0, width, height);
    self.cropPanel.frame = CGRectMake(0.0, 0.0, width, height);

    // Adjust panel.
    self.autoButton.frame = CGRectMake(12.0, 10.0, 54.0, 30.0);
    self.chipsScroll.frame = CGRectMake(76.0, 9.0, MAX(0.0, width - 88.0), 32.0);
    CGFloat x = 0.0;
    for (UIButton *chip in self.chipButtons) {
        UIFont *font = chip.titleLabel.font;
        CGFloat textWidth = [chip.titleLabel.text sizeWithAttributes:@{NSFontAttributeName: font}].width;
        CGFloat chipWidth = ceil(textWidth) + 24.0;
        chip.frame = CGRectMake(x, 1.0, chipWidth, 30.0);
        x += chipWidth + 6.0;
    }
    self.chipsScroll.contentSize = CGSizeMake(MAX(0.0, x - 6.0), 32.0);
    self.adjustNameLabel.frame = CGRectMake(16.0, 52.0, MAX(0.0, width - 216.0), 24.0);
    self.adjustValueLabel.frame = CGRectMake(width - 196.0, 52.0, 112.0, 24.0);
    self.adjustResetButton.frame = CGRectMake(width - 76.0, 48.0, 64.0, 30.0);
    self.adjustSlider.frame = CGRectMake(16.0, 88.0, MAX(0.0, width - 32.0), 44.0);
    UIView *hint = [self.adjustPanel viewWithTag:9101];
    hint.frame = CGRectMake(16.0, 142.0, MAX(0.0, width - 32.0), 20.0);

    // Crop panel.
    CGFloat count = (CGFloat)self.cropButtons.count;
    CGFloat gap = 8.0;
    CGFloat buttonWidth = floor((width - 24.0 - gap * (count - 1.0)) / MAX(1.0, count));
    for (NSUInteger i = 0; i < self.cropButtons.count; i++) {
        self.cropButtons[i].frame = CGRectMake(12.0 + (CGFloat)i * (buttonWidth + gap), 6.0, buttonWidth, 34.0);
    }
    for (NSInteger i = 0; i < 3; i++) {
        CGFloat y = 50.0 + (CGFloat)i * 48.0;
        UIView *name = [self.cropPanel viewWithTag:9200 + i];
        UIView *value = [self.cropPanel viewWithTag:9210 + i];
        UIView *slider = [self.cropPanel viewWithTag:9220 + i];
        name.frame = CGRectMake(16.0, y + 10.0, 112.0, 24.0);
        slider.frame = CGRectMake(132.0, y + 2.0, MAX(0.0, width - 132.0 - 76.0), 40.0);
        value.frame = CGRectMake(width - 68.0, y + 10.0, 52.0, 24.0);
    }
}

- (void)op_updatePanelsVisibility {
    self.adjustPanel.hidden = (self.mode != OPEditorModeAdjust);
    self.filterCollection.hidden = (self.mode != OPEditorModeFilters);
    self.cropPanel.hidden = (self.mode != OPEditorModeCrop);
}

#pragma mark - Adjust actions

- (void)op_refreshAdjustmentUI {
    if (self.chipButtons.count == 0) return;
    for (NSInteger i = 0; i < (NSInteger)self.chipButtons.count; i++) {
        UIButton *chip = self.chipButtons[(NSUInteger)i];
        OPAdjustment adjustment = (OPAdjustment)i;
        BOOL selected = (adjustment == self.selectedAdjustment);
        BOOL modified = [self.model isAdjustmentModified:adjustment];
        NSString *title = [OPEditModel titleForAdjustment:adjustment];
        if (modified) title = [title stringByAppendingString:@" •"];
        [chip setTitle:title forState:UIControlStateNormal];
        chip.backgroundColor = selected ? [UIColor colorWithWhite:1.0 alpha:0.22] : [UIColor colorWithWhite:1.0 alpha:0.08];
        chip.accessibilityTraits = selected ? (UIAccessibilityTraitButton | UIAccessibilityTraitSelected) : UIAccessibilityTraitButton;
    }
    OPAdjustment selected = self.selectedAdjustment;
    self.adjustNameLabel.text = [OPEditModel titleForAdjustment:selected];
    self.adjustSlider.minimumValue = (float)[self.model minValueForAdjustment:selected];
    self.adjustSlider.maximumValue = (float)[self.model maxValueForAdjustment:selected];
    self.adjustSlider.value = (float)[self.model valueForAdjustment:selected];
    self.adjustValueLabel.text = [self.model displayValueForAdjustment:selected];
    self.adjustResetButton.enabled = [self.model isAdjustmentModified:selected];
    self.adjustResetButton.alpha = self.adjustResetButton.enabled ? 1.0 : 0.4;
}

- (void)op_chipTapped:(UIButton *)sender {
    NSInteger tag = sender.tag;
    if (tag < 0 || tag >= OPAdjustmentCount) return;
    self.selectedAdjustment = (OPAdjustment)tag;
    [self op_refreshAdjustmentUI];
}

- (void)op_adjustSliderChanged:(UISlider *)sender {
    [self.model setValue:(CGFloat)sender.value forAdjustment:self.selectedAdjustment];
    [self op_refreshAdjustmentUI];
    [self op_requestRender];
}

- (void)op_adjustResetTapped {
    [self.model setValue:[self.model defaultValueForAdjustment:self.selectedAdjustment]
          forAdjustment:self.selectedAdjustment];
    [self op_refreshAdjustmentUI];
    [self op_requestRender];
}

- (void)op_autoTapped {
    if (!self.sourcePreviewImage || !self.autoButton.enabled) return;
    CIImage *source = self.sourcePreviewImage;
    self.autoButton.enabled = NO;
    self.autoButton.alpha = 0.5;
    __weak typeof(self) weakSelf = self;
    dispatch_async(OPEditorRenderQueue(), ^{
        @autoreleasepool {
            CGFloat luminance = 0.5;
            @try {
                OPEditModel *probe = [OPEditModel new];
                luminance = [probe averageLuminanceOfImage:source];
            } @catch (NSException *exception) {
                (void)exception;
            }
            OPRunOnMain(^{
                OPEditorViewController *strongSelf = weakSelf;
                if (!strongSelf) return;
                strongSelf.autoButton.enabled = YES;
                strongSelf.autoButton.alpha = 1.0;
                [strongSelf.model applyAutoEnhanceForLuminance:luminance];
                [strongSelf op_refreshAdjustmentUI];
                [strongSelf op_requestRender];
            });
        }
    });
}

#include "OPEditorViewController+PanelsPart2.inc"
