# TX Android 7.1 - common board configuration (Raspberry Pi 3 family)
# Graphics/board flags follow android-rpi/device_brcm_rpi3 (nougat-tablet); Wi-Fi, Bluetooth and kernel drivers are TX's own.
TX_COMMON_PATH := device/txandroid/rpi3-common

TARGET_BOARD_PLATFORM := bcm2710
TARGET_ARCH := arm
TARGET_ARCH_VARIANT := armv7-a-neon
TARGET_CPU_ABI := armeabi-v7a
TARGET_CPU_ABI2 := armeabi
TARGET_CPU_VARIANT := cortex-a7

TARGET_NO_BOOTLOADER := true
TARGET_NO_KERNEL := true
TARGET_NO_RECOVERY := true
TARGET_NO_RADIOIMAGE := true

# Audio (XML policy, like android-rpi nougat-tablet)
USE_XML_AUDIO_POLICY_CONF := 1
BOARD_USES_GENERIC_AUDIO := false
BOARD_USES_USB_AUDIO := false

# Bluetooth (Broadcom UART, firmware/config are TX's)
BOARD_BLUETOOTH_BDROID_BUILDCFG_INCLUDE_DIR := $(TX_COMMON_PATH)/bluetooth
BOARD_CUSTOM_BT_CONFIG := $(TX_COMMON_PATH)/bluetooth/vnd_rpi3.txt
BOARD_HAVE_BLUETOOTH := true
BOARD_HAVE_BLUETOOTH_BCM := true

# Graphics: android-rpi stack (Mesa vc4 + external/drm_gralloc + hardware/rpi hwcomposer.rpi3)
BOARD_EGL_CFG := $(TX_COMMON_PATH)/egl.cfg
BOARD_GPU_DRIVERS := vc4
USE_OPENGL_RENDERER := true
TARGET_USE_PAN_DISPLAY := true
NUM_FRAMEBUFFER_SURFACE_BUFFERS := 2
USE_CAMERA_STUB := true
MALLOC_SVELTE := true

# Partitions: p2 /system, p3 /vendor, p4 /data (no /cache partition)
BOARD_FLASH_BLOCK_SIZE := 4096
BOARD_SYSTEMIMAGE_PARTITION_SIZE := 1610612736
BOARD_SYSTEMIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_USERDATAIMAGE_PARTITION_SIZE := 134217728
BOARD_VENDORIMAGE_PARTITION_SIZE := 268435456
BOARD_VENDORIMAGE_FILE_SYSTEM_TYPE := ext4
TARGET_COPY_OUT_VENDOR := vendor
TARGET_USERIMAGES_SPARSE_EXT_DISABLED := true
TARGET_USERIMAGES_USE_EXT4 := true

BOARD_SEPOLICY_DIRS := $(BOARD_SEPOLICY_DIRS) $(TX_COMMON_PATH)/sepolicy

# Wi-Fi (brcmfmac driver module is TX's; the userspace side is the stock wpa_supplicant nl80211 path)
BOARD_WLAN_DEVICE := bcmdhd
BOARD_HOSTAPD_DRIVER := NL80211
BOARD_HOSTAPD_PRIVATE_LIB := lib_driver_cmd_$(BOARD_WLAN_DEVICE)
BOARD_WPA_SUPPLICANT_DRIVER := NL80211
BOARD_WPA_SUPPLICANT_PRIVATE_LIB := lib_driver_cmd_$(BOARD_WLAN_DEVICE)
WPA_SUPPLICANT_VERSION := VER_0_8_X

TARGET_SYSTEM_PROP := $(TARGET_SYSTEM_PROP) $(TX_COMMON_PATH)/system.prop
