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

The cumulative build enables 147 additional settings (including dependencies) and uses four source patches for SYSVIPC and nftables KABI layout adaptations and the NTSync backport. Both versions have the same 283 config differences. The 23.2 and 24.0 reference builds retain all 17,412 and 17,478 stock exports respectively, adding 782 and 783 exports without changing existing CRCs or export metadata.

CUBIC remains the default congestion control; the original scheduling and thermal policies are retained. KVM is not unlocked. Kernel support alone does not guarantee userspace functionality.

[Full expansion configuration](configs/expansion.config) · [Source patches](patches/) · [23.2 config delta](reference/expansion-config-delta.tsv) · [24.0 config delta](targets/lineage-24.0/reference/expansion-config-delta.tsv)

## Project structure

| Path | Purpose |
| --- | --- |
| [`configs/`](configs/) | Kernel release metadata and expansion settings |
| [`patches/`](patches/) | Ordered source patches |
| [`reference/`](reference/) | LOS 23.2 config deltas, hashes, ABI baseline and provenance |
| [`targets/lineage-24.0/`](targets/lineage-24.0/) | Independent LOS 24.0 version lock, metadata and references |
| [`scripts/`](scripts/) | Build, configuration and ABI checks |
| [`tests/`](tests/) | Layout checks and NTSync selftest |
| [`source-lock.env`](source-lock.env) / [`build-profile`](build-profile) | Version lock and build profile |
| [`.github/workflows/`](.github/workflows/) | Actions workflows by LOS version |

## Adding extensions

Review each supported LOS version independently. The reference directories are `reference/` for 23.2 and `targets/lineage-24.0/reference/` for 24.0.

1. **Configuration**: add the required Kconfig options and dependencies to [configs/expansion.config](configs/expansion.config).
2. **Patches**: for source modifications or backports, add numbered patches to [patches/](patches/) and adjust the patch-count check and new-file diff tracking in [configure.sh](scripts/configure.sh).
3. **Config baseline**: run a build and review `config.diff`, `config-los` and `config-built` in the diagnostic artifact. Only after review, update `expansion-config-delta.tsv` and `expansion-config-sha256.txt`. See [check-config.py](scripts/check-config.py) for config hashing.
4. **ABI baseline**: rebuild and review `abi-summary.json`, `abi-diff.tsv` and `Module.symvers`. If there are only reviewed new exports, append them to `extension-exports.tsv` and update the target's expected counts (23.2: [check-abi.py](scripts/check-abi.py); 24.0: [export-counts.json](targets/lineage-24.0/reference/export-counts.json)). Do not relax the checks for existing exports.

A failed config or ABI check prevents staging a deployment `Image`. Do not change existing baseline entries to hide compatibility changes.

## Build

Include the `expansion` branch when forking, select the matching workflow in Actions, then **Run workflow → expansion**.

| LOS | Workflow | Artifact |
| --- | --- | --- |
| 23.2 | [Fuxi kernel build](.github/workflows/build.yml) | `fuxi-expansion-5.15.211` |
| 24.0 | [Fuxi LOS 24.0 build](.github/workflows/build-los24.yml) | `fuxi-expansion-5.15.223` |

The workflows invoke the [build script](scripts/build.sh):

```text
Fetch pinned source and toolchain
→ Generate stock configuration
→ Apply patches and merge expansion configuration
→ Check configuration
→ Build Image and modules
→ Check ABI
→ Build NTSync selftest and upload artifacts
```

Artifacts are retained for seven days. If a build fails, review the `*-diagnostics` artifact.

[23.2 provenance](reference/provenance.txt) · [23.2 successful build](https://github.com/Xueling2077/fuxi-droidspaces-kernel-public/actions/runs/47654573218) · [24.0 provenance](targets/lineage-24.0/provenance.txt) · [24.0 reference build](https://github.com/Xueling2077/fuxi-droidspaces-kernel-public/actions/runs/47757370586)

Both the 23.2 and 24.0 cumulative expansions have been confirmed to boot on a Xiaomi 13. The device report for the [24.0 successful build](https://github.com/Xueling2077/fuxi-droidspaces-kernel-public/actions/runs/47795399515) on `24.0-20261110-microG-fuxi` confirms KernelSU root access, the `/dev/ntsync` device node and BBR availability; other extensions have not yet been individually tested.
