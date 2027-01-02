// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - shared preferences (NSUserDefaults suite com.nirab.orbisphotos).
// Read and written by the app, the Settings app bundle and the SpringBoard tweak.

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

// Posted inside one process after OPPrefs writes a value (not across processes).
extern NSString * const OPPreferencesDidChangeNotification;

extern NSString * const OPKeySidebarHidden;        // BOOL, default NO
extern NSString * const OPKeyGridColumns;          // NSInteger 0 auto / 2..10
extern NSString * const OPKeyPhotoOverrideEnabled; // BOOL, default NO
extern NSString * const OPKeyLockEnabled;          // BOOL, default NO
extern NSString * const OPKeyLockMode;             // NSInteger 1 passcode / 2 pattern
extern NSString * const OPKeyLockPatternGrid;      // NSInteger 3 or 4
extern NSString * const OPKeyLockPassAlnum;        // BOOL
extern NSString * const OPKeyLockPassLength;       // NSInteger 4..8 (numeric)
extern NSString * const OPKeyLockGraceSeconds;     // legacy (unused): timed re-lock was removed
extern NSString * const OPKeyLockFailCount;        // NSInteger
extern NSString * const OPKeyLockBlockedUntil;     // double (timeIntervalSince1970)
extern NSString * const OPKeyThumbQuality;         // NSInteger 0 fast / 1 balanced / 2 sharp
extern NSString * const OPKeyCacheMB;              // NSInteger 16..128
extern NSString * const OPKeyShareMaxDimension;    // NSInteger 0 original / 1024 / 2048 / 4096

@interface OPPrefs : NSObject

// The shared-suite NSUserDefaults (one instance per process). Values written
// by another process are picked up after reloadFromDisk.
+ (NSUserDefaults *)freshDefaults;
+ (void)reloadFromDisk;
+ (BOOL)boolForKey:(NSString *)key defaultValue:(BOOL)defaultValue;
+ (NSInteger)integerForKey:(NSString *)key defaultValue:(NSInteger)defaultValue;
+ (double)doubleForKey:(NSString *)key defaultValue:(double)defaultValue;
+ (void)setBool:(BOOL)value forKey:(NSString *)key;
+ (void)setInteger:(NSInteger)value forKey:(NSString *)key;
+ (void)setDouble:(double)value forKey:(NSString *)key;
+ (void)removeObjectForKey:(NSString *)key;
+ (void)postDidChange;

// Typed convenience accessors.
+ (BOOL)sidebarHidden;
+ (void)setSidebarHidden:(BOOL)hidden;
+ (NSInteger)gridColumns;
+ (void)setGridColumns:(NSInteger)columns;
+ (BOOL)photoOverrideEnabled;
+ (void)setPhotoOverrideEnabled:(BOOL)enabled;
+ (BOOL)lockEnabled;
+ (void)setLockEnabled:(BOOL)enabled;
+ (NSInteger)lockMode;
+ (void)setLockMode:(NSInteger)mode;
+ (NSInteger)lockPatternGrid;
+ (void)setLockPatternGrid:(NSInteger)grid;
+ (BOOL)lockPassAlnum;
+ (void)setLockPassAlnum:(BOOL)alnum;
+ (NSInteger)lockPassLength;
+ (void)setLockPassLength:(NSInteger)length;
+ (NSInteger)lockGraceSeconds;
+ (void)setLockGraceSeconds:(NSInteger)seconds;
+ (NSInteger)lockFailCount;
+ (void)setLockFailCount:(NSInteger)count;
+ (double)lockBlockedUntil;
+ (void)setLockBlockedUntil:(double)timestamp;
+ (NSInteger)thumbQuality;
+ (void)setThumbQuality:(NSInteger)quality;
+ (NSInteger)cacheMB;
+ (void)setCacheMB:(NSInteger)megabytes;
+ (NSInteger)shareMaxDimension;
+ (void)setShareMaxDimension:(NSInteger)pixels;

@end

NS_ASSUME_NONNULL_END
