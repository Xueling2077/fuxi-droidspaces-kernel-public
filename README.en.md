# Fuxi Kernel Build — Expansion

[简体中文](README.md) | **English**

Extend the stock LOS kernel through Kconfig settings and source patches while preserving the existing KMI. See the [base version, compatibility and verification](https://github.com/Xueling2077/fuxi-droidspaces-kernel-public/blob/main/README.en.md).

## Kernel extensions

[Droidspaces](https://github.com/ravindu644/Droidspaces-OSS) is a container runtime for Android and Linux that runs Linux distributions with systemd or OpenRC on the host kernel without a virtual machine. This branch follows its [kernel configuration guide](https://github.com/ravindu644/Droidspaces-OSS/blob/main/Documentation/Kernel-Configuration.md), enables container-related settings and uses a [SYSVIPC patch](patches/0001-droidspaces-sysvipc-kabi.patch) to reuse reserved KABI fields without shifting existing structure members.

This project provides only the kernel. Droidspaces and root access must be installed separately; use the Requirements screen in Droidspaces to check support on the running kernel.

| Category | Added kernel support relative to stock |
| --- | --- |
| Droidspaces and Linux containers | System V IPC, POSIX message queues, PID/IPC/User namespaces, devtmpfs, tmpfs ACL/xattr |
| Networking | MACVLAN, VXLAN, IPSet, IPv6 NAT, BBR, CAKE, PIE |
| Firewall | nftables (IPv4/IPv6/INET/ARP/Bridge/Netdev), NAT, TPROXY, iptables-nft compatibility |
| USB peripherals | CH341, CP210x, FTDI, PL2303, Option, RNDIS Host, MBIM, QMI WWAN, USB/IP |
| Local filesystems | NTFS3, ISO9660/Joliet, UDF, SquashFS, Btrfs, XFS |
| Network filesystems | CIFS (SMB 2.1/3), NFS 3/4, 9P clients |
| Windows compatibility | NTSync |
| Virtual I/O and observability | VirtIO PCI/MMIO, Block/Net/Console/SCSI/VSOCK, VHOST_NET, DAMON |

The cumulative build enables 147 additional settings (including dependencies) and uses four source patches for SYSVIPC and nftables KABI layout adaptations and the NTSync backport. The historical build retains all 17,412 stock exports and adds 782, with no changes to existing CRCs or export metadata.

CUBIC remains the default congestion control; the original scheduling and thermal policies are retained. KVM is not unlocked. Kernel support alone does not guarantee userspace functionality.

[Full expansion configuration](configs/expansion.config) · [Source patches](patches/) · [Config delta](reference/expansion-config-delta.tsv)

## Project structure

| Path | Purpose |
| --- | --- |
| [`configs/`](configs/) | Kernel release metadata and expansion settings |
| [`patches/`](patches/) | Ordered source patches |
| [`reference/`](reference/) | Config deltas, hashes, ABI baseline and provenance |
| [`scripts/`](scripts/) | Build, configuration and ABI checks |
| [`tests/`](tests/) | Layout checks and NTSync selftest |
| [`source-lock.env`](source-lock.env) / [`build-profile`](build-profile) | Version lock and build profile |
| [`.github/workflows/build.yml`](.github/workflows/build.yml) | Actions build workflow |

## Adding extensions

1. **Configuration**: add the required Kconfig options and dependencies to [configs/expansion.config](configs/expansion.config).
2. **Patches**: for source modifications or backports, add numbered patches to [patches/](patches/) and adjust the patch-count check and new-file diff tracking in [configure.sh](scripts/configure.sh).
3. **Config baseline**: run a build and review `config.diff`, `config-los` and `config-built` in the diagnostic artifact. Only after review, update `reference/expansion-config-delta.tsv` and `reference/expansion-config-sha256.txt`. See [check-config.py](scripts/check-config.py) for config hashing.
4. **ABI baseline**: rebuild and review `abi-summary.json`, `abi-diff.tsv` and `Module.symvers`. If there are only reviewed new exports, append them to `reference/extension-exports.tsv` and update the expected counts in [check-abi.py](scripts/check-abi.py). Do not relax the checks for existing exports.

A failed config or ABI check prevents staging a deployment `Image`. Do not change existing baseline entries to hide compatibility changes.

## LineageOS 24.0 (in progress)

The independent 24.0 target pins [`4c4b5e60e7e9`](https://github.com/LineageOS/android_kernel_xiaomi_sm8550/commit/4c4b5e60e7e95e8fedb4cb44969ee2d20a66bdff) (Linux 5.15.223) and the candidate Android Clang `r584948`. Select **Fuxi LOS 24.0 reference build** in Actions. This branch builds both stock and expansion independently and compares their config and ABI. Only reference reports are uploaded until the new baseline is reviewed; do not flash a 23.2 Image on 24.0 based on its KMI alone. [24.0 source lock](targets/lineage-24.0/source-lock.env) · [Provenance](targets/lineage-24.0/provenance.txt).

## Build

Include the `expansion` branch when forking, then select **Fuxi kernel build → Run workflow → expansion** in Actions.

The [workflow](.github/workflows/build.yml) invokes the [build script](scripts/build.sh):

```text
Fetch pinned source and toolchain
→ Generate stock configuration
→ Apply patches and merge expansion configuration
→ Check configuration
→ Build Image and modules
→ Check ABI
→ Build NTSync selftest and upload artifacts
```

Download `fuxi-expansion-5.15.211` after success (retained for seven days). If the build fails, review the reports and logs in `fuxi-expansion-diagnostics`.

[Expansion baseline provenance](reference/provenance.txt) · [Historical successful build](https://github.com/Xueling2077/fuxi-droidspaces-kernel-public/actions/runs/47654573218)

The historical cumulative expansion build has been confirmed to boot on a Xiaomi 13. Full runtime regression testing and a complete rebuild of the reorganized workflow are still pending.
