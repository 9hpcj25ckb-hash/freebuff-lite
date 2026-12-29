// BuffyAsk.xm  (v2.2)
//
// Rootless SpringBoard tweak (Dopamine / ElleKit / MobileSubstrate).
// It listens on the ntfy.sh prompt topic and shows a native UIAlertController
// alert on top of every app. The popup has the option buttons from the prompt,
// and an optional "Type your own reply" text field.
//   - Option buttons post back to the ntfy.sh reply topic (as in v1).
//   - Typed replies and messages from the compose screen (Settings > BuffyAsk)
//     create an issue in the GitHub repo set in Settings, which wakes Buffy.
//   - App hijack (v2.2): chosen apps do not open; SpringBoard shows the
//     BuffyAsk settings screen instead (see BuffyAskHijack.inc).
//
// Settings are shared with the preference bundle through the NSUserDefaults
// suite "com.nirab.buffyasktweak".

#import <UIKit/UIKit.h>
#import <AudioToolbox/AudioToolbox.h>
#import <os/log.h>

// ---------------------------------------------------------------------------
// ntfy settings. The prompt topic can be changed in Settings > BuffyAsk.
// ---------------------------------------------------------------------------
static NSString * const kNTFYServerURL      = @"https://ntfy.sh";
static NSString * const kDefaultAskTopic    = @"buffy_ask_nirabkc77";
static NSString * const kReplyTopic         = @"buffy_btw_nirabkc77";
static NSString * const kReplyTitle         = @"buffy popup answer";

// First lookup window when no last message id is stored yet.
static NSString * const kFirstRunSince      = @"12h";

// ---------------------------------------------------------------------------
// GitHub route (creates issues in pt-inbox, which wakes Buffy).
// ---------------------------------------------------------------------------
static NSString * const kGitHubAPIBase        = @"https://api.github.com";
static NSString * const kDefaultGitHubOwner   = @"9hpcj25ckb-hash";
static NSString * const kDefaultGitHubRepo    = @"pt-inbox";

// Preference keys (written by the BuffyAsk settings bundle).
static NSString * const kPrefGitHubToken      = @"githubToken";
static NSString * const kPrefGitHubOwner      = @"githubOwner";
static NSString * const kPrefGitHubRepo       = @"githubRepo";
static NSString * const kPrefPromptTopic      = @"ntfyPromptTopic";
static NSString * const kPrefShowReplyBox     = @"showReplyBox";

// ---------------------------------------------------------------------------
// Local storage and limits.
// ---------------------------------------------------------------------------
static NSString * const kDefaultsSuite     = @"com.nirab.buffyasktweak";
static NSString * const kLastMessageIDKey  = @"lastSeenNTFYMessageID";
static NSString * const kShownPromptIDsKey = @"shownPromptIDs";
static const NSUInteger kMaxRememberedPromptIDs = 50;
static const NSUInteger kMaxOptions = 4;
static const NSUInteger kMaxTitleChars = 40;

static os_log_t BuffyAskLog(void) {
    static os_log_t log;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        log = os_log_create("com.nirab.buffyasktweak", "BuffyAsk");
    });
    return log;
}

#define BASLog(fmt, ...) os_log(BuffyAskLog(), "[BuffyAsk] " fmt, ##__VA_ARGS__)

#pragma mark - Small helpers

