// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - album model and album list cell.
//
// Each album row asks the shared thumbnail cache for one small 112 px poster
// thumbnail and cancels the request when the row is reused or leaves the screen.
// The row is pitch black with a Finder-like clean layout.

#import "OPAlbumsSupport.h"
#import "OPThumbnailCache.h"
#import "OPUtil.h"

NSString * const kOPAlbumCellID = @"OPAlbumCell";

@implementation OPAlbum
@end

#pragma mark - Album cell

@interface OPAlbumCell ()
@property (nonatomic, strong) UIImageView *posterView;
@property (nonatomic, strong) UIImageView *placeholderView;
@property (nonatomic, strong) UILabel *nameLabel;
@property (nonatomic, strong) UILabel *countLabel;
@property (nonatomic, copy, nullable) NSString *posterIdentifier;
@property (nonatomic, assign) NSUInteger generation;
@property (nonatomic, assign) PHImageRequestID requestID;
@end

@implementation OPAlbumCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
    if (!self) return nil;
    _requestID = PHInvalidImageRequestID;
    self.backgroundColor = [UIColor blackColor];
    self.contentView.backgroundColor = [UIColor blackColor];
    self.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    UIView *selectedBackground = [UIView new];
    selectedBackground.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.08];
    self.selectedBackgroundView = selectedBackground;

    _posterView = [[UIImageView alloc] init];
    _posterView.contentMode = UIViewContentModeScaleAspectFill;
    _posterView.clipsToBounds = YES;
    _posterView.layer.cornerRadius = 8.0;
    _posterView.backgroundColor = [UIColor blackColor];
    _posterView.accessibilityIgnoresInvertColors = YES;
    [self.contentView addSubview:_posterView];

    _placeholderView = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"photo"]];
    _placeholderView.tintColor = [UIColor colorWithWhite:1.0 alpha:0.22];
    _placeholderView.contentMode = UIViewContentModeScaleAspectFit;
    [self.contentView addSubview:_placeholderView];

    _nameLabel = [[UILabel alloc] init];
    _nameLabel.font = [UIFont systemFontOfSize:16.0 weight:UIFontWeightMedium];
    _nameLabel.textColor = [UIColor whiteColor];
    _nameLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    [self.contentView addSubview:_nameLabel];

    _countLabel = [[UILabel alloc] init];
    _countLabel.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightRegular];
    _countLabel.textColor = OPMutedTextColor();
    _countLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    [self.contentView addSubview:_countLabel];
    return self;
}

- (void)dealloc {
    if (_requestID != PHInvalidImageRequestID) {
        [[OPThumbnailCache sharedCache] cancelRequest:_requestID];
        _requestID = PHInvalidImageRequestID;
    }
}

- (void)prepareForReuse {
    [super prepareForReuse];
    [self cancelPosterRequest];
    self.posterView.image = nil;
    self.placeholderView.hidden = NO;
    self.posterIdentifier = nil;
    self.nameLabel.text = nil;
    self.countLabel.text = nil;
    self.accessibilityLabel = nil;
}

- (void)cancelPosterRequest {
    self.generation++;
    if (_requestID != PHInvalidImageRequestID) {
        [[OPThumbnailCache sharedCache] cancelRequest:_requestID];
        _requestID = PHInvalidImageRequestID;
    }
}

- (void)configureWithAlbum:(OPAlbum *)album {
    [self cancelPosterRequest];
    self.posterView.image = nil;
    self.placeholderView.hidden = NO;
    self.posterIdentifier = nil;

    self.nameLabel.text = album.title;
    NSString *countText = album.count == 1 ? @"1 item" : [NSString stringWithFormat:@"%ld items", (long)album.count];
    self.countLabel.text = countText;
    self.accessibilityLabel = [NSString stringWithFormat:@"%@, %@", album.title, countText];
    self.accessibilityTraits = UIAccessibilityTraitButton;

    PHAsset *poster = album.poster;
    if (!poster) return;
    NSString *identifier = poster.localIdentifier;
    self.posterIdentifier = identifier;
    CGSize pixelSize = CGSizeMake(112.0, 112.0);
    UIImage *cached = [[OPThumbnailCache sharedCache] imageForAssetIdentifier:identifier pixelSize:pixelSize];
    if (cached) {
        self.posterView.image = cached;
        self.placeholderView.hidden = YES;
        return;
    }

    NSUInteger gen = self.generation;
    __weak typeof(self) weakSelf = self;
    self.requestID = [[OPThumbnailCache sharedCache] requestThumbnailForAsset:poster
                                                                    pixelSize:pixelSize
                                                                       result:^(UIImage * _Nullable image, BOOL degraded) {
        (void)degraded;
        OPAlbumCell *cell = weakSelf;
        if (!cell || cell.generation != gen) return;
        if (!cell.posterIdentifier || ![cell.posterIdentifier isEqualToString:identifier]) return;
        if (!image) return;
        cell.posterView.image = image;
        cell.placeholderView.hidden = YES;
    }];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat width = self.contentView.bounds.size.width;
    CGFloat height = self.contentView.bounds.size.height;
    CGFloat side = 52.0;
    CGFloat inset = 16.0;
    self.posterView.frame = CGRectMake(inset, floor((height - side) / 2.0), side, side);
    self.placeholderView.frame = CGRectInset(self.posterView.frame, 15.0, 15.0);
    CGFloat textX = inset + side + 14.0;
    CGFloat textWidth = MAX(0.0, width - textX - 8.0);
    self.nameLabel.frame = CGRectMake(textX, 15.0, textWidth, 21.0);
    self.countLabel.frame = CGRectMake(textX, 37.0, textWidth, 18.0);
}

@end
