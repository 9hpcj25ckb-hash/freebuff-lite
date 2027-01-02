// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - reused grid thumbnail cell.
// The reuse, cancellation and badge layout follow the lightweight cell rules
// of MacStatusBar&Dock's Finder (BesiktasliSeba, GPL-3.0). See NOTICE.
//
// A cell shows a small placeholder first, then the fast degraded thumbnail if
// one arrives, then the sharp thumbnail at the cell's pixel size. Final
// thumbnails come from the shared OPThumbnailCache (keyed by localIdentifier
// and size) and requests are cancelled when the cell scrolls away or is reused.

#import "OPAssetCell.h"
#import "OPThumbnailCache.h"
#import "OPUtil.h"

@interface OPAssetCell ()
@property (nonatomic, strong) UIImageView *imageView;
@property (nonatomic, strong) UIImageView *placeholderView;
@property (nonatomic, strong) UILabel *durationLabel;
@property (nonatomic, strong) UILabel *liveLabel;
@property (nonatomic, strong) UIImageView *heartView;
@property (nonatomic, strong) UIView *selectCircle;
@property (nonatomic, strong) UIImageView *checkView;
@property (nonatomic, strong, nullable) PHAsset *asset;
@property (nonatomic, assign) NSUInteger generation;
@property (nonatomic, assign) PHImageRequestID requestID;
@property (nonatomic, copy, nullable) NSString *loadedIdentifier;
@property (nonatomic, assign) CGSize loadedTarget;
@property (nonatomic, assign) BOOL loadedSharp;
@end

@implementation OPAssetCell

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;

    _requestID = PHInvalidImageRequestID;
    self.contentView.clipsToBounds = YES;
    self.contentView.backgroundColor = [UIColor blackColor];

    _imageView = [[UIImageView alloc] init];
    _imageView.contentMode = UIViewContentModeScaleAspectFill;
    _imageView.clipsToBounds = YES;
    _imageView.backgroundColor = [UIColor blackColor];
    _imageView.accessibilityIgnoresInvertColors = YES;
    [self.contentView addSubview:_imageView];

    _placeholderView = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"photo"]];
    _placeholderView.tintColor = [UIColor colorWithWhite:1.0 alpha:0.22];
    _placeholderView.contentMode = UIViewContentModeScaleAspectFit;
    [self.contentView addSubview:_placeholderView];

    _liveLabel = [self op_makeBadgeLabel];
    [self.contentView addSubview:_liveLabel];
    _durationLabel = [self op_makeBadgeLabel];
    [self.contentView addSubview:_durationLabel];

    // No layer shadows on cells: they cost an off-screen pass per photo while
    // scrolling. A light border keeps the badge readable on any photo.
    _heartView = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"heart.fill"]];
    _heartView.tintColor = [UIColor whiteColor];
    _heartView.contentMode = UIViewContentModeScaleAspectFit;
    [self.contentView addSubview:_heartView];

    _selectCircle = [UIView new];
    _selectCircle.layer.cornerRadius = 12.0;
    _selectCircle.layer.borderWidth = 1.2;
    _selectCircle.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.9].CGColor;
    _selectCircle.userInteractionEnabled = NO;
    [self.contentView addSubview:_selectCircle];

    UIImageSymbolConfiguration *checkConfig =
        [UIImageSymbolConfiguration configurationWithPointSize:13.0 weight:UIImageSymbolWeightBold];
    _checkView = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"checkmark" withConfiguration:checkConfig]];
    _checkView.tintColor = [UIColor whiteColor];
    _checkView.contentMode = UIViewContentModeCenter;
    [_selectCircle addSubview:_checkView];

    _selectCircle.hidden = YES;
    _heartView.hidden = YES;
    _durationLabel.hidden = YES;
    _liveLabel.hidden = YES;

    self.isAccessibilityElement = YES;
    self.accessibilityTraits = UIAccessibilityTraitButton;
    return self;
}

