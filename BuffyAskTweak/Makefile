TARGET := iphone:clang:latest:16.0
ARCHS = arm64
THEOS_PACKAGE_SCHEME = rootless
INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = BuffyAsk

BuffyAsk_FILES = BuffyAsk.xm
BuffyAsk_CFLAGS = -fobjc-arc
BuffyAsk_FRAMEWORKS = UIKit Foundation AudioToolbox
BuffyAsk_LIBRARIES = substrate

include $(THEOS_MAKE_PATH)/tweak.mk

after-install::
	install.exec "killall -9 SpringBoard"
