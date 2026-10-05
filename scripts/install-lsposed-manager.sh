#!/bin/bash
# Install the Manager bundled with this exact LSPosed module, with a guarded rollback.
set -Eeuo pipefail
PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
export PATH

MODE=${1:-}
case "$MODE" in
  --install|--rollback|--status|--record-originally-absent) ;;
  *) echo "usage: $0 --install|--rollback|--status|--record-originally-absent" >&2; exit 2 ;;
esac

LOG=/var/log/lsposed-manager-launch-fix.log
STATE_DIR=/var/lib/lsposed-manager-launch-fix
STATE=$STATE_DIR/manager-package-state.sh
EXPECTED_VERSION=7639
EXPECTED_SHA256=55074c31d27d3147986d2458a994daaf9ea1035525eebbcd52f8db3748c0ae89
mkdir -p "$(dirname "$LOG")" "$STATE_DIR"
chmod 700 "$STATE_DIR"
exec > >(tee -a "$LOG") 2>&1

echo "=== LSPosed Manager package $MODE $(date -Is) ==="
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
[ -n "$IPID" ] || { echo 'ERROR: ARC init was not found within 120 seconds'; exit 3; }
echo "arc_init_pid=$IPID"
arc() { nsenter -t "$IPID" -m -p -U -n --root -- /system/bin/sh -c "$1"; }
state_get() { sed -n "s/^$1='\\(.*\\)'$/\\1/p; s/^$1=\\([0-9][0-9]*\\)$/\\1/p" "$STATE"; }

source_apk=/data/adb/modules/zygisk_lsposed/manager.apk
source_sha=$(arc "sha256sum '$source_apk' | cut -d ' ' -f 1")
[ "$source_sha" = "$EXPECTED_SHA256" ] || { echo "ERROR: bundled APK hash mismatch: $source_sha"; exit 4; }
echo "bundled_manager_apk.sha256=$source_sha expected_version=$EXPECTED_VERSION uid_policy=read-from-PackageManager"

package_uid() {
  arc '/system/bin/cmd package list packages -U 2>/dev/null | grep "^package:org\.lsposed\.manager " | sed "s/.*uid://"' || true
}
package_version() {
  arc '/system/bin/dumpsys package org.lsposed.manager 2>/dev/null | grep -m1 -o "versionCode=[0-9]*" | cut -d = -f 2' || true
}
installed_sha() {
  code_path=$(arc '/system/bin/dumpsys package org.lsposed.manager 2>/dev/null | sed -n "s/.*codePath=//p" | head -1' || true)
  [ -n "$code_path" ] || return 0
  arc "sha256sum '$code_path/base.apk' 2>/dev/null | cut -d ' ' -f 1" || true
}
matches_bundled_manager() {
  [[ "$1" =~ ^[0-9]+$ ]] && [ "$2" = "$EXPECTED_VERSION" ] && [ "$3" = "$EXPECTED_SHA256" ]
}

uid_before=$(package_uid)
version_before=$(package_version)
apk_before=$(installed_sha)
echo "before uid=${uid_before:-absent} version=${version_before:-absent} installed_apk_sha256=${apk_before:-absent}"

case "$MODE" in
  --record-originally-absent)
    [ -z "$uid_before" ] || {
      matches_bundled_manager "$uid_before" "$version_before" "$apk_before" || {
        echo 'ERROR: installed package differs from the module APK; cannot record this baseline'; exit 13;
      }
    }
    [ ! -e "$STATE" ] || { echo "ERROR: rollback state already exists: $STATE"; exit 14; }
    CREATED_AT=$(date -Is)
    umask 077
    cat > "$STATE" <<EOF
STATE_VERSION=1
CREATED_AT='$CREATED_AT'
PACKAGE_WAS_PRESENT=0
EOF
    chmod 600 "$STATE"
    echo "recorded verified pre-repair state (Manager absent before this task) at $STATE"
    ;;
  --status)
    matches_bundled_manager "$uid_before" "$version_before" "$apk_before" || {
      echo 'status=not-installed-or-mismatch'; exit 5;
    }
    echo "status=installed-and-matches-bundled-manager.apk uid=$uid_before"
    if [ -f "$STATE" ]; then
      echo "rollback_baseline version=$(state_get STATE_VERSION) package_was_present=$(state_get PACKAGE_WAS_PRESENT) created_at=$(state_get CREATED_AT)"
    else
      echo 'rollback_baseline=not-recorded'
    fi
    ;;
  --install)
    if [ -n "$uid_before" ]; then
      matches_bundled_manager "$uid_before" "$version_before" "$apk_before" || {
        echo 'ERROR: a different LSPosed Manager is installed; refusing to replace it'; exit 6;
      }
      echo "already installed from the module APK (uid=$uid_before); no package write needed"
    else
      if [ ! -e "$STATE" ]; then
        CREATED_AT=$(date -Is)
        umask 077
        cat > "$STATE" <<EOF
STATE_VERSION=1
CREATED_AT='$CREATED_AT'
PACKAGE_WAS_PRESENT=0
EOF
        chmod 600 "$STATE"
        echo "saved package rollback state: $STATE"
      fi
      arc "/system/bin/cmd package install -r '$source_apk'"
      uid_after=$(package_uid)
      version_after=$(package_version)
      apk_after=$(installed_sha)
      matches_bundled_manager "$uid_after" "$version_after" "$apk_after" || {
        echo "ERROR: post-install verification failed: uid=$uid_after version=$version_after apk_sha256=$apk_after"; exit 7;
      }
      echo "installed uid=$uid_after version=$version_after apk_sha256=$apk_after"
    fi
    ;;
  --rollback)
    [ -f "$STATE" ] || { echo 'ERROR: no package rollback record'; exit 8; }
    saved_state_version=$(state_get STATE_VERSION)
    package_was_present=$(state_get PACKAGE_WAS_PRESENT)
    [ "$saved_state_version" = 1 ] || { echo 'ERROR: invalid package rollback record'; exit 9; }
    case "$package_was_present" in
      1) echo 'Manager pre-existed this scripted install; rollback keeps it installed' ;;
      0)
        if [ -z "$uid_before" ]; then
          echo 'package is already absent; rollback complete'
        else
          matches_bundled_manager "$uid_before" "$version_before" "$apk_before" || {
            echo 'ERROR: installed package differs from the repair APK; refusing uninstall'; exit 10;
          }
          arc '/system/bin/cmd package uninstall org.lsposed.manager'
          [ -z "$(package_uid)" ] || { echo 'ERROR: package uninstall verification failed'; exit 11; }
          echo 'removed the package added by this script'
        fi
        ;;
      *) echo 'ERROR: invalid PACKAGE_WAS_PRESENT value'; exit 12 ;;
    esac
    ;;
esac
