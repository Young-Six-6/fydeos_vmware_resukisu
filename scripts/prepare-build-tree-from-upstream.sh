#!/usr/bin/env bash
set -Eeuo pipefail
SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
export VMWARE_PACKAGE_DIR=${VMWARE_PACKAGE_DIR:-$(cd -- "$SCRIPT_DIR/.." && pwd)}
export VMWARE_BUILD_ROOT=${VMWARE_BUILD_ROOT:-"$HOME/vmware-resukisu-susfs-r5-rebuild"}
P="$VMWARE_PACKAGE_DIR"
ROOT="$VMWARE_BUILD_ROOT"
if [ -e "$ROOT" ]; then
  echo "Refusing to reuse an existing build root: $ROOT" >&2
  exit 2
fi
mkdir -p "$ROOT/upstream"
fetch_pinned() {
  local url=$1 target=$2 commit=$3
  git init -q "$target"
  git -C "$target" remote add origin "$url"
  git -C "$target" fetch --depth=1 origin "$commit"
  git -C "$target" checkout --detach FETCH_HEAD
  test "$(git -C "$target" rev-parse HEAD)" = "$commit"
}
fetch_pinned https://chromium.googlesource.com/chromiumos/third_party/kernel \
  "$ROOT/kernel-vmware" b4e10020ba49ded48a0e34144c5eb2fbc813cc2b
fetch_pinned https://github.com/openFyde/project-openfyde-patches.git \
  "$ROOT/upstream/openfyde-r132-dev" 66ac3c9011bfc19407e9e6ada6bf955cdc03568c
fetch_pinned https://github.com/openFyde/project-openfyde-patches.git \
  "$ROOT/upstream/openfyde-r144-dev" 640d16dafd25d70b0990549ca868063b70dc1eb9
fetch_pinned https://github.com/openFyde/project-vmware.git \
  "$ROOT/upstream/project-vmware" 506bd73224817d0a5f3fb18d71a04038a0cb771f
python3 "$P/scripts/check-openfyde-inputs.py" "$P" "$ROOT"
git -C "$ROOT/kernel-vmware" apply --index "$P/patches/chromeos-to-fydeos-vmware.patch"
# ReSukiSU computes its version from commit count. Its history must be complete.
git clone https://github.com/ReSukiSU/ReSukiSU.git "$ROOT/ReSukiSU"
git -C "$ROOT/ReSukiSU" checkout --detach 8770c7e324a22895703c4916b8a16520e0b81c79
bash "$P/scripts/finish-prepare-build-tree.sh"
