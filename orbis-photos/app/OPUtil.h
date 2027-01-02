// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - shared helpers.
// Thumbnail caching/cancellation ideas adapted from MacStatusBar&Dock's Finder
// (BesiktasliSeba, GPL-3.0, https://github.com/BesiktasliSeba/MacStatusBarAndDock).
// See LICENSE and NOTICE.

#import <UIKit/UIKit.h>
#import <Photos/Photos.h>

NS_ASSUME_NONNULL_BEGIN

void OPRunOnMain(dispatch_block_t block);

// Subtle iPad pointer hover lift for toolbar buttons and pills.
void OPAddHoverLift(UIView *view);

// Theme: true black backgrounds with legible text and hairline dividers.
UIColor *OPHairlineColor(void);
UIColor *OPMutedTextColor(void);

// Photo library access (read/write). The completion block always runs on the main queue.
BOOL OPIsAuthorizedStatus(PHAuthorizationStatus status);
void OPRequestPhotoAccess(void (^completion)(BOOL allowed, BOOL limited));

// Thumbnail options for the grid and album posters: opportunistic delivery
// (a small fast placeholder first, then the sharp thumbnail) and fast resize.
PHImageRequestOptions *OPGridImageOptions(void);
// Viewer options: one high-quality screen-sized image per page.
PHImageRequestOptions *OPViewerImageOptions(void);

// Formatting.
NSString *OPFormatDuration(NSTimeInterval seconds);
NSString *OPFormatDateMedium(NSDate * _Nullable date);
NSString *OPFormatDateLong(NSDate * _Nullable date);
NSDateFormatter *OPDateFormatterWithTemplate(NSString *format);
NSString *OPAssetTypeText(PHAsset *asset);
NSString *OPAssetFilename(PHAsset *asset);
NSString *OPAssetAccessibilityLabel(PHAsset *asset);

// Library changes. PhotoKit shows its own confirmation prompt for deletes and edits.
void OPSetFavorite(NSArray<PHAsset *> *assets, BOOL favorite,
                   void (^ _Nullable completion)(BOOL success, NSError * _Nullable error));
void OPDeleteAssets(NSArray<PHAsset *> *assets,
                    void (^ _Nullable completion)(BOOL success, NSError * _Nullable error));
BOOL OPIsUserCancelledError(NSError * _Nullable error);
void OPPresentAlert(UIViewController *presenter, NSString *title, NSString * _Nullable message);

// Sharing: copies the original to a temporary file off the main thread, then
// opens the system share sheet (which includes "Save to Files" and other apps).
void OPCleanupShareTmp(void);
@interface OPShareHelper : NSObject
+ (void)shareAssets:(NSArray<PHAsset *> *)assets
     fromController:(UIViewController *)controller
         sourceView:(nullable UIView *)sourceView
         sourceItem:(nullable UIBarButtonItem *)sourceItem;
@end

NS_ASSUME_NONNULL_END
