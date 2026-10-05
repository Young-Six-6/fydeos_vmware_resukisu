#!/bin/bash
# Reproducible, reversible Zygisk Next memory-mode experiment for the VMware guest.
# This is not required for the final fix; the tested default mode failed init injection.
set -Eeuo pipefail
PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
export PATH

MODE=${1:-}
case "$MODE" in
  --apply|--rollback|--status) ;;
  *) echo "usage: $0 --apply|--rollback|--status" >&2; exit 2 ;;
esac

LOG=/var/log/lsposed-manager-launch-fix.log
STATE_DIR=/var/lib/lsposed-manager-launch-fix
STATE=$STATE_DIR/original-state.sh
mkdir -p "$(dirname "$LOG")" "$STATE_DIR"
chmod 700 "$STATE_DIR"
exec > >(tee -a "$LOG") 2>&1

echo "=== Zygisk Next memory-mode experiment $MODE $(date -Is) ==="
echo "guest=$(hostname) kernel=$(uname -v)"

IPID=""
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
  [ -n "$IPID" ] && break
  echo "waiting for ARC init ($attempt/60)"
  sleep 2
done
[ -n "$IPID" ] || { echo 'ERROR: ARC init was not found'; exit 3; }
echo "arc_init_pid=$IPID"
arc() { nsenter -t "$IPID" -m -p -U -n --root -- /system/bin/sh -c "$1"; }
state_get() {
  sed -n "s/^$1='\\(.*\\)'$/\\1/p; s/^$1=\\([0-9][0-9]*\\)$/\\1/p" "$STATE"
}

memory_type=$(arc 'cat /data/adb/zygisksu/memory_type' | tr -d '\r\n')
denylist_mode=$(arc 'cat /data/adb/zygisksu/denylist_enforce' | tr -d '\r\n')
manager_uid=""
for attempt in $(seq 1 60); do
  manager_uid=$(arc '/system/bin/cmd package list packages -U 2>/dev/null | grep "^package:org\.lsposed\.manager " | sed "s/.*uid://"' || true)
  [ -n "$manager_uid" ] && break
  echo "waiting for ARC PackageManager ($attempt/60)"
  sleep 2
done
if [ -z "$manager_uid" ]; then echo 'ERROR: ARC PackageManager did not become ready within 120 seconds'; exit 12; fi
manager_apk_sha256=$(arc 'sha256sum /data/adb/modules/zygisk_lsposed/manager.apk | cut -d " " -f 1')
module_version=$(arc 'sed -n "s/^version=//p" /data/adb/modules/zygisk_lsposed/module.prop')
zn_version=$(arc 'sed -n "s/^version=//p" /data/adb/modules/zygisksu/module.prop')
echo "before memory_type=$memory_type denylist_mode=$denylist_mode manager_uid=$manager_uid"
echo "LSPosed=$module_version ZygiskNext=$zn_version manager.apk.sha256=$manager_apk_sha256"

case "$memory_type" in 0|1) ;; *) echo "ERROR: invalid memory_type value: $memory_type"; exit 4 ;; esac
case "$denylist_mode" in 0|1|2) ;; *) echo "ERROR: invalid denylist mode: $denylist_mode"; exit 4 ;; esac
case "$manager_uid" in
  ''|*[!0-9]*) echo "ERROR: invalid org.lsposed.manager UID from ARC PackageManager: $manager_uid"; exit 5 ;;
esac

case "$MODE" in
  --status)
    arc '/data/adb/modules/zygisksu/bin/zygiskd64 status 2>&1 | head -30 || true'
    echo "status memory_type=$memory_type denylist_mode=$denylist_mode"
    ;;
  --apply)
    if [ -e "$STATE" ]; then
      saved_state_version=$(state_get STATE_VERSION)
      saved_memory_type=$(state_get ORIGINAL_MEMORY_TYPE)
      saved_created_at=$(state_get CREATED_AT)
      [ "$saved_state_version" = 1 ] || { echo "ERROR: invalid rollback state: $STATE"; exit 6; }
      case "$saved_memory_type" in 0|1) ;; *) echo "ERROR: invalid original memory type"; exit 6 ;; esac
      echo "existing rollback record: original_memory_type=$saved_memory_type created_at=$saved_created_at"
    else
      CREATED_AT=$(date -Is)
      ORIGINAL_MEMORY_TYPE=$memory_type
      ORIGINAL_DENYLIST_MODE=$denylist_mode
      ORIGINAL_MANAGER_UID=$manager_uid
      ORIGINAL_MANAGER_APK_SHA256=$manager_apk_sha256
      ORIGINAL_LSPOSED_VERSION=$module_version
      ORIGINAL_ZYGISKNEXT_VERSION=$zn_version
      umask 077
      cat > "$STATE" <<EOF
