# 目标平台：iOS，使用 iPhoneOS16.5 SDK，最低部署 iOS 15.0
export TARGET = iphone:clang:16.5:15.0

TARGET := IslandCraft
TARGET_VERSION := 0.1

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = IslandCraft
IslandCraft_FILES = Tweak.xm
IslandCraft_CFLAGS = -fobjc-arc

include $(THEOS_MAKE_PATH)/tweak.mk
