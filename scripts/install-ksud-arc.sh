#!/usr/bin/env bash
# Install the package-matched ksud into Android before the first KSU boot.
set -Eeuo pipefail
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

APK_DOWNLOAD='/storage/emulated/0/Download/ksud-x86_64-resukisu-35203'
TARGET='/data/adb/ksud'
EXPECTED_VERSION='4.2.0-rc3-32-g8770c7e3 (uapi: 5)'
EXPECTED_SHA256='0911300cc0b7579538e3f3af16cc8323c1a6b8f99aea89c6dcfd0d18e84a7360'
IPID=$(pgrep -f '^/system/bin/init' | head -n 1 || true)
test -n "$IPID" || { echo 'ERROR: Android container is not running'; exit 2; }
ARC=(nsenter -t "$IPID" -m -p -U --root --)

echo '=== verify staged ksud ==='
echo "android_init_pid=$IPID"
"${ARC[@]}" /system/bin/sh -c "test -s '$APK_DOWNLOAD'"
"${ARC[@]}" /system/bin/sh -c "echo '$EXPECTED_SHA256  $APK_DOWNLOAD' | sha256sum -c -"

echo '=== install ksud into Android data ==='
"${ARC[@]}" /system/bin/sh -c "mkdir -p /data/adb"
if "${ARC[@]}" /system/bin/sh -c "test -e '$TARGET'"; then
    EXISTING_SHA256=$("${ARC[@]}" /system/bin/sh -c "sha256sum '$TARGET' | cut -d ' ' -f 1")
    test "$EXISTING_SHA256" = "$EXPECTED_SHA256" || {
        echo "ERROR: existing $TARGET differs from this package; refusing to replace it" >&2
        exit 3
    }
    echo "matching ksud already installed: $TARGET"
    "${ARC[@]}" /system/bin/sh -c "chmod 0755 '$TARGET'"
else
    # Copy directly to DAEMON_PATH. `ksud install` asks this FydeOS SELinux
    # policy for the `ksu_file` type, which this image does not define.
    "${ARC[@]}" /system/bin/sh -c "cp '$APK_DOWNLOAD' '$TARGET' && chmod 0755 '$TARGET'"
fi

INSTALLED_SHA256=$("${ARC[@]}" /system/bin/sh -c "sha256sum '$TARGET' | cut -d ' ' -f 1")
test "$INSTALLED_SHA256" = "$EXPECTED_SHA256"
"${ARC[@]}" /system/bin/sh -c "test -x '$TARGET'"
printf 'ksud_sha256=%s\n' "$INSTALLED_SHA256"
ACTUAL_VERSION=$("${ARC[@]}" "$TARGET" --version)
printf '%s\n' "$ACTUAL_VERSION"
test "$ACTUAL_VERSION" = "ksud $EXPECTED_VERSION"
echo 'ksud is ready for the Android startup hook.'
