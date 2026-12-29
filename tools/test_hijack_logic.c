/* Tests for the BuffyAsk app hijack rules (BuffyAskTweak/shared/BuffyAskHijackCore.h).
 * Runs on Linux in CI with cc; no UIKit, no device needed.
 * Exit code 0 means all checks passed. */

#include <stdio.h>
#include <string.h>
#include "BuffyAskHijackCore.h"

static int failures = 0;
static int checks = 0;

static void check(int condition, const char *label) {
    checks++;
    if (condition) {
        printf("ok   %s\n", label);
    } else {
        printf("FAIL %s\n", label);
        failures++;
    }
}

int main(void) {
    const char *two_apps[] = { "com.example.notes", "com.example.game" };
    const char *with_empty[] = { "", "com.example.notes" };
    const char *with_null[] = { NULL, "com.example.notes" };
    const char *protected_list[] = { "com.apple.springboard", "com.apple.Preferences", "com.example.notes" };
    enum { BIG = 80 };
    static const char *big[BIG];
    char storage[BIG][32];
    int i;

    /* Hijack window level: above UIWindowLevelAlert (2000.0), the status bar
     * (1000.0) and the old normal+1 window that the dock covered in v2.2. */
    check(BAHIJACK_WINDOW_LEVEL > 2000.0, "hijack window level is above UIWindowLevelAlert (2000)");
    check(BAHIJACK_WINDOW_LEVEL > 1000.0, "hijack window level is above UIWindowLevelStatusBar (1000)");
    check(BAHIJACK_WINDOW_LEVEL > 1.0, "hijack window level is above the old normal+1 window (below the dock)");

    /* Protected bundles. */
    check(BAHijackIsProtectedBundle("com.apple.springboard") == 1, "SpringBoard is protected");
    check(BAHijackIsProtectedBundle("com.apple.Preferences") == 1, "Settings is protected");
    check(BAHijackIsProtectedBundle("com.example.notes") == 0, "a normal app is not protected");
    check(BAHijackIsProtectedBundle("") == 1, "empty bundle id is treated as protected");
    check(BAHijackIsProtectedBundle(NULL) == 1, "NULL bundle id is treated as protected");

    /* List matching. */
    check(BAHijackListContains(two_apps, 2, "com.example.notes") == 1, "list contains first app");
    check(BAHijackListContains(two_apps, 2, "com.example.game") == 1, "list contains second app");
    check(BAHijackListContains(two_apps, 2, "com.example.other") == 0, "list does not contain an unlisted app");
    check(BAHijackListContains(two_apps, 2, "COM.EXAMPLE.NOTES") == 0, "bundle id matching is case-sensitive");
    check(BAHijackListContains(two_apps, 0, "com.example.notes") == 0, "empty list contains nothing");
    check(BAHijackListContains(NULL, 2, "com.example.notes") == 0, "NULL list contains nothing");
    check(BAHijackListContains(with_empty, 2, "") == 0, "empty bundle id is never matched");
    check(BAHijackListContains(with_null, 2, "com.example.notes") == 1, "NULL entries in the list are skipped");
    check(BAHijackListContains(two_apps, 2, NULL) == 0, "NULL bundle id is never matched");

    /* Intercept decision. */
    check(BAHijackShouldIntercept("com.example.notes", 0, two_apps, 2) == 0, "master switch off blocks nothing");
    check(BAHijackShouldIntercept("com.example.notes", 1, two_apps, 2) == 1, "master on + listed app is intercepted");
    check(BAHijackShouldIntercept("com.example.game", 1, two_apps, 2) == 1, "master on + second listed app is intercepted");
    check(BAHijackShouldIntercept("com.example.mail", 1, two_apps, 2) == 0, "master on + unlisted app opens normally");
    check(BAHijackShouldIntercept("com.example.notes", 1, NULL, 0) == 0, "master on + no chosen apps blocks nothing");
    check(BAHijackShouldIntercept("com.example.notes", 0, NULL, 0) == 0, "master off + no chosen apps blocks nothing");
    check(BAHijackShouldIntercept(NULL, 1, two_apps, 2) == 0, "NULL bundle id opens normally");
    check(BAHijackShouldIntercept("", 1, two_apps, 2) == 0, "empty bundle id opens normally");
    check(BAHijackShouldIntercept("com.apple.springboard", 1, protected_list, 3) == 0, "SpringBoard is never intercepted even if listed");
    check(BAHijackShouldIntercept("com.apple.Preferences", 1, protected_list, 3) == 0, "Settings is never intercepted even if listed");
    check(BAHijackShouldIntercept("com.example.notes", 1, protected_list, 3) == 1, "normal app in the same list is still intercepted");
    check(BAHijackShouldIntercept("com.apple.springboard", 0, protected_list, 3) == 0, "SpringBoard stays unblocked with master off");

    /* Large list (more than 64 chosen apps). */
    for (i = 0; i < BIG; i++) {
        snprintf(storage[i], sizeof(storage[i]), "com.example.app%02d", i);
        big[i] = storage[i];
    }
    check(BAHijackShouldIntercept("com.example.app00", 1, big, BIG) == 1, "first app in an 80-app list is intercepted");
    check(BAHijackShouldIntercept("com.example.app79", 1, big, BIG) == 1, "last app in an 80-app list is intercepted");
    check(BAHijackShouldIntercept("com.example.app80", 1, big, BIG) == 0, "app not in an 80-app list opens normally");
    check(BAHijackShouldIntercept("com.example.app00", 0, big, BIG) == 0, "80-app list with master off blocks nothing");

    /* App picker filter. */
    check(BAHijackShouldListApp("com.example.notes", "User", 0) == 1, "App Store app (User) is listed");
    check(BAHijackShouldListApp("com.apple.mobilesafari", "System", 0) == 1, "system app (System) is listed");
    check(BAHijackShouldListApp("com.example.notes", NULL, 0) == 1, "app with no applicationType is listed");
    check(BAHijackShouldListApp("com.example.notes", "", 0) == 1, "app with empty applicationType is listed");
    check(BAHijackShouldListApp("com.example.notes", "User", 1) == 0, "hidden-tagged app is skipped");
    check(BAHijackShouldListApp("com.example.notes", "Internal", 0) == 0, "non-app bundle type (Internal) is skipped");
    check(BAHijackShouldListApp("com.example.notes", "Developer", 0) == 0, "non-app bundle type (Developer) is skipped");
    check(BAHijackShouldListApp("", "User", 0) == 0, "empty bundle id is skipped");
    check(BAHijackShouldListApp(NULL, "User", 0) == 0, "NULL bundle id is skipped");
    check(BAHijackShouldListApp("com.apple.springboard", "System", 0) == 0, "SpringBoard is not offered in the app list");
    check(BAHijackShouldListApp("com.nirab.buffyasktweak.prefs", "System", 0) == 0, "the BuffyAsk bundle is not offered in the app list");
    check(BAHijackShouldListApp("com.apple.Preferences", "System", 0) == 1, "Settings is listed so it can show as Protected");
    check(BAHijackIsProtectedBundle("com.apple.Preferences") == 1, "listed Settings stays protected");
    check(BAHijackShouldIntercept("com.apple.Preferences", 1, protected_list, 3) == 0, "listed Settings cannot be hijacked");

    /* Windowed hijack menu (v2.4): MacStatusBar&Dock window engines. */
    check(BAHijackWindowingEngineAvailable("aerial") == 1, "aerial engine means windowing");
    check(BAHijackWindowingEngineAvailable("milkyway") == 1, "milkyway engine means windowing");
    check(BAHijackWindowingEngineAvailable("zetsu") == 1, "zetsu engine means windowing");
    check(BAHijackWindowingEngineAvailable("stagemanager") == 1, "stagemanager engine means windowing");
    check(BAHijackWindowingEngineAvailable("off") == 0, "engine off means no windowing");
    check(BAHijackWindowingEngineAvailable("") == 0, "empty engine means no windowing");
    check(BAHijackWindowingEngineAvailable(NULL) == 0, "unset engine means no windowing");
    check(BAHijackWindowingEngineAvailable("Aerial") == 0, "engine values are matched exactly");
    check(BAHijackWindowingEngineAvailable("unknown") == 0, "unknown engine means no windowing");
    check(BAHijackWindowingAvailable(1, 1) == 1, "windowing on + Home Screen answer is windowed");
    check(BAHijackWindowingAvailable(1, 2) == 1, "windowing on + App Switcher answer is windowed");
    check(BAHijackWindowingAvailable(1, 3) == 1, "windowing on + app answer is windowed");
    check(BAHijackWindowingAvailable(0, 3) == 0, "engine off with an answer stays full screen");
    check(BAHijackWindowingAvailable(1, -1) == 0, "no answer from MacStatusBarCore stays full screen");
    check(BAHijackWindowingAvailable(1, -2) == 0, "locked answer stays full screen");
    check(BAHijackWindowingAvailable(1, 0) == 0, "zero answer stays full screen");

    /* Windowed menu frame: 60-70 % of the screen, centred, with a title bar. */
    {
        double x = 0.0, y = 0.0, w = 0.0, h = 0.0;
        double nx = 0.0, ny = 0.0;
        check(BAHIJACK_WINDOWED_RATIO >= 0.60 && BAHIJACK_WINDOWED_RATIO <= 0.70, "windowed menu ratio is 60-70 % of the screen");
        check(BAHIJACK_TITLEBAR_HEIGHT >= 36.0 && BAHIJACK_TITLEBAR_HEIGHT <= 60.0, "title bar height is 36-60 points");
        check(BAHijackWindowedFrame(1080.0, 810.0, &x, &y, &w, &h) == 1, "iPad 6 landscape 1080x810 gives a frame");
        check(w >= 1080.0 * 0.60 && w <= 1080.0 * 0.70, "frame width is 60-70 % of the screen width");
        check(h >= 810.0 * 0.60 && h <= 810.0 * 0.70, "frame height is 60-70 % of the screen height");
        check(w == 702.0 && h == 527.0, "1080x810 gives a 702x527 window");
        check(x == 189.0 && y == 142.0, "1080x810 window is centred");
        check(x >= BAHIJACK_WINDOWED_MARGIN && y >= BAHIJACK_WINDOWED_MARGIN
              && x + w <= 1080.0 - BAHIJACK_WINDOWED_MARGIN && y + h <= 810.0 - BAHIJACK_WINDOWED_MARGIN,
              "window stays inside the screen margin");
        check(BAHijackWindowedFrame(1194.0, 834.0, &x, &y, &w, &h) == 1, "iPad Pro 11 1194x834 gives a frame");
        check(w == 776.0 && h == 542.0 && x == 209.0 && y == 146.0, "1194x834 gives a centred 776x542 window");
        check(BAHijackWindowedFrame(400.0, 300.0, &x, &y, &w, &h) == 1, "small 400x300 screen gives a frame");
        check(w == 320.0 && h == 268.0 && x == 40.0 && y == 16.0, "small screen clamps to min width / available height");
        check(BAHijackWindowedFrame(0.0, 810.0, &x, &y, &w, &h) == 0, "zero screen width gives no frame");
        check(BAHijackWindowedFrame(1080.0, 0.0, &x, &y, &w, &h) == 0, "zero screen height gives no frame");
        check(BAHijackWindowedFrame(100.0, 100.0, &x, &y, &w, &h) == 0, "screen too small gives no frame (full-screen fallback)");
        check(BAHijackWindowedFrame(1080.0, 810.0, NULL, &y, &w, &h) == 0, "NULL output gives no frame");

        /* Drag clamp: the title bar always stays reachable. */
        BAHijackClampWindowOrigin(-5000.0, -5000.0, 702.0, 527.0, 1080.0, 810.0, &nx, &ny);
        check(nx == -622.0 && ny == 0.0, "dragging far left/top keeps 80 pt of the title bar on screen");
        BAHijackClampWindowOrigin(5000.0, 5000.0, 702.0, 527.0, 1080.0, 810.0, &nx, &ny);
        check(nx == 1000.0 && ny == 766.0, "dragging far right/bottom keeps the title bar on screen");
        BAHijackClampWindowOrigin(100.0, 100.0, 702.0, 527.0, 1080.0, 810.0, &nx, &ny);
        check(nx == 100.0 && ny == 100.0, "a window already on screen is not moved");
        BAHijackClampWindowOrigin(-5000.0, -5000.0, 702.0, 527.0, 1080.0, 810.0, NULL, &ny);
        check(ny == 0.0, "NULL x output is ignored");
    }

    printf("\n");
    if (failures > 0) {
        printf("%d of %d hijack checks failed\n", failures, checks);
        return 1;
    }
    printf("All %d hijack checks passed.\n", checks);
    return 0;
}