- (UILabel *)op_makeBadgeLabel {
    UILabel *label = [UILabel new];
    label.font = [UIFont monospacedDigitSystemFontOfSize:10.5 weight:UIFontWeightBold];
    label.textColor = [UIColor whiteColor];
    label.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.62];
    label.textAlignment = NSTextAlignmentCenter;
    label.layer.cornerRadius = 4.0;
    label.layer.masksToBounds = YES;
    return label;
}

// The cell draws its own Select mode badge. UIKit's selected/highlighted
// states are ignored so a tap never dims a thumbnail before the viewer opens.
- (void)setSelected:(BOOL)selected {
    (void)selected;
}

- (void)setHighlighted:(BOOL)highlighted {
    (void)highlighted;
}

- (void)dealloc {
    if (_requestID != PHInvalidImageRequestID) {
        [[OPThumbnailCache sharedCache] cancelRequest:_requestID];
        _requestID = PHInvalidImageRequestID;
    }
}

#pragma mark - Configuration

- (void)configureWithAsset:(PHAsset *)asset {
    BOOL sameAsset = [self.assetIdentifier isEqualToString:asset.localIdentifier];
    if (!sameAsset) {
        [self cancelThumbnailRequest];
        self.imageView.image = nil;
        self.placeholderView.hidden = NO;
        self.loadedIdentifier = nil;
        self.loadedTarget = CGSizeZero;
        self.loadedSharp = NO;
        _assetIdentifier = [asset.localIdentifier copy];
    }
    self.asset = asset;

    BOOL isVideo = (asset.mediaType == PHAssetMediaTypeVideo);
    if (!isVideo) {
        self.durationLabel.hidden = YES;
    } else {
        self.durationLabel.text = OPFormatDuration(asset.duration);
        self.durationLabel.hidden = NO;
    }
    BOOL isLive = ((asset.mediaSubtypes & PHAssetMediaSubtypePhotoLive) != 0);
    self.liveLabel.text = @"LIVE";
    self.liveLabel.hidden = !isLive;
    self.heartView.hidden = !asset.isFavorite;

    self.accessibilityLabel = OPAssetAccessibilityLabel(asset);
    [self op_updateAccessibilityTraits];
    [self setNeedsLayout];
}

- (void)prepareForReuse {
    [super prepareForReuse];
    [self cancelThumbnailRequest];
    self.imageView.image = nil;
    self.placeholderView.hidden = NO;
    self.asset = nil;
    _assetIdentifier = nil;
    self.loadedIdentifier = nil;
    self.loadedTarget = CGSizeZero;
    self.loadedSharp = NO;
    self.durationLabel.hidden = YES;
    self.liveLabel.hidden = YES;
    self.heartView.hidden = YES;
    self.showsSelection = NO;
    self.selectedForAction = NO;
    self.accessibilityLabel = nil;
    self.onActivate = nil;
}

- (BOOL)accessibilityActivate {
    if (self.onActivate) {
        self.onActivate();
        return YES;
    }
    return NO;
}

- (void)setShowsSelection:(BOOL)showsSelection {
    if (_showsSelection == showsSelection) return;
    _showsSelection = showsSelection;
    self.selectCircle.hidden = !showsSelection;
    [self op_updateSelectionAppearance];
}

- (void)setSelectedForAction:(BOOL)selectedForAction {
    if (_selectedForAction == selectedForAction) return;
    _selectedForAction = selectedForAction;
    [self op_updateSelectionAppearance];
    [self op_updateAccessibilityTraits];
}

- (void)op_updateSelectionAppearance {
    if (self.selectedForAction) {
        self.selectCircle.backgroundColor = [UIColor systemBlueColor];
        self.selectCircle.layer.borderColor = [UIColor whiteColor].CGColor;
        self.selectCircle.layer.borderWidth = 1.5;
        self.checkView.hidden = NO;
    } else {
        self.selectCircle.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.18];
        self.selectCircle.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.85].CGColor;
        self.selectCircle.layer.borderWidth = 1.2;
        self.checkView.hidden = YES;
    }
}

- (void)op_updateAccessibilityTraits {
    UIAccessibilityTraits traits = UIAccessibilityTraitButton;
    if (self.showsSelection && self.selectedForAction) traits |= UIAccessibilityTraitSelected;
    self.accessibilityTraits = traits;
}

