TARGET := iphone:clang:16.5:15.0
ARCHS = arm64
PACKAGE_VERSION = 1.0.1

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = ViSub
$(TWEAK_NAME)_FILES = ViSub.x
$(TWEAK_NAME)_FRAMEWORKS = UIKit Foundation AVFoundation CoreGraphics QuartzCore
$(TWEAK_NAME)_CFLAGS = -fobjc-arc -O2

include $(THEOS_MAKE_PATH)/tweak.mk
