#!/usr/bin/env python3
"""Compare kernel configuration symbols; missing and disabled stay distinct."""
import re
import sys
from pathlib import Path

def read(path):
    result = {}
    for line in Path(path).read_text(encoding="utf-8").splitlines():
        enabled = re.fullmatch(r"(CONFIG_\w+)=(.*)", line)
        disabled = re.fullmatch(r"# (CONFIG_\w+) is not set", line)
        if enabled:
            result[enabled[1]] = enabled[2]
        elif disabled:
            result[disabled[1]] = "n"
    return result

if len(sys.argv) != 3:
    raise SystemExit("Usage: diff-vmware-config.py OLD_CONFIG NEW_CONFIG")
old, new = read(sys.argv[1]), read(sys.argv[2])
print("symbol\tstock\tr5")
for symbol in sorted(old.keys() | new.keys()):
    if old.get(symbol) != new.get(symbol):
        print(f"{symbol}\t{old.get(symbol, '未出现')}\t{new.get(symbol, '未出现')}")
