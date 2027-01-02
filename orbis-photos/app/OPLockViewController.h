// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - native true-black lock screen: passcode keypad, letters and
// numbers passcode, or 3x3/4x4 pattern. Used to unlock Hidden, to verify the
// current secret before change/remove, and to set a new secret.

#import <UIKit/UIKit.h>
#import "OPLockManager.h"

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, OPLockPurpose) {
    OPLockPurposeUnlock = 0,
    OPLockPurposeVerify,
    OPLockPurposeSet,
};

// success: unlocked / verified / new secret saved.
// recoveryCode: non-nil only after a new secret was saved (show it once).
// lockCleared: YES when the recovery flow removed the lock.
typedef void (^OPLockCompletion)(BOOL success, NSString * _Nullable recoveryCode, BOOL lockCleared);

@interface OPLockViewController : UIViewController

- (instancetype)initWithPurpose:(OPLockPurpose)purpose mode:(OPLockMode)mode;

@property (nonatomic, copy, nullable) OPLockCompletion completion;

@end

NS_ASSUME_NONNULL_END
