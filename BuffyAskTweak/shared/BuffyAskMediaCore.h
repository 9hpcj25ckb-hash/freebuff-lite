// BuffyAskMediaCore.h
// Pure C rules for the BuffyAsk compose screen (picked photo/video -> file
// name -> upload name -> Send button state). No UIKit, no Foundation: the
// settings bundle and the Linux CI test include this same header, so the
// rules are tested off-device.

#ifndef BUFFYASK_MEDIA_CORE_H
#define BUFFYASK_MEDIA_CORE_H

#include <ctype.h>
#include <stddef.h>
#include <string.h>

// Image formats that are uploaded as they are. Other formats (HEIC and so on)
// are converted to JPEG first.
static inline int BAMediaImageIsJPEG(const unsigned char *bytes, size_t len) {
    return bytes != NULL && len > 3 && bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF;
}

static inline int BAMediaImageIsPNG(const unsigned char *bytes, size_t len) {
    return bytes != NULL && len > 8 && bytes[0] == 0x89 && bytes[1] == 0x50 && bytes[2] == 0x4E && bytes[3] == 0x47;
}

static inline int BAMediaImageIsGIF(const unsigned char *bytes, size_t len) {
    return bytes != NULL && len > 6 && bytes[0] == 'G' && bytes[1] == 'I' && bytes[2] == 'F' && bytes[3] == '8';
}

// Extension ("jpg", "png", "gif") for data that can be uploaded as is, or NULL
// when the image must be converted to JPEG first.
static inline const char *BAMediaDirectImageExtension(const unsigned char *bytes, size_t len) {
    if (BAMediaImageIsJPEG(bytes, len)) return "jpg";
    if (BAMediaImageIsPNG(bytes, len)) return "png";
    if (BAMediaImageIsGIF(bytes, len)) return "gif";
    return NULL;
}

// MIME type for an upload file extension (lowercase, no dot).
static inline const char *BAMediaMIMEForExtension(const char *ext) {
    if (ext == NULL) return "application/octet-stream";
    if (strcmp(ext, "jpg") == 0 || strcmp(ext, "jpeg") == 0) return "image/jpeg";
    if (strcmp(ext, "png") == 0) return "image/png";
    if (strcmp(ext, "gif") == 0) return "image/gif";
    if (strcmp(ext, "heic") == 0 || strcmp(ext, "heif") == 0) return "image/heic";
    if (strcmp(ext, "mov") == 0) return "video/quicktime";
    if (strcmp(ext, "mp4") == 0 || strcmp(ext, "m4v") == 0) return "video/mp4";
    return "application/octet-stream";
}

// 1 when "Send to Buffy" must be enabled: the screen is not sending and not
// loading a picked item, and there is text or a picked file to send.
static inline int BAMediaCanSend(int hasText, int hasMedia, int busy, int loading) {
    if (busy || loading) return 0;
    return (hasText || hasMedia) ? 1 : 0;
}

// Builds the file name shown on the screen from the name the picker suggests
// and the final extension: "IMG_2023" + "png" -> "IMG_2023.png",
// "IMG_2023.heic" + "jpg" -> "IMG_2023.jpg", "My Trip.HEIC" + "jpg" ->
// "My Trip.jpg". A NULL/empty name becomes fallbackBase (or "photo").
// Returns 1 on success, 0 when out is too small.
static inline int BAMediaBuildFilename(const char *suggested, const char *fallbackBase,
                                       const char *ext, char *out, size_t outSize) {
    const char *name = suggested;
    const char *lastSlash = NULL;
    const char *fallback = (fallbackBase != NULL && fallbackBase[0] != '\0') ? fallbackBase : "photo";
    size_t baseLen = 0;
    size_t extLen = 0;
    size_t i;
    size_t k = 0;
    if (out == NULL || outSize == 0) return 0;
    out[0] = '\0';
    if (name != NULL) {
        for (i = 0; name[i] != '\0'; i++) {
            if (name[i] == '/' || name[i] == '\\') lastSlash = name + i;
        }
        if (lastSlash != NULL) name = lastSlash + 1;
        baseLen = strlen(name);
        // Drop the extension the picker suggested ("IMG_2023.heic" -> "IMG_2023").
        for (i = baseLen; i > 1; i--) {
            if (name[i - 1] == '.') { baseLen = i - 1; break; }
        }
    }
    if (name == NULL || baseLen == 0) {
        name = fallback;
        baseLen = strlen(name);
    }
    if (ext != NULL) {
        while (*ext == '.') ext++;
        extLen = strlen(ext);
    }
    if (baseLen >= outSize || extLen >= outSize) return 0;
    if (extLen > 0 && baseLen + extLen + 2 > outSize) return 0;
    if (extLen == 0 && baseLen + 1 > outSize) return 0;
    memcpy(out, name, baseLen);
    k = baseLen;
    if (extLen > 0) {
        out[k++] = '.';
        memcpy(out + k, ext, extLen);
        k += extLen;
    }
    out[k] = '\0';
    return 1;
}

