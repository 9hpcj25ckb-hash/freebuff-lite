// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - shared preferences (NSUserDefaults suite com.nirab.orbisphotos).

#import "OPPrefs.h"
#import "OPCore.h"

NSString * const OPPreferencesDidChangeNotification = @"OPPreferencesDidChangeNotification";

NSString * const OPKeySidebarHidden = @"sidebarHidden";
NSString * const OPKeyGridColumns = @"gridColumns";
NSString * const OPKeyPhotoOverrideEnabled = @"photoOverrideEnabled";
NSString * const OPKeyLockEnabled = @"lockEnabled";
NSString * const OPKeyLockMode = @"lockMode";
NSString * const OPKeyLockPatternGrid = @"lockPatternGrid";
NSString * const OPKeyLockPassAlnum = @"lockPassAlnum";
NSString * const OPKeyLockPassLength = @"lockPassLength";
NSString * const OPKeyLockGraceSeconds = @"lockGraceSeconds";
NSString * const OPKeyLockFailCount = @"lockFailCount";
NSString * const OPKeyLockBlockedUntil = @"lockBlockedUntil";
NSString * const OPKeyThumbQuality = @"thumbQuality";
NSString * const OPKeyCacheMB = @"cacheMB";
NSString * const OPKeyShareMaxDimension = @"shareMaxDimension";

@implementation OPPrefs

+ (NSUserDefaults *)freshDefaults {
    // One suite instance per process, created once. Reading no longer creates
    // a new NSUserDefaults and synchronizes on every thumbnail request; call
    // reloadFromDisk (app foreground, settings open) to pull external writes.
    static NSUserDefaults *defaults;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        defaults = [[NSUserDefaults alloc] initWithSuiteName:[NSString stringWithUTF8String:OP_SUITE_NAME]];
        if (!defaults) defaults = [NSUserDefaults standardUserDefaults];
    });
    return defaults;
}

+ (void)reloadFromDisk {
    @try {
        [[self freshDefaults] synchronize];
    } @catch (NSException *exception) {
        (void)exception;
    }
}

+ (BOOL)boolForKey:(NSString *)key defaultValue:(BOOL)defaultValue {
    @try {
        id value = [[self freshDefaults] objectForKey:key];
        if ([value isKindOfClass:[NSNumber class]]) return [(NSNumber *)value boolValue];
    } @catch (NSException *exception) {
        (void)exception;
    }
    return defaultValue;
}

+ (NSInteger)integerForKey:(NSString *)key defaultValue:(NSInteger)defaultValue {
    @try {
        id value = [[self freshDefaults] objectForKey:key];
        if ([value isKindOfClass:[NSNumber class]]) return [(NSNumber *)value integerValue];
    } @catch (NSException *exception) {
        (void)exception;
    }
    return defaultValue;
}

+ (double)doubleForKey:(NSString *)key defaultValue:(double)defaultValue {
    @try {
        id value = [[self freshDefaults] objectForKey:key];
        if ([value isKindOfClass:[NSNumber class]]) return [(NSNumber *)value doubleValue];
    } @catch (NSException *exception) {
        (void)exception;
    }
    return defaultValue;
}

+ (void)setBool:(BOOL)value forKey:(NSString *)key {
    @try {
        NSUserDefaults *defaults = [self freshDefaults];
        [defaults setBool:value forKey:key];
        [defaults synchronize];
    } @catch (NSException *exception) {
        (void)exception;
    }
    [self postDidChange];
}

+ (void)setInteger:(NSInteger)value forKey:(NSString *)key {
    @try {
        NSUserDefaults *defaults = [self freshDefaults];
        [defaults setInteger:value forKey:key];
        [defaults synchronize];
    } @catch (NSException *exception) {
        (void)exception;
    }
    [self postDidChange];
}

+ (void)setDouble:(double)value forKey:(NSString *)key {
    @try {
        NSUserDefaults *defaults = [self freshDefaults];
        [defaults setDouble:value forKey:key];
        [defaults synchronize];
    } @catch (NSException *exception) {
        (void)exception;
    }
    [self postDidChange];
}

+ (void)removeObjectForKey:(NSString *)key {
    @try {
        NSUserDefaults *defaults = [self freshDefaults];
        [defaults removeObjectForKey:key];
        [defaults synchronize];
    } @catch (NSException *exception) {
        (void)exception;
    }
    [self postDidChange];
}

