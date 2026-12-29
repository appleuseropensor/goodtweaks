export ARCHS = arm64
export TARGET = iphone:clang:14.5:12.0

INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = StretchVolume

StretchVolume_FILES = Tweak.x
StretchVolume_CFLAGS = -fobjc-arc
StretchVolume_FRAMEWORKS = UIKit QuartzCore CoreGraphics

include $(THEOS_MAKE_PATH)/tweak.mk
