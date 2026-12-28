TARGET := iphone:clang:latest:16.0
ARCHS = arm64
THEOS_PACKAGE_SCHEME = rootless
INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = BuffyBlob

BuffyBlob_FILES = BuffyBlob.xm
BuffyBlob_CFLAGS = -fobjc-arc
BuffyBlob_FRAMEWORKS = UIKit Foundation
BuffyBlob_LIBRARIES = substrate

include $(THEOS_MAKE_PATH)/tweak.mk

after-install::
	install.exec "killall -9 SpringBoard"
