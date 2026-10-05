import importlib.util
import shlex
import os
import sys
from pathlib import Path

if len(sys.argv) < 2:
    raise SystemExit("usage: sudo_guest.py <local-root-script> [script-args ...]")
local_script = Path(sys.argv[1])
if not local_script.is_file():
    raise SystemExit(f"missing script: {local_script}")

helper_override = os.environ.get("VMWARE_SSH_HELPER")
helper = Path(helper_override) if helper_override else Path(__file__).resolve().parents[1] / "_dev.py"
if not helper.is_file():
    raise SystemExit(f"SSH helper not found: {helper}")
spec = importlib.util.spec_from_file_location("vmware_dev", helper)
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)
t = mod.connect()
try:
    ch = t.open_session()
    ch.set_combine_stderr(True)
    ch.settimeout(3600)
    script_args = " ".join(shlex.quote(arg) for arg in sys.argv[2:])
    ch.exec_command("export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin; sudo -S -p '' bash -s -- " + script_args)
    ch.sendall((mod.PASS + "\n").encode())
    with local_script.open("rb") as f:
        while True:
            block = f.read(65536)
            if not block:
                break
            ch.sendall(block)
    ch.shutdown_write()
    while True:
        data = ch.recv(65536)
        if not data:
            break
        sys.stdout.buffer.write(data)
        sys.stdout.buffer.flush()
        if ch.exit_status_ready() and not ch.recv_ready():
            break
    rc = ch.recv_exit_status()
    ch.close()
    print(f"[sudo rc={rc}]")
    raise SystemExit(rc)
finally:
    t.close()
