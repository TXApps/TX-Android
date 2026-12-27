LOCAL_PATH := $(call my-dir)

include $(CLEAR_VARS)
LOCAL_MODULE := audio.primary.rpi3
LOCAL_MODULE_RELATIVE_PATH := hw
LOCAL_MODULE_TAGS := optional
LOCAL_PROPRIETARY_MODULE := true
LOCAL_SRC_FILES := audio_hw.c
LOCAL_C_INCLUDES := \
    external/expat/lib \
    external/tinyalsa/include \
    system/media/audio_effects/include \
    system/media/audio_utils/include
LOCAL_SHARED_LIBRARIES := libcutils liblog libtinyalsa
LOCAL_CFLAGS := -Wno-unused-parameter
include $(BUILD_SHARED_LIBRARY)
