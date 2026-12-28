#pragma mark - App shortcuts

@interface BuffyBlobShortcut : NSObject
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *bundleID;
@property (nonatomic, copy) NSString *lookupName;
@end

@implementation BuffyBlobShortcut
@end

@interface BuffyBlobApps : NSObject
+ (instancetype)shared;
- (NSArray<BuffyBlobShortcut *> *)shortcutsForEntries:(NSArray<NSDictionary *> *)entries;
- (void)refreshCatalogIfNeededWithCompletion:(void (^)(void))completion;
- (void)openBundleID:(NSString *)bundleID completion:(void (^)(BOOL ok))completion;
@end

static Class BBWorkspaceClass(void) {
    Class cls = NSClassFromString(@"LSApplicationWorkspace");
    if (cls) return cls;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        dlopen("/System/Library/PrivateFrameworks/MobileCoreServices.framework/MobileCoreServices", RTLD_NOW);
        dlopen("/System/Library/Frameworks/MobileCoreServices.framework/MobileCoreServices", RTLD_NOW);
    });
    return NSClassFromString(@"LSApplicationWorkspace");
}

@implementation BuffyBlobApps {
    dispatch_queue_t _queue;
    NSDictionary *_nameToID;
    NSDictionary *_idToName;
    NSTimeInterval _catalogTime;
    BOOL _loading;
    NSMutableArray *_waiters;
}

+ (instancetype)shared {
    static BuffyBlobApps *shared;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[BuffyBlobApps alloc] init];
    });
    return shared;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _queue = dispatch_queue_create("com.nirab.buffyblobtweak.apps", DISPATCH_QUEUE_SERIAL);
        _waiters = [NSMutableArray array];
        _nameToID = @{};
        _idToName = @{};
    }
    return self;
}

// Runs on _queue. Builds display name <-> bundle id maps from LaunchServices.
- (NSDictionary *)buildCatalogOnBackground {
    NSMutableDictionary *nameToID = [NSMutableDictionary dictionary];
    NSMutableDictionary *idToName = [NSMutableDictionary dictionary];
    Class workspaceClass = BBWorkspaceClass();
    if (workspaceClass && [workspaceClass respondsToSelector:@selector(defaultWorkspace)]) {
        id<BBLSApplicationWorkspace> workspace = [(id<BBLSApplicationWorkspace>)workspaceClass defaultWorkspace];
        if (workspace && [workspace respondsToSelector:@selector(allInstalledApplications)]) {
            NSArray *apps = nil;
            @try {
                apps = [workspace allInstalledApplications];
            } @catch (NSException *exception) {
                apps = nil;
            }
            for (id item in apps) {
                @try {
                    NSString *bundleID = nil;
                    if ([item respondsToSelector:@selector(applicationIdentifier)]) {
                        id value = [(id<BBLSApplicationProxy>)item applicationIdentifier];
                        if ([value isKindOfClass:[NSString class]]) bundleID = (NSString *)value;
                    }
                    if (bundleID.length == 0 && [item respondsToSelector:@selector(bundleIdentifier)]) {
                        id value = [(id<BBLSApplicationProxy>)item bundleIdentifier];
                        if ([value isKindOfClass:[NSString class]]) bundleID = (NSString *)value;
                    }
                    NSString *name = nil;
                    if ([item respondsToSelector:@selector(localizedName)]) {
                        id value = [(id<BBLSApplicationProxy>)item localizedName];
                        if ([value isKindOfClass:[NSString class]]) name = (NSString *)value;
                    }
                    if (bundleID.length == 0 || name.length == 0) continue;
                    if (!idToName[bundleID]) idToName[bundleID] = name;
                    NSString *key = [name lowercaseString];
                    if (key.length > 0 && !nameToID[key]) nameToID[key] = bundleID;
                } @catch (NSException *exception) {
                    continue;
                }
            }
        }
    } else {
        BBLog("LSApplicationWorkspace is not available");
    }
    BBLog("app catalog: %lu app(s)", (unsigned long)idToName.count);
    return @{ @"nameToID": [nameToID copy], @"idToName": [idToName copy] };
}

