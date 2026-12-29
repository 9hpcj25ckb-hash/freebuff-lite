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

// ---- Windowed hijack menu (v2.4, MacStatusBar&Dock) -------------------------

// MacStatusBar&Dock's windowing engines. Its preference windowEngine in the
// suite com.besiktasliseba.macstatusbar holds one of these while apps open in
// movable windows; "off" or an unset key means the normal full-screen SpringBoard.
static inline int BAHijackWindowingEngineAvailable(const char *engine) {
    if (engine == NULL) return 0;
    if (strcmp(engine, "aerial") == 0) return 1;
    if (strcmp(engine, "milkyway") == 0) return 1;
    if (strcmp(engine, "zetsu") == 0) return 1;
    if (strcmp(engine, "stagemanager") == 0) return 1;
    return 0;
}

// 1 when the hijack menu must use the windowed form: MacStatusBar&Dock's
// window engine is on (engineAvailable) AND its core answers the Window API V1
// home-environment call (1 Home Screen, 2 App Switcher, 3 an app; -1 not main
// thread/unknown and -2 locked mean it did not answer).
static inline int BAHijackWindowingAvailable(int engineAvailable, int homeEnvironment) {
    if (!engineAvailable) return 0;
    return (homeEnvironment >= 1 && homeEnvironment <= 3) ? 1 : 0;
}

// Default windowed menu: 65 % of the screen, centred, with a margin so it
// never touches the screen edges, and a Mac-style title bar of 44 points.
#define BAHIJACK_WINDOWED_RATIO 0.65
#define BAHIJACK_WINDOWED_MIN_WIDTH 320.0
#define BAHIJACK_WINDOWED_MIN_HEIGHT 360.0
#define BAHIJACK_WINDOWED_MARGIN 16.0
#define BAHIJACK_TITLEBAR_HEIGHT 44.0
#define BAHIJACK_WINDOWED_MIN_VISIBLE 80.0

static inline double BAHijackRound(double value) {
    return (double)(long long)(value + 0.5);
}

// Frame (scene points) of the windowed hijack menu for a screen of
// screenWidth x screenHeight points. Returns 1 on success, 0 when there is no
// usable screen size (then the caller keeps the full-screen menu).
static inline int BAHijackWindowedFrame(double screenWidth, double screenHeight,
                                        double *outX, double *outY, double *outWidth, double *outHeight) {
    double availW, availH, w, h;
    if (outX == NULL || outY == NULL || outWidth == NULL || outHeight == NULL) return 0;
    *outX = 0.0;
    *outY = 0.0;
    *outWidth = 0.0;
    *outHeight = 0.0;
    if (screenWidth <= 0.0 || screenHeight <= 0.0) return 0;
    availW = screenWidth - 2.0 * BAHIJACK_WINDOWED_MARGIN;
    availH = screenHeight - 2.0 * BAHIJACK_WINDOWED_MARGIN;
    if (availW < 160.0 || availH < BAHIJACK_TITLEBAR_HEIGHT + 16.0) return 0;
    w = BAHijackRound(screenWidth * BAHIJACK_WINDOWED_RATIO);
    h = BAHijackRound(screenHeight * BAHIJACK_WINDOWED_RATIO);
    if (w < BAHIJACK_WINDOWED_MIN_WIDTH) w = BAHIJACK_WINDOWED_MIN_WIDTH;
    if (h < BAHIJACK_WINDOWED_MIN_HEIGHT) h = BAHIJACK_WINDOWED_MIN_HEIGHT;
    if (w > availW) w = availW;
    if (h > availH) h = availH;
    *outWidth = w;
    *outHeight = h;
    *outX = BAHijackRound((screenWidth - w) / 2.0);
    *outY = BAHijackRound((screenHeight - h) / 2.0);
    return 1;
}

// Keeps a dragged window's title bar on screen: 80 points of the title bar
// stay visible at the left and right, and the title bar stays at or below the
// top edge and at or above the bottom edge.
static inline void BAHijackClampWindowOrigin(double x, double y, double width, double height,
                                             double screenWidth, double screenHeight,
                                             double *outX, double *outY) {
    double visible = width < BAHIJACK_WINDOWED_MIN_VISIBLE ? width : BAHIJACK_WINDOWED_MIN_VISIBLE;
    (void)height;
    if (x < -width + visible) x = -width + visible;
    if (x > screenWidth - visible) x = screenWidth - visible;
    if (screenWidth - visible < -width + visible) x = -width + visible;
    if (y < 0.0) y = 0.0;
    if (y > screenHeight - BAHIJACK_TITLEBAR_HEIGHT) y = screenHeight - BAHIJACK_TITLEBAR_HEIGHT;
    if (screenHeight - BAHIJACK_TITLEBAR_HEIGHT < 0.0) y = 0.0;
    if (outX != NULL) *outX = x;
    if (outY != NULL) *outY = y;
}

#endif
