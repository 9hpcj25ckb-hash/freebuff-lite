TARGET := iphone:clang:latest:16.0
ARCHS = arm64
THEOS_PACKAGE_SCHEME = rootless
INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = BuffyAsk

BuffyAsk_FILES = BuffyAsk.xm BuffyAskOpenGuard.xm
BuffyAsk_CFLAGS = -fobjc-arc
# SBUIController, SBApplication and SpringBoard are resolved at load time from
# SpringBoard itself; dlopen loads Preferences.framework only when the app
# hijack menu is shown.
BuffyAsk_LDFLAGS = -Wl,-undefined,dynamic_lookup
BuffyAsk_FRAMEWORKS = UIKit Foundation AudioToolbox
BuffyAsk_LIBRARIES = substrate

# Settings bundle (Settings > BuffyAsk): compose screen, GitHub settings, prompt
# topic, app hijack switch and app picker.
BUNDLE_NAME = BuffyAskPrefs

BuffyAskPrefs_FILES = prefs/BuffyAskPrefs.m prefs/BuffyAskNet.m
BuffyAskPrefs_CFLAGS = -fobjc-arc
BuffyAskPrefs_FRAMEWORKS = UIKit Foundation PhotosUI
# PSListController comes from Preferences.framework, which Settings already loads.
# Leave it undefined at link time so the 16.5 SDK needs no private framework.
BuffyAskPrefs_LDFLAGS = -Wl,-undefined,dynamic_lookup
BuffyAskPrefs_INSTALL_PATH = /Library/PreferenceBundles
BuffyAskPrefs_RESOURCE_DIRS = prefs/Resources

include $(THEOS_MAKE_PATH)/tweak.mk
include $(THEOS_MAKE_PATH)/bundle.mk

after-install::
	install.exec "killall -9 SpringBoard"
