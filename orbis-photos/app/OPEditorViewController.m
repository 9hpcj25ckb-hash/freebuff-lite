// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - full photo editor core: layout, preview pipeline and saving.
//
// Preview: the photo is loaded once at max 1600 px; every change renders on a
// dedicated serial background queue through the shared CPU CIContext at up to
// 1024 px. Requests coalesce (one render in flight, latest parameters win), so
// dragging a slider never blocks the main thread. The context is created once
// on the main thread when the editor opens, before any background render.
// Save: the full-size image is loaded only when the user taps Done, rendered
// with the same model, then written back through PHContentEditingOutput (the
// original stays in PhotoKit's version history) or created as a new asset with
// PHAssetChangeRequest.

#import "OPEditorViewController+Private.h"

@implementation OPEditorViewController

- (instancetype)initWithAsset:(PHAsset *)asset {
    self = [super initWithNibName:nil bundle:nil];
    if (!self) return nil;
    _asset = asset;
    _model = [OPEditModel new];
    _filterThumbnails = [NSMutableDictionary dictionary];
    _filterNames = [OPEditModel filterNames];
    _chipButtons = [NSMutableArray array];
    _cropButtons = [NSMutableArray array];
    _selectedAdjustment = OPAdjustmentExposure;
    _mode = OPEditorModeAdjust;
    self.modalPresentationStyle = UIModalPresentationFullScreen;
    return self;
}

- (UIStatusBarStyle)preferredStatusBarStyle { return UIStatusBarStyleLightContent; }

