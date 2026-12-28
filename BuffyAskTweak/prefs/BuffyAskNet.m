// BuffyAskNet.m
// GitHub issue creation, GitHub connection test and free media hosting
// (litterbox.catbox.moe with fallback to catbox.moe).

#import "BuffyAskNet.h"
#import <UIKit/UIKit.h>
#include <stdio.h>
#include <stdlib.h>
#include <ctype.h>

static NSString * const kGitHubAPIBase = @"https://api.github.com";
static NSString * const kUserAgent = @"BuffyAsk/0.2 (iPad; iPadOS 17)";
static const NSUInteger kTitleChars = 40;

static NSString *BATrim(id value) {
    if (![value isKindOfClass:[NSString class]]) return nil;
    return [(NSString *)value stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
}

NSString *BAGitHubIssueBody(NSString *fromLine, NSString *text, NSArray<NSString *> *mediaURLs) {
    NSMutableString *body = [NSMutableString stringWithString:fromLine ?: @"from: pt compose"];
    NSString *trimmed = BATrim(text);
    if (trimmed.length > 0) {
        [body appendString:@"\n\n"];
        [body appendString:trimmed];
    }
    if (mediaURLs.count > 0) {
        [body appendString:@"\n\n"];
        for (NSString *url in mediaURLs) {
            if (![url isKindOfClass:[NSString class]] || url.length == 0) continue;
            [body appendFormat:@"media: %@\n", url];
        }
    }
    return [body copy];
}

NSString *BAGitHubIssueTitle(NSString *text, NSString *fallback) {
    NSString *flat = BATrim(text) ?: @"";
    flat = [flat stringByReplacingOccurrencesOfString:@"\r" withString:@" "];
    flat = [flat stringByReplacingOccurrencesOfString:@"\n" withString:@" "];
    flat = [flat stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (flat.length == 0) flat = fallback.length > 0 ? fallback : @"message";
    if (flat.length > kTitleChars) {
        NSRange range = [flat rangeOfComposedCharacterSequencesForRange:NSMakeRange(0, kTitleChars)];
        flat = [flat substringWithRange:range];
    }
    return [@"pt: " stringByAppendingString:flat];
}

static NSURLSession *BAGitHubSession(void) {
    static NSURLSession *session;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        NSURLSessionConfiguration *config = [NSURLSessionConfiguration ephemeralSessionConfiguration];
        config.timeoutIntervalForRequest = 20.0;
        config.timeoutIntervalForResource = 40.0;
        session = [NSURLSession sessionWithConfiguration:config];
    });
    return session;
}

static NSMutableURLRequest *BAGitHubRequest(NSString *token, NSString *urlString, NSString *method) {
    NSURL *url = [NSURL URLWithString:urlString];
    if (!url) return nil;
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:20.0];
    request.HTTPMethod = method;
    [request setValue:[@"Bearer " stringByAppendingString:(token ?: @"")] forHTTPHeaderField:@"Authorization"];
    [request setValue:@"application/vnd.github+json" forHTTPHeaderField:@"Accept"];
    [request setValue:@"2022-11-28" forHTTPHeaderField:@"X-GitHub-Api-Version"];
    [request setValue:kUserAgent forHTTPHeaderField:@"User-Agent"];
    return request;
}

static void BAGitHubFinish(void (^block)(void)) {
    dispatch_async(dispatch_get_main_queue(), block);
}

