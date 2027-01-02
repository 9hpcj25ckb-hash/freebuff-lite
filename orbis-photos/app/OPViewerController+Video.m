// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - viewer video playback and the system player wrapper.
//
// Videos are loaded on demand through PhotoKit and play in the system
// AVPlayerViewController. The image pager stays underneath, so closing the
// player returns to the same photo or video page.

#import "OPViewerController+Private.h"
#import "OPViewerCell.h"
#import "OPUtil.h"
#import <AVKit/AVKit.h>
#import <AVFoundation/AVFoundation.h>

#pragma mark - System player wrapper

@interface OPPlayerViewController : AVPlayerViewController
@property (nonatomic, copy, nullable) void (^onClose)(void);
@end

@implementation OPPlayerViewController

- (void)viewDidDisappear:(BOOL)animated {
    [super viewDidDisappear:animated];
    // Clean up only when this player is really going away (Done button or swipe
    // down). Being covered by another full-screen controller keeps it alive.
    if (self.isBeingDismissed || self.isMovingFromParentViewController || self.presentingViewController == nil) {
        void (^block)(void) = self.onClose;
        self.onClose = nil;
        if (block) block();
    }
}

@end


@interface OPViewerController (OPVideo)
@end

@implementation OPViewerController (OPVideo)

#pragma mark - Video

- (void)op_playAssetWithIdentifier:(NSString *)identifier {
    PHAsset *target = nil;
    for (PHAsset *asset in self.assets) {
        if ([asset.localIdentifier isEqualToString:identifier]) {
            target = asset;
            break;
        }
    }
    if (target) [self op_playAsset:target];
}

- (void)op_playAsset:(PHAsset *)asset {
    if (!asset) return;
    if (self.playerVC || self.videoRequestID != PHInvalidImageRequestID) return;

    OPViewerCell *cell = nil;
    NSUInteger assetIndex = [self.assets indexOfObjectIdenticalTo:asset];
    if (assetIndex != NSNotFound) {
        NSIndexPath *path = [NSIndexPath indexPathForItem:(NSInteger)assetIndex inSection:0];
        cell = (OPViewerCell *)[self.collectionView cellForItemAtIndexPath:path];
    }
    [cell setPlayLoading:YES];

    PHVideoRequestOptions *options = [PHVideoRequestOptions new];
    options.networkAccessAllowed = YES;
    options.deliveryMode = PHVideoRequestOptionsDeliveryModeAutomatic;
    options.version = PHVideoRequestOptionsVersionCurrent;

    __weak typeof(self) weakSelf = self;
    __weak OPViewerCell *weakCell = cell;
    self.videoRequestID =
        [[PHImageManager defaultManager] requestPlayerItemForVideo:asset
                                                           options:options
                                                     resultHandler:^(AVPlayerItem * _Nullable playerItem,
                                                                     NSDictionary * _Nullable info) {
        OPRunOnMain(^{
            OPViewerController *strongSelf = weakSelf;
            if (!strongSelf) return;
            strongSelf.videoRequestID = PHInvalidImageRequestID;
            [weakCell setPlayLoading:NO];
            if (!playerItem) {
                if (![info[PHImageCancelledKey] boolValue]) {
                    NSString *message = info[PHImageErrorKey]
                        ? @"The video could not be loaded. Check your internet connection and try again."
                        : @"This video is not available right now.";
                    OPPresentAlert(strongSelf, @"Couldn't Play Video", message);
                }
                return;
            }
            if (strongSelf.playerVC) return;
            [strongSelf op_presentPlayerItem:playerItem];
        });
    }];
}

- (void)op_presentPlayerItem:(AVPlayerItem *)item {
    AVPlayer *player = [AVPlayer playerWithPlayerItem:item];
    OPPlayerViewController *playerVC = [[OPPlayerViewController alloc] init];
    playerVC.player = player;
    playerVC.modalPresentationStyle = UIModalPresentationFullScreen;
    playerVC.modalPresentationCapturesStatusBarAppearance = YES;
    playerVC.allowsPictureInPicturePlayback = NO;
    playerVC.entersFullScreenWhenPlaybackBegins = NO;
    playerVC.exitsFullScreenWhenPlaybackEnds = NO;

    __weak typeof(self) weakSelf = self;
    __weak OPPlayerViewController *weakPlayerVC = playerVC;
    __weak AVPlayer *weakPlayer = player;
    playerVC.onClose = ^{
        [weakPlayer pause];
        OPViewerController *strongSelf = weakSelf;
        if (!strongSelf) return;
        if (strongSelf.playerVC == weakPlayerVC) {
            strongSelf.playerVC = nil;
            strongSelf.player = nil;
        }
    };

    self.player = player;
    self.playerVC = playerVC;
    [self presentViewController:playerVC animated:YES completion:^{
        [weakPlayer play];
    }];
}

@end
