// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - preference bundle part 1: classes, helpers, lifecycle and
// row builders (BuffyAsk prefs style, true-black instead of system backgrounds).

#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import <dlfcn.h>
#import <os/log.h>
#import "../shared/OPPrefs.h"
#import "../shared/OPCore.h"

// Preferences.framework's list controller. Only UIViewController behavior is used.
@interface PSListController : UIViewController
@end

// Private Launch Services classes, reached through NSClassFromString so the
// bundle has no link-time dependency on MobileCoreServices.
@interface LSApplicationProxy : NSObject
- (NSString *)bundleIdentifier;
- (NSString *)localizedName;
@end

@interface LSApplicationWorkspace : NSObject
+ (instancetype)defaultWorkspace;
- (NSArray *)allInstalledApplications;
- (NSArray *)allApplications;
@end

// Private UIKit app icon lookup. Guarded with respondsToSelector at runtime.
@interface UIImage (OrbisPrefsIcon)
+ (UIImage *)_applicationIconImageForBundleIdentifier:(NSString *)bundleIdentifier format:(int)format scale:(CGFloat)scale;
@end

@interface OPOrbisSwitch : UISwitch
@property (nonatomic, copy) NSString *prefKey;
@end
@implementation OPOrbisSwitch
@end

@interface OPOrbisSegmented : UISegmentedControl
@property (nonatomic, copy) NSString *prefKey;
@end
@implementation OPOrbisSegmented
@end

@interface OPOrbisSlider : UISlider
@property (nonatomic, copy) NSString *prefKey;
@property (nonatomic, weak) UILabel *opValueLabel;
@end
@implementation OPOrbisSlider
@end

static os_log_t OPOrbisPrefsLog(void) {
    static os_log_t log;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ log = os_log_create("com.nirab.orbisphotos", "Prefs"); });
    return log;
}

// LSApplicationWorkspace lives in MobileCoreServices. It is normally already
// loaded in Settings.
static void OPEnsureAppListFrameworkLoaded(void) {
    if (NSClassFromString(@"LSApplicationWorkspace") != nil) return;
    NSArray<NSString *> *paths = @[
        @"/System/Library/PrivateFrameworks/MobileCoreServices.framework/MobileCoreServices",
        @"/System/Library/Frameworks/MobileCoreServices.framework/MobileCoreServices",
        @"/var/jb/System/Library/PrivateFrameworks/MobileCoreServices.framework/MobileCoreServices",
    ];
    for (NSString *path in paths) {
        if (NSClassFromString(@"LSApplicationWorkspace") != nil) break;
        dlopen(path.UTF8String, RTLD_NOW | RTLD_GLOBAL);
    }
}

static NSDictionary<NSString *, NSString *> *OPPrefsPhotosAppInfo(void) {
    NSString *name = @"Photos";
    NSString *bundleID = @"com.apple.mobileslideshow";
    @try {
        OPEnsureAppListFrameworkLoaded();
        Class workspaceClass = NSClassFromString(@"LSApplicationWorkspace");
        if (workspaceClass) {
            id workspace = [workspaceClass defaultWorkspace];
            NSArray *apps = nil;
            if ([workspace respondsToSelector:@selector(allInstalledApplications)]) {
                apps = [workspace allInstalledApplications];
            } else if ([workspace respondsToSelector:@selector(allApplications)]) {
                apps = [workspace allApplications];
            }
            for (id proxy in apps) {
                @try {
                    NSString *identifier = [proxy respondsToSelector:@selector(bundleIdentifier)] ? [proxy bundleIdentifier] : nil;
                    if (![identifier isEqualToString:bundleID]) continue;
                    NSString *localized = [proxy respondsToSelector:@selector(localizedName)] ? [proxy localizedName] : nil;
                    if (localized.length > 0) name = localized;
                    break;
                } @catch (NSException *exception) {
                    (void)exception;
                }
            }
        }
    } @catch (NSException *exception) {
        (void)exception;
    }
    return @{ @"name": name, @"bundleID": bundleID };
}

static UIImage *OPPrefsPlaceholderIcon(NSString *name) {
    UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat defaultFormat];
    format.opaque = NO;
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(36.0, 36.0) format:format];
    return [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
        (void)context;
        UIBezierPath *path = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(0.0, 0.0, 36.0, 36.0) cornerRadius:8.0];
        [[UIColor colorWithWhite:0.20 alpha:1.0] setFill];
        [path fill];
        NSString *letter = @"?";
        if (name.length > 0) {
            NSRange first = [name rangeOfComposedCharacterSequenceAtIndex:0];
            letter = [[name substringWithRange:first] uppercaseString];
        }
        NSDictionary<NSAttributedStringKey, id> *attrs = @{
            NSFontAttributeName: [UIFont systemFontOfSize:17.0 weight:UIFontWeightSemibold],
            NSForegroundColorAttributeName: [UIColor whiteColor],
        };
        CGSize size = [letter sizeWithAttributes:attrs];
        [letter drawAtPoint:CGPointMake((36.0 - size.width) / 2.0, (36.0 - size.height) / 2.0) withAttributes:attrs];
    }];
}

static UIImage *OPPrefsApplicationIcon(NSString *bundleID, NSString *name) {
    UIImage *icon = nil;
    @try {
        SEL selector = NSSelectorFromString(@"_applicationIconImageForBundleIdentifier:format:scale:");
        if (bundleID.length > 0 && [UIImage respondsToSelector:selector]) {
            icon = ((UIImage *(*)(id, SEL, id, int, CGFloat))objc_msgSend)([UIImage class], selector, bundleID, 10,
                                                                          UIScreen.mainScreen.scale);
        }
    } @catch (NSException *exception) {
        icon = nil;
    }
    if (icon == nil) icon = OPPrefsPlaceholderIcon(name);
    return icon;
}

@interface OrbisPhotosPrefsListController : PSListController <UITextFieldDelegate> {
    UIScrollView *_scrollView;
    UIStackView *_contentStack;
    UITextField *_searchField;
    UILabel *_statusLabel;
    NSMutableArray<NSDictionary *> *_searchSections;
    NSMutableDictionary *_currentSectionInfo;
    UIStackView *_currentRowsStack;
}
- (void)op_buildInterface;
- (void)op_applyFilter;
- (void)op_setSavedStatusForOverride:(BOOL)overrideToggle;
- (void)op_buildSidebarSection;
- (void)op_buildGridSection;
- (void)op_buildOverrideSection;
- (void)op_buildLockSection;
- (void)op_buildLockBehaviorSection;
- (void)op_buildThumbnailsSection;
- (void)op_buildSharingSection;
- (void)op_buildAboutSection;
- (UIView *)op_statusRowTitle:(NSString *)title value:(NSString *)value search:(NSString *)extra;
@end
