#!/usr/bin/env python3
"""Compare a candidate with the stock rebuild plus validated Stage 1, 2A and 2B exports; never claim runtime certification."""
import gzip
import json
import sys
from pathlib import Path

ref_file, candidate_file, kernel, output = map(Path, sys.argv[1:5])
ref = {}
with gzip.open(ref_file, "rt") as f:
    for line in f:
        name, crc, provider, kind, namespace = line.rstrip("\n").split("\t")
        if name in ref:
            raise ValueError(f"Duplicate reference: {name}")
        ref[name] = (crc, provider, kind, namespace)
if len(ref) != 17412:
    raise ValueError("Incomplete stock baseline")
extra = {}
for line in Path(sys.argv[5]).read_text().splitlines():
    name, crc, provider, kind, namespace = line.split("\t")
    if name in ref or name in extra:
        raise ValueError(f"Duplicate stage-1 reference: {name}")
    extra[name] = (crc, provider, kind, namespace)
if len(extra) != 49:
    raise ValueError("Incomplete stage-1 delta")
ref.update(extra)
extra = {}
for line in Path(sys.argv[6]).read_text().splitlines():
    name, crc, provider, kind, namespace = line.split("\t")
    if name in ref or name in extra:
        raise ValueError(f"Duplicate stage-2A reference: {name}")
    extra[name] = (crc, provider, kind, namespace)
if len(extra) != 43:
    raise ValueError("Incomplete stage-2A delta")
ref.update(extra)
extra = {}
for line in Path(sys.argv[7]).read_text().splitlines():
    name, crc, provider, kind, namespace = line.split("\t")
    if name in ref or name in extra:
        raise ValueError(f"Duplicate stage-2B reference: {name}")
    extra[name] = (crc, provider, kind, namespace)
if len(extra) != 60:
    raise ValueError("Incomplete stage-2B delta")
ref.update(extra)
actual = {}
for line in candidate_file.read_text().splitlines():
    crc, name, provider, kind, *namespace = line.split()
    if name in actual:
        raise ValueError(f"Duplicate export: {name}")
    actual[name] = (crc, provider, kind, " ".join(namespace))
if len(ref) != 17564 or "module_layout" not in actual:
    raise ValueError("Incomplete ABI input")
kmi = set()
for p in (kernel / "android").glob("abi_gki_aarch64*"):
    if not p.is_file() or "." in p.name:
        continue
    kmi.update(line.strip() for line in p.read_text().splitlines()
               if line.strip() and not line.lstrip().startswith(("#", "[")))
missing = sorted(ref.keys() - actual.keys())
added = sorted(actual.keys() - ref.keys())
crc_changed = sorted(s for s in ref.keys() & actual.keys() if ref[s][0] != actual[s][0])
metadata_changed = sorted(s for s in ref.keys() & actual.keys() if ref[s][1:] != actual[s][1:])
required = sorted((set(missing) | set(crc_changed) | set(metadata_changed)) & kmi)
passed = not (missing or crc_changed or metadata_changed)
report = dict(reference_exports=len(ref), candidate_exports=len(actual),
              added=len(added), removed=len(missing), changed_crc=len(crc_changed),
              changed_export_metadata=len(metadata_changed), affected_listed_kmi=len(required),
              module_layout_reference=ref["module_layout"][0],
              module_layout_candidate=actual["module_layout"][0],
              gate_passed=passed, runtime_tested=False)
(output / "abi-summary.json").write_text(json.dumps(report, indent=2) + "\n")
with (output / "abi-diff.tsv").open("w") as f:
    f.write("status\tsymbol\told_crc\tnew_crc\tKMI\n")
    for status, symbols in (("removed", missing), ("CRC", crc_changed),
                            ("metadata", metadata_changed), ("added", added)):
        for s in symbols:
            f.write(f"{status}\t{s}\t{ref.get(s, ('-',))[0]}\t{actual.get(s, ('-',))[0]}\t{int(s in kmi)}\n")
print(json.dumps(report, indent=2))
if not passed:
    print("ABI gate failed: do not flash. Full diagnostic report is in artifacts.", file=sys.stderr)
    sys.exit(1)
print("Static stock + stage-1 + stage-2A + stage-2B comparison passed. Device compatibility still requires runtime validation.")
