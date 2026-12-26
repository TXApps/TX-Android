# TX Android (Android 8.1 Go) - Raspberry Pi 3 Model A+ (512 MB)
TX_RAM_MB := 512
$(call inherit-product, device/txandroid/rpi3-common/device-common.mk)

PRODUCT_DEVICE := rpi3a_plus
PRODUCT_NAME := tx_rpi3a_plus
PRODUCT_MODEL := TX Android (Raspberry Pi 3A+)