static NSString *BATrimmedString(id value) {
    if (![value isKindOfClass:[NSString class]]) return nil;
    return [(NSString *)value stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
}

// First line of an issue body: "from: pt reply <id>" or "from: pt compose".
static NSString *BAGitHubIssueBody(NSString *fromLine, NSString *text, NSArray<NSString *> *mediaURLs) {
    NSMutableString *body = [NSMutableString stringWithString:fromLine ?: @"from: pt compose"];
    NSString *trimmed = BATrimmedString(text);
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

// Short issue title: "pt: <first 40 chars>".
static NSString *BAGitHubIssueTitle(NSString *text, NSString *fallback) {
    NSString *flat = BATrimmedString(text) ?: @"";
    flat = [flat stringByReplacingOccurrencesOfString:@"\r" withString:@" "];
    flat = [flat stringByReplacingOccurrencesOfString:@"\n" withString:@" "];
    flat = [flat stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (flat.length == 0) flat = fallback.length > 0 ? fallback : @"message";
    if (flat.length > kMaxTitleChars) {
        NSRange range = [flat rangeOfComposedCharacterSequencesForRange:NSMakeRange(0, kMaxTitleChars)];
        flat = [flat substringWithRange:range];
    }
    return [@"pt: " stringByAppendingString:flat];
}

#pragma mark - Settings (written by the BuffyAsk settings bundle)

@interface BuffyAskSettings : NSObject
@property (nonatomic, copy) NSString *githubToken;
@property (nonatomic, copy) NSString *githubOwner;
@property (nonatomic, copy) NSString *githubRepo;
@property (nonatomic, copy) NSString *promptTopic;
@property (nonatomic, assign) BOOL showReplyBox;
+ (instancetype)current;
@end

@implementation BuffyAskSettings

+ (instancetype)current {
    BuffyAskSettings *settings = [[BuffyAskSettings alloc] init];
    settings.githubToken = @"";
    settings.githubOwner = kDefaultGitHubOwner;
    settings.githubRepo = kDefaultGitHubRepo;
    settings.promptTopic = kDefaultAskTopic;
    settings.showReplyBox = YES;
    @try {
        NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:kDefaultsSuite];
        NSString *token = BATrimmedString([defaults stringForKey:kPrefGitHubToken]);
        if (token.length > 0) settings.githubToken = token;
        NSString *owner = BATrimmedString([defaults stringForKey:kPrefGitHubOwner]);
        if (owner.length > 0) settings.githubOwner = owner;
        NSString *repo = BATrimmedString([defaults stringForKey:kPrefGitHubRepo]);
        if (repo.length > 0) settings.githubRepo = repo;
        NSString *topic = BATrimmedString([defaults stringForKey:kPrefPromptTopic]);
        if (topic.length > 0) settings.promptTopic = topic;
        id stored = [defaults objectForKey:kPrefShowReplyBox];
        if ([stored isKindOfClass:[NSNumber class]]) {
            settings.showReplyBox = [(NSNumber *)stored boolValue];
        }
    } @catch (NSException *exception) {
        BASLog("settings read failed: %{public}@", exception.reason ?: @"unknown");
    }
    return settings;
}

@end

#pragma mark - GitHub issue helper

typedef void (^BAGitHubCompletion)(BOOL ok, NSString *issueURL, NSString *errorMessage);

static NSURLSession *BAGitHubSession(void) {
    static NSURLSession *session;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        NSURLSessionConfiguration *config = [NSURLSessionConfiguration ephemeralSessionConfiguration];
        config.timeoutIntervalForRequest = 20.0;
        config.timeoutIntervalForResource = 30.0;
        session = [NSURLSession sessionWithConfiguration:config];
    });
    return session;
}

