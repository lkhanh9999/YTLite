TARGET := iphone:clang:16.5:14.0
ARCHS = arm64
PACKAGE_VERSION = 1.0.0

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = ViSub
$(TWEAK_NAME)_FILES = ViSub.x
$(TWEAK_NAME)_FRAMEWORKS = UIKit Foundation AVFoundation
$(TWEAK_NAME)_CFLAGS = -fobjc-arc

include $(THEOS_MAKE_PATH)/tweak.mk
