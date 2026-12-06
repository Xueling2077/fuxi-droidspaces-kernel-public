# fuxi stage 2A — USB host and storage extensions (route B)

Independent branch based on the stage-1 Image from Actions run 47607187771, which booted on the user's fuxi with KernelSU LKM and all requested stage-1 configs active.
Pinned LOS source 093e3da978e7b954d041a261d40975957c7fe6f1, official LOS config fragments, original Clang r563880c and existing Droidspaces SYSVIPC KABI patch.
Adds built-in USB serial (CH341, CP210x, FTDI, PL2303, Option), host RNDIS/CDC-MBIM/QMI-WWAN, NTFS3, ISO9660/Joliet, UDF and SquashFS decompression formats.
No extra source patches; no changes to Android USB gadget, storage mounts, default TCP algorithm, KSU, scheduler, CFS bandwidth, PID controller, nftables or bridge netfilter.
The ABI gate compares all 17,461 canonical exported symbols from the stage-1 build, reconstructed from the previous stock reference (17,412) plus its 49 additions. Missing or changed CRC/provider/export-type/namespace fails the build before the Image is staged. Existing stage-1 config options are also checked for unapproved changes.
The reference is a build-time artifact, not a full ABI/type-layout or runtime certification. Existing vendor modules and KSU LKM must still be tested on-device. Android vold/SELinux and userland may require separate support; mount new filesystems read-only initially. No automatic flashing, boot image production, or signing keys.

## Retry after hosted-runner disconnect
The first build (47613278958) ended when the hosted runner lost communication, before any ABI report could be uploaded. Resource-pressure mitigation: two build jobs, extra swap, memory-isolated build scope and a single-threaded jemalloc Full LTO link. No feature/config/ABI criteria are relaxed.
