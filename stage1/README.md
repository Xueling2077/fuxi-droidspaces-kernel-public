# Fuxi kernel baseline CI

Build the unmodified LineageOS Xiaomi 13 (fuxi) kernel using the original device configuration and matching Google Android Clang toolchain.

- Source: LineageOS/android_kernel_xiaomi_sm8550
- Commit: 093e3da978e7b954d041a261d40975957c7fe6f1
- Target release: 5.15.211-g093e3da978e7
- Clang: Android r563880c (build 14054515)
- Architecture: arm64

The `stage1-baseline` branch triggers **Fuxi / Stage 1 current-ROM baseline** on pushes that change these files. Its input config is the currently exported device configuration, not the earlier Droidspaces pre-patch comparison config. The workflow preserves Full LTO, CFI, BTF and module versioning, and stops if unexpected configuration differences appear. The success artifact contains the raw Image, in-tree modules and ABI/build metadata. This is a baseline validation build, not a flashable boot image; external vendor modules and device boot compatibility still require verification.
