// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - SpringBoard tweak: "Open Orbis Photos instead of Photos".
//
// A small SpringBoard-only dylib modeled on BuffyAskTweak's launch hooks
// (BuffyAsk.xm plus BuffyAskOpenGuard.xm). It hooks the same launch methods with
// the Objective-C runtime instead of Logos, so the hooks chain with BuffyAsk's
// substrate hooks in either load order:
//   - SBUIController -activateApplication:fromIcon:location:activationSettings:actions:
//   - SBApplication   -icon:launchFromLocation:context:
//   - SBApplication   -launchFromIcon:location:context:
//   - SpringBoard     -launchApplicationWithIdentifier:suspended:
//   - SBMainWorkspace -_handleOpenApplicationRequest:options:activationSettings:origin:withResult:
//
// Only com.apple.mobileslideshow is ever redirected, and only when the shared
// toggle is on, Orbis Photos is installed, and BuffyAsk is not already
// hijacking Photos. When the decision says redirect, the launch is cancelled
// and Orbis Photos opens after a short delay. When anything is unexpected the
// saved original implementation runs, so the normal launch is untouched.
// BuffyAsk prefs assumed (as used by BuffyAskTweak v2.4): suite
// com.nirab.buffyasktweak, key hijackEnabled (BOOL), key hijackedBundleIDs
// (NSArray<NSString *>). If those keys are missing or have another shape, the
// decision treats BuffyAsk as not hijacking Photos, and BuffyAsk's own hooks
// (when loaded) still get the first chance.

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import <os/log.h>
#import <stdbool.h>
#import "../shared/OPPrefs.h"
#import "../shared/OPCore.h"

static os_log_t OPTweakLog(void) {
    static os_log_t log;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ log = os_log_create("com.nirab.orbisphotos", "Tweak"); });
    return log;
}

static NSTimeInterval sLastRedirectTime = 0.0;

#pragma mark - Helpers

static NSString *OPBundleIDOf(id object) {
    if ([object isKindOfClass:[NSString class]]) return (NSString *)object;
    if (!object) return nil;
    SEL selector = NSSelectorFromString(@"bundleIdentifier");
    if (![object respondsToSelector:selector]) return nil;
    id value = ((id (*)(id, SEL))objc_msgSend)(object, selector);
    return [value isKindOfClass:[NSString class]] ? (NSString *)value : nil;
}

static BOOL OPOrbisInstalled(void) {
    static BOOL found = NO;
    if (found) return YES;
    @try {
        Class workspaceClass = NSClassFromString(@"LSApplicationWorkspace");
        if (!workspaceClass) return NO;
        id workspace = ((id (*)(id, SEL))objc_msgSend)(workspaceClass, NSSelectorFromString(@"defaultWorkspace"));
        if (!workspace) return NO;
        SEL installedSelector = NSSelectorFromString(@"applicationIsInstalled:");
        if ([workspace respondsToSelector:installedSelector]) {
            if (((BOOL (*)(id, SEL, id))objc_msgSend)(workspace, installedSelector, @"com.nirab.orbisphotos")) {
                found = YES;
                return YES;
            }
        }
        SEL proxySelector = NSSelectorFromString(@"applicationForBundleIdentifier:");
        if ([workspace respondsToSelector:proxySelector]) {
            id proxy = ((id (*)(id, SEL, id))objc_msgSend)(workspace, proxySelector, @"com.nirab.orbisphotos");
            if (proxy) {
                found = YES;
                return YES;
            }
        }
        SEL allSelector = NSSelectorFromString(@"allInstalledApplications");
        if (![workspace respondsToSelector:allSelector]) return NO;
        NSArray *applications = ((id (*)(id, SEL))objc_msgSend)(workspace, allSelector);
        SEL bundleSelector = NSSelectorFromString(@"bundleIdentifier");
        for (id proxy in applications) {
            if (![proxy respondsToSelector:bundleSelector]) continue;
            id identifier = ((id (*)(id, SEL))objc_msgSend)(proxy, bundleSelector);
            if ([identifier isKindOfClass:[NSString class]] && [identifier isEqualToString:@"com.nirab.orbisphotos"]) {
                found = YES;
                return YES;
            }
        }
    } @catch (NSException *exception) {
        os_log(OPTweakLog(), "installed check failed: %{public}@", exception.reason ?: @"unknown");
    }
    return NO;
}

