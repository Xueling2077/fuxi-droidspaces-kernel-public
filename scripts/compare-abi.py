#!/usr/bin/env python3
import pathlib
import sys

def symbols(path):
    data = {}
    for line in path.read_text().splitlines():
        row = line.split()
        if len(row) < 4:
            raise ValueError("Invalid Module.symvers entry: " + line)
        crc, name, module, kind = row[:4]
        ns = row[4] if len(row) > 4 else ""
        entry = (crc.lower(), module, kind, ns)
        if name in data and data[name] != entry:
            raise ValueError("Conflicting exported symbol: " + name)
        data[name] = entry
    if not data:
        raise ValueError("Empty Module.symvers")
    return data

stock, patched = map(pathlib.Path, sys.argv[1:3])
a = symbols(stock / "Module.symvers")
b = symbols(patched / "Module.symvers")
removed = sorted(a.keys() - b.keys())
added = sorted(b.keys() - a.keys())
changed = sorted(s for s in a.keys() & b.keys() if a[s] != b[s])
print("# In-tree ABI comparison")
print(f"Stock exports: {len(a)}")
print(f"Droidspaces exports: {len(b)}")
print(f"Added symbols: {len(added)}")
print(f"Removed symbols: {len(removed)}")
print(f"Changed exports: {len(changed)}")
release_ok = (stock / "kernel-release.txt").read_text() == (patched / "kernel-release.txt").read_text()
print(f"Release match: {release_ok}")
for label, sequence in (("REMOVED", removed), ("CHANGED", changed), ("ADDED", added)):
    for s in sequence:
        print(f"{label} {s}: {a.get(s, '-')} -> {b.get(s, '-')}")
print("\nThis checks exports from the two rebuilt in-tree configurations.")
print("It does not establish compatibility with the installed vendor/system modules,")
print("with the original signing certificate or with the boot image.")
if removed or changed or not release_ok:
    print("RESULT: ABI DIFFERENCE — do not flash.")
    sys.exit(1)
print("RESULT: Existing in-tree exports unchanged. Further module/signature checks required.")
