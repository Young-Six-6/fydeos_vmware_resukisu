#!/bin/bash
set -Eeuo pipefail
PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
export PATH
IPID=""
BOOT_READY=""
for attempt in $(seq 1 60); do
  IPID=""
  for proc in /proc/[0-9]*; do
    pid=${proc##*/}
    [ -x "$proc/root/system/bin/cmd" ] || continue
    [ -d "$proc/root/data/adb" ] || continue
    [ "$(cat "$proc/comm" 2>/dev/null || true)" = init ] || continue
    args=$(tr '\0' ' ' < "$proc/cmdline" 2>/dev/null || true)
    if [ "${args#*/system/bin/init second_stage}" != "$args" ]; then IPID=$pid; break; fi
  done
  if [ -n "$IPID" ]; then
    BOOT_READY=$(nsenter -t "$IPID" -m -p -U --root -- /system/bin/getprop sys.boot_completed 2>/dev/null | tr -d '\r' || true)
    [ "$BOOT_READY" = 1 ] && break
  fi
  echo "waiting for Android boot ($attempt/60)"
  sleep 5
done
[ -n "$IPID" ] || { echo 'ERROR: ARC init not found'; exit 2; }
[ "$BOOT_READY" = 1 ] || { echo "ERROR: Android boot did not complete (sys.boot_completed=$BOOT_READY)"; exit 3; }
arc() { nsenter -t "$IPID" -m -p -U -n --root -- /system/bin/sh -c "$1"; }
echo "=== Manager verification $(date -Is) init_pid=$IPID ==="
echo '=== LSPosed Manager package ==='
PACKAGE_LINE=$(arc '/system/bin/cmd package list packages -U | grep "^package:org\.lsposed\.manager "' || true)
echo "$PACKAGE_LINE"
[ -n "$PACKAGE_LINE" ] || { echo 'ERROR: LSPosed Manager package is not installed'; exit 4; }
echo '=== Zygisk Next status ==='
ZN_STATUS=$(arc '/data/adb/modules/zygisksu/bin/zygiskd64 status 2>&1')
printf '%s\n' "$ZN_STATUS" | head -30
printf '%s\n' "$ZN_STATUS" | grep -q '^inject_state:1$' || { echo 'ERROR: Zygisk Next injection is not active'; exit 5; }
printf '%s\n' "$ZN_STATUS" | grep -q '^modules_with_issue:0$' || { echo 'ERROR: Zygisk Next reports module issues'; exit 6; }
printf '%s\n' "$ZN_STATUS" | grep -q '^modules64:1,zygisk_lsposed$' || { echo 'ERROR: LSPosed is not loaded for x86_64'; exit 7; }
printf '%s\n' "$ZN_STATUS" | grep -q '^modules32:1,zygisk_lsposed$' || { echo 'ERROR: LSPosed is not loaded for x86'; exit 8; }
echo '=== invoke bundled LSPosed action broadcast ==='
arc '/system/bin/am broadcast -a android.telephony.action.SECRET_CODE -d android_secret_code://5776733 android 2>&1'
sleep 5
echo '=== Manager process and activity ==='
arc '/system/bin/ps -A | grep -E "org\.lsposed\.manager|com\.android\.shell" || true; /system/bin/dumpsys activity activities | grep -E "topResumedActivity|mResumedActivity|org\.lsposed\.manager" | head -22 || true'
echo '=== recent LSPosed crash / launch log ==='
arc '/system/bin/logcat -d -t 1800 2>/dev/null | grep -E -i "org\.lsposed\.manager|zygisk_lsposed|Fatal signal|SIGSEGV|Showing crash dialog|Start proc .*lsposed" | tail -55 || true'
echo '=== final installed package identity ==='
arc '/system/bin/cmd package list packages -U | grep "^package:org\.lsposed\.manager "'
ACTIVITY=''
for attempt in $(seq 1 15); do
  ACTIVITY=$(arc '/system/bin/dumpsys activity activities | grep -E "topResumedActivity|mResumedActivity|ResumedActivity" | grep -m1 "org\.lsposed\.manager/.ui.activity.ComposeActivity"' || true)
  [ -n "$ACTIVITY" ] && break
  echo "waiting for LSPosed Manager activity ($attempt/15)"
  sleep 2
done
echo "$ACTIVITY"
[ -n "$ACTIVITY" ] || { echo 'ERROR: LSPosed Manager activity did not open'; exit 9; }
echo 'LSPosed Manager opened; Zygisk Next injection and both LSPosed ABIs verified.'