// BuffyAsk v2.4 keys: suite com.nirab.buffyasktweak, hijackEnabled (BOOL) and
// hijackedBundleIDs (NSArray of bundle id strings).
static BOOL OPBuffyAskHijacksPhotos(NSString *bundleID) {
    @try {
        NSString *suite = [NSString stringWithUTF8String:OP_BUFFYASK_SUITE];
        NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:suite];
        if (!defaults) return NO;
        id enabledValue = [defaults objectForKey:[NSString stringWithUTF8String:OP_BUFFYASK_KEY_HIJACK_ENABLED]];
        BOOL enabled = [enabledValue respondsToSelector:@selector(boolValue)] ? [enabledValue boolValue] : NO;
        if (!enabled) return NO;
        id list = [defaults objectForKey:[NSString stringWithUTF8String:OP_BUFFYASK_KEY_HIJACKED_APPS]];
        if ([list isKindOfClass:[NSArray class]]) {
            for (id item in (NSArray *)list) {
                if ([item isKindOfClass:[NSString class]] && [(NSString *)item isEqualToString:bundleID]) return YES;
            }
        } else if ([list isKindOfClass:[NSSet class]]) {
            return [(NSSet *)list containsObject:bundleID];
        } else if ([list isKindOfClass:[NSString class]]) {
            return [(NSString *)list isEqualToString:bundleID];
        } else if ([list isKindOfClass:[NSDictionary class]]) {
            return ((NSDictionary *)list)[bundleID] != nil;
        }
    } @catch (NSException *exception) {
        os_log(OPTweakLog(), "BuffyAsk prefs read failed: %{public}@", exception.reason ?: @"unknown");
    }
    return NO;
}

static BOOL OPShouldRedirect(NSString *bundleID) {
    @try {
        if (![bundleID isKindOfClass:[NSString class]]) return NO;
        if (![bundleID isEqualToString:@"com.apple.mobileslideshow"]) return NO;
        BOOL enabled = [OPPrefs photoOverrideEnabled];
        if (!enabled) return NO;
        BOOL installed = OPOrbisInstalled();
        if (!installed) return NO;
        int buffy = OPBuffyAskHijacksPhotos(bundleID) ? 1 : 0;
        int redirect = OPPhotoOverrideShouldRedirect(bundleID.UTF8String, 1, 1, buffy, buffy);
        os_log(OPTweakLog(), "Photos launch: enabled=%d installed=%d buffyAskHijacks=%d redirect=%d",
               enabled ? 1 : 0, installed ? 1 : 0, buffy, redirect);
        return redirect ? YES : NO;
    } @catch (NSException *exception) {
        os_log(OPTweakLog(), "decision failed: %{public}@", exception.reason ?: @"unknown");
        return NO;
    }
}

static void OPLaunchOrbis(void) {
    NSString *orbisID = @"com.nirab.orbisphotos";
    Class workspaceClass = NSClassFromString(@"LSApplicationWorkspace");
    id workspace = workspaceClass
        ? ((id (*)(id, SEL))objc_msgSend)(workspaceClass, NSSelectorFromString(@"defaultWorkspace"))
        : nil;
    SEL openSelector = NSSelectorFromString(@"openApplicationWithBundleID:");
    if (workspace && [workspace respondsToSelector:openSelector]) {
        BOOL opened = ((BOOL (*)(id, SEL, id))objc_msgSend)(workspace, openSelector, orbisID);
        os_log(OPTweakLog(), "openApplicationWithBundleID Orbis Photos -> %d", opened ? 1 : 0);
        if (opened) return;
    }
    UIApplication *application = [UIApplication sharedApplication];
    NSURL *url = [NSURL URLWithString:@"orbisphotos://settings"];
    if (application && url) {
        [application openURL:url options:@{} completionHandler:nil];
        os_log(OPTweakLog(), "opened Orbis Photos with its URL scheme fallback");
    }
}

