#!/usr/bin/env bash
# rpi-4.14.y has no device tree for the Pi 3A+ or the Zero 2 W. Both use the same BCM2710 SoC as
# the Pi 3, so derive their dts from the closest board and register them in the dts Makefile.
#   3A+      <- bcm2710-rpi-3-b-plus.dts (same Wi-Fi/BT chip; the LAN7515 hub node is simply unused)
#   Zero 2 W <- bcm2710-rpi-3-b.dts      (the SMSC ethernet node is simply unused)
# Usage: gen-dts.sh <kernel-src>/arch/arm/boot/dts
set -euo pipefail
D="${1:?dts dir}"

gen() { # <src.dts> <dst.dts> <old compatible> <new compatible> <old model> <new model>
  local src="$D/$1" dst="$D/$2"
  [ -f "$src" ] || { echo "ERROR: $src not found"; exit 1; }
  [ -f "$dst" ] && return 0
  sed -e "s|\"$3\"|\"$4\"|" -e "s|model = \"$5\";|model = \"$6\";|" "$src" > "$dst"
  grep -q "model = \"$6\";" "$dst" && grep -q "\"$4\"" "$dst" \
    || { echo "ERROR: could not patch $dst (compatible/model strings changed in this branch?)"; exit 1; }
  echo "generated $2"
}

gen bcm2710-rpi-3-b-plus.dts bcm2710-rpi-3-a-plus.dts \
    "raspberrypi,3-model-b-plus" "raspberrypi,3-model-a-plus" \
    "Raspberry Pi 3 Model B+" "Raspberry Pi 3 Model A+"
gen bcm2710-rpi-3-b.dts bcm2710-rpi-zero-2-w.dts \
    "raspberrypi,3-model-b" "raspberrypi,model-zero-2-w" \
    "Raspberry Pi 3 Model B" "Raspberry Pi Zero 2 W"

# Register both in the dts Makefile (4.14 lists them in one backslash-continued dtb-$(CONFIG_ARCH_BCM2835) block
# that ends with bcm2710-rpi-cm3.dtb).
if ! grep -q 'bcm2710-rpi-zero-2-w.dtb' "$D/Makefile"; then
  grep -q 'bcm2710-rpi-cm3.dtb' "$D/Makefile" || { echo "ERROR: anchor bcm2710-rpi-cm3.dtb not in $D/Makefile"; exit 1; }
  sed -i '/bcm2710-rpi-cm3\.dtb/a\
dtb-$(CONFIG_ARCH_BCM2835) += bcm2710-rpi-3-a-plus.dtb bcm2710-rpi-zero-2-w.dtb' "$D/Makefile"
  grep -q 'bcm2710-rpi-zero-2-w.dtb' "$D/Makefile" || { echo "ERROR: Makefile patch failed"; exit 1; }
  echo "registered new dtbs in Makefile"
fi
