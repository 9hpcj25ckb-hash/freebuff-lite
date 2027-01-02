// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - part 2 of OPEditorModel.m, included by OPEditorModel.m.

#pragma mark - Color pipeline

- (CIImage *)op_applyPresetToImage:(CIImage *)image {
    CIImage *img = image;
    switch (self.filterIndex) {
        case 1: // Vivid
            img = OPApplyFilter(img, @"CIColorControls", @{kCIInputSaturationKey: @1.32, kCIInputContrastKey: @1.12});
            img = OPApplyFilter(img, @"CIVibrance", @{@"inputAmount": @0.2});
            break;
        case 2: // Vivid Warm
            img = [self op_applyPresetToImage:image filterIndex:1 indexOverride:YES];
            img = OPApplyWarmth(img, 0.45, 0.0);
            break;
        case 3: // Vivid Cool
            img = [self op_applyPresetToImage:image filterIndex:1 indexOverride:YES];
            img = OPApplyWarmth(img, -0.45, 0.0);
            break;
        case 4: // Dramatic
            img = OPApplyFilter(img, @"CIColorControls", @{kCIInputSaturationKey: @0.82, kCIInputContrastKey: @1.28, kCIInputBrightnessKey: @(-0.01)});
            img = OPApplyFilter(img, @"CIHighlightShadowAdjust", @{@"inputShadowAmount": @0.4, @"inputHighlightAmount": @0.88, @"inputRadius": @10.0});
            break;
        case 5: // Dramatic Warm
            img = [self op_applyPresetToImage:image filterIndex:4 indexOverride:YES];
            img = OPApplyWarmth(img, 0.4, 0.0);
            break;
        case 6: // Dramatic Cool
            img = [self op_applyPresetToImage:image filterIndex:4 indexOverride:YES];
            img = OPApplyWarmth(img, -0.4, 0.0);
            break;
        case 7: img = OPApplyFilter(img, @"CIPhotoEffectMono", @{}); break;
        case 8: // Silvertone: monochrome with a light warm tone
            img = OPApplyFilter(img, @"CIPhotoEffectMono", @{});
            img = OPApplyFilter(img, @"CISepiaTone", @{kCIInputIntensityKey: @0.22});
            break;
        case 9: img = OPApplyFilter(img, @"CIPhotoEffectNoir", @{}); break;
        case 10: img = OPApplyFilter(img, @"CIPhotoEffectChrome", @{}); break;
        case 11: img = OPApplyFilter(img, @"CIPhotoEffectProcess", @{}); break;
        case 12: img = OPApplyFilter(img, @"CIPhotoEffectTransfer", @{}); break;
        case 13: img = OPApplyFilter(img, @"CIPhotoEffectInstant", @{}); break;
        case 14: img = OPApplyFilter(img, @"CIPhotoEffectFade", @{}); break;
        case 15: img = OPApplyFilter(img, @"CIPhotoEffectTonal", @{}); break;
        default: break;
    }
    return img;
}

- (CIImage *)op_applyPresetToImage:(CIImage *)image filterIndex:(NSInteger)index indexOverride:(BOOL)override {
    if (!override) return [self op_applyPresetToImage:image];
    NSInteger saved = self.filterIndex;
    self.filterIndex = index;
    CIImage *result = [self op_applyPresetToImage:image];
    self.filterIndex = saved;
    return result;
}

