#!/system/bin/sh
# TX Android boot diagnostics: copies display/boot state to the SD card's FAT /boot partition
# (file txlog/tx.log) so it can be read on a PC. Rewritten every 15 s for ~10 minutes.
M=/mnt/txboot
mkdir -p $M
mount -t vfat -o rw,umask=000 /dev/block/mmcblk0p1 $M || exit 0
mkdir -p $M/txlog
i=0
while [ $i -lt 40 ]; do
  {
    echo "=== $(date) uptime: $(cat /proc/uptime)"
    echo "=== ls -l /dev/dri (card0 must be here)"; ls -l /dev/dri 2>&1
    echo "=== /sys/class/drm"; ls /sys/class/drm 2>&1
    echo "=== connector status"; for s in /sys/class/drm/card*-*/status; do echo "$s: $(cat $s 2>&1)"; done
    echo "=== HDMI modes"; for m in /sys/class/drm/card*-*/modes; do echo "$m:"; cat $m 2>&1 | head -20; done; echo "=== thermal/cpu"; for f in /sys/class/thermal/thermal_zone0/temp /sys/devices/system/cpu/cpu0/cpufreq/scaling_cur_freq /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor /sys/devices/system/cpu/cpu0/cpufreq/scaling_available_governors /sys/devices/system/cpu/cpu0/cpufreq/cpuinfo_max_freq; do echo "$f: $(cat $f 2>&1)"; done
    echo "=== memory (CMA = GPU buffers)"; grep -E "MemTotal|MemFree|MemAvailable|Cma|Swap" /proc/meminfo 2>&1; cat /sys/kernel/debug/cma/*/count /sys/kernel/debug/cma/*/used 2>&1 | head -4
    echo "=== DRM clients (which process is master/authenticated: columns 'master' and 'a')"; cat /sys/kernel/debug/dri/0/clients 2>&1; cat /sys/kernel/debug/dri/0/name 2>&1; ls -lZ /dev/dri 2>&1
    echo "=== gralloc/drm/hwc/EGL lines (first 120 in the logcat buffer)"; logcat -d -v threadtime -b all 2>&1 | grep -E "GRALLOC|Gralloc|gralloc|hwc|HWC|DRM|drm|vc4|EGL|SurfaceFlinger|allocator|composer" | head -120
    echo "=== kernel log (vc4/drm/fb/cma/brcm/mmc/snd/firmware)"; (timeout 5 cat /dev/kmsg 2>&1; dmesg 2>&1) | grep -iE "vc4|drm|fb0|bcm2708|cma|hdmi|brcm|mmc|sdio|snd|alsa|firmware|cfg80211|wlan" | tail -80
    echo "=== Wi-Fi: modules / net / firmware"; cat /proc/modules 2>&1; ls /sys/class/net 2>&1; ls -l /vendor/lib/modules 2>&1; ls -lR /vendor/firmware /system/etc/firmware /lib/firmware 2>&1 | head -30; getprop | grep -iE "wifi|wlan|init.svc.(wpa|wificond)"
    echo "=== audio"; cat /proc/asound/cards 2>&1; ls -l /dev/snd 2>&1
    echo "=== processes"; ps -A | grep -E "surfaceflinger|composer|allocator|netd|system_server|bootanim"
    echo "=== logcat (last 500)"; logcat -d -v threadtime -b all 2>&1 | tail -500
  } > $M/txlog/tx.log.tmp 2>&1
  mv -f $M/txlog/tx.log.tmp $M/txlog/tx.log
  # Full kernel messages and a larger logcat from early boot, kept in separate files (the ring buffers wrap later)
  if [ $i -eq 1 ] || [ $i -eq 8 ]; then
    { timeout 5 cat /dev/kmsg 2>&1 | head -600; echo "=== dmesg"; dmesg 2>&1 | head -600; } > $M/txlog/kmsg_$i.log 2>&1
    logcat -d -v threadtime -b all > $M/txlog/logcat_$i.log 2>&1
  fi
  sync
  sleep 15
  i=$((i+1))
done
