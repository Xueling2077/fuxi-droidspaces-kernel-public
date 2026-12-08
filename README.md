# Fuxi Kernel Build

**简体中文** | [English](README.en.md)

使用 GitHub Actions 构建小米 13（fuxi）的 LineageOS 内核，不在本仓库维护完整内核源码。项目最初用于补齐 [Droidspaces](https://github.com/ravindu644/Droidspaces-OSS) 所需的内核功能，使 Android 能通过容器运行 Linux 发行版，随后逐步加入其他通用内核扩展。

| 分支 | 用途 |
| --- | --- |
| `main` | 原版 LOS 基线构建，不修改内核源码及功能配置 |
| [`expansion`](https://github.com/Xueling2077/fuxi-droidspaces-kernel-public/blob/expansion/README.md) | Droidspaces 相关容器支持及其他内核扩展，保持原有 KMI |

## 适用范围

设备：小米 13（`fuxi`，SM8550）。

| 项目 | LOS 23.2 | LOS 24.0 |
| --- | --- | --- |
| 参考 ROM | `23.2-20260910-microG-fuxi` | `24.0-20261110-microG-fuxi` |
| 上游分支 | [`lineage-23.2`](https://github.com/LineageOS/android_kernel_xiaomi_sm8550/tree/lineage-23.2) | [`lineage-24.0`](https://github.com/LineageOS/android_kernel_xiaomi_sm8550/tree/lineage-24.0) |
| 上游提交 | [`093e3da978e7`](https://github.com/LineageOS/android_kernel_xiaomi_sm8550/commit/093e3da978e7b954d041a261d40975957c7fe6f1) | [`4c4b5e60e7e9`](https://github.com/LineageOS/android_kernel_xiaomi_sm8550/commit/4c4b5e60e7e95e8fedb4cb44969ee2d20a66bdff) |
| 内核标识 | `5.15.211-g093e3da978e7` | `5.15.223-g4c4b5e60e7e9` |
| Android Clang | `r563880c` | `r584948` |
| 版本锁定 | [23.2](source-lock.env) | [24.0](targets/lineage-24.0/source-lock.env) |

在 Android 终端或 `adb shell` 中检查：

```sh
getprop ro.product.device
getprop ro.lineage.version
uname -r
```

设备及内核标识应与上表一致，并确认 ROM 使用相同的内核源码基线和兼容的厂商模块。ROM 发布日期或内核标识相同均不足以单独证明兼容性。

若设备运行原版 LOS 内核，可在本仓库 `main` 分支的本地目录进一步检查配置（需要 ADB、Python 3 及可读的 `/proc/config.gz`）：

```sh
adb exec-out 'zcat /proc/config.gz' > running.config
# LOS 23.2
python3 scripts/check-config.py . running.config running.config
# LOS 24.0
LOS_TARGET=24.0 python3 scripts/check-config.py . running.config running.config
```

`stock: config gate passed` 表示配置匹配基线；若无法确认兼容性，不要刷入。

## 构建

1. Fork 本仓库（如需扩展版，取消仅复制默认分支的选项），启用 Actions。
2. 选择对应系统版本的工作流，再选择 **Run workflow → main**。
3. 构建成功后下载对应产物（保留 7 天）。

| LOS | 工作流 | 产物 |
| --- | --- | --- |
| 23.2 | [Fuxi kernel build](.github/workflows/build.yml) | `fuxi-main-5.15.211` |
| 24.0 | [Fuxi LOS 24.0 build](.github/workflows/build-los24.yml) | `fuxi-main-5.15.223` |

[构建脚本](scripts/build.sh)

工作流获取锁定的 LOS 源码及官方 Clang，合并 `gki_defconfig`、`kalama_GKI.config`、`fuxi_GKI.config` 和版本标识配置，以低内存策略编译 `Image` 与模块，仅在配置和 ABI 检查通过后输出内核。

> `Image` 是原始内核镜像，不是可直接刷入的 `boot.img`，也未内置 Root。使用对应 ROM 的启动镜像重新封装，保留 ROM 随附的厂商模块，并备份原始启动镜像。

## 验证

| 检查 | 方法 |
| --- | --- |
| 源码 | 核对 `source-commit.txt`、`kernel-release.txt`、`toolchain.txt`；原版 `applied.patch` 为空 |
| 配置 | `config.diff` 无差异；[配置检查](scripts/check-config.py) 与锁定基准比较，仅忽略 Pahole 版本号 |
| ABI | [ABI 检查](scripts/check-abi.py) 比较对应版本全部原有导出符号（23.2：17,412；24.0：17,478）的 CRC、来源、类型与命名空间；查看 `abi-summary.json` |
| 完整性 | 解压后运行 `sha256sum -c SHA256SUMS` |

[23.2 基线来源](reference/provenance.txt) · [23.2 基线构建](https://github.com/Xueling2077/fuxi-droidspaces-kernel-public/actions/runs/47538818771) · [24.0 基线来源](targets/lineage-24.0/provenance.txt) · [24.0 基线构建](https://github.com/Xueling2077/fuxi-droidspaces-kernel-public/actions/runs/47757370586)

构建日志与检查报告均可审阅，建议自行构建验证。SHA256 仅验证文件完整性；静态 ABI 检查不等于真机兼容性证明，也不保证逐字节一致的构建结果。LOS 24.0 原版及扩展版均通过构建；[扩展版](https://github.com/Xueling2077/fuxi-droidspaces-kernel-public/actions/runs/47795399515) 已收到上述 ROM 的真机启动反馈，Root、NTSync 设备节点与 BBR 均可识别。原版尚未单独进行真机验证。
