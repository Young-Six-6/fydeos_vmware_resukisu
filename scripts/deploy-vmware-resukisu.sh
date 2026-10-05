#!/usr/bin/env bash
set -Eeuo pipefail
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

KREL='6.12.54-01180-gb4e10020ba49-dirty'
KERNEL='/home/chronos/user/vmlinuz.A.resukisu-35203-r5'
MODULES='/home/chronos/user/modules-vmware-resukisu-susfs-r5.tar.gz'
ESP='/tmp/grub_mnt'
TARGET="$ESP/syslinux/vmlinuz.A"
EXPECTED_KERNEL_MD5='aa7743ea05e28401bb1e23074d48473e'
EXPECTED_KERNEL_SHA256='7883bfba515ca832773953bbce39d9bbf7e0ed25f550aef09af8e90c72d3db63'
EXPECTED_MODULES_MD5='4ed792c264e35532ac900281de906b36'
EXPECTED_MODULES_SHA256='60fa5b3796c67ad98af70a13287c172e65265185818efc6fadf276123452ca06'

echo '=== preflight ==='
test "$(uname -m)" = x86_64
test "$(uname -r)" = "$KREL"
grep -q '^CHROMEOS_RELEASE_BOARD=amd64-vmware-com$' /etc/lsb-release
grep -qF 'BOOT_IMAGE=/syslinux/vmlinuz.A' /proc/cmdline
test -s "$KERNEL" && test -s "$MODULES"
echo "$EXPECTED_KERNEL_MD5  $KERNEL" | md5sum -c -
echo "$EXPECTED_KERNEL_SHA256  $KERNEL" | sha256sum -c -
echo "$EXPECTED_MODULES_MD5  $MODULES" | md5sum -c -
echo "$EXPECTED_MODULES_SHA256  $MODULES" | sha256sum -c -
gzip -t "$MODULES"

mkdir -p "$ESP"
if ! mountpoint -q "$ESP"; then
    mount /dev/nvme0n1p12 "$ESP"
fi
test "$(findmnt -n -o SOURCE "$ESP")" = '/dev/nvme0n1p12'
if findmnt -n -o OPTIONS "$ESP" | grep -qE '(^|,)ro(,|$)'; then
    mount -o remount,rw "$ESP"
fi
test "$(findmnt -n -o SOURCE "$ESP")" = '/dev/nvme0n1p12'
test -s "$TARGET"
test -s "$ESP/syslinux/vmlinuz.B"
B_MD5_BEFORE=$(md5sum "$ESP/syslinux/vmlinuz.B" | awk '{print $1}')

echo '=== module archive checks ==='
MODULE_COUNT=$(tar -tzf "$MODULES" | grep -Ec "^lib/modules/$KREL/.+\.ko$")
test "$MODULE_COUNT" -eq 411
test -s "/lib/modules/$KREL/modules.dep"
ROOT_FREE=$(df -B1 --output=avail /lib/modules | tail -n 1 | tr -d ' ')
EXPANDED_SIZE=$(tar -tvzf "$MODULES" | awk '{s += $3} END {print s+0}')
test "$ROOT_FREE" -gt "$((EXPANDED_SIZE + 33554432))"

echo '=== make root writable and install modules ==='
mount -o remount,rw /
tar --overwrite -xzf "$MODULES" -C / --no-same-owner
test "$(find "/lib/modules/$KREL" -type f -name '*.ko' | wc -l | tr -d ' ')" -eq 411
VERMAGIC=$(modinfo -F vermagic "/lib/modules/$KREL/kernel/drivers/net/ethernet/intel/e1000/e1000.ko")
case "$VERMAGIC" in "$KREL"*) ;; *) echo "unexpected e1000 vermagic: $VERMAGIC" >&2; exit 1 ;; esac

echo '=== replace active kernel A ==='
KERNEL_SIZE=$(stat -c '%s' "$KERNEL")
ESP_FREE=$(df -B1 --output=avail "$ESP" | tail -n 1 | tr -d ' ')
OLD_A_SIZE=$(stat -c '%s' "$TARGET")
test "$((ESP_FREE + OLD_A_SIZE))" -gt "$((KERNEL_SIZE + 1048576))"
# dd opens TARGET with truncation. The new image is already staged on the
# stateful partition; vmlinuz.B remains available as the untouched boot slot.
dd if="$KERNEL" of="$TARGET" bs=1M conv=fsync status=none
test "$(stat -c '%s' "$TARGET")" -eq "$KERNEL_SIZE"
echo "$EXPECTED_KERNEL_MD5  $TARGET" | md5sum -c -
echo "$EXPECTED_KERNEL_SHA256  $TARGET" | sha256sum -c -
B_MD5_AFTER=$(md5sum "$ESP/syslinux/vmlinuz.B" | awk '{print $1}')
test "$B_MD5_AFTER" = "$B_MD5_BEFORE"
sync

echo '=== deployed image and module summary ==='
printf 'kernel=%s\nbytes=%s\n' "$KREL" "$KERNEL_SIZE"
printf 'modules=%s\nvermagic=%s\n' "$MODULE_COUNT" "$VERMAGIC"
df -h "$ESP"
echo 'deployment image/module installation complete; reboot is a separate step'
