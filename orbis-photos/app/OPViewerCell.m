// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - one full-screen viewer page.

#import "OPViewerCell.h"
#import "OPUtil.h"

#pragma mark - Zoom scroll view

@interface OPZoomScrollView : UIScrollView
@end

@implementation OPZoomScrollView

// At 1x the pan gesture belongs to the paging collection view, so a normal
// horizontal swipe moves to the next photo. Zoomed in, dragging pans the photo.
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gestureRecognizer {
    if (gestureRecognizer == self.panGestureRecognizer && self.zoomScale <= 1.001) return NO;
    return [super gestureRecognizerShouldBegin:gestureRecognizer];
}

@end

#pragma mark - Viewer cell

@interface OPViewerCell () <UIScrollViewDelegate>
@property (nonatomic, strong) OPZoomScrollView *scrollView;
@property (nonatomic, strong) UIImageView *imageView;
@property (nonatomic, strong) UIButton *playButton;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@property (nonatomic, strong) UILabel *errorLabel;
@property (nonatomic, copy, readwrite, nullable) NSString *assetIdentifier;
@property (nonatomic, assign) NSUInteger generation;
@property (nonatomic, assign) PHImageRequestID requestID;
@property (nonatomic, assign) CGSize lastBoundsSize;
@end

@implementation OPViewerCell

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;

    _requestID = PHInvalidImageRequestID;
    self.backgroundColor = [UIColor blackColor];
    self.contentView.backgroundColor = [UIColor blackColor];

    _scrollView = [[OPZoomScrollView alloc] initWithFrame:self.contentView.bounds];
    _scrollView.backgroundColor = [UIColor blackColor];
    _scrollView.delegate = self;
    _scrollView.showsHorizontalScrollIndicator = NO;
    _scrollView.showsVerticalScrollIndicator = NO;
    _scrollView.bouncesZoom = YES;
    _scrollView.minimumZoomScale = 1.0;
    _scrollView.maximumZoomScale = 4.0;
    _scrollView.decelerationRate = UIScrollViewDecelerationRateFast;
    _scrollView.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    [self.contentView addSubview:_scrollView];

    _imageView = [[UIImageView alloc] initWithFrame:_scrollView.bounds];
    _imageView.contentMode = UIViewContentModeScaleAspectFit;
    _imageView.backgroundColor = [UIColor clearColor];
    _imageView.clipsToBounds = YES;
    _imageView.userInteractionEnabled = NO;
    _imageView.accessibilityIgnoresInvertColors = YES;
    _imageView.isAccessibilityElement = YES;
    _imageView.accessibilityTraits = UIAccessibilityTraitImage;
    [_scrollView addSubview:_imageView];

    _playButton = [UIButton buttonWithType:UIButtonTypeSystem];
    _playButton.bounds = CGRectMake(0.0, 0.0, 64.0, 64.0);
    _playButton.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.55];
    _playButton.layer.cornerRadius = 32.0;
    _playButton.tintColor = [UIColor whiteColor];
    UIImageSymbolConfiguration *playConfig =
        [UIImageSymbolConfiguration configurationWithPointSize:26.0 weight:UIImageSymbolWeightSemibold];
    [_playButton setImage:[UIImage systemImageNamed:@"play.fill" withConfiguration:playConfig]
                 forState:UIControlStateNormal];
    _playButton.accessibilityLabel = @"Play video";
    _playButton.hidden = YES;
    [_playButton addTarget:self action:@selector(op_playTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.contentView addSubview:_playButton];

    _spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleLarge];
    _spinner.color = [UIColor whiteColor];
    _spinner.hidesWhenStopped = YES;
    _spinner.hidden = YES;
    [self.contentView addSubview:_spinner];

    _errorLabel = [[UILabel alloc] init];
    _errorLabel.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightRegular];
    _errorLabel.textColor = [UIColor colorWithWhite:1.0 alpha:0.8];
    _errorLabel.textAlignment = NSTextAlignmentCenter;
    _errorLabel.numberOfLines = 0;
    _errorLabel.hidden = YES;
    [self.contentView addSubview:_errorLabel];

    UITapGestureRecognizer *doubleTap =
        [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(op_doubleTapped:)];
    doubleTap.numberOfTapsRequired = 2;
    [_scrollView addGestureRecognizer:doubleTap];
    UITapGestureRecognizer *singleTap =
        [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(op_singleTapped:)];
    singleTap.numberOfTapsRequired = 1;
    [singleTap requireGestureRecognizerToFail:doubleTap];
    [_scrollView addGestureRecognizer:singleTap];

    return self;
}

