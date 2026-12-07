#!/usr/bin/env python3
"""Compare stock and cumulative extension exports; reject any incompatible change."""
import gzip
import json
import os
import sys
from pathlib import Path

root, candidate_file, kernel, output = map(Path, sys.argv[1:5])
profile = (root / "build-profile").read_text().strip()
target = os.environ.get("LOS_TARGET", "23.2")
if target == "23.2":
    target_dir = root
elif target == "24.0":
    target_dir = root / "targets/lineage-24.0"
else:
    sys.exit("Unknown LOS target: " + target)
reference = target_dir / "reference"
if target == "24.0":
    counts = json.loads((reference / "export-counts.json").read_text())
    expected_stock = counts["stock"]
    expected_expansion = counts["expansion"]
else:
    expected_stock, expected_expansion = 17412, 18194
ref = {}


def add(lines):
    for line in lines:
        name, crc, provider, kind, namespace = line.rstrip("\n").split("\t")
        if name in ref:
            raise ValueError(f"Duplicate reference: {name}")
        ref[name] = (crc, provider, kind, namespace)


with gzip.open(reference / "stock-exports.tsv.gz", "rt") as f:
    add(f)
if len(ref) != expected_stock:
    raise ValueError("Incomplete stock baseline")
stock_count = len(ref)
if profile == "expansion":
    with (reference / "extension-exports.tsv").open() as f:
        add(f)
    if len(ref) != expected_expansion:
        raise ValueError("Incomplete cumulative extension baseline")
    expected_count = expected_expansion
elif profile == "stock":
    expected_count = expected_stock
else:
    raise ValueError("Unknown build profile")

actual = {}
for line in candidate_file.read_text().splitlines():
    crc, name, provider, kind, *namespace = line.split()
    if name in actual:
        raise ValueError(f"Duplicate export: {name}")
    actual[name] = (crc, provider, kind, " ".join(namespace))
if "module_layout" not in actual:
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
passed = not (missing or crc_changed or metadata_changed) and len(actual) == expected_count
report = dict(profile=profile, stock_exports=stock_count, reference_exports=len(ref),
              candidate_exports=len(actual), expected_candidate_exports=expected_count,
              added=len(added), added_vs_stock=len(actual)-stock_count, removed=len(missing),
              changed_crc=len(crc_changed), changed_export_metadata=len(metadata_changed),
              affected_listed_kmi=len(required), module_layout_reference=ref["module_layout"][0],
              module_layout_candidate=actual["module_layout"][0], gate_passed=passed,
              runtime_tested=False)
(output / "abi-summary.json").write_text(json.dumps(report, indent=2) + "\n")
with (output / "abi-diff.tsv").open("w") as f:
    f.write("status\tsymbol\told_crc\tnew_crc\tKMI\n")
    for status, symbols in (("removed", missing), ("CRC", crc_changed),
                            ("metadata", metadata_changed), ("added", added)):
        for s in symbols:
            f.write(f"{status}\t{s}\t{ref.get(s, ('-',))[0]}\t{actual.get(s, ('-',))[0]}\t{int(s in kmi)}\n")
print(json.dumps(report, indent=2))
if not passed:
    sys.exit("ABI gate failed: do not flash. Full diagnostic report is in artifacts.")
print("Static ABI comparison passed. Runtime device compatibility must be tested separately.")
