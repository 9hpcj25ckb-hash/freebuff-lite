// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - private settings interface shared by the main file and the
// row/cell category.

#import "OPSettingsViewController.h"
#import "OPPrefs.h"
#import "OPCore.h"
#import "OPUtil.h"
#import "OPLockManager.h"

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, OPSettingsSection) {
    OPSettingsSectionSidebar = 0,
    OPSettingsSectionGrid,
    OPSettingsSectionOverride,
    OPSettingsSectionLock,
    OPSettingsSectionLockOptions,
    OPSettingsSectionTiming,
    OPSettingsSectionThumbnails,
    OPSettingsSectionSharing,
    OPSettingsSectionAbout,
    OPSettingsSectionCount
};

enum {
    OPSliderTagColumns = 101,
    OPSliderTagCache = 102,
};
enum {
    OPSegmentTagLockType = 201,
    OPSegmentTagDigits = 202,
    OPSegmentTagPatternGrid = 203,
    OPSegmentTagGrace = 204,
    OPSegmentTagThumbQuality = 205,
    OPSegmentTagShareSize = 206,
};

@interface OPKeySwitch : UISwitch
@property (nonatomic, copy) NSString *prefKey;
@end

@interface OPSliderCell : UITableViewCell
@property (nonatomic, strong) UILabel *opTitleLabel;
@property (nonatomic, strong) UILabel *opValueLabel;
@property (nonatomic, strong) UISlider *opSlider;
@end

@interface OPSettingsViewController () <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, strong) UITableView *tableView;
@end

@interface OPSettingsViewController (OPRows)
- (NSString *)op_columnsDetailForColumns:(NSInteger)columns;
@end

NS_ASSUME_NONNULL_END
