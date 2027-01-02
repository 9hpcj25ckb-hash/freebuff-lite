// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - photo editor model: Core Image pipeline for filters,
// adjustments, crop/straighten/rotate/flip/perspective and auto-enhance.

#import <UIKit/UIKit.h>
#import <CoreImage/CoreImage.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, OPAdjustment) {
    OPAdjustmentExposure = 0,
    OPAdjustmentBrilliance,
    OPAdjustmentHighlights,
    OPAdjustmentShadows,
    OPAdjustmentContrast,
    OPAdjustmentBrightness,
    OPAdjustmentBlackPoint,
    OPAdjustmentSaturation,
    OPAdjustmentVibrance,
    OPAdjustmentWarmth,
    OPAdjustmentTint,
    OPAdjustmentSharpness,
    OPAdjustmentDefinition,
    OPAdjustmentVignette,
    OPAdjustmentNoiseReduction,
    OPAdjustmentCount
};

// Shared Core Image context. It uses the CPU (software) renderer so previews
// and saves never touch the Metal driver from a background queue; on iPadOS 17
// that combination can crash on A10 iPads. Falls back to the default context.
CIContext *OPEditorSharedContext(void);
// Serial background queue for all editor Core Image work (previews, filter
// thumbnails, luminance analysis).
dispatch_queue_t OPEditorRenderQueue(void);

@interface OPEditModel : NSObject <NSCopying>

+ (NSArray<NSString *> *)filterNames;
+ (NSString *)filterNameAtIndex:(NSInteger)index;
+ (NSString *)titleForAdjustment:(OPAdjustment)adjustment;

@property (nonatomic, assign) NSInteger filterIndex;

@property (nonatomic, assign) CGFloat exposure;
@property (nonatomic, assign) CGFloat brilliance;
@property (nonatomic, assign) CGFloat highlights;
@property (nonatomic, assign) CGFloat shadows;
@property (nonatomic, assign) CGFloat contrast;
@property (nonatomic, assign) CGFloat brightness;
@property (nonatomic, assign) CGFloat blackPoint;
@property (nonatomic, assign) CGFloat saturation;
@property (nonatomic, assign) CGFloat vibrance;
@property (nonatomic, assign) CGFloat warmth;
@property (nonatomic, assign) CGFloat tint;
@property (nonatomic, assign) CGFloat sharpness;
@property (nonatomic, assign) CGFloat definition;
@property (nonatomic, assign) CGFloat vignette;
@property (nonatomic, assign) CGFloat noiseReduction;

// Geometry.
@property (nonatomic, assign) NSInteger quarterTurns;   // 0..3 clockwise quarter turns
@property (nonatomic, assign) CGFloat straighten;        // -45..45 degrees clockwise
@property (nonatomic, assign) BOOL flipHorizontal;
@property (nonatomic, assign) BOOL flipVertical;
@property (nonatomic, assign) CGFloat perspectiveH;      // -1..1 top/bottom width keystone
@property (nonatomic, assign) CGFloat perspectiveV;      // -1..1 left/right height keystone
@property (nonatomic, assign) CGRect cropRect;           // normalized, UIKit top-left origin

- (void)resetAdjustments;
- (void)resetGeometry;
- (BOOL)isDefault;

- (CGFloat)valueForAdjustment:(OPAdjustment)adjustment;
- (void)setValue:(CGFloat)value forAdjustment:(OPAdjustment)adjustment;
- (CGFloat)minValueForAdjustment:(OPAdjustment)adjustment;
- (CGFloat)maxValueForAdjustment:(OPAdjustment)adjustment;
- (CGFloat)defaultValueForAdjustment:(OPAdjustment)adjustment;
- (NSString *)displayValueForAdjustment:(OPAdjustment)adjustment;
- (BOOL)isAdjustmentModified:(OPAdjustment)adjustment;

// Color pipeline: filter preset, then adjustments. Keeps the input extent.
- (CIImage *)colorAdjustedImage:(CIImage *)input;
// Geometry: straighten, flips, quarter turns, perspective; optional crop.
- (CIImage *)geometryAdjustedImage:(CIImage *)input applyCrop:(BOOL)applyCrop;
// Color + geometry + crop.
- (CIImage *)renderedImage:(CIImage *)input;
// Auto-enhance from an image's brightness statistics. Updates adjustments.
- (void)autoEnhanceWithImage:(CIImage *)image;
// Brightness analysis alone (safe on a background queue) and the matching
// adjustment values applied on the main queue.
- (CGFloat)averageLuminanceOfImage:(CIImage *)image;
- (void)applyAutoEnhanceForLuminance:(CGFloat)luminance;

- (NSData *)adjustmentDataRepresentation;

@end

NS_ASSUME_NONNULL_END
