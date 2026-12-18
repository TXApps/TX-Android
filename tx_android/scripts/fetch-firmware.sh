#!/usr/bin/env bash
# Fetches the Raspberry Pi boot firmware plus the Broadcom Wi-Fi / Bluetooth firmware for one device.
# Usage: scripts/fetch-firmware.sh <workdir> <device-dir-name>      e.g. ... work rpi3b_plus
# Result: <workdir>/rpi-firmware (boot files), vendor/txandroid/firmware/brcm/* (installed to /vendor/firmware/brcm)
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$(realpath -m "${1:?workdir}")"
DEV="${2:?device dir name, e.g. rpi3b_plus}"
# shellcheck disable=SC1090
source "$ROOT/device/txandroid/$DEV/device.conf"

mkdir -p "$WORK"
[ -d "$WORK/rpi-firmware" ]     || git clone --depth=1 https://github.com/raspberrypi/firmware           "$WORK/rpi-firmware"
# Only the bullseye branch ships the generic names (brcmfmac43455-sdio.bin ...) that the 4.14 driver asks for
# (as symlinks into ../cypress/); trixie only has board-specific names.
[ -d "$WORK/firmware-nonfree" ] || git clone --depth=1 -b bullseye https://github.com/RPi-Distro/firmware-nonfree "$WORK/firmware-nonfree"
[ -d "$WORK/bluez-firmware" ]   || git clone --depth=1 https://github.com/RPi-Distro/bluez-firmware     "$WORK/bluez-firmware"

DST="$ROOT/vendor/txandroid/firmware/brcm"
rm -rf "$ROOT/vendor/txandroid/firmware"; mkdir -p "$DST"

# Wi-Fi: <name>.bin / .txt / .clm_blob (symlinks are dereferenced)
for fw in ${WIFI_FW:-}; do
  n=0
  while IFS= read -r f; do cp -L "$f" "$DST/"; n=$((n+1)); done \
    < <(find "$WORK/firmware-nonfree/debian/config/brcm80211/brcm" \( -type f -o -type l \) -name "${fw}.*" )
  [ "$n" -gt 0 ] || { echo "ERROR: no Wi-Fi firmware ${fw}.* found in RPi-Distro/firmware-nonfree (bullseye)"; exit 1; }
  [ -s "$DST/${fw}.bin" ] || { echo "ERROR: ${fw}.bin is missing or a dangling symlink"; exit 1; }
  echo "Wi-Fi firmware ${fw}: $n file(s)"
done

# Bluetooth patch RAM files (.hcd)
for fw in ${BT_FW:-}; do
  f="$(find "$WORK/bluez-firmware" -not -path '*/.git/*' -name "$fw" | head -n1)"
  [ -n "$f" ] || { echo "ERROR: Bluetooth firmware $fw not found in RPi-Distro/bluez-firmware"; exit 1; }
  cp -L "$f" "$DST/"; echo "Bluetooth firmware $fw"
done

# Pi 3 boot files must exist
for f in bootcode.bin start.elf fixup.dat; do
  [ -f "$WORK/rpi-firmware/boot/$f" ] || { echo "ERROR: $f missing from raspberrypi/firmware"; exit 1; }
done
ls -la "$DST" || true
