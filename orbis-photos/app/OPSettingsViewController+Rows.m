// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - settings row builders, switch/slider cells and table row
// configuration (kept apart from the main settings controller file).

#import "OPSettingsViewController+Private.h"

#pragma mark - Small helper views

@implementation OPKeySwitch
@end

@implementation OPSliderCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
    if (!self) return nil;
    self.backgroundColor = [UIColor blackColor];
    self.contentView.backgroundColor = [UIColor blackColor];
    self.selectionStyle = UITableViewCellSelectionStyleNone;
    _opTitleLabel = [UILabel new];
    _opTitleLabel.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightRegular];
    _opTitleLabel.textColor = [UIColor whiteColor];
    [self.contentView addSubview:_opTitleLabel];
    _opValueLabel = [UILabel new];
    _opValueLabel.font = [UIFont monospacedDigitSystemFontOfSize:13.5 weight:UIFontWeightMedium];
    _opValueLabel.textColor = OPMutedTextColor();
    _opValueLabel.textAlignment = NSTextAlignmentRight;
    [self.contentView addSubview:_opValueLabel];
    _opSlider = [UISlider new];
    _opSlider.minimumTrackTintColor = [UIColor systemBlueColor];
    _opSlider.maximumTrackTintColor = [UIColor colorWithWhite:0.26 alpha:1.0];
    [self.contentView addSubview:_opSlider];
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat width = self.contentView.bounds.size.width;
    self.opTitleLabel.frame = CGRectMake(16.0, 8.0, MAX(0.0, width - 140.0), 22.0);
    self.opValueLabel.frame = CGRectMake(MAX(16.0, width - 150.0), 8.0, 134.0, 22.0);
    self.opSlider.frame = CGRectMake(14.0, 32.0, MAX(0.0, width - 28.0), 28.0);
}

@end

#pragma clang diagnostic ignored "-Wobjc-protocol-method-implementation"

@implementation OPSettingsViewController (OPRows)

#pragma mark - Cell builders

- (UITableViewCell *)op_baseCell {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];
    cell.backgroundColor = [UIColor blackColor];
    cell.contentView.backgroundColor = [UIColor blackColor];
    cell.textLabel.textColor = [UIColor whiteColor];
    cell.textLabel.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightRegular];
    cell.detailTextLabel.textColor = OPMutedTextColor();
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    return cell;
}

- (UITableViewCell *)op_switchCellTitle:(NSString *)title key:(NSString *)key on:(BOOL)on enabled:(BOOL)enabled {
    UITableViewCell *cell = [self op_baseCell];
    cell.textLabel.text = title;
    OPKeySwitch *toggle = [[OPKeySwitch alloc] initWithFrame:CGRectMake(0.0, 0.0, 51.0, 31.0)];
    toggle.prefKey = key;
    toggle.on = on;
    toggle.enabled = enabled;
    toggle.onTintColor = [UIColor systemBlueColor];
    toggle.accessibilityLabel = title;
    [toggle addTarget:self action:@selector(op_switchChanged:) forControlEvents:UIControlEventValueChanged];
    cell.accessoryView = toggle;
    if (!enabled) {
        cell.textLabel.textColor = [UIColor colorWithWhite:0.5 alpha:1.0];
        toggle.alpha = 0.5;
    }
    return cell;
}

- (UITableViewCell *)op_segmentCellTitle:(NSString *)title
                                   items:(NSArray<NSString *> *)items
                                 segment:(NSInteger)index
                                     tag:(NSInteger)tag
                                 enabled:(BOOL)enabled {
    UITableViewCell *cell = [self op_baseCell];
    cell.textLabel.text = title;
    cell.textLabel.font = [UIFont systemFontOfSize:14.0 weight:UIFontWeightRegular];
    UISegmentedControl *control = [[UISegmentedControl alloc] initWithItems:items];
    NSInteger count = (NSInteger)items.count;
    CGFloat width = count <= 2 ? 196.0 : (count == 3 ? 236.0 : (count == 4 ? 282.0 : 290.0));
    control.frame = CGRectMake(0.0, 0.0, width, 32.0);
    control.selectedSegmentIndex = (index >= 0 && index < count) ? index : UISegmentedControlNoSegment;
    control.tag = tag;
    control.enabled = enabled;
    control.accessibilityLabel = title;
    [control addTarget:self action:@selector(op_segmentChanged:) forControlEvents:UIControlEventValueChanged];
    cell.accessoryView = control;
    if (!enabled) {
        cell.textLabel.textColor = [UIColor colorWithWhite:0.5 alpha:1.0];
        control.alpha = 0.45;
    }
    return cell;
}

