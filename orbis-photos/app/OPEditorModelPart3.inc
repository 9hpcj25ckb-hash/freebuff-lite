// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - part 3 of OPEditorModel.m, included by OPEditorModel.m.

#pragma mark - Geometry pipeline

- (CIImage *)geometryAdjustedImage:(CIImage *)input applyCrop:(BOOL)applyCrop {
    CIImage *img = input;
    CGRect originalExtent = img.extent;
    if (CGRectIsEmpty(originalExtent)) return img;

    if (fabs(self.straighten) > 0.001) {
        CGRect e = img.extent;
        CGFloat radians = -self.straighten * (CGFloat)M_PI / 180.0; // positive slider = clockwise
        CGAffineTransform t = CGAffineTransformIdentity;
        t = CGAffineTransformTranslate(t, CGRectGetMidX(e), CGRectGetMidY(e));
        t = CGAffineTransformRotate(t, radians);
        t = CGAffineTransformTranslate(t, -CGRectGetMidX(e), -CGRectGetMidY(e));
        img = OPNormalizeOrigin([img imageByApplyingTransform:t]);
    }

    if (self.flipHorizontal) {
        CGRect e = img.extent;
        CGAffineTransform t = CGAffineTransformMakeTranslation(CGRectGetWidth(e), 0.0);
        t = CGAffineTransformScale(t, -1.0, 1.0);
        img = OPNormalizeOrigin([img imageByApplyingTransform:t]);
    }
    if (self.flipVertical) {
        CGRect e = img.extent;
        CGAffineTransform t = CGAffineTransformMakeTranslation(0.0, CGRectGetHeight(e));
        t = CGAffineTransformScale(t, 1.0, -1.0);
        img = OPNormalizeOrigin([img imageByApplyingTransform:t]);
    }

    NSInteger turns = ((self.quarterTurns % 4) + 4) % 4;
    if (turns == 1) {
        img = OPNormalizeOrigin([img imageByApplyingTransform:CGAffineTransformMakeRotation((CGFloat)(-M_PI_2))]);
    } else if (turns == 2) {
        img = OPNormalizeOrigin([img imageByApplyingTransform:CGAffineTransformMakeRotation((CGFloat)(-M_PI))]);
    } else if (turns == 3) {
        img = OPNormalizeOrigin([img imageByApplyingTransform:CGAffineTransformMakeRotation((CGFloat)(-3.0 * M_PI_2))]);
    }

    if (fabs(self.perspectiveH) > 0.001 || fabs(self.perspectiveV) > 0.001) {
        CGRect e = img.extent;
        CGFloat w = CGRectGetWidth(e);
        CGFloat h = CGRectGetHeight(e);
        CGFloat minX = CGRectGetMinX(e);
        CGFloat minY = CGRectGetMinY(e);
        CGFloat maxX = CGRectGetMaxX(e);
        CGFloat maxY = CGRectGetMaxY(e);
        CGFloat dx = self.perspectiveH * w * 0.16;
        CGFloat dy = self.perspectiveV * h * 0.16;
        // CI coordinates: origin bottom-left. H keystone changes top/bottom width,
        // V keystone changes left/right height.
        CGPoint topLeft = CGPointMake(minX + dx, maxY - dy);
        CGPoint topRight = CGPointMake(maxX - dx, maxY + dy);
        CGPoint bottomLeft = CGPointMake(minX - dx, minY + dy);
        CGPoint bottomRight = CGPointMake(maxX + dx, minY - dy);
        CIImage *perspective = OPApplyFilter(img, @"CIPerspectiveTransform", @{
            @"inputTopLeft": [CIVector vectorWithX:topLeft.x Y:topLeft.y],
            @"inputTopRight": [CIVector vectorWithX:topRight.x Y:topRight.y],
            @"inputBottomLeft": [CIVector vectorWithX:bottomLeft.x Y:bottomLeft.y],
            @"inputBottomRight": [CIVector vectorWithX:bottomRight.x Y:bottomRight.y],
        });
        img = OPCropToExtent(perspective, e);
    }

    if (applyCrop) {
        CGRect e = img.extent;
        CGRect crop = self.cropRect;
        crop.origin.x = OPClamp(crop.origin.x, 0.0, 1.0);
        crop.origin.y = OPClamp(crop.origin.y, 0.0, 1.0);
        crop.size.width = OPClamp(crop.size.width, 0.02, 1.0 - crop.origin.x);
        crop.size.height = OPClamp(crop.size.height, 0.02, 1.0 - crop.origin.y);
        CGFloat w = CGRectGetWidth(e);
        CGFloat h = CGRectGetHeight(e);
        // cropRect uses UIKit top-left origin; CI uses bottom-left.
        CGFloat ciY = CGRectGetMinY(e) + (1.0 - CGRectGetMaxY(crop)) * h;
        CGRect pixelRect = CGRectMake(CGRectGetMinX(e) + crop.origin.x * w, ciY,
                                      crop.size.width * w, crop.size.height * h);
        img = OPNormalizeOrigin([img imageByCroppingToRect:pixelRect]);
    }
    return img;
}

