#!/usr/bin/env bash
# Cross-builds the Raspberry Pi kernel for TX Android (runs on the CI host, not in the AOSP container).
# Usage: scripts/build-kernel.sh <workdir>   -> <workdir>/kernel-out/{arch/arm/boot/zImage,dts,...}
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$(realpath -m "${1:?usage: build-kernel.sh <workdir>}")"
BRANCH="${KERNEL_BRANCH:-rpi-4.14.y}"
OUT="$WORK/kernel-out"
SRC="$WORK/linux"

mkdir -p "$WORK"
[ -d "$SRC" ] || git clone --depth=1 -b "$BRANCH" https://github.com/raspberrypi/linux "$SRC"

# 4.14 is old: build it with GCC 9 (newer host/cross compilers break the 4.14 tree).
CROSS="${CROSS_COMPILE:-arm-linux-gnueabihf-}"
CC_BIN="${KERNEL_CC:-${CROSS}gcc-9}"
HOSTCC_BIN="${KERNEL_HOSTCC:-gcc-9}"
command -v "$CC_BIN" >/dev/null || { CC_BIN="${CROSS}gcc"; echo "WARN: gcc-9 cross compiler not found, using $CC_BIN"; }
command -v "$HOSTCC_BIN" >/dev/null || { HOSTCC_BIN=gcc; echo "WARN: gcc-9 not found, using host gcc"; }
KMAKE=(make -C "$SRC" O="$OUT" ARCH=arm CROSS_COMPILE="$CROSS" CC="$CC_BIN" HOSTCC="$HOSTCC_BIN" HOSTCFLAGS="-fcommon")

"$ROOT/scripts/gen-dts.sh" "$SRC/arch/arm/boot/dts"

# Host-tool fix: scripts/selinux/{genheaders,mdp} include security/selinux/include/classmap.h, which stops the
# build with "#error New address family defined" when the HOST glibc's PF_MAX (46 on Ubuntu 22.04+) is bigger than
# the 44 the 4.14 tree knows. The guard is only a sanity check for the host tools; the kernel's own AF_MAX is 44.
CLASSMAP="$SRC/security/selinux/include/classmap.h"
sed -i 's|^#error New address family defined, please update secclass_map\.|/* TX Android: guard disabled, newer host glibc reports a larger PF_MAX than 4.14 knows */|' "$CLASSMAP"
if grep -q '^#error New address family defined' "$CLASSMAP"; then echo "ERROR: could not patch $CLASSMAP"; exit 1; fi

# android-rpi's kernel marks EVERY DRM client as authenticated (upstream: only root). drm_gralloc runs as a normal
# user and needs GEM_FLINK/GEM_OPEN (DRM_AUTH) on /dev/dri/card0; without this, vc4 buffer allocation fails (-EACCES).
DRMF="$SRC/drivers/gpu/drm/drm_file.c"
sed -i 's|priv->authenticated = capable(CAP_SYS_ADMIN);|priv->authenticated = 1; /* TX Android: as android-rpi arpi-4.14.y */|' "$DRMF"
grep -q 'priv->authenticated = 1; /\* TX Android' "$DRMF" || { echo "ERROR: could not patch $DRMF"; exit 1; }

FRAGS=("$ROOT/device/txandroid/rpi3-common/kernel/tx_rpi3.fragment" "$ROOT/device/txandroid/rpi3-common/kernel/tx_vc4.fragment")
"${KMAKE[@]}" bcm2709_defconfig
(cd "$SRC" && scripts/kconfig/merge_config.sh -m -O "$OUT" "$OUT/.config" "${FRAGS[@]}")
"${KMAKE[@]}" olddefconfig

# merge_config silently drops symbols that do not exist on this branch; fail on the ones Android cannot live without.
need_y="VMSPLIT_3G ANDROID_BINDER_IPC ASHMEM SYNC_FILE SECURITY_SELINUX SECURITY_SELINUX_BOOTPARAM_VALUE FB_BCM2708 CFG80211 BT_HCIUART DRM_VC4 CMA DMA_CMA"
need_m="BRCMFMAC BRCMUTIL"
bad=0
grep -q "^CONFIG_ARCH_MMAP_RND_BITS=16" "$OUT/.config" && echo "  [ok]      CONFIG_ARCH_MMAP_RND_BITS=16" || { echo "  [MISSING] CONFIG_ARCH_MMAP_RND_BITS=16"; bad=1; }
for s in $need_y; do grep -q "^CONFIG_${s}=[y1]" "$OUT/.config" && echo "  [ok]      CONFIG_${s}=y" || { echo "  [MISSING] CONFIG_${s}=y"; bad=1; }; done
echo "  audio/wifi symbols:"; grep -E "^CONFIG_(SND_BCM2835|SND_ARM|BCM2835_VCHIQ|BCM2708_VCHIQ|BCM_VIDEOCORE|BRCMFMAC|BRCMUTIL)=" "$OUT/.config" || echo "  [WARN audio] no bcm2835 audio symbols in .config"
for s in $need_m; do grep -q "^CONFIG_${s}=m" "$OUT/.config" && echo "  [ok]      CONFIG_${s}=m" || { echo "  [MISSING] CONFIG_${s}=m"; bad=1; }; done
grep -q "^CONFIG_ANDROID_BINDER_IPC_32BIT=y" "$OUT/.config" && { echo "  [WRONG]   CONFIG_ANDROID_BINDER_IPC_32BIT must be off for Android 8"; bad=1; }
grep -q '^CONFIG_ANDROID_BINDER_DEVICES=.*hwbinder' "$OUT/.config" || { echo "  [WRONG]   binder devices must include hwbinder,vndbinder"; bad=1; }
[ "$bad" = 0 ] || { echo "ERROR: kernel config is missing required Android options"; exit 1; }

"${KMAKE[@]}" -j"$(nproc)" zImage modules dtbs
"${KMAKE[@]}" modules_install INSTALL_MOD_PATH="$OUT/mod" INSTALL_MOD_STRIP=1

# Stage the Wi-Fi modules where the AOSP build installs them to /vendor/lib/modules
STAGE="$ROOT/vendor/txandroid/modules"
rm -rf "$STAGE"; mkdir -p "$STAGE"
for m in brcmutil brcmfmac; do
  f="$(find "$OUT/mod" -name "$m.ko" | head -n1)"
  [ -n "$f" ] || { echo "ERROR: $m.ko was not built"; exit 1; }
  cp "$f" "$STAGE/"
done

for d in bcm2710-rpi-3-b-plus bcm2710-rpi-3-a-plus bcm2710-rpi-cm3 bcm2710-rpi-zero-2-w; do
  [ -f "$OUT/arch/arm/boot/dts/$d.dtb" ] || { echo "ERROR: $d.dtb was not built"; exit 1; }
done
[ -f "$OUT/arch/arm/boot/dts/overlays/vc4-kms-v3d.dtbo" ] || { echo "ERROR: vc4-kms-v3d.dtbo was not built"; exit 1; }
echo "Kernel build done: $OUT/arch/arm/boot/zImage"
