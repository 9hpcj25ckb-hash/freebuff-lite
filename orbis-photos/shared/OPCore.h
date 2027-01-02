// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - pure C rules shared by the app, the settings bundle, the
// SpringBoard tweak and the Linux/macOS unit test. No Foundation, no UIKit.

#ifndef ORBIS_PHOTOS_OPCORE_H
#define ORBIS_PHOTOS_OPCORE_H

#include <stddef.h>
#include <string.h>

#define OP_SUITE_NAME "com.nirab.orbisphotos"
#define OP_BUNDLE_ID "com.nirab.orbisphotos"
#define OP_PHOTOS_BUNDLE_ID "com.apple.mobileslideshow"

// BuffyAsk (v2.4) preference keys, as used by BuffyAskTweak: suite
// com.nirab.buffyasktweak, master switch hijackEnabled, list hijackedBundleIDs.
#define OP_BUFFYASK_SUITE "com.nirab.buffyasktweak"
#define OP_BUFFYASK_KEY_HIJACK_ENABLED "hijackEnabled"
#define OP_BUFFYASK_KEY_HIJACKED_APPS "hijackedBundleIDs"

// SpringBoard, Settings and Orbis Photos itself are never redirected.
static inline int OPIsProtectedBundle(const char *bundleID) {
    if (bundleID == NULL || bundleID[0] == '\0') return 1;
    if (strcmp(bundleID, "com.apple.springboard") == 0) return 1;
    if (strcmp(bundleID, "com.apple.Preferences") == 0) return 1;
    if (strcmp(bundleID, OP_BUNDLE_ID) == 0) return 1;
    return 0;
}

static inline int OPStringListContains(const char *const *items, size_t count, const char *value) {
    size_t i;
    if (items == NULL || value == NULL || value[0] == '\0') return 0;
    for (i = 0; i < count; i++) {
        if (items[i] != NULL && strcmp(items[i], value) == 0) return 1;
    }
    return 0;
}

// 1 when a launch of bundleID must be cancelled and replaced by Orbis Photos.
// - only com.apple.mobileslideshow is ever redirected;
// - the user's toggle must be on and Orbis Photos must be installed;
// - if BuffyAsk is hijacking Photos (master switch on and Photos in its
//   hijackedBundleIDs list), leave the launch to BuffyAsk.
static inline int OPPhotoOverrideShouldRedirect(const char *bundleID,
                                                int orbisOverrideEnabled,
                                                int orbisInstalled,
                                                int buffyHijackEnabled,
                                                int buffyHijacksPhotos) {
    if (bundleID == NULL) return 0;
    if (strcmp(bundleID, OP_PHOTOS_BUNDLE_ID) != 0) return 0;
    if (OPIsProtectedBundle(bundleID)) return 0;
    if (!orbisOverrideEnabled) return 0;
    if (!orbisInstalled) return 0;
    if (buffyHijackEnabled && buffyHijacksPhotos) return 0;
    return 1;
}

// Grid columns: a custom value 2..10 wins; 0/auto gives the native Photos
// layout: 4 columns in portrait, 6 columns in landscape. The width of the
// photo area does not change the column count, so hiding the sidebar keeps
// the same 4/6 layout and the cells fill the full width.
#define OP_GRID_COLUMNS_AUTO 0
#define OP_GRID_COLUMNS_MIN 2
#define OP_GRID_COLUMNS_MAX 10

static inline int OPColumnsForRequest(int requested, double viewWidth, double viewHeight) {
    if (requested >= OP_GRID_COLUMNS_MIN && requested <= OP_GRID_COLUMNS_MAX) return requested;
    return (viewWidth > viewHeight) ? 6 : 4;
}

// Hidden album lock policy. The first four wrong attempts shake without a
// wait; the fifth and later wrong attempts lock input: 30 s, 60 s, 90 s, ...
// capped at 300 s. A correct secret resets the count.
#define OP_LOCK_FREE_ATTEMPTS 4
#define OP_LOCK_DELAY_STEP_SECONDS 30
#define OP_LOCK_MAX_DELAY_SECONDS 300
#define OP_LOCK_PATTERN_MIN_POINTS 4
#define OP_LOCK_GRACE_DEFAULT 60

