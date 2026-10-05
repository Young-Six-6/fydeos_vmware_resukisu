#!/usr/bin/env bash
# Read-only eligibility check for first deployment of VMware r5.
set -Eeuo pipefail
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

KREL='6.12.54-01180-gb4e10020ba49-dirty'
ESP='/tmp/grub_mnt'
MOUNTED_HERE=0

cleanup() {
  if [ "$MOUNTED_HERE" -eq 1 ]; then
    umount "$ESP"
  fi
}
trap cleanup EXIT

echo '=== VMware r5 first-deployment preflight (read-only) ==='
printf 'kernel_release='; uname -r
test "$(uname -m)" = x86_64
test "$(uname -r)" = "$KREL"
grep -q '^CHROMEOS_RELEASE_BOARD=amd64-vmware-com$' /etc/lsb-release
grep -qF 'BOOT_IMAGE=/syslinux/vmlinuz.A' /proc/cmdline

echo '=== inspect Android readiness and ReSukiSU Manager ==='
IPID=$(pgrep -f '^/system/bin/init' | head -n 1 || true)
test -n "$IPID"
ARC_READY=$(nsenter -t "$IPID" -m -p -U --root -- /system/bin/getprop sys.boot_completed | tr -d '\r')
test "$ARC_READY" = 1
nsenter -t "$IPID" -m -p -U --root -- /system/bin/pm path com.resukisu.resukisu | grep -q '^package:'
echo "android_ready=$ARC_READY manager=com.resukisu.resukisu"

echo '=== inspect boot slots ==='
mkdir -p "$ESP"
if ! mountpoint -q "$ESP"; then
  mount -o ro /dev/nvme0n1p12 "$ESP"
  MOUNTED_HERE=1
fi
test "$(findmnt -n -o SOURCE "$ESP")" = '/dev/nvme0n1p12'
test -s "$ESP/syslinux/vmlinuz.A"
test -s "$ESP/syslinux/vmlinuz.B"

echo '=== inspect existing modules ==='
test -s "/lib/modules/$KREL/modules.dep"
printf 'modules_dep=%s\n' "/lib/modules/$KREL/modules.dep"
echo 'BASELINE_OK: VMware board, kernel release, active A slot and modules match the r5 target.'
echo 'No kernel, modules, or system files were changed.'
