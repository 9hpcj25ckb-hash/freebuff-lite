// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - reused grid thumbnail cell.
// The reuse, cancellation and badge layout follow the lightweight cell rules
// of MacStatusBar&Dock's Finder (BesiktasliSeba, GPL-3.0). See NOTICE.

#import "OPAssetCell.h"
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
@end

@implementation OPAssetCell

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;

    _requestID = PHInvalidImageRequestID;
    self.contentView.clipsToBounds = YES;
    self.contentView.backgroundColor = [UIColor secondarySystemFillColor];

    _imageView = [[UIImageView alloc] init];
    _imageView.contentMode = UIViewContentModeScaleAspectFill;
    _imageView.clipsToBounds = YES;
    _imageView.backgroundColor = [UIColor secondarySystemFillColor];
    _imageView.accessibilityIgnoresInvertColors = YES;
    [self.contentView addSubview:_imageView];

    _placeholderView = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"photo"]];
    _placeholderView.tintColor = [UIColor tertiaryLabelColor];
    _placeholderView.contentMode = UIViewContentModeScaleAspectFit;
    [self.contentView addSubview:_placeholderView];

    _liveLabel = [self op_makeBadgeLabel];
    [self.contentView addSubview:_liveLabel];
    _durationLabel = [self op_makeBadgeLabel];
    [self.contentView addSubview:_durationLabel];

    _heartView = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"heart.fill"]];
    _heartView.tintColor = [UIColor whiteColor];
    _heartView.contentMode = UIViewContentModeScaleAspectFit;
    _heartView.layer.shadowColor = [UIColor blackColor].CGColor;
    _heartView.layer.shadowOpacity = 0.7f;
    _heartView.layer.shadowRadius = 2.0f;
    _heartView.layer.shadowOffset = CGSizeMake(0.0f, 1.0f);
    [self.contentView addSubview:_heartView];

    _selectCircle = [UIView new];
    _selectCircle.layer.cornerRadius = 12.0;
    _selectCircle.layer.borderWidth = 1.5;
    _selectCircle.layer.borderColor = [UIColor whiteColor].CGColor;
    _selectCircle.layer.shadowColor = [UIColor blackColor].CGColor;
    _selectCircle.layer.shadowOpacity = 0.55f;
    _selectCircle.layer.shadowRadius = 2.0f;
    _selectCircle.layer.shadowOffset = CGSizeMake(0.0f, 1.0f);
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

- (void)dealloc {
    if (_requestID != PHInvalidImageRequestID) {
        [OPThumbnailManager() cancelImageRequest:_requestID];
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
        self.selectCircle.layer.borderWidth = 2.0;
        self.checkView.hidden = NO;
    } else {
        self.selectCircle.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.22];
        self.selectCircle.layer.borderColor = [UIColor whiteColor].CGColor;
        self.selectCircle.layer.borderWidth = 1.5;
        self.checkView.hidden = YES;
    }
}

- (void)op_updateAccessibilityTraits {
    UIAccessibilityTraits traits = UIAccessibilityTraitButton;
    if (self.showsSelection && self.selectedForAction) traits |= UIAccessibilityTraitSelected;
    self.accessibilityTraits = traits;
}

#pragma mark - Thumbnail

- (void)loadThumbnailWithManager:(PHCachingImageManager *)manager targetSize:(CGSize)targetSize {
    if (!self.asset) return;
    if (self.loadedIdentifier && [self.loadedIdentifier isEqualToString:self.assetIdentifier] &&
        CGSizeEqualToSize(self.loadedTarget, targetSize) && self.imageView.image) {
        return;
    }
    [self cancelThumbnailRequest];
    NSUInteger gen = self.generation;
    NSString *identifier = self.assetIdentifier;
    PHAsset *asset = self.asset;
    if (!asset || !identifier) return;

    __weak typeof(self) weakSelf = self;
    PHImageRequestID requestID =
        [manager requestImageForAsset:asset
                           targetSize:targetSize
                          contentMode:PHImageContentModeAspectFill
                              options:OPGridImageOptions()
                        resultHandler:^(UIImage * _Nullable result, NSDictionary * _Nullable info) {
        (void)info;
        if (!result) return;
        OPRunOnMain(^{
            OPAssetCell *cell = weakSelf;
            if (!cell || cell.generation != gen || ![cell.assetIdentifier isEqualToString:identifier]) return;
            cell.imageView.image = result;
            cell.placeholderView.hidden = YES;
            cell.loadedIdentifier = identifier;
            cell.loadedTarget = targetSize;
        });
    }];
    if (self.generation == gen) self.requestID = requestID;
}

- (void)cancelThumbnailRequest {
    self.generation++;
    if (_requestID != PHInvalidImageRequestID) {
        [OPThumbnailManager() cancelImageRequest:_requestID];
        _requestID = PHInvalidImageRequestID;
    }
}

#pragma mark - Layout

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.contentView.bounds.size.width;
    CGFloat h = self.contentView.bounds.size.height;
    self.imageView.frame = self.contentView.bounds;

    CGFloat placeholderSide = MIN(34.0, MIN(w, h) * 0.3);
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
