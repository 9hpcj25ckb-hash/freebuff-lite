// BuffyAskHijackCore.h
// Pure C rules for the BuffyAsk app hijack feature. No UIKit, no Foundation:
// the SpringBoard tweak, the settings bundle and the Linux CI test all
// include this same header, so the decisions are tested off-device.

#ifndef BUFFYASK_HIJACK_CORE_H
#define BUFFYASK_HIJACK_CORE_H

#include <stddef.h>
#include <string.h>

// Level of the full-screen hijack window. UIWindowLevelAlert is 2000.0 on iOS;
// one point above it puts the menu above the iPad dock, the status bar and
// alert windows, so the dock can never sit over the menu or take its touches.
// The C test checks this value is above alert level.
#define BAHIJACK_WINDOW_LEVEL 2001.0

// Bundles that can never be hijacked. SpringBoard is the tweak host itself.
// Settings stays reachable so the feature can always be switched off.
static inline int BAHijackIsProtectedBundle(const char *bundleID) {
    if (bundleID == NULL || bundleID[0] == '\0') return 1;
    if (strcmp(bundleID, "com.apple.springboard") == 0) return 1;
    if (strcmp(bundleID, "com.apple.Preferences") == 0) return 1;
    return 0;
}

// 1 when bundleID is in the enabled list (exact, case-sensitive match).
static inline int BAHijackListContains(const char *const *enabledIDs, size_t count, const char *bundleID) {
    size_t i;
    if (enabledIDs == NULL || bundleID == NULL || bundleID[0] == '\0') return 0;
    for (i = 0; i < count; i++) {
        if (enabledIDs[i] != NULL && strcmp(enabledIDs[i], bundleID) == 0) return 1;
    }
    return 0;
}

// 1 when a launch of bundleID must be stopped and replaced by the BuffyAsk menu:
// master switch on, valid non-protected bundle, bundle is in the enabled list.
static inline int BAHijackShouldIntercept(const char *bundleID, int masterEnabled,
                                          const char *const *enabledIDs, size_t count) {
    if (!masterEnabled) return 0;
    if (BAHijackIsProtectedBundle(bundleID)) return 0;
    return BAHijackListContains(enabledIDs, count, bundleID);
}

// 1 when an app picker entry should be shown for an installed bundle proxy:
// - bundle id must be non-empty
// - apps tagged "hidden" (helpers, services) are skipped
// - SpringBoard (no icon, not an app) and the BuffyAsk bundle are skipped
// - applicationType, when present, must be "User" (App Store apps) or "System"
static inline int BAHijackShouldListApp(const char *bundleID, const char *applicationType, int hasHiddenTag) {
    if (bundleID == NULL || bundleID[0] == '\0') return 0;
    if (hasHiddenTag) return 0;
    if (strcmp(bundleID, "com.apple.springboard") == 0) return 0;
    if (strcmp(bundleID, "com.nirab.buffyasktweak.prefs") == 0) return 0;
    if (applicationType != NULL && applicationType[0] != '\0') {
        if (strcmp(applicationType, "User") != 0 && strcmp(applicationType, "System") != 0) return 0;
    }
    return 1;
}

#endif