// POST https://api.github.com/repos/{owner}/{repo}/issues with {title, body}.
static void BAGitHubCreateIssue(NSString *token, NSString *owner, NSString *repo, NSString *title, NSString *body, BAGitHubCompletion completion) {
    if (completion) {
        if (token.length == 0) {
            completion(NO, nil, @"No GitHub token. Open Settings > BuffyAsk and add one.");
            return;
        }
        NSString *urlString = [NSString stringWithFormat:@"%@/repos/%@/%@/issues", kGitHubAPIBase, owner, repo];
        NSURL *url = [NSURL URLWithString:urlString];
        if (!url) {
            completion(NO, nil, @"Bad GitHub repo setting.");
            return;
        }
        NSDictionary *payload = @{ @"title": title ?: @"pt: message", @"body": body ?: @"" };
        NSError *jsonError = nil;
        NSData *jsonData = [NSJSONSerialization dataWithJSONObject:payload options:0 error:&jsonError];
        if (!jsonData) {
            completion(NO, nil, @"Could not build the issue body.");
            return;
        }
        NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:20.0];
        request.HTTPMethod = @"POST";
        request.HTTPBody = jsonData;
        [request setValue:[@"Bearer " stringByAppendingString:token] forHTTPHeaderField:@"Authorization"];
        [request setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
        [request setValue:@"application/vnd.github+json" forHTTPHeaderField:@"Accept"];
        [request setValue:@"2022-11-28" forHTTPHeaderField:@"X-GitHub-Api-Version"];
        [request setValue:@"BuffyAsk" forHTTPHeaderField:@"User-Agent"];

        NSURLSessionDataTask *task = [BAGitHubSession() dataTaskWithRequest:request completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
            if (error) {
                completion(NO, nil, error.localizedDescription ?: @"Network error");
                return;
            }
            NSInteger status = [response isKindOfClass:[NSHTTPURLResponse class]] ? ((NSHTTPURLResponse *)response).statusCode : 0;
            NSDictionary *json = nil;
            if (data.length > 0) {
                id object = [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];
                if ([object isKindOfClass:[NSDictionary class]]) json = (NSDictionary *)object;
            }
            if (status >= 200 && status < 300) {
                NSString *htmlURL = [json[@"html_url"] isKindOfClass:[NSString class]] ? json[@"html_url"] : nil;
                completion(YES, htmlURL, nil);
                return;
            }
            NSString *message = [json[@"message"] isKindOfClass:[NSString class]] ? json[@"message"] : nil;
            NSString *detail = message.length > 0 ? [NSString stringWithFormat:@"GitHub HTTP %ld: %@", (long)status, message] : [NSString stringWithFormat:@"GitHub HTTP %ld", (long)status];
            completion(NO, nil, detail);
        }];
        [task resume];
    }
}

#pragma mark - Prompt model

@interface BuffyAskPrompt : NSObject
@property (nonatomic, copy, readonly) NSString *promptID;
@property (nonatomic, copy, readonly) NSString *title;
@property (nonatomic, copy, readonly) NSString *body;
@property (nonatomic, copy, readonly) NSArray<NSString *> *options;
@property (nonatomic, assign, readonly) BOOL sound;
// "input" in the prompt JSON. When the key is missing, the Settings switch decides.
@property (nonatomic, assign, readonly) BOOL inputSpecified;
@property (nonatomic, assign, readonly) BOOL inputValue;
+ (nullable instancetype)promptWithJSONData:(NSData *)data;
@end

@implementation BuffyAskPrompt

