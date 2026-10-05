#!/bin/bash
set -euo pipefail
PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
export PATH

echo "=== LSPosed Manager diagnostic ==="
date -Is
echo "=== VMware guest kernel ==="
uname -a
uname -v
cat /proc/cmdline
echo "=== find Android init namespace ==="
IPID=""
for proc in /proc/[0-9]*; do
  pid=${proc##*/}
  [ -x "$proc/root/system/bin/cmd" ] || continue
  [ -d "$proc/root/data/adb" ] || continue
  comm=$(cat "$proc/comm" 2>/dev/null || true)
  args=$(tr '\0' ' ' < "$proc/cmdline" 2>/dev/null || true)
  if [ "$comm" = init ] && [ "${args#*/system/bin/init second_stage}" != "$args" ]; then IPID=$pid; fi
done
if [ -z "$IPID" ]; then echo "ERROR: could not locate ARC init" >&2; exit 2; fi
echo "selected ARC init pid=$IPID"
run_arc() { nsenter -t "$IPID" -m -p -U --root -- /system/bin/sh -c "$1"; }
echo "=== Android properties and package identities ==="
run_arc 'getprop ro.build.version.sdk; /system/bin/cmd package list packages -U | grep -E "org\.lsposed\.manager|com\.android\.shell|com\.resukisu\.resukisu" || true'
echo "=== manager package state ==="
run_arc '/system/bin/dumpsys package org.lsposed.manager 2>&1 | grep -E "Package \[|userId=|versionName=|versionCode=|codePath=|enabled=|stopped=" | head -40 || true'
echo "=== module state ==="
run_arc 'for m in zygisk_lsposed zygisksu; do d=/data/adb/modules/$m; echo ---$m---; if [ -d "$d" ]; then for f in module.prop disable remove; do [ ! -f "$d/$f" ] || { echo "[$f]"; cat "$d/$f"; }; done; find "$d" -maxdepth 3 -type f \( -name "*.apk" -o -name "*action*" -o -name "*.so" \) -print; else echo absent; fi; done'
echo "=== manager APK digest ==="
run_arc 'for f in /data/adb/modules/zygisk_lsposed/manager.apk /data/adb/lspd/manager.apk; do [ ! -f "$f" ] || sha256sum "$f"; done'
echo "=== Zygisk Next policy state ==="
run_arc 'for f in /data/adb/zygisksu/denylist_enforce /data/adb/zygisksu/nonroot_as_denylist; do if [ -e "$f" ]; then stat -c "%n mode=%a size=%s" "$f"; else echo "$f absent"; fi; done'
echo "=== LSPosed action ==="
run_arc 'sed -n "1,160p" /data/adb/modules/zygisk_lsposed/action.sh 2>/dev/null || true'
echo "=== recent relevant logcat ==="
run_arc '/system/bin/logcat -d -t 2000 2>/dev/null | grep -E -i "org\.lsposed\.manager|zygisk_lsposed|SIGSEGV|Fatal signal|LSPosed.*stop|zygote.*crash" | tail -100 || true'
echo "=== crash buffer and matching tombstones ==="
run_arc '/system/bin/logcat -b crash -d -t 500 2>/dev/null | grep -E -A 24 -B 3 "org\.lsposed\.manager|zygisk_lsposed|signal 11|backtrace:" | tail -180 || true; for f in $(find /data/tombstones -maxdepth 1 -type f ! -name "*.pb" -exec grep -IliE "org\.lsposed\.manager|zygisk_lsposed" {} + 2>/dev/null | tail -3); do echo ---$f---; grep -n -E -A 22 -B 3 "signal 11|backtrace:|#[0-9]+ pc|zygisk_lsposed|org\.lsposed\.manager" "$f" | head -130 || true; done'
echo "=== Android processes and foreground task ==="
run_arc '/system/bin/ps -A | grep -E "org\.lsposed\.manager|com\.android\.shell|zygote" || true; /system/bin/dumpsys activity activities | grep -E "mResumedActivity|topResumedActivity|org\.lsposed\.manager" | head -25 || true'