- (CIImage *)renderedImage:(CIImage *)input {
    CIImage *color = [self colorAdjustedImage:input];
    return [self geometryAdjustedImage:color applyCrop:YES];
}

#pragma mark - Auto enhance

- (CGFloat)averageLuminanceOfImage:(CIImage *)image {
    CGFloat luminance = 0.5;
    if (!image) return luminance;
    @try {
        CIContext *context = OPEditorSharedContext();
        if (!context) return luminance;
        CGRect extent = image.extent;
        CGFloat side = MAX(CGRectGetWidth(extent), CGRectGetHeight(extent));
        if (side > 1.0) {
            CGFloat scale = 64.0 / side;
            CIImage *small = [image imageByApplyingTransform:CGAffineTransformMakeScale(scale, scale)];
            CIImage *average = OPApplyFilter(small, @"CIAreaAverage", @{
                @"inputExtent": [CIVector vectorWithCGRect:small.extent],
            });
            unsigned char pixel[4] = {128, 128, 128, 255};
            [context render:average toBitmap:pixel rowBytes:4 bounds:CGRectMake(0.0, 0.0, 1.0, 1.0)
                      format:kCIFormatRGBA8 colorSpace:NULL];
            luminance = (0.2126 * pixel[0] + 0.7152 * pixel[1] + 0.0722 * pixel[2]) / 255.0;
        }
    } @catch (NSException *exception) {
        (void)exception;
        luminance = 0.5;
    }
    return luminance;
}

- (void)applyAutoEnhanceForLuminance:(CGFloat)luminance {
    [self resetAdjustments];
    CGFloat exposure = OPClamp((0.48 - luminance) / 0.32, -1.2, 1.4);
    self.exposure = round(exposure * 20.0) / 20.0;
    self.brilliance = 0.1;
    self.shadows = luminance < 0.38 ? 0.28 : 0.08;
    self.highlights = luminance > 0.62 ? -0.25 : 0.0;
    self.contrast = 0.08;
    self.saturation = 0.05;
    self.vibrance = 0.2;
    self.sharpness = 0.15;
    self.definition = 0.08;
    self.blackPoint = -0.02;
}

- (void)autoEnhanceWithImage:(CIImage *)image {
    [self applyAutoEnhanceForLuminance:[self averageLuminanceOfImage:image]];
}

#pragma mark - Serialization

- (NSData *)adjustmentDataRepresentation {
    NSDictionary *dictionary = @{
        @"version": @1,
        @"filterIndex": @(self.filterIndex),
        @"exposure": @(self.exposure), @"brilliance": @(self.brilliance),
        @"highlights": @(self.highlights), @"shadows": @(self.shadows),
        @"contrast": @(self.contrast), @"brightness": @(self.brightness),
        @"blackPoint": @(self.blackPoint), @"saturation": @(self.saturation),
        @"vibrance": @(self.vibrance), @"warmth": @(self.warmth), @"tint": @(self.tint),
        @"sharpness": @(self.sharpness), @"definition": @(self.definition),
        @"vignette": @(self.vignette), @"noiseReduction": @(self.noiseReduction),
        @"quarterTurns": @(self.quarterTurns), @"straighten": @(self.straighten),
        @"flipHorizontal": @(self.flipHorizontal), @"flipVertical": @(self.flipVertical),
        @"perspectiveH": @(self.perspectiveH), @"perspectiveV": @(self.perspectiveV),
        @"cropRect": NSStringFromCGRect(self.cropRect),
    };
    return [NSJSONSerialization dataWithJSONObject:dictionary options:0 error:nil] ?: [NSData data];
}

@end
