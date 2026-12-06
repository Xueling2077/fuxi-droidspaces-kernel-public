#!/usr/bin/env python3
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
    return settings
config = parse(Path(sys.argv[1]))
expected = {}
for p in sys.argv[2:]:
    expected.update(parse(Path(p)))
expected.update({
    "CONFIG_MODVERSIONS":"y", "CONFIG_MODULE_SIG":"y", "CONFIG_MODULE_SIG_PROTECT":"y",
    "CONFIG_MODULE_FORCE_LOAD":"n", "CONFIG_LTO_CLANG_FULL":"y", "CONFIG_CFI_CLANG":"y",
    "CONFIG_DEBUG_INFO_BTF":"y", "CONFIG_DEFAULT_TCP_CONG":'"cubic"',
    "CONFIG_CFS_BANDWIDTH":"n", "CONFIG_CGROUP_PIDS":"n", "CONFIG_NF_TABLES":"y",
    "CONFIG_BRIDGE_NETFILTER":"n", "CONFIG_NF_FLOW_TABLE":"n",
    "CONFIG_ANDROID_KABI_RESERVE":"y", "CONFIG_NF_CONNTRACK_BRIDGE":"n",
})
errors = []
for name, want in expected.items():
    got = config.get(name, "n")
    if got != want:
        errors.append(f"{name}: requested {want}; resolved {got}")
if errors:
    sys.exit("\n".join(errors))
print(f"Verified {len(expected)} requested/preserved settings.")
