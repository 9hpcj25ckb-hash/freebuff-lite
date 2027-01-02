// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - crop overlay for the editor: dimmed outside area, crop border,
// rule-of-thirds grid and corner handles. Drag inside to move, corners or edges
// to resize.

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface OPEditorCropView : UIView

// Aspect-fit frame of the displayed image in this view's coordinates.
@property (nonatomic, assign) CGRect imageFrame;
// Crop rectangle normalized to the image (0..1, UIKit top-left origin).
@property (nonatomic, assign) CGRect cropRectNormalized;
// Called after a drag finishes with the new normalized crop rectangle.
@property (nonatomic, copy, nullable) void (^onCropChanged)(CGRect normalized);

@end

NS_ASSUME_NONNULL_END
