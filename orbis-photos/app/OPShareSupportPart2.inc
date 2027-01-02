// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - part 2 of OPShareSupport.m, included by OPShareSupport.m.

#pragma mark - Share helper

@implementation OPShareHelper

+ (void)shareAssets:(NSArray<PHAsset *> *)assets
     fromController:(UIViewController *)controller
         sourceView:(UIView *)sourceView
         sourceItem:(UIBarButtonItem *)sourceItem {
    if (assets.count == 0 || !controller) return;
    NSTimeInterval start = CACurrentMediaTime();
    NSArray<PHAsset *> *snapshot = [assets copy];
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *session = OPNewShareSessionDirectory();
    [fm createDirectoryAtPath:session withIntermediateDirectories:YES attributes:nil error:nil];

    // Empty placeholder files, one per kind, give the sheet the right file type
    // without reading any photo. Only 3 tiny files are created, on main, once.
    NSArray<NSString *> *extensions = @[@"jpg", @"png", @"mov"];
    NSMutableDictionary<NSString *, NSString *> *placeholderPaths = [NSMutableDictionary dictionary];
    for (NSString *extension in extensions) {
        NSString *path = [session stringByAppendingPathComponent:
            [NSString stringWithFormat:@"placeholder.%@", extension]];
        [fm createFileAtPath:path contents:nil attributes:nil];
        placeholderPaths[extension] = path;
    }

    NSInteger maxDimension = (NSInteger)[OPPrefs shareMaxDimension];
    NSMutableArray<UIActivityItemProvider *> *items = [NSMutableArray arrayWithCapacity:snapshot.count];
    for (NSUInteger i = 0; i < snapshot.count; i++) {
        PHAsset *asset = snapshot[i];
        NSString *extension = @"jpg";
        if (asset.mediaType == PHAssetMediaTypeVideo) extension = @"mov";
        else if ((asset.mediaSubtypes & PHAssetMediaSubtypePhotoScreenshot) != 0) extension = @"png";
        NSString *directory = [session stringByAppendingPathComponent:[NSString stringWithFormat:@"%lu", (unsigned long)i]];
        OPShareItemProvider *provider = [[OPShareItemProvider alloc] initWithAsset:asset
                                                                         directory:directory
                                                                       maxDimension:maxDimension
                                                                   placeholderPath:placeholderPaths[extension]];
        [items addObject:provider];
    }

    // Present the system share sheet now. All photo work happens later, inside
    // the providers, on a background thread.
    UIActivityViewController *activity = [[UIActivityViewController alloc] initWithActivityItems:items
                                                                           applicationActivities:nil];
    UIPopoverPresentationController *popover = activity.popoverPresentationController;
    if (popover) {
        if (sourceItem) {
            popover.barButtonItem = sourceItem;
        } else if (sourceView) {
            popover.sourceView = sourceView;
            popover.sourceRect = sourceView.bounds;
        } else {
            popover.sourceView = controller.view;
            popover.sourceRect = CGRectMake(CGRectGetMidX(controller.view.bounds),
                                            CGRectGetMidY(controller.view.bounds), 1.0, 1.0);
            popover.permittedArrowDirections = 0;
        }
    }
    [controller presentViewController:activity animated:YES completion:^{
        double elapsed = (CACurrentMediaTime() - start) * 1000.0;
        OPDiagLog(@"share sheet presented: %.1f ms for %lu items (lazy export)", elapsed, (unsigned long)snapshot.count);
    }];
}

@end
