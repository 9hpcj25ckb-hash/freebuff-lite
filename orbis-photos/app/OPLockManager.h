// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - Hidden album lock: Keychain-backed secret, attempt limits and
// the session unlock state (no timed re-lock).

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, OPLockMode) {
    OPLockModePasscode = 1,
    OPLockModePattern = 2,
};

@interface OPLockManager : NSObject

+ (instancetype)shared;

// YES when a secret (passcode hash or pattern hash) is stored in the Keychain.
- (BOOL)hasSecret;
// YES when the lock switch is on in Settings and a secret exists.
- (BOOL)isLockActive;

// Validates and stores a new secret hash in the Keychain (never plain text, never
// in a plist). Generates a new one-time recovery code and returns its hash
// stored in the Keychain too. The recovery code itself is returned once.
- (BOOL)setSecret:(NSString *)secret
             mode:(OPLockMode)mode
            error:(NSError * _Nullable * _Nullable)outError
     recoveryCode:(NSString * _Nullable * _Nullable)outRecoveryCode;

// Verifies a passcode or pattern string ("p3:0,1,2,5"). Counts wrong attempts
// and stores the block-until time used by OPLockDelayAfterFailure().
- (BOOL)verifySecret:(NSString *)secret;
// Verifies the one-time recovery code. A correct code resets the failure count.
- (BOOL)verifyRecoveryCode:(NSString *)code;
- (BOOL)hasRecoveryCode;

// Removes the Keychain items and turns the lock switch off.
- (BOOL)clearLockWithError:(NSError * _Nullable * _Nullable)outError;

// Session state. An unlock lasts until Orbis Photos closes. The app asks once
// when you leave Hidden and come back in the same session (lock again now or
// keep it unlocked); lockNow ends the unlock early.
- (BOOL)requiresUnlock;
- (void)noteUnlocked;
- (void)lockNow;
- (NSTimeInterval)blockedRemainingSeconds;

@end

NS_ASSUME_NONNULL_END
