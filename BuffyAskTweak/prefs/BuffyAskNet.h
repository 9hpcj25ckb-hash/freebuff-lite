// BuffyAskNet.h
// GitHub issue creation, GitHub connection test and free media hosting
// (litterbox.catbox.moe with fallback to catbox.moe) for the BuffyAsk settings bundle.

#import <Foundation/Foundation.h>

// Defaults shared with the SpringBoard tweak (NSUserDefaults suite).
#define BA_DEFAULTS_SUITE        @"com.nirab.buffyasktweak"
#define BA_DEFAULT_GITHUB_OWNER  @"9hpcj25ckb-hash"
#define BA_DEFAULT_GITHUB_REPO   @"pt-inbox"
#define BA_DEFAULT_PROMPT_TOPIC  @"buffy_ask_nirabkc77"

// Preference keys.
#define BA_PREF_GITHUB_TOKEN     @"githubToken"
#define BA_PREF_GITHUB_OWNER     @"githubOwner"
#define BA_PREF_GITHUB_REPO      @"githubRepo"
#define BA_PREF_PROMPT_TOPIC     @"ntfyPromptTopic"
#define BA_PREF_SHOW_REPLY_BOX   @"showReplyBox"
#define BA_PREF_HIJACK_ENABLED   @"hijackEnabled"
#define BA_PREF_HIJACKED_APPS    @"hijackedBundleIDs"

// Media host limits (bytes).
#define BA_LITTERBOX_MAX_BYTES   (1024ULL * 1024ULL * 1024ULL)   // 1 GB, 72h expiry
#define BA_CATBOX_MAX_BYTES      (200ULL * 1024ULL * 1024ULL)    // 200 MB, permanent

typedef void (^BAGitHubCompletion)(BOOL ok, NSString *issueURL, NSString *errorMessage);
typedef void (^BAUploadCompletion)(BOOL ok, NSString *url, BOOL permanent, NSString *errorMessage);

// "from: pt reply <id>" or "from: pt compose", then the text, then one
// "media: <url>" line per uploaded item, then one pre-built line per item that
// failed (for example "media failed: IMG_2024.heic: Upload failed. ...").
NSString *BAGitHubIssueBody(NSString *fromLine, NSString *text, NSArray<NSString *> *mediaURLs, NSArray<NSString *> *failureLines);
// "pt: <first 40 chars>".
NSString *BAGitHubIssueTitle(NSString *text, NSString *fallback);

// POST https://api.github.com/repos/{owner}/{repo}/issues ({title, body}, no labels).
void BAGitHubCreateIssue(NSString *token, NSString *owner, NSString *repo, NSString *title, NSString *body, BAGitHubCompletion completion);

// GET the repo, then GET one issue: checks the repo and the Issues permission on the token.
void BAGitHubTestConnection(NSString *token, NSString *owner, NSString *repo, void (^completion)(BOOL ok, NSString *message));

// Uploads a file to litterbox.catbox.moe (72h). If that fails and the file fits
// catbox.moe (200 MB), tries catbox.moe permanent instead. status runs on the main queue.
void BAUploadMedia(NSString *filePath, NSString *filename, NSString *mimeType, void (^status)(NSString *message), BAUploadCompletion completion);
