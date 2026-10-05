#!/usr/bin/env bash
set -Eeuo pipefail
if [ "$#" -ne 3 ]; then
  echo 'Usage: export-platform-patches.sh UPSTREAM_REPO SNAPSHOT_REPO NEW_OUTPUT_DIRECTORY' >&2
  exit 2
fi
UPSTREAM=$(cd -- "$1" && pwd)
SNAPSHOT=$(cd -- "$2" && pwd)
OUT=$3
BASE=b4e10020ba49ded48a0e34144c5eb2fbc813cc2b
PORTED=d80fc0bb6917f7889026fb7e4cea2e9e4de982f3
test "$(git -C "$UPSTREAM" rev-parse "$BASE^{tree}")" = 35b5cbbd2ca9e6ef3b00cebb2d117fb1172e7deb
test "$(git -C "$SNAPSHOT" rev-parse "$PORTED^{tree}")" = f9fab12fb7a82bcd07fb4110866d02bda9221479
if [ -e "$OUT" ]; then
  echo "Output directory already exists: $OUT" >&2
  exit 2
fi
mkdir -p "$OUT"
export GIT_ALTERNATE_OBJECT_DIRECTORIES="$(git -C "$SNAPSHOT" rev-parse --path-format=absolute --git-path objects)"
# Both committed trees are read without staging or changing either repository.
# The deleted entries are snapshot omissions, not intentional platform changes.
git -C "$UPSTREAM" diff --binary --full-index --diff-filter=AM "$BASE" "$PORTED" \
  > "$OUT/chromeos-to-fydeos-vmware.patch"
git -C "$UPSTREAM" diff --binary --full-index --diff-filter=A "$PORTED" "$BASE" \
  > "$OUT/restore-upstream-source-files.patch"
(cd "$OUT" && sha256sum ./*.patch > SHA256SUMS)
echo "Exported platform patches: $OUT"
