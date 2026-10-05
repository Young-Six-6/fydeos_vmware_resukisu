#!/usr/bin/env bash
# Install an upstart job that runs KernelSU's ksud lifecycle events once the
# ARC container has finished booting.
#
# Why this is needed: on this FydeOS image nothing invokes ksud's
# post-fs-data / boot-completed stages.  Without them the kernel never runs
# track_throne(), so ksu_manager_appid stays KSU_INVALID_APPID, the manager is
# never crowned, and the KernelSU app reports "not installed" even though the
# kernel side is healthy.
set -e

JOB=/etc/init/ksu-userspace.conf

echo "=== make the rootfs writable (it mounts ro) ==="
mount -o remount,rw / 2>/dev/null || true
touch /etc/.wtest && rm -f /etc/.wtest && echo "  /etc writable"
rm -f /etc/.wtest

echo
echo "=== write $JOB ==="
cat > "$JOB" <<'EOF'
# KernelSU userspace bootstrap for the ARC/fyDroid container.
#
# Runs ksud's lifecycle stages after the container has booted.  Without this the
# kernel's ksu_manager_appid is never resolved and the manager APK cannot be
# crowned (the app then reports "not installed").
#
# Local addition; not part of stock FydeOS.

description   "KernelSU ksud lifecycle (post-fs-data + boot-completed)"
author        "local"

start on started arc-boot-continue
stop on stopping ui

task
oom score never

script
    LOG=/var/log/ksu-userspace.log
    KSUD=/data/adb/ksud
    echo "$(date -Is) ksu-userspace: waiting for the container" >> "$LOG"

    # Wait (bounded, ~5 min) for Android to report boot completed.
    for i in $(seq 1 60); do
        IPID=$(pgrep -f '^/system/bin/init' | head -n 1)
        if [ -n "$IPID" ]; then
            BC=$(nsenter -t "$IPID" -m -p -U --root -- /system/bin/getprop sys.boot_completed 2>/dev/null | tr -d '\r')
            if [ "$BC" = "1" ]; then
                echo "$(date -Is) ksu-userspace: container ready (pid=$IPID)" >> "$LOG"
                if ! nsenter -t "$IPID" -m -p -U --root -- /system/bin/sh -c "test -x '$KSUD'"; then
                    echo "$(date -Is) ksu-userspace: ERROR missing executable $KSUD" >> "$LOG"
                    exit 1
                fi
                if ! nsenter -t "$IPID" -m -p -U --root -- "$KSUD" post-fs-data >> "$LOG" 2>&1; then
                    echo "$(date -Is) ksu-userspace: ERROR ksud post-fs-data failed" >> "$LOG"
                    exit 1
                fi
                if ! nsenter -t "$IPID" -m -p -U --root -- "$KSUD" boot-completed >> "$LOG" 2>&1; then
                    echo "$(date -Is) ksu-userspace: ERROR ksud boot-completed failed" >> "$LOG"
                    exit 1
                fi
                echo "$(date -Is) ksu-userspace: ksud events done" >> "$LOG"

                # ARC may restore the manager app before ksud completes its scan.
                # Such a process has no inherited [ksu_driver] fd. If the app was
                # already running, restart it now so the new process inherits it.
                sleep 5
                if nsenter -t "$IPID" -m -p -U --root -- /system/bin/sh -c 'ps -A | grep -q "[c]om.resukisu.resukisu"'; then
                    echo "$(date -Is) ksu-userspace: restarting restored ReSukiSU manager after scan" >> "$LOG"
                    nsenter -t "$IPID" -m -p -U --root -- /system/bin/am force-stop com.resukisu.resukisu >> "$LOG" 2>&1 || true
                    sleep 2
                    nsenter -t "$IPID" -m -p -U --root -- /system/bin/am start -n com.resukisu.resukisu/.ui.MainActivity >> "$LOG" 2>&1 || true
                else
                    echo "$(date -Is) ksu-userspace: ReSukiSU manager was not running; leaving it closed" >> "$LOG"
                fi
                exit 0
            fi
        fi
        sleep 5
    done

    echo "$(date -Is) ksu-userspace: timed out waiting for the container" >> "$LOG"
end script
EOF

echo "  written: $(stat -c '%s bytes, mode %a' "$JOB")"

echo
echo "=== validate syntax (upstart will refuse a malformed job) ==="
if initctl check-config 2>/dev/null | head -n 20; then :; fi
initctl list 2>/dev/null | grep -i ksu || echo "  (job not started yet - it triggers on the next container boot)"

echo
echo "=== done ==="
ls -la "$JOB"
