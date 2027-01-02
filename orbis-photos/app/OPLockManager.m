// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - Hidden album lock: Keychain-backed secret, attempt limits and
// the once-per-session unlock grace period.
//
// Storage: a generic-password Keychain item (service com.nirab.orbisphotos.lock,
// account "hidden-secret") holds a plist with a random 16-byte salt and the
// SHA-256 of salt + secret. A second item ("hidden-recovery") holds the salted
// SHA-256 of a one-time recovery code shown when the lock is created. Neither
// the secret nor the recovery code is ever written to a plist or NSUserDefaults.

#import "OPLockManager.h"
#import "OPPrefs.h"
#import "OPCore.h"
#import <Security/Security.h>
#import <CommonCrypto/CommonDigest.h>
#import <Security/SecRandom.h>

static NSString * const kOPKeychainService = @"com.nirab.orbisphotos.lock";
static NSString * const kOPSecretAccount = @"hidden-secret";
static NSString * const kOPRecoveryAccount = @"hidden-recovery";

static NSError *OPLockError(NSInteger code, NSString *message) {
    return [NSError errorWithDomain:@"com.nirab.orbisphotos.lock" code:code
                           userInfo:@{NSLocalizedDescriptionKey: message}];
}

static NSDictionary *OPKeychainBaseQuery(NSString *account) {
    return @{
        (__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrService: kOPKeychainService,
        (__bridge id)kSecAttrAccount: account,
    };
}

static NSData *OPKeychainCopyData(NSString *account) {
    NSMutableDictionary *query = [OPKeychainBaseQuery(account) mutableCopy];
    query[(__bridge id)kSecReturnData] = @YES;
    query[(__bridge id)kSecMatchLimit] = (__bridge id)kSecMatchLimitOne;
    CFTypeRef result = NULL;
    OSStatus status = SecItemCopyMatching((__bridge CFDictionaryRef)query, &result);
    if (status != errSecSuccess || result == NULL) return nil;
    return CFBridgingRelease(result);
}

static BOOL OPKeychainSaveData(NSString *account, NSData *data, NSError **outError) {
    OSStatus status = SecItemDelete((__bridge CFDictionaryRef)OPKeychainBaseQuery(account));
    if (status != errSecSuccess && status != errSecItemNotFound) {
        // Continue: adding replaces a stale item on most systems.
    }
    NSMutableDictionary *add = [OPKeychainBaseQuery(account) mutableCopy];
    add[(__bridge id)kSecValueData] = data;
    add[(__bridge id)kSecAttrAccessible] = (__bridge id)kSecAttrAccessibleWhenUnlockedThisDeviceOnly;
    add[(__bridge id)kSecAttrDescription] = @"Orbis Photos Hidden album lock";
    status = SecItemAdd((__bridge CFDictionaryRef)add, NULL);
    if (status != errSecSuccess) {
        if (outError) {
            *outError = OPLockError(status, [NSString stringWithFormat:
                @"The Keychain could not save the lock (error %ld). The lock was not changed.", (long)status]);
        }
        return NO;
    }
    return YES;
}

static BOOL OPKeychainDeleteData(NSString *account) {
    OSStatus status = SecItemDelete((__bridge CFDictionaryRef)OPKeychainBaseQuery(account));
    return (status == errSecSuccess || status == errSecItemNotFound);
}

static NSData *OPRandomBytes(NSUInteger length) {
    NSMutableData *data = [NSMutableData dataWithLength:length];
    if (data.length == 0) return data;
    if (SecRandomCopyBytes(kSecRandomDefault, length, data.mutableBytes) != errSecSuccess) {
        // Very unlikely; fall back to arc4random_buf.
        arc4random_buf(data.mutableBytes, length);
    }
    return data;
}

static NSData *OPHashSecret(NSData *salt, NSString *secret) {
    NSMutableData *buffer = [salt mutableCopy];
    NSData *secretData = [secret dataUsingEncoding:NSUTF8StringEncoding] ?: [NSData data];
    [buffer appendData:secretData];
    unsigned char digest[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(buffer.bytes, (CC_LONG)buffer.length, digest);
    return [NSData dataWithBytes:digest length:sizeof(digest)];
}

static NSString *OPRecoveryAlphabet(void) {
    return @"ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
}

static NSString *OPGenerateRecoveryCode(void) {
    NSString *alphabet = OPRecoveryAlphabet();
    NSData *random = OPRandomBytes(8);
    const unsigned char *bytes = random.bytes;
    NSMutableString *code = [NSMutableString stringWithCapacity:9];
    for (NSUInteger i = 0; i < 8; i++) {
        if (i == 4) [code appendString:@"-"];
        NSUInteger index = (NSUInteger)bytes[i] % alphabet.length;
        unichar character = [alphabet characterAtIndex:index];
        [code appendFormat:@"%C", character];
    }
    return code;
}

static NSString *OPNormalizeRecoveryCode(NSString *code) {
    NSString *upper = [(code ?: @"") uppercaseString];
    NSCharacterSet *keep = [NSCharacterSet alphanumericCharacterSet];
    NSMutableString *clean = [NSMutableString stringWithCapacity:upper.length];
    for (NSUInteger i = 0; i < upper.length; i++) {
        unichar c = [upper characterAtIndex:i];
        if ([keep characterIsMember:c]) [clean appendFormat:@"%C", c];
    }
    return clean;
}

static NSDictionary *OPStoredRecord(NSString *account) {
    NSData *data = OPKeychainCopyData(account);
    if (data.length == 0) return nil;
    id object = [NSPropertyListSerialization propertyListWithData:data options:0 format:NULL error:NULL];
    return [object isKindOfClass:[NSDictionary class]] ? (NSDictionary *)object : nil;
}

static BOOL OPCheckRecord(NSString *account, NSString *secret) {
    NSDictionary *record = OPStoredRecord(account);
    NSData *salt = [record[@"salt"] isKindOfClass:[NSData class]] ? record[@"salt"] : nil;
    NSData *storedHash = [record[@"hash"] isKindOfClass:[NSData class]] ? record[@"hash"] : nil;
    if (salt.length == 0 || storedHash.length != CC_SHA256_DIGEST_LENGTH) return NO;
    NSData *candidate = OPHashSecret(salt, secret ?: @"");
    if (candidate.length != storedHash.length) return NO;
    return OPConstantTimeEqual(candidate.bytes, storedHash.bytes, storedHash.length) ? YES : NO;
}

static BOOL OPSaveRecord(NSString *account, NSString *secret, NSError **outError) {
    NSData *salt = OPRandomBytes(16);
    NSData *hash = OPHashSecret(salt, secret);
    NSDictionary *record = @{ @"v": @1, @"salt": salt, @"hash": hash };
    NSData *plist = [NSPropertyListSerialization dataWithPropertyList:record
                                                               format:NSPropertyListBinaryFormat_v1_0
                                                              options:0
                                                                error:NULL];
    if (plist.length == 0) {
        if (outError) *outError = OPLockError(2, @"Could not prepare the lock data.");
        return NO;
    }
    return OPKeychainSaveData(account, plist, outError);
}

@implementation OPLockManager {
    BOOL _sessionUnlocked;
    NSTimeInterval _backgroundedAt;
}

+ (instancetype)shared {
    static OPLockManager *manager;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ manager = [OPLockManager new]; });
    return manager;
}

