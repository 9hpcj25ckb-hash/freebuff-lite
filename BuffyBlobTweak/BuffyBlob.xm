// BuffyBlob.xm
//
// Rootless SpringBoard tweak (Dopamine / ElleKit / MobileSubstrate).
// A small Dynamic Island style "Buffy blob" opens on a long press in the
// top-center hot zone (over the status bar and above other status bar
// tweaks). Inside: a short Buffy chat, app shortcuts and quick actions.
// All settings live in /var/mobile/Library/Preferences/com.nirab.buffyblobtweak.json
//
// This tweak is separate from BuffyAsk and does not hook or change it.
// The implementation is split into .inc files that are included below in
// order, so the whole tweak compiles as one translation unit.

#import <UIKit/UIKit.h>
#import <os/log.h>
#import <objc/runtime.h>
#import <dlfcn.h>
#import <math.h>

// ---------------------------------------------------------------------------
// Fixed settings. Topic names, title and app shortcuts are in the JSON config
// (kConfigPath); the values below are the built-in fallbacks.
// ---------------------------------------------------------------------------
static NSString * const kDefaultsSuite          = @"com.nirab.buffyblobtweak";
static NSString * const kConfigPath             = @"/var/mobile/Library/Preferences/com.nirab.buffyblobtweak.json";
static NSString * const kDefaultNTFYServer      = @"https://ntfy.sh";
static NSString * const kDefaultSendTopic       = @"buffy_btw_nirabkc77";
static NSString * const kDefaultReplyTopic      = @"buffy_blob_reply_nirabkc77";
static NSString * const kDefaultSendTitle       = @"buffy blob chat";
static NSString * const kFirstRunReplySince     = @"12h";

static NSString * const kDNDClientID            = @"com.apple.donotdisturb.control-center.module";
static NSString * const kDNDModeIdentifier      = @"com.apple.donotdisturb.mode.default";
static NSString * const kAudioCategory          = @"Audio/Video";

static const NSUInteger kMaxApps                = 5;
static const CGFloat kBuffyBlobTopGap           = 6.0;
static const NSTimeInterval kMaxReplyWait       = 180.0;
static const NSTimeInterval kCatalogMaxAge      = 120.0;

static os_log_t BuffyBlobLog(void) {
    static os_log_t log;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        log = os_log_create("com.nirab.buffyblobtweak", "BuffyBlob");
    });
    return log;
}

#define BBLog(fmt, ...) os_log(BuffyBlobLog(), "[BuffyBlob] " fmt, ##__VA_ARGS__)

// ---------------------------------------------------------------------------
// Private API protocols. Every call is guarded with respondsToSelector: and
// loaded through NSClassFromString / dlopen, so nothing private is linked.
// ---------------------------------------------------------------------------

@protocol BBLSApplicationProxy <NSObject>
- (id)localizedName;
- (id)applicationIdentifier;
- (id)bundleIdentifier;
@end

@protocol BBLSApplicationWorkspace <NSObject>
+ (id)defaultWorkspace;
- (void)openApplicationWithBundleID:(NSString *)bundleID;
- (NSArray *)allInstalledApplications;
@end

@protocol BBSpringBoardApp <NSObject>
- (BOOL)launchApplicationWithIdentifier:(NSString *)identifier suspended:(BOOL)suspended;
@end

@protocol BBAVSystemController <NSObject>
+ (id)sharedAVSystemController;
- (BOOL)getVolume:(float *)volume forCategory:(NSString *)category;
- (BOOL)setVolumeTo:(float)volume forCategory:(NSString *)category;
@end

@protocol BBDNDModeAssertionDetails <NSObject>
+ (id)userRequestedAssertionDetailsWithIdentifier:(NSString *)identifier
                                   modeIdentifier:(NSString *)modeIdentifier
                                         lifetime:(id)lifetime;
@end

@protocol BBDNDModeAssertionLifetime <NSObject>
+ (id)lifetimeForUserRequest;
@end

@protocol BBDNDModeAssertion <NSObject>
- (id)UUID;
@end

