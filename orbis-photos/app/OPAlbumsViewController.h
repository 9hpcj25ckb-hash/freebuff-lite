// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - albums list (Albums tab, or Shared Albums from the sidebar).

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface OPAlbumsViewController : UIViewController

// YES: list only shared albums (the sidebar "Shared Albums" row).
- (instancetype)initWithSharedAlbumsOnly:(BOOL)sharedOnly;

@end

NS_ASSUME_NONNULL_END
