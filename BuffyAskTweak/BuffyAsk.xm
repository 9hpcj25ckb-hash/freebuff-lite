// BuffyAsk.xm
//
// Rootless SpringBoard tweak (Dopamine / ElleKit / MobileSubstrate).
// It listens on the ntfy.sh ask topic and shows a native UIAlertController
// alert on top of every app. The chosen option is posted back to the ntfy.sh
// reply topic.

#import <UIKit/UIKit.h>
#import <AudioToolbox/AudioToolbox.h>
#import <os/log.h>

// ---------------------------------------------------------------------------
// ntfy settings. Change these constants here if you ever need another topic.
// ---------------------------------------------------------------------------
static NSString * const kNTFYServerURL = @"https://ntfy.sh";
static NSString * const kAskTopic      = @"buffy_ask_nirabkc77";
static NSString * const kReplyTopic    = @"buffy_btw_nirabkc77";
static NSString * const kReplyTitle    = @"buffy popup answer";

// First lookup window when no last message id is stored yet.
static NSString * const kFirstRunSince = @"12h";

// ---------------------------------------------------------------------------
// Local storage and limits.
// ---------------------------------------------------------------------------
static NSString * const kDefaultsSuite     = @"com.nirab.buffyasktweak";
static NSString * const kLastMessageIDKey  = @"lastSeenNTFYMessageID";
static NSString * const kShownPromptIDsKey = @"shownPromptIDs";
static const NSUInteger kMaxRememberedPromptIDs = 50;
static const NSUInteger kMaxOptions = 4;

static os_log_t BuffyAskLog(void) {
    static os_log_t log;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        log = os_log_create("com.nirab.buffyasktweak", "BuffyAsk");
    });
    return log;
}

#define BASLog(fmt, ...) os_log(BuffyAskLog(), "[BuffyAsk] " fmt, ##__VA_ARGS__)

#pragma mark - Prompt model

@interface BuffyAskPrompt : NSObject
@property (nonatomic, copy, readonly) NSString *promptID;
@property (nonatomic, copy, readonly) NSString *title;
@property (nonatomic, copy, readonly) NSString *body;
@property (nonatomic, copy, readonly) NSArray<NSString *> *options;
@property (nonatomic, assign, readonly) BOOL sound;
+ (nullable instancetype)promptWithJSONData:(NSData *)data;
@end

@implementation BuffyAskPrompt

+ (nullable instancetype)promptWithJSONData:(NSData *)data {
    if (data.length == 0) return nil;

    id object = nil;
    @try {
        object = [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];
    } @catch (NSException *exception) {
        BASLog(@"prompt JSON exception: %{public}@", exception.reason ?: @"unknown");
        return nil;
    }
    if (![object isKindOfClass:[NSDictionary class]]) {
        BASLog(@"prompt JSON is not an object");
        return nil;
    }
    NSDictionary *json = (NSDictionary *)object;

    NSString *promptID = [json[@"id"] isKindOfClass:[NSString class]] ? json[@"id"] : nil;
    if (promptID.length == 0) {
        BASLog(@"prompt JSON has no id");
        return nil;
    }

    NSArray *rawOptions = [json[@"options"] isKindOfClass:[NSArray class]] ? json[@"options"] : nil;
    if (!rawOptions) {
        BASLog(@"prompt JSON has no options array");
        return nil;
    }
    NSMutableArray<NSString *> *options = [NSMutableArray array];
    for (id item in rawOptions) {
        if (![item isKindOfClass:[NSString class]]) continue;
        NSString *text = [(NSString *)item stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (text.length == 0) continue;
        [options addObject:text];
        if (options.count >= kMaxOptions) break;
    }
    if (options.count == 0) {
        BASLog(@"prompt JSON has no usable options");
        return nil;
    }

    BuffyAskPrompt *prompt = [[BuffyAskPrompt alloc] init];
    prompt->_promptID = [promptID copy];
    NSString *title = [json[@"title"] isKindOfClass:[NSString class]] ? json[@"title"] : @"";
    NSString *body = [json[@"body"] isKindOfClass:[NSString class]] ? json[@"body"] : @"";
    prompt->_title = [title copy];
    prompt->_body = [body copy];
    prompt->_options = [options copy];

    // Sound is on by default. Set "sound": false in the JSON to turn it off.
    BOOL sound = YES;
    if ([json[@"sound"] isKindOfClass:[NSNumber class]]) {
        sound = [json[@"sound"] boolValue];
    }
    prompt->_sound = sound;
    return prompt;
}

@end

#pragma mark - Alert controller subclass

// A private subclass lets the alert button labels wrap over several lines.
@interface BuffyAskAlertController : UIAlertController
@end
@implementation BuffyAskAlertController
@end

#pragma mark - ntfy listener interface

@interface BuffyAskListener : NSObject <NSURLSessionDataDelegate>
+ (instancetype)shared;
- (void)start;
- (void)postReply:(NSString *)text;
@end

#pragma mark - Alert presenter

@interface BuffyAskAlertPresenter : NSObject
+ (instancetype)shared;
- (void)presentPrompt:(BuffyAskPrompt *)prompt;
@end

@implementation BuffyAskAlertPresenter {
    UIWindow *_alertWindow;
    UIViewController *_rootViewController;
    UIAlertController *_alertController;
    NSMutableArray<BuffyAskPrompt *> *_queue;
    BOOL _showing;
}

+ (instancetype)shared {
    static BuffyAskAlertPresenter *shared;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[BuffyAskAlertPresenter alloc] init];
    });
    return shared;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _queue = [NSMutableArray array];
    }
    return self;
}

