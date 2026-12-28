#pragma mark - Buffy chat service (ntfy send + reply wait)

@interface BuffyBlobChatService : NSObject <NSURLSessionDataDelegate>
+ (instancetype)shared;
@property (nonatomic, copy) void (^onReplyUpdated)(NSString *text, BOOL isNew);
@property (nonatomic, copy) void (^onWaitingChanged)(BOOL waiting, BOOL receivedReply, BOOL timedOut);
- (void)updateServer:(NSString *)server sendTopic:(NSString *)sendTopic replyTopic:(NSString *)replyTopic sendTitle:(NSString *)sendTitle;
- (NSString *)cachedReplyText;
- (BOOL)isAwaitingReply;
- (void)refreshLatestReply;
- (void)sendMessage:(NSString *)text completion:(void (^)(BOOL ok, NSInteger httpStatus))completion;
- (void)beginWaitingForReply;
- (void)stopWaiting;
@end

@implementation BuffyBlobChatService {
    NSString *_server;
    NSString *_sendTopic;
    NSString *_replyTopic;
    NSString *_sendTitle;
    NSUserDefaults *_defaults;
    NSString *_lastReplyID;
    NSString *_lastReplyText;
    NSURLSession *_postSession;
    NSURLSession *_pollSession;
    NSURLSession *_streamSession;
    NSURLSessionDataTask *_streamTask;
    NSMutableData *_lineBuffer;
    BOOL _sessionsReady;
    BOOL _refreshing;
    BOOL _waitingStream;
    BOOL _awaitingReply;
    NSTimeInterval _awaitingDeadline;
    BOOL _reconnectScheduled;
    NSUInteger _retryDelay;
    NSUInteger _waitGeneration;
}

+ (instancetype)shared {
    static BuffyBlobChatService *shared;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[BuffyBlobChatService alloc] init];
    });
    return shared;
}

- (void)ensureSessions {
    if (_sessionsReady) return;
    _sessionsReady = YES;
    _server = kDefaultNTFYServer;
    _sendTopic = kDefaultSendTopic;
    _replyTopic = kDefaultReplyTopic;
    _sendTitle = kDefaultSendTitle;
    _lineBuffer = [NSMutableData data];
    @try {
        _defaults = [[NSUserDefaults alloc] initWithSuiteName:kDefaultsSuite];
        _lastReplyID = [[_defaults stringForKey:@"lastReplyID"] copy];
        _lastReplyText = [[_defaults stringForKey:@"lastReplyText"] copy];
    } @catch (NSException *exception) {
        _defaults = nil;
    }

    NSURLSessionConfiguration *streamConfig = [NSURLSessionConfiguration ephemeralSessionConfiguration];
    streamConfig.timeoutIntervalForRequest = 120.0;
    streamConfig.timeoutIntervalForResource = 0;
    streamConfig.HTTPAdditionalHeaders = @{ @"Cache-Control": @"no-cache" };
    _streamSession = [NSURLSession sessionWithConfiguration:streamConfig delegate:self delegateQueue:[NSOperationQueue mainQueue]];

    NSURLSessionConfiguration *pollConfig = [NSURLSessionConfiguration ephemeralSessionConfiguration];
    pollConfig.timeoutIntervalForRequest = 15.0;
    pollConfig.timeoutIntervalForResource = 20.0;
    _pollSession = [NSURLSession sessionWithConfiguration:pollConfig];

    NSURLSessionConfiguration *postConfig = [NSURLSessionConfiguration ephemeralSessionConfiguration];
    postConfig.timeoutIntervalForRequest = 20.0;
    postConfig.timeoutIntervalForResource = 30.0;
    _postSession = [NSURLSession sessionWithConfiguration:postConfig];
}

- (void)updateServer:(NSString *)server sendTopic:(NSString *)sendTopic replyTopic:(NSString *)replyTopic sendTitle:(NSString *)sendTitle {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self updateServer:server sendTopic:sendTopic replyTopic:replyTopic sendTitle:sendTitle];
        });
        return;
    }
    [self ensureSessions];
    _server = [server copy] ?: kDefaultNTFYServer;
    _sendTopic = [sendTopic copy] ?: kDefaultSendTopic;
    _replyTopic = [replyTopic copy] ?: kDefaultReplyTopic;
    _sendTitle = [sendTitle copy] ?: kDefaultSendTitle;
}

