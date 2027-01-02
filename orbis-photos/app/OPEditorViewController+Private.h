// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - private editor interface shared by its main file and panels.

#import "OPEditorViewController.h"
#import "OPEditorModel.h"
#import "OPEditorCropView.h"
#import "OPUtil.h"
#import "OPPrefs.h"
#import "OPDiag.h"
#import <Photos/Photos.h>
#import <ImageIO/ImageIO.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, OPEditorMode) {
    OPEditorModeAdjust = 0,
    OPEditorModeFilters = 1,
    OPEditorModeCrop = 2,
};

@interface OPFilterCell : UICollectionViewCell
@property (nonatomic, strong) UIImageView *thumbView;
@property (nonatomic, strong) UILabel *nameLabel;
- (void)configureWithName:(NSString *)name image:(nullable UIImage *)image selected:(BOOL)selected;
@end

@interface OPEditorViewController ()
@property (nonatomic, strong) PHAsset *asset;
@property (nonatomic, strong) OPEditModel *model;

// Preview source (max 1600 px) and rendering state.
@property (nonatomic, strong, nullable) UIImage *sourceUIImage;
@property (nonatomic, strong, nullable) CIImage *sourcePreviewImage;
@property (nonatomic, assign) NSInteger renderGeneration;
@property (nonatomic, assign) BOOL renderInFlight;
@property (nonatomic, assign) BOOL renderPending;
@property (nonatomic, assign) OPEditorMode mode;

// Chrome.
@property (nonatomic, strong) UIView *topBar;
@property (nonatomic, strong) UIView *topBarHairline;
@property (nonatomic, strong) UIView *panelHairline;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UIButton *cancelButton;
@property (nonatomic, strong) UIButton *doneButton;
@property (nonatomic, strong) UIView *previewContainer;
@property (nonatomic, strong) UIImageView *imageView;
@property (nonatomic, strong) OPEditorCropView *cropOverlay;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@property (nonatomic, strong) UILabel *loadingLabel;
@property (nonatomic, strong) UISegmentedControl *modeControl;
@property (nonatomic, strong) UIView *panel;
@property (nonatomic, strong, nullable) UIView *savingOverlay;

// Adjust panel.
@property (nonatomic, strong) UIView *adjustPanel;
@property (nonatomic, strong) UIScrollView *chipsScroll;
@property (nonatomic, strong) UIButton *autoButton;
@property (nonatomic, strong) NSMutableArray<UIButton *> *chipButtons;
@property (nonatomic, assign) OPAdjustment selectedAdjustment;
@property (nonatomic, strong) UILabel *adjustNameLabel;
@property (nonatomic, strong) UILabel *adjustValueLabel;
@property (nonatomic, strong) UIButton *adjustResetButton;
@property (nonatomic, strong) UISlider *adjustSlider;

// Filters panel.
@property (nonatomic, strong) UICollectionView *filterCollection;
@property (nonatomic, strong) NSArray<NSString *> *filterNames;
@property (nonatomic, strong) NSMutableDictionary<NSNumber *, UIImage *> *filterThumbnails;
@property (nonatomic, assign) BOOL filterThumbsStarted;

// Crop panel.
@property (nonatomic, strong) UIView *cropPanel;
@property (nonatomic, strong) NSMutableArray<UIButton *> *cropButtons;
@property (nonatomic, strong) UISlider *straightenSlider;
@property (nonatomic, strong) UISlider *perspectiveHSlider;
@property (nonatomic, strong) UISlider *perspectiveVSlider;
@property (nonatomic, strong) UILabel *straightenValueLabel;
@property (nonatomic, strong) UILabel *perspectiveHValueLabel;
@property (nonatomic, strong) UILabel *perspectiveVValueLabel;

// Core (main file).
- (void)op_buildEditorChrome;
- (void)op_requestRender;
- (void)op_loadPreview;
- (void)op_applyPreviewImage:(UIImage *)image;
- (void)op_updateCropOverlayFrame;
- (void)op_modeChanged;
@end

@interface OPEditorViewController (OPEditorPanels)
- (void)op_updatePanelsVisibility;
- (void)op_refreshAdjustmentUI;
- (void)op_buildPanels;
- (void)op_layoutPanels;
- (void)op_prepareFilterThumbnailsIfNeeded;
- (void)op_syncGeometryControls;
@end

NS_ASSUME_NONNULL_END