static void OPCompleteRedirect(void) {
    NSTimeInterval now = [NSDate date].timeIntervalSince1970;
    if (now - sLastRedirectTime < 0.75) {
        os_log(OPTweakLog(), "duplicate Photos launch request cancelled");
        return;
    }
    sLastRedirectTime = now;
    // Let the cancelled Photos request unwind before the new app opens.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.06 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        @try {
            OPLaunchOrbis();
        } @catch (NSException *exception) {
            os_log(OPTweakLog(), "Orbis launch failed: %{public}@", exception.reason ?: @"unknown");
        }
    });
}

#pragma mark - Refusing an open request (BuffyAsk / MacStatusBar&Dock technique)

struct OPBlockLiteral {
    void *isa;
    int flags;
    int reserved;
    void *invoke;
    const char **descriptor;
};

// Answers a SpringBoard open-request result block with an error so the request
// ends cleanly instead of launching Photos or waiting forever. The block
// signature is read at runtime. Returns NO when the block is not understood;
// the caller then runs the original implementation (normal launch).
static BOOL OPRefuseOpenResult(id block) {
    if (block == nil) return NO;
    @try {
        Class blockClass = NSClassFromString(@"NSBlock");
        if (blockClass == nil || ![block isKindOfClass:blockClass]) return NO;
        struct OPBlockLiteral *literal = (__bridge struct OPBlockLiteral *)block;
        if (!(literal->flags & (1 << 30))) return NO; // no signature
        const char *sig = literal->descriptor[(literal->flags & (1 << 25)) ? 4 : 2];
        if (sig == NULL) return NO;
        NSMethodSignature *signature = [NSMethodSignature signatureWithObjCTypes:sig];
        if (signature == nil || signature.methodReturnType == NULL || signature.methodReturnType[0] != 'v') return NO;
        NSUInteger count = signature.numberOfArguments - 1;
        NSError *error = [NSError errorWithDomain:@"com.nirab.orbisphotos" code:1
                                         userInfo:@{ NSLocalizedDescriptionKey: @"Orbis Photos opened instead." }];
        if (count == 0) {
            ((void (^)(void))block)();
            return YES;
        }
        const char *first = [signature getArgumentTypeAtIndex:1];
        if (count == 1) {
            if (first[0] == '@') {
                ((void (^)(id))block)(error);
                return YES;
            }
            if (first[0] == 'B' || first[0] == 'c') {
                ((void (^)(BOOL))block)(NO);
                return YES;
            }
            return NO;
        }
        if (count == 2) {
            const char *second = [signature getArgumentTypeAtIndex:2];
            if ((first[0] == 'B' || first[0] == 'c') && second[0] == '@') {
                ((void (^)(BOOL, id))block)(NO, error);
                return YES;
            }
        }
    } @catch (NSException *exception) {
        os_log(OPTweakLog(), "refuse open result failed: %{public}@", exception.reason ?: @"unknown");
        return NO;
    }
    return NO;
}

#pragma mark - Hook replacements

static IMP gOrigActivateApplication = NULL;
static void OPActivateApplication(id self, SEL _cmd, id application, id fromIcon, long long location,
                                  id activationSettings, id actions) {
    BOOL redirect = NO;
    @try {
        redirect = OPShouldRedirect(OPBundleIDOf(application));
    } @catch (NSException *exception) {
        os_log(OPTweakLog(), "activate hook failed: %{public}@", exception.reason ?: @"unknown");
        redirect = NO;
    }
    if (redirect) {
        OPCompleteRedirect();
        return;
    }
    if (gOrigActivateApplication) {
        ((void (*)(id, SEL, id, id, long long, id, id))gOrigActivateApplication)(
            self, _cmd, application, fromIcon, location, activationSettings, actions);
    }
}

