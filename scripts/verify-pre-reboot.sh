#!/usr/bin/env bash
set -Eeuo pipefail
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
KREL='6.12.54-01180-gb4e10020ba49-dirty'
ESP=/tmp/grub_mnt
echo '=== boot slots ==='
grep -qF 'BOOT_IMAGE=/syslinux/vmlinuz.A' /proc/cmdline
stat -c '%n %s bytes' "$ESP/syslinux/vmlinuz.A" "$ESP/syslinux/vmlinuz.B"
test "$(md5sum "$ESP/syslinux/vmlinuz.A" | awk '{print $1}')" = 'aa7743ea05e28401bb1e23074d48473e'
test -s "$ESP/syslinux/vmlinuz.B"
echo 'A SHA256:'
sha256sum "$ESP/syslinux/vmlinuz.A"
echo '=== modules ==='
test -d "/lib/modules/$KREL"
COUNT=$(find "/lib/modules/$KREL" -type f -name '*.ko' | wc -l | tr -d ' ')
test "$COUNT" -eq 411
test -s "/lib/modules/$KREL/modules.dep"
modinfo -F vermagic "/lib/modules/$KREL/kernel/drivers/net/ethernet/intel/e1000/e1000.ko"
echo "module_count=$COUNT"
echo '=== ksu lifecycle job ==='
test -s /etc/init/ksu-userspace.conf
grep -qF 'start on started arc-boot-continue' /etc/init/ksu-userspace.conf
stat -c '%n %s bytes mode=%a' /etc/init/ksu-userspace.conf
initctl list | grep -i '^ksu-userspace '
echo '=== ready to reboot into updated active A slot ==='
