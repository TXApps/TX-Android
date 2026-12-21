#
# TX Android - common product definition (Android 8.1 Go) for all Raspberry Pi 3 family boards.
# The including device makefile sets TX_RAM_MB (512 or 1024) before inheriting this file.
#

TX_COMMON_PATH := device/txandroid/rpi3-common
DEVICE_PACKAGE_OVERLAYS := $(DEVICE_PACKAGE_OVERLAYS) $(TX_COMMON_PATH)/overlay

$(call inherit-product, $(SRC_TARGET_DIR)/product/full_base.mk)

# Android (Go edition) defaults. go_defaults.mk is in AOSP 8.1; the 512 MB variant is used when it exists.
ifeq ($(TX_RAM_MB),512)
  ifneq ($(wildcard $(SRC_TARGET_DIR)/product/go_defaults_512.mk),)
    $(call inherit-product, $(SRC_TARGET_DIR)/product/go_defaults_512.mk)
  else
    $(call inherit-product, $(SRC_TARGET_DIR)/product/go_defaults.mk)
    PRODUCT_PROPERTY_OVERRIDES += ro.config.low_ram=true
  endif
  $(call inherit-product-if-exists, frameworks/native/build/phone-hdpi-512-dalvik-heap.mk)
else
  $(call inherit-product, $(SRC_TARGET_DIR)/product/go_defaults.mk)
  $(call inherit-product, frameworks/native/build/tablet-7in-hdpi-1024-dalvik-heap.mk)
endif

$(call inherit-product, vendor/txandroid/tx-common.mk)

PRODUCT_BRAND := TXAndroid
PRODUCT_MANUFACTURER := TX
PRODUCT_AAPT_CONFIG := normal
PRODUCT_AAPT_PREF_CONFIG := mdpi
PRODUCT_CHARACTERISTICS := tablet

# Apps (AOSP; keep this small, it is a Go build)
PRODUCT_PACKAGES += \
    Launcher3 \
    Settings \
    LatinIME \
    Browser2 \
    DeskClock \
    Calculator \
    DocumentsUI

# Audio
PRODUCT_PACKAGES += \
    android.hardware.audio@2.0-impl \
    android.hardware.audio@2.0-service \
    android.hardware.audio.effect@2.0-impl \
    audio.a2dp.default \
    audio.primary.rpi3 \
    audio.r_submix.default \
    audio.usb.default

PRODUCT_COPY_FILES += \
    frameworks/av/media/libeffects/data/audio_effects.conf:vendor/etc/audio_effects.conf \
    frameworks/av/services/audiopolicy/config/a2dp_audio_policy_configuration.xml:vendor/etc/a2dp_audio_policy_configuration.xml \
    frameworks/av/services/audiopolicy/config/audio_policy_volumes.xml:vendor/etc/audio_policy_volumes.xml \
    frameworks/av/services/audiopolicy/config/default_volume_tables.xml:vendor/etc/default_volume_tables.xml \
    frameworks/av/services/audiopolicy/config/r_submix_audio_policy_configuration.xml:vendor/etc/r_submix_audio_policy_configuration.xml \
    frameworks/av/services/audiopolicy/config/usb_audio_policy_configuration.xml:vendor/etc/usb_audio_policy_configuration.xml

# Bluetooth
PRODUCT_PACKAGES += \
    android.hardware.bluetooth@1.0-impl \
    android.hardware.bluetooth@1.0-service \
    libbt-vendor

# DRM
PRODUCT_PACKAGES += \
    android.hardware.drm@1.0-impl

# GPS
PRODUCT_PACKAGES += \
    android.hardware.gnss@1.0-impl \
    gps.rpi3

# Graphics (software rendering, see BoardConfigCommon.mk)
PRODUCT_PACKAGES += \
    android.hardware.graphics.allocator@2.0-impl \
    android.hardware.graphics.allocator@2.0-service \
    android.hardware.graphics.composer@2.1-impl \
    android.hardware.graphics.composer@2.1-service \
    android.hardware.graphics.mapper@2.0-impl \
    android.hardware.memtrack@1.0-impl \
    android.hardware.memtrack@1.0-service \
    libyuv \
    memtrack.rpi3

TX_GPU ?= vc4
ifeq ($(TX_GPU),vc4)
PRODUCT_PACKAGES += \
    libGLES_mesa \
    gallium_dri \
    gralloc.minigbm \
    hwcomposer.drm
PRODUCT_PROPERTY_OVERRIDES += \
    ro.hardware.egl=mesa \
    ro.hardware.gralloc=minigbm \
    ro.hardware.hwcomposer=drm
else
PRODUCT_PACKAGES += \
    gralloc.default \
    hwcomposer.default \
    libEGL_swiftshader \
    libGLESv1_CM_swiftshader \
    libGLESv2_swiftshader
PRODUCT_PROPERTY_OVERRIDES += \
    ro.hardware.egl=swiftshader
endif

# I2C tools
PRODUCT_PACKAGES += \
    i2cdetect \
    i2cdump \
    i2cget \
    i2cset

# Keymaster
PRODUCT_PACKAGES += \
    android.hardware.keymaster@3.0-impl \
    android.hardware.keymaster@3.0-service

# Lights
PRODUCT_PACKAGES += \
    android.hardware.light@2.0-service.rpi3

# Power
PRODUCT_PACKAGES += \
    android.hardware.power@1.0-impl \
    android.hardware.power@1.0-service

# USB
PRODUCT_PACKAGES += \
    android.hardware.usb@1.0-impl \
    android.hardware.usb@1.0-service

# Wi-Fi
PRODUCT_PACKAGES += \
    android.hardware.wifi@1.0-service \
    hostapd \
    wificond \
    wpa_supplicant

# Ramdisk (init.rpi3.rc, fstab.rpi3, ueventd.rpi3.rc)
PRODUCT_COPY_FILES += \
    $(call find-copy-subdir-files,*,$(TX_COMMON_PATH)/ramdisk,root)

# Vendor prebuilts (HIDL manifest, audio policy, media profiles, wpa_supplicant config)
PRODUCT_COPY_FILES += \
    $(call find-copy-subdir-files,*,$(TX_COMMON_PATH)/prebuilt/vendor,vendor)

# Media codecs
PRODUCT_COPY_FILES += \
    frameworks/av/media/libstagefright/data/media_codecs_google_audio.xml:vendor/etc/media_codecs_google_audio.xml \
    frameworks/av/media/libstagefright/data/media_codecs_google_video.xml:vendor/etc/media_codecs_google_video.xml

# Permissions
PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.hardware.bluetooth.xml:vendor/etc/permissions/android.hardware.bluetooth.xml \
    frameworks/native/data/etc/android.hardware.bluetooth_le.xml:vendor/etc/permissions/android.hardware.bluetooth_le.xml \
    frameworks/native/data/etc/android.hardware.ethernet.xml:vendor/etc/permissions/android.hardware.ethernet.xml \
    frameworks/native/data/etc/android.hardware.location.gps.xml:vendor/etc/permissions/android.hardware.location.gps.xml \
    frameworks/native/data/etc/android.hardware.usb.host.xml:vendor/etc/permissions/android.hardware.usb.host.xml \
    frameworks/native/data/etc/android.hardware.wifi.xml:vendor/etc/permissions/android.hardware.wifi.xml \
    frameworks/native/data/etc/tablet_core_hardware.xml:vendor/etc/permissions/tablet_core_hardware.xml
