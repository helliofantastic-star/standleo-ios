TARGET := iphone:clang:latest:15.0
ARCHS := arm64
INSTALL_TARGET_PROCESSES := Standoff2

include $(THEOS)/makefiles/common.mk

TWEAK_NAME := StandLeo

StandLeo_FILES := main.mm fishhook.c
StandLeo_CFLAGS := -fobjc-arc -I$(THEOS_PROJECT_DIR) -Wno-unused-function -Wno-error
StandLeo_FRAMEWORKS := Foundation UIKit

include $(THEOS_MAKE_PATH)/tweak.mk
