#!/usr/bin/env bash
set -euo pipefail

ROOT="${VMWARE_BUILD_ROOT:-$HOME/vmware-resukisu-susfs-r5-rebuild}"
K="$ROOT/kernel-vmware"
R="$ROOT/ReSukiSU"
OUT="$ROOT/dist-vmware-resukisu-susfs-r5"
MODOUT="$ROOT/modout-vmware-r5"
LOG="$ROOT/build-vmware-resukisu-susfs-r5.log"
JOBS=${JOBS:-12}

KHEAD=$(git -C "$K" rev-parse HEAD)
case "$KHEAD" in
  b4e10020ba49ded48a0e34144c5eb2fbc813cc2b|d80fc0bb6917f7889026fb7e4cea2e9e4de982f3) ;;
  *) echo "Unexpected VMware kernel baseline: $KHEAD" >&2; exit 2 ;;
esac
test "$(git -C "$K" write-tree)" = 4150f704d46e120a53f8866d476c460636b4507f
test -s "$K/arch/x86/kernel/vmlinux.lds.S"
test -s "$K/arch/x86/boot/compressed/vmlinux.lds.S"
test -s "$K/include/asm-generic/vmlinux.lds.h"
test "$(git -C "$R" rev-parse HEAD)" = 8770c7e324a22895703c4916b8a16520e0b81c79
test "$(readlink -f "$K/drivers/kernelsu")" = "$R/kernel"
test "$(git -C "$R" rev-list --count HEAD)" = 4503
grep -qF "SYSCALL_ENTRY(reboot)" "$K/security/chromiumos/android_whitelists.h"
grep -qF "ksu_handle_execveat" "$K/fs/exec.c"
grep -qF "ksu_task_uid" "$R/kernel/include/ksu_uid.h"
grep -qF "ksu_task_uid()" "$R/kernel/supercall/perm.c"
grep -qF "== (u16)KSU_INVALID_APPID" "$R/kernel/manager/manager.c"
grep -qF 'make_kuid(current_user_ns(), profile->uid)' "$R/kernel/policy/app_profile.c"
grep -qF 'make_kgid(current_user_ns(), profile->gid)' "$R/kernel/policy/app_profile.c"
git -C "$R" apply --reverse --check "$ROOT/patches/vmware-resukisu-namespace-uid.patch"
git -C "$R" apply --reverse --check "$ROOT/patches/vmware-resukisu-manager-appid.patch"
git -C "$R" apply --reverse --check "$ROOT/patches/vmware-resukisu-root-namespace.patch"
git -C "$K" apply --reverse --check "$ROOT/patches/vmware-resukisu-inline-v2.patch"
test ! -e "$OUT"
test ! -e "$MODOUT"
mkdir -p "$OUT" "$MODOUT"

export PATH=/opt/ddk/clang/clang-r536225/bin:$PATH
test "$(git hash-object /opt/ddk/clang/clang-r536225/bin/clang)" = aea05bce30ed310efe30e513da09759bc55df8c8
test "$(git hash-object /opt/ddk/clang/clang-r536225/bin/clang-19)" = 769ca90c3e4c794b8c9aec96be8c8f3edfeee37f
test "$(git hash-object /opt/ddk/clang/clang-r536225/bin/lld)" = feef9d8a19e15f0c91d33c2481b9b091b74c389a
test "$(pahole --version)" = v1.25
export ARCH=x86_64 LLVM=1 LLVM_IAS=1
export LOCALVERSION='-01180-gb4e10020ba49-dirty'
export KBUILD_BUILD_USER=builder KBUILD_BUILD_HOST=buildhost
export KBUILD_BUILD_VERSION=26
export KBUILD_BUILD_TIMESTAMP='Sun Oct  4 19:43:17 CST 2026'

KREL=$(make -s -C "$K" kernelrelease)
test "$KREL" = '6.12.54-01180-gb4e10020ba49-dirty'
printf 'Starting VMware-only ReSukiSU+SUSFS build: %s\n' "$KREL"
printf 'clang: '; clang --version | head -1
printf 'jobs: %s; source: %s; output: %s\n' "$JOBS" "$K" "$OUT"

if ! make -j"$JOBS" -C "$K" bzImage modules > "$LOG" 2>&1; then
  echo 'KERNEL_BUILD_FAILED'
  tail -n 120 "$LOG"
  exit 1
fi
grep -E -- '-- ReSukiSU version code:|-- ReSukiSU version name:|-- SUSFS_VERSION:|using SuSFS Inline hook|susfs_inline:|susfs_feature_check:|kernel/built-in\.a|Kernel: arch/x86/boot/bzImage' "$LOG" | tail -80 || true
grep -qF -- '-- ReSukiSU version code: 35203' "$LOG"
test -s "$K/arch/x86/boot/bzImage"
test -s "$K/vmlinux"

