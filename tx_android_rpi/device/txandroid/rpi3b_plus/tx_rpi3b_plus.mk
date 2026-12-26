# TX Android (Android 8.1 Go) - Raspberry Pi 3 Model B+ (1 GB)
TX_RAM_MB := 1024
$(call inherit-product, device/txandroid/rpi3-common/device-common.mk)

# Must come after all inherit-product lines
PRODUCT_DEVICE := rpi3b_plus
PRODUCT_NAME := tx_rpi3b_plus
PRODUCT_MODEL := TX Android (Raspberry Pi 3B+)
