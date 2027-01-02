/* SPDX-License-Identifier: GPL-3.0-or-later
 * Orbis Photos - unit tests for the pure C rules in shared/OPCore.h.
 * Built and run by the release workflow (and locally) with a plain C compiler.
 */
#include <stdio.h>
#include <string.h>
#include "OPCore.h"

static int failures = 0;
static int checks = 0;

#define CHECK(cond, label) do { \
    checks++; \
    if (!(cond)) { failures++; printf("FAIL: %s (line %d)\n", label, __LINE__); } \
} while (0)

int main(void) {
    const char *buffyList[] = { "com.apple.mobileslideshow", "com.example.other" };
    const char *emptyList[] = { "" };

    /* Grid columns: auto is 4 portrait / 6 landscape whatever the width. */
    CHECK(OPColumnsForRequest(0, 768, 1024) == 4, "auto portrait 4 columns");
    CHECK(OPColumnsForRequest(0, 1024, 768) == 6, "auto landscape 6 columns");
    CHECK(OPColumnsForRequest(0, 535, 768) == 4, "auto portrait with sidebar");
    CHECK(OPColumnsForRequest(0, 250, 900) == 4, "auto narrow stays 4");
    CHECK(OPColumnsForRequest(5, 768, 1024) == 5, "custom 5 columns");
    CHECK(OPColumnsForRequest(3, 1024, 768) == 3, "custom 3 columns");
    CHECK(OPColumnsForRequest(10, 768, 1024) == 10, "custom 10 columns");
    CHECK(OPColumnsForRequest(1, 768, 1024) == 4, "out-of-range 1 falls back to auto");
    CHECK(OPColumnsForRequest(11, 1024, 768) == 6, "out-of-range 11 falls back to auto");

    /* Photo override and BuffyAsk coexistence. */
    CHECK(OPPhotoOverrideShouldRedirect(OP_PHOTOS_BUNDLE_ID, 1, 1, 0, 0) == 1, "override on redirects Photos");
    CHECK(OPPhotoOverrideShouldRedirect(OP_PHOTOS_BUNDLE_ID, 0, 1, 0, 0) == 0, "override off leaves Photos");
    CHECK(OPPhotoOverrideShouldRedirect(OP_PHOTOS_BUNDLE_ID, 1, 0, 0, 0) == 0, "Orbis missing leaves Photos");
    CHECK(OPPhotoOverrideShouldRedirect("com.apple.springboard", 1, 1, 0, 0) == 0, "never SpringBoard");
    CHECK(OPPhotoOverrideShouldRedirect("com.apple.Preferences", 1, 1, 0, 0) == 0, "never Settings");
    CHECK(OPPhotoOverrideShouldRedirect("com.apple.mobilesms", 1, 1, 0, 0) == 0, "never other apps");
    CHECK(OPPhotoOverrideShouldRedirect(OP_PHOTOS_BUNDLE_ID, 1, 1, 1, 1) == 0,
          "BuffyAsk hijacking Photos wins");
    CHECK(OPPhotoOverrideShouldRedirect(OP_PHOTOS_BUNDLE_ID, 1, 1, 1, 0) == 1,
          "BuffyAsk on but Photos not in its list: Orbis redirects");
    CHECK(OPPhotoOverrideShouldRedirect(OP_PHOTOS_BUNDLE_ID, 1, 1, 0, 1) == 1,
          "BuffyAsk off: Orbis redirects even with stale list");
    CHECK(OPPhotoOverrideShouldRedirect(NULL, 1, 1, 0, 0) == 0, "nil bundle passes through");
    CHECK(OPPhotoOverrideShouldRedirect("", 1, 1, 0, 0) == 0, "empty bundle passes through");
    CHECK(OPIsProtectedBundle(OP_BUNDLE_ID) == 1, "Orbis protects itself");
    CHECK(OPStringListContains(buffyList, 2, "com.example.other") == 1, "BuffyAsk list contains");
    CHECK(OPStringListContains(buffyList, 2, "com.apple.mobileslideshow") == 1, "BuffyAsk list has Photos");
    CHECK(OPStringListContains(emptyList, 1, "com.apple.mobileslideshow") == 0, "empty list does not match");

    /* Lock attempt policy. */
    CHECK(OPLockDelayAfterFailure(0) == 0, "0 failures no delay");
    CHECK(OPLockDelayAfterFailure(4) == 0, "4 failures no delay");
    CHECK(OPLockDelayAfterFailure(5) == 30, "5 failures 30 s");
    CHECK(OPLockDelayAfterFailure(6) == 60, "6 failures 60 s");
    CHECK(OPLockDelayAfterFailure(9) == 150, "9 failures 150 s");
    CHECK(OPLockDelayAfterFailure(14) == 300, "14 failures capped 300 s");
    CHECK(OPLockDelayAfterFailure(1000) == 300, "1000 failures capped 300 s");

    /* Passcode rules. */
    CHECK(OPLockIsPasscodeValid("1234", 4, 0) == 1, "numeric 4 digits ok");
    CHECK(OPLockIsPasscodeValid("12345678", 8, 0) == 1, "numeric 8 digits ok");
    CHECK(OPLockIsPasscodeValid("123", 3, 0) == 0, "numeric 3 digits rejected");
    CHECK(OPLockIsPasscodeValid("123456789", 9, 0) == 0, "numeric 9 digits rejected");
    CHECK(OPLockIsPasscodeValid("12a4", 4, 0) == 0, "numeric rejects letters");
    CHECK(OPLockIsPasscodeValid("ab12", 4, 1) == 1, "alphanumeric ok");
    CHECK(OPLockIsPasscodeValid("a b1", 4, 1) == 0, "alphanumeric rejects space");
    CHECK(OPLockIsPasscodeValid("abc", 3, 1) == 0, "alphanumeric 3 rejected");
    CHECK(OPLockIsPasscodeValid(NULL, 4, 1) == 0, "nil passcode rejected");

    /* Pattern rules. */
    CHECK(OPLockIsPatternValid("p3:0,1,2,5") == 1, "3x3 four dots ok");
    CHECK(OPLockIsPatternValid("p4:0,5,10,15") == 1, "4x4 four dots ok");
    CHECK(OPLockIsPatternValid("p3:0,1,2") == 0, "3 dots rejected");
    CHECK(OPLockIsPatternValid("p3:0,1,2,9") == 0, "3x3 dot 9 out of range");
    CHECK(OPLockIsPatternValid("p4:0,1,2,16") == 0, "4x4 dot 16 out of range");
    CHECK(OPLockIsPatternValid("p2:0,1,2,3") == 0, "unknown grid rejected");
    CHECK(OPLockIsPatternValid("p3:0,1,2,") == 0, "trailing comma rejected");
    CHECK(OPLockIsPatternValid("p3:0,1,2,") == 0, "trailing comma rejected");
    CHECK(OPLockIsPatternValid("p3:0,1,1,2") == 1, "repeated dot string shape ok (hash decides)");
    CHECK(OPLockIsPatternValid(NULL) == 0, "nil pattern rejected");
    CHECK(OPLockIsPatternValid("p3:") == 0, "empty pattern rejected");

    /* Constant-time compare. */
    {
        const unsigned char a[4] = { 1, 2, 3, 4 };
        const unsigned char b[4] = { 1, 2, 3, 4 };
        const unsigned char c[4] = { 1, 2, 3, 5 };
        CHECK(OPConstantTimeEqual(a, b, 4) == 1, "equal bytes");
        CHECK(OPConstantTimeEqual(a, c, 4) == 0, "different bytes");
        CHECK(OPConstantTimeEqual(NULL, b, 4) == 0, "nil compare");
    }

    /* Thumbnail, cache and share clamps. */
    CHECK(OPThumbQualityClamped(-3) == 0, "quality min");
    CHECK(OPThumbQualityClamped(1) == 1, "quality balanced");
    CHECK(OPThumbQualityClamped(9) == 2, "quality max");
    CHECK(OPCacheMBClamped(4) == 16, "cache min");
    CHECK(OPCacheMBClamped(48) == 48, "cache default");
    CHECK(OPCacheMBClamped(999) == 128, "cache max");
    CHECK(OPShareMaxDimension(0) == 0, "share original");
    CHECK(OPShareMaxDimension(2048) == 2048, "share 2048");
    CHECK(OPShareMaxDimension(100) == 512, "share clamp low");
    CHECK(OPShareMaxDimension(99999) == 8192, "share clamp high");

    printf("OPCore tests: %d checks, %d failed\n", checks, failures);
    return failures == 0 ? 0 : 1;
}
