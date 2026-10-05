#!/usr/bin/env bash
set -Eeuo pipefail
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
KREL='6.12.54-01180-gb4e10020ba49-dirty'
echo '=== kernel and boot slot ==='
uname -a
cat /proc/cmdline | tr ' ' '\n' | grep '^BOOT_IMAGE=' || true
md5sum /tmp/grub_mnt/syslinux/vmlinuz.A /tmp/grub_mnt/syslinux/vmlinuz.B 2>&1 || true
echo '=== wait for Android and the ReSukiSU startup hook ==='
IPID=''
ARC_READY=''
HOOK_DONE=0
for attempt in $(seq 1 60); do
  IPID=$(pgrep -f '^/system/bin/init' | head -1 || true)
  if [ -n "$IPID" ]; then
    ARC_READY=$(nsenter -t "$IPID" -m -p -U --root -- /system/bin/getprop sys.boot_completed 2>/dev/null | tr -d '\r' || true)
    HOOK_DONE=$(grep -c 'ksud events done' /var/log/ksu-userspace.log 2>/dev/null || true)
    if [ "$ARC_READY" = 1 ] && [ "$HOOK_DONE" -gt 0 ]; then break; fi
  fi
  echo "waiting for Android boot and ksud lifecycle ($attempt/60)"
  sleep 5
done
[ -n "$IPID" ] || { echo 'ERROR: Android init was not found'; exit 3; }
[ "$ARC_READY" = 1 ] || { echo "ERROR: Android boot did not complete (sys.boot_completed=$ARC_READY)"; exit 4; }
[ "$HOOK_DONE" -gt 0 ] || { echo 'ERROR: ksud startup hook did not finish'; exit 5; }
echo "android_init_pid=$IPID android_sys.boot_completed=$ARC_READY ksud_hook=done"
echo '=== wait for ReSukiSU Manager appid registration ==='
APPID_HELPER=/home/chronos/user/appid-check-resukisu-r5.py
[ -f "$APPID_HELPER" ] || { echo 'ERROR: appid helper not staged'; exit 6; }
APPID_OK=0
APPID_OUTPUT=''
for attempt in $(seq 1 30); do
  if APPID_OUTPUT=$(python3 "$APPID_HELPER" 2>&1); then APPID_OK=1; break; fi
  echo "waiting for Manager registration ($attempt/30)"
  sleep 2
done
printf '%s\n' "$APPID_OUTPUT"
[ "$APPID_OK" = 1 ] || { echo 'ERROR: ReSukiSU Manager appid is still unresolved'; exit 7; }
if [ -f /home/chronos/user/query_ksu_manager_list.py ]; then
  echo '=== ReSukiSU manager registry ==='
  python3 /home/chronos/user/query_ksu_manager_list.py 2>&1 || true
fi
echo '=== manager scan signals ==='
dmesg -T 2>/dev/null | grep -aiE 'post-fs-data triggered|on_post_fs_data|Searching for manager|manager pkg:|Crowning manager|Manager search finished|ksu_manager_appid|blocked syscall 169' | tail -60 || true
BLOCKED=$(dmesg 2>/dev/null | grep -c 'blocked syscall 169' || true)
DENIED=$(dmesg 2>/dev/null | grep -c 'ksu ioctl: permission denied' || true)
echo "blocked_syscall_169=$BLOCKED"
echo "ksu_ioctl_permission_denied=$DENIED"
echo '=== modules and network ==='
printf 'module_files='; find "/lib/modules/$KREL" -type f -name '*.ko' 2>/dev/null | wc -l
lsmod 2>/dev/null | grep -E '^(e1000|vmw)' || true
ip -brief address show eth0 2>/dev/null || true
echo '=== ARC daemon and installed packages ==='
echo "android_init_pid=$IPID android_sys.boot_completed=$ARC_READY"
nsenter -t "$IPID" -m -p -U --root -- /system/bin/sh -c 'test -x /data/adb/ksud && /data/adb/ksud --version && grep -iE "resukisu|kernelsu" /data/system/packages.list'
echo '--- ARC logcat events ---'
nsenter -t "$IPID" -m -p -U --root -- /system/bin/logcat -d -t 2000 2>/dev/null | grep -aiE 'UAPI version mismatch|could not retrieve kernelsu driver fd|PostFsData|BootCompleted|on_post_fs_data|on_boot_completed|SUSFS finished' | tail -50 || true
echo '=== KSU lifecycle hook ==='
tail -n 14 /var/log/ksu-userspace.log 2>/dev/null || true
