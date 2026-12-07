# Fuxi Kernel Build

[简体中文](README.md) | **English**

Build the LineageOS kernel for the Xiaomi 13 (fuxi) on GitHub Actions, without maintaining a full kernel source tree in this repository. The project started by enabling kernel features needed by [Droidspaces](https://github.com/ravindu644/Droidspaces-OSS) to run Linux distributions in containers on Android, and later added other general-purpose kernel extensions.

| Branch | Purpose |
| --- | --- |
| `main` | Stock LOS baseline build, without kernel source or feature configuration changes |
| [`expansion`](https://github.com/Xueling2077/fuxi-droidspaces-kernel-public/blob/expansion/README.en.md) | Droidspaces-related container support and other kernel extensions, preserving the existing KMI |

## Compatibility

| Item | Baseline |
| --- | --- |
| Device | Xiaomi 13 (`fuxi`, SM8550) |
| OS | LineageOS 23.2 |
| Reference ROM | `23.2-20260910-microG-fuxi` |
| Upstream branch | [`lineage-23.2`](https://github.com/LineageOS/android_kernel_xiaomi_sm8550/tree/lineage-23.2) |
| Upstream commit | [`093e3da978e7`](https://github.com/LineageOS/android_kernel_xiaomi_sm8550/commit/093e3da978e7b954d041a261d40975957c7fe6f1) |
| Kernel release | `5.15.211-g093e3da978e7` |
| Toolchain | Android Clang `r563880c` |

Check the device in an Android terminal or `adb shell`:

```sh
getprop ro.product.device
getprop ro.lineage.version
uname -r
```

The device and kernel release should match the table. Confirm that the ROM uses the same kernel source baseline and compatible vendor modules. Neither the ROM release date nor an identical kernel release alone establishes compatibility.

For a device running its stock LOS kernel, check the configuration from a local checkout of this repository's `main` branch (requires ADB, Python 3 and a readable `/proc/config.gz`):

```sh
adb exec-out 'zcat /proc/config.gz' > running.config
python3 scripts/check-config.py . running.config running.config
```

`stock: config gate passed` indicates a match with the baseline. Do not flash if compatibility cannot be established.

## LineageOS 24.0 (in progress)

The independent 24.0 target pins [`4c4b5e60e7e9`](https://github.com/LineageOS/android_kernel_xiaomi_sm8550/commit/4c4b5e60e7e95e8fedb4cb44969ee2d20a66bdff) (Linux 5.15.223) and the candidate Android Clang `r584948`. Select **Fuxi LOS 24.0 reference build** in Actions. This branch collects the stock reference. Only reference reports are uploaded until the new baseline is reviewed; do not flash a 23.2 Image on 24.0 based on its KMI alone. [24.0 source lock](targets/lineage-24.0/source-lock.env) · [Provenance](targets/lineage-24.0/provenance.txt).

## Build

1. Fork this repository (include non-default branches if you need the expansion build) and enable Actions.
2. Select **Fuxi kernel build → Run workflow → main**.
3. Download `fuxi-main-5.15.211` from Artifacts after success (retained for seven days).

[Version lock](source-lock.env) · [Workflow](.github/workflows/build.yml) · [Build script](scripts/build.sh)

The workflow fetches pinned LOS source and Google's Android Clang, merges `gki_defconfig`, `kalama_GKI.config`, `fuxi_GKI.config` and release metadata, then builds `Image` and modules with a low-memory strategy. The kernel is staged only after configuration and ABI checks pass.

> `Image` is a raw kernel image, not a flashable `boot.img`, and contains no built-in root solution. Repack it using the matching ROM's boot image, retain the ROM's vendor modules, and back up the original boot image.

## Verification

| Check | Method |
| --- | --- |
| Source | Inspect `source-commit.txt`, `kernel-release.txt` and `toolchain.txt`; stock `applied.patch` is empty |
| Configuration | `config.diff` is empty; the [config check](scripts/check-config.py) compares against the pinned baseline, excluding only the Pahole version number |
| ABI | The [ABI check](scripts/check-abi.py) compares CRCs, providers, export types and namespaces of all 17,412 existing exports; inspect `abi-summary.json` |
| Integrity | Run `sha256sum -c SHA256SUMS` after extraction |

[Baseline provenance](reference/provenance.txt) · [Historical stock build](https://github.com/Xueling2077/fuxi-droidspaces-kernel-public/actions/runs/47538818771)

Build logs and check reports are available for review; rebuilding independently is recommended. SHA256 verifies file integrity only. Static ABI checks do not establish runtime compatibility or guarantee bit-for-bit identical builds. The reorganized workflow has not yet been fully rebuilt.
