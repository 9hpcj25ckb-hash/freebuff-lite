// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - grid support types and helpers (date headers, search, sections).

#import <UIKit/UIKit.h>
#import <Photos/Photos.h>

NS_ASSUME_NONNULL_BEGIN

// How the grid groups photos. The order matches the segmented control:
// Years / Months / Days / All Photos.
typedef NS_ENUM(NSInteger, OPGroupingMode) {
    OPGroupingModeYears = 0,
    OPGroupingModeMonths = 1,
    OPGroupingModeDays = 2,
    OPGroupingModeAll = 3,
};

// One display section of the grid: a range in the flat asset list, plus an
// optional date header ("2026", "December 2026" or "30 Dec 2026").
@interface OPDisplaySection : NSObject
@property (nonatomic, assign) NSRange range;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, assign) BOOL showsHeader;
@end

// Large date header above one grid section.
@interface OPDateHeaderView : UICollectionReusableView
@property (nonatomic, strong) UILabel *label;
@end

// Cheap text search on a background queue: dates (year, month name/number,
// day, today, yesterday) and kinds (video, photo, favorite, live, screenshot,
// panorama, hdr, slomo, timelapse). It never reads image contents.
NSArray<PHAsset *> *OPFilterAssets(NSArray<PHAsset *> *assets, NSString *query);

// Groups a sorted asset list into year, month or day sections, or one flat
// ungrouped section for All Photos.
NSArray<OPDisplaySection *> *OPBuildDisplaySections(NSArray<PHAsset *> *flatAssets, OPGroupingMode mode);

NS_ASSUME_NONNULL_END