static IMP gOrigIconLaunch = NULL;
static bool OPIconLaunch(id self, SEL _cmd, id icon, id location, id context) {
    BOOL redirect = NO;
    @try {
        redirect = OPShouldRedirect(OPBundleIDOf(self));
    } @catch (NSException *exception) {
        os_log(OPTweakLog(), "icon launch hook failed: %{public}@", exception.reason ?: @"unknown");
        redirect = NO;
    }
    if (redirect) {
        OPCompleteRedirect();
        return false;
    }
    if (!gOrigIconLaunch) return false;
    return ((bool (*)(id, SEL, id, id, id))gOrigIconLaunch)(self, _cmd, icon, location, context);
}

static IMP gOrigLaunchFromIcon = NULL;
static void OPLaunchFromIcon(id self, SEL _cmd, id icon, id location, id context) {
    BOOL redirect = NO;
    @try {
        redirect = OPShouldRedirect(OPBundleIDOf(self));
    } @catch (NSException *exception) {
        os_log(OPTweakLog(), "launchFromIcon hook failed: %{public}@", exception.reason ?: @"unknown");
        redirect = NO;
    }
    if (redirect) {
        OPCompleteRedirect();
        return;
    }
    if (gOrigLaunchFromIcon) {
        ((void (*)(id, SEL, id, id, id))gOrigLaunchFromIcon)(self, _cmd, icon, location, context);
    }
}

static IMP gOrigLaunchApplication = NULL;
static bool OPHLaunchApplication(id self, SEL _cmd, id identifier, bool suspended) {
    BOOL redirect = NO;
    @try {
        NSString *bundleID = [identifier isKindOfClass:[NSString class]] ? (NSString *)identifier : nil;
        redirect = OPShouldRedirect(bundleID);
    } @catch (NSException *exception) {
        os_log(OPTweakLog(), "launchApplication hook failed: %{public}@", exception.reason ?: @"unknown");
        redirect = NO;
    }
    if (redirect) {
        OPCompleteRedirect();
        return false;
    }
    if (!gOrigLaunchApplication) return false;
    return ((bool (*)(id, SEL, id, bool))gOrigLaunchApplication)(self, _cmd, identifier, suspended);
}

static IMP gOrigHandleOpenRequest = NULL;
static void OPHandleOpenRequest(id self, SEL _cmd, id request, id options, id activationSettings,
                                id origin, id result) {
    NSString *bundleID = nil;
    @try {
        if ([request isKindOfClass:[NSString class]]) {
            bundleID = (NSString *)request;
        } else if (request && [request respondsToSelector:NSSelectorFromString(@"bundleIdentifier")]) {
            id value = ((id (*)(id, SEL))objc_msgSend)(request, NSSelectorFromString(@"bundleIdentifier"));
            if ([value isKindOfClass:[NSString class]]) bundleID = (NSString *)value;
        }
    } @catch (NSException *exception) {
        bundleID = nil;
    }
    BOOL redirect = NO;
    @try {
        redirect = OPShouldRedirect(bundleID);
    } @catch (NSException *exception) {
        os_log(OPTweakLog(), "open request hook failed: %{public}@", exception.reason ?: @"unknown");
        redirect = NO;
    }
    if (redirect) {
        if (OPRefuseOpenResult(result)) {
            OPCompleteRedirect();
            return;
        }
        os_log(OPTweakLog(), "open request block not understood; letting SpringBoard continue");
    }
    if (gOrigHandleOpenRequest) {
        ((void (*)(id, SEL, id, id, id, id, id))gOrigHandleOpenRequest)(
            self, _cmd, request, options, activationSettings, origin, result);
    }
}

#include "OPSpringBoardTweakPart2.inc"
