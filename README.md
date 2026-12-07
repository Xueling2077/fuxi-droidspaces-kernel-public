# Fuxi Kernel Build — Expansion

**简体中文** | [English](README.en.md)

通过 Kconfig 配置和源码补丁扩展原版 LOS 内核，同时保持原有 KMI。[基础版本、适用范围与验证方法](https://github.com/Xueling2077/fuxi-droidspaces-kernel-public/blob/main/README.md)。

## 目录结构

```text
.
├── .github/workflows/build.yml  # Actions 工作流
├── configs/
│   ├── metadata.config         # 版本标识
│   └── expansion.config        # 扩展配置
├── patches/                    # 按编号应用的源码补丁
├── reference/                  # 配置差异、ABI 基线及来源
├── scripts/                    # 构建与检查
├── tests/                      # 布局检查与 NTSync 自测试
├── build-profile               # expansion
└── source-lock.env             # 源码与工具链版本锁定
```

## 添加扩展

1. **配置**：在 [configs/expansion.config](configs/expansion.config) 中添加功能所需的 Kconfig 选项及依赖。
2. **补丁**：如需修改或移植源码，将编号补丁放入 [patches/](patches/)，同步调整 [configure.sh](scripts/configure.sh) 的补丁数量检查和新增文件的 diff 记录。
3. **配置基线**：运行构建，检查诊断产物中的 `config.diff`、`config-los`、`config-built`；审查通过后才更新 `reference/expansion-config-delta.tsv` 与 `reference/expansion-config-sha256.txt`。配置哈希计算见 [check-config.py](scripts/check-config.py)。
4. **ABI 基线**：重新构建并检查 `abi-summary.json`、`abi-diff.tsv` 及 `Module.symvers`。若仅有经审查的新增符号，追加到 `reference/extension-exports.tsv` 并更新 [check-abi.py](scripts/check-abi.py) 中的预期数量；不得放宽原有符号检查。

配置或 ABI 检查失败时不会输出部署用 `Image`。不得通过修改既有基线来掩盖兼容性变化。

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
