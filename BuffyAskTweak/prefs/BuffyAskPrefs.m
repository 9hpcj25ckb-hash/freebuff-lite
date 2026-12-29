// BuffyAskPrefs.m
// Settings > BuffyAsk (PreferenceLoader bundle, rootless).
// One page with custom UIKit views: compose screen (text + image/video picker +
// Send), GitHub token/owner/repo with "Test connection", ntfy prompt topic,
// the "type your own reply" switch, app hijack (master switch + app picker),
// and a Save button.
// Settings are stored in NSUserDefaults suite com.nirab.buffyasktweak, which the
// SpringBoard tweak reads.
//
// The same controller is also shown by the SpringBoard tweak when a hijacked
// app is opened (see BuffyAskHijack.inc), so nothing here may assume it runs
// inside the Settings app.
//
// The source is split into three plain Objective-C fragments, included here in
// order (the compiler sees one file):
//   BuffyAskPrefsPart1.inc  header, UI, settings load/save
//   BuffyAskPrefsPart2.inc  app hijack settings and app picker, compose state
//   BuffyAskPrefsPart3.inc  picking media, sending, GitHub test

#include "BuffyAskPrefsPart1.inc"
#include "BuffyAskPrefsPart2.inc"
#include "BuffyAskPrefsPart3.inc"
