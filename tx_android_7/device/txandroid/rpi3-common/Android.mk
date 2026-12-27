LOCAL_PATH := $(call my-dir)
ifneq ($(filter rpi3a_plus rpi3b_plus rpi_cm3 rpi_zero2w,$(TARGET_DEVICE)),)
include $(LOCAL_PATH)/audio/Android.mk
endif