- (void)presentPrompt:(BuffyAskPrompt *)prompt {
    if (!prompt) return;
    if (![NSThread isMainThread]) {
        __weak typeof(self) weakSelf = self;
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf presentPrompt:prompt];
        });
        return;
    }
    [_queue addObject:prompt];
    [self showNextPromptIfIdle];
}

- (void)showNextPromptIfIdle {
    if (_showing || _queue.count == 0) return;

    BuffyAskPrompt *prompt = _queue.firstObject;
    [_queue removeObjectAtIndex:0];
    _showing = YES;

    if (prompt.sound) {
        AudioServicesPlaySystemSound(1007);
        AudioServicesPlaySystemSound(kSystemSoundID_Vibrate);
    }

    UIWindow *window = [self createAlertWindow];
    if (!window) {
        BASLog(@"no window available for alert");
        [self finishCurrentAlert];
        return;
    }

    NSString *title = prompt.title.length > 0 ? prompt.title : @"Buffy asks";
    NSString *message = prompt.body.length > 0 ? prompt.body : nil;
    BuffyAskAlertController *alert = [BuffyAskAlertController alertControllerWithTitle:title
                                                                               message:message
                                                                        preferredStyle:UIAlertControllerStyleAlert];

    __weak typeof(self) weakSelf = self;
    [prompt.options enumerateObjectsUsingBlock:^(NSString *option, NSUInteger idx, BOOL *stop) {
        NSInteger choiceIndex = (NSInteger)idx + 1;
        UIAlertAction *action = [UIAlertAction actionWithTitle:option style:UIAlertActionStyleDefault handler:^(UIAlertAction *alertAction) {
            __strong typeof(weakSelf) strongSelf = weakSelf;
            if (!strongSelf) return;
            [strongSelf sendChoiceForPrompt:prompt index:choiceIndex label:option];
        }];
        [alert addAction:action];
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:^(UIAlertAction *alertAction) {
        BASLog(@"prompt %{public}@ cancelled", prompt.promptID);
        __strong typeof(weakSelf) strongSelf = weakSelf;
        [strongSelf finishCurrentAlert];
    }]];

    _alertController = alert;

    // Let the new window finish its layout before presenting.
    dispatch_async(dispatch_get_main_queue(), ^{
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf || strongSelf->_alertController != alert) return;
        UIViewController *presenter = strongSelf->_rootViewController;
        if (!presenter || presenter.presentedViewController != nil) {
            BASLog(@"alert presenter is not ready");
            [strongSelf finishCurrentAlert];
            return;
        }
        @try {
            [presenter presentViewController:alert animated:YES completion:nil];
            BASLog(@"alert shown for prompt %{public}@", prompt.promptID);
        } @catch (NSException *exception) {
            BASLog(@"alert presentation failed: %{public}@", exception.reason ?: @"unknown");
            [strongSelf finishCurrentAlert];
        }
    });
}

- (UIWindow *)createAlertWindow {
    if (_alertWindow) {
        _alertWindow.hidden = YES;
        _alertWindow = nil;
        _rootViewController = nil;
    }

    UIWindowScene *windowScene = nil;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:[UIWindowScene class]]) continue;
        if (scene.activationState == UISceneActivationStateForegroundActive) {
            windowScene = (UIWindowScene *)scene;
            break;
        }
        if (!windowScene) windowScene = (UIWindowScene *)scene;
    }

    UIWindow *window = nil;
    @try {
        if (windowScene) {
            window = [[UIWindow alloc] initWithWindowScene:windowScene];
            window.frame = windowScene.coordinateSpace.bounds;
        } else {
            window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
        }
        window.windowLevel = UIWindowLevelAlert + 100.0;
        window.backgroundColor = [UIColor clearColor];
        window.opaque = NO;

        UIViewController *root = [[UIViewController alloc] init];
        root.view.backgroundColor = [UIColor clearColor];
        window.rootViewController = root;

        _alertWindow = window;
        _rootViewController = root;
        [window makeKeyAndVisible];
        return window;
    } @catch (NSException *exception) {
        BASLog(@"alert window creation failed: %{public}@", exception.reason ?: @"unknown");
        window.hidden = YES;
        _alertWindow = nil;
        _rootViewController = nil;
        return nil;
    }
}

- (void)sendChoiceForPrompt:(BuffyAskPrompt *)prompt index:(NSInteger)index label:(NSString *)label {
    BASLog(@"option picked for %{public}@: %ld", prompt.promptID, (long)index);
    NSString *text = [NSString stringWithFormat:@"choice: %ld: %@", (long)index, label ?: @""];
    [[BuffyAskListener shared] postReply:text];
    [self finishCurrentAlert];
}

