// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - full photo editor core: layout, preview pipeline and saving.
//
// Preview: the editor opens without touching Core Image. The photo is loaded
// once at max 1600 px from PhotoKit and shown as a plain UIImage. The CPU Core
// Image surface (a Quartz bitmap plus its CIContext) is created lazily on a
// dedicated serial render queue only when a slider, filter, crop, Auto or Save
// needs it. Requests coalesce (one render in flight, latest parameters win), so
// dragging a slider never blocks the main thread. A default model shows the
// plain photo again without any render.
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
    // Every step is logged, and an unexpected exception is caught so the
    // editor still appears. Core Image is NOT touched here: the editor opens
    // with the plain photo and the render surface is made later, off main.
    @try {
        [self op_buildEditorChrome];
    } @catch (NSException *exception) {
        OPDiagLog(@"editor viewDidLoad exception: %@ (%@)", exception.name ?: @"?", exception.reason ?: @"?");
    }
    OPDiagLog(@"editor viewDidLoad: end");
    @try {
        [self op_loadPreview];
    } @catch (NSException *exception) {
        OPDiagLog(@"editor op_loadPreview exception: %@ (%@)", exception.name ?: @"?", exception.reason ?: @"?");
    }
}

- (void)op_buildEditorChrome {
    OPDiagLog(@"editor vdl 1: background");
    self.view.backgroundColor = [UIColor blackColor];

    OPDiagLog(@"editor vdl 2: top bar");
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

    OPDiagLog(@"editor vdl 3: preview container");
    self.previewContainer = [UIView new];
    self.previewContainer.backgroundColor = [UIColor blackColor];
    self.previewContainer.clipsToBounds = YES;
    [self.view addSubview:self.previewContainer];

    self.imageView = [[UIImageView alloc] initWithFrame:CGRectZero];
    self.imageView.backgroundColor = [UIColor blackColor];
    self.imageView.contentMode = UIViewContentModeScaleAspectFit;
    self.imageView.accessibilityIgnoresInvertColors = YES;
    [self.previewContainer addSubview:self.imageView];

    OPDiagLog(@"editor vdl 4: crop overlay");
    self.cropOverlay = [[OPEditorCropView alloc] initWithFrame:CGRectZero];
    self.cropOverlay.hidden = YES;
    self.cropOverlay.userInteractionEnabled = NO;
    __weak typeof(self) weakSelf = self;
    self.cropOverlay.onCropChanged = ^(CGRect normalized) {
        OPEditorViewController *strongSelf = weakSelf;
        if (strongSelf) strongSelf.model.cropRect = normalized;
    };
    [self.previewContainer addSubview:self.cropOverlay];

    OPDiagLog(@"editor vdl 5: spinner and label");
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

    OPDiagLog(@"editor vdl 6: mode control");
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

    OPDiagLog(@"editor vdl 7: panel");
    self.panel = [UIView new];
    self.panel.backgroundColor = [UIColor blackColor];
    self.panel.clipsToBounds = YES;
    [self.view addSubview:self.panel];
    self.panelHairline = [UIView new];
    self.panelHairline.backgroundColor = OPHairlineColor();
    self.panelHairline.userInteractionEnabled = NO;
    [self.view addSubview:self.panelHairline];
    OPDiagLog(@"editor vdl 8: build panels");
    [self op_buildPanels];
    OPDiagLog(@"editor vdl 9: panels visibility");
    [self op_updatePanelsVisibility];
    OPDiagLog(@"editor vdl 10: chrome ready");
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
