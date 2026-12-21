#
# TX Android - Raspberry Pi 3 family common board config (Android 8.1 Go, AOSP android-8.1.0_r*)
#
# Based on the LineageOS 15.1 Raspberry Pi 3 device tree (Apache-2.0), see NOTICE.
#

# Do not use LOCAL_PATH here: other makefiles overwrite it, and "+=" on a not-yet-defined variable would make it lazily
# expanded (it then resolves to build/core at use time: "build/core/system.prop missing").
TX_COMMON_PATH := device/txandroid/rpi3-common

# Platform. BCM2710/BCM2837 are 64-bit capable, but the userspace is built as 32-bit ARM
# (Android Go on 512 MB / 1 GB devices).
TARGET_BOARD_PLATFORM := bcm2710
TARGET_ARCH := arm
TARGET_ARCH_VARIANT := armv7-a-neon
TARGET_CPU_ABI := armeabi-v7a
TARGET_CPU_ABI2 := armeabi
TARGET_CPU_VARIANT := cortex-a53

# The kernel is built separately (scripts/build-kernel.sh) and booted by the Pi firmware together
# with ramdisk.img (config.txt "initramfs"). There is no bootloader / recovery image.
TARGET_NO_BOOTLOADER := true
TARGET_NO_KERNEL := true
TARGET_NO_RECOVERY := true
TARGET_NO_RADIOIMAGE := true

# Android 8 uses the 64-bit binder protocol; the kernel must have ANDROID_BINDER_IPC_32BIT=n
TARGET_USES_64_BIT_BINDER := true

# Audio
USE_XML_AUDIO_POLICY_CONF := 1

# Bluetooth (BCM43xx on PL011 /dev/ttyAMA0)
BOARD_BLUETOOTH_BDROID_BUILDCFG_INCLUDE_DIR := $(TX_COMMON_PATH)/bluetooth
BOARD_CUSTOM_BT_CONFIG := $(TX_COMMON_PATH)/bluetooth/vnd_rpi3.txt
BOARD_HAVE_BLUETOOTH := true
BOARD_HAVE_BLUETOOTH_BCM := true

# Graphics. TX_GPU (environment, set by the workflow input "gpu") picks the stack:
#  swiftshader (default): software GLES + framebuffer gralloc + the AOSP sample HWC1 module
#                         (gralloc.default / hwcomposer.default). No GPU acceleration.
#  vc4: Mesa 17 vc4 Gallium driver (libGLES_mesa) + minigbm gralloc + drm_hwcomposer (HWC2) on the
#       kernel's DRM/KMS driver. Experimental on 8.1.
TX_GPU ?= vc4
ifeq ($(TX_GPU),vc4)
BOARD_GPU_DRIVERS := vc4
BOARD_USES_MINIGBM := true
BOARD_USES_DRM_HWCOMPOSER := true
BOARD_DRM_HWCOMPOSER_BUFFER_IMPORTER := minigbm
TARGET_USES_HWC2 := true
else
TARGET_USES_HWC2 := false
endif
USE_OPENGL_RENDERER := true
NUM_FRAMEBUFFER_SURFACE_BUFFERS := 2

# Memory (Go)
MALLOC_SVELTE := true

# Partitions (MBR):  p1 /boot FAT32 128M | p2 /system 1.5G | p3 /vendor 256M | p4 /data rest
BOARD_FLASH_BLOCK_SIZE := 4096
BOARD_SYSTEMIMAGE_PARTITION_SIZE := 1610612736
BOARD_SYSTEMIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_USERDATAIMAGE_PARTITION_SIZE := 134217728
BOARD_VENDORIMAGE_PARTITION_SIZE := 268435456
BOARD_VENDORIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_USES_VENDORIMAGE := true
TARGET_COPY_OUT_VENDOR := vendor
TARGET_USERIMAGES_SPARSE_EXT_DISABLED := true
TARGET_USERIMAGES_USE_EXT4 := true

# SELinux (the kernel cmdline boots permissive, see scripts/mkimg.sh)
BOARD_SEPOLICY_DIRS := $(BOARD_SEPOLICY_DIRS) $(TX_COMMON_PATH)/sepolicy

# Wi-Fi (brcmfmac / nl80211)
BOARD_WLAN_DEVICE := bcmdhd
BOARD_HOSTAPD_DRIVER := NL80211
BOARD_HOSTAPD_PRIVATE_LIB := lib_driver_cmd_$(BOARD_WLAN_DEVICE)
BOARD_WPA_SUPPLICANT_DRIVER := NL80211
BOARD_WPA_SUPPLICANT_PRIVATE_LIB := lib_driver_cmd_$(BOARD_WLAN_DEVICE)
WPA_SUPPLICANT_VERSION := VER_0_8_X

# System properties
TARGET_SYSTEM_PROP := $(TARGET_SYSTEM_PROP) $(TX_COMMON_PATH)/system.prop
