# Fuxi Kernel Build

[简体中文](README.md) | **English**

Build the LineageOS kernel for the Xiaomi 13 (fuxi) on GitHub Actions, without maintaining a full kernel source tree in this repository. The project started by enabling kernel features needed by [Droidspaces](https://github.com/ravindu644/Droidspaces-OSS) to run Linux distributions in containers on Android, and later added other general-purpose kernel extensions.

| Branch | Purpose |
| --- | --- |
| `main` | Stock LOS baseline build, without kernel source or feature configuration changes |
| [`expansion`](https://github.com/Xueling2077/fuxi-droidspaces-kernel-public/blob/expansion/README.en.md) | Droidspaces-related container support and other kernel extensions, preserving the existing KMI |

## Compatibility

Device: Xiaomi 13 (`fuxi`, SM8550).

| Item | LOS 23.2 | LOS 24.0 |
| --- | --- | --- |
| Reference ROM | `23.2-20260910-microG-fuxi` | `24.0-20261110-microG-fuxi` |
| Upstream branch | [`lineage-23.2`](https://github.com/LineageOS/android_kernel_xiaomi_sm8550/tree/lineage-23.2) | [`lineage-24.0`](https://github.com/LineageOS/android_kernel_xiaomi_sm8550/tree/lineage-24.0) |
| Commit | [`093e3da978e7`](https://github.com/LineageOS/android_kernel_xiaomi_sm8550/commit/093e3da978e7b954d041a261d40975957c7fe6f1) | [`4c4b5e60e7e9`](https://github.com/LineageOS/android_kernel_xiaomi_sm8550/commit/4c4b5e60e7e95e8fedb4cb44969ee2d20a66bdff) |
| Kernel release | `5.15.211-g093e3da978e7` | `5.15.223-g4c4b5e60e7e9` |
| Android Clang | `r563880c` | `r584948` |
| Source lock | [23.2](source-lock.env) | [24.0](targets/lineage-24.0/source-lock.env) |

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
# LOS 23.2
python3 scripts/check-config.py . running.config running.config
# LOS 24.0
LOS_TARGET=24.0 python3 scripts/check-config.py . running.config running.config
```

`stock: config gate passed` indicates a match with the baseline. Do not flash if compatibility cannot be established.

## Build

1. Fork this repository (include non-default branches if you need the expansion build) and enable Actions.
2. Select the workflow for your LOS version, then **Run workflow → main**.
3. Download the matching artifact after success (retained for seven days).

| LOS | Workflow | Artifact |
| --- | --- | --- |
| 23.2 | [Fuxi kernel build](.github/workflows/build.yml) | `fuxi-main-5.15.211` |
| 24.0 | [Fuxi LOS 24.0 build](.github/workflows/build-los24.yml) | `fuxi-main-5.15.223` |

[Build script](scripts/build.sh)

The workflow fetches pinned LOS source and Google's Android Clang, merges `gki_defconfig`, `kalama_GKI.config`, `fuxi_GKI.config` and release metadata, then builds `Image` and modules with a low-memory strategy. The kernel is staged only after configuration and ABI checks pass.

> `Image` is a raw kernel image, not a flashable `boot.img`, and contains no built-in root solution. Repack it using the matching ROM's boot image, retain the ROM's vendor modules, and back up the original boot image.

## Verification

| Check | Method |
| --- | --- |
| Source | Inspect `source-commit.txt`, `kernel-release.txt` and `toolchain.txt`; stock `applied.patch` is empty |
| Configuration | `config.diff` is empty; the [config check](scripts/check-config.py) compares against the pinned baseline, excluding only the Pahole version number |
| ABI | The [ABI check](scripts/check-abi.py) compares CRCs, providers, export types and namespaces of all existing exports (17,412 on 23.2; 17,478 on 24.0); inspect `abi-summary.json` |
| Integrity | Run `sha256sum -c SHA256SUMS` after extraction |

[23.2 provenance](reference/provenance.txt) · [23.2 reference build](https://github.com/Xueling2077/fuxi-droidspaces-kernel-public/actions/runs/47538818771) · [24.0 provenance](targets/lineage-24.0/provenance.txt) · [24.0 reference build](https://github.com/Xueling2077/fuxi-droidspaces-kernel-public/actions/runs/47757370586)

Build logs and check reports are available for review; rebuilding independently is recommended. SHA256 verifies file integrity only. Static ABI checks do not establish runtime compatibility or guarantee bit-for-bit identical builds. Both LOS 24.0 profiles passed their builds. The [expansion build](https://github.com/Xueling2077/fuxi-droidspaces-kernel-public/actions/runs/47795399515) has a successful boot report on the ROM listed above, with root access, the NTSync device node and BBR confirmed present. Stock has not been independently tested on device.
