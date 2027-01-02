// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - photo editor model: Core Image pipeline.
//
// All adjustments are real Core Image filters; a few are approximations of the
// system Photos sliders (brilliance and definition combine filters) because the
// system adjustment internals are private. Geometry is applied after color.
//
// Rendering: Core Image draws into one reusable 1024x1024 RGBA8 Quartz bitmap
// through a CIContext created with +contextWithCGContext:options: (the
// CPU/Quartz route; kCIContextUseSoftwareRenderer is macOS-only and ignored on
// iOS). Nothing here runs during editor open: the context and bitmap are made
// lazily on the editor's render queue, only when an edit needs a render.
// Saving renders into its own full-size bitmap and writes JPEG with ImageIO.

#import "OPEditorModel.h"
#import "OPDiag.h"
#import <math.h>

static inline CGFloat OPClamp(CGFloat value, CGFloat low, CGFloat high) {
    return value < low ? low : (value > high ? high : value);
}

// Shared CPU render surface: a 1024x1024 RGBA8 bitmap and the Core Image
// context bound to it. Created once, lazily, on the editor's serial render
// queue (never on the main thread and never while the editor opens).
static CGContextRef sOPSurfaceBitmap = NULL;
static const size_t kOPSurfaceSide = 1024;

CIContext *OPEditorSharedContext(void) {
    static CIContext *context;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        OPDiagLog(@"editor context: creating (CPU CGContext)");
        @try {
            CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
            if (space) {
                sOPSurfaceBitmap = CGBitmapContextCreate(NULL, kOPSurfaceSide, kOPSurfaceSide, 8,
                                                         kOPSurfaceSide * 4, space,
                                                         kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
                CGColorSpaceRelease(space);
            }
            if (sOPSurfaceBitmap) {
                CGContextSetInterpolationQuality(sOPSurfaceBitmap, kCGInterpolationHigh);
                NSDictionary<CIContextOption, id> *options = @{kCIContextCacheIntermediates: @NO};
                context = [CIContext contextWithCGContext:sOPSurfaceBitmap options:options];
            }
        } @catch (NSException *exception) {
            OPDiagLog(@"editor context: exception %@ — %@", exception.name ?: @"?", exception.reason ?: @"?");
            context = nil;
        }
        OPDiagLog(@"editor context: %@", context ? @"ready (CPU CGContext)" : @"unavailable");
    });
    return context;
}

UIImage *OPEditorRenderImage(CIImage *image, CGFloat maxSide) {
    if (!image) return nil;
    CIContext *context = OPEditorSharedContext();
    if (!context || !sOPSurfaceBitmap) return nil;
    UIImage *result = nil;
    @try {
        CGRect extent = image.extent;
        if (CGRectIsEmpty(extent) || CGRectIsInfinite(extent)) return nil;
        CGFloat w = extent.size.width;
        CGFloat h = extent.size.height;
        if (w < 1.0 || h < 1.0) return nil;
        CGFloat side = MAX(w, h);
        CGFloat scale = 1.0;
        if (maxSide > 0.0 && side > maxSide) scale = maxSide / side;
        if (side * scale > (CGFloat)kOPSurfaceSide) scale = (CGFloat)kOPSurfaceSide / side;
        size_t outW = (size_t)MAX(1.0, round(w * scale));
        size_t outH = (size_t)MAX(1.0, round(h * scale));
        if (outW > kOPSurfaceSide) outW = kOPSurfaceSide;
        if (outH > kOPSurfaceSide) outH = kOPSurfaceSide;
        CGContextClearRect(sOPSurfaceBitmap, CGRectMake(0.0, 0.0, (CGFloat)kOPSurfaceSide, (CGFloat)kOPSurfaceSide));
        // Draw at the top of Quartz space (y up) so the result starts at pixel row 0.
        [context drawImage:image
                    inRect:CGRectMake(0.0, (CGFloat)kOPSurfaceSide - (CGFloat)outH, (CGFloat)outW, (CGFloat)outH)
                  fromRect:extent];
        CGImageRef full = CGBitmapContextCreateImage(sOPSurfaceBitmap);
        if (full) {
            CGImageRef cropped = CGImageCreateWithImageInRect(full, CGRectMake(0.0, 0.0, (CGFloat)outW, (CGFloat)outH));
            CGImageRelease(full);
            if (cropped) {
                result = [UIImage imageWithCGImage:cropped];
                CGImageRelease(cropped);
            }
        }
    } @catch (NSException *exception) {
        OPDiagLog(@"editor render exception: %@", exception.reason ?: @"?");
        result = nil;
    }
    return result;
}

