// BuffyAskOpenGuard.xm
// Second hook file of the BuffyAsk SpringBoard tweak (v2.4): the open-request
// path.
//
// SpringBoard opens an app from outside SpringBoard (links, other apps'
// open-URL calls and other tweaks that use LSApplicationWorkspace, such as
// MacStatusBar&Dock when its window path declines) through
// -[SBMainWorkspace _handleOpenApplicationRequest:options:activationSettings:origin:withResult:].
// The icon and launch hooks in BuffyAsk.xm do not see that path, so a refused
// hijacked app could still be opened there, during the menu or after it
// closes. This hook asks the same decision function (BAHijackInterceptLaunch,
// in BuffyAskHijack.inc) and, when the launch must be cancelled, answers the
// result block with a failure so the request ends cleanly. If the result block
// is not understood, the request is passed on (the app opens normally, the
// usual fallback).

#import <Foundation/Foundation.h>

// From BuffyAsk.xm (BuffyAskHijack.inc):
extern BOOL BAHijackInterceptLaunch(NSString *bundleID);
extern BOOL BAHijackRefuseOpenResult(id result);

%hook SBMainWorkspace

- (void)_handleOpenApplicationRequest:(id)request options:(id)options activationSettings:(id)settings origin:(id)origin withResult:(id)result {
    NSString *bundleID = nil;
    @try {
        if ([request isKindOfClass:[NSString class]]) {
            bundleID = (NSString *)request;
        } else if ([request respondsToSelector:@selector(bundleIdentifier)]) {
            bundleID = [request bundleIdentifier];
        }
    } @catch (NSException *exception) {
        bundleID = nil;
    }
    if (BAHijackInterceptLaunch(bundleID)) {
        if (BAHijackRefuseOpenResult(result)) return;
    }
    %orig;
}

%end