+ (void)postDidChange {
    void (^post)(void) = ^{
        [[NSNotificationCenter defaultCenter] postNotificationName:OPPreferencesDidChangeNotification object:nil];
    };
    if ([NSThread isMainThread]) {
        post();
    } else {
        dispatch_async(dispatch_get_main_queue(), post);
    }
}

+ (BOOL)sidebarHidden { return [self boolForKey:OPKeySidebarHidden defaultValue:NO]; }
+ (void)setSidebarHidden:(BOOL)hidden { [self setBool:hidden forKey:OPKeySidebarHidden]; }

+ (NSInteger)gridColumns { return [self integerForKey:OPKeyGridColumns defaultValue:OP_GRID_COLUMNS_AUTO]; }
+ (void)setGridColumns:(NSInteger)columns { [self setInteger:columns forKey:OPKeyGridColumns]; }

+ (BOOL)photoOverrideEnabled { return [self boolForKey:OPKeyPhotoOverrideEnabled defaultValue:NO]; }
+ (void)setPhotoOverrideEnabled:(BOOL)enabled { [self setBool:enabled forKey:OPKeyPhotoOverrideEnabled]; }

+ (BOOL)lockEnabled { return [self boolForKey:OPKeyLockEnabled defaultValue:NO]; }
+ (void)setLockEnabled:(BOOL)enabled { [self setBool:enabled forKey:OPKeyLockEnabled]; }
+
+ (NSInteger)lockMode { return [self integerForKey:OPKeyLockMode defaultValue:1]; }
+ (void)setLockMode:(NSInteger)mode { [self setInteger:mode forKey:OPKeyLockMode]; }
+
+ (NSInteger)lockPatternGrid {
    NSInteger grid = [self integerForKey:OPKeyLockPatternGrid defaultValue:3];
    return (grid == 4) ? 4 : 3;
}
+ (void)setLockPatternGrid:(NSInteger)grid { [self setInteger:(grid == 4 ? 4 : 3) forKey:OPKeyLockPatternGrid]; }
+
+ (BOOL)lockPassAlnum { return [self boolForKey:OPKeyLockPassAlnum defaultValue:NO]; }
+ (void)setLockPassAlnum:(BOOL)alnum { [self setBool:alnum forKey:OPKeyLockPassAlnum]; }
+
+ (NSInteger)lockPassLength {
    NSInteger length = [self integerForKey:OPKeyLockPassLength defaultValue:6];
    if (length < 4) length = 4;
    if (length > 8) length = 8;
    return length;
}
+ (void)setLockPassLength:(NSInteger)length { [self setInteger:length forKey:OPKeyLockPassLength]; }
+
+ (NSInteger)lockGraceSeconds {
    NSInteger seconds = [self integerForKey:OPKeyLockGraceSeconds defaultValue:OP_LOCK_GRACE_DEFAULT];
    if (seconds < 0) seconds = 0;
    if (seconds > 3600) seconds = 3600;
    return seconds;
}
+ (void)setLockGraceSeconds:(NSInteger)seconds { [self setInteger:seconds forKey:OPKeyLockGraceSeconds]; }
+
+ (NSInteger)lockFailCount {
    NSInteger count = [self integerForKey:OPKeyLockFailCount defaultValue:0];
    return count < 0 ? 0 : count;
}
+ (void)setLockFailCount:(NSInteger)count { [self setInteger:count forKey:OPKeyLockFailCount]; }
+
+ (double)lockBlockedUntil { return [self doubleForKey:OPKeyLockBlockedUntil defaultValue:0.0]; }
+ (void)setLockBlockedUntil:(double)timestamp { [self setDouble:timestamp forKey:OPKeyLockBlockedUntil]; }
+
+ (NSInteger)thumbQuality { return OPThumbQualityClamped((int)[self integerForKey:OPKeyThumbQuality defaultValue:0]); }
+ (void)setThumbQuality:(NSInteger)quality { [self setInteger:quality forKey:OPKeyThumbQuality]; }
+
+ (NSInteger)cacheMB { return OPCacheMBClamped((int)[self integerForKey:OPKeyCacheMB defaultValue:48]); }
+ (void)setCacheMB:(NSInteger)megabytes {
    [self setInteger:(NSInteger)OPCacheMBClamped((int)megabytes) forKey:OPKeyCacheMB];
}
+
+ (NSInteger)shareMaxDimension {
    return OPShareMaxDimension((int)[self integerForKey:OPKeyShareMaxDimension defaultValue:OP_SHARE_DEFAULT_MAX_DIMENSION]);
}
+ (void)setShareMaxDimension:(NSInteger)pixels { [self setInteger:pixels forKey:OPKeyShareMaxDimension]; }
+
@end
