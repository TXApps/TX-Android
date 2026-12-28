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
# Android 8.1 still compiles Java with Jack; keep its server inside the CI runner's RAM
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
# eglApi.cpp must create window surfaces / client buffers as BGRA_8888 (one place in 8.1 plus the RGBX no-alpha case).
EGL=frameworks/native/opengl/libs/EGL/eglApi.cpp
if [ -f "$EGL" ] && ! grep -q TX_BGRA "$EGL"; then
  n=$(grep -c "format = HAL_PIXEL_FORMAT_RGBA_8888;" "$EGL" || true)
  echo "TX_BGRA: $n occurrence(s) in $EGL"
  [ "$n" -ge 1 ] || { echo "ERROR: BGRA patch target not found in $EGL" >&2; exit 1; }
  sed -i 's/format = HAL_PIXEL_FORMAT_RGBA_8888;/format = HAL_PIXEL_FORMAT_BGRA_8888; \/\/ TX_BGRA/' "$EGL"
  # no-alpha window configs pick RGBX_8888 -> minigbm XBGR8888, which the vc4 backend does not support either
  sed -i 's/format = HAL_PIXEL_FORMAT_RGBX_8888;/format = HAL_PIXEL_FORMAT_BGRA_8888; \/\/ TX_BGRA/' "$EGL"
  grep -n TX_BGRA "$EGL"
fi

# HAL RGBA_8888/RGBX_8888 map to DRM ABGR8888/XBGR8888 in minigbm, which the vc4 backend cannot allocate (log: "Unsupported
# combination -- HAL format: 1 ... drv_format: AB24"). The mouse cursor sprite (25x25 RGBA) fails because of it, so no pointer
# is drawn. Map them to ARGB8888/XRGB8888 (CPU-drawn RGBA content only gets R/B swapped; GPU surfaces are already BGRA above).
CGH=external/minigbm/cros_gralloc/cros_gralloc_helpers.cc
if [ -f "$CGH" ] && ! grep -q TX_RGBA_AS_ARGB "$CGH"; then
  perl -0pi -e 's/(case HAL_PIXEL_FORMAT_RGBA_8888:\s*return )DRM_FORMAT_ABGR8888;/$1DRM_FORMAT_ARGB8888; \/\/ TX_RGBA_AS_ARGB/; s/(case HAL_PIXEL_FORMAT_RGBX_8888:\s*return )DRM_FORMAT_XBGR8888;/$1DRM_FORMAT_XRGB8888; \/\/ TX_RGBA_AS_ARGB/' "$CGH"
  [ "$(grep -c TX_RGBA_AS_ARGB "$CGH")" = 2 ] || { echo "ERROR: minigbm RGBA patch not applied" >&2; exit 1; }
  grep -n TX_RGBA_AS_ARGB "$CGH"
fi

# drm_hwcomposer Init() runs CreateDisplayPipe() on every connector. The Pi's Composite-1 (VEC) connector is neither
# internal nor external, gets display -1 and fails with -ENODEV, so the composer service never registers (log: "Failed
# CreateDisplayPipe 43 with -19", SurfaceFlinger waits for IComposer forever). Skip connectors without a display number.
DHC=external/drm_hwcomposer/drmdevice.cpp
if [ -f "$DHC" ] && ! grep -q TX_SKIP_NODISPLAY "$DHC"; then
  perl -0pi -e 's/(for \(auto &conn : connectors_\) \{\n)(\s+ret = CreateDisplayPipe\(conn\.get\(\)\);)/$1    if (conn->display() < 0) continue; \/\/ TX_SKIP_NODISPLAY\n$2/' "$DHC"
  grep -c TX_SKIP_NODISPLAY "$DHC" | grep -qx 1 || { echo "ERROR: drm_hwcomposer patch not applied" >&2; exit 1; }
  grep -n -B1 -A2 TX_SKIP_NODISPLAY "$DHC"
fi

# minigbm (oreo-mr1-1.2-iot) only defines DRV_I915/DRV_MESON from BOARD_GPU_DRIVERS: vc4.c is wrapped in #ifdef DRV_VC4,
# so without this the vc4 backend is not compiled in and gralloc fails with "Failed to initialize driver" on the Pi.
MGM=external/minigbm/Android.mk
if [ -f "$MGM" ] && ! grep -q TX_DRV_VC4 "$MGM"; then
  awk '/^include \$\(CLEAR_VARS\)/ && !d {print "# TX_DRV_VC4\nifneq ($(filter vc4, $(BOARD_GPU_DRIVERS)),)\nMINIGBM_CPPFLAGS += -DDRV_VC4\nMINIGBM_CFLAGS += -DDRV_VC4\nendif\n"; d=1} {print}' "$MGM" > "$MGM.tx" && mv "$MGM.tx" "$MGM"
  grep -n -B1 -A3 TX_DRV_VC4 "$MGM"
  grep -q "DRV_VC4" "$MGM" || { echo "ERROR: DRV_VC4 patch failed" >&2; exit 1; }
fi

