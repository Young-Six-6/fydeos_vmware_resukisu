#!/usr/bin/env python3
"""Upload the bundled Android APK and module ZIPs to FydeOS Downloads."""
import importlib.util
import tempfile
import zipfile
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
DOWNLOADS = "/home/chronos/user/MyFiles/Downloads"
MANAGER_ARCHIVE = ROOT / "bin" / "Manager-release.zip"
MODULES = [
    ROOT / "bin" / "Zygisk-Next-1.5.0-843-5217106-release.zip",
    ROOT / "bin" / "LSPosed-v2.0.1-7639-release.zip",
]
KSUD = ROOT / "artifacts" / "ksud-x86_64-resukisu-35203"


def select_manager_apk(archive: Path) -> bytes:
    with zipfile.ZipFile(archive) as bundle:
        matches = [
            name for name in bundle.namelist()
            if Path(name).name.endswith("-x86_64-release.apk")
        ]
        if len(matches) != 1:
            raise SystemExit(
                f"expected one x86_64 Manager APK in {archive.name}, found {len(matches)}"
            )
        return bundle.read(matches[0])


def load_helper():
    helper = ROOT / "_dev.py"
    spec = importlib.util.spec_from_file_location("vmware_dev", helper)
    if spec is None or spec.loader is None:
        raise SystemExit(f"cannot load SSH helper: {helper}")
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def main() -> None:
    missing = [
        str(path) for path in [MANAGER_ARCHIVE, *MODULES, KSUD] if not path.is_file()
    ]
    if missing:
        raise SystemExit("missing package files:\n" + "\n".join(missing))

    mod = load_helper()
    transport = mod.connect()
    try:
        with tempfile.TemporaryDirectory(prefix="resukisu-manager-") as temp_dir:
            manager_apk = Path(temp_dir) / "ReSukiSU_Manager.apk"
            manager_apk.write_bytes(select_manager_apk(MANAGER_ARCHIVE))
            mod.put(
                transport,
                str(manager_apk),
                f"{DOWNLOADS}/ReSukiSU_Manager.apk",
            )
        for archive in MODULES:
            mod.put(transport, str(archive), f"{DOWNLOADS}/{archive.name}")
        mod.put(transport, str(KSUD), f"{DOWNLOADS}/{KSUD.name}")
    finally:
        transport.close()

    print("Android packages uploaded to FydeOS Files > Downloads.")
    print("The matching ksud binary is included for the Android startup hook.")
    print("Install ReSukiSU_Manager.apk first; use the two ZIPs later in ReSukiSU Manager.")


if __name__ == "__main__":
    main()
