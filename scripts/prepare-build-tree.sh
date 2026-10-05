#!/usr/bin/env bash
set -Eeuo pipefail
SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
export VMWARE_PACKAGE_DIR=${VMWARE_PACKAGE_DIR:-$(cd -- "$SCRIPT_DIR/.." && pwd)}
export VMWARE_BUILD_ROOT=${VMWARE_BUILD_ROOT:-"$HOME/vmware-resukisu-susfs-r5-rebuild"}
P="$VMWARE_PACKAGE_DIR"
ROOT="$VMWARE_BUILD_ROOT"
test -f "$P/source-baselines/kernel-vmware.bundle"
test -f "$P/source-baselines/ReSukiSU.bundle"
if [ -e "$ROOT" ]; then
  echo "Refusing to reuse an existing build root: $ROOT" >&2
  exit 2
fi
mkdir -p "$ROOT"
git clone "$P/source-baselines/kernel-vmware.bundle" "$ROOT/kernel-vmware"
git clone "$P/source-baselines/ReSukiSU.bundle" "$ROOT/ReSukiSU"
test "$(git -C "$ROOT/kernel-vmware" rev-parse HEAD)" = d80fc0bb6917f7889026fb7e4cea2e9e4de982f3
git -C "$ROOT/kernel-vmware" apply --index "$P/patches/restore-upstream-source-files.patch"
bash "$P/scripts/finish-prepare-build-tree.sh"
