set -eu
( sleep 2; /sbin/reboot ) >/dev/null 2>&1 </dev/null &
echo 'reboot scheduled'