// Rebuilds the app catalog at most once every kCatalogMaxAge seconds, on a
// background queue. Completion runs on the main thread.
- (void)refreshCatalogIfNeededWithCompletion:(void (^)(void))completion {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self refreshCatalogIfNeededWithCompletion:completion];
        });
        return;
    }
    NSTimeInterval now = [[NSDate date] timeIntervalSince1970];
    if (_catalogTime > 0.0 && (now - _catalogTime) < kCatalogMaxAge) {
        if (completion) completion();
        return;
    }
    if (completion) [_waiters addObject:[completion copy]];
    if (_loading) return;
    _loading = YES;
    __weak typeof(self) weakSelf = self;
    dispatch_async(_queue, ^{
        NSDictionary *catalog = [weakSelf buildCatalogOnBackground];
        dispatch_async(dispatch_get_main_queue(), ^{
            BuffyBlobApps *strongSelf = weakSelf;
            if (!strongSelf) return;
            NSDictionary *nameToID = catalog[@"nameToID"];
            NSDictionary *idToName = catalog[@"idToName"];
            strongSelf->_nameToID = [nameToID isKindOfClass:[NSDictionary class]] ? nameToID : @{};
            strongSelf->_idToName = [idToName isKindOfClass:[NSDictionary class]] ? idToName : @{};
            strongSelf->_catalogTime = [[NSDate date] timeIntervalSince1970];
            strongSelf->_loading = NO;
            NSArray *waiters = [strongSelf->_waiters copy];
            [strongSelf->_waiters removeAllObjects];
            for (void (^block)(void) in waiters) {
                block();
            }
        });
    });
}

- (NSString *)fallbackTitleForBundleID:(NSString *)bundleID {
    static NSDictionary *known = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        known = @{
            @"com.apple.mobilesafari": @"Safari",
            @"com.apple.mobilenotes": @"Notes",
            @"com.apple.Preferences": @"Settings",
            @"com.apple.DocumentsApp": @"Files",
            @"com.apple.mobileslideshow": @"Photos",
            @"com.apple.AppStore": @"App Store",
            @"com.apple.mobilemail": @"Mail",
            @"com.apple.Maps": @"Maps",
            @"com.apple.mobilecal": @"Calendar",
            @"com.apple.mobiletimer": @"Clock",
            @"com.apple.mobilecamera": @"Camera",
            @"com.apple.Music": @"Music",
        };
    });
    NSString *title = known[bundleID];
    if ([title isKindOfClass:[NSString class]]) return title;
    NSString *last = [bundleID componentsSeparatedByString:@"."].lastObject;
    return last.length > 0 ? [last capitalizedString] : bundleID;
}

- (NSArray<BuffyBlobShortcut *> *)shortcutsForEntries:(NSArray<NSDictionary *> *)entries {
    NSMutableArray<BuffyBlobShortcut *> *result = [NSMutableArray array];
    for (NSDictionary *entry in entries) {
        if (result.count >= kMaxApps) break;
        if (![entry isKindOfClass:[NSDictionary class]]) continue;
        NSString *bundleID = [entry[@"bundleID"] isKindOfClass:[NSString class]] ? entry[@"bundleID"] : nil;
        NSString *name = [entry[@"name"] isKindOfClass:[NSString class]] ? entry[@"name"] : nil;
        BuffyBlobShortcut *shortcut = [[BuffyBlobShortcut alloc] init];
        if (bundleID.length > 0) {
            shortcut.bundleID = bundleID;
            id known = _idToName[bundleID];
            NSString *resolved = [known isKindOfClass:[NSString class]] ? known : nil;
            shortcut.title = name.length > 0 ? name : (resolved.length > 0 ? resolved : [self fallbackTitleForBundleID:bundleID]);
        } else if (name.length > 0) {
            shortcut.lookupName = name;
            id found = _nameToID[[name lowercaseString]];
            shortcut.bundleID = [found isKindOfClass:[NSString class]] ? found : nil;
            shortcut.title = name;
        } else {
            continue;
        }
        [result addObject:shortcut];
    }
    return [result copy];
}

- (void)openBundleID:(NSString *)bundleID completion:(void (^)(BOOL))completion {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self openBundleID:bundleID completion:completion];
        });
        return;
    }
    NSString *identifier = [bundleID copy];
    if (identifier.length == 0) {
        if (completion) completion(NO);
        return;
    }
    id<BBSpringBoardApp> springBoard = (id<BBSpringBoardApp>)[UIApplication sharedApplication];
    dispatch_async(_queue, ^{
        BOOL ok = NO;
        Class workspaceClass = BBWorkspaceClass();
        if (workspaceClass && [workspaceClass respondsToSelector:@selector(defaultWorkspace)]) {
            id<BBLSApplicationWorkspace> workspace = [(id<BBLSApplicationWorkspace>)workspaceClass defaultWorkspace];
            if (workspace && [workspace respondsToSelector:@selector(openApplicationWithBundleID:)]) {
                @try {
                    [workspace openApplicationWithBundleID:identifier];
                    ok = YES;
                } @catch (NSException *exception) {
                    ok = NO;
                }
            }
        }
        if (!ok && springBoard && [springBoard respondsToSelector:@selector(launchApplicationWithIdentifier:suspended:)]) {
            @try {
                ok = [springBoard launchApplicationWithIdentifier:identifier suspended:NO];
            } @catch (NSException *exception) {
                ok = NO;
            }
        }
        BBLog("open app %{public}@: %{public}@", identifier, ok ? @"ok" : @"failed");
        dispatch_async(dispatch_get_main_queue(), ^{
            if (completion) completion(ok);
        });
    });
}

@end

#include "BuffyBlobPanel.inc"
