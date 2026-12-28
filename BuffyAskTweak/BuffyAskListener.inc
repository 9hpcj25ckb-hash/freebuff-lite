// BuffyAskListener.inc
// Included by BuffyAsk.xm: the ntfy listener (poll, stream, prompt handling, option replies).

@implementation BuffyAskListener {
    NSUserDefaults *_defaults;
    NSURLSession *_streamSession;
    NSURLSession *_pollSession;
    NSURLSession *_postSession;
    NSURLSessionDataTask *_streamTask;
    NSMutableData *_lineBuffer;
    NSMutableArray<NSString *> *_shownPromptIDs;
    NSMutableSet<NSString *> *_seenMessageIDs;
    NSString *_lastMessageID;
    NSString *_activeTopic;
    NSTimer *_topicTimer;
    BOOL _started;
    BOOL _baselineDone;
    BOOL _reconnectScheduled;
    NSUInteger _retryDelay;
}

+ (instancetype)shared {
    static BuffyAskListener *shared;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[BuffyAskListener alloc] init];
    });
    return shared;
}

- (void)start {
    if (![NSThread isMainThread]) {
        __weak typeof(self) weakSelf = self;
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf start];
        });
        return;
    }
    if (_started) return;
    _started = YES;
    _retryDelay = 2;
    _lineBuffer = [NSMutableData data];
    _seenMessageIDs = [NSMutableSet set];

    @try {
        _defaults = [[NSUserDefaults alloc] initWithSuiteName:kDefaultsSuite];
        _lastMessageID = [_defaults stringForKey:kLastMessageIDKey];
        NSArray<NSString *> *saved = [_defaults stringArrayForKey:kShownPromptIDsKey];
        _shownPromptIDs = saved ? [saved mutableCopy] : [NSMutableArray array];
    } @catch (NSException *exception) {
        BASLog("defaults load failed: %{public}@", exception.reason ?: @"unknown");
        _defaults = nil;
        _shownPromptIDs = [NSMutableArray array];
    }

    _activeTopic = [BuffyAskSettings current].promptTopic;

    NSURLSessionConfiguration *streamConfig = [NSURLSessionConfiguration ephemeralSessionConfiguration];
    streamConfig.timeoutIntervalForRequest = 120.0;
    streamConfig.timeoutIntervalForResource = 0;
    streamConfig.HTTPAdditionalHeaders = @{ @"Cache-Control": @"no-cache" };
    _streamSession = [NSURLSession sessionWithConfiguration:streamConfig delegate:self delegateQueue:[NSOperationQueue mainQueue]];

    NSURLSessionConfiguration *pollConfig = [NSURLSessionConfiguration ephemeralSessionConfiguration];
    pollConfig.timeoutIntervalForRequest = 20.0;
    pollConfig.timeoutIntervalForResource = 30.0;
    _pollSession = [NSURLSession sessionWithConfiguration:pollConfig];

    NSURLSessionConfiguration *postConfig = [NSURLSessionConfiguration ephemeralSessionConfiguration];
    postConfig.timeoutIntervalForRequest = 20.0;
    postConfig.timeoutIntervalForResource = 30.0;
    _postSession = [NSURLSession sessionWithConfiguration:postConfig];

    // Pick up a prompt topic change from Settings without a respring.
    _topicTimer = [NSTimer scheduledTimerWithTimeInterval:20.0 target:self selector:@selector(topicTimerFired:) userInfo:nil repeats:YES];

    BASLog("starting on topic %{public}@, saved id %{public}@", _activeTopic, _lastMessageID ?: @"none");
    if (_lastMessageID.length > 0) {
        [self openStream];
    } else {
        [self fetchFirstRun];
    }
}

#pragma mark Topic change

- (void)topicTimerFired:(NSTimer *)timer {
    NSString *topic = [BuffyAskSettings current].promptTopic;
    if (topic.length == 0 || [topic isEqualToString:_activeTopic]) return;
    BASLog("prompt topic changed %{public}@ -> %{public}@", _activeTopic, topic);
    _activeTopic = [topic copy];
    // The saved message id belongs to the old topic. Listen to the new topic
    // from now on (since=none), so old prompts on it are not shown again.
    _lastMessageID = nil;
    _baselineDone = YES;
    [_seenMessageIDs removeAllObjects];
    if (_defaults) {
        [_defaults removeObjectForKey:kLastMessageIDKey];
        [_defaults synchronize];
    }
    [self openStream];
}

