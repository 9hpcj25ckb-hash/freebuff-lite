#pragma mark - Do Not Disturb

@interface BuffyBlobDND : NSObject
+ (instancetype)shared;
- (void)queryActiveWithCompletion:(void (^)(BOOL active, BOOL available))completion;
- (void)setActive:(BOOL)active completion:(void (^)(BOOL ok, BOOL available))completion;
@end

static void BBEnsureDNDLoaded(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        void *handle = dlopen("/System/Library/PrivateFrameworks/DoNotDisturb.framework/DoNotDisturb", RTLD_NOW);
        if (!handle) {
            BBLog("DoNotDisturb dlopen failed: %{public}s", dlerror() ?: "unknown");
        }
    });
}

static BOOL BBIsDNDAvailable(void) {
    BBEnsureDNDLoaded();
    return NSClassFromString(@"DNDModeSelectionService") != Nil &&
           NSClassFromString(@"DNDModeAssertionDetails") != Nil;
}

@implementation BuffyBlobDND {
    dispatch_queue_t _queue;
}

+ (instancetype)shared {
    static BuffyBlobDND *shared;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[BuffyBlobDND alloc] init];
    });
    return shared;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _queue = dispatch_queue_create("com.nirab.buffyblobtweak.dnd", DISPATCH_QUEUE_SERIAL);
    }
    return self;
}

// Reads the state from SpringBoard's cached monitor when possible. Falls back
// to the DoNotDisturb service. Runs off the main thread.
- (void)queryActiveWithCompletion:(void (^)(BOOL, BOOL))completion {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self queryActiveWithCompletion:completion];
        });
        return;
    }
    dispatch_async(_queue, ^{
        BBEnsureDNDLoaded();
        BOOL available = NO;
        BOOL active = NO;

        Class monitorClass = NSClassFromString(@"SBDoNotDisturbStateMonitor");
        if (monitorClass && [monitorClass respondsToSelector:@selector(sharedInstance)]) {
            id<BBDNDStateMonitor> monitor = [(id<BBDNDStateMonitor>)monitorClass sharedInstance];
            if (monitor && [monitor respondsToSelector:@selector(state)]) {
                id state = [monitor state];
                if (state && [state respondsToSelector:@selector(isActive)]) {
                    active = [(id<BBDNDState>)state isActive];
                    available = YES;
                }
            }
        }

        if (!available) {
            Class stateClass = NSClassFromString(@"DNDStateService");
            if (stateClass && [stateClass respondsToSelector:@selector(serviceForClientIdentifier:)]) {
                id<BBDNDStateService> service = [(id<BBDNDStateService>)stateClass serviceForClientIdentifier:kDNDClientID];
                if (service && [service respondsToSelector:@selector(queryCurrentStateWithError:)]) {
                    NSError *error = nil;
                    id state = nil;
                    @try {
                        state = [service queryCurrentStateWithError:&error];
                    } @catch (NSException *exception) {
                        state = nil;
                    }
                    if (state && [state respondsToSelector:@selector(isActive)]) {
                        active = [(id<BBDNDState>)state isActive];
                        available = YES;
                    } else {
                        BBLog("DND state query failed: %{public}@", error.localizedDescription ?: @"unknown");
                    }
                }
            }
        }

        dispatch_async(dispatch_get_main_queue(), ^{
            if (completion) completion(active, available);
        });
    });
}