// Makes the multipart upload file name safe: keeps ASCII letters, digits, '.',
// '_' and '-', replaces other characters with '_', prefixes "file" when the
// name starts with '.', and makes the extension match the MIME type.
// "IMG_2023.png" + "image/png" -> "IMG_2023.png";
// "IMG_2023.heic" + "image/jpeg" -> "IMG_2023.jpg";
// "My Photo.jpg" + "image/jpeg" -> "My_Photo.jpg".
// Returns 1 on success, 0 when out is too small.
static inline int BAMediaSafeUploadName(const char *filename, const char *mimeType,
                                        char *out, size_t outSize) {
    char safe[200];
    const char *name = filename;
    const char *lastSlash = NULL;
    const char *wantExt = NULL;
    size_t len = 0;
    size_t baseLen;
    size_t extLen = 0;
    size_t i;
    if (out == NULL || outSize == 0) return 0;
    out[0] = '\0';
    if (name != NULL) {
        for (i = 0; name[i] != '\0'; i++) {
            if (name[i] == '/' || name[i] == '\\') lastSlash = name + i;
        }
        if (lastSlash != NULL) name = lastSlash + 1;
    }
    if (name == NULL || name[0] == '\0') name = "file";
    for (i = 0; name[i] != '\0' && len + 1 < 64; i++) {
        unsigned char c = (unsigned char)name[i];
        int keep = (c < 128) && (isalnum((int)c) || c == '.' || c == '_' || c == '-');
        safe[len++] = keep ? (char)c : '_';
    }
    if (len == 0) {
        memcpy(safe, "file", 4);
        len = 4;
    }
    safe[len] = '\0';

    // Never upload a hidden file name.
    if (safe[0] == '.') {
        if (len + 4 + 1 > sizeof(safe)) return 0;
        memmove(safe + 4, safe, len + 1);
        memcpy(safe, "file", 4);
        len += 4;
    }

    // Split the base name and the extension at the last dot.
    baseLen = len;
    for (i = len; i > 1; i--) {
        if (safe[i - 1] == '.') {
            baseLen = i - 1;
            extLen = len - i;
            break;
        }
    }
    // Extensions are compared in lower case.
    for (i = baseLen + 1; i < len; i++) {
        if (safe[i] >= 'A' && safe[i] <= 'Z') safe[i] = (char)(safe[i] + 32);
    }

    if (mimeType != NULL) {
        if (strcmp(mimeType, "image/jpeg") == 0) wantExt = "jpg";
        else if (strcmp(mimeType, "image/png") == 0) wantExt = "png";
        else if (strcmp(mimeType, "image/gif") == 0) wantExt = "gif";
        else if (strcmp(mimeType, "video/quicktime") == 0) wantExt = "mov";
        else if (strcmp(mimeType, "video/mp4") == 0) wantExt = "mp4";
    }
    if (wantExt != NULL) {
        int keep = 0;
        if (extLen > 0) {
            const char *ext = safe + baseLen + 1;
            if (strcmp(ext, wantExt) == 0) keep = 1;
            if (strcmp(wantExt, "jpg") == 0 && strcmp(ext, "jpeg") == 0) keep = 1;
        }
        if (!keep) {
            if (baseLen + 1 + strlen(wantExt) + 1 > sizeof(safe)) return 0;
            safe[baseLen] = '.';
            memcpy(safe + baseLen + 1, wantExt, strlen(wantExt));
            len = baseLen + 1 + strlen(wantExt);
            safe[len] = '\0';
        }
    } else if (extLen == 0) {
        // No extension and no MIME hint: use "bin".
        if (baseLen + 4 + 1 > sizeof(safe)) return 0;
        memcpy(safe + baseLen, ".bin", 5);
        len = baseLen + 4;
    }
    if (len + 1 > outSize) return 0;
    memcpy(out, safe, len + 1);
    return 1;
}

#endif