#pragma mark First run

- (void)fetchFirstRun {
    if (![NSThread isMainThread]) {
        __weak typeof(self) weakSelf = self;
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf fetchFirstRun];
        });
        return;
    }
    NSString *topic = _activeTopic.length > 0 ? _activeTopic : kDefaultAskTopic;
    NSString *urlString = [NSString stringWithFormat:@"%@/%@/json?poll=1&since=%@", kNTFYServerURL, topic, kFirstRunSince];
    NSURL *url = [NSURL URLWithString:urlString];
    if (!url || !_pollSession) {
        [self scheduleRetry];
        return;
    }
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:20.0];
    [request setValue:@"application/x-ndjson" forHTTPHeaderField:@"Accept"];
    [request setValue:@"no-cache" forHTTPHeaderField:@"Cache-Control"];

    __weak typeof(self) weakSelf = self;
    NSURLSessionDataTask *task = [_pollSession dataTaskWithRequest:request completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            __strong typeof(weakSelf) strongSelf = weakSelf;
            if (!strongSelf) return;

            if (error) {
                BASLog("first-run lookup failed: %{public}@", error.localizedDescription);
                [strongSelf scheduleRetry];
                return;
            }
            NSInteger status = [response isKindOfClass:[NSHTTPURLResponse class]] ? ((NSHTTPURLResponse *)response).statusCode : 0;
            if (status < 200 || status >= 300) {
                BASLog("first-run lookup HTTP %ld", (long)status);
                [strongSelf scheduleRetry];
                return;
            }

            NSArray<NSDictionary *> *events = [strongSelf eventsFromData:data];
            NSDictionary *newestMessage = nil;
            NSString *newestID = nil;
            for (NSDictionary *event in events) {
                NSString *msgID = [event[@"id"] isKindOfClass:[NSString class]] ? event[@"id"] : nil;
                if (msgID.length > 0) newestID = msgID;
                if ([event[@"event"] isKindOfClass:[NSString class]] && [event[@"event"] isEqualToString:@"message"]) {
                    newestMessage = event;
                }
            }

            // Show only the newest prompt in the window. Older ones are skipped.
            if (newestMessage) {
                [strongSelf handleMessageEvent:newestMessage];
            }
            if (newestID.length > 0 && ![newestID isEqualToString:strongSelf->_lastMessageID]) {
                [strongSelf rememberMessageID:newestID];
            }
            BASLog("first-run lookup done, newest id %{public}@", strongSelf->_lastMessageID ?: @"none");
            strongSelf->_baselineDone = YES;
            strongSelf->_retryDelay = 2;
            [strongSelf openStream];
        });
    }];
    [task resume];
}

#pragma mark Stream

- (void)openStream {
    if (![NSThread isMainThread]) {
        __weak typeof(self) weakSelf = self;
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf openStream];
        });
        return;
    }
    if (!_started || !_streamSession) return;

    NSURLSessionDataTask *oldTask = _streamTask;
    _streamTask = nil;
    [oldTask cancel];
    [_lineBuffer setLength:0];
    _reconnectScheduled = NO;

    NSString *topic = _activeTopic.length > 0 ? _activeTopic : kDefaultAskTopic;
    NSString *since = _lastMessageID.length > 0 ? _lastMessageID : @"none";
    NSString *urlString = [NSString stringWithFormat:@"%@/%@/json?since=%@", kNTFYServerURL, topic, since];
    NSURL *url = [NSURL URLWithString:urlString];
    if (!url) {
        BASLog("bad stream URL");
        [self scheduleRetry];
        return;
    }

    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:120.0];
    [request setValue:@"application/x-ndjson" forHTTPHeaderField:@"Accept"];
    [request setValue:@"no-cache" forHTTPHeaderField:@"Cache-Control"];

    NSURLSessionDataTask *task = [_streamSession dataTaskWithRequest:request];
    _streamTask = task;
    BASLog("listening on %{public}@ since %{public}@", topic, since);
    [task resume];
}