- (void)dealloc {
    if (_requestID != PHInvalidImageRequestID) {
        [[PHImageManager defaultManager] cancelImageRequest:_requestID];
        _requestID = PHInvalidImageRequestID;
    }
}

- (void)prepareForReuse {
    [super prepareForReuse];
    [self cancelImageRequest];
    self.imageView.image = nil;
    self.imageView.accessibilityLabel = nil;
    self.playButton.hidden = YES;
    self.playButton.enabled = YES;
    self.playButton.alpha = 1.0;
    self.errorLabel.hidden = YES;
    self.errorLabel.text = nil;
    self.assetIdentifier = nil;
    self.onSingleTap = nil;
    self.onPlay = nil;
    [self op_resetZoomKeepImage];
}

#pragma mark - Image loading

- (void)cancelImageRequest {
    self.generation++;
    if (self.requestID != PHInvalidImageRequestID) {
        [[PHImageManager defaultManager] cancelImageRequest:self.requestID];
        self.requestID = PHInvalidImageRequestID;
    }
    [self.spinner stopAnimating];
    self.spinner.hidden = YES;
}

- (void)configureWithAsset:(PHAsset *)asset targetSize:(CGSize)targetSize {
    [self cancelImageRequest];
    self.assetIdentifier = asset.localIdentifier;
    self.imageView.image = nil;
    self.imageView.accessibilityLabel = OPAssetAccessibilityLabel(asset);
    self.errorLabel.hidden = YES;
    self.errorLabel.text = nil;
    BOOL isVideo = (asset.mediaType == PHAssetMediaTypeVideo);
    self.playButton.hidden = !isVideo;
    self.playButton.enabled = YES;
    self.playButton.alpha = 1.0;
    [self op_resetZoomKeepImage];
    [self.spinner startAnimating];
    self.spinner.hidden = NO;

    NSUInteger gen = self.generation;
    __weak typeof(self) weakSelf = self;
    PHImageRequestOptions *options = OPViewerImageOptions();
    options.progressHandler = ^(double progress, NSError *error, BOOL *stop, NSDictionary *info) {
        (void)progress;
        (void)error;
        (void)stop;
        (void)info;
        OPRunOnMain(^{
            OPViewerCell *cell = weakSelf;
            if (!cell || cell.generation != gen) return;
            if (cell.imageView.image == nil) {
                cell.spinner.hidden = NO;
                [cell.spinner startAnimating];
            }
        });
    };
    PHImageRequestID requestID =
        [[PHImageManager defaultManager] requestImageForAsset:asset
                                                   targetSize:targetSize
                                                  contentMode:PHImageContentModeAspectFit
                                                      options:options
                                                resultHandler:^(UIImage * _Nullable result,
                                                                NSDictionary * _Nullable info) {
        OPRunOnMain(^{
            OPViewerCell *cell = weakSelf;
            if (!cell || cell.generation != gen) return;
            if ([info[PHImageCancelledKey] boolValue]) return;
            if (result) {
                cell.imageView.image = result;
                cell.errorLabel.hidden = YES;
                if (![info[PHImageResultIsDegradedKey] boolValue]) {
                    [cell.spinner stopAnimating];
                    cell.spinner.hidden = YES;
                }
                return;
            }
            // The photo is in iCloud and the download is still running.
            if ([info[PHImageResultIsInCloudKey] boolValue] && !info[PHImageErrorKey]) return;
            [cell.spinner stopAnimating];
            cell.spinner.hidden = YES;
            if (cell.imageView.image == nil) {
                cell.errorLabel.text = info[PHImageErrorKey]
                    ? @"Couldn't load this photo. Check your internet connection and try again."
                    : @"This photo is not available right now.";
                cell.errorLabel.hidden = NO;
            }
        });
    }];
    if (self.generation == gen) self.requestID = requestID;
}