void BAGitHubCreateIssue(NSString *token, NSString *owner, NSString *repo, NSString *title, NSString *body, BAGitHubCompletion completion) {
    if (!completion) return;
    NSString *cleanToken = BATrim(token);
    if (cleanToken.length == 0) {
        BAGitHubFinish(^{ completion(NO, nil, @"No GitHub token. Add one above and tap Test connection."); });
        return;
    }
    NSString *urlString = [NSString stringWithFormat:@"%@/repos/%@/%@/issues", kGitHubAPIBase, owner, repo];
    NSMutableURLRequest *request = BAGitHubRequest(cleanToken, urlString, @"POST");
    if (!request) {
        BAGitHubFinish(^{ completion(NO, nil, @"Bad GitHub owner or repo."); });
        return;
    }
    NSDictionary *payload = @{ @"title": title ?: @"pt: message", @"body": body ?: @"" };
    NSData *jsonData = [NSJSONSerialization dataWithJSONObject:payload options:0 error:NULL];
    if (!jsonData) {
        BAGitHubFinish(^{ completion(NO, nil, @"Could not build the issue JSON."); });
        return;
    }
    request.HTTPBody = jsonData;
    [request setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];

    NSURLSessionDataTask *task = [BAGitHubSession() dataTaskWithRequest:request completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        if (error) {
            BAGitHubFinish(^{ completion(NO, nil, error.localizedDescription ?: @"Network error"); });
            return;
        }
        NSInteger status = [response isKindOfClass:[NSHTTPURLResponse class]] ? ((NSHTTPURLResponse *)response).statusCode : 0;
        NSDictionary *json = nil;
        if (data.length > 0) {
            id object = [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];
            if ([object isKindOfClass:[NSDictionary class]]) json = (NSDictionary *)object;
        }
        if (status == 201 || (status >= 200 && status < 300)) {
            NSString *htmlURL = [json[@"html_url"] isKindOfClass:[NSString class]] ? json[@"html_url"] : nil;
            BAGitHubFinish(^{ completion(YES, htmlURL, nil); });
            return;
        }
        NSString *message = [json[@"message"] isKindOfClass:[NSString class]] ? json[@"message"] : nil;
        NSString *detail = message.length > 0
            ? [NSString stringWithFormat:@"GitHub HTTP %ld: %@", (long)status, message]
            : [NSString stringWithFormat:@"GitHub HTTP %ld", (long)status];
        if (status == 401) detail = [detail stringByAppendingString:@" (check the token)"];
        if (status == 403 || status == 404) detail = [detail stringByAppendingString:@" (check repo name and Issues: Read and write permission)"];
        BAGitHubFinish(^{ completion(NO, nil, detail); });
    }];
    [task resume];
}

void BAGitHubTestConnection(NSString *token, NSString *owner, NSString *repo, void (^completion)(BOOL ok, NSString *message)) {
    if (!completion) return;
    NSString *cleanToken = BATrim(token);
    if (cleanToken.length == 0) {
        completion(NO, @"Add a GitHub token first.");
        return;
    }
    NSString *repoURL = [NSString stringWithFormat:@"%@/repos/%@/%@", kGitHubAPIBase, owner, repo];
    NSMutableURLRequest *repoRequest = BAGitHubRequest(cleanToken, repoURL, @"GET");
    if (!repoRequest) {
        completion(NO, @"Bad GitHub owner or repo.");
        return;
    }
    NSURLSessionDataTask *repoTask = [BAGitHubSession() dataTaskWithRequest:repoRequest completionHandler:^(NSData *repoData, NSURLResponse *repoResponse, NSError *repoError) {
        if (repoError) {
            BAGitHubFinish(^{ completion(NO, [NSString stringWithFormat:@"Connection failed: %@", repoError.localizedDescription ?: @"network error"]); });
            return;
        }
        NSInteger repoStatus = [repoResponse isKindOfClass:[NSHTTPURLResponse class]] ? ((NSHTTPURLResponse *)repoResponse).statusCode : 0;
        NSDictionary *repoJSON = nil;
        if (repoData.length > 0) {
            id object = [NSJSONSerialization JSONObjectWithData:repoData options:0 error:NULL];
            if ([object isKindOfClass:[NSDictionary class]]) repoJSON = (NSDictionary *)object;
        }
        NSString *repoMessage = [repoJSON[@"message"] isKindOfClass:[NSString class]] ? repoJSON[@"message"] : nil;
        if (repoStatus == 401) {
            BAGitHubFinish(^{ completion(NO, @"Token rejected (HTTP 401). Check that the token is right and not expired."); });
            return;
        }
        if (repoStatus == 404) {
            BAGitHubFinish(^{ completion(NO, [NSString stringWithFormat:@"Repo %@/%@ not found, or the token cannot see it (HTTP 404). Allow this repo on the token.", owner, repo]); });
            return;
        }
        if (repoStatus != 200) {
            NSString *detail = repoMessage.length > 0 ? [NSString stringWithFormat:@"GitHub HTTP %ld: %@", (long)repoStatus, repoMessage] : [NSString stringWithFormat:@"GitHub HTTP %ld", (long)repoStatus];
            BAGitHubFinish(^{ completion(NO, detail); });
            return;
        }
        NSString *fullName = [repoJSON[@"full_name"] isKindOfClass:[NSString class]] ? repoJSON[@"full_name"] : [NSString stringWithFormat:@"%@/%@", owner, repo];

        // Second call: the Issues API. Creating issues needs Issues: Read and write.
        NSString *issuesURL = [NSString stringWithFormat:@"%@/repos/%@/%@/issues?per_page=1", kGitHubAPIBase, owner, repo];
        NSMutableURLRequest *issuesRequest = BAGitHubRequest(cleanToken, issuesURL, @"GET");
        if (!issuesRequest) {
            BAGitHubFinish(^{ completion(NO, @"Bad GitHub owner or repo."); });
            return;
        }
        NSURLSessionDataTask *issuesTask = [BAGitHubSession() dataTaskWithRequest:issuesRequest completionHandler:^(NSData *issuesData, NSURLResponse *issuesResponse, NSError *issuesError) {
            if (issuesError) {
                BAGitHubFinish(^{ completion(NO, [NSString stringWithFormat:@"Repo %@ found, but the Issues check failed: %@", fullName, issuesError.localizedDescription ?: @"network error"]); });
                return;
            }
            NSInteger issuesStatus = [issuesResponse isKindOfClass:[NSHTTPURLResponse class]] ? ((NSHTTPURLResponse *)issuesResponse).statusCode : 0;
            if (issuesStatus == 200) {
                BAGitHubFinish(^{ completion(YES, [NSString stringWithFormat:@"Connected to %@. Issues access OK. Typed replies and Send will wake Buffy.", fullName]); });
                return;
            }
            if (issuesStatus == 403 || issuesStatus == 404) {
                BAGitHubFinish(^{ completion(NO, [NSString stringWithFormat:@"Connected to %@, but Issues access is missing (HTTP %ld). On the token set Issues: Read and write.", fullName, (long)issuesStatus]); });
                return;
            }
            BAGitHubFinish(^{ completion(NO, [NSString stringWithFormat:@"Repo %@ found, but the Issues check got HTTP %ld.", fullName, (long)issuesStatus]); });
        }];
        [issuesTask resume];
    }];
    [repoTask resume];
}