- (void)scheduleRetry {
    if (![NSThread isMainThread]) {
        __weak typeof(self) weakSelf = self;
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf scheduleRetry];
        });
        return;
    }
    if (!_started || _reconnectScheduled) return;
    _reconnectScheduled = YES;

    NSTimeInterval delay = (NSTimeInterval)MIN(_retryDelay, (NSUInteger)60);
    _retryDelay = MIN(_retryDelay * 2, (NSUInteger)60);
    BASLog("retrying in %.0f seconds", delay);

    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) return;
        strongSelf->_reconnectScheduled = NO;
        if (strongSelf->_lastMessageID.length > 0 || strongSelf->_baselineDone) {
            [strongSelf openStream];
        } else {
            [strongSelf fetchFirstRun];
        }
    });
}

#pragma mark NSURLSessionDataDelegate (stream)

- (void)URLSession:(NSURLSession *)session dataTask:(NSURLSessionDataTask *)dataTask didReceiveResponse:(NSURLResponse *)response completionHandler:(void (^)(NSURLSessionResponseDisposition))completionHandler {
    if (session != _streamSession) {
        completionHandler(NSURLSessionResponseAllow);
        return;
    }
    NSInteger status = [response isKindOfClass:[NSHTTPURLResponse class]] ? ((NSHTTPURLResponse *)response).statusCode : 0;
    if (status != 200) {
        BASLog("stream HTTP %ld", (long)status);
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
        NSRange searchRange = NSMakeRange(0, _lineBuffer.length);
        NSRange newlineRange = [_lineBuffer rangeOfData:[NSData dataWithBytes:&newline length:1] options:0 range:searchRange];
        if (newlineRange.location == NSNotFound) break;

        NSData *lineData = [_lineBuffer subdataWithRange:NSMakeRange(0, newlineRange.location)];
        [_lineBuffer replaceBytesInRange:NSMakeRange(0, newlineRange.location + newlineRange.length) withBytes:NULL length:0];
        [self processLineData:lineData];
    }

    // Guard against a very long line without a newline.
    if (_lineBuffer.length > 2 * 1024 * 1024) {
        [_lineBuffer setLength:0];
    }
}

- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task didCompleteWithError:(NSError *)error {
    if (session != _streamSession) return;
    if (task != _streamTask) return;
    if (error) {
        BASLog("stream ended: %{public}@", error.localizedDescription);
    } else {
        BASLog("stream closed by server");
    }
    _streamTask = nil;
    [self scheduleRetry];
}

#pragma mark Message handling

- (NSArray<NSDictionary *> *)eventsFromData:(NSData *)data {
    NSMutableArray<NSDictionary *> *events = [NSMutableArray array];
    if (data.length == 0) return events;
    NSString *text = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
    if (text.length == 0) return events;
    for (NSString *line in [text componentsSeparatedByString:@"\n"]) {
        NSData *lineData = [line dataUsingEncoding:NSUTF8StringEncoding];
        if (lineData.length == 0) continue;
        id object = [NSJSONSerialization JSONObjectWithData:lineData options:0 error:NULL];
        if ([object isKindOfClass:[NSDictionary class]]) {
            [events addObject:(NSDictionary *)object];
        }
    }
    return events;
}

- (void)processLineData:(NSData *)lineData {
    if (lineData.length == 0) return;
    id object = nil;
    @try {
        object = [NSJSONSerialization JSONObjectWithData:lineData options:0 error:NULL];
    } @catch (NSException *exception) {
        return;
    }
    if (![object isKindOfClass:[NSDictionary class]]) return;

    NSDictionary *event = (NSDictionary *)object;
    NSString *eventType = [event[@"event"] isKindOfClass:[NSString class]] ? event[@"event"] : @"";
    if ([eventType isEqualToString:@"open"]) {
        BASLog("stream open");
        return;
    }
    if (![eventType isEqualToString:@"message"]) {
        return; // keepalive and other events
    }
    [self handleMessageEvent:event];
}

