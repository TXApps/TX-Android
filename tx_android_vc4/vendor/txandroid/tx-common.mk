#
# TX Android - vendor bits shared by all devices
#
TX_VENDOR := vendor/txandroid

# Boot animation (generated from the TX Android logo)
PRODUCT_COPY_FILES += \
    $(TX_VENDOR)/bootanimation/bootanimation.zip:system/media/bootanimation.zip

# Kernel modules (brcmutil/brcmfmac) and Wi-Fi/Bluetooth firmware are staged here by CI
# (scripts/build-kernel.sh, scripts/fetch-firmware.sh) and installed on the /vendor partition.
PRODUCT_COPY_FILES += \
    $(call find-copy-subdir-files,*.ko,$(TX_VENDOR)/modules,vendor/lib/modules) \
    $(call find-copy-subdir-files,*,$(TX_VENDOR)/firmware,vendor/firmware)

# Wi-Fi firmware also goes into the ramdisk (/lib/firmware/brcm), where the kernel's direct firmware loader looks first.
# This is how the android-rpi / Lineage Pi trees ship it, and it also makes a built-in brcmfmac possible.
PRODUCT_COPY_FILES += \
    $(call find-copy-subdir-files,brcmfmac*,$(TX_VENDOR)/firmware,root/lib/firmware)
