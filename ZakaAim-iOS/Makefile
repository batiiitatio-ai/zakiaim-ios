export ARCHS = arm64 arm64e
export TARGET = iphone:clang:latest:15.0
export THEOS_PACKAGE_SCHEME = rootless

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = ZakaAim
ZakaAim_FILES = ZakaAim.mm il2cpp_api.mm unity.mm aimbot.mm touch.mm menu.mm log.mm
ZakaAim_FRAMEWORKS = UIKit Foundation CoreGraphics QuartzCore
ZakaAim_CFLAGS = -fobjc-arc -Wno-everything -Wno-deprecated-declarations -Wno-nullability-completeness
ZakaAim_LDFLAGS = -undefined dynamic_lookup

include $(THEOS_MAKE_PATH)/tweak.mk
