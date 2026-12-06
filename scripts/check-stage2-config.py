#!/usr/bin/env python3
"""Refuse unexpected changes to already-defined stage-1 config settings."""
from pathlib import Path
import sys

def read(path):
    d = {}
    for line in Path(path).read_text().splitlines():
        if line.startswith("CONFIG_") and "=" in line:
            key, value = line.split("=", 1)
            d[key] = value
        elif line.startswith("# CONFIG_") and line.endswith(" is not set"):
            d[line[2:-11]] = "n"
    return d

old, new = map(read, sys.argv[1:3])
allowed = set("CRC_ITU_T ISO9660_FS NTFS3_FS SQUASHFS UDF_FS USB_NET_CDC_MBIM USB_NET_QMI_WWAN USB_NET_RNDIS_HOST USB_SERIAL USB_WDM".split())
errors = []
for key, val in old.items():
    current = new.get(key, "n")
    if val == current:
        continue
    if key.removeprefix("CONFIG_") in allowed and val == "n" and current == "y":
        continue
    errors.append(f"{key}: {val} -> {current}")
if errors:
    sys.exit("Unexpected pre-existing config differences:\n" + "\n".join(errors))
print("Stage-1 config preservation gate passed.")