dispatch_queue_t OPEditorRenderQueue(void) {
    static dispatch_queue_t queue;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        dispatch_queue_attr_t attr = dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL,
                                                                            QOS_CLASS_USER_INITIATED, 0);
        queue = dispatch_queue_create("com.nirab.orbisphotos.editor.render", attr);
    });
    return queue;
}

static CIImage *OPApplyFilter(CIImage *image, NSString *name, NSDictionary<NSString *, id> *parameters) {
    @try {
        CIFilter *filter = [CIFilter filterWithName:name];
        if (!filter) return image;
        [filter setValue:image forKey:kCIInputImageKey];
        for (NSString *key in parameters) {
            [filter setValue:parameters[key] forKey:key];
        }
        CIImage *output = filter.outputImage;
        if (output) return output;
    } @catch (NSException *exception) {
        (void)exception;
    }
    return image;
}

CGFloat OPEditorAverageLuminance(CIImage *image) {
    CGFloat luminance = 0.5;
    if (!image) return luminance;
    CIContext *context = OPEditorSharedContext();
    if (!context || !sOPSurfaceBitmap) return luminance;
    @try {
        CGRect extent = image.extent;
        CGFloat side = MAX(extent.size.width, extent.size.height);
        if (side > 1.0) {
            CGFloat scale = 64.0 / side;
            CIImage *small = [image imageByApplyingTransform:CGAffineTransformMakeScale(scale, scale)];
            CIImage *average = OPApplyFilter(small, @"CIAreaAverage", @{
                @"inputExtent": [CIVector vectorWithCGRect:small.extent],
            });
            CGContextClearRect(sOPSurfaceBitmap, CGRectMake(0.0, 0.0, (CGFloat)kOPSurfaceSide, (CGFloat)kOPSurfaceSide));
            [context drawImage:average
                        inRect:CGRectMake(0.0, (CGFloat)kOPSurfaceSide - 1.0, 1.0, 1.0)
                      fromRect:average.extent];
            unsigned char *pixel = (unsigned char *)CGBitmapContextGetData(sOPSurfaceBitmap);
            if (pixel) {
                luminance = (0.2126 * pixel[0] + 0.7152 * pixel[1] + 0.0722 * pixel[2]) / 255.0;
            }
        }
    } @catch (NSException *exception) {
        OPDiagLog(@"editor auto exception: %@", exception.reason ?: @"?");
        luminance = 0.5;
    }
    return luminance;
}

static CIImage *OPApplyToneCurve(CIImage *image, CGPoint p0, CGPoint p1, CGPoint p2, CGPoint p3, CGPoint p4) {
    return OPApplyFilter(image, @"CIToneCurve", @{
        @"inputPoint0": [CIVector vectorWithX:p0.x Y:p0.y],
        @"inputPoint1": [CIVector vectorWithX:p1.x Y:p1.y],
        @"inputPoint2": [CIVector vectorWithX:p2.x Y:p2.y],
        @"inputPoint3": [CIVector vectorWithX:p3.x Y:p3.y],
        @"inputPoint4": [CIVector vectorWithX:p4.x Y:p4.y],
    });
}

static CIImage *OPApplyWarmth(CIImage *image, CGFloat warmth, CGFloat tint) {
    // CITemperatureAndTint: neutral 6500 K is the source white point; a lower
    // target temperature adds warmth (orange), a higher one adds cool blue.
    // Tint shifts the target neutral on the green-magenta axis.
    CGFloat targetTemperature = 6500.0 - warmth * 2500.0;
    CGFloat targetTint = -tint * 120.0;
    return OPApplyFilter(image, @"CITemperatureAndTint", @{
        @"inputNeutral": [CIVector vectorWithX:6500.0 Y:0.0],
        @"inputTargetNeutral": [CIVector vectorWithX:targetTemperature Y:targetTint],
    });
}