#pragma mark - Media upload (multipart)

static NSString *BAMultipartBoundary(void) {
    return [@"----BuffyAskBoundary" stringByAppendingString:[[NSUUID UUID].UUIDString stringByReplacingOccurrencesOfString:@"-" withString:@""]];
}

static NSString *BASafeFilename(NSString *filename, NSString *mimeType) {
    NSString *name = [filename lastPathComponent] ?: @"file";
    NSMutableString *safe = [NSMutableString string];
    for (NSUInteger i = 0; i < name.length; i++) {
        unichar c = [name characterAtIndex:i];
        if (c < 128 && (isalnum((int)c) || c == '.' || c == '_' || c == '-')) {
            [safe appendFormat:@"%c", (char)c];
        } else {
            [safe appendString:@"_"];
        }
    }
    if (safe.length == 0) safe = [NSMutableString stringWithString:@"file"];
    if ([safe hasPrefix:@"."]) [safe insertString:@"file" atIndex:0];
    // Keep the extension that matches the MIME type.
    if ([mimeType isEqualToString:@"image/jpeg"] && ![safe.pathExtension.lowercaseString isEqualToString:@"jpg"] && ![safe.pathExtension.lowercaseString isEqualToString:@"jpeg"]) {
        safe = [[safe stringByDeletingPathExtension] stringByAppendingPathExtension:@"jpg"].mutableCopy;
    } else if ([mimeType isEqualToString:@"image/png"] && ![safe.pathExtension.lowercaseString isEqualToString:@"png"]) {
        safe = [[safe stringByDeletingPathExtension] stringByAppendingPathExtension:@"png"].mutableCopy;
    } else if (safe.pathExtension.length == 0) {
        NSString *ext = @"bin";
        if ([mimeType isEqualToString:@"video/quicktime"]) ext = @"mov";
        else if ([mimeType isEqualToString:@"video/mp4"]) ext = @"mp4";
        safe = [[safe stringByAppendingPathExtension:ext] mutableCopy];
    }
    return [safe copy];
}

