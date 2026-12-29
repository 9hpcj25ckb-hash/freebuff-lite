/* Tests for the BuffyAsk compose media rules (BuffyAskTweak/shared/BuffyAskMediaCore.h).
 * Runs on Linux in CI with cc; no UIKit, no device needed.
 * Exit code 0 means all checks passed. */

#include <stdio.h>
#include <string.h>
#include "BuffyAskMediaCore.h"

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

static void check_str(const char *actual, const char *expected, const char *label) {
    checks++;
    if (actual != NULL && strcmp(actual, expected) == 0) {
        printf("ok   %s\n", label);
    } else {
        printf("FAIL %s (got \"%s\", want \"%s\")\n", label, actual ? actual : "(null)", expected);
        failures++;
    }
}

int main(void) {
    static const unsigned char png[] = { 0x89, 'P', 'N', 'G', 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00 };
    static const unsigned char jpg[] = { 0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10 };
    static const unsigned char gif[] = { 'G', 'I', 'F', '8', '9', 'a', 0x01, 0x00 };
    static const unsigned char heic[] = { 0x00, 0x00, 0x00, 0x18, 'f', 't', 'y', 'p', 'h', 'e', 'i', 'c' };
    static const unsigned char empty[] = { 0 };
    char out[300];

    /* Image type detection: picked PNG/JPEG/GIF upload as is, HEIC converts. */
    check(BAMediaImageIsPNG(png, sizeof(png)) == 1, "PNG signature is detected");
    check(BAMediaImageIsJPEG(jpg, sizeof(jpg)) == 1, "JPEG signature is detected");
    check(BAMediaImageIsGIF(gif, sizeof(gif)) == 1, "GIF signature is detected");
    check(BAMediaImageIsPNG(jpg, sizeof(jpg)) == 0, "JPEG is not taken for PNG");
    check(BAMediaImageIsPNG(NULL, 10) == 0, "NULL bytes are not PNG");
    check(BAMediaImageIsPNG(png, 4) == 0, "truncated header is not PNG");
    check_str(BAMediaDirectImageExtension(png, sizeof(png)), "png", "PNG uploads with the png extension");
    check_str(BAMediaDirectImageExtension(jpg, sizeof(jpg)), "jpg", "JPEG uploads with the jpg extension");
    check_str(BAMediaDirectImageExtension(gif, sizeof(gif)), "gif", "GIF uploads with the gif extension");
    check(BAMediaDirectImageExtension(heic, sizeof(heic)) == NULL, "HEIC is converted to JPEG first");
    check(BAMediaDirectImageExtension(empty, 0) == NULL, "empty data is not a direct image");
    check_str(BAMediaMIMEForExtension("png"), "image/png", "png extension maps to image/png");
    check_str(BAMediaMIMEForExtension("jpg"), "image/jpeg", "jpg extension maps to image/jpeg");
    check_str(BAMediaMIMEForExtension("jpeg"), "image/jpeg", "jpeg extension maps to image/jpeg");
    check_str(BAMediaMIMEForExtension("gif"), "image/gif", "gif extension maps to image/gif");
    check_str(BAMediaMIMEForExtension("mov"), "video/quicktime", "mov extension maps to video/quicktime");
    check_str(BAMediaMIMEForExtension("mp4"), "video/mp4", "mp4 extension maps to video/mp4");
    check_str(BAMediaMIMEForExtension("heic"), "image/heic", "heic extension maps to image/heic");
    check_str(BAMediaMIMEForExtension("xyz"), "application/octet-stream", "unknown extension maps to octet-stream");
    check_str(BAMediaMIMEForExtension(NULL), "application/octet-stream", "NULL extension maps to octet-stream");

    /* Send button state. */
    check(BAMediaCanSend(0, 0, 0, 0) == 0, "Send is off with no text and no media");
    check(BAMediaCanSend(1, 0, 0, 0) == 1, "Send is on as soon as there is text");
    check(BAMediaCanSend(0, 1, 0, 0) == 1, "Send is on as soon as there is media");
    check(BAMediaCanSend(1, 1, 0, 0) == 1, "Send is on with text and media");
    check(BAMediaCanSend(1, 0, 1, 0) == 0, "Send is off while sending");
    check(BAMediaCanSend(1, 1, 1, 0) == 0, "Send is off while sending with media");
    check(BAMediaCanSend(1, 0, 0, 1) == 0, "Send is off while a picked photo is loading");
    check(BAMediaCanSend(0, 1, 0, 1) == 0, "Send is off while a picked video is loading");
    check(BAMediaCanSend(1, 1, 0, 1) == 0, "Send waits for the new pick even with old text");
    check(BAMediaCanSend(1, 0, 1, 1) == 0, "Send is off while sending and loading");

    /* Display file name from the picked item. */
    check(BAMediaBuildFilename("IMG_2023", "photo", "png", out, sizeof(out)) == 1, "name for IMG_2023 builds");
    check_str(out, "IMG_2023.png", "IMG_2023 + png is IMG_2023.png");
    check(BAMediaBuildFilename("IMG_2023.png", "photo", "png", out, sizeof(out)) == 1, "name with extension builds");
    check_str(out, "IMG_2023.png", "existing extension is replaced, not doubled");
    check(BAMediaBuildFilename("IMG_2023.HEIC", "photo", "jpg", out, sizeof(out)) == 1, "HEIC name builds");
    check_str(out, "IMG_2023.jpg", "HEIC pick becomes IMG_2023.jpg");
    check(BAMediaBuildFilename("My Trip.HEIC", "photo", "jpg", out, sizeof(out)) == 1, "name with space builds");
    check_str(out, "My Trip.jpg", "spaces in the picked name are kept on screen");
    check(BAMediaBuildFilename("IMG_0042.MOV", "video", "mov", out, sizeof(out)) == 1, "video name builds");
    check_str(out, "IMG_0042.mov", "video keeps its name and gets .mov");
    check(BAMediaBuildFilename(NULL, "photo", "jpg", out, sizeof(out)) == 1, "missing name falls back");
    check_str(out, "photo.jpg", "missing suggested name becomes photo.jpg");
    check(BAMediaBuildFilename("", "photo", "png", out, sizeof(out)) == 1, "empty name falls back");
    check_str(out, "photo.png", "empty suggested name becomes photo.png");
    check(BAMediaBuildFilename("folder/IMG_2023.png", "photo", "png", out, sizeof(out)) == 1, "path in name builds");
    check_str(out, "IMG_2023.png", "folder part of the suggested name is dropped");
    check(BAMediaBuildFilename("IMG_2023", "photo", "png", out, 8) == 0, "short buffer is reported");
    check_str(out, "", "short buffer stays empty on failure");

    /* Upload file name for the multipart body. */
    check(BAMediaSafeUploadName("IMG_2023.png", "image/png", out, sizeof(out)) == 1, "upload name for PNG builds");
    check_str(out, "IMG_2023.png", "picked IMG_2023.png uploads as IMG_2023.png");
    check(BAMediaSafeUploadName("IMG_2023", "image/png", out, sizeof(out)) == 1, "extension added from MIME");
    check_str(out, "IMG_2023.png", "png MIME adds .png to a bare name");
    check(BAMediaSafeUploadName("IMG_2023.HEIC", "image/jpeg", out, sizeof(out)) == 1, "converted image upload name builds");
    check_str(out, "IMG_2023.jpg", "converted HEIC uploads as IMG_2023.jpg");
    check(BAMediaSafeUploadName("My Photo.jpg", "image/jpeg", out, sizeof(out)) == 1, "name with space is made safe");
    check_str(out, "My_Photo.jpg", "spaces become underscores in the upload name");
    check(BAMediaSafeUploadName("photo.jpeg", "image/jpeg", out, sizeof(out)) == 1, "jpeg extension is kept");
    check_str(out, "photo.jpeg", "jpeg stays jpeg for image/jpeg");
    check(BAMediaSafeUploadName("photo.PNG", "image/png", out, sizeof(out)) == 1, "uppercase extension is handled");
    check_str(out, "photo.png", "uppercase PNG becomes lowercase .png");
    check(BAMediaSafeUploadName("dir/../clip.mov", "video/quicktime", out, sizeof(out)) == 1, "path in name builds");
    check_str(out, "clip.mov", "folders are removed from the upload name");
    check(BAMediaSafeUploadName(".hidden", "image/png", out, sizeof(out)) == 1, "hidden name builds");
    check_str(out, "file.png", "hidden name is prefixed and gets .png");
    check(BAMediaSafeUploadName("noext", "application/octet-stream", out, sizeof(out)) == 1, "unknown MIME builds");
    check_str(out, "noext.bin", "unknown MIME with no extension gets .bin");
    check(BAMediaSafeUploadName(NULL, "image/png", out, sizeof(out)) == 1, "NULL name builds");
    check_str(out, "file.png", "NULL name uploads as file.png");
    check(BAMediaSafeUploadName("IMG_2023.png", "image/png", out, 4) == 0, "short upload buffer is reported");

    /* Multi-item compose (v2.4): up to 50 items, count text, failure lines. */
    check(BAMEDIA_MAX_ITEMS == 50, "one pick session takes up to 50 items");
    check(BAMediaClampItemCount(0) == 0, "item count 0 stays 0");
    check(BAMediaClampItemCount(1) == 1, "item count 1 stays 1");
    check(BAMediaClampItemCount(50) == 50, "item count 50 stays 50");
    check(BAMediaClampItemCount(51) == 50, "item count above 50 is cut to 50");
    check(BAMediaClampItemCount(500) == 50, "large item count is cut to 50");
    check(BAMediaClampItemCount(-3) == 0, "negative item count becomes 0");
    check(BAMediaCanSend(0, 50, 0, 0) == 1, "Send is on with 50 picked items and no text");
    check(BAMediaShouldCreateIssue(0, 0) == 0, "no text and no uploaded media sends no issue");
    check(BAMediaShouldCreateIssue(1, 0) == 1, "text with no uploaded media still sends the issue");
    check(BAMediaShouldCreateIssue(0, 1) == 1, "one uploaded link sends the issue");
    check(BAMediaShouldCreateIssue(0, 50) == 1, "50 uploaded links send the issue");
    check(BAMediaShouldCreateIssue(1, 3) == 1, "text and uploaded links send the issue");

    check(BAMediaPickedSummary(0, out, sizeof(out)) == 1, "count text for 0 builds");
    check_str(out, "No media picked.", "0 items shows No media picked.");
    check(BAMediaPickedSummary(1, out, sizeof(out)) == 1, "count text for 1 builds");
    check_str(out, "1 item picked.", "1 item shows 1 item picked.");
    check(BAMediaPickedSummary(3, out, sizeof(out)) == 1, "count text for 3 builds");
    check_str(out, "3 items picked.", "3 items shows 3 items picked.");
    check(BAMediaPickedSummary(50, out, sizeof(out)) == 1, "count text for 50 builds");
    check_str(out, "50 items picked.", "50 items shows 50 items picked.");
    check(BAMediaPickedSummary(60, out, sizeof(out)) == 1, "count text for 60 builds");
    check_str(out, "50 items picked.", "count text never goes above 50");
    check(BAMediaPickedSummary(2, out, 4) == 0, "short count buffer is reported");
    check_str(out, "", "short count buffer stays empty on failure");
    check(BAMediaPickedSummary(2, NULL, 10) == 0, "NULL count buffer is reported");

    check(BAMediaFailureLine("IMG_2024.heic", "Upload failed. litterbox: HTTP 500.", out, sizeof(out)) == 1, "failure line builds");
    check_str(out, "media failed: IMG_2024.heic: Upload failed. litterbox: HTTP 500.", "failure line names the item and the reason");
    check(BAMediaFailureLine("IMG_2024.heic", "", out, sizeof(out)) == 1, "failure line without reason builds");
    check_str(out, "media failed: IMG_2024.heic", "failure line without reason names the item only");
    check(BAMediaFailureLine("IMG_2024.heic", NULL, out, sizeof(out)) == 1, "failure line with NULL reason builds");
    check_str(out, "media failed: IMG_2024.heic", "NULL reason is the same as no reason");
    check(BAMediaFailureLine(NULL, "Upload failed.", out, sizeof(out)) == 1, "failure line without name builds");
    check_str(out, "media failed: item: Upload failed.", "missing name becomes item");
    check(BAMediaFailureLine("", "Bad", out, sizeof(out)) == 1, "failure line with empty name builds");
    check_str(out, "media failed: item: Bad", "empty name becomes item");
    check(BAMediaFailureLine("IMG\n2024.png", "line1\r\nline2", out, sizeof(out)) == 1, "failure line with newlines builds");
    check_str(out, "media failed: IMG 2024.png: line1 line2", "newlines in the name and reason become spaces");
    check(BAMediaFailureLine("  spaced  name.png  ", "  reason  ", out, sizeof(out)) == 1, "failure line with extra spaces builds");
    check_str(out, "media failed: spaced name.png: reason", "extra spaces and ends are cleaned up");
    check(BAMediaFailureLine("IMG_2024.heic", "bad", out, 12) == 0, "short failure buffer is reported");
    check_str(out, "", "short failure buffer stays empty on failure");
    check(BAMediaFailureLine("IMG_2024.heic", "bad", NULL, 100) == 0, "NULL failure buffer is reported");
    {
        char longReason[400];
        char longOut[400];
        size_t i;
        for (i = 0; i < sizeof(longReason) - 1; i++) longReason[i] = 'x';
        longReason[sizeof(longReason) - 1] = '\0';
        check(BAMediaFailureLine("IMG_2024.heic", longReason, longOut, sizeof(longOut)) == 1, "failure line with a very long reason builds");
        check(strlen(longOut) < 200, "long failure reason is cut short");
        check(strncmp(longOut, "media failed: IMG_2024.heic: xxx", 31) == 0, "long failure line keeps the prefix and name");
        check(strstr(longOut, "...") != NULL && strcmp(longOut + strlen(longOut) - 3, "...") == 0, "long failure line ends with ...");
    }

    printf("\n");
    if (failures > 0) {
        printf("%d of %d media checks failed\n", failures, checks);
        return 1;
    }
    printf("All %d media checks passed.\n", checks);
    return 0;
}