static CIImage *OPCropToExtent(CIImage *image, CGRect extent) {
    CGRect e = image.extent;
    if (CGRectIsInfinite(e) || CGRectIsEmpty(e)) return image;
    if (!CGRectIsInfinite(extent) && !CGRectIsEmpty(extent)) {
        return [image imageByCroppingToRect:extent];
    }
    return image;
}

static CIImage *OPNormalizeOrigin(CIImage *image) {
    CGRect e = image.extent;
    if (CGRectIsInfinite(e) || CGRectIsEmpty(e)) return image;
    if (fabs(e.origin.x) < 0.001 && fabs(e.origin.y) < 0.001) return image;
    return [image imageByApplyingTransform:CGAffineTransformMakeTranslation(-e.origin.x, -e.origin.y)];
}

@implementation OPEditModel

+ (NSArray<NSString *> *)filterNames {
    static NSArray<NSString *> *names;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        names = @[@"Original", @"Vivid", @"Vivid Warm", @"Vivid Cool", @"Dramatic",
                  @"Dramatic Warm", @"Dramatic Cool", @"Mono", @"Silvertone", @"Noir",
                  @"Chrome", @"Process", @"Transfer", @"Instant", @"Fade", @"Tonal"];
    });
    return names;
}

+ (NSString *)filterNameAtIndex:(NSInteger)index {
    NSArray<NSString *> *names = [self filterNames];
    if (index < 0 || index >= (NSInteger)names.count) return names.firstObject;
    return names[(NSUInteger)index];
}

+ (NSString *)titleForAdjustment:(OPAdjustment)adjustment {
    switch (adjustment) {
        case OPAdjustmentExposure: return @"Exposure";
        case OPAdjustmentBrilliance: return @"Brilliance";
        case OPAdjustmentHighlights: return @"Highlights";
        case OPAdjustmentShadows: return @"Shadows";
        case OPAdjustmentContrast: return @"Contrast";
        case OPAdjustmentBrightness: return @"Brightness";
        case OPAdjustmentBlackPoint: return @"Black Point";
        case OPAdjustmentSaturation: return @"Saturation";
        case OPAdjustmentVibrance: return @"Vibrance";
        case OPAdjustmentWarmth: return @"Warmth";
        case OPAdjustmentTint: return @"Tint";
        case OPAdjustmentSharpness: return @"Sharpness";
        case OPAdjustmentDefinition: return @"Definition";
        case OPAdjustmentVignette: return @"Vignette";
        case OPAdjustmentNoiseReduction: return @"Noise Reduction";
        default: return @"Adjust";
    }
}

- (instancetype)init {
    self = [super init];
    if (!self) return nil;
    _filterIndex = 0;
    _cropRect = CGRectMake(0.0, 0.0, 1.0, 1.0);
    return self;
}

- (id)copyWithZone:(NSZone *)zone {
    (void)zone;
    OPEditModel *copy = [[OPEditModel alloc] init];
    copy.filterIndex = self.filterIndex;
    for (NSInteger i = 0; i < OPAdjustmentCount; i++) {
        OPAdjustment adjustment = (OPAdjustment)i;
        [copy setValue:[self valueForAdjustment:adjustment] forAdjustment:adjustment];
    }
    copy.quarterTurns = self.quarterTurns;
    copy.straighten = self.straighten;
    copy.flipHorizontal = self.flipHorizontal;
    copy.flipVertical = self.flipVertical;
    copy.perspectiveH = self.perspectiveH;
    copy.perspectiveV = self.perspectiveV;
    copy.cropRect = self.cropRect;
    return copy;
}

#pragma mark - Adjustment access

- (CGFloat)minValueForAdjustment:(OPAdjustment)adjustment {
    switch (adjustment) {
        case OPAdjustmentExposure: return -2.0;
        case OPAdjustmentSharpness:
        case OPAdjustmentDefinition:
        case OPAdjustmentNoiseReduction: return 0.0;
        default: return -1.0;
    }
}

- (CGFloat)maxValueForAdjustment:(OPAdjustment)adjustment {
    switch (adjustment) {
        case OPAdjustmentExposure: return 2.0;
        case OPAdjustmentSharpness:
        case OPAdjustmentDefinition:
        case OPAdjustmentNoiseReduction: return 1.0;
        default: return 1.0;
    }
}

- (CGFloat)defaultValueForAdjustment:(OPAdjustment)adjustment {
    (void)adjustment;
    return 0.0;
}

