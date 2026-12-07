# Fuxi Kernel Build — Expansion

[简体中文](README.md) | **English**

Extend the stock LOS kernel through Kconfig settings and source patches while preserving the existing KMI. See the [base version, compatibility and verification](https://github.com/Xueling2077/fuxi-droidspaces-kernel-public/blob/main/README.en.md).

## Directory structure

```text
.
├── .github/workflows/build.yml  # Actions workflow
├── configs/
│   ├── metadata.config         # Release identifier
│   └── expansion.config        # Additional configuration
├── patches/                    # Ordered source patches
├── reference/                  # Config deltas, ABI baseline and provenance
├── scripts/                    # Build and checks
├── tests/                      # Layout checks and NTSync selftest
├── build-profile               # expansion
└── source-lock.env             # Pinned source and toolchain
```

## Adding extensions

1. **Configuration**: add the required Kconfig options and dependencies to [configs/expansion.config](configs/expansion.config).
2. **Patches**: for source modifications or backports, add numbered patches to [patches/](patches/) and adjust the patch-count check and new-file diff tracking in [configure.sh](scripts/configure.sh).
3. **Config baseline**: run a build and review `config.diff`, `config-los` and `config-built` in the diagnostic artifact. Only after review, update `reference/expansion-config-delta.tsv` and `reference/expansion-config-sha256.txt`. See [check-config.py](scripts/check-config.py) for config hashing.
4. **ABI baseline**: rebuild and review `abi-summary.json`, `abi-diff.tsv` and `Module.symvers`. If there are only reviewed new exports, append them to `reference/extension-exports.tsv` and update the expected counts in [check-abi.py](scripts/check-abi.py). Do not relax the checks for existing exports.

A failed config or ABI check prevents staging a deployment `Image`. Do not change existing baseline entries to hide compatibility changes.

## Build

Include the `expansion` branch when forking, then select **Fuxi kernel build → Run workflow → expansion** in Actions.

The [workflow](.github/workflows/build.yml) invokes the [build script](scripts/build.sh):

```text
Fetch pinned source and toolchain
→ Generate stock configuration
→ Apply patches and merge expansion configuration
→ Check configuration
→ Build Image and modules
→ Check ABI
→ Build NTSync selftest and upload artifacts
```

Download `fuxi-expansion-5.15.211` after success (retained for seven days). If the build fails, review the reports and logs in `fuxi-expansion-diagnostics`.

[Expansion baseline provenance](reference/provenance.txt) · [Historical successful build](https://github.com/Xueling2077/fuxi-droidspaces-kernel-public/actions/runs/47654573218)

The historical cumulative expansion build has been confirmed to boot on a Xiaomi 13. Full runtime regression testing and a complete rebuild of the reorganized workflow are still pending.