+ (nullable instancetype)promptWithJSONData:(NSData *)data {
    if (data.length == 0) return nil;

    id object = nil;
    @try {
        object = [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];
    } @catch (NSException *exception) {
        BASLog("prompt JSON exception: %{public}@", exception.reason ?: @"unknown");
        return nil;
    }
    if (![object isKindOfClass:[NSDictionary class]]) {
        BASLog("prompt JSON is not an object");
        return nil;
    }
    NSDictionary *json = (NSDictionary *)object;

    NSString *promptID = [json[@"id"] isKindOfClass:[NSString class]] ? json[@"id"] : nil;
    if (promptID.length == 0) {
        BASLog("prompt JSON has no id");
        return nil;
    }

    BOOL inputSpecified = NO;
    BOOL inputValue = NO;
    if ([json[@"input"] isKindOfClass:[NSNumber class]]) {
        inputSpecified = YES;
        inputValue = [(NSNumber *)json[@"input"] boolValue];
    }

    NSArray *rawOptions = [json[@"options"] isKindOfClass:[NSArray class]] ? json[@"options"] : nil;
    NSMutableArray<NSString *> *options = [NSMutableArray array];
    for (id item in rawOptions) {
        if (![item isKindOfClass:[NSString class]]) continue;
        NSString *text = BATrimmedString(item);
        if (text.length == 0) continue;
        [options addObject:text];
        if (options.count >= kMaxOptions) break;
    }

    // A prompt needs option buttons, a reply box, or both.
    if (options.count == 0 && !inputValue) {
        BASLog("prompt JSON has no usable options and no reply box");
        return nil;
    }

    BuffyAskPrompt *prompt = [[BuffyAskPrompt alloc] init];
    prompt->_promptID = [promptID copy];
    NSString *title = [json[@"title"] isKindOfClass:[NSString class]] ? json[@"title"] : @"";
    NSString *body = [json[@"body"] isKindOfClass:[NSString class]] ? json[@"body"] : @"";
    prompt->_title = [title copy];
    prompt->_body = [body copy];
    prompt->_options = [options copy];
    prompt->_inputSpecified = inputSpecified;
    prompt->_inputValue = inputValue;

    // Sound is on by default. Set "sound": false in the JSON to turn it off.
    BOOL sound = YES;
    if ([json[@"sound"] isKindOfClass:[NSNumber class]]) {
        sound = [(NSNumber *)json[@"sound"] boolValue];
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
    UITextField *_replyField;
    UIAlertAction *_sendAction;
    NSMutableArray<BuffyAskPrompt *> *_queue;
    BOOL _showing;
    UIWindow *_noticeWindow;
    UIViewController *_noticeRootViewController;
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

    UIViewController *root = nil;
    UIWindow *window = [self createWindowAtLevel:(UIWindowLevelAlert + 100.0) root:&root];
    if (!window || !root) {
        BASLog("no window available for alert");
        [self finishCurrentAlert];
        return;
    }
    _alertWindow = window;
    _rootViewController = root;

    NSString *title = prompt.title.length > 0 ? prompt.title : @"Buffy asks";
    NSString *message = prompt.body.length > 0 ? prompt.body : nil;
    BuffyAskAlertController *alert = [BuffyAskAlertController alertControllerWithTitle:title
                                                                               message:message
                                                                        preferredStyle:UIAlertControllerStyleAlert];

    BuffyAskSettings *settings = [BuffyAskSettings current];
    BOOL showReplyBox = prompt.inputSpecified ? prompt.inputValue : settings.showReplyBox;

    __weak typeof(self) weakSelf = self;
    if (showReplyBox) {
        [alert addTextFieldWithConfigurationHandler:^(UITextField *textField) {
            BuffyAskAlertPresenter *strongSelf = weakSelf;
            textField.placeholder = @"Type your own reply...";
            textField.autocapitalizationType = UITextAutocapitalizationTypeSentences;
            textField.returnKeyType = UIReturnKeySend;
            textField.clearButtonMode = UITextFieldViewModeWhileEditing;
            textField.enablesReturnKeyAutomatically = YES;
            if (strongSelf) strongSelf->_replyField = textField;
        }];
    }

    [prompt.options enumerateObjectsUsingBlock:^(NSString *option, NSUInteger idx, BOOL *stop) {
        NSInteger choiceIndex = (NSInteger)idx + 1;
        UIAlertAction *action = [UIAlertAction actionWithTitle:option style:UIAlertActionStyleDefault handler:^(UIAlertAction *alertAction) {
            __strong typeof(weakSelf) strongSelf = weakSelf;
            if (!strongSelf) return;
            [strongSelf sendChoiceForPrompt:prompt index:choiceIndex label:option];
        }];
        [alert addAction:action];
    }];

    if (showReplyBox) {
        UIAlertAction *send = [UIAlertAction actionWithTitle:@"Send" style:UIAlertActionStyleDefault handler:^(UIAlertAction *alertAction) {
            __strong typeof(weakSelf) strongSelf = weakSelf;
            if (!strongSelf) return;
            NSString *text = BATrimmedString(strongSelf->_replyField.text);
            if (text.length == 0) {
                [strongSelf finishCurrentAlert];
                return;
            }
            [strongSelf sendTypedReply:text forPrompt:prompt];
        }];
        send.enabled = NO;
        _sendAction = send;
        [alert addAction:send];
    }

    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:^(UIAlertAction *alertAction) {
        BASLog("prompt %{public}@ cancelled", prompt.promptID);
        __strong typeof(weakSelf) strongSelf = weakSelf;
        [strongSelf finishCurrentAlert];
    }]];

    _alertController = alert;
    if (showReplyBox && _replyField) {
        [[NSNotificationCenter defaultCenter] addObserver:self
                                                 selector:@selector(replyFieldChanged:)
                                                     name:UITextFieldTextDidChangeNotification
                                                   object:_replyField];
    }

    // Let the new window finish its layout before presenting.
    dispatch_async(dispatch_get_main_queue(), ^{
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf || strongSelf->_alertController != alert) return;
        UIViewController *presenter = strongSelf->_rootViewController;
        if (!presenter || presenter.presentedViewController != nil) {
            BASLog("alert presenter is not ready");
            [strongSelf finishCurrentAlert];
            return;
        }
        @try {
            [presenter presentViewController:alert animated:YES completion:nil];
            BASLog("alert shown for prompt %{public}@ (reply box %d)", prompt.promptID, showReplyBox ? 1 : 0);
        } @catch (NSException *exception) {
            BASLog("alert presentation failed: %{public}@", exception.reason ?: @"unknown");
            [strongSelf finishCurrentAlert];
        }
    });
}

