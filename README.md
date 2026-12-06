# fuxi stage 1 — compatible build (route B)
Independent experimental branch; does not replace the main branch or any phone partition.
Uses LOS 23.2 Xiaomi SM8550 5.15.211 source commit 093e3da978e7b954d041a261d40975957c7fe6f1 and the same Clang r563880c as the ROM.
Base configs are gki_defconfig, vendor/kalama_GKI.config, vendor/fuxi_GKI.config.
The SYSVIPC patch is the known Droidspaces GKI 6/7/8 KABI patch used by prior build 47543536860.
See https://github.com/ravindu644/Droidspaces-OSS/blob/main/Documentation/Kernel-Configuration.md and https://github.com/WildKernels/GKI_KernelSU_SUSFS for upstream approaches.
Feature profiles: container and network extensions; CUBIC remains default. NFTables, bridge netfilter, CFS_BANDWIDTH, CGROUP_PIDS, scheduler, LTO, CFI, signatures, kernel module protection unchanged.
The compressed reference is canonical per-symbol CRC/provider/export type/namespace data generated from public repo stock rebuild run 47538818771 (17,412 exports). It is not a direct dump from the physical device. Comparisons are intentionally conservative for this first batch. Additions permitted; changes/removals produce diagnostic artifacts but do not stage Image.
This is a static compatibility gate, not a flash or boot certification. No device-side installation or automated flashing.
