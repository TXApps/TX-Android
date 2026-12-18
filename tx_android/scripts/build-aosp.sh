#!/usr/bin/env bash
# Runs INSIDE the build container (Ubuntu 16.04, OpenJDK 8, Python 2.7).
# Usage: build-aosp.sh <product-name> <variant>     e.g. build-aosp.sh tx_rpi3b_plus userdebug
set -eo pipefail

PRODUCT="${1:?product}"
VARIANT="${2:-userdebug}"

cd /aosp
export LC_ALL=C
export USE_CCACHE=1
export CCACHE_DIR=/ccache
export ALLOW_MISSING_DEPENDENCIES=true
# Android 8.1 still compiles Java with Jack; keep its server inside the CI runner's RAM
export ANDROID_JACK_VM_ARGS="-Dfile.encoding=UTF-8 -XX:+TieredCompilation -Xmx3g"
export JACK_SERVER_VM_ARGUMENTS="$ANDROID_JACK_VM_ARGS"
ulimit -n 4096 || true

prebuilts/misc/linux-x86/ccache/ccache -M 30G >/dev/null 2>&1 || true

# envsetup/lunch are not nounset-clean
source build/envsetup.sh
lunch "${PRODUCT}-${VARIANT}"

# system + vendor partitions and the ramdisk that the Pi firmware boots next to the kernel
make -j"${JOBS:-4}" systemimage vendorimage ramdisk
