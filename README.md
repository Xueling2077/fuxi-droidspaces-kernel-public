# Fuxi Kernel Build — Expansion

**简体中文** | [English](README.en.md)

通过 Kconfig 配置和源码补丁扩展原版 LOS 内核，同时保持原有 KMI。[基础版本、适用范围与验证方法](https://github.com/Xueling2077/fuxi-droidspaces-kernel-public/blob/main/README.md)。

## 功能扩展

[Droidspaces](https://github.com/ravindu644/Droidspaces-OSS) 是 Android/Linux 容器运行时，可共享宿主内核运行带有 systemd 或 OpenRC 的 Linux 发行版，无需虚拟机。本分支参考其[内核配置指南](https://github.com/ravindu644/Droidspaces-OSS/blob/main/Documentation/Kernel-Configuration.md)，补齐容器相关配置，并通过 [SYSVIPC 补丁](patches/0001-droidspaces-sysvipc-kabi.patch) 利用 KABI 预留字段避免改变原有结构布局。

本项目仅提供内核；Droidspaces 和 Root 需另行安装，可在 Droidspaces 的 Requirements 页面检查实际运行的内核支持情况。

| 类别 | 相对原版新增的内核支持 |
| --- | --- |
| Droidspaces 与 Linux 容器 | System V IPC、POSIX 消息队列、PID/IPC/User Namespace、devtmpfs、tmpfs ACL/xattr |
| 网络 | MACVLAN、VXLAN、IPSet、IPv6 NAT、BBR、CAKE、PIE |
| 防火墙 | nftables（IPv4/IPv6/INET/ARP/Bridge/Netdev）、NAT、TPROXY、iptables-nft 兼容 |
| USB 外设 | CH341、CP210x、FTDI、PL2303、Option、RNDIS Host、MBIM、QMI WWAN、USB/IP |
| 本地文件系统 | NTFS3、ISO9660/Joliet、UDF、SquashFS、Btrfs、XFS |
| 网络文件系统 | CIFS（SMB 2.1/3）、NFS 3/4、9P 客户端 |
| Windows 兼容层 | NTSync |
| 虚拟化 I/O 与观测 | VirtIO PCI/MMIO、Block/Net/Console/SCSI/VSOCK、VHOST_NET、DAMON |

累计新增启用 147 项配置（含依赖），通过 4 个源码补丁实现 SYSVIPC、nftables 的 KABI 布局适配及 NTSync 移植。历史构建保留全部 17,412 个原版导出符号，新增 782 个，原有 CRC 及导出属性不变。

保留 CUBIC 默认拥塞控制、原有调度与温控策略，不解锁 KVM。内核支持不代表相应用户空间功能已经可用。

[完整扩展配置](configs/expansion.config) · [源码补丁](patches/) · [配置差异](reference/expansion-config-delta.tsv)

## 项目结构

| 路径 | 用途 |
| --- | --- |
| [`configs/`](configs/) | 内核版本标识和扩展配置 |
| [`patches/`](patches/) | 按序应用的源码补丁 |
| [`reference/`](reference/) | 配置差异、哈希、ABI 基线及来源 |
| [`scripts/`](scripts/) | 构建及配置、ABI 检查 |
| [`tests/`](tests/) | 结构布局检查及 NTSync 自测试 |
| [`source-lock.env`](source-lock.env) / [`build-profile`](build-profile) | 版本锁定及构建类型 |
| [`.github/workflows/build.yml`](.github/workflows/build.yml) | Actions 构建工作流 |

## 添加扩展

1. **配置**：在 [configs/expansion.config](configs/expansion.config) 中添加功能所需的 Kconfig 选项及依赖。
2. **补丁**：如需修改或移植源码，将编号补丁放入 [patches/](patches/)，同步调整 [configure.sh](scripts/configure.sh) 的补丁数量检查和新增文件的 diff 记录。
3. **配置基线**：运行构建，检查诊断产物中的 `config.diff`、`config-los`、`config-built`；审查通过后才更新 `reference/expansion-config-delta.tsv` 与 `reference/expansion-config-sha256.txt`。配置哈希计算见 [check-config.py](scripts/check-config.py)。
4. **ABI 基线**：重新构建并检查 `abi-summary.json`、`abi-diff.tsv` 及 `Module.symvers`。若仅有经审查的新增符号，追加到 `reference/extension-exports.tsv` 并更新 [check-abi.py](scripts/check-abi.py) 中的预期数量；不得放宽原有符号检查。

配置或 ABI 检查失败时不会输出部署用 `Image`。不得通过修改既有基线来掩盖兼容性变化。

## LineageOS 24.0（适配中）

24.0 独立目标锁定 [`4c4b5e60e7e9`](https://github.com/LineageOS/android_kernel_xiaomi_sm8550/commit/4c4b5e60e7e95e8fedb4cb44969ee2d20a66bdff)（Linux 5.15.223）及候选 Android Clang `r584948`。在 Actions 中选择 **Fuxi LOS 24.0 reference build**，本分支分别构建原版与扩展版并比较配置及 ABI。新基线审核通过前仅上传参考报告，不输出可刷入镜像；不要仅凭 KMI 一致在 24.0 上刷入 23.2 的 Image。[24.0 版本锁定](targets/lineage-24.0/source-lock.env) · [基线来源](targets/lineage-24.0/provenance.txt)。

## 构建

Fork 时包含 `expansion` 分支，在 Actions 中选择 **Fuxi kernel build → Run workflow → expansion**。

[工作流](.github/workflows/build.yml) 调用 [构建脚本](scripts/build.sh)，依次执行：

```text
锁定源码与工具链
→ 生成原版配置
→ 应用补丁、合并扩展配置
→ 配置检查
→ 编译 Image 和模块
→ ABI 检查
→ 编译 NTSync 自测试、上传产物
```

成功后下载 `fuxi-expansion-5.15.211`（保留 7 天）。失败时检查 `fuxi-expansion-diagnostics` 中的报告与日志。

[扩展基线来源](reference/provenance.txt) · [历史成功构建](https://github.com/Xueling2077/fuxi-droidspaces-kernel-public/actions/runs/47654573218)

历史累计扩展版已在小米 13 上确认启动；完整功能回归与整理后工作流的全量构建尚未完成。