- (void)setPlayLoading:(BOOL)loading {
    self.playButton.enabled = !loading;
    self.playButton.alpha = loading ? 0.4 : 1.0;
}

#pragma mark - Zoom

- (void)op_resetZoomKeepImage {
    [self.scrollView setZoomScale:1.0 animated:NO];
    self.imageView.transform = CGAffineTransformIdentity;
    self.imageView.frame = self.scrollView.bounds;
    self.scrollView.contentSize = self.scrollView.bounds.size;
    self.scrollView.contentOffset = CGPointZero;
}

- (UIView *)viewForZoomingInScrollView:(UIScrollView *)scrollView {
    return scrollView == self.scrollView ? self.imageView : nil;
}

- (void)scrollViewDidZoom:(UIScrollView *)scrollView {
    if (scrollView != self.scrollView) return;
    CGSize boundsSize = scrollView.bounds.size;
    CGSize contentSize = scrollView.contentSize;
    CGFloat offsetX = (boundsSize.width > contentSize.width) ? (boundsSize.width - contentSize.width) * 0.5 : 0.0;
    CGFloat offsetY = (boundsSize.height > contentSize.height) ? (boundsSize.height - contentSize.height) * 0.5 : 0.0;
    self.imageView.center = CGPointMake(contentSize.width * 0.5 + offsetX, contentSize.height * 0.5 + offsetY);
}

#pragma mark - Layout

- (void)layoutSubviews {
    [super layoutSubviews];
    CGRect bounds = self.contentView.bounds;
    if (!CGSizeEqualToSize(bounds.size, self.lastBoundsSize)) {
        self.lastBoundsSize = bounds.size;
        self.scrollView.frame = bounds;
        [self op_resetZoomKeepImage];
    }
    CGPoint center = CGPointMake(CGRectGetMidX(bounds), CGRectGetMidY(bounds));
    self.playButton.center = center;
    self.spinner.center = center;
    CGFloat errorWidth = MAX(0.0, bounds.size.width - 64.0);
    self.errorLabel.frame = CGRectMake(32.0, center.y - 44.0, errorWidth, 88.0);
}

#pragma mark - Gestures

- (void)op_singleTapped:(UITapGestureRecognizer *)recognizer {
    if (recognizer.state != UIGestureRecognizerStateEnded) return;
    if (self.onSingleTap) self.onSingleTap();
}

- (void)op_doubleTapped:(UITapGestureRecognizer *)recognizer {
    if (recognizer.state != UIGestureRecognizerStateEnded) return;
    if (self.imageView.image == nil) return;
    if (self.scrollView.zoomScale > 1.01) {
        [self.scrollView setZoomScale:1.0 animated:YES];
        return;
    }
    CGFloat scale = 2.5;
    CGPoint point = [recognizer locationInView:self.imageView];
    CGSize size = CGSizeMake(self.scrollView.bounds.size.width / scale,
                             self.scrollView.bounds.size.height / scale);
    CGRect rect = CGRectMake(point.x - size.width / 2.0, point.y - size.height / 2.0, size.width, size.height);
    [self.scrollView zoomToRect:rect animated:YES];
}

- (void)op_playTapped {
    if (self.onPlay) self.onPlay();
}

@end