static inline int OPLockDelayAfterFailure(int failedAttempts) {
    int steps;
    int delay;
    if (failedAttempts <= OP_LOCK_FREE_ATTEMPTS) return 0;
    steps = failedAttempts - OP_LOCK_FREE_ATTEMPTS;
    if (steps > 100) steps = 100;
    delay = OP_LOCK_DELAY_STEP_SECONDS * steps;
    if (delay > OP_LOCK_MAX_DELAY_SECONDS) delay = OP_LOCK_MAX_DELAY_SECONDS;
    return delay;
}

// Passcode rules: 4..8 digits for a numeric passcode, or 4..32 printable
// non-space ASCII characters for a letters-and-numbers passcode.
static inline int OPLockIsPasscodeValid(const char *text, size_t length, int alphanumeric) {
    size_t i;
    if (text == NULL) return 0;
    if (length < 4) return 0;
    if (alphanumeric) {
        if (length > 32) return 0;
    } else {
        if (length > 8) return 0;
    }
    for (i = 0; i < length; i++) {
        unsigned char c = (unsigned char)text[i];
        if (alphanumeric) {
            if (c < 33 || c > 126) return 0;
        } else {
            if (c < '0' || c > '9') return 0;
        }
    }
    return 1;
}

// Pattern rule: at least 4 distinct dots. pattern is a NUL-terminated string
// of dot indices such as "p3:0,1,2,5" (3x3) or "p4:0,1,5,10" (4x4).
static inline int OPLockIsPatternValid(const char *pattern) {
    size_t i = 3, commas = 0, dots = 0;
    int grid;
    if (pattern == NULL) return 0;
    if (pattern[0] != 'p') return 0;
    if (pattern[1] != '3' && pattern[1] != '4') return 0;
    if (pattern[2] != ':') return 0;
    grid = pattern[1] - '0';
    if (pattern[i] == '\0') return 0;
    while (pattern[i] != '\0') {
        int value = 0;
        int digits = 0;
        while (pattern[i] >= '0' && pattern[i] <= '9') {
            value = value * 10 + (pattern[i] - '0');
            digits++;
            i++;
        }
        if (digits == 0 || value < 0 || value >= grid * grid) return 0;
        dots++;
        if (pattern[i] == ',') {
            commas++;
            i++;
            if (pattern[i] == '\0') return 0;
        } else if (pattern[i] != '\0') {
            return 0;
        }
    }
    if (commas + 1 != dots) return 0;
    return dots >= OP_LOCK_PATTERN_MIN_POINTS ? 1 : 0;
}

// Constant-time byte comparison for password/hash checks.
static inline int OPConstantTimeEqual(const unsigned char *a, const unsigned char *b, size_t length) {
    unsigned char diff = 0;
    size_t i;
    if (a == NULL || b == NULL) return 0;
    for (i = 0; i < length; i++) diff |= (unsigned char)(a[i] ^ b[i]);
    return diff == 0 ? 1 : 0;
}

// Share size limit stored in preferences: 0 = original, otherwise a pixel
// limit clamped to 512..8192. Default is 2048 px.
#define OP_SHARE_DEFAULT_MAX_DIMENSION 2048

static inline int OPShareMaxDimension(int storedValue) {
    if (storedValue == 0) return 0;
    if (storedValue < 512) return 512;
    if (storedValue > 8192) return 8192;
    return storedValue;
}

// Thumbnail quality: 0 fast (Opportunistic + Fast, v1.1 default),
// 1 balanced (Opportunistic + Exact), 2 sharp (HighQualityFormat + Exact).
static inline int OPThumbQualityClamped(int value) {
    if (value < 0) return 0;
    if (value > 2) return 2;
    return value;
}

// Thumbnail cache budget in megabytes, clamped to 16..128 (default 48).
static inline int OPCacheMBClamped(int value) {
    if (value < 16) return 16;
    if (value > 128) return 128;
    return value;
}

#endif