// Writes "<fields + file>" multipart body to a temporary file and returns its URL.
static NSURL *BAWriteMultipartFile(NSString *filePath, NSString *filename, NSString *mimeType, NSArray<NSArray<NSString *> *> *fieldPairs, NSString *boundary, NSError **outError) {
    NSString *tmpPath = [NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"buffyask-upload-%@.part", [NSUUID UUID].UUIDString]];
    FILE *out = fopen(tmpPath.fileSystemRepresentation, "wb");
    if (!out) {
        if (outError) *outError = [NSError errorWithDomain:@"BuffyAskUpload" code:1 userInfo:@{ NSLocalizedDescriptionKey: @"Could not create the upload file." }];
        return nil;
    }
    BOOL ok = YES;
    NSString *failure = nil;

    // Form fields.
    for (NSArray<NSString *> *pair in fieldPairs) {
        if (pair.count < 2) continue;
        NSString *part = [NSString stringWithFormat:@"--%@\r\nContent-Disposition: form-data; name=\"%@\"\r\n\r\n%@\r\n", boundary, pair[0], pair[1]];
        NSData *data = [part dataUsingEncoding:NSUTF8StringEncoding];
        if (fwrite(data.bytes, 1, data.length, out) != data.length) { ok = NO; failure = @"Could not write the upload file (disk full?)"; break; }
    }

    // File field.
    if (ok) {
        NSString *header = [NSString stringWithFormat:@"--%@\r\nContent-Disposition: form-data; name=\"fileToUpload\"; filename=\"%@\"\r\nContent-Type: %@\r\n\r\n", boundary, filename, mimeType];
        NSData *headerData = [header dataUsingEncoding:NSUTF8StringEncoding];
        if (fwrite(headerData.bytes, 1, headerData.length, out) != headerData.length) { ok = NO; failure = @"Could not write the upload file (disk full?)"; }
    }
    if (ok) {
        FILE *in = fopen(filePath.fileSystemRepresentation, "rb");
        if (!in) {
            ok = NO;
            failure = @"Could not open the picked file.";
        } else {
            const size_t chunkSize = 1024 * 1024;
            unsigned char *buffer = malloc(chunkSize);
            if (!buffer) {
                ok = NO;
                failure = @"Out of memory.";
            } else {
                size_t got = 0;
                while ((got = fread(buffer, 1, chunkSize, in)) > 0) {
                    if (fwrite(buffer, 1, got, out) != got) { ok = NO; failure = @"Could not write the upload file (disk full?)"; break; }
                }
                if (ferror(in)) { ok = NO; failure = @"Could not read the picked file."; }
                free(buffer);
            }
            fclose(in);
        }
    }
    if (ok) {
        NSString *closing = [NSString stringWithFormat:@"\r\n--%@--\r\n", boundary];
        NSData *closingData = [closing dataUsingEncoding:NSUTF8StringEncoding];
        if (fwrite(closingData.bytes, 1, closingData.length, out) != closingData.length) { ok = NO; failure = @"Could not finish the upload file (disk full?)"; }
    }
    if (fclose(out) != 0 && ok) { ok = NO; failure = failure ?: @"Could not finish the upload file."; }

    if (!ok) {
        [[NSFileManager defaultManager] removeItemAtPath:tmpPath error:NULL];
        if (outError) *outError = [NSError errorWithDomain:@"BuffyAskUpload" code:2 userInfo:@{ NSLocalizedDescriptionKey: failure ?: @"Could not prepare the upload." }];
        return nil;
    }
    return [NSURL fileURLWithPath:tmpPath];
}

typedef void (^BAUploadOnceCompletion)(BOOL ok, NSString *resultOrError);

// One multipart POST. success: plain-text URL; failure: error text.
static void BAUploadOnce(NSString *endpoint, NSArray<NSArray<NSString *> *> *fields, NSString *filePath, NSString *filename, NSString *mimeType, BAUploadOnceCompletion completion) {
    NSString *boundary = BAMultipartBoundary();
    NSError *prepError = nil;
    NSURL *bodyURL = BAWriteMultipartFile(filePath, filename, mimeType, fields, boundary, &prepError);
    if (!bodyURL) {
        completion(NO, prepError.localizedDescription ?: @"Could not prepare the upload.");
        return;
    }
    NSURL *url = [NSURL URLWithString:endpoint];
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:120.0];
    request.HTTPMethod = @"POST";
    [request setValue:[NSString stringWithFormat:@"multipart/form-data; boundary=%@", boundary] forHTTPHeaderField:@"Content-Type"];
    [request setValue:kUserAgent forHTTPHeaderField:@"User-Agent"];
    [request setValue:@"no-cache" forHTTPHeaderField:@"Cache-Control"];

    NSURLSessionConfiguration *config = [NSURLSessionConfiguration ephemeralSessionConfiguration];
    config.timeoutIntervalForRequest = 300.0;
    config.timeoutIntervalForResource = 1800.0;
    NSURLSession *session = [NSURLSession sessionWithConfiguration:config];
    NSURLSessionUploadTask *task = [session uploadTaskWithRequest:request fromFile:bodyURL completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        (void)session;   // keep the session alive until the upload finishes
        [[NSFileManager defaultManager] removeItemAtURL:bodyURL error:NULL];
        if (error) {
            completion(NO, error.localizedDescription ?: @"Network error");
            return;
        }
        NSInteger status = [response isKindOfClass:[NSHTTPURLResponse class]] ? ((NSHTTPURLResponse *)response).statusCode : 0;
        NSString *text = data.length > 0 ? [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] : @"";
        text = BATrim(text) ?: @"";
        if (status == 200 && ([text hasPrefix:@"https://"] || [text hasPrefix:@"http://"])) {
            completion(YES, text);
            return;
        }
        if (text.length == 0) text = [NSString stringWithFormat:@"HTTP %ld", (long)status];
        if (text.length > 160) text = [[text substringToIndex:160] stringByAppendingString:@"..."];
        completion(NO, text);
    }];
    [task resume];
}

