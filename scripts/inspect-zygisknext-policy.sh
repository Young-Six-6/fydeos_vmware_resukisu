#!/bin/bash
set -euo pipefail
PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
export PATH
IPID=""
for proc in /proc/[0-9]*; do
  pid=${proc##*/}
  [ -x "$proc/root/system/bin/cmd" ] || continue
  [ -d "$proc/root/data/adb" ] || continue
  [ "$(cat "$proc/comm" 2>/dev/null || true)" = init ] || continue
  args=$(tr '\0' ' ' < "$proc/cmdline" 2>/dev/null || true)
  if [ "${args#*/system/bin/init second_stage}" != "$args" ]; then IPID=$pid; break; fi
done
[ -n "$IPID" ] || { echo 'ARC init not found'; exit 2; }
arc() { nsenter -t "$IPID" -m -p -U --root -- /system/bin/sh -c "$1"; }
echo "=== Zygisk Next policy $(date -Is), init_pid=$IPID ==="
arc 'echo denylist_enforce; od -An -tx1 -c /data/adb/zygisksu/denylist_enforce 2>/dev/null || true; echo memory_type; od -An -tx1 -c /data/adb/zygisksu/memory_type 2>/dev/null || true; echo abort-marker; if [ -e /data/adb/zygisksu/.abort_msg ]; then stat -c "%n mode=%a size=%s mtime=%y" /data/adb/zygisksu/.abort_msg; cat /data/adb/zygisksu/.abort_msg; sha256sum /data/adb/zygisksu/.abort_msg; else echo absent; fi; echo zygiskd-help; /data/adb/modules/zygisksu/bin/zygiskd64 --help 2>&1 | head -40 || true; echo policy-files; find /data/adb/zygisksu -maxdepth 2 -type f -print 2>/dev/null; echo relevant-logs; /system/bin/logcat -d -t 3000 2>/dev/null | grep -E -i "denylist|umount|zygisk next|zn-daemon|zygisk_lsposed|memory type" | tail -55 || true'
echo '=== Zygisk Next status with ARC network namespace ==='
nsenter -t "$IPID" -m -p -U -n --root -- /system/bin/sh -c '/data/adb/modules/zygisksu/bin/zygiskd64 status 2>&1 | head -30; exit 0'