- (void)replyFieldChanged:(NSNotification *)notification {
    UITextField *field = [notification.object isKindOfClass:[UITextField class]] ? notification.object : nil;
    if (!field || field != _replyField) return;
    _sendAction.enabled = (BATrimmedString(field.text).length > 0);
}

// Makes a transparent full-size window at the given level and returns it with its root.
- (UIWindow *)createWindowAtLevel:(CGFloat)level root:(UIViewController *__strong *)outRoot {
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
        window.windowLevel = level;
        window.backgroundColor = [UIColor clearColor];
        window.opaque = NO;

        UIViewController *root = [[UIViewController alloc] init];
        root.view.backgroundColor = [UIColor clearColor];
        window.rootViewController = root;

        if (outRoot) *outRoot = root;
        [window makeKeyAndVisible];
        return window;
    } @catch (NSException *exception) {
        BASLog("alert window creation failed: %{public}@", exception.reason ?: @"unknown");
        window.hidden = YES;
        return nil;
    }
}

- (void)sendChoiceForPrompt:(BuffyAskPrompt *)prompt index:(NSInteger)index label:(NSString *)label {
    BASLog("option picked for %{public}@: %ld", prompt.promptID, (long)index);
    NSString *text = [NSString stringWithFormat:@"choice: %ld: %@", (long)index, label ?: @""];
    [[BuffyAskListener shared] postReply:text];
    [self finishCurrentAlert];
}

// Typed reply: creates a GitHub issue "from: pt reply <id>" in the repo from Settings.
- (void)sendTypedReply:(NSString *)text forPrompt:(BuffyAskPrompt *)prompt {
    BASLog("typed reply for %{public}@ (%lu chars)", prompt.promptID, (unsigned long)text.length);
    [self finishCurrentAlert];

    BuffyAskSettings *settings = [BuffyAskSettings current];
    if (settings.githubToken.length == 0) {
        [self presentNoticeWithTitle:@"Not sent" message:@"Add a GitHub token in Settings > BuffyAsk, then try again."];
        return;
    }
    NSString *fromLine = [NSString stringWithFormat:@"from: pt reply %@", prompt.promptID ?: @""];
    NSString *title = BAGitHubIssueTitle(text, @"reply");
    NSString *body = BAGitHubIssueBody(fromLine, text, nil);
    __weak typeof(self) weakSelf = self;
    BAGitHubCreateIssue(settings.githubToken, settings.githubOwner, settings.githubRepo, title, body, ^(BOOL ok, NSString *issueURL, NSString *errorMessage) {
        dispatch_async(dispatch_get_main_queue(), ^{
            BuffyAskAlertPresenter *strongSelf = weakSelf;
            if (!strongSelf) return;
            if (ok) {
                BASLog("typed reply sent as issue %{public}@", issueURL ?: @"(no url)");
            } else {
                BASLog("typed reply failed: %{public}@", errorMessage ?: @"unknown");
                [strongSelf presentNoticeWithTitle:@"Send failed" message:errorMessage ?: @"Unknown error"];
            }
        });
    });
}

// Small alert used for send errors (its window sits just under prompt windows).
- (void)presentNoticeWithTitle:(NSString *)title message:(NSString *)message {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (self->_noticeWindow) {
            self->_noticeWindow.hidden = YES;
            self->_noticeWindow = nil;
            self->_noticeRootViewController = nil;
        }
        UIViewController *root = nil;
        UIWindow *window = [self createWindowAtLevel:(UIWindowLevelAlert + 50.0) root:&root];
        if (!window || !root) return;
        self->_noticeWindow = window;
        self->_noticeRootViewController = root;

        UIAlertController *notice = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
        __weak typeof(self) weakSelf = self;
        [notice addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:^(UIAlertAction *action) {
            dispatch_async(dispatch_get_main_queue(), ^{
                BuffyAskAlertPresenter *strongSelf = weakSelf;
                if (!strongSelf) return;
                if (strongSelf->_noticeWindow == window) {
                    strongSelf->_noticeWindow.hidden = YES;
                    strongSelf->_noticeWindow = nil;
                    strongSelf->_noticeRootViewController = nil;
                }
            });
        }]];
        [root presentViewController:notice animated:YES completion:nil];
    });
}