- (NSURL *)topicURL:(NSString *)topic query:(NSString *)query {
    NSString *server = _server.length > 0 ? _server : kDefaultNTFYServer;
    while ([server hasSuffix:@"/"]) {
        server = [server substringToIndex:server.length - 1];
    }
    NSString *text = [NSString stringWithFormat:@"%@/%@%@", server, (topic.length > 0 ? topic : @""), (query ?: @"")];
    return [NSURL URLWithString:text];
}

- (NSString *)cachedReplyText {
    if (![NSThread isMainThread]) return nil;
    [self ensureSessions];
    return _lastReplyText;
}

- (BOOL)isAwaitingReply {
    return _awaitingReply;
}

#pragma mark Reply parsing

- (NSDictionary *)newestMessageInData:(NSData *)data {
    if (data.length == 0) return nil;
    NSString *text = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
    if (text.length == 0) return nil;
    NSDictionary *newest = nil;
    for (NSString *line in [text componentsSeparatedByString:@"\n"]) {
        NSData *lineData = [line dataUsingEncoding:NSUTF8StringEncoding];
        if (lineData.length == 0) continue;
        id object = nil;
        @try {
            object = [NSJSONSerialization JSONObjectWithData:lineData options:0 error:NULL];
        } @catch (NSException *exception) {
            object = nil;
        }
        if (![object isKindOfClass:[NSDictionary class]]) continue;
        NSDictionary *event = (NSDictionary *)object;
        NSString *type = [event[@"event"] isKindOfClass:[NSString class]] ? event[@"event"] : nil;
        NSString *message = [event[@"message"] isKindOfClass:[NSString class]] ? event[@"message"] : nil;
        if ([type isEqualToString:@"message"] && message.length > 0) {
            newest = event;
        }
    }
    return newest;
}

// Main thread. Stores the reply and tells the UI. Finishes a reply wait.
- (void)acceptReplyEvent:(NSDictionary *)event {
    if (![event isKindOfClass:[NSDictionary class]]) return;
    NSString *text = BBTrimmedString(event[@"message"]);
    if (text.length == 0) return;
    NSString *messageID = [event[@"id"] isKindOfClass:[NSString class]] ? event[@"id"] : nil;
    if (messageID.length > 0 && _lastReplyID.length > 0 && [messageID isEqualToString:_lastReplyID]) {
        return; // already shown
    }
    if (messageID.length > 0) _lastReplyID = [messageID copy];
    _lastReplyText = [text copy];
    if (_defaults) {
        if (messageID.length > 0) [_defaults setObject:messageID forKey:@"lastReplyID"];
        [_defaults setObject:text forKey:@"lastReplyText"];
        [_defaults setDouble:[[NSDate date] timeIntervalSince1970] forKey:@"lastReplyTime"];
        [_defaults synchronize];
    }
    BOOL wasAwaiting = _awaitingReply;
    if (wasAwaiting) {
        _awaitingReply = NO;
        _waitingStream = NO;
        [self cancelStreamAndInvalidate];
    }
    BBLog("new reply received: %{public}@", text);
    if (self.onReplyUpdated) self.onReplyUpdated(text, YES);
    if (wasAwaiting && self.onWaitingChanged) self.onWaitingChanged(NO, YES, NO);
}

#pragma mark One-shot poll on open

- (void)refreshLatestReply {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self refreshLatestReply];
        });
        return;
    }
    [self ensureSessions];
    if (_refreshing || _waitingStream) return;
    NSString *since = _lastReplyID.length > 0 ? _lastReplyID : kFirstRunReplySince;
    NSURL *url = [self topicURL:_replyTopic query:[NSString stringWithFormat:@"?poll=1&since=%@", since]];
    if (!url) return;
    _refreshing = YES;
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:15.0];
    [request setValue:@"application/x-ndjson" forHTTPHeaderField:@"Accept"];
    [request setValue:@"no-cache" forHTTPHeaderField:@"Cache-Control"];
    __weak typeof(self) weakSelf = self;
    NSURLSessionDataTask *task = [_pollSession dataTaskWithRequest:request completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        NSInteger status = [response isKindOfClass:[NSHTTPURLResponse class]] ? ((NSHTTPURLResponse *)response).statusCode : 0;
        dispatch_async(dispatch_get_main_queue(), ^{
            BuffyBlobChatService *strongSelf = weakSelf;
            if (!strongSelf) return;
            strongSelf->_refreshing = NO;
            if (error) {
                BBLog("reply poll failed: %{public}@", error.localizedDescription);
                return;
            }
            if (status < 200 || status >= 300) {
                BBLog("reply poll HTTP %ld", (long)status);
                return;
            }
            NSDictionary *newest = [strongSelf newestMessageInData:data];
            if (newest) {
                [strongSelf acceptReplyEvent:newest];
            } else {
                BBLog("reply poll: no messages");
            }
        });
    }];
    [task resume];
}

