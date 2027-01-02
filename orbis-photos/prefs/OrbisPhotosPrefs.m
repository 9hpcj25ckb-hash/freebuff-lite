// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - Settings app preference bundle (rootless).
// Installed at /var/jb/Library/PreferenceBundles/OrbisPhotosPrefs.bundle and
// shown as Settings > Orbis Photos. Built like BuffyAskTweak: a PSListController
// subclass that draws its own true-black interface, searches its rows, saves
// every value at once to the shared NSUserDefaults suite com.nirab.orbisphotos
// and needs no respring. The same options live in the app's Settings screen.
//
// Source is split into four fragments (the compiler sees one file):
//   OrbisPhotosPrefsPart1.inc  classes, helpers, controller interface
//   OrbisPhotosPrefsPart2.inc  lifecycle and row builders
//   OrbisPhotosPrefsPart3.inc  sections and option layout
//   OrbisPhotosPrefsPart4.inc  search, saved actions, app launch

#include "OrbisPhotosPrefsPart1.inc"
#include "OrbisPhotosPrefsPart2.inc"
#include "OrbisPhotosPrefsPart3.inc"
#include "OrbisPhotosPrefsPart4.inc"
