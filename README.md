# fuxi Stage 2C — upstream NTSync (route B)
Independent cumulative branch based on successful Stage 2B build (run 47628515668, commit de3de9844c153b0ae0ceb72edddb42a3c38f109c). User indicated success; detailed runtime test results were not supplied.
Preserves original LOS source 093e3da978e7b954d041a261d40975957c7fe6f1, Clang r563880c, existing KSU LKM, prior feature/config sets, KABI patches, module verification, CFI and Full LTO.
Adds CONFIG_NTSYNC=y only. Upstream Linux v6.18 driver and UAPI, pinned by Git blob:
- https://github.com/torvalds/linux/blob/v6.18/drivers/misc/ntsync.c (999026a1ae0485763da7dbe8f263f83ca2fd01e5)
- https://github.com/torvalds/linux/blob/v6.18/include/uapi/linux/ntsync.h (6d06793512b150a80018618b698537a0e3793e54)
- https://github.com/WildKernels/kernel_patches/blob/main/common/ntsync/ntsync_compat_android13-5.15.patch (13096fef6388ce2e346601f21482f16b30a6561a), only Kconfig/Makefile changes.
The WildKernels base driver includes an extra delayed permission/SELinux relabel worker; NOT imported. Uses upstream misc device registration, no security.selinux rewrite and no forced permission/SELinux changes. Android permissions may restrict device access; use appropriate narrowly scoped userspace policy if needed. No FUTEX2 or global scheduler changes.
Build gates compare the exact expected config delta and all 17,564 prior exported symbol CRC/provider/type/namespace values. Stage 2B archive SHA256 c4ad14488ec9454d0dcab2ff165c05dc874796ca155b840f60af4ad44ad5ed6e.
Includes a statically compiled ARM64 selftest from upstream Linux v6.18 (tools/testing/selftests/drivers/ntsync/ntsync.c, 3aad311574c44eaab5ee832df267fc3fe485bbc6); tests not executed by CI. Run on target after boot and after confirming /dev/ntsync access. Actual Wine/Winlator support requires compatible userspace; no performance claim.

## Retry after configuration gate failure
Run 47639039138 correctly stopped before compilation: installing libc6-dev-arm64-cross before Kconfig enabled CC_CAN_LINK, CC_CAN_LINK_STATIC and UAPI_HEADER_TEST. Move cross-libc installation and selftest compilation to a separate step after the kernel ABI gate; all original config and ABI checks remain unchanged.