#pragma mark - Thumbnail

- (void)loadThumbnailWithPixelSize:(CGSize)pixelSize {
    if (!self.asset) return;
    NSString *identifier = self.assetIdentifier;
    if (identifier.length == 0) return;
    PHAsset *asset = self.asset;

    // Same asset and size already showing: keep it (no reload flicker).
    if (self.loadedSharp && self.imageView.image &&
        [self.loadedIdentifier isEqualToString:identifier] && CGSizeEqualToSize(self.loadedTarget, pixelSize)) {
        return;
    }
    [self cancelThumbnailRequest];

    // Cache hit: paint the sharp thumbnail immediately, no PhotoKit request.
    UIImage *cached = [[OPThumbnailCache sharedCache] imageForAssetIdentifier:identifier pixelSize:pixelSize];
    if (cached) {
        self.imageView.image = cached;
        self.placeholderView.hidden = YES;
        self.loadedIdentifier = identifier;
        self.loadedTarget = pixelSize;
        self.loadedSharp = YES;
        return;
    }

    // Cache miss: small placeholder first, then degraded, then sharp.
    self.imageView.image = nil;
    self.placeholderView.hidden = NO;
    self.loadedIdentifier = nil;
    self.loadedTarget = CGSizeZero;
    self.loadedSharp = NO;

    NSUInteger gen = self.generation;
    __weak typeof(self) weakSelf = self;
    PHImageRequestID requestID =
        [[OPThumbnailCache sharedCache] requestThumbnailForAsset:asset
                                                       pixelSize:pixelSize
                                                          result:^(UIImage * _Nullable image, BOOL degraded) {
        OPAssetCell *cell = weakSelf;
        if (!cell || cell.generation != gen) return;
        if (!cell.assetIdentifier || ![cell.assetIdentifier isEqualToString:identifier]) return;
        if (!image) return;
        if (!degraded) {
            cell.imageView.image = image;
            cell.placeholderView.hidden = YES;
            cell.loadedIdentifier = identifier;
            cell.loadedTarget = pixelSize;
            cell.loadedSharp = YES;
        } else if (!cell.loadedSharp && cell.imageView.image == nil) {
            // Fast first paint; the sharp thumbnail replaces it when it arrives.
            cell.imageView.image = image;
            cell.placeholderView.hidden = YES;
        }
    }];
    if (self.generation == gen) self.requestID = requestID;
}

- (void)cancelThumbnailRequest {
    self.generation++;
    if (_requestID != PHInvalidImageRequestID) {
        [[OPThumbnailCache sharedCache] cancelRequest:_requestID];
        _requestID = PHInvalidImageRequestID;
    }
}

#pragma mark - Layout

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.contentView.bounds.size.width;
    CGFloat h = self.contentView.bounds.size.height;
    self.imageView.frame = self.contentView.bounds;

    CGFloat placeholderSide = MIN(24.0, MIN(w, h) * 0.24);
    self.placeholderView.frame = CGRectMake((w - placeholderSide) / 2.0, (h - placeholderSide) / 2.0,
                                            placeholderSide, placeholderSide);

    CGFloat pad = 5.0;
    self.heartView.frame = CGRectMake(pad, h - pad - 16.0, 18.0, 16.0);

    if (!self.durationLabel.hidden) {
        CGSize fit = [self.durationLabel sizeThatFits:CGSizeMake(CGFLOAT_MAX, 20.0)];
        CGFloat bw = ceil(fit.width) + 8.0;
        self.durationLabel.frame = CGRectMake(w - pad - bw, h - pad - 16.0, bw, 16.0);
    }
    if (!self.liveLabel.hidden) {
        CGSize fit = [self.liveLabel sizeThatFits:CGSizeMake(CGFLOAT_MAX, 20.0)];
        CGFloat bw = ceil(fit.width) + 8.0;
        self.liveLabel.frame = CGRectMake(pad, pad, bw, 16.0);
    }
    self.selectCircle.frame = CGRectMake(w - 24.0 - 6.0, 6.0, 24.0, 24.0);
    self.checkView.frame = self.selectCircle.bounds;
}

@end
