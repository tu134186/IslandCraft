TARGET := IslandCraft
TARGET_VERSION := 0.1

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = IslandCraft
IslandCraft_FILES = Tweak.xm
IslandCraft_CFLAGS = -fobjc-arc

include $(THEOS_MAKE_PATH)/tweak.mk
