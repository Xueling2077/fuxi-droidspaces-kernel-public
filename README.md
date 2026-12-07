# Fuxi Kernel Build

**简体中文** | [English](README.en.md)

适用于小米 13（fuxi）的 LineageOS 内核自动构建项目。在不修改原版内核源码和功能配置的前提下，使用 GitHub Actions 构建可替换的内核 `Image`。

- `main`：原版 LineageOS 内核构建。
- [`expansion`](https://github.com/Xueling2077/fuxi-droidspaces-kernel-public/tree/expansion)：在原版基础上的功能扩展。

## 适用范围

| 项目 | 基线 |
| --- | --- |
| 设备 | 小米 13（`fuxi`，SM8550） |
| 系统 | LineageOS 23.2 |
| 参考 ROM | `23.2-20260910-microG-fuxi` |
| 上游分支 | [`lineage-23.2`](https://github.com/LineageOS/android_kernel_xiaomi_sm8550/tree/lineage-23.2) |
| 上游提交 | [`093e3da978e7`](https://github.com/LineageOS/android_kernel_xiaomi_sm8550/commit/093e3da978e7b954d041a261d40975957c7fe6f1) |
| 内核标识 | `5.15.211-g093e3da978e7` |
| 编译器 | Android Clang `r563880c` |

刷入前，在 Android 的终端或 `adb shell` 中检查：

```sh
getprop ro.product.device    # fuxi
getprop ro.lineage.version   # 参考 ROM 见上表
uname -r                     # 5.15.211-g093e3da978e7
```

ROM 日期早于或晚于参考版本，不代表一定兼容。应确认设备、内核标识、实际源码基线及原厂模块均匹配；内核标识相同也不是充分条件。

如果当前运行的是原版内核，可在本仓库 `main` 分支的本地目录中进一步检查配置（需设备启用并允许读取 `/proc/config.gz`、电脑安装 ADB 和 Python 3）：

```sh
adb exec-out 'zcat /proc/config.gz' > running.config
python3 scripts/check-config.py . running.config running.config
```

出现 `stock: config gate passed` 表示配置符合已锁定的原版基线。若配置不同或无法确认源码和模块兼容性，先不要刷入。

## 构建原理

1. 从 [LineageOS 内核仓库](https://github.com/LineageOS/android_kernel_xiaomi_sm8550) 拉取指定提交，使用 Android 官方 Clang 编译器。版本统一在 [source-lock.env](source-lock.env) 中锁定。
2. 合并原版 `gki_defconfig`、`kalama_GKI.config` 和 `fuxi_GKI.config`，保持原有内核版本、功能配置及 KMI，不应用功能补丁。
3. 在 GitHub Actions 中使用低内存构建策略完成 `Image` 和模块编译，检查通过后上传构建产物与日志。

## 构建

Fork 本仓库，在自己的仓库中打开 Actions，选择 **Fuxi kernel build → Run workflow → main**，完成后从 Artifacts 下载产物。[工作流](.github/workflows/build.yml)

`Image` 是原始内核镜像，并非可直接刷入的 `boot.img`；应使用对应 ROM 的启动镜像重新封装，保留原厂模块。

## 验证

- **源码与配置**：检查 [版本锁定](source-lock.env)、[构建脚本](scripts/build.sh) 及产物 `applied.patch`（原版为空）、`config.diff`（无配置差异）。配置基准仅忽略 Pahole 版本号。
- **ABI**：将 `Module.symvers` 中全部 17,412 个导出符号与[原版基线](reference/provenance.txt)逐一比较，包括 CRC、模块来源、导出类型及命名空间；任何差异均阻止产出 `Image`。结果见 `abi-summary.json`。
- **产物完整性**：在解压后的目录执行 `sha256sum -c SHA256SUMS`。构建日志、配置和 ABI 报告均随产物提供，可自行 Fork 并重新构建验证。

[原版基线构建记录](https://github.com/Xueling2077/fuxi-droidspaces-kernel-public/actions/runs/47538818771) · [配置检查](scripts/check-config.py) · [ABI 检查](scripts/check-abi.py)

静态检查通过不等于真机兼容性证明，也不保证不同构建的镜像逐字节一致。
