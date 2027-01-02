// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - temporary launch diagnostics (v1.0.1).
//
// Writes short milestones and any uncaught exception to
// <NSTemporaryDirectory()>/orbis-crash.log and to stderr.
// Remove this file and its calls after the launch problem is fixed.

#import "OPDiag.h"
#import <stdio.h>
#import <time.h>

static NSString *OPDiagLogPath(void) {
    return [NSTemporaryDirectory() stringByAppendingPathComponent:@"orbis-crash.log"];
}

static void OPDiagWriteText(NSString *text) {
    if (text.length == 0) return;
    NSData *data = [text dataUsingEncoding:NSUTF8StringEncoding];
    if (data.length == 0) return;
    FILE *file = fopen(OPDiagLogPath().fileSystemRepresentation, "a");
    if (file) {
        fwrite(data.bytes, 1, data.length, file);
        fflush(file);
        fclose(file);
    }
    fwrite(data.bytes, 1, data.length, stderr);
    fflush(stderr);
}

static void OPDiagExceptionHandler(NSException *exception) {
    @try {
        time_t now = time(NULL);
        char stamp[32] = "?";
        struct tm tmValue;
        if (gmtime_r(&now, &tmValue)) {
            strftime(stamp, sizeof(stamp), "%Y-%m-%d %H:%M:%S", &tmValue);
        }
        NSMutableString *text = [NSMutableString string];
        [text appendString:@"\n=== ORBIS PHOTOS UNCAUGHT EXCEPTION ===\n"];
        [text appendFormat:@"time (UTC): %s\n", stamp];
        [text appendFormat:@"name: %@\n", exception.name ?: @"(none)"];
        [text appendFormat:@"reason: %@\n", exception.reason ?: @"(none)"];
        [text appendFormat:@"userInfo: %@\n", exception.userInfo ?: @{}];
        [text appendString:@"callStackSymbols:\n"];
        NSArray<NSString *> *symbols = exception.callStackSymbols;
        if (symbols.count == 0) {
            [text appendString:@"  (no symbols)\n"];
        } else {
            for (NSString *line in symbols) {
                [text appendFormat:@"  %@\n", line];
            }
        }
        [text appendString:@"=== END ORBIS PHOTOS UNCAUGHT EXCEPTION ===\n"];
        OPDiagWriteText(text);
    } @catch (NSException *inner) {
        (void)inner;
    }
}

void OPDiagInstallExceptionHandler(void) {
    NSSetUncaughtExceptionHandler(&OPDiagExceptionHandler);
}

void OPDiagLog(NSString *format, ...) {
    @autoreleasepool {
        va_list args;
        va_start(args, format);
        NSString *message = [[NSString alloc] initWithFormat:format arguments:args];
        va_end(args);
        time_t now = time(NULL);
        char stamp[32] = "?";
        struct tm tmValue;
        if (gmtime_r(&now, &tmValue)) {
            strftime(stamp, sizeof(stamp), "%H:%M:%S", &tmValue);
        }
        NSString *timeText = [NSString stringWithUTF8String:stamp] ?: @"?";
        NSString *line = [NSString stringWithFormat:@"[%@] %@\n", timeText, message ?: @""];
        OPDiagWriteText(line);
    }
}
