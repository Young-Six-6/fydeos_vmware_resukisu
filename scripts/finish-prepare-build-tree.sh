#!/usr/bin/env bash
set -Eeuo pipefail
SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
PKG_DIR=${VMWARE_PACKAGE_DIR:-$(cd -- "$SCRIPT_DIR/.." && pwd)}
ROOT=${VMWARE_BUILD_ROOT:-"$HOME/vmware-resukisu-susfs-r5-rebuild"}
K="$ROOT/kernel-vmware"
R="$ROOT/ReSukiSU"
test "$(git -C "$K" write-tree)" = 4150f704d46e120a53f8866d476c460636b4507f
test "$(git -C "$R" rev-parse HEAD)" = 8770c7e324a22895703c4916b8a16520e0b81c79
test "$(git -C "$R" rev-list --count HEAD)" = 4503
git -C "$K" apply "$PKG_DIR/patches/vmware-kernel-working-tree.patch"
git -C "$R" apply "$PKG_DIR/patches/vmware-resukisu-working-tree.patch"
mkdir -p "$ROOT/patches"
for patch in vmware-resukisu-inline-v2.patch vmware-resukisu-namespace-uid.patch \
  vmware-resukisu-manager-appid.patch vmware-resukisu-root-namespace.patch; do
  install -m 0644 "$PKG_DIR/patches/$patch" "$ROOT/patches/$patch"
done
install -m 0644 "$PKG_DIR/configs/device.config" "$K/.config"
git -C "$K" apply "$PKG_DIR/configs/device-to-r5.patch"
cmp "$K/.config" "$PKG_DIR/artifacts/config-vmware-resukisu-susfs.txt"
install -m 0755 "$PKG_DIR/scripts/build-vmware-resukisu-susfs-v5.sh" "$ROOT/build-vmware-resukisu-susfs-v5.sh"
test "$(readlink -f "$K/drivers/kernelsu")" = "$R/kernel"
for source in arch/x86/kernel/vmlinux.lds.S arch/x86/boot/compressed/vmlinux.lds.S include/asm-generic/vmlinux.lds.h; do
  test -s "$K/$source"
done
echo "Prepared VMware r5 source: $ROOT"
echo 'Next: cd to the build root and run ./build-vmware-resukisu-susfs-v5.sh'
