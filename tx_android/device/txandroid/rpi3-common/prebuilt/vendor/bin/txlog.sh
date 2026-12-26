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
    echo "=== HDMI modes"; for m in /sys/class/drm/card*-*/modes; do echo "$m:"; cat $m 2>&1 | head -20; done; echo "=== thermal/cpu"; cat /sys/class/thermal/thermal_zone0/temp /sys/devices/system/cpu/cpu0/cpufreq/scaling_cur_freq 2>&1
    echo "=== kernel log (vc4/drm/fb/cma/brcm/mmc/snd/firmware)"; (dmesg 2>/dev/null || timeout 3 cat /dev/kmsg 2>&1) | grep -iE "vc4|drm|fb0|bcm2708|cma|hdmi|brcm|mmc|sdio|snd|alsa|firmware|cfg80211|wlan" | tail -80
    echo "=== Wi-Fi: modules / net / firmware"; cat /proc/modules 2>&1; ls /sys/class/net 2>&1; ls -l /vendor/lib/modules 2>&1; ls -lR /vendor/firmware /system/etc/firmware /lib/firmware 2>&1 | head -30; getprop | grep -iE "wifi|wlan|init.svc.(wpa|wificond)"
    echo "=== audio"; cat /proc/asound/cards 2>&1; ls -l /dev/snd 2>&1
    echo "=== processes"; ps -A | grep -E "surfaceflinger|composer|allocator|netd|system_server|bootanim"
    echo "=== logcat (last 500)"; logcat -d -v threadtime -b all 2>&1 | tail -500
  } > $M/txlog/tx.log.tmp 2>&1
  mv -f $M/txlog/tx.log.tmp $M/txlog/tx.log
  sync
  sleep 15
  i=$((i+1))
done
