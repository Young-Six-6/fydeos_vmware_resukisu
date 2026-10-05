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
echo "=== profile ioctl inspection $(date -Is) init_pid=$IPID ==="
arc() { nsenter -t "$IPID" -m -p -U -n --root -- /system/bin/sh -c "$1"; }
package_uid() {
  name=$1
  arc "/system/bin/cmd package list packages -U 2>/dev/null | grep '^package:$name ' | sed 's/.*uid://' | head -1"
}
RESUKISU_UID=$(package_uid com.resukisu.resukisu)
LSPOSED_UID=$(package_uid org.lsposed.manager)
SHELL_UID=$(package_uid com.android.shell)
for entry in "ReSukiSU Manager:$RESUKISU_UID" "LSPosed Manager:$LSPOSED_UID" "Android shell:$SHELL_UID"; do
  uid=${entry#*:}
  case "$uid" in ''|*[!0-9]*) echo "ERROR: could not read ${entry%%:*} UID from ARC PackageManager"; exit 3 ;; esac
done
echo "resolved manager_uid=$RESUKISU_UID lsposed_uid=$LSPOSED_UID shell_uid=$SHELL_UID"
/usr/bin/python3 /home/chronos/lsposed-manager-profile.py \
  --init-pid "$IPID" --manager-uid "$RESUKISU_UID" "$LSPOSED_UID" "$SHELL_UID"