void BAUploadMedia(NSString *filePath, NSString *filename, NSString *mimeType, void (^status)(NSString *message), BAUploadCompletion completion) {
    void (^report)(NSString *) = ^(NSString *message) {
        if (!status) return;
        dispatch_async(dispatch_get_main_queue(), ^{
            status(message);
        });
    };
    void (^finish)(BOOL, NSString *, BOOL, NSString *) = ^(BOOL ok, NSString *url, BOOL permanent, NSString *errorMessage) {
        if (!completion) return;
        dispatch_async(dispatch_get_main_queue(), ^{
            completion(ok, url, permanent, errorMessage);
        });
    };

    NSDictionary *attrs = [[NSFileManager defaultManager] attributesOfItemAtPath:filePath error:NULL];
    unsigned long long size = [(NSNumber *)attrs[NSFileSize] unsignedLongLongValue];
    if (size == 0) {
        finish(NO, nil, NO, @"The picked file is empty.");
        return;
    }
    if (size > BA_LITTERBOX_MAX_BYTES) {
        NSString *msg = [NSString stringWithFormat:@"File is too big (%.1f MB). litterbox.catbox.moe accepts up to 1 GB.", (double)size / (1024.0 * 1024.0)];
        report(msg);
        finish(NO, nil, NO, msg);
        return;
    }

    NSString *safeName = BASafeFilename(filename, mimeType);
    BOOL fitsCatbox = size <= BA_CATBOX_MAX_BYTES;
    report([NSString stringWithFormat:@"Uploading %@ (%.1f MB) to litterbox.catbox.moe (link valid 72h)...", safeName, (double)size / (1024.0 * 1024.0)]);

    NSArray *litterFields = @[ @[@"reqtype", @"fileupload"], @[@"time", @"72h"] ];
    BAUploadOnce(@"https://litterbox.catbox.moe/resources/internals/api.php", litterFields, filePath, safeName, mimeType, ^(BOOL ok, NSString *result) {
        if (ok) {
            report([NSString stringWithFormat:@"Uploaded to litterbox (72h): %@", result]);
            finish(YES, result, NO, nil);
            return;
        }
        NSString *litterError = result ?: @"unknown error";
        if (!fitsCatbox) {
            NSString *msg = [NSString stringWithFormat:@"litterbox failed: %@. The file is over 200 MB, so the permanent catbox.moe fallback cannot take it.", litterError];
            report(msg);
            finish(NO, nil, NO, msg);
            return;
        }
        report([NSString stringWithFormat:@"litterbox failed: %@. Trying catbox.moe permanent...", litterError]);
        NSArray *catboxFields = @[ @[@"reqtype", @"fileupload"] ];
        BAUploadOnce(@"https://catbox.moe/user/api.php", catboxFields, filePath, safeName, mimeType, ^(BOOL ok2, NSString *result2) {
            if (ok2) {
                report([NSString stringWithFormat:@"Uploaded to catbox (permanent): %@", result2]);
                finish(YES, result2, YES, nil);
                return;
            }
            NSString *msg = [NSString stringWithFormat:@"Upload failed. litterbox: %@. catbox: %@.", litterError, result2 ?: @"unknown error"];
            report(msg);
            finish(NO, nil, NO, msg);
        });
    });
}
