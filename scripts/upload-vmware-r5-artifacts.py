"""Upload the three fixed r5 deployment inputs through the bundled SSH helper."""
import importlib.util
from pathlib import Path


root = Path(__file__).resolve().parents[1]
helper = root / "_dev.py"
spec = importlib.util.spec_from_file_location("vmware_dev", helper)
if spec is None or spec.loader is None:
    raise SystemExit(f"cannot load SSH helper: {helper}")
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)

files = [
    (root / "artifacts" / "vmlinuz.A", "/home/chronos/user/vmlinuz.A.resukisu-35203-r5"),
    (
        root / "artifacts" / "modules-vmware-resukisu-susfs.tar.gz",
        "/home/chronos/user/modules-vmware-resukisu-susfs-r5.tar.gz",
    ),
    (
        root / "scripts" / "appid-check-resukisu-r5.py",
        "/home/chronos/user/appid-check-resukisu-r5.py",
    ),
]
missing = [str(local) for local, _ in files if not local.is_file()]
if missing:
    raise SystemExit("missing package files:\n" + "\n".join(missing))

transport = mod.connect()
try:
    for local, remote in files:
        mod.put(transport, str(local), remote)
finally:
    transport.close()

print("Upload complete. The deployment script has not been run yet.")