- (void)finishCurrentAlert {
    if (![NSThread isMainThread]) {
        __weak typeof(self) weakSelf = self;
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf finishCurrentAlert];
        });
        return;
    }

    if (_replyField) {
        [[NSNotificationCenter defaultCenter] removeObserver:self name:UITextFieldTextDidChangeNotification object:_replyField];
    }
    _replyField = nil;
    _sendAction = nil;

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

#include "BuffyAskListener.inc"
#include "BuffyAskHijack.inc"

#pragma mark - App hijack hooks

// Every hook calls the same decision function (BAHijackInterceptLaunch). It is
// safe when more than one of them fires for one tap: the menu opens once and
// later calls are blocked while it is on screen. When the menu cannot be shown
// the decision returns NO and %orig runs, so the app opens normally.

@interface NSObject (BuffyAskHijackBundleID)
- (NSString *)bundleIdentifier;
@end

%hook SBUIController
// Main entry for an app icon tap (home screen, folders, App Library): iOS 11-17.
- (void)activateApplication:(id)application fromIcon:(id)fromIcon location:(long long)location activationSettings:(id)activationSettings actions:(id)actions {
    NSString *bundleID = nil;
    @try {
        if ([application respondsToSelector:@selector(bundleIdentifier)]) {
            bundleID = [application bundleIdentifier];
        }
    } @catch (NSException *exception) {
        bundleID = nil;
    }
    if (BAHijackInterceptLaunch(bundleID)) return;
    %orig;
}
%end

%hook SBApplication
// Icon launch delegate: return NO to cancel the launch.
- (bool)icon:(id)icon launchFromLocation:(id)location context:(id)context {
    id app = (id)self;
    NSString *bundleID = nil;
    @try {
        if ([app respondsToSelector:@selector(bundleIdentifier)]) {
            bundleID = [app bundleIdentifier];
        }
    } @catch (NSException *exception) {
        bundleID = nil;
    }
    if (BAHijackInterceptLaunch(bundleID)) return NO;
    return %orig;
}

// App-level launch entry (also reached from Spotlight and widget launches).
- (void)launchFromIcon:(id)icon location:(id)location context:(id)context {
    id app = (id)self;
    NSString *bundleID = nil;
    @try {
        if ([app respondsToSelector:@selector(bundleIdentifier)]) {
            bundleID = [app bundleIdentifier];
        }
    } @catch (NSException *exception) {
        bundleID = nil;
    }
    if (BAHijackInterceptLaunch(bundleID)) return;
    %orig;
}
%end

%hook SpringBoard
// Programmatic and URL launches: launchApplicationWithIdentifier:suspended:.
- (bool)launchApplicationWithIdentifier:(id)identifier suspended:(bool)suspended {
    NSString *bundleID = [identifier isKindOfClass:[NSString class]] ? (NSString *)identifier : nil;
    if (BAHijackInterceptLaunch(bundleID)) return NO;
    return %orig;
}
%end

#pragma mark - Tweak entry point

%ctor {
    @autoreleasepool {
        dispatch_async(dispatch_get_main_queue(), ^{
            @try {
                // Let the action button titles wrap over several lines.
                UILabel *alertLabel = [UILabel appearanceWhenContainedInInstancesOfClasses:@[UIAlertController.class]];
                alertLabel.numberOfLines = 0;
                alertLabel.lineBreakMode = NSLineBreakByWordWrapping;
            } @catch (NSException *exception) {
                BASLog("label appearance setup failed: %{public}@", exception.reason ?: @"unknown");
            }
            BASLog("loaded");
            BAHijackSetup();
            [[BuffyAskListener shared] start];
        });
    }
}
