// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - full photo editor: crop/straighten/rotate/flip/perspective,
// filters, adjustments, auto-enhance, live preview and Save Changes / Save as
// Copy through PhotoKit.

#import <UIKit/UIKit.h>
#import <Photos/Photos.h>

NS_ASSUME_NONNULL_BEGIN

@interface OPEditorViewController : UIViewController

- (instancetype)initWithAsset:(PHAsset *)asset;

// Called after the editor closes. saved is YES when the photo or a copy was
// written. asCopy is YES for "Save as Copy".
@property (nonatomic, copy, nullable) void (^onSaved)(BOOL saved, BOOL asCopy);

@end

NS_ASSUME_NONNULL_END
