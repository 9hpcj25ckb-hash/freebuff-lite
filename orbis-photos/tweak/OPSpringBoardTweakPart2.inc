// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - part 2 of OPSpringBoardTweak.m, included by OPSpringBoardTweak.m.

#pragma mark - Hook installation

static void OPHookMethod(const char *className, const char *selectorName, IMP replacement, IMP *original,
                         const char *label) {
    @try {
        if (*original != NULL) return;
        Class cls = objc_getClass(className);
        if (cls == NULL) {
            os_log(OPTweakLog(), "hook %{public}s pending: class %{public}s not found yet", label, className);
            return;
        }
        SEL selector = sel_registerName(selectorName);
        Method method = class_getInstanceMethod(cls, selector);
        if (method == NULL) {
            os_log(OPTweakLog(), "hook %{public}s skipped: method not found on %{public}s", label, className);
            return;
        }
        IMP previous = method_setImplementation(method, replacement);
        *original = previous;
        os_log(OPTweakLog(), "hook %{public}s installed on %{public}s (previous IMP %p)", label, className, previous);
    } @catch (NSException *exception) {
        os_log(OPTweakLog(), "hook %{public}s failed: %{public}@", label, exception.reason ?: @"unknown");
    }
}

static int OPMissingHookCount(void) {
    int missing = 0;
    if (!gOrigActivateApplication) missing++;
    if (!gOrigIconLaunch) missing++;
    if (!gOrigLaunchFromIcon) missing++;
    if (!gOrigLaunchApplication) missing++;
    if (!gOrigHandleOpenRequest) missing++;
    return missing;
}

static void OPInstallHooks(void) {
    OPHookMethod("SBUIController",
                 "activateApplication:fromIcon:location:activationSettings:actions:",
                 (IMP)OPActivateApplication, &gOrigActivateApplication, "SBUIController activate");
    OPHookMethod("SBApplication", "icon:launchFromLocation:context:",
                 (IMP)OPIconLaunch, &gOrigIconLaunch, "SBApplication icon launch");
    OPHookMethod("SBApplication", "launchFromIcon:location:context:",
                 (IMP)OPLaunchFromIcon, &gOrigLaunchFromIcon, "SBApplication launchFromIcon");
    OPHookMethod("SpringBoard", "launchApplicationWithIdentifier:suspended:",
                 (IMP)OPHLaunchApplication, &gOrigLaunchApplication, "SpringBoard launchApplication");
    OPHookMethod("SBMainWorkspace",
                 "_handleOpenApplicationRequest:options:activationSettings:origin:withResult:",
                 (IMP)OPHandleOpenRequest, &gOrigHandleOpenRequest, "SBMainWorkspace open request");
    os_log(OPTweakLog(), "hooks ready, missing=%d (SBUIController=%d SBApplication=%d SpringBoard=%d SBMainWorkspace=%d)",
           OPMissingHookCount(), objc_getClass("SBUIController") != NULL, objc_getClass("SBApplication") != NULL,
           objc_getClass("SpringBoard") != NULL, objc_getClass("SBMainWorkspace") != NULL);
}

static void OPRetryHooks(int attemptsLeft) {
    if (OPMissingHookCount() == 0 || attemptsLeft <= 0) return;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        OPInstallHooks();
        OPRetryHooks(attemptsLeft - 1);
    });
}

__attribute__((constructor)) static void OPHookInit(void) {
    @autoreleasepool {
        dispatch_async(dispatch_get_main_queue(), ^{
            os_log(OPTweakLog(), "Orbis Photos SpringBoard tweak loaded (Photos override; BuffyAsk compatible)");
            OPInstallHooks();
            OPRetryHooks(20);
        });
    }
}