- (void)handleMessageEvent:(NSDictionary *)event {
    NSString *ntfyID = [event[@"id"] isKindOfClass:[NSString class]] ? event[@"id"] : nil;
    if (ntfyID.length == 0) return;
    if ([ntfyID isEqualToString:_lastMessageID] || [_seenMessageIDs containsObject:ntfyID]) {
        return; // already handled
    }

    // Mark the ntfy message as seen even if its payload is bad, so it never loops.
    [_seenMessageIDs addObject:ntfyID];
    [self rememberMessageID:ntfyID];

    NSString *message = [event[@"message"] isKindOfClass:[NSString class]] ? event[@"message"] : nil;
    if (message.length == 0) {
        BASLog("ignoring empty message %{public}@", ntfyID);
        return;
    }

    BuffyAskPrompt *prompt = [BuffyAskPrompt promptWithJSONData:[message dataUsingEncoding:NSUTF8StringEncoding]];
    if (!prompt) {
        BASLog("ignoring message %{public}@: prompt JSON is invalid", ntfyID);
        return;
    }
    if ([_shownPromptIDs containsObject:prompt.promptID]) {
        BASLog("skipping prompt %{public}@: already shown", prompt.promptID);
        return;
    }

    [self rememberPromptID:prompt.promptID];
    BASLog("new prompt %{public}@ with %lu option(s), input %d/%d", prompt.promptID, (unsigned long)prompt.options.count, prompt.inputSpecified ? 1 : 0, prompt.inputValue ? 1 : 0);
    [[BuffyAskAlertPresenter shared] presentPrompt:prompt];
}

- (void)rememberMessageID:(NSString *)messageID {
    if (messageID.length == 0) return;
    _lastMessageID = [messageID copy];
    if (_defaults) {
        [_defaults setObject:messageID forKey:kLastMessageIDKey];
        [_defaults synchronize];
    }
}

- (void)rememberPromptID:(NSString *)promptID {
    if (promptID.length == 0) return;
    if (![_shownPromptIDs containsObject:promptID]) {
        [_shownPromptIDs addObject:promptID];
    }
    while (_shownPromptIDs.count > kMaxRememberedPromptIDs) {
        [_shownPromptIDs removeObjectAtIndex:0];
    }
    if (_defaults) {
        [_defaults setObject:[_shownPromptIDs copy] forKey:kShownPromptIDsKey];
        [_defaults synchronize];
    }
}

#pragma mark Reply (option buttons, ntfy)

- (void)postReply:(NSString *)text {
    if (text.length == 0) return;
    NSString *urlString = [NSString stringWithFormat:@"%@/%@", kNTFYServerURL, kReplyTopic];
    NSURL *url = [NSURL URLWithString:urlString];
    if (!url) {
        BASLog("bad reply URL");
        return;
    }

    NSURLSession *session = _postSession;
    if (!session) {
        NSURLSessionConfiguration *config = [NSURLSessionConfiguration ephemeralSessionConfiguration];
        config.timeoutIntervalForRequest = 20.0;
        config.timeoutIntervalForResource = 30.0;
        session = [NSURLSession sessionWithConfiguration:config];
        _postSession = session;
    }

    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:20.0];
    request.HTTPMethod = @"POST";
    request.HTTPBody = [text dataUsingEncoding:NSUTF8StringEncoding];
    [request setValue:@"text/plain; charset=utf-8" forHTTPHeaderField:@"Content-Type"];
    [request setValue:kReplyTitle forHTTPHeaderField:@"Title"];

    NSURLSessionDataTask *task = [session dataTaskWithRequest:request completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        if (error) {
            BASLog("reply POST failed: %{public}@", error.localizedDescription);
            return;
        }
        NSInteger status = [response isKindOfClass:[NSHTTPURLResponse class]] ? ((NSHTTPURLResponse *)response).statusCode : 0;
        if (status < 200 || status >= 300) {
            BASLog("reply POST HTTP %ld", (long)status);
            return;
        }
        BASLog("reply POST ok: %{public}@", text);
    }];
    [task resume];
}

@end