- (BOOL)hasSecret {
    return OPStoredRecord(kOPSecretAccount) != nil;
}

- (BOOL)hasRecoveryCode {
    return OPStoredRecord(kOPRecoveryAccount) != nil;
}

- (BOOL)isLockActive {
    return [OPPrefs lockEnabled] && [self hasSecret];
}

- (BOOL)setSecret:(NSString *)secret
             mode:(OPLockMode)mode
            error:(NSError **)outError
     recoveryCode:(NSString **)outRecoveryCode {
    if (mode != OPLockModePasscode && mode != OPLockModePattern) {
        if (outError) *outError = OPLockError(3, @"Choose passcode or pattern first.");
        return NO;
    }
    NSString *value = secret ?: @"";
    if (mode == OPLockModePattern) {
        if (!OPLockIsPatternValid(value.UTF8String)) {
            if (outError) *outError = OPLockError(4, @"Connect at least 4 dots.");
            return NO;
        }
        [OPPrefs setLockPatternGrid:(value.length > 1 && [value characterAtIndex:1] == '4') ? 4 : 3];
    } else {
        BOOL alnum = [OPPrefs lockPassAlnum];
        if (!OPLockIsPasscodeValid(value.UTF8String, value.length, alnum ? 1 : 0)) {
            if (outError) {
                *outError = OPLockError(5, alnum ? @"Use at least 4 letters or numbers."
                                                  : @"Use 4 to 8 digits.");
            }
            return NO;
        }
        if (!alnum) [OPPrefs setLockPassLength:(NSInteger)value.length];
    }

    if (!OPSaveRecord(kOPSecretAccount, value, outError)) return NO;

    NSString *recovery = OPGenerateRecoveryCode();
    NSError *recoveryError = nil;
    if (!OPSaveRecord(kOPRecoveryAccount, OPNormalizeRecoveryCode(recovery), &recoveryError)) {
        // Do not leave a lock without its recovery code half-configured.
        OPKeychainDeleteData(kOPRecoveryAccount);
        OPKeychainDeleteData(kOPSecretAccount);
        if (outError) *outError = recoveryError;
        return NO;
    }
    [OPPrefs setLockMode:(NSInteger)mode];
    [OPPrefs setLockEnabled:YES];
    [OPPrefs setLockFailCount:0];
    [OPPrefs setLockBlockedUntil:0.0];
    _sessionUnlocked = YES;
    _backgroundedAt = 0.0;
    if (outRecoveryCode) *outRecoveryCode = recovery;
    return YES;
}

