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

    printf("\n");
    if (failures > 0) {
        printf("%d of %d media checks failed\n", failures, checks);
        return 1;
    }
    printf("All %d media checks passed.\n", checks);
    return 0;
}