- (void)finishCurrentAlert {
    if (![NSThread isMainThread]) {
        __weak typeof(self) weakSelf = self;
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf finishCurrentAlert];
        });
        return;
    }

    UIWindow *window = _alertWindow;
    UIViewController *root = _rootViewController;
    _alertWindow = nil;
    _rootViewController = nil;
    _alertController = nil;
    if (window) {
        [root dismissViewControllerAnimated:NO completion:nil];
        window.hidden = YES;
    }
    _showing = NO;
    [self showNextPromptIfIdle];
}

@end

#pragma mark - ntfy listener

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
        BASLog(@"defaults load failed: %{public}@", exception.reason ?: @"unknown");
        _defaults = nil;
        _shownPromptIDs = [NSMutableArray array];
    }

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

    if (_lastMessageID.length > 0) {
        BASLog(@"starting, resuming after %{public}@", _lastMessageID);
        [self openStream];
    } else {
        BASLog(@"starting, no saved message id, first-run lookup");
        [self fetchFirstRun];
    }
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
    NSString *urlString = [NSString stringWithFormat:@"%@/%@/json?poll=1&since=%@", kNTFYServerURL, kAskTopic, kFirstRunSince];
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
                BASLog(@"first-run lookup failed: %{public}@", error.localizedDescription);
                [strongSelf scheduleRetry];
                return;
            }
            NSInteger status = [response isKindOfClass:[NSHTTPURLResponse class]] ? ((NSHTTPURLResponse *)response).statusCode : 0;
            if (status < 200 || status >= 300) {
                BASLog(@"first-run lookup HTTP %ld", (long)status);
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
            BASLog(@"first-run lookup done, newest id %{public}@", strongSelf->_lastMessageID ?: @"none");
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

    NSString *since = _lastMessageID.length > 0 ? _lastMessageID : @"none";
    NSString *urlString = [NSString stringWithFormat:@"%@/%@/json?since=%@", kNTFYServerURL, kAskTopic, since];
    NSURL *url = [NSURL URLWithString:urlString];
    if (!url) {
        BASLog(@"bad stream URL");
        [self scheduleRetry];
        return;
    }

    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:120.0];
    [request setValue:@"application/x-ndjson" forHTTPHeaderField:@"Accept"];
    [request setValue:@"no-cache" forHTTPHeaderField:@"Cache-Control"];

    NSURLSessionDataTask *task = [_streamSession dataTaskWithRequest:request];
    _streamTask = task;
    BASLog(@"listening on %{public}@ since %{public}@", kAskTopic, since);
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
    BASLog(@"retrying in %.0f seconds", delay);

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
        BASLog(@"stream HTTP %ld", (long)status);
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
        BASLog(@"stream ended: %{public}@", error.localizedDescription);
    } else {
        BASLog(@"stream closed by server");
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
        BASLog(@"stream open");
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
        BASLog(@"ignoring empty message %{public}@", ntfyID);
        return;
    }

    BuffyAskPrompt *prompt = [BuffyAskPrompt promptWithJSONData:[message dataUsingEncoding:NSUTF8StringEncoding]];
    if (!prompt) {
        BASLog(@"ignoring message %{public}@: prompt JSON is invalid", ntfyID);
        return;
    }
    if ([_shownPromptIDs containsObject:prompt.promptID]) {
        BASLog(@"skipping prompt %{public}@: already shown", prompt.promptID);
        return;
    }

    [self rememberPromptID:prompt.promptID];
    BASLog(@"new prompt %{public}@ with %lu option(s)", prompt.promptID, (unsigned long)prompt.options.count);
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

#pragma mark Reply

- (void)postReply:(NSString *)text {
    if (text.length == 0) return;
    NSString *urlString = [NSString stringWithFormat:@"%@/%@", kNTFYServerURL, kReplyTopic];
    NSURL *url = [NSURL URLWithString:urlString];
    if (!url) {
        BASLog(@"bad reply URL");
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
            BASLog(@"reply POST failed: %{public}@", error.localizedDescription);
            return;
        }
        NSInteger status = [response isKindOfClass:[NSHTTPURLResponse class]] ? ((NSHTTPURLResponse *)response).statusCode : 0;
        if (status < 200 || status >= 300) {
            BASLog(@"reply POST HTTP %ld", (long)status);
            return;
        }
        BASLog(@"reply POST ok: %{public}@", text);
    }];
    [task resume];
}

@end

#pragma mark - Tweak entry point

%ctor {
    @autoreleasepool {
        dispatch_async(dispatch_get_main_queue(), ^{
            @try {
                // Let the action button titles wrap over several lines.
                UILabel *alertLabel = [UILabel appearanceWhenContainedInInstancesOf:@[UIAlertController.class]];
                alertLabel.numberOfLines = 0;
                alertLabel.lineBreakMode = NSLineBreakByWordWrapping;
            } @catch (NSException *exception) {
                BASLog(@"label appearance setup failed: %{public}@", exception.reason ?: @"unknown");
            }
            BASLog(@"loaded");
            [[BuffyAskListener shared] start];
        });
    }
}
