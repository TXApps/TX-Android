#!/usr/bin/env bash
# Assembles a flashable SD card image (needs sudo + loop devices; works on GitHub runners).
# Usage: scripts/mkimg.sh <device-dir> <aosp-product-out> <kernel-out> <rpi-firmware-repo> <dest-dir>
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEV="${1:?device dir, e.g. rpi3b_plus}"
PRODUCT_OUT="${2:?out/target/product/<device>}"
KOUT="${3:?kernel-out dir}"
FW="${4:?raspberrypi/firmware checkout}"
DEST="$(realpath -m "${5:?destination dir}")"

# shellcheck disable=SC1090
source "$ROOT/device/txandroid/$DEV/device.conf"
GPU="${GPU:-vc4}"
CMA="${CMA:-128}"
SUFFIX=""; [ "$GPU" = vc4 ] && SUFFIX="-vc4"
IMG="$DEST/TX-Android-8.1-Go-${DEV}${SUFFIX}.img"
mkdir -p "$DEST"

for f in system.img vendor.img ramdisk.img; do
  [ -f "$PRODUCT_OUT/$f" ] || { echo "ERROR: missing $PRODUCT_OUT/$f"; exit 1; }
done
[ -f "$KOUT/arch/arm/boot/zImage" ]              || { echo "ERROR: kernel zImage missing"; exit 1; }
[ -f "$KOUT/arch/arm/boot/dts/$DTB" ]            || { echo "ERROR: $DTB was not built"; exit 1; }
[ "$(stat -c %s "$PRODUCT_OUT/system.img")" -le 1610612736 ] || { echo "ERROR: system.img larger than the 1.5G partition"; exit 1; }
[ "$(stat -c %s "$PRODUCT_OUT/vendor.img")" -le 268435456 ]  || { echo "ERROR: vendor.img larger than the 256M partition"; exit 1; }

rm -f "$IMG"
truncate -s 4G "$IMG"
# 512-byte sectors:  p1 boot 128M | p2 system 1.5G | p3 vendor 256M | p4 data = rest
sfdisk "$IMG" <<EOF
label: dos
unit: sectors
start=8192,    size=262144,  type=c, bootable
start=270336,  size=3145728, type=83
start=3416064, size=524288,  type=83
start=3940352,               type=83
EOF

LOOP="$(sudo losetup -fP --show "$IMG")"
cleanup() { mountpoint -q "$DEST/mnt-boot" 2>/dev/null && sudo umount "$DEST/mnt-boot" || true; sudo losetup -d "$LOOP" 2>/dev/null || true; }
trap cleanup EXIT

# the /dev/loopXpN nodes can show up a moment after losetup returns
sudo udevadm settle 2>/dev/null || true
for _ in $(seq 1 20); do
  [ -b "${LOOP}p4" ] && break
  sudo partprobe "$LOOP" 2>/dev/null || true
  sleep 0.5
done
[ -b "${LOOP}p4" ] || { echo "ERROR: partition devices of $LOOP did not appear"; exit 1; }

sudo mkfs.vfat -F 32 -n TXBOOT "${LOOP}p1"
sudo dd if="$PRODUCT_OUT/system.img" of="${LOOP}p2" bs=4M conv=fsync status=none
sudo dd if="$PRODUCT_OUT/vendor.img" of="${LOOP}p3" bs=4M conv=fsync status=none
# /data starts empty; Android formats/encrypts it on first boot ("formattable" in fstab)
sudo mkfs.ext4 -q -L userdata "${LOOP}p4"

# ---- boot partition ----
mkdir -p "$DEST/mnt-boot"
sudo mount "${LOOP}p1" "$DEST/mnt-boot"
B="$DEST/mnt-boot"
sudo cp "$FW/boot/bootcode.bin" "$FW/boot/start.elf" "$FW/boot/fixup.dat" "$B/"
sudo cp "$KOUT/arch/arm/boot/zImage" "$B/kernel7.img"
sudo cp "$KOUT/arch/arm/boot/dts/$DTB" "$B/"
sudo cp "$PRODUCT_OUT/ramdisk.img" "$B/ramdisk.img"

if [ "$GPU" = vc4 ]; then
  DISPLAY_CFG="# Display + GPU: VC4 KMS (Mesa vc4, minigbm gralloc, drm_hwcomposer); CMA pool ${CMA} MB
hdmi_force_hotplug=1
hdmi_drive=2
disable_overscan=1
dtoverlay=vc4-kms-v3d,cma-${CMA}"
  sudo mkdir -p "$B/overlays"
  sudo cp "$KOUT/arch/arm/boot/dts/overlays/vc4-kms-v3d.dtbo" "$B/overlays/"
  VIDEO=" video=HDMI-A-1:1280x720@60"
else
  DISPLAY_CFG="# Display: 720p HDMI, 32-bit firmware framebuffer (/dev/graphics/fb0, software GLES)
hdmi_force_hotplug=1
hdmi_drive=2
hdmi_group=1
hdmi_mode=4
disable_overscan=1
framebuffer_width=1280
framebuffer_height=720
framebuffer_depth=32"
  VIDEO=""
fi

sudo tee "$B/config.txt" >/dev/null <<EOF
# TX Android 8.1 Go - ${DEVICE_NAME}
kernel=kernel7.img
device_tree=${DTB}
initramfs ramdisk.img 0x01f00000
gpu_mem=${GPU_MEM}

${DISPLAY_CFG}

# Audio / buses
dtparam=audio=on
dtparam=i2c_arm=on
dtparam=spi=on

# Serial console (Bluetooth keeps the PL011 on Pi 3 / Zero 2 W)
enable_uart=1
EOF

# one line, no trailing junk
printf '%s\n' "initrd=0x01f00000 dwc_otg.lpm_enable=0 console=serial0,115200 no_console_suspend root=/dev/ram0 elevator=noop rootwait androidboot.hardware=rpi3 androidboot.selinux=permissive${VIDEO}" \
  | sudo tee "$B/cmdline.txt" >/dev/null

sync
sudo umount "$B"
sudo losetup -d "$LOOP"; trap - EXIT
rmdir "$DEST/mnt-boot"

xz -T0 -6 -f "$IMG"
echo "Image ready: ${IMG}.xz"
