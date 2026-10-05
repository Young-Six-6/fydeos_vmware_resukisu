#!/usr/bin/env python3
"""SSH helper for the FydeOS guest: one connection, no auth-probe.

The guest runs OpenSSH 10 with PAM keyboard-interactive and locks the account
after a few failed attempts, so this never issues a speculative auth_none
probe and never retries authentication.  Transport-level hiccups are retried,
because the first connect after a guest boot sometimes loses the banner.

Usage:
  python _dev.py exec  <script.sh>                 run a local script on the guest
  python _dev.py push  <script.sh> <l> <r> [<l> <r> ...]
  python _dev.py pushrun <script.sh> <l> <r> [...]
"""
import os
import socket
import sys
import time

import paramiko

HOST = os.environ.get("GL_HOST", "")
PORT = int(os.environ.get("GL_PORT", "22"))
USER = os.environ.get("GL_USER", "chronos")
# Prefill this in the caller's environment. Never put a real credential here.
PASS = os.environ.get("VMWARE_SSH_PASSWORD", "")


def connect(retries=4):
    if not HOST:
        raise SystemExit("GL_HOST is empty; enter the FydeOS VM IP in PowerShell before connecting")
    if not PASS:
        raise SystemExit("VMWARE_SSH_PASSWORD is empty; enter the chronos password in PowerShell before connecting")
    last = None
    for attempt in range(retries + 1):
        try:
            sock = socket.create_connection((HOST, PORT), timeout=30)
            t = paramiko.Transport(sock)
            t.banner_timeout = 60
            t.auth_timeout = 90
            t.start_client(timeout=40)
            # Auth method differs per host: the FydeOS guest's PAM stack only
            # offers keyboard-interactive, the Ubuntu build host only accepts
            # password/publickey.  Never probe speculatively on the guest - it
            # counts against the lockout tally.
            if os.environ.get("GL_AUTH", "kbd") == "password":
                t.auth_password(USER, PASS)
            else:
                t.auth_interactive(
                    USER, lambda title, instr, fields: [PASS] * len(fields))
            if not t.is_authenticated():
                raise RuntimeError("is_authenticated() false after auth")
            return t
        except paramiko.AuthenticationException:
            raise SystemExit("AUTH FAILED - refusing to retry (lockout risk)")
        except Exception as exc:  # noqa: BLE001
            last = exc
            if attempt < retries:
                time.sleep(4)
    raise SystemExit("connect failed after retries: %r" % last)


def run(t, cmd, timeout=3600):
    # The guest's exec channel starts with PATH=/opt/bin only, so anything
    # outside it (md5sum, tar, mount, ...) is "command not found" unless we set
    # a real PATH first.
    cmd = ("export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:"
           "/sbin:/bin; " + cmd)
    ch = t.open_session()
    # Merge stderr into the channel, otherwise failures print nothing.
    ch.set_combine_stderr(True)
    ch.settimeout(timeout)
    ch.exec_command(cmd)
    while True:
        data = ch.recv(65536)
        if not data:
            break
        sys.stdout.write(data.decode("utf-8", "replace"))
        sys.stdout.flush()
        if ch.exit_status_ready() and not ch.recv_ready():
            break
    rc = ch.recv_exit_status()
    ch.close()
    return rc


def put(t, local, remote):
    sftp = paramiko.SFTPClient.from_transport(t)
    sftp.get_channel().settimeout(3600)
    size = os.path.getsize(local)
    sys.stdout.write("  upload %s (%d B) -> %s\n" % (os.path.basename(local), size, remote))
    sys.stdout.flush()
    sftp.put(local, remote)
    st = sftp.stat(remote)
    sftp.close()
    if st.st_size != size:
        raise SystemExit("size mismatch after upload: %d != %d" % (st.st_size, size))
    sys.stdout.write("    ok (%d B)\n" % st.st_size)


def main():
    mode = sys.argv[1]
    script = sys.argv[2]
    pairs = sys.argv[3:]
    cmd = open(script, encoding="utf-8").read()

    t = connect()
    try:
        if mode in ("push", "pushrun"):
            if len(pairs) % 2:
                raise SystemExit("local/remote pairs required")
            for i in range(0, len(pairs), 2):
                put(t, pairs[i], pairs[i + 1])
        if mode in ("exec", "pushrun"):
            sys.stdout.write("\n--- run ---\n")
            rc = run(t, cmd)
            sys.stdout.write("\n[rc=%d]\n" % rc)
            return rc
        return 0
    finally:
        t.close()


if __name__ == "__main__":
    sys.exit(main())