@protocol BBDNDModeSelectionService <NSObject>
+ (id)serviceForClientIdentifier:(NSString *)identifier;
- (BOOL)activateModeWithDetails:(id)details error:(NSError **)error;
- (id)activeModeAssertionWithError:(NSError **)error;
- (BOOL)invalidateModeAssertionWithUUID:(id)uuid error:(NSError **)error;
@end

@protocol BBDNDModeAssertionService <NSObject>
+ (id)serviceForClientIdentifier:(NSString *)identifier;
- (id)takeModeAssertionWithDetails:(id)details error:(NSError **)error;
- (BOOL)invalidateActiveModeAssertionWithError:(NSError **)error;
@end

@protocol BBDNDState <NSObject>
- (BOOL)isActive;
@end

@protocol BBDNDStateService <NSObject>
+ (id)serviceForClientIdentifier:(NSString *)identifier;
- (id)queryCurrentStateWithError:(NSError **)error;
@end

@protocol BBDNDStateMonitor <NSObject>
+ (id)sharedInstance;
- (id)state;
@end

// ---------------------------------------------------------------------------
// Small value helpers
// ---------------------------------------------------------------------------

static NSString *BBTrimmedString(id value) {
    if (![value isKindOfClass:[NSString class]]) return nil;
    return [(NSString *)value stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
}

static double BBClampDouble(double value, double low, double high) {
    if (isnan(value) || isinf(value)) return low;
    if (value < low) return low;
    if (value > high) return high;
    return value;
}

static NSString *BBSanitizeServer(NSString *value, NSString *fallback) {
    NSString *text = BBTrimmedString(value);
    if (text.length == 0) return fallback;
    while ([text hasSuffix:@"/"]) {
        text = [text substringToIndex:text.length - 1];
    }
    NSString *lower = [text lowercaseString];
    if (![lower hasPrefix:@"https://"] && ![lower hasPrefix:@"http://"]) return fallback;
    return text.length > 0 ? text : fallback;
}

static NSString *BBSanitizeTopic(NSString *value, NSString *fallback) {
    NSString *text = BBTrimmedString(value);
    if (text.length == 0) return fallback;
    NSCharacterSet *bad = [NSCharacterSet characterSetWithCharactersInString:@"/?# \t\r\n"];
    if ([text rangeOfCharacterFromSet:bad].location != NSNotFound) return fallback;
    return text;
}

static NSString *BBSanitizeTitle(NSString *value, NSString *fallback) {
    NSString *text = BBTrimmedString(value);
    if (text.length == 0) return fallback;
    text = [text stringByReplacingOccurrencesOfString:@"\n" withString:@" "];
    text = [text stringByReplacingOccurrencesOfString:@"\r" withString:@" "];
    // ntfy reads the Title header as ASCII. Non-ASCII titles fall back.
    if (![text canBeConvertedToEncoding:NSASCIIStringEncoding]) return fallback;
    return text;
}

#pragma mark - JSON config

@interface BuffyBlobConfig : NSObject
@property (nonatomic, copy) NSString *ntfyServer;
@property (nonatomic, copy) NSString *sendTopic;
@property (nonatomic, copy) NSString *replyTopic;
@property (nonatomic, copy) NSString *sendTitle;
@property (nonatomic, assign) CGFloat hotZoneWidth;
@property (nonatomic, assign) CGFloat hotZoneHeight;
@property (nonatomic, assign) CGFloat hotZoneTop;
@property (nonatomic, assign) CGFloat hotZoneCenterXOffset;
@property (nonatomic, assign) CGFloat windowLevelExtra;
@property (nonatomic, copy) NSString *chatInputStyle;
@property (nonatomic, assign) CGFloat brightnessLevel;
@property (nonatomic, copy) NSArray<NSDictionary *> *appEntries;
+ (instancetype)defaultConfig;
+ (instancetype)loadFromDisk;
+ (NSArray<NSDictionary *> *)defaultAppEntries;
- (NSDictionary *)dictionaryRepresentation;
- (NSString *)prettyJSONString;
+ (double)numberIn:(NSDictionary *)dict key:(NSString *)key fallback:(double)fallback;
@end

@implementation BuffyBlobConfig

+ (NSArray<NSDictionary *> *)defaultAppEntries {
    return @[
        @{ @"name": @"Safari",   @"bundleID": @"com.apple.mobilesafari" },
        @{ @"name": @"Notes",    @"bundleID": @"com.apple.mobilenotes" },
        @{ @"name": @"Settings", @"bundleID": @"com.apple.Preferences" },
        @{ @"name": @"Files",    @"bundleID": @"com.apple.DocumentsApp" },
        @{ @"name": @"Photos",   @"bundleID": @"com.apple.mobileslideshow" },
    ];
}

+ (instancetype)defaultConfig {
    BuffyBlobConfig *config = [[BuffyBlobConfig alloc] init];
    config.ntfyServer = kDefaultNTFYServer;
    config.sendTopic = kDefaultSendTopic;
    config.replyTopic = kDefaultReplyTopic;
    config.sendTitle = kDefaultSendTitle;
    config.hotZoneWidth = 132.0;
    config.hotZoneHeight = 30.0;
    config.hotZoneTop = 0.0;
    config.hotZoneCenterXOffset = 0.0;
    config.windowLevelExtra = 100.0;
    config.chatInputStyle = @"inline";
    config.brightnessLevel = 0.25;
    config.appEntries = [self defaultAppEntries];
    return config;
}

- (NSDictionary *)dictionaryRepresentation {
    return @{
        @"ntfyServer": self.ntfyServer ?: kDefaultNTFYServer,
        @"sendTopic": self.sendTopic ?: kDefaultSendTopic,
        @"replyTopic": self.replyTopic ?: kDefaultReplyTopic,
        @"sendTitle": self.sendTitle ?: kDefaultSendTitle,
        @"hotZone": @{
            @"width": @(self.hotZoneWidth),
            @"height": @(self.hotZoneHeight),
            @"top": @(self.hotZoneTop),
            @"centerXOffset": @(self.hotZoneCenterXOffset),
        },
        @"windowLevelExtra": @(self.windowLevelExtra),
        @"chatInputStyle": self.chatInputStyle ?: @"inline",
        @"brightnessLevel": @(self.brightnessLevel),
        @"apps": self.appEntries ?: @[],
    };
}

- (NSString *)prettyJSONString {
    NSData *data = [NSJSONSerialization dataWithJSONObject:[self dictionaryRepresentation]
                                                   options:(NSJSONWritingPrettyPrinted | NSJSONWritingSortedKeys)
                                                     error:NULL];
    if (!data) return @"{}\n";
    NSMutableString *text = [[NSMutableString alloc] initWithData:data encoding:NSUTF8StringEncoding];
    if (!text) return @"{}\n";
    [text appendString:@"\n"];
    return text;
}

+ (NSArray<NSDictionary *> *)normalizedEntriesJSON:(NSArray *)rawEntries {
    NSMutableArray<NSDictionary *> *entries = [NSMutableArray array];
    for (id item in rawEntries) {
        if (entries.count >= kMaxApps) break;
        if ([item isKindOfClass:[NSString class]]) {
            NSString *text = BBTrimmedString(item);
            if (text.length == 0) continue;
            BOOL hasDot = [text rangeOfString:@"."].location != NSNotFound;
            BOOL hasSpace = [text rangeOfCharacterFromSet:[NSCharacterSet whitespaceCharacterSet]].location != NSNotFound;
            if (hasDot && !hasSpace) {
                [entries addObject:@{ @"bundleID": text }];
            } else {
                [entries addObject:@{ @"name": text }];
            }
        } else if ([item isKindOfClass:[NSDictionary class]]) {
            NSDictionary *dict = (NSDictionary *)item;
            NSString *bundleID = BBTrimmedString(dict[@"bundleID"]);
            NSString *name = BBTrimmedString(dict[@"name"]);
            NSMutableDictionary *entry = [NSMutableDictionary dictionary];
            if (bundleID.length > 0) entry[@"bundleID"] = bundleID;
            if (name.length > 0) entry[@"name"] = name;
            if (entry.count > 0) [entries addObject:[entry copy]];
        }
    }
    return entries;
}

+ (void)writeDefaultConfigFile {
    NSString *json = [[self defaultConfig] prettyJSONString];
    NSData *data = [json dataUsingEncoding:NSUTF8StringEncoding];
    NSError *error = nil;
    BOOL ok = [data writeToFile:kConfigPath options:NSDataWritingAtomic error:&error];
    if (!ok) {
        [[NSFileManager defaultManager] createDirectoryAtPath:[kConfigPath stringByDeletingLastPathComponent]
                                  withIntermediateDirectories:YES
                                                   attributes:nil
                                                        error:NULL];
        error = nil;
        ok = [data writeToFile:kConfigPath options:NSDataWritingAtomic error:&error];
    }
    if (ok) {
        BBLog("wrote default config to %{public}@", kConfigPath);
    } else {
        BBLog("could not write default config: %{public}@", error.localizedDescription ?: @"unknown");
    }
}

+ (instancetype)loadFromDisk {
    BuffyBlobConfig *config = [self defaultConfig];
    @try {
        NSFileManager *manager = [NSFileManager defaultManager];
        if (![manager fileExistsAtPath:kConfigPath]) {
            [self writeDefaultConfigFile];
            return config;
        }
        NSError *error = nil;
        NSData *data = [NSData dataWithContentsOfFile:kConfigPath options:0 error:&error];
        if (!data) {
            BBLog("config read failed: %{public}@", error.localizedDescription ?: @"unknown");
            return config;
        }
        id object = nil;
        @try {
            object = [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];
        } @catch (NSException *exception) {
            object = nil;
        }
        if (![object isKindOfClass:[NSDictionary class]]) {
            BBLog("config is not a JSON object; using defaults");
            return config;
        }
        NSDictionary *json = (NSDictionary *)object;

        config.ntfyServer = BBSanitizeServer(json[@"ntfyServer"], config.ntfyServer);
        config.sendTopic = BBSanitizeTopic(json[@"sendTopic"], config.sendTopic);
        config.replyTopic = BBSanitizeTopic(json[@"replyTopic"], config.replyTopic);
        config.sendTitle = BBSanitizeTitle(json[@"sendTitle"], config.sendTitle);

        id zoneValue = json[@"hotZone"];
        if ([zoneValue isKindOfClass:[NSDictionary class]]) {
            NSDictionary *zone = (NSDictionary *)zoneValue;
            config.hotZoneWidth = (CGFloat)BBClampDouble([self numberIn:zone key:@"width" fallback:config.hotZoneWidth], 44.0, 800.0);
            config.hotZoneHeight = (CGFloat)BBClampDouble([self numberIn:zone key:@"height" fallback:config.hotZoneHeight], 16.0, 240.0);
            config.hotZoneTop = (CGFloat)BBClampDouble([self numberIn:zone key:@"top" fallback:config.hotZoneTop], 0.0, 800.0);
            config.hotZoneCenterXOffset = (CGFloat)BBClampDouble([self numberIn:zone key:@"centerXOffset" fallback:config.hotZoneCenterXOffset], -4000.0, 4000.0);
        }
        config.windowLevelExtra = (CGFloat)BBClampDouble([self numberIn:json key:@"windowLevelExtra" fallback:config.windowLevelExtra], 1.0, 500000.0);

        NSString *style = [BBTrimmedString(json[@"chatInputStyle"]) lowercaseString];
        config.chatInputStyle = [style isEqualToString:@"alert"] ? @"alert" : @"inline";
        config.brightnessLevel = (CGFloat)BBClampDouble([self numberIn:json key:@"brightnessLevel" fallback:config.brightnessLevel], 0.05, 1.0);

        id appsValue = json[@"apps"];
        if ([appsValue isKindOfClass:[NSArray class]]) {
            config.appEntries = [self normalizedEntriesJSON:(NSArray *)appsValue];
        }
    } @catch (NSException *exception) {
        BBLog("config load exception: %{public}@", exception.reason ?: @"unknown");
    }
    return config;
}

+ (double)numberIn:(NSDictionary *)dict key:(NSString *)key fallback:(double)fallback {
    id value = dict[key];
    if (![value isKindOfClass:[NSNumber class]]) return fallback;
    return [(NSNumber *)value doubleValue];
}

@end

#include "BuffyBlobDND.inc"

#pragma mark - Tweak entry point

%ctor {
    @autoreleasepool {
        dispatch_async(dispatch_get_main_queue(), ^{
            BBLog("loaded");
            [[BuffyBlobController shared] start];
        });
    }
}