- (OPSliderCell *)op_sliderCellTitle:(NSString *)title
                                 tag:(NSInteger)tag
                                 min:(CGFloat)minValue
                                 max:(CGFloat)maxValue
                               value:(CGFloat)value
                              detail:(NSString *)detail {
    OPSliderCell *cell = [[OPSliderCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    cell.opTitleLabel.text = title;
    cell.opSlider.minimumValue = minValue;
    cell.opSlider.maximumValue = maxValue;
    cell.opSlider.value = value;
    cell.opSlider.continuous = NO;
    cell.opSlider.tag = tag;
    cell.opSlider.accessibilityLabel = title;
    [cell.opSlider addTarget:self action:@selector(op_sliderChanged:) forControlEvents:UIControlEventValueChanged];
    cell.opValueLabel.text = detail;
    return cell;
}

- (NSString *)op_columnsDetailForColumns:(NSInteger)columns {
    if (columns <= 0) return @"Auto (4 / 6)";
    return [NSString stringWithFormat:@"%ld columns", (long)columns];
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    (void)tableView;
    if (indexPath.section == OPSettingsSectionSidebar) {
        return [self op_switchCellTitle:@"Hide Sidebar"
                                    key:OPKeySidebarHidden
                                     on:[OPPrefs sidebarHidden]
                                enabled:YES];
    }
    if (indexPath.section == OPSettingsSectionGrid) {
        NSInteger columns = MAX(0, MIN(10, [OPPrefs gridColumns]));
        return [self op_sliderCellTitle:@"Grid Columns"
                                    tag:OPSliderTagColumns
                                    min:0.0
                                    max:9.0
                                  value:(columns <= 0 ? 0.0 : (CGFloat)(columns - 1))
                                 detail:[self op_columnsDetailForColumns:columns]];
    }
    if (indexPath.section == OPSettingsSectionOverride) {
        return [self op_switchCellTitle:@"Open Orbis Photos instead of Photos"
                                    key:OPKeyPhotoOverrideEnabled
                                     on:[OPPrefs photoOverrideEnabled]
                                enabled:YES];
    }
    if (indexPath.section == OPSettingsSectionLock) {
        OPLockManager *manager = [OPLockManager shared];
        BOOL hasSecret = [manager hasSecret];
        BOOL active = [manager isLockActive];
        if (indexPath.row == 0) {
            UITableViewCell *cell = [self op_baseCell];
            cell.textLabel.text = @"Lock Status";
            if (!hasSecret) {
                cell.detailTextLabel.text = @"Off";
            } else {
                NSString *kind = ([OPPrefs lockMode] == OPLockModePattern) ? @"Pattern" : @"Passcode";
                cell.detailTextLabel.text = active ? kind : [kind stringByAppendingString:@" (off)"];
            }
            return cell;
        }
        UITableViewCell *cell = [self op_baseCell];
        cell.textLabel.textColor = [UIColor systemBlueColor];
        cell.selectionStyle = UITableViewCellSelectionStyleDefault;
        if (indexPath.row == 1) {
            cell.textLabel.text = hasSecret ? @"Change Lock…" : @"Set Passcode or Pattern…";
        } else {
            cell.textLabel.text = @"Remove Lock…";
            cell.textLabel.textColor = [UIColor systemRedColor];
        }
        return cell;
    }
    if (indexPath.section == OPSettingsSectionLockOptions) {
        BOOL hasSecret = [[OPLockManager shared] hasSecret];
        BOOL pattern = ([OPPrefs lockMode] == OPLockModePattern);
        BOOL alnum = [OPPrefs lockPassAlnum];
        if (indexPath.row == 0) {
            return [self op_segmentCellTitle:@"Lock Type"
                                       items:@[@"Passcode", @"Pattern"]
                                     segment:(pattern ? 1 : 0)
                                         tag:OPSegmentTagLockType
                                     enabled:!hasSecret];
        }
        if (indexPath.row == 1) {
            return [self op_switchCellTitle:@"Letters & Numbers"
                                        key:OPKeyLockPassAlnum
                                         on:alnum
                                    enabled:(!hasSecret && !pattern)];
        }
        if (indexPath.row == 2) {
            NSInteger length = MAX(4, MIN(8, [OPPrefs lockPassLength]));
            return [self op_segmentCellTitle:@"Digits"
                                       items:@[@"4", @"5", @"6", @"7", @"8"]
                                     segment:(length - 4)
                                         tag:OPSegmentTagDigits
                                     enabled:(!hasSecret && !pattern && !alnum)];
        }
        NSInteger grid = ([OPPrefs lockPatternGrid] == 4) ? 4 : 3;
        return [self op_segmentCellTitle:@"Pattern Grid"
                                   items:@[@"3 × 3", @"4 × 4"]
                                 segment:(grid == 4 ? 1 : 0)
                                     tag:OPSegmentTagPatternGrid
                                 enabled:(!hasSecret && pattern)];
    }
    if (indexPath.section == OPSettingsSectionTiming) {
        NSInteger grace = [OPPrefs lockGraceSeconds];
        NSArray<NSNumber *> *values = @[@15, @30, @60, @300];
        NSInteger index = 2;
        for (NSUInteger i = 0; i < values.count; i++) {
            if (values[i].integerValue == grace) { index = (NSInteger)i; break; }
        }
        return [self op_segmentCellTitle:@"Ask Again After"
                                   items:@[@"15 s", @"30 s", @"60 s", @"5 min"]
                                 segment:index
                                     tag:OPSegmentTagGrace
                                 enabled:YES];
    }
    if (indexPath.section == OPSettingsSectionThumbnails) {
        if (indexPath.row == 0) {
            return [self op_segmentCellTitle:@"Thumbnail Quality"
                                       items:@[@"Fast", @"Balanced", @"Sharp"]
                                     segment:OPThumbQualityClamped((int)[OPPrefs thumbQuality])
                                         tag:OPSegmentTagThumbQuality
                                     enabled:YES];
        }
        NSInteger megabytes = OPCacheMBClamped((int)[OPPrefs cacheMB]);
        return [self op_sliderCellTitle:@"Cache Size"
                                    tag:OPSliderTagCache
                                    min:16.0
                                    max:128.0
                                  value:(CGFloat)megabytes
                                 detail:[NSString stringWithFormat:@"%ld MB", (long)megabytes]];
    }
    if (indexPath.section == OPSettingsSectionSharing) {
        NSArray<NSNumber *> *values = @[@0, @1024, @2048, @4096];
        NSInteger stored = [OPPrefs shareMaxDimension];
        NSInteger index = 2;
        for (NSUInteger i = 0; i < values.count; i++) {
            if (values[i].integerValue == stored) { index = (NSInteger)i; break; }
        }
        return [self op_segmentCellTitle:@"Share Photo Size"
                                   items:@[@"Original", @"1024", @"2048", @"4096"]
                                 segment:index
                                     tag:OPSegmentTagShareSize
                                 enabled:YES];
    }
    UITableViewCell *cell = [self op_baseCell];
    cell.textLabel.text = @"Version";
    cell.detailTextLabel.text = @"1.2.0";
    return cell;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    (void)tableView;
    if (indexPath.section == OPSettingsSectionGrid ||
        (indexPath.section == OPSettingsSectionThumbnails && indexPath.row == 1)) {
        return 68.0;
    }
    return 46.0;
}

@end
