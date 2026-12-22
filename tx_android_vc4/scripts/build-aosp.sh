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
export TX_GPU="${TX_GPU:-vc4}"
export USE_CCACHE=1
export CCACHE_DIR=/ccache
export ALLOW_MISSING_DEPENDENCIES=true
# Android 8.1 still compiles Java with Jack; keep its server inside the CI runner's RAM
export ANDROID_JACK_VM_ARGS="-Dfile.encoding=UTF-8 -XX:+TieredCompilation -Xmx2g"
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
if [ "$TX_GPU" = vc4 ]; then
  # Mesa's EGL includes <android/native_window.h>, which in 8.1 lives in frameworks/native/libs/nativewindow.
  # Copy only the android/ headers: adding the whole nativewindow include dir would shadow system/window.h.
  mkdir -p external/mesa3d/tx_include/android
  cp -f frameworks/native/libs/nativewindow/include/android/*.h frameworks/native/libs/arect/include/android/*.h external/mesa3d/tx_include/android/
  ls external/mesa3d/tx_include/android/
  EGLMK=$(grep -rlE "^LOCAL_MODULE *:= *libGLES_mesa" external/mesa3d --include=Android.mk | head -n1); echo "libGLES_mesa defined in: $EGLMK"
  if ! grep -q TX_NATIVEWINDOW "$EGLMK"; then
    sed -i '0,/^LOCAL_MODULE *:= *libGLES_mesa/s##LOCAL_C_INCLUDES += external/mesa3d/tx_include \# TX_NATIVEWINDOW\
LOCAL_MODULE := libGLES_mesa#' "$EGLMK"
  fi
  grep -n -B1 -A1 TX_NATIVEWINDOW "$EGLMK" || { echo "ERROR: could not patch $EGLMK"; grep -n LOCAL_MODULE "$EGLMK"; exit 1; }
  # Mesa 17 installs one gallium_dri.so; the loader asks for <driver>_dri.so, so add that name ourselves.
  make -j"${JOBS:-4}" WITH_DEXPREOPT=false libGLES_mesa gallium_dri gralloc.minigbm hwcomposer.drm
  ln -sf gallium_dri.so "$ANDROID_PRODUCT_OUT/system/lib/dri/vc4_dri.so"
  ls -l "$ANDROID_PRODUCT_OUT/system/lib/dri/" "$ANDROID_PRODUCT_OUT/system/lib/egl/" "$ANDROID_PRODUCT_OUT/vendor/lib/hw/" || true
fi
make -j"${JOBS:-4}" WITH_DEXPREOPT=false systemimage vendorimage ramdisk