#pragma mark Send

- (void)sendMessage:(NSString *)text completion:(void (^)(BOOL, NSInteger))completion {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self sendMessage:text completion:completion];
        });
        return;
    }
    [self ensureSessions];
    NSString *body = BBTrimmedString(text);
    if (body.length == 0) {
        if (completion) completion(NO, 0);
        return;
    }
    NSURL *url = [self topicURL:_sendTopic query:nil];
    if (!url) {
        if (completion) completion(NO, 0);
        return;
    }
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:20.0];
    request.HTTPMethod = @"POST";
    request.HTTPBody = [body dataUsingEncoding:NSUTF8StringEncoding];
    [request setValue:@"text/plain; charset=utf-8" forHTTPHeaderField:@"Content-Type"];
    [request setValue:(_sendTitle.length > 0 ? _sendTitle : kDefaultSendTitle) forHTTPHeaderField:@"Title"];
    __weak typeof(self) weakSelf = self;
    NSURLSessionDataTask *task = [_postSession dataTaskWithRequest:request completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        NSInteger status = [response isKindOfClass:[NSHTTPURLResponse class]] ? ((NSHTTPURLResponse *)response).statusCode : 0;
        BOOL ok = (error == nil && status >= 200 && status < 300);
        if (error) {
            BBLog("chat POST failed: %{public}@", error.localizedDescription);
        } else {
            BBLog("chat POST HTTP %ld", (long)status);
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            BuffyBlobChatService *strongSelf = weakSelf;
            if (!strongSelf) return;
            if (ok) {
                strongSelf->_awaitingReply = YES;
                strongSelf->_awaitingDeadline = [[NSDate date] timeIntervalSince1970] + kMaxReplyWait;
                [strongSelf beginWaitingForReply];
            }
            if (completion) completion(ok, error ? 0 : status);
        });
    }];
    [task resume];
}

#pragma mark Reply stream

- (void)cancelStreamAndInvalidate {
    _waitGeneration += 1;
    _reconnectScheduled = NO;
    NSURLSessionDataTask *task = _streamTask;
    _streamTask = nil;
    [task cancel];
    [_lineBuffer setLength:0];
}

- (void)waitDidTimeout {
    if (!_awaitingReply) return;
    _awaitingReply = NO;
    _waitingStream = NO;
    [self cancelStreamAndInvalidate];
    BBLog("reply wait timed out");
    if (self.onWaitingChanged) self.onWaitingChanged(NO, NO, YES);
}

- (void)openStream {
    if (!_awaitingReply || !_waitingStream) return;
    NSURLSessionDataTask *oldTask = _streamTask;
    _streamTask = nil;
    [oldTask cancel];
    [_lineBuffer setLength:0];

    NSString *since = _lastReplyID.length > 0 ? _lastReplyID : @"none";
    NSURL *url = [self topicURL:_replyTopic query:[NSString stringWithFormat:@"?since=%@", since]];
    if (!url) {
        [self handleStreamEndedWithReason:@"bad stream URL"];
        return;
    }
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:120.0];
    [request setValue:@"application/x-ndjson" forHTTPHeaderField:@"Accept"];
    [request setValue:@"no-cache" forHTTPHeaderField:@"Cache-Control"];
    _streamTask = [_streamSession dataTaskWithRequest:request];
    BBLog("waiting for reply on %{public}@ since %{public}@", _replyTopic, since);
    [_streamTask resume];
}

