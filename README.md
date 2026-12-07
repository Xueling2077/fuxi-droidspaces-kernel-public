# Fuxi Kernel Build — Expansion

**简体中文** | [English](README.en.md)

本分支通过配置片段与源码补丁扩展原版 LineageOS 内核，并保留原有 KMI。基础版本、适用范围及验证方法见 [main](https://github.com/Xueling2077/fuxi-droidspaces-kernel-public/tree/main)。

## 目录结构

```text
.
├── .github/workflows/build.yml  # Actions 工作流
├── configs/
│   ├── metadata.config        # 内核版本标识
│   └── expansion.config       # 扩展 Kconfig 配置
├── patches/                    # 按编号应用的源码补丁
├── reference/                  # 配置差异、ABI 基线及来源
├── scripts/                    # 构建、配置与 ABI 检查
├── tests/                      # 布局检查及 NTSync 自测试
├── build-profile               # expansion
└── source-lock.env             # 源码与工具链版本
```

## 添加扩展

1. 内核已有功能：编辑 [configs/expansion.config](configs/expansion.config)，添加所需的 Kconfig 选项及依赖。
2. 需要源码修改或移植：在 [patches/](patches/) 中添加按序编号的补丁；若补丁数量或新增文件发生变化，同步调整 [scripts/configure.sh](scripts/configure.sh) 中的补丁数量检查及新文件 diff 记录。
3. 启动构建并审查 `config.diff`，确认所有变化及依赖均符合预期。仅在审查后更新 `reference/expansion-config-delta.tsv` 和 `reference/expansion-config-sha256.txt`。
4. 通过 ABI 检查后才能输出 `Image`。若只增加导出符号，审查 `abi-diff.tsv` 与 `Module.symvers`，再更新 `reference/extension-exports.tsv` 和 [scripts/check-abi.py](scripts/check-abi.py) 中的预期数量；不得以更新基线绕过既有符号的 CRC 或导出属性变化。

## 编译

在自己的 Fork 中打开 Actions，选择 **Fuxi kernel build → Run workflow → expansion**。

[工作流](.github/workflows/build.yml) 调用 [构建脚本](scripts/build.sh)，自动执行：

```text
拉取锁定的 LOS 源码与 Clang
→ 生成原版配置
→ 应用源码补丁
→ 合并扩展配置并检查差异
→ 编译 Image 和模块
→ 检查 ABI
→ 编译 NTSync 自测试并上传产物
```

成功后从 Artifacts 下载 `fuxi-expansion-5.15.211`；检查不通过时，查看诊断产物中的配置、ABI 报告和构建日志。原始 `Image` 的封装与兼容性要求见 [main](https://github.com/Xueling2077/fuxi-droidspaces-kernel-public/tree/main)。

[当前扩展基线](reference/provenance.txt)
