// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - viewer buttons and top/bottom bar chrome.

#import "OPViewerController+Private.h"
#import "OPUtil.h"

@interface OPViewerController (OPChrome)
@end

@implementation OPViewerController (OPChrome)

#pragma mark - Button building

- (UIButton *)op_makeBackButton {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    UIButtonConfiguration *config = [UIButtonConfiguration plainButtonConfiguration];
    UIImageSymbolConfiguration *symbolConfig =
        [UIImageSymbolConfiguration configurationWithPointSize:17.0 weight:UIImageSymbolWeightSemibold];
    config.image = [UIImage systemImageNamed:@"chevron.left" withConfiguration:symbolConfig];
    config.title = self.contextTitle;
    config.imagePadding = 1.0;
    config.titleLineBreakMode = NSLineBreakByTruncatingTail;
    config.baseForegroundColor = [UIColor whiteColor];
    config.contentInsets = NSDirectionalEdgeInsetsMake(6.0, 2.0, 6.0, 6.0);
    config.titleTextAttributesTransformer =
        ^NSDictionary<NSAttributedStringKey, id> *(NSDictionary<NSAttributedStringKey, id> *attributes) {
        NSMutableDictionary<NSAttributedStringKey, id> *result = [attributes mutableCopy];
        result[NSFontAttributeName] = [UIFont systemFontOfSize:17.0 weight:UIFontWeightMedium];
        return result;
    };
    button.configuration = config;
    button.accessibilityLabel = @"Back";
    button.accessibilityHint = @"Close the viewer";
    [button addTarget:self action:@selector(op_closeTapped) forControlEvents:UIControlEventTouchUpInside];
    OPAddHoverLift(button);
    return button;
}

- (UIButton *)op_makeBottomButtonWithTitle:(NSString *)title symbol:(NSString *)symbol action:(SEL)action {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    UIButtonConfiguration *config = [UIButtonConfiguration plainButtonConfiguration];
    UIImageSymbolConfiguration *symbolConfig =
        [UIImageSymbolConfiguration configurationWithPointSize:20.0 weight:UIImageSymbolWeightMedium];
    config.image = [UIImage systemImageNamed:symbol withConfiguration:symbolConfig];
    config.imagePlacement = NSDirectionalRectEdgeTop;
    config.imagePadding = 3.0;
    config.title = title;
    config.baseForegroundColor = [UIColor whiteColor];
    config.contentInsets = NSDirectionalEdgeInsetsMake(4.0, 4.0, 4.0, 4.0);
    config.titleTextAttributesTransformer =
        ^NSDictionary<NSAttributedStringKey, id> *(NSDictionary<NSAttributedStringKey, id> *attributes) {
        NSMutableDictionary<NSAttributedStringKey, id> *result = [attributes mutableCopy];
        result[NSFontAttributeName] = [UIFont systemFontOfSize:11.5 weight:UIFontWeightMedium];
        return result;
    };
    button.configuration = config;
    button.accessibilityLabel = title;
    [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    OPAddHoverLift(button);
    return button;
}

#pragma mark - Chrome (bars)

- (void)op_toggleChromeAnimated:(BOOL)animated {
    self.chromeVisible = !self.chromeVisible;
    [self op_applyChromeAnimated:animated];
}

- (void)op_applyChromeAnimated:(BOOL)animated {
    BOOL visible = self.chromeVisible;
    self.topBar.userInteractionEnabled = visible;
    self.bottomBar.userInteractionEnabled = visible;
    void (^changes)(void) = ^{
        self.topBar.alpha = visible ? 1.0 : 0.0;
        self.bottomBar.alpha = visible ? 1.0 : 0.0;
    };
    if (animated) {
        [UIView animateWithDuration:0.2 animations:changes completion:nil];
    } else {
        changes();
    }
    [self setNeedsStatusBarAppearanceUpdate];
}

- (PHAsset *)op_currentAsset {
    return self.index < self.assets.count ? self.assets[self.index] : nil;
}

- (BOOL)op_isFavorite:(PHAsset *)asset {
    NSNumber *override = self.favoriteOverrides[asset.localIdentifier];
    return override ? override.boolValue : asset.isFavorite;
}

- (void)op_updateChromeForCurrentAsset {
    PHAsset *asset = [self op_currentAsset];
    if (!asset) {
        self.titleLabel.text = @"";
        return;
    }
    self.titleLabel.text = OPFormatDateMedium(asset.creationDate);
    BOOL favorite = [self op_isFavorite:asset];
    UIImageSymbolConfiguration *config =
        [UIImageSymbolConfiguration configurationWithPointSize:22.0 weight:UIImageSymbolWeightMedium];
    UIImage *image = [UIImage systemImageNamed:(favorite ? @"heart.fill" : @"heart") withConfiguration:config];
    [self.heartButton setImage:image forState:UIControlStateNormal];
    self.heartButton.tintColor = favorite ? [UIColor systemPinkColor] : [UIColor whiteColor];
    self.heartButton.accessibilityLabel = favorite ? @"Remove from Favorites" : @"Add to Favorites";
    BOOL canEdit = (asset.mediaType == PHAssetMediaTypeImage);
    self.editButton.enabled = canEdit;
    self.editButton.alpha = canEdit ? 1.0 : 0.35;
    self.editButton.accessibilityLabel = canEdit ? @"Edit photo" : @"Edit (photos only)";
}

@end