// On: takes a user-requested assertion for the default DND mode.
// Off: invalidates the active assertion, like the Focus UI does.
- (void)setActive:(BOOL)active completion:(void (^)(BOOL, BOOL))completion {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self setActive:active completion:completion];
        });
        return;
    }
    dispatch_async(_queue, ^{
        BBEnsureDNDLoaded();
        BOOL available = BBIsDNDAvailable();
        BOOL ok = NO;
        NSError *error = nil;

        if (available) {
            Class selectionClass = NSClassFromString(@"DNDModeSelectionService");
            id<BBDNDModeSelectionService> selection = nil;
            if (selectionClass && [selectionClass respondsToSelector:@selector(serviceForClientIdentifier:)]) {
                selection = [(id<BBDNDModeSelectionService>)selectionClass serviceForClientIdentifier:kDNDClientID];
            }

            if (active) {
                Class detailsClass = NSClassFromString(@"DNDModeAssertionDetails");
                Class lifetimeClass = NSClassFromString(@"DNDModeAssertionLifetime");
                id lifetime = nil;
                if (lifetimeClass && [lifetimeClass respondsToSelector:@selector(lifetimeForUserRequest)]) {
                    lifetime = [(id<BBDNDModeAssertionLifetime>)lifetimeClass lifetimeForUserRequest];
                }
                id details = [(id<BBDNDModeAssertionDetails>)detailsClass
                    userRequestedAssertionDetailsWithIdentifier:[[NSUUID UUID] UUIDString]
                    modeIdentifier:kDNDModeIdentifier
                    lifetime:lifetime];
                if (details && selection && [selection respondsToSelector:@selector(activateModeWithDetails:error:)]) {
                    NSError *firstError = nil;
                    @try {
                        ok = [selection activateModeWithDetails:details error:&firstError];
                    } @catch (NSException *exception) {
                        ok = NO;
                    }
                    if (!ok) error = firstError;
                }
                if (!ok) {
                    Class assertionClass = NSClassFromString(@"DNDModeAssertionService");
                    id<BBDNDModeAssertionService> assertionService = nil;
                    if (assertionClass && [assertionClass respondsToSelector:@selector(serviceForClientIdentifier:)]) {
                        assertionService = [(id<BBDNDModeAssertionService>)assertionClass serviceForClientIdentifier:kDNDClientID];
                    }
                    if (details && assertionService && [assertionService respondsToSelector:@selector(takeModeAssertionWithDetails:error:)]) {
                        NSError *secondError = nil;
                        id assertion = nil;
                        @try {
                            assertion = [assertionService takeModeAssertionWithDetails:details error:&secondError];
                        } @catch (NSException *exception) {
                            assertion = nil;
                        }
                        if (assertion) {
                            ok = YES;
                        } else if (!error) {
                            error = secondError;
                        }
                    }
                }
            } else {
                id assertion = nil;
                if (selection && [selection respondsToSelector:@selector(activeModeAssertionWithError:)]) {
                    NSError *lookupError = nil;
                    @try {
                        assertion = [selection activeModeAssertionWithError:&lookupError];
                    } @catch (NSException *exception) {
                        assertion = nil;
                    }
                }
                id uuid = nil;
                if (assertion && [assertion respondsToSelector:@selector(UUID)]) {
                    uuid = [(id<BBDNDModeAssertion>)assertion UUID];
                }
                if (uuid && [uuid isKindOfClass:[NSUUID class]] && selection && [selection respondsToSelector:@selector(invalidateModeAssertionWithUUID:error:)]) {
                    NSError *firstError = nil;
                    @try {
                        ok = [selection invalidateModeAssertionWithUUID:(NSUUID *)uuid error:&firstError];
                    } @catch (NSException *exception) {
                        ok = NO;
                    }
                    if (!ok) error = firstError;
                }
                if (!ok) {
                    Class assertionClass = NSClassFromString(@"DNDModeAssertionService");
                    id<BBDNDModeAssertionService> assertionService = nil;
                    if (assertionClass && [assertionClass respondsToSelector:@selector(serviceForClientIdentifier:)]) {
                        assertionService = [(id<BBDNDModeAssertionService>)assertionClass serviceForClientIdentifier:kDNDClientID];
                    }
                    if (assertionService && [assertionService respondsToSelector:@selector(invalidateActiveModeAssertionWithError:)]) {
                        NSError *secondError = nil;
                        @try {
                            ok = [assertionService invalidateActiveModeAssertionWithError:&secondError];
                        } @catch (NSException *exception) {
                            ok = NO;
                        }
                        if (!ok && !error) error = secondError;
                    }
                }
            }
        }

        if (ok) {
            BBLog("DND %{public}@ ok", active ? @"on" : @"off");
        } else {
            BBLog("DND %{public}@ failed: %{public}@", active ? @"on" : @"off", error.localizedDescription ?: @"unavailable");
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            if (completion) completion(ok, available);
        });
    });
}

@end

#pragma mark - System volume

@interface BuffyBlobAudio : NSObject
+ (instancetype)shared;
- (void)queryVolumeWithCompletion:(void (^)(float volume, BOOL available))completion;
- (void)setVolume:(float)volume completion:(void (^)(BOOL ok, float applied))completion;
@end

static id<BBAVSystemController> BBGetAVSystemController(void) {
    Class cls = NSClassFromString(@"AVSystemController");
    if (!cls) {
        static dispatch_once_t onceToken;
        dispatch_once(&onceToken, ^{
            dlopen("/System/Library/PrivateFrameworks/MediaExperience.framework/MediaExperience", RTLD_NOW);
        });
        cls = NSClassFromString(@"AVSystemController");
    }
    if (!cls || ![cls respondsToSelector:@selector(sharedAVSystemController)]) return nil;
    return [(id<BBAVSystemController>)cls sharedAVSystemController];
}

@implementation BuffyBlobAudio {
    dispatch_queue_t _queue;
}

+ (instancetype)shared {
    static BuffyBlobAudio *shared;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[BuffyBlobAudio alloc] init];
    });
    return shared;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _queue = dispatch_queue_create("com.nirab.buffyblobtweak.audio", DISPATCH_QUEUE_SERIAL);
    }
    return self;
}

- (void)queryVolumeWithCompletion:(void (^)(float, BOOL))completion {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self queryVolumeWithCompletion:completion];
        });
        return;
    }
    dispatch_async(_queue, ^{
        id<BBAVSystemController> controller = BBGetAVSystemController();
        float volume = 0.0f;
        BOOL ok = NO;
        if (controller && [controller respondsToSelector:@selector(getVolume:forCategory:)]) {
            @try {
                ok = [controller getVolume:&volume forCategory:kAudioCategory];
            } @catch (NSException *exception) {
                ok = NO;
            }
        }
        if (ok) volume = MAX(0.0f, MIN(1.0f, volume));
        dispatch_async(dispatch_get_main_queue(), ^{
            if (completion) completion(volume, ok);
        });
    });
}

- (void)setVolume:(float)volume completion:(void (^)(BOOL, float))completion {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self setVolume:volume completion:completion];
        });
        return;
    }
    float target = MAX(0.0f, MIN(1.0f, volume));
    dispatch_async(_queue, ^{
        id<BBAVSystemController> controller = BBGetAVSystemController();
        BOOL ok = NO;
        if (controller && [controller respondsToSelector:@selector(setVolumeTo:forCategory:)]) {
            @try {
                ok = [controller setVolumeTo:target forCategory:kAudioCategory];
            } @catch (NSException *exception) {
                ok = NO;
            }
        }
        if (!ok) BBLog("volume set failed");
        dispatch_async(dispatch_get_main_queue(), ^{
            if (completion) completion(ok, target);
        });
    });
}

@end

#include "BuffyBlobApps.inc"
