// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - Finder-style pitch-black sidebar (Photos source list).

#import <UIKit/UIKit.h>
#import <Photos/Photos.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, OPSidebarTag) {
    OPSidebarTagLibrary = 1,
    OPSidebarTagForYou,
    OPSidebarTagPeople,
    OPSidebarTagPlaces,
    OPSidebarTagFavorites,
    OPSidebarTagRecents,
    OPSidebarTagSearch,
    OPSidebarTagImports,
    OPSidebarTagDuplicates,
    OPSidebarTagHidden,
    OPSidebarTagRecentlyDeleted,
    OPSidebarTagVideos,
    OPSidebarTagLivePhotos,
    OPSidebarTagScreenshots,
    OPSidebarTagSlomo,
    OPSidebarTagTimelapse,
    OPSidebarTagPanoramas,
    OPSidebarTagSharedAlbums,
};

@interface OPSidebarItem : NSObject
@property (nonatomic, assign, readonly) NSInteger tag;
@property (nonatomic, copy, readonly) NSString *title;
@property (nonatomic, copy, readonly) NSString *symbol;
+ (instancetype)itemWithTag:(NSInteger)tag title:(NSString *)title symbol:(NSString *)symbol;
@end

@interface OPSidebarSection : NSObject
@property (nonatomic, copy, nullable) NSString *headerTitle;
@property (nonatomic, copy) NSArray<OPSidebarItem *> *items;
@property (nonatomic, assign) BOOL showsDividerBefore;
+ (instancetype)sectionWithTitle:(nullable NSString *)headerTitle
                           items:(NSArray<OPSidebarItem *> *)items
              showsDividerBefore:(BOOL)showsDividerBefore;
@end

@interface OPSidebarView : UIView

// Called when the user taps a row (also called for a tap on the current row).
@property (nonatomic, copy, nullable) void (^onSelect)(OPSidebarItem *item);
// Called when the gear button next to the "Photos" title is tapped.
@property (nonatomic, copy, nullable) void (^onSettings)(void);

// Drag-and-drop onto sidebar rows (asset ids in each drag item's localObject).
@property (nonatomic, copy, nullable) BOOL (^canDropOnItem)(OPSidebarItem *item);
@property (nonatomic, copy, nullable) void (^onDropAssets)(NSArray<PHAsset *> *assets, OPSidebarItem *item);

- (void)setSections:(NSArray<OPSidebarSection *> *)sections selectedTag:(NSInteger)tag;
- (void)selectTag:(NSInteger)tag;

@end

NS_ASSUME_NONNULL_END
