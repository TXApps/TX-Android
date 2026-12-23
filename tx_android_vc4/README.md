<p align="center">
  <img src="docs/logo.jpg" alt="TX Android" width="520">
</p>

<h3 align="center">Android 8.1 Go for the Raspberry Pi 3 family</h3>

<p align="center">
  Raspberry Pi 3A+ · 3B+ · Compute Module 3 · Zero 2 W
</p>

---

## What is TX Android?

**TX Android** is an Android 8.1 (Oreo, Go edition) build for small Raspberry Pi boards, built from plain AOSP.
It aims to give a 512 MB / 1 GB Pi a lightweight Android that you can build yourself, entirely on GitHub Actions,
without owning a build machine.

- **Android 8.1 Go**: AOSP `android-8.1.0` with the Android Go product configuration (zram swap, low-RAM heap and
  service tuning), so it stays usable on a 512 MB board.
- **One device tree, four boards**: a shared `rpi3-common` tree plus a thin per-board layer.
- **Fully automated build**: one workflow builds the kernel, fetches firmware, builds Android and produces a flashable SD card image.
- **Custom boot animation**: the TX Android logo, generated from the artwork in `docs/logo.jpg`.

> **Status: experimental, not yet built or booted.**
> The device trees, kernel configuration, scripts and workflow are written and syntax-checked, but a full AOSP build
> and a boot on real hardware have not been tested yet. Expect to fix things on the first runs. See
> [Known limitations](#known-limitations).

## Supported devices

| Device | Product (`lunch`) | RAM | Device tree | Wi-Fi / Bluetooth |
|---|---|---|---|---|
| Raspberry Pi 3 Model B+ | `tx_rpi3b_plus` | 1 GB | `bcm2710-rpi-3-b-plus.dtb` | CYW43455 / BCM4345C0 |
| Raspberry Pi 3 Model A+ | `tx_rpi3a_plus` | 512 MB | `bcm2710-rpi-3-a-plus.dtb` (generated) | CYW43455 / BCM4345C0 |
| Raspberry Pi Compute Module 3 | `tx_rpi_cm3` | 1 GB | `bcm2710-rpi-cm3.dtb` | none on board (use USB) |
| Raspberry Pi Zero 2 W | `tx_rpi_zero2w` | 512 MB | `bcm2710-rpi-zero-2-w.dtb` (generated) | CYW43436 (see limitations) |

The Linux 4.14 Raspberry Pi kernel has no device tree for the 3A+ or the Zero 2 W, so `scripts/gen-dts.sh` derives them
from the 3B+ and 3B device trees at build time. If the 3A+ does not boot with its generated tree, set
`DTB=bcm2710-rpi-3-b-plus.dtb` in `device/txandroid/rpi3a_plus/device.conf`.

## How it is put together

| Part | Source |
|---|---|
| Android | AOSP `android-8.1.0_r81` (branch is a workflow input) |
| Kernel | [`raspberrypi/linux`](https://github.com/raspberrypi/linux) `rpi-4.14.y` + `tx_rpi3.fragment` (Binder, ashmem, ION, SELinux, cgroups, zram, brcmfmac, Bluetooth HCI UART, DRM/VC4, CMA, 3G/1G split) |
| Graphics | VC4 hardware acceleration: Mesa 17 `vc4` Gallium driver (GLES), `minigbm` gralloc and `drm_hwcomposer` (HWC2) on the kernel's DRM/KMS driver (`vc4-kms-v3d` overlay). Experimental on Android 8.1 |
| HALs | audio (tinyalsa), lights, memtrack, GPS, Bluetooth, Wi-Fi, USB, power, keymaster, DRM |
| Boot | Raspberry Pi firmware loads `kernel7.img` and `ramdisk.img`; Android mounts `/system`, `/vendor`, `/data` from the SD card |
| Firmware | Raspberry Pi boot files, Broadcom Wi-Fi (`brcmfmac`) and Bluetooth (`.hcd`) firmware, fetched at build time |

The device tree is adapted from the LineageOS 15.1 Raspberry Pi 3 port
([`lineage-rpi/device_brcm_rpi3`](https://github.com/lineage-rpi/device_brcm_rpi3)), stripped of LineageOS dependencies
and extended to the 3A+, CM3 and Zero 2 W. See [`NOTICE`](NOTICE).

## Build with GitHub Actions

1. Push this repository to GitHub.
2. Open **Actions → Build TX Android (8.1 Go) → Run workflow** and choose:
   - **device**: one board, or `all` to build every board in separate jobs
   - **variant**: `userdebug` (default) or `eng`
   - **aosp_branch**: `android-8.1.0_r81` by default; use another 8.1 tag if it is missing
   - **kernel_branch**: `rpi-4.14.y` by default
   - **publish_release**: also attach the images to a GitHub Release
3. Download `TX-Android-8.1-Go-<device>.img.xz` from the run's artifacts.

A single device takes roughly 4–6 hours on a hosted runner. If a run hits the 6 hour limit, the ccache is saved;
run the workflow again to continue with a warm cache.

To build locally you need Ubuntu 16.04 (or the container in `docker/Dockerfile`) with OpenJDK 8, then:

```bash
source build/envsetup.sh
lunch tx_rpi3b_plus-userdebug
make -j$(nproc) systemimage vendorimage ramdisk
```

The kernel, firmware and SD card image are produced by the scripts in `scripts/` (the workflow shows the order).

## Flash it

```bash
xz -d TX-Android-8.1-Go-rpi3b_plus.img.xz
sudo dd if=TX-Android-8.1-Go-rpi3b_plus.img of=/dev/sdX bs=4M conv=fsync status=progress
```

Or write the `.img` with Raspberry Pi Imager or balenaEtcher. The image is 4 GB; to use a bigger card, grow the data
partition afterwards (`resize2fs` on `/dev/block/mmcblk0p4`).

| Partition | Mount | Filesystem | Size |
|---|---|---|---|
| p1 | `/boot` | FAT32 | 128 MiB (firmware, kernel, dtb, ramdisk, `config.txt`) |
| p2 | `/system` | ext4 | 1.5 GiB |
| p3 | `/vendor` | ext4 | 256 MiB |
| p4 | `/data` | ext4 | the rest of the card |

Video is 1280x720 over HDMI. A serial console is enabled (`enable_uart=1`, 115200 baud), which is the best way to
debug a board that does not boot.

## Repository layout

```
.github/workflows/build.yml     CI: kernel + firmware + AOSP + SD card image
docker/Dockerfile               Ubuntu 16.04 + OpenJDK 8 build container
scripts/build-kernel.sh         Kernel cross-build, Android config checks, Wi-Fi modules
scripts/gen-dts.sh              Generates the 3A+ and Zero 2 W device trees
scripts/fetch-firmware.sh       Pi boot, Wi-Fi and Bluetooth firmware
scripts/build-aosp.sh           lunch + make inside the container
scripts/mkimg.sh                Assembles the flashable SD card image
device/txandroid/rpi3-common/   Shared board config, HALs, ramdisk, sepolicy, overlay, kernel fragment
device/txandroid/<board>/       Per-board product makefile and device.conf
vendor/txandroid/               Boot animation and vendor makefile
docs/                           Logo
```

## Known limitations

- **Untested.** Nothing has been built or booted on hardware yet.
- **VC4 is experimental on 8.1.** The same stack is proven on Android 9/10 ports, but not on 8.1; the Mesa, `minigbm` and `drm_hwcomposer` modules are ported here and untested on hardware. If the screen stays black, start there. The `tx_android/` folder holds the software-rendering (SwiftShader) build for comparison.
- **GPU memory** is the CMA pool set by the `vc4-kms-v3d,cma-N` overlay (128 MB on 3A+/Zero 2 W, 256 MB on 3B+/CM3). On 512 MB boards this leaves little RAM for apps.
- **Plain Raspberry Pi kernel.** No `sdcardfs` (Android falls back to FUSE) and no `xt_qtaguid` (per-app data usage stats do not work).
- **Zero 2 W Wi-Fi** may not work: the 4.14 `brcmfmac` driver may not recognise the CYW43436 chip.
- **Audio** uses the tinyalsa HAL inherited from the LineageOS port and is untested.
- **Security.** SELinux boots permissive and adb is open on TCP port 5555 (RSA key authentication stays on). This is a hobby and development image.
- **No Google apps**, no Widevine, no camera support.

## Credits and license

- [LineageOS](https://lineageos.org) and [lineage-rpi](https://github.com/lineage-rpi): the Raspberry Pi 3 device tree this one is derived from
- [Android Open Source Project](https://source.android.com)
- [Raspberry Pi](https://github.com/raspberrypi) kernel, firmware and device trees
- Android-x86 project: GPS HAL

TX Android's own files are licensed under the Apache License 2.0. The Linux kernel is GPL-2.0 and the firmware files
keep their own licenses; see [`NOTICE`](NOTICE).

*Android is a trademark of Google LLC. Raspberry Pi is a trademark of Raspberry Pi Ltd. TX Android is an unofficial
community project and is not affiliated with or endorsed by either.*