- (void)viewDidLoad {
    [super viewDidLoad];
    OPDiagLog(@"editor viewDidLoad: start");
    self.view.backgroundColor = [UIColor blackColor];
    // Build the shared Core Image context here, on the main thread, before the
    // first background preview render can ask for it.
    OPEditorSharedContext();

    self.topBar = [UIView new];
    self.topBar.backgroundColor = [UIColor blackColor];
    [self.view addSubview:self.topBar];

    self.cancelButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.cancelButton setTitle:@"Cancel" forState:UIControlStateNormal];
    self.cancelButton.titleLabel.font = [UIFont systemFontOfSize:16.0 weight:UIFontWeightMedium];
    self.cancelButton.tintColor = [UIColor whiteColor];
    self.cancelButton.accessibilityLabel = @"Cancel editing";
    [self.cancelButton addTarget:self action:@selector(op_cancelTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.topBar addSubview:self.cancelButton];

    self.titleLabel = [UILabel new];
    self.titleLabel.text = @"Edit";
    self.titleLabel.font = [UIFont systemFontOfSize:17.0 weight:UIFontWeightSemibold];
    self.titleLabel.textColor = [UIColor whiteColor];
    self.titleLabel.textAlignment = NSTextAlignmentCenter;
    [self.topBar addSubview:self.titleLabel];

    self.doneButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.doneButton setTitle:@"Done" forState:UIControlStateNormal];
    self.doneButton.titleLabel.font = [UIFont systemFontOfSize:16.0 weight:UIFontWeightBold];
    self.doneButton.tintColor = [UIColor systemBlueColor];
    self.doneButton.accessibilityLabel = @"Done editing";
    [self.doneButton addTarget:self action:@selector(op_doneTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.topBar addSubview:self.doneButton];
    OPAddHoverLift(self.cancelButton);
    OPAddHoverLift(self.doneButton);

    self.topBarHairline = [UIView new];
    self.topBarHairline.backgroundColor = OPHairlineColor();
    self.topBarHairline.userInteractionEnabled = NO;
    [self.topBar addSubview:self.topBarHairline];

    self.previewContainer = [UIView new];
    self.previewContainer.backgroundColor = [UIColor blackColor];
    self.previewContainer.clipsToBounds = YES;
    [self.view addSubview:self.previewContainer];

    self.imageView = [[UIImageView alloc] initWithFrame:CGRectZero];
    self.imageView.backgroundColor = [UIColor blackColor];
    self.imageView.contentMode = UIViewContentModeScaleAspectFit;
    self.imageView.accessibilityIgnoresInvertColors = YES;
    [self.previewContainer addSubview:self.imageView];

    self.cropOverlay = [[OPEditorCropView alloc] initWithFrame:CGRectZero];
    self.cropOverlay.hidden = YES;
    self.cropOverlay.userInteractionEnabled = NO;
    __weak typeof(self) weakSelf = self;
    self.cropOverlay.onCropChanged = ^(CGRect normalized) {
        OPEditorViewController *strongSelf = weakSelf;
        if (strongSelf) strongSelf.model.cropRect = normalized;
    };
    [self.previewContainer addSubview:self.cropOverlay];

    self.spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleLarge];
    self.spinner.color = [UIColor whiteColor];
    self.spinner.hidesWhenStopped = YES;
    [self.previewContainer addSubview:self.spinner];
    self.loadingLabel = [UILabel new];
    self.loadingLabel.text = @"Loading photo…";
    self.loadingLabel.font = [UIFont systemFontOfSize:14.0 weight:UIFontWeightRegular];
    self.loadingLabel.textColor = OPMutedTextColor();
    self.loadingLabel.textAlignment = NSTextAlignmentCenter;
    [self.previewContainer addSubview:self.loadingLabel];

    self.modeControl = [[UISegmentedControl alloc] initWithItems:@[@"Adjust", @"Filters", @"Crop"]];
    self.modeControl.selectedSegmentIndex = 0;
    self.modeControl.backgroundColor = [UIColor colorWithWhite:0.07 alpha:1.0];
    self.modeControl.selectedSegmentTintColor = [UIColor colorWithWhite:0.22 alpha:1.0];
    [self.modeControl setTitleTextAttributes:@{
        NSForegroundColorAttributeName: [UIColor colorWithWhite:0.74 alpha:1.0],
        NSFontAttributeName: [UIFont systemFontOfSize:12.5 weight:UIFontWeightMedium],
    } forState:UIControlStateNormal];
    [self.modeControl setTitleTextAttributes:@{
        NSForegroundColorAttributeName: [UIColor whiteColor],
        NSFontAttributeName: [UIFont systemFontOfSize:12.5 weight:UIFontWeightSemibold],
    } forState:UIControlStateSelected];
    self.modeControl.accessibilityLabel = @"Edit mode";
    [self.modeControl addTarget:self action:@selector(op_modeChanged) forControlEvents:UIControlEventValueChanged];
    [self.view addSubview:self.modeControl];

    self.panel = [UIView new];
    self.panel.backgroundColor = [UIColor blackColor];
    self.panel.clipsToBounds = YES;
    [self.view addSubview:self.panel];
    self.panelHairline = [UIView new];
    self.panelHairline.backgroundColor = OPHairlineColor();
    self.panelHairline.userInteractionEnabled = NO;
    [self.view addSubview:self.panelHairline];
    [self op_buildPanels];
    [self op_updatePanelsVisibility];

    [self op_loadPreview];
    OPDiagLog(@"editor viewDidLoad: end");
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat width = self.view.bounds.size.width;
    CGFloat height = self.view.bounds.size.height;
    CGFloat safeTop = self.view.safeAreaInsets.top;
    CGFloat safeBottom = self.view.safeAreaInsets.bottom;

    CGFloat hair = 1.0 / MAX(1.0, self.traitCollection.displayScale);
    self.topBar.frame = CGRectMake(0.0, 0.0, width, safeTop + 48.0);
    self.cancelButton.frame = CGRectMake(8.0, safeTop + 2.0, 90.0, 44.0);
    self.doneButton.frame = CGRectMake(width - 98.0, safeTop + 2.0, 90.0, 44.0);
    self.titleLabel.frame = CGRectMake(100.0, safeTop + 2.0, MAX(0.0, width - 200.0), 44.0);
    self.topBarHairline.frame = CGRectMake(0.0, CGRectGetHeight(self.topBar.frame) - hair, width, hair);

    CGFloat panelHeight = 214.0 + safeBottom;
    CGFloat panelY = height - panelHeight;
    self.panel.frame = CGRectMake(0.0, panelY, width, panelHeight);
    self.panelHairline.frame = CGRectMake(0.0, panelY, width, hair);
    CGFloat controlWidth = MIN(340.0, MAX(220.0, width - 40.0));
    self.modeControl.frame = CGRectMake(floor((width - controlWidth) / 2.0), panelY - 38.0, controlWidth, 30.0);

    CGFloat previewTop = CGRectGetMaxY(self.topBar.frame);
    CGFloat previewBottom = panelY - 44.0;
    self.previewContainer.frame = CGRectMake(0.0, previewTop, width, MAX(1.0, previewBottom - previewTop));
    self.imageView.frame = self.previewContainer.bounds;
    self.cropOverlay.frame = self.previewContainer.bounds;
    CGPoint previewCenter = CGPointMake(CGRectGetMidX(self.previewContainer.bounds),
                                        CGRectGetMidY(self.previewContainer.bounds));
    self.spinner.center = CGPointMake(previewCenter.x, previewCenter.y - 14.0);
    self.loadingLabel.frame = CGRectMake(20.0, previewCenter.y + 14.0, MAX(0.0, width - 40.0), 24.0);
    [self op_updateCropOverlayFrame];
    [self op_layoutPanels];
}

#include "OPEditorViewControllerPart2.inc"
#include "OPEditorViewControllerPart3.inc"
