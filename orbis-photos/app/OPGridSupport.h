// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - grid support types and helpers (date headers, search, sections).

#import <UIKit/UIKit.h>
#import <Photos/Photos.h>

NS_ASSUME_NONNULL_BEGIN

// One display section of the grid: a range in the flat asset list, plus an
// optional date header.
@interface OPDisplaySection : NSObject
@property (nonatomic, assign) NSRange range;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, assign) BOOL showsHeader;
@end

// "Today", "Yesterday", "Mar 5" or "Mar 5, 2024" header view.
@interface OPDateHeaderView : UICollectionReusableView
@property (nonatomic, strong) UILabel *label;
@end

// Cheap text search on a background queue: dates (year, month name/number,
// day, today, yesterday) and kinds (video, photo, favorite, live, screenshot,
// panorama, hdr, slomo, timelapse). It never reads image contents.
NSArray<PHAsset *> *OPFilterAssets(NSArray<PHAsset *> *assets, NSString *query);

// Groups a sorted asset list into day sections, or one ungrouped section.
NSArray<OPDisplaySection *> *OPBuildDisplaySections(NSArray<PHAsset *> *flatAssets, BOOL groupByDate);

NS_ASSUME_NONNULL_END
