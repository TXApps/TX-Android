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

# Wi-Fi. For every <fw> in WIFI_FW stage <fw>.bin (required), <fw>.txt and <fw>.clm_blob (optional) under the generic
# names the 4.14 brcmfmac driver requests. In the repo the generic .bin names are Debian-alternatives symlinks that
# point at files that do not exist (e.g. brcmfmac43455-sdio.bin -> ../cypress/cyfmac43455-sdio.bin), so each file is
# looked up in this order and the first one that really exists wins:
#   1. board specific  brcm/<fw>.<WIFI_FW_BOARD>.<ext>      (only if WIFI_FW_BOARD is set in device.conf)
#   2. generic         brcm/<fw>.<ext>
#   3. cypress         cypress/cyfmac<chip>.<ext> and cypress/cyfmac<chip>-standard.<ext>
FWDIR="$WORK/firmware-nonfree/debian/config/brcm80211"
for fw in ${WIFI_FW:-}; do
  cy="cyfmac${fw#brcmfmac}"
  for ext in bin txt clm_blob; do
    src=""
    for cand in ${WIFI_FW_BOARD:+"$FWDIR/brcm/${fw}.${WIFI_FW_BOARD}.${ext}"} \
                "$FWDIR/brcm/${fw}.${ext}" \
                "$FWDIR/cypress/${cy}.${ext}" \
                "${FWDIR}/cypress/${cy%-sdio}-sdio-standard.${ext}"; do
      [ -e "$cand" ] && { src="$cand"; break; }     # -e follows symlinks, so dangling ones are skipped
    done
    if [ -n "$src" ]; then
      cp -L "$src" "$DST/${fw}.${ext}"; echo "Wi-Fi  ${fw}.${ext}  <- ${src#"$FWDIR"/}"
    elif [ "$ext" = bin ]; then
      echo "ERROR: no usable ${fw}.bin in RPi-Distro/firmware-nonfree (bullseye)"; exit 1
    else
      echo "note   ${fw}.${ext} not available (optional)"
    fi
  done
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
