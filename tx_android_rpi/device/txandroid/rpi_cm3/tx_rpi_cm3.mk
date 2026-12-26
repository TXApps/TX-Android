# TX Android (Android 8.1 Go) - Raspberry Pi Compute Module 3 (1 GB)
TX_RAM_MB := 1024
$(call inherit-product, device/txandroid/rpi3-common/device-common.mk)

PRODUCT_DEVICE := rpi_cm3
PRODUCT_NAME := tx_rpi_cm3
PRODUCT_MODEL := TX Android (Raspberry Pi CM3)
