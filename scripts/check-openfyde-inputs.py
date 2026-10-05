#!/usr/bin/env python3
"""Check pinned OpenFyde references before using the prepared 6.12 port."""
import hashlib
import json
import subprocess
import sys
from pathlib import Path

package, root = map(Path, sys.argv[1:3])
sources = json.loads((package / "patches/openfyde-originals/sources.json").read_text())
checked = set()
for source in sources:
    if source["repo"].endswith("project-vmware"):
        tree = root / "upstream/project-vmware"
    else:
        branch = "r132-dev" if "kernel-6_1/" in source["path"] else "r144-dev"
        tree = root / f"upstream/openfyde-{branch}"
    if tree not in checked:
        head = subprocess.check_output(["git", "-C", str(tree), "rev-parse", "HEAD"], text=True).strip()
        if head != source["commit"]:
            raise SystemExit(f"Unexpected OpenFyde commit: {tree}: {head}")
        checked.add(tree)
    digest = hashlib.sha256((tree / source["path"]).read_bytes()).hexdigest()
    if digest != source["sha256"]:
        raise SystemExit(f"OpenFyde patch content mismatch: {source['path']}")
print(f"OpenFyde input patches verified: {len(sources)}")
