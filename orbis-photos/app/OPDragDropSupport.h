// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - drag items for photos and videos. Each item carries the asset
// localIdentifier as localObject (for drops inside Orbis) and a lazy
// NSItemProvider file representation (for other apps: Messages, Files, Mail...).
// The file is only exported when a drop target asks for it, on a background
// queue through OPAssetExporter.

#import <UIKit/UIKit.h>
#import <Photos/Photos.h>

NS_ASSUME_NONNULL_BEGIN

NSArray<UIDragItem *> *OPDragItemsForAssets(NSArray<PHAsset *> *assets);

NS_ASSUME_NONNULL_END
