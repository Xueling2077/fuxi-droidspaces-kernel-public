# Fuxi Kernel Build

[简体中文](README.md) | **English**

An automated LineageOS kernel build project for the Xiaomi 13 (fuxi). It uses GitHub Actions to build a replacement kernel `Image` without modifying the stock kernel source or feature configuration.

- `main`: stock LineageOS kernel build.
- [`expansion`](https://github.com/Xueling2077/fuxi-droidspaces-kernel-public/tree/expansion): additional kernel features on top of the stock baseline.

## Compatibility

| Item | Baseline |
| --- | --- |
| Device | Xiaomi 13 (`fuxi`, SM8550) |
| OS | LineageOS 23.2 |
| Reference ROM | `23.2-20260910-microG-fuxi` |
| Upstream branch | [`lineage-23.2`](https://github.com/LineageOS/android_kernel_xiaomi_sm8550/tree/lineage-23.2) |
| Upstream commit | [`093e3da978e7`](https://github.com/LineageOS/android_kernel_xiaomi_sm8550/commit/093e3da978e7b954d041a261d40975957c7fe6f1) |
| Kernel release | `5.15.211-g093e3da978e7` |
| Compiler | Android Clang `r563880c` |

Before flashing, check the device in an Android terminal or `adb shell`:

```sh
getprop ro.product.device    # fuxi
getprop ro.lineage.version   # see the reference ROM above
uname -r                     # 5.15.211-g093e3da978e7
```

A ROM being older or newer than the reference build does not establish compatibility. Confirm the device, kernel release, actual source baseline and stock vendor modules all match; an identical kernel release alone is not sufficient.

If the device is running its stock kernel, check its configuration from a local checkout of this repository's `main` branch (requires a readable `/proc/config.gz` on the device and ADB and Python 3 on the computer):

```sh
adb exec-out 'zcat /proc/config.gz' > running.config
python3 scripts/check-config.py . running.config running.config
```

`stock: config gate passed` indicates a match with the pinned stock configuration. Do not flash if the configuration differs or if source and vendor module compatibility cannot be established.

## How it works

1. Fetch a pinned commit from the [LineageOS kernel repository](https://github.com/LineageOS/android_kernel_xiaomi_sm8550) and use Google's Android Clang toolchain. Versions are pinned in [source-lock.env](source-lock.env).
2. Merge the stock `gki_defconfig`, `kalama_GKI.config` and `fuxi_GKI.config`, retaining the kernel release, feature configuration and KMI without applying feature patches.
3. Build `Image` and modules on GitHub Actions with a low-memory build strategy, then upload artifacts and logs after the checks pass.

## Build

Fork this repository, open Actions in your fork, select **Fuxi kernel build → Run workflow → main**, and download the resulting artifacts. [Workflow](.github/workflows/build.yml)

`Image` is a raw kernel image, not a flashable `boot.img`. Repack it using the boot image from the matching ROM and retain the stock vendor modules.

## Verification

- **Source and configuration**: inspect the [version lock](source-lock.env), [build script](scripts/build.sh), and artifact reports `applied.patch` (empty for stock) and `config.diff` (no configuration changes). Only the Pahole version number is excluded from the config baseline comparison.
- **ABI**: compare all 17,412 exported symbols in `Module.symvers` against the [stock baseline](reference/provenance.txt), including CRCs, module providers, export types and namespaces. Any discrepancy prevents publishing `Image`. See `abi-summary.json`.
- **Artifact integrity**: run `sha256sum -c SHA256SUMS` in the extracted directory. Build logs, configuration and ABI reports are included; fork the repository and rebuild to verify independently.

[Stock baseline build](https://github.com/Xueling2077/fuxi-droidspaces-kernel-public/actions/runs/47538818771) · [Config check](scripts/check-config.py) · [ABI check](scripts/check-abi.py)

Passing static checks does not establish runtime compatibility or guarantee bit-for-bit identical images across builds.