if ! make -j"$JOBS" -C "$K" INSTALL_MOD_STRIP=1 INSTALL_MOD_PATH="$MODOUT" modules_install >> "$LOG" 2>&1; then
  echo 'MODULES_INSTALL_FAILED'
  tail -n 120 "$LOG"
  exit 1
fi

MDIR="$MODOUT/lib/modules/$KREL"
test -d "$MDIR"
rm -f "$MDIR/build" "$MDIR/source"
depmod -b "$MODOUT" "$KREL"
cp "$K/arch/x86/boot/bzImage" "$OUT/vmlinuz.A"
cp "$K/.config" "$OUT/config-vmware-resukisu-susfs.txt"
tar -C "$MODOUT" -czf "$OUT/modules-vmware-resukisu-susfs.tar.gz" "lib/modules/$KREL"
(cd "$OUT" && md5sum vmlinuz.A modules-vmware-resukisu-susfs.tar.gz > MD5SUMS)
(cd "$OUT" && sha256sum vmlinuz.A modules-vmware-resukisu-susfs.tar.gz > SHA256SUMS)

COUNT=$(find "$MDIR" -type f -name '*.ko' | wc -l)
SIZE=$(stat -c '%s' "$OUT/vmlinuz.A")
MODSIZE=$(stat -c '%s' "$OUT/modules-vmware-resukisu-susfs.tar.gz")
SUSFS=$(grep -E '^#define SUSFS_VERSION ' "$K/include/linux/susfs.h" | head -1 | sed 's/.*"\([^"]*\)".*/\1/')
cat > "$ROOT/BUILD-INFO.md" <<EOF
# VMware ReSukiSU + SUSFS build

- Kernel target: FydeOS VMware, x86_64, kernelrelease \`$KREL\`
- Kernel source baseline: \`$KHEAD\`
- Prepared platform index tree: \`4150f704d46e120a53f8866d476c460636b4507f\`
- ChromiumOS base: \`b4e10020ba49ded48a0e34144c5eb2fbc813cc2b\`; OpenFyde forward port plus VMware/ARC fixes, followed by the r5 SUSFS/ReSukiSU patches.
- ReSukiSU source: official \`ReSukiSU/ReSukiSU\` main at \`$(git -C "$R" rev-parse HEAD)\`
- ReSukiSU commit count: $(git -C "$R" rev-list --count HEAD); computed KSU version code: 35203
- Kernel SUSFS: $SUSFS
- VMware Kconfig: \`CONFIG_VMWARE_PVSCSI=y\`, \`CONFIG_DRM_VMWGFX=y\`
- ReSukiSU config: \`CONFIG_KSU=y\`, \`CONFIG_KSU_SUSFS=y\`, \`CONFIG_KSU_X86_PATCH_SYSCALL_DISPATCHER=y\`, \`CONFIG_KALLSYMS_ALL=y\`
- Toolchain: $(clang --version | head -1)
- Hook adaptation: \`patches/vmware-resukisu-inline-v2.patch\` (also copied beside \`kernel-vmware\`)
- ARC alt-syscall: Android whitelist admits \`reboot\` for ReSukiSU supercalls; see \`patches/vmware-resukisu-inline-v2.patch\`
- ARC namespace UID mapping: current task UID/EUID are translated through \`current_user_ns()\`; see \`patches/vmware-resukisu-namespace-uid.patch\`
- ARC root profile mapping: root UID/GID and supplementary groups are translated through \`current_user_ns()\`; see \`patches/vmware-resukisu-root-namespace.patch\`
- Manager appid sentinel: cast the 16-bit invalid sentinel before comparing; see \`patches/vmware-resukisu-manager-appid.patch\`
- Kernel image: \`dist-vmware-resukisu-susfs-r5/vmlinuz.A\` ($SIZE bytes)
- Modules: \`dist-vmware-resukisu-susfs-r5/modules-vmware-resukisu-susfs.tar.gz\` ($MODSIZE bytes, $COUNT modules)
- Build log: \`build-vmware-resukisu-susfs-r5.log\`

This revision includes ARC reboot allowlisting, namespace-aware current UID/EUID and root profile mapping, and the manager appid sentinel comparison fix.
EOF

printf '%s\n' '--- built-in feature symbols ---'
grep -E ' (ksu_handle_execveat|ksu_susfs|susfs_get_version|susfs_set_uname)$' "$K/System.map" | head -40 || true
printf '%s\n' '--- artifact summary ---'
printf 'kernelrelease=%s\nkernel_bytes=%s\nmodules=%s\nmodules_archive_bytes=%s\n' "$KREL" "$SIZE" "$COUNT" "$MODSIZE"
cat "$OUT/MD5SUMS"
cat "$OUT/SHA256SUMS"
