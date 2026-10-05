#!/bin/bash
set -euo pipefail
cd ~/vmware-resukisu-susfs/ReSukiSU
echo '=== manager identity ==='
sed -n '1,85p' kernel/manager/manager_identity.h
sed -n '35,75p' kernel/manager/manager.c
echo '=== GET/SET app profile ioctl handling ==='
grep -n 'do_get_app_profile\|do_set_app_profile' kernel/supercall/dispatch.c
sed -n '180,270p' kernel/supercall/dispatch.c
echo '=== default and per-app module-unmount policy ==='
sed -n '35,78p' kernel/policy/allowlist.c
sed -n '180,270p' kernel/policy/allowlist.c
sed -n '300,344p' kernel/policy/allowlist.c
echo '=== persist and delete profile APIs ==='
grep -R -n -E --include='*.c' --include='*.h' 'ksu_delete_app_profile|delete_app_profile|remove_app_profile|KSU_APP_PROFILE_PRESERVE_UID' kernel/policy kernel/supercall | head -80
