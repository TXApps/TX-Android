#
# TX Android 7.1 - common product definition for the Raspberry Pi 3 family.
# Product layout follows android-rpi/device_brcm_rpi3 (nougat-tablet); drivers (Wi-Fi, Bluetooth, audio HAL, kernel) are TX's.
# The including device makefile sets TX_RAM_MB (512 or 1024) before inheriting this file.
#
TX_COMMON_PATH := device/txandroid/rpi3-common
DEVICE_PACKAGE_OVERLAYS := $(DEVICE_PACKAGE_OVERLAYS) $(TX_COMMON_PATH)/overlay

$(call inherit-product, build/target/product/aosp_arm.mk)

ifeq ($(TX_RAM_MB),512)
  # Android 7 has no Go edition: 512 MB boards run in low-RAM mode
  PRODUCT_PROPERTY_OVERRIDES += ro.config.low_ram=true
  $(call inherit-product-if-exists, frameworks/native/build/phone-hdpi-512-dalvik-heap.mk)
else
  $(call inherit-product, frameworks/native/build/tablet-7in-hdpi-1024-dalvik-heap.mk)
endif

$(call inherit-product, vendor/txandroid/tx-common.mk)

PRODUCT_BRAND := TXAndroid
PRODUCT_MANUFACTURER := TX
PRODUCT_AAPT_PREF_CONFIG := mdpi
PRODUCT_CHARACTERISTICS := tablet

# application packages
PRODUCT_PACKAGES += \
    Launcher3

# system packages: graphics from android-rpi (Mesa vc4, drm gralloc, hwcomposer), audio HAL is TX's
PRODUCT_PACKAGES += \
    audio.primary.rpi3 \
    audio.usb.default \
    gralloc.rpi3 \
    hwcomposer.rpi3 \
    libGLES_mesa \
    libbt-vendor \
    wpa_supplicant \
    wpa_supplicant.conf \
    i2cdetect i2cdump i2cget i2cset
PRODUCT_PROPERTY_OVERRIDES += \
    ro.hardware.egl=mesa

# system configurations
PRODUCT_COPY_FILES += \
    hardware/broadcom/wlan/bcmdhd/config/wpa_supplicant_overlay.conf:system/etc/wifi/wpa_supplicant_overlay.conf \
    frameworks/native/data/etc/android.hardware.ethernet.xml:system/etc/permissions/android.hardware.ethernet.xml \
    frameworks/native/data/etc/android.hardware.usb.host.xml:system/etc/permissions/android.hardware.usb.host.xml \
    frameworks/native/data/etc/android.hardware.wifi.xml:system/etc/permissions/android.hardware.wifi.xml \
    frameworks/native/data/etc/android.hardware.bluetooth.xml:system/etc/permissions/android.hardware.bluetooth.xml \
    frameworks/native/data/etc/android.hardware.bluetooth_le.xml:system/etc/permissions/android.hardware.bluetooth_le.xml \
    $(TX_COMMON_PATH)/etc/rpi3_core_hardware.xml:system/etc/permissions/rpi3_core_hardware.xml \
    $(TX_COMMON_PATH)/etc/Generic.kl:system/usr/keylayout/Generic.kl

# media configurations (android-rpi)
PRODUCT_COPY_FILES += \
    device/generic/goldfish/camera/media_profiles.xml:system/etc/media_profiles.xml \
    device/generic/goldfish/camera/media_codecs.xml:system/etc/media_codecs.xml \
    frameworks/av/media/libeffects/data/audio_effects.conf:system/etc/audio_effects.conf \
    frameworks/av/media/libstagefright/data/media_codecs_google_audio.xml:system/etc/media_codecs_google_audio.xml \
    frameworks/av/media/libstagefright/data/media_codecs_google_telephony.xml:system/etc/media_codecs_google_telephony.xml \
    frameworks/av/media/libstagefright/data/media_codecs_google_video.xml:system/etc/media_codecs_google_video.xml \
    frameworks/av/services/audiopolicy/config/usb_audio_policy_configuration.xml:system/etc/usb_audio_policy_configuration.xml \
    frameworks/av/services/audiopolicy/config/default_volume_tables.xml:system/etc/default_volume_tables.xml \
    frameworks/av/services/audiopolicy/config/audio_policy_volumes.xml:system/etc/audio_policy_volumes.xml \
    $(TX_COMMON_PATH)/etc/audio_policy_configuration.xml:system/etc/audio_policy_configuration.xml

# Ramdisk (init.rpi3.rc, init.usb.rc, fstab.rpi3, ueventd.rpi3.rc)
PRODUCT_COPY_FILES += \
    $(call find-copy-subdir-files,*,$(TX_COMMON_PATH)/ramdisk,root) \
    $(TX_COMMON_PATH)/etc/init.usb.rc:root/init.usb.rc

# Vendor prebuilts (txlog.sh)
PRODUCT_COPY_FILES += \
    $(call find-copy-subdir-files,*,$(TX_COMMON_PATH)/prebuilt/vendor,vendor)