- (void)op_recordFailure {
    NSInteger fails = [OPPrefs lockFailCount] + 1;
    [OPPrefs setLockFailCount:fails];
    int delay = OPLockDelayAfterFailure((int)fails);
    if (delay > 0) {
        [OPPrefs setLockBlockedUntil:[[NSDate date] timeIntervalSince1970] + (double)delay];
    }
}

- (BOOL)verifySecret:(NSString *)secret {
    if ([self blockedRemainingSeconds] > 0.0) return NO;
    BOOL ok = OPCheckRecord(kOPSecretAccount, secret ?: @"");
    if (ok) {
        [OPPrefs setLockFailCount:0];
        [OPPrefs setLockBlockedUntil:0.0];
        return YES;
    }
    [self op_recordFailure];
    return NO;
}

- (BOOL)verifyRecoveryCode:(NSString *)code {
    if ([self blockedRemainingSeconds] > 0.0) return NO;
    NSString *normalized = OPNormalizeRecoveryCode(code);
    BOOL ok = normalized.length > 0 && OPCheckRecord(kOPRecoveryAccount, normalized);
    if (ok) {
        [OPPrefs setLockFailCount:0];
        [OPPrefs setLockBlockedUntil:0.0];
        return YES;
    }
    [self op_recordFailure];
    return NO;
}

- (BOOL)clearLockWithError:(NSError **)outError {
    BOOL first = OPKeychainDeleteData(kOPSecretAccount);
    BOOL second = OPKeychainDeleteData(kOPRecoveryAccount);
    if (!first || !second) {
        if (outError) *outError = OPLockError(6, @"The Keychain item could not be removed.");
        return NO;
    }
    [OPPrefs setLockEnabled:NO];
    [OPPrefs setLockFailCount:0];
    [OPPrefs setLockBlockedUntil:0.0];
    _sessionUnlocked = YES;
    _backgroundedAt = 0.0;
    return YES;
}

#pragma mark - Session and grace period

- (BOOL)requiresUnlock {
    if (![self isLockActive]) return NO;
    if (_sessionUnlocked && _backgroundedAt <= 0.0) return NO;
    return YES;
}

- (void)noteUnlocked {
    _sessionUnlocked = YES;
    _backgroundedAt = 0.0;
}

- (void)noteAppDidEnterBackground {
    _backgroundedAt = [[NSDate date] timeIntervalSince1970];
}

- (void)noteAppDidBecomeActive {
    if (_backgroundedAt <= 0.0) return;
    NSTimeInterval away = [[NSDate date] timeIntervalSince1970] - _backgroundedAt;
    _backgroundedAt = 0.0;
    if (away > (NSTimeInterval)[OPPrefs lockGraceSeconds]) {
        _sessionUnlocked = NO;
    }
}

- (NSTimeInterval)blockedRemainingSeconds {
    double until = [OPPrefs lockBlockedUntil];
    if (until <= 0.0) return 0.0;
    NSTimeInterval remaining = until - [[NSDate date] timeIntervalSince1970];
    return remaining > 0.0 ? remaining : 0.0;
}

@end
