# Fuxi Kernel Build — Expansion

[简体中文](README.md) | **English**

This branch extends the stock LineageOS kernel using configuration fragments and source patches while preserving the original KMI. See [main](https://github.com/Xueling2077/fuxi-droidspaces-kernel-public/tree/main) for the base version, compatibility and verification.

## Directory structure

```text
.
├── .github/workflows/build.yml  # Actions workflow
├── configs/
│   ├── metadata.config        # Kernel release identifier
│   └── expansion.config       # Additional Kconfig settings
├── patches/                    # Ordered source patches
├── reference/                  # Config deltas, ABI baseline and provenance
├── scripts/                    # Build, config and ABI checks
├── tests/                      # Layout checks and NTSync selftest
├── build-profile               # expansion
└── source-lock.env             # Pinned source and toolchain
```

## Adding extensions

1. For existing kernel features, edit [configs/expansion.config](configs/expansion.config) and add the required Kconfig options and dependencies.
2. For source changes or backports, add a numbered patch to [patches/](patches/). If the patch count or newly added files change, update the patch-count check and new-file diff tracking in [scripts/configure.sh](scripts/configure.sh).
3. Start a build and review `config.diff` to confirm all changes and dependencies are intended. Update `reference/expansion-config-delta.tsv` and `reference/expansion-config-sha256.txt` only after review.
4. The ABI check must pass before `Image` is produced. If only new symbols are added, review `abi-diff.tsv` and `Module.symvers`, then update `reference/extension-exports.tsv` and the expected counts in [scripts/check-abi.py](scripts/check-abi.py). Do not update the baseline to bypass CRC or export metadata changes to existing symbols.

## Build

Open Actions in your fork and select **Fuxi kernel build → Run workflow → expansion**.

The [workflow](.github/workflows/build.yml) invokes the [build script](scripts/build.sh) and runs the following pipeline:

```text
Fetch pinned LOS source and Clang
→ Generate stock configuration
→ Apply source patches
→ Merge expansion configuration and check the delta
→ Build Image and modules
→ Check ABI
→ Build the NTSync selftest and upload artifacts
```

Download `fuxi-expansion-5.15.211` from Artifacts after success. If a check fails, review the diagnostic artifact's configuration, ABI report and build logs. See [main](https://github.com/Xueling2077/fuxi-droidspaces-kernel-public/tree/main) for raw `Image` repacking and compatibility requirements.

[Current expansion baseline](reference/provenance.txt)
