#!/usr/bin/env python3
"""Enforce the reviewed LOS config and exact cumulative expansion delta."""
import hashlib
import os
import sys
from pathlib import Path


def parse(path):
    settings = {}
    for line in path.read_text().splitlines():
        if line.startswith("CONFIG_") and "=" in line:
            name, value = line.split("=", 1)
            settings[name] = value
        elif line.startswith("# CONFIG_") and line.endswith(" is not set"):
            settings[line[2:-11]] = "n"
    # Retain tool capability checks; ignore only pahole's version integer.
    settings.pop("CONFIG_PAHOLE_VERSION", None)
    return settings


def digest(settings):
    return hashlib.sha256("".join(
        key + "=" + value + "\n" for key, value in sorted(settings.items())
    ).encode()).hexdigest()


root, stock, built = map(Path, sys.argv[1:4])
profile = (root / "build-profile").read_text().strip()
baseline, actual = parse(stock), parse(built)
target = os.environ.get("LOS_TARGET", "23.2")
if target == "23.2":
    target_dir = root
elif target == "24.0":
    target_dir = root / "targets/lineage-24.0"
else:
    sys.exit("Unknown LOS target: " + target)
reference = target_dir / "reference"
if digest(baseline) != (reference / "stock-config-sha256.txt").read_text().strip():
    sys.exit("LOS config differs from the pinned successful baseline: " + digest(baseline))
delta = {(k, baseline.get(k, "<absent>"), actual.get(k, "<absent>"))
         for k in baseline.keys() | actual.keys() if baseline.get(k) != actual.get(k)}
expected = set()
fragments = [target_dir / "configs/metadata.config"]
if profile == "expansion":
    expected = {tuple(line.split("\t")) for line in
                (reference / "expansion-config-delta.tsv").read_text().splitlines()}
    fragments.append(root / "configs/expansion.config")
    if digest(actual) != (reference / "expansion-config-sha256.txt").read_text().strip():
        print("Expansion config hash differs:", digest(actual), file=sys.stderr)
elif profile != "stock":
    sys.exit("Unknown build profile: " + profile)

if delta != expected:
    sys.exit(f"Unapproved config delta: {sorted(delta - expected)}; missing: {sorted(expected - delta)}")
if profile == "expansion" and digest(actual) != (reference / "expansion-config-sha256.txt").read_text().strip():
    sys.exit("Expansion config hash mismatch (review reference files)")
requested = {}
for f in fragments:
    requested.update(parse(f))
requested.update({
    "CONFIG_MODVERSIONS": "y", "CONFIG_MODULE_SIG": "y", "CONFIG_MODULE_SIG_PROTECT": "y",
    "CONFIG_MODULE_FORCE_LOAD": "n", "CONFIG_LTO_CLANG_FULL": "y", "CONFIG_CFI_CLANG": "y",
    "CONFIG_DEBUG_INFO_BTF": "y", "CONFIG_DEFAULT_TCP_CONG": '"cubic"',
    "CONFIG_CFS_BANDWIDTH": "n", "CONFIG_CGROUP_PIDS": "n", "CONFIG_BRIDGE_NETFILTER": "n",
    "CONFIG_NF_FLOW_TABLE": "n", "CONFIG_ANDROID_KABI_RESERVE": "y", "CONFIG_NF_CONNTRACK_BRIDGE": "n",
    "CONFIG_NF_TABLES": "y" if profile == "expansion" else "n",
})
errors = [f"{key}: requested {value}; resolved {actual.get(key, 'n')}"
          for key, value in requested.items() if actual.get(key, "n") != value]
if errors:
    sys.exit("\n".join(errors))
print(f"{profile}: config gate passed ({len(delta)} exact changes; {len(requested)} requested/preserved settings).")
