# fuxi cumulative expansion (route B)
Independent branch from successful Stage 2C (run 47640491306, commit f02c2968d482c990ef8a23a65a82b9adfb06315e; ZIP sha256 8642f8bbfaf6f834a2321f92e260c7ca35381dd3e6d88d6abd9a25339b0d61a7). Runtime validation of Stage 2C has not been supplied.
Pinned LOS source 093e3da978e7b954d041a261d40975957c7fe6f1, Clang r563880c, previous four KABI/NTSync patches, original kernel release, original WALT/thermal policy, CFI, full LTO, MODVERSIONS, signature protection and KSU LKM arrangement remain unchanged. Use the original stock vendor modules, not the uploaded in-tree modules archive as a replacement.

## Included (all built-in; no new code backports)
- SMB2.1/3 (CIFS client, xattrs, DFS/Kerberos helpers available; insecure SMB1/2.0 disabled)
- NFS 3/4/4.1/4.2 TCP only, ACL and pNFS; NFS2, network root/swap and insecure RPC Kerberos enctypes disabled.
- 9P client/ACL/security and virtio transport; USB/IP host and VHCI, no virtual gadget controller.
- Btrfs and modern XFS with ACL/quota support (external/experimental test volumes only; no Android partition conversion). RAID6 init benchmark disabled.
- VHOST_NET and generic VirtIO PCI/MMIO, block, network, console, SCSI, vsock; these do not unlock EL2 or make /dev/kvm available.
- DAMON virtual-address monitoring and debugfs; no forced reclaim policy. MGLRU remains available but default disabled.
- 10-second runner-wide CPU/PSI/swap/page-fault and disk statistics in CSV. Not measured RAM bandwidth; disk counters may include other runner processes and disk topology may include virtual devices.

## Deferred
- CHECKPOINT_RESTORE changes ABI-described ipc_ids (272 -> 280 bytes) and ipc_namespace (992 -> 1016 bytes); it was removed after local layout testing.
- CFS_BANDWIDTH changes internal WALT-related scheduler layouts; CGROUP_PIDS changes cgroup subsystem indices and arrays; FANOTIFY changes user namespace ucount indices and arrays; BRIDGE_NETFILTER changes skb extension IDs. No CRC-ignoring workarounds.
- KVM already built in; no pKVM/EL2/Gunyah changes. Need device evidence before hardware virtualization changes.
- BFQ, PSI, LZ4/ZSTD, WireGuard already present. No ZRAM/vendor module changes, CPU/GPU/thermal tuning, speculative Futex2/BBRv3/new eBPF backports, or forced default changes. Keep CUBIC.
- No SMB/NFS kernel servers, insecure legacy dialects, forced SELinux policy, or broad access permissions.
- Use trusted networks only for USB/IP. Native client filesystems need userspace mount tools and permissions. No service is automatically launched by this profile.

## Gates and tests
- All previous config gates retained; expansion checked against exact successful Stage 2C config (only pahole version excluded). Expected 92 config differences, 59 newly enabled settings (including dependencies); no previous y/m setting changed. Review every delta.
- Local pinned-Clang preflight compiled 370 object targets in the initial candidate and rebuilt IPC/seccomp after deferring CHECKPOINT_RESTORE. The final candidate has all 23 checked critical struct sizes, alignments and member offsets identical to Stage 2C; see reference/layout-preflight.tsv and tests/layout-probe.c. This is a sampled local layout check, not a complete ABI comparison.
- Check all 17,564 prior exported symbols' CRC, provider, export type and namespace (Stage 2C introduced no new exports). Reject Image on any incompatible change. A passing gate is not runtime certification.
- NTSync ARM64 static selftest built after kernel ABI gate; cross libc installed only after all Kconfig/build work (previous failure when installed earlier).
- Firmware/vendor module/boot regression testing and feature testing required before treating as daily-use stable.
