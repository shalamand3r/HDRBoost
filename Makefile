export THEOS_PACKAGE_SCHEME = rootless
export TARGET = iphone:16.5:15.0
export ARCHS = arm64 arm64e

FINALPACKAGE = 1

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = HDRBoost

HDRBoost_FILES = Tweak.xm $(wildcard *.m)
HDRBoost_FRAMEWORKS = UIKit QuartzCore Metal
HDRBoost_PRIVATE_FRAMEWORKS = ControlCenterUIKit
HDRBoost_CFLAGS = -fobjc-arc

include $(THEOS_MAKE_PATH)/tweak.mk