STATE_VERSION=1
CREATED_AT='$CREATED_AT'
ORIGINAL_MEMORY_TYPE='$ORIGINAL_MEMORY_TYPE'
ORIGINAL_DENYLIST_MODE='$ORIGINAL_DENYLIST_MODE'
ORIGINAL_MANAGER_UID='$ORIGINAL_MANAGER_UID'
ORIGINAL_MANAGER_APK_SHA256='$ORIGINAL_MANAGER_APK_SHA256'
ORIGINAL_LSPOSED_VERSION='$ORIGINAL_LSPOSED_VERSION'
ORIGINAL_ZYGISKNEXT_VERSION='$ORIGINAL_ZYGISKNEXT_VERSION'
EOF
      chmod 600 "$STATE"
      echo "saved rollback state: $STATE"
    fi
    if [ "$memory_type" = 1 ]; then
      arc '/data/adb/modules/zygisksu/bin/zygiskd64 memory-type default' || echo 'WARN: controller command returned nonzero; checking stored state'
    else
      echo 'memory_type was already default; no setting write needed'
    fi
    after=$(arc 'cat /data/adb/zygisksu/memory_type' | tr -d '\r\n')
    if [ "$after" != 0 ]; then
      echo "WARN: memory_type remains $after; write the same Zygisk Next config value directly for next boot"
      arc "printf '%s' 0 > /data/adb/zygisksu/memory_type"
      after=$(arc 'cat /data/adb/zygisksu/memory_type' | tr -d '\r\n')
    fi
    denylist_after=$(arc 'cat /data/adb/zygisksu/denylist_enforce' | tr -d '\r\n')
    [ "$after" = 0 ] || { echo "ERROR: expected memory_type=0 after apply, found $after"; exit 7; }
    [ "$denylist_after" = "$denylist_mode" ] || { echo 'ERROR: denylist mode changed unexpectedly'; exit 8; }
    echo "after memory_type=$after denylist_mode=$denylist_after"
    echo 'REBOOT_REQUIRED=yes'
    ;;
  --rollback)
    [ -f "$STATE" ] || { echo "ERROR: missing rollback state: $STATE"; exit 9; }
    saved_state_version=$(state_get STATE_VERSION)
    ORIGINAL_MEMORY_TYPE=$(state_get ORIGINAL_MEMORY_TYPE)
    ORIGINAL_DENYLIST_MODE=$(state_get ORIGINAL_DENYLIST_MODE)
    [ "$saved_state_version" = 1 ] || { echo "ERROR: invalid rollback state: $STATE"; exit 10; }
    case "$ORIGINAL_MEMORY_TYPE" in 0|1) ;; *) echo "ERROR: invalid original memory type"; exit 10 ;; esac
    case "$ORIGINAL_MEMORY_TYPE" in
      0) restore_mode=default ;;
      1) restore_mode=anonymous ;;
    esac
    if [ "$memory_type" != "$ORIGINAL_MEMORY_TYPE" ]; then
      arc "/data/adb/modules/zygisksu/bin/zygiskd64 memory-type $restore_mode" || echo 'WARN: controller command returned nonzero; checking stored state'
    else
      echo 'memory_type already matches original value'
    fi
    after=$(arc 'cat /data/adb/zygisksu/memory_type' | tr -d '\r\n')
    if [ "$after" != "$ORIGINAL_MEMORY_TYPE" ]; then
      echo "WARN: memory_type remains $after; restoring recorded value directly for next boot"
      arc "printf '%s' '$ORIGINAL_MEMORY_TYPE' > /data/adb/zygisksu/memory_type"
      after=$(arc 'cat /data/adb/zygisksu/memory_type' | tr -d '\r\n')
    fi
    [ "$after" = "$ORIGINAL_MEMORY_TYPE" ] || { echo "ERROR: rollback verification failed: $after"; exit 11; }
    echo "rollback verified memory_type=$after original_denylist_mode=$ORIGINAL_DENYLIST_MODE"
    echo 'REBOOT_REQUIRED=yes'
    ;;
esac
