// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - thumbnail grid (all photos, one album, or one sidebar view).

#import <UIKit/UIKit.h>
#import <Photos/Photos.h>
#import "OPGridSupport.h"

NS_ASSUME_NONNULL_BEGIN

// Cheap metadata filter on the full library. No image data is read.
typedef NS_ENUM(NSInteger, OPGridFilter) {
    OPGridFilterAll = 0,
    OPGridFilterFavorites,
    OPGridFilterWithLocation,
};

@interface OPGridViewController : UIViewController

// All photos and videos in the library ("Library" sidebar row).
- (instancetype)initWithTitle:(NSString *)title;

// All photos and videos with a first grouping mode and a metadata filter.
- (instancetype)initWithTitle:(NSString *)title
                  initialMode:(OPGroupingMode)mode
                       filter:(OPGridFilter)filter;

// One album or smart album.
- (instancetype)initWithAssetCollection:(PHAssetCollection *)collection title:(NSString *)title;

// One system smart album (Hidden, Videos, Live Photos, Screenshots, ...).
- (instancetype)initWithSmartAlbumSubtype:(PHAssetCollectionSubtype)subtype title:(NSString *)title;

// When YES, the search field gets focus as soon as the grid appears.
@property (nonatomic, assign) BOOL autoFocusSearch;
// Sidebar hide/show button shown at the left of the navigation bar (root grids only).
@property (nonatomic, strong, nullable) UIBarButtonItem *sidebarToggleItem;

- (void)focusSearch;
// Stops search and editing before the grid is replaced.
- (void)prepareForRemoval;

@end

NS_ASSUME_NONNULL_END