- (CIImage *)colorAdjustedImage:(CIImage *)input {
    CGRect extent = input.extent;
    CIImage *img = [self op_applyPresetToImage:input];
    img = OPCropToExtent(img, extent);

    if (fabs(self.exposure) > 0.001) {
        img = OPApplyFilter(img, @"CIExposureAdjust", @{kCIInputEVKey: @(self.exposure)});
    }

    CGFloat shadowAmount = OPClamp(self.shadows + self.brilliance * 0.55, -1.0, 1.0);
    CGFloat highlightAmount = 1.0;
    if (self.highlights < 0.0) highlightAmount = 1.0 + self.highlights * 0.8; // recover highlights (0.2..1)
    if (self.brilliance < 0.0) highlightAmount -= self.brilliance * 0.15;
    highlightAmount = OPClamp(highlightAmount, 0.0, 1.0);
    if (fabs(self.highlights) > 0.001 || fabs(self.shadows) > 0.001 || fabs(self.brilliance) > 0.001) {
        img = OPApplyFilter(img, @"CIHighlightShadowAdjust", @{
            @"inputShadowAmount": @(shadowAmount),
            @"inputHighlightAmount": @(highlightAmount),
            @"inputRadius": @12.0,
        });
        if (self.highlights > 0.001 || self.brilliance > 0.001) {
            // Brighten upper tones (CIToneCurve cannot go above 1 on the highlight filter).
            CGFloat lift = self.highlights * 0.10 + self.brilliance * 0.04;
            img = OPApplyToneCurve(img, CGPointMake(0.0, 0.0), CGPointMake(0.25, 0.25),
                                   CGPointMake(0.5, OPClamp(0.5 + lift * 0.4, 0.0, 1.0)),
                                   CGPointMake(0.75, OPClamp(0.75 + lift, 0.0, 1.0)), CGPointMake(1.0, 1.0));
        }
    }

    if (fabs(self.blackPoint) > 0.001) {
        CGFloat mid = OPClamp(0.5 - self.blackPoint * 0.06, 0.25, 0.75);
        CGFloat low = OPClamp(0.25 - self.blackPoint * 0.14, 0.05, 0.45);
        img = OPApplyToneCurve(img, CGPointMake(0.0, 0.0), CGPointMake(0.25, low),
                               CGPointMake(0.5, mid), CGPointMake(0.75, 0.75), CGPointMake(1.0, 1.0));
    }

    CGFloat saturation = 1.0 + self.saturation + self.brilliance * 0.12;
    CGFloat contrast = 1.0 + self.contrast * 0.5 + (self.brilliance > 0 ? self.brilliance * 0.05 : 0.0);
    CGFloat brightness = self.brightness * 0.4 + self.brilliance * 0.04;
    if (fabs(saturation - 1.0) > 0.001 || fabs(contrast - 1.0) > 0.001 || fabs(brightness) > 0.001) {
        img = OPApplyFilter(img, @"CIColorControls", @{
            kCIInputSaturationKey: @(OPClamp(saturation, 0.0, 2.0)),
            kCIInputContrastKey: @(OPClamp(contrast, 0.25, 2.0)),
            kCIInputBrightnessKey: @(OPClamp(brightness, -0.75, 0.75)),
        });
    }
    if (fabs(self.vibrance) > 0.001) {
        img = OPApplyFilter(img, @"CIVibrance", @{@"inputAmount": @(self.vibrance)});
    }
    if (fabs(self.warmth) > 0.001 || fabs(self.tint) > 0.001) {
        img = OPApplyWarmth(img, self.warmth, self.tint);
    }
    if (self.sharpness > 0.001) {
        img = OPApplyFilter(img, @"CISharpenLuminance", @{kCIInputSharpnessKey: @(self.sharpness * 1.6)});
    }
    if (self.definition > 0.001) {
        img = OPApplyFilter(img, @"CIUnsharpMask", @{
            kCIInputRadiusKey: @2.5, kCIInputIntensityKey: @(self.definition * 1.2),
        });
    }
    if (fabs(self.vignette) > 0.001) {
        img = OPApplyFilter(img, @"CIVignette", @{
            kCIInputIntensityKey: @(OPClamp(self.vignette * 1.6, -2.0, 2.0)),
            kCIInputRadiusKey: @1.7,
        });
    }
    if (self.noiseReduction > 0.001) {
        img = OPApplyFilter(img, @"CINoiseReduction", @{
            @"inputNoiseLevel": @(self.noiseReduction * 0.06),
            @"inputSharpness": @0.4,
        });
    }
    return OPCropToExtent(img, extent);
}