{  # VC4 userspace stack (Mesa vc4 + minigbm + drm_hwcomposer)
  # Mesa's EGL needs <android/native_window.h> and <system/window.h> (nativewindow, which pulls in nativebase and arect).
  NWINC="frameworks/native/libs/nativewindow/include frameworks/native/libs/nativebase/include frameworks/native/libs/arect/include"
  for d in $NWINC; do [ -d "$d" ] || { echo "ERROR: missing $d"; exit 1; }; done
  EGLMK=$(grep -rlE "^LOCAL_MODULE *:= *libGLES_mesa" external/mesa3d --include=Android.mk | head -n1); echo "libGLES_mesa defined in: $EGLMK"
  if ! grep -q TX_NATIVEWINDOW "$EGLMK"; then
    awk -v inc="$NWINC" '!d && /^LOCAL_MODULE *:= *libGLES_mesa/ {print "LOCAL_C_INCLUDES += " inc " # TX_NATIVEWINDOW"; d=1} {print}' "$EGLMK" > "$EGLMK.tx" && mv "$EGLMK.tx" "$EGLMK"
  fi
  grep -n -B1 -A1 TX_NATIVEWINDOW "$EGLMK" || { echo "ERROR: could not patch $EGLMK"; grep -n LOCAL_MODULE "$EGLMK"; exit 1; }
  # drm_hwcomposer compiles its generic importer for every backend and includes <gralloc_handle.h>, a header no 8.1 repo ships.
  # With BUFFER_IMPORTER=minigbm the importer is never used, so a minimal header is enough to compile.
  HWCMK=external/drm_hwcomposer/Android.mk
  mkdir -p external/drm_hwcomposer/tx_include
  cat > external/drm_hwcomposer/tx_include/gralloc_handle.h <<'HDR'
#ifndef TX_GRALLOC_HANDLE_H
#define TX_GRALLOC_HANDLE_H
#include <cutils/native_handle.h>
#include <hardware/gralloc.h>
struct gralloc_handle_t {
  native_handle_t base;
  int prime_fd;
  int width;
  int height;
  int format;
  int usage;
  int stride;
};
static inline gralloc_handle_t *gralloc_handle(buffer_handle_t h) {
  return (gralloc_handle_t *)h;
}
#endif
HDR
  if ! grep -q TX_GRALLOCINC "$HWCMK"; then
    awk '!d && /^LOCAL_MODULE *:= *hwcomposer\.drm/ {print "LOCAL_C_INCLUDES += $(LOCAL_PATH)/tx_include # TX_GRALLOCINC"; d=1} {print}' "$HWCMK" > "$HWCMK.tx" && mv "$HWCMK.tx" "$HWCMK"
  fi
  grep -n TX_GRALLOCINC "$HWCMK" || { echo "ERROR: gralloc include not added"; exit 1; }
  # The 8.1 libdrm headers predate the plane rotation defines that this drm_hwcomposer uses (values from the kernel UAPI).
  HWC=external/drm_hwcomposer/drmdisplaycompositor.cpp
  if ! grep -q TX_ROTATE "$HWC"; then
    awk '!d && /^#include/ {print "// TX_ROTATE\n#ifndef DRM_MODE_ROTATE_0\n#define DRM_MODE_ROTATE_0 (1<<0)\n#define DRM_MODE_ROTATE_90 (1<<1)\n#define DRM_MODE_ROTATE_180 (1<<2)\n#define DRM_MODE_ROTATE_270 (1<<3)\n#endif\n#ifndef DRM_MODE_REFLECT_X\n#define DRM_MODE_REFLECT_X (1<<4)\n#define DRM_MODE_REFLECT_Y (1<<5)\n#endif"; d=1} {print}' "$HWC" > "$HWC.tx" && mv "$HWC.tx" "$HWC"
  fi
  grep -n -A12 TX_ROTATE "$HWC" | head -14
  # Mesa 17 installs one gallium_dri.so; the loader asks for <driver>_dri.so, so add that name ourselves.
  if [ -n "${TX_CHECK_ONLY:-}" ]; then
    # Compile-check mode: keep going after the first error so that ALL VC4 build problems show up in one run.
    set +e
    NINJA_ARGS="-k 0" make -k -j"${JOBS:-4}" WITH_DEXPREOPT=false NINJA_ARGS="-k 0" libGLES_mesa gallium_dri gralloc.minigbm hwcomposer.drm 2>&1 | tee /tmp/vc4-check.log
    RC=${PIPESTATUS[0]}
    echo "================ VC4 CHECK SUMMARY (exit $RC) ================"
    grep -E "error:|fatal error|undefined reference|No rule to make|FAILED:" /tmp/vc4-check.log | sed 's/^.*\(external\|out\)\//\1\//' | sort | uniq -c | sort -rn | head -80
    ls -l "$ANDROID_PRODUCT_OUT/system/lib/egl/" "$ANDROID_PRODUCT_OUT/system/lib/dri/" "$ANDROID_PRODUCT_OUT/system/lib/hw/" "$ANDROID_PRODUCT_OUT/vendor/lib/egl/" "$ANDROID_PRODUCT_OUT/vendor/lib/hw/" 2>&1 | head -40
    exit $RC
  fi
  make -j"${JOBS:-4}" WITH_DEXPREOPT=false libGLES_mesa gallium_dri gralloc.minigbm hwcomposer.drm
  ln -sf gallium_dri.so "$ANDROID_PRODUCT_OUT/system/lib/dri/vc4_dri.so"
  ls -l "$ANDROID_PRODUCT_OUT/system/lib/dri/" "$ANDROID_PRODUCT_OUT/system/lib/egl/" "$ANDROID_PRODUCT_OUT/vendor/lib/hw/" || true
}
make -j"${JOBS:-4}" WITH_DEXPREOPT=false systemimage vendorimage ramdisk
