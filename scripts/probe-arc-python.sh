#!/bin/bash
set -euo pipefail
PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
export PATH
IPID=""
for proc in /proc/[0-9]*; do
  pid=${proc##*/}
  [ -x "$proc/root/system/bin/cmd" ] || continue
  [ -d "$proc/root/data/adb" ] || continue
  [ "$(cat "$proc/comm" 2>/dev/null || true)" = init ] || continue
  args=$(tr '\0' ' ' < "$proc/cmdline" 2>/dev/null || true)
  if [ "${args#*/system/bin/init second_stage}" != "$args" ]; then IPID=$pid; break; fi
done
[ -n "$IPID" ] || { echo 'ARC init not found'; exit 2; }
echo "ARC init pid=$IPID"
command -v python3
nsenter -t "$IPID" -m -p -U -- /usr/bin/python3 -c 'import os,sys; print("python",sys.executable,"uid",os.getuid(),"euid",os.geteuid()); print("root",os.readlink("/proc/self/root")); print("ksu-dev",os.path.exists("/dev/ksu"))'
