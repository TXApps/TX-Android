#!/usr/bin/env bash
# Runs INSIDE the build container (Ubuntu 16.04, OpenJDK 8, Python 2.7).
# Usage: build-aosp.sh <product-name> <variant>     e.g. build-aosp.sh tx_rpi3b_plus userdebug
set -eo pipefail

PRODUCT="${1:?product}"
VARIANT="${2:-userdebug}"

cd /aosp
export LC_ALL=C
# A bare `docker run` has no USER/LOGNAME/HOME user variables; the Jack wrapper (out/host/linux-x86/bin/jack) reads
# $USER under `set -u` and dies with "USER: unbound variable".
export USER="${USER:-root}"
export LOGNAME="${LOGNAME:-$USER}"
export HOME="${HOME:-/root}"
export USE_CCACHE=1
export CCACHE_DIR=/ccache
export ALLOW_MISSING_DEPENDENCIES=true
# Android 7.1 and 8.1 compile Java with Jack; keep its server inside the CI runner's RAM
export ANDROID_JACK_VM_ARGS="-Dfile.encoding=UTF-8 -XX:+TieredCompilation -Xmx4g"
export JACK_SERVER_VM_ARGUMENTS="$ANDROID_JACK_VM_ARGS"
ulimit -n 4096 || true

# GitHub's Actions cache is limited to ~10 GB per repository, so keep the (compressed) ccache well under that.
export CCACHE_COMPRESS=1
prebuilts/misc/linux-x86/ccache/ccache -M "${CCACHE_MAX:-7G}" >/dev/null 2>&1 || true

# envsetup/lunch are not nounset-clean
source build/envsetup.sh
lunch "${PRODUCT}-${VARIANT}"

# system + vendor partitions and the ramdisk that the Pi firmware boots next to the kernel
# WITH_DEXPREOPT=false: the host dex2oatd cannot load the boot image it just built inside the container
# ("ANDROID_DATA not set and /data does not exist"). Without preopt the device compiles on first boot.
# android-rpi wiki "Use HAL_PIXEL_FORMAT_BGRA_8888": KMS drivers accept ARGB8888 (BGRA), not ABGR8888 (RGBA);
# eglApi.cpp must create window surfaces / client buffers as BGRA_8888 (Nougat eglApi.cpp).
EGL=frameworks/native/opengl/libs/EGL/eglApi.cpp
if [ -f "$EGL" ] && ! grep -q TX_BGRA "$EGL"; then
  n=$(grep -c "format = HAL_PIXEL_FORMAT_RGBA_8888;" "$EGL" || true)
  echo "TX_BGRA: $n occurrence(s) in $EGL"
  [ "$n" -ge 1 ] || { echo "ERROR: BGRA patch target not found in $EGL" >&2; exit 1; }
  sed -i 's/format = HAL_PIXEL_FORMAT_RGBA_8888;/format = HAL_PIXEL_FORMAT_BGRA_8888; \/\/ TX_BGRA/' "$EGL"
  grep -n TX_BGRA "$EGL"
fi

# android-rpi graphics stack (local manifest: external/mesa3d fork, external/drm_gralloc, hardware/rpi).
# hardware/rpi also ships its own audio.primary.rpi3, which would clash with ours (ours picks the ALSA card by name).
rm -rf hardware/rpi/audio
# android-rpi names the HAL modules gralloc.$(TARGET_PRODUCT) / hwcomposer.$(TARGET_PRODUCT): their product is called
# "rpi3", ours is tx_rpi3*, but the HAL loader looks for ro.hardware (= rpi3). Pin the module names.
grep -rln 'TARGET_PRODUCT' hardware/rpi external/drm_gralloc --include=Android.mk 2>/dev/null | while read -r f; do
  sed -i 's/\$(TARGET_PRODUCT)/rpi3/g' "$f"; echo "pinned TARGET_PRODUCT -> rpi3 in $f"
done
ls hardware/rpi external/drm_gralloc | head -20

{  # android-rpi userspace stack: Mesa (libGLES_mesa), gralloc.rpi3 (libgralloc_drm), hwcomposer.rpi3
  if [ -n "${TX_CHECK_ONLY:-}" ]; then
    # Compile-check mode: keep going after the first error so that ALL problems show up in one run.
    set +e
    make -k -j"${JOBS:-4}" WITH_DEXPREOPT=false NINJA_ARGS="-k 0" libGLES_mesa gralloc.rpi3 hwcomposer.rpi3 audio.primary.rpi3 libbt-vendor wpa_supplicant 2>&1 | tee /tmp/rpi-check.log
    RC=${PIPESTATUS[0]}
    echo "================ RPI STACK CHECK SUMMARY (exit $RC) ================"
    grep -E "error:|fatal error|undefined reference|No rule to make|FAILED:" /tmp/rpi-check.log | sed 's/^.*\(external\|hardware\|out\)\//\1\//' | sort | uniq -c | sort -rn | head -80
    ls -l "$ANDROID_PRODUCT_OUT/system/lib/egl/" "$ANDROID_PRODUCT_OUT/system/lib/hw/" "$ANDROID_PRODUCT_OUT/vendor/lib/hw/" "$ANDROID_PRODUCT_OUT/vendor/lib/" 2>&1 | head -40
    exit $RC
  fi
  make -j"${JOBS:-4}" WITH_DEXPREOPT=false libGLES_mesa gralloc.rpi3 hwcomposer.rpi3 audio.primary.rpi3 libbt-vendor wpa_supplicant
  ls -l "$ANDROID_PRODUCT_OUT/system/lib/egl/" "$ANDROID_PRODUCT_OUT/system/lib/hw/" || true
}
make -j"${JOBS:-4}" WITH_DEXPREOPT=false systemimage vendorimage ramdisk
