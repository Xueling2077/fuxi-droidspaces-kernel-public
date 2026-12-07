#!/usr/bin/env python3
"""Collect independent LOS 24.0 references; never approve deployment during bootstrap."""
import gzip
import hashlib
import json
import sys
from pathlib import Path

STATUS = "LOS 24.0 REFERENCE CANDIDATE ONLY — NOT FOR FLASHING"


def config(path):
    result = {}
    for line in path.read_text().splitlines():
        if line.startswith("CONFIG_") and "=" in line:
            key, value = line.split("=", 1)
            result[key] = value
        elif line.startswith("# CONFIG_") and line.endswith(" is not set"):
            result[line[2:-11]] = "n"
    result.pop("CONFIG_PAHOLE_VERSION", None)
    return result


def config_digest(cfg):
    return hashlib.sha256("".join(f"{k}={v}\n" for k, v in sorted(cfg.items())).encode()).hexdigest()


def delta(stock, built):
    return [(k, stock.get(k, "<absent>"), built.get(k, "<absent>"))
            for k in sorted(stock.keys() | built.keys()) if stock.get(k) != built.get(k)]


def tsv(rows):
    return "".join("\t".join(row) + "\n" for row in rows)


def ensure(ok, message):
    if not ok:
        sys.exit(message)


def check_config(root, profile, report):
    stock, built = (config(report / p) for p in ("config-los", "config-built"))
    ensure(bool(stock) and bool(built), "Missing kernel configuration")
    requested = config(root / "targets/lineage-24.0/configs/metadata.config")
    required = {
        "CONFIG_MODVERSIONS": "y", "CONFIG_MODULE_SIG": "y",
        "CONFIG_MODULE_SIG_PROTECT": "y", "CONFIG_MODULE_FORCE_LOAD": "n",
        "CONFIG_LTO_CLANG_FULL": "y", "CONFIG_CFI_CLANG": "y",
        "CONFIG_DEBUG_INFO_BTF": "y", "CONFIG_ANDROID_KABI_RESERVE": "y",
        "CONFIG_DEFAULT_TCP_CONG": '"cubic"',
    }
    requested.update(required)
    changes = delta(stock, built)
    (report / "candidate-config-delta.tsv").write_text(tsv(changes))
    (report / "candidate-stock-config-sha256.txt").write_text(config_digest(stock) + "\n")
    (report / "candidate-built-config-sha256.txt").write_text(config_digest(built) + "\n")
    if profile == "stock":
        ensure(not changes, "Stock configuration changed")
        ensure(not (report / "applied.patch").stat().st_size, "Stock source was modified")
    elif profile == "expansion":
        requested.update(config(root / "configs/expansion.config"))
        requested.update({
            "CONFIG_CFS_BANDWIDTH": "n", "CONFIG_CGROUP_PIDS": "n",
            "CONFIG_BRIDGE_NETFILTER": "n", "CONFIG_NF_FLOW_TABLE": "n",
            "CONFIG_NF_CONNTRACK_BRIDGE": "n",
        })
        # Retain every enabled stock setting (including built-in vs module).
        losses = [(k, a, b) for k, a, b in changes
                  if a in ("y", "m") and a != b]
        ensure(not losses, f"Enabled stock settings changed: {losses}")
    else:
        sys.exit(f"Unknown profile: {profile}")
    errors = [f"{k}: expected {v}, got {built.get(k, 'n')}"
              for k, v in requested.items() if built.get(k, "n") != v]
    ensure(not errors, "\n".join(errors))
    print(f"{profile}: candidate config checks passed ({len(changes)} differences); exact reference review still required.")


def exports(path):
    result = {}
    for line in path.read_text().splitlines():
        crc, name, provider, kind, *namespace = line.split()
        ensure(name not in result, f"Duplicate export: {name}")
        ensure(kind.startswith("EXPORT_SYMBOL") and len(crc) == 10 and crc.startswith("0x"),
               f"Invalid export: {line}")
        int(crc, 16)
        result[name] = (crc, provider, kind, " ".join(namespace))
    ensure("module_layout" in result and len(result) > 10000, "Incomplete Module.symvers")
    return result


def candidate(report):
    sym = exports(report / "Module.symvers")
    (report / "candidate-exports.tsv").write_text(tsv((name, *sym[name]) for name in sorted(sym)))
    print(f"Candidate has {len(sym)} exports; module_layout CRC {sym['module_layout'][0]}.")
    return sym


def compare(stock_dir, expansion_dir, output):
    for d in (stock_dir, expansion_dir):
        ensure((d / "STATUS.txt").read_text().strip() == STATUS, f"Incomplete candidate: {d}")
        ensure(not (d / "Image").exists(), "Unexpected deployable Image in candidate artifact")
    for name in ("source-commit.txt", "kernel-release.txt", "clang-source-commit.txt"):
        ensure((stock_dir / name).read_bytes() == (expansion_dir / name).read_bytes(),
               f"Candidates disagree on {name}")
    ensure((stock_dir / "toolchain.txt").read_bytes() == (expansion_dir / "toolchain.txt").read_bytes(),
           "Candidates use different toolchains")
    stock = config(stock_dir / "config-built")
    ensure(stock == config(stock_dir / "config-los") == config(expansion_dir / "config-los"),
           "Independent stock configs disagree")
    expanded = config(expansion_dir / "config-built")
    a = exports(stock_dir / "Module.symvers")
    b = exports(expansion_dir / "Module.symvers")
    missing = sorted(a.keys() - b.keys())
    added = sorted(b.keys() - a.keys())
    crc = sorted(k for k in a.keys() & b.keys() if a[k][0] != b[k][0])
    metadata = sorted(k for k in a.keys() & b.keys() if a[k][1:] != b[k][1:])
    passed = not (missing or crc or metadata)
    report = dict(stock_exports=len(a), expansion_exports=len(b), added=len(added),
                  removed=len(missing), changed_crc=len(crc), changed_export_metadata=len(metadata),
                  module_layout_stock=a["module_layout"][0], module_layout_expansion=b["module_layout"][0],
                  config_changes=len(delta(stock, expanded)), gate_passed=passed,
                  reference_reviewed=False, runtime_tested=False, deployable=False)
    (output / "abi-summary.json").write_text(json.dumps(report, indent=2) + "\n")
    (output / "abi-diff.tsv").write_text(tsv([("status", "symbol", "old", "new")] + [
        (status, k, "|".join(a.get(k, ())), "|".join(b.get(k, ())))
        for status, keys in (("removed", missing), ("CRC", crc), ("metadata", metadata), ("added", added))
        for k in keys]))
    (output / "expansion-config-delta.tsv").write_text(tsv(delta(stock, expanded)))
    print(json.dumps(report, indent=2))
    ensure(passed, "LOS 24.0 ABI comparison failed; do not flash")
    # Candidate references are for review, not automatically installed or approved.
    for name, cfg in (("stock", stock), ("expansion", expanded)):
        (output / f"{name}-config-sha256.txt").write_text(config_digest(cfg) + "\n")
    (output / "stock-exports.tsv.gz").write_bytes(gzip.compress(
        tsv((k, *a[k]) for k in sorted(a)).encode(), mtime=0))
    (output / "extension-exports.tsv").write_text(tsv((k, *b[k]) for k in added))


if __name__ == "__main__":
    action, *args = sys.argv[1:]
    if action == "config":
        root, profile, report = args
        check_config(Path(root), profile, Path(report))
    elif action == "candidate":
        candidate(Path(args[0]))
    elif action == "compare":
        compare(*map(Path, args))
    else:
        sys.exit(f"Unknown action: {action}")