- (CGFloat)valueForAdjustment:(OPAdjustment)adjustment {
    switch (adjustment) {
        case OPAdjustmentExposure: return self.exposure;
        case OPAdjustmentBrilliance: return self.brilliance;
        case OPAdjustmentHighlights: return self.highlights;
        case OPAdjustmentShadows: return self.shadows;
        case OPAdjustmentContrast: return self.contrast;
        case OPAdjustmentBrightness: return self.brightness;
        case OPAdjustmentBlackPoint: return self.blackPoint;
        case OPAdjustmentSaturation: return self.saturation;
        case OPAdjustmentVibrance: return self.vibrance;
        case OPAdjustmentWarmth: return self.warmth;
        case OPAdjustmentTint: return self.tint;
        case OPAdjustmentSharpness: return self.sharpness;
        case OPAdjustmentDefinition: return self.definition;
        case OPAdjustmentVignette: return self.vignette;
        case OPAdjustmentNoiseReduction: return self.noiseReduction;
        default: return 0.0;
    }
}

- (void)setValue:(CGFloat)value forAdjustment:(OPAdjustment)adjustment {
    CGFloat clamped = OPClamp(value, [self minValueForAdjustment:adjustment], [self maxValueForAdjustment:adjustment]);
    switch (adjustment) {
        case OPAdjustmentExposure: self.exposure = clamped; break;
        case OPAdjustmentBrilliance: self.brilliance = clamped; break;
        case OPAdjustmentHighlights: self.highlights = clamped; break;
        case OPAdjustmentShadows: self.shadows = clamped; break;
        case OPAdjustmentContrast: self.contrast = clamped; break;
        case OPAdjustmentBrightness: self.brightness = clamped; break;
        case OPAdjustmentBlackPoint: self.blackPoint = clamped; break;
        case OPAdjustmentSaturation: self.saturation = clamped; break;
        case OPAdjustmentVibrance: self.vibrance = clamped; break;
        case OPAdjustmentWarmth: self.warmth = clamped; break;
        case OPAdjustmentTint: self.tint = clamped; break;
        case OPAdjustmentSharpness: self.sharpness = clamped; break;
        case OPAdjustmentDefinition: self.definition = clamped; break;
        case OPAdjustmentVignette: self.vignette = clamped; break;
        case OPAdjustmentNoiseReduction: self.noiseReduction = clamped; break;
        default: break;
    }
}

- (NSString *)displayValueForAdjustment:(OPAdjustment)adjustment {
    CGFloat value = [self valueForAdjustment:adjustment];
    if (adjustment == OPAdjustmentExposure) {
        return [NSString stringWithFormat:@"%+.2f EV", value];
    }
    return [NSString stringWithFormat:@"%+ld", (long)lround(value * 100.0)];
}

- (BOOL)isAdjustmentModified:(OPAdjustment)adjustment {
    return fabs([self valueForAdjustment:adjustment] - [self defaultValueForAdjustment:adjustment]) > 0.0005;
}

- (void)resetAdjustments {
    for (NSInteger i = 0; i < OPAdjustmentCount; i++) {
        [self setValue:0.0 forAdjustment:(OPAdjustment)i];
    }
}

- (void)resetGeometry {
    self.quarterTurns = 0;
    self.straighten = 0.0;
    self.flipHorizontal = NO;
    self.flipVertical = NO;
    self.perspectiveH = 0.0;
    self.perspectiveV = 0.0;
    self.cropRect = CGRectMake(0.0, 0.0, 1.0, 1.0);
}

- (BOOL)isDefault {
    if (self.filterIndex != 0) return NO;
    for (NSInteger i = 0; i < OPAdjustmentCount; i++) {
        if ([self isAdjustmentModified:(OPAdjustment)i]) return NO;
    }
    if (self.quarterTurns % 4 != 0) return NO;
    if (fabs(self.straighten) > 0.0005) return NO;
    if (self.flipHorizontal || self.flipVertical) return NO;
    if (fabs(self.perspectiveH) > 0.0005 || fabs(self.perspectiveV) > 0.0005) return NO;
    if (!CGRectEqualToRect(self.cropRect, CGRectMake(0.0, 0.0, 1.0, 1.0))) return NO;
    return YES;
}

#include "OPEditorModelPart2.inc"
#include "OPEditorModelPart3.inc"
