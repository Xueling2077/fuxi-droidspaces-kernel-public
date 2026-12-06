#!/usr/bin/env python3
"""Verify the exact Stage 2C baseline and allow only the reviewed expansion delta."""
import hashlib
import sys
from pathlib import Path

def parse(p):
    d = {}
    for line in Path(p).read_text().splitlines():
        if line.startswith("CONFIG_") and "=" in line:
            name, value = line.split("=", 1)
            d[name] = value
        elif line.startswith("# CONFIG_") and line.endswith(" is not set"):
            d[line[2:-11]] = "n"
    # Tool capability/config settings remain checked; only the version integer
    # may differ between local preflight and the hosted runner.
    d.pop("CONFIG_PAHOLE_VERSION", None)
    return d

old, new = map(parse, sys.argv[1:3])
digest = hashlib.sha256("".join(k+"="+v+"\n" for k,v in sorted(old.items())).encode()).hexdigest()
if digest != Path(sys.argv[4]).read_text().strip():
    sys.exit(f"Stage 2C config differs from pinned successful artifact: {digest}")
actual = {(k,old.get(k,"<absent>"),new.get(k,"<absent>")) for k in old.keys() | new.keys() if old.get(k) != new.get(k)}
expected = {tuple(l.split("\t")) for l in Path(sys.argv[3]).read_text().splitlines()}
if expected != actual:
    sys.exit(f"Unapproved diff: {sorted(actual-expected)}; missing diff: {sorted(expected-actual)}")
print(f"Expansion config gate passed ({len(actual)} exact changes).")
