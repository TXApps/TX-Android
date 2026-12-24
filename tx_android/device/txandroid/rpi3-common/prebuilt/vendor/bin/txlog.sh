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
    echo "=== dmesg vc4/drm/fb/cma"; dmesg | grep -iE "vc4|drm|fb0|bcm2708|cma|hdmi" | tail -60
    echo "=== processes"; ps -A | grep -E "surfaceflinger|composer|allocator|netd|system_server|bootanim"
    echo "=== logcat (last 500)"; logcat -d -v threadtime -b all 2>&1 | tail -500
  } > $M/txlog/tx.log.tmp 2>&1
  mv -f $M/txlog/tx.log.tmp $M/txlog/tx.log
  sync
  sleep 15
  i=$((i+1))
done