- (void)beginWaitingForReply {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self beginWaitingForReply];
        });
        return;
    }
    [self ensureSessions];
    if (!_awaitingReply) return;
    NSTimeInterval now = [[NSDate date] timeIntervalSince1970];
    if (now >= _awaitingDeadline) {
        [self waitDidTimeout];
        return;
    }
    if (_waitingStream) return;
    _waitingStream = YES;
    _retryDelay = 2;
    [self cancelStreamAndInvalidate];
    [self openStream];

    NSUInteger generation = _waitGeneration;
    NSTimeInterval remaining = MAX(0.1, _awaitingDeadline - now);
    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(remaining * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        BuffyBlobChatService *strongSelf = weakSelf;
        if (!strongSelf || strongSelf->_waitGeneration != generation) return;
        [strongSelf waitDidTimeout];
    });
}

- (void)stopWaiting {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self stopWaiting];
        });
        return;
    }
    _waitingStream = NO;
    [self cancelStreamAndInvalidate];
}

- (void)handleStreamEndedWithReason:(NSString *)reason {
    if (!_waitingStream || !_awaitingReply) return;
    NSTimeInterval now = [[NSDate date] timeIntervalSince1970];
    if (now >= _awaitingDeadline) {
        [self waitDidTimeout];
        return;
    }
    if (_reconnectScheduled) return;
    _reconnectScheduled = YES;
    NSUInteger delay = MIN(_retryDelay, (NSUInteger)30);
    _retryDelay = MIN(_retryDelay * 2, (NSUInteger)30);
    NSUInteger generation = _waitGeneration;
    BBLog("reply stream retry in %lu s: %{public}@", (unsigned long)delay, reason ?: @"closed");
    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((NSTimeInterval)delay * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        BuffyBlobChatService *strongSelf = weakSelf;
        if (!strongSelf || strongSelf->_waitGeneration != generation) return;
        strongSelf->_reconnectScheduled = NO;
        if (!strongSelf->_waitingStream || !strongSelf->_awaitingReply) return;
        [strongSelf openStream];
    });
}

#pragma mark NSURLSessionDataDelegate (reply stream)

- (void)URLSession:(NSURLSession *)session dataTask:(NSURLSessionDataTask *)dataTask didReceiveResponse:(NSURLResponse *)response completionHandler:(void (^)(NSURLSessionResponseDisposition))completionHandler {
    if (session != _streamSession) {
        completionHandler(NSURLSessionResponseAllow);
        return;
    }
    NSInteger status = [response isKindOfClass:[NSHTTPURLResponse class]] ? ((NSHTTPURLResponse *)response).statusCode : 0;
    if (status != 200) {
        BBLog("reply stream HTTP %ld", (long)status);
        completionHandler(NSURLSessionResponseCancel);
        return;
    }
    [_lineBuffer setLength:0];
    _retryDelay = 2;
    completionHandler(NSURLSessionResponseAllow);
}

- (void)URLSession:(NSURLSession *)session dataTask:(NSURLSessionDataTask *)dataTask didReceiveData:(NSData *)data {
    if (session != _streamSession || data.length == 0) return;
    [_lineBuffer appendData:data];
    const char newline = '\n';
    while (_lineBuffer.length > 0) {
        NSRange newlineRange = [_lineBuffer rangeOfData:[NSData dataWithBytes:&newline length:1] options:0 range:NSMakeRange(0, _lineBuffer.length)];
        if (newlineRange.location == NSNotFound) break;
        NSData *lineData = [_lineBuffer subdataWithRange:NSMakeRange(0, newlineRange.location)];
        [_lineBuffer replaceBytesInRange:NSMakeRange(0, newlineRange.location + newlineRange.length) withBytes:NULL length:0];
        if (lineData.length == 0) continue;
        id object = nil;
        @try {
            object = [NSJSONSerialization JSONObjectWithData:lineData options:0 error:NULL];
        } @catch (NSException *exception) {
            object = nil;
        }
        if (![object isKindOfClass:[NSDictionary class]]) continue;
        NSDictionary *event = (NSDictionary *)object;
        NSString *type = [event[@"event"] isKindOfClass:[NSString class]] ? event[@"event"] : @"";
        if ([type isEqualToString:@"message"]) {
            [self acceptReplyEvent:event];
        }
    }
    if (_lineBuffer.length > 262144) {
        [_lineBuffer setLength:0];
    }
}

- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task didCompleteWithError:(NSError *)error {
    if (session != _streamSession) return;
    if (task != _streamTask) return;
    _streamTask = nil;
    [_lineBuffer setLength:0];
    NSString *reason = error ? error.localizedDescription : @"closed by server";
    [self handleStreamEndedWithReason:reason];
}

@end

#include "BuffyBlobController.inc"
