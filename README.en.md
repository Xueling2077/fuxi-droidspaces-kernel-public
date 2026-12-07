# Fuxi Kernel Build

[简体中文](README.md) | **English**

An automated LineageOS kernel build project for the Xiaomi 13 (fuxi). It uses GitHub Actions to build a replacement kernel `Image` without modifying the stock kernel source or feature configuration.

- `main`: stock LineageOS kernel build.
- [`expansion`](https://github.com/Xueling2077/fuxi-droidspaces-kernel-public/tree/expansion): additional kernel features on top of the stock baseline.

## How it works

1. Fetch a pinned commit from the [LineageOS kernel repository](https://github.com/LineageOS/android_kernel_xiaomi_sm8550) and use Google's Android Clang toolchain. Versions are pinned in [source-lock.env](source-lock.env).
2. Merge the stock `gki_defconfig`, `kalama_GKI.config` and `fuxi_GKI.config`, retaining the kernel release, feature configuration and KMI without applying feature patches.
3. Build `Image` and modules on GitHub Actions with a low-memory build strategy, then upload artifacts and logs after the checks pass.

Current baseline: Linux 5.15.211 (`093e3da978e7`), Android Clang `r563880c`.

## Build

Fork this repository, select **Fuxi kernel build → Run workflow → main** in [Actions](https://github.com/Xueling2077/fuxi-droidspaces-kernel-public/actions/workflows/build.yml), and download the resulting artifacts.

`Image` is a raw kernel image, not a flashable `boot.img`. Repack it using the boot image from the matching ROM and retain the stock vendor modules.

## Verification

- **Source and configuration**: inspect the [version lock](source-lock.env), [build script](scripts/build.sh), and artifact reports `applied.patch` (empty for stock) and `config.diff` (no configuration changes). Only the Pahole version number is excluded from the config baseline comparison.
- **ABI**: compare all 17,412 exported symbols in `Module.symvers` against the [stock baseline](reference/provenance.txt), including CRCs, module providers, export types and namespaces. Any discrepancy prevents publishing `Image`. See `abi-summary.json`.
- **Artifact integrity**: run `sha256sum -c SHA256SUMS` in the extracted directory. Build logs, configuration and ABI reports are included; fork the repository and rebuild to verify independently.

[Stock baseline build](https://github.com/Xueling2077/fuxi-droidspaces-kernel-public/actions/runs/47538818771) · [Config check](scripts/check-config.py) · [ABI check](scripts/check-abi.py)

Passing static checks does not establish runtime compatibility or guarantee bit-for-bit identical images across builds.
