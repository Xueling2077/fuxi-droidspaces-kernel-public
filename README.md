# Xiaomi 13 / fuxi — LineageOS 23.2 Droidspaces kernel experiment

This repository builds the exact kernel revision from the device, with the
device's exported /proc/config.gz and the exact Android Clang r563880c.

Manual workflow: Fuxi kernel / Droidspaces ABI check. Select compare to run
both variants and compare in-tree exported symbols, or baseline for stock only.
No automatic flashing, no boot image production, no signing keys uploaded.
The stock and modified runs retain the original Linux release suffix, Full LTO,
CFI, module versioning and module signature protection. The first patched build
enables only the six core Droidspaces options; optional user namespaces,
unrelated modifications, CFS_BANDWIDTH and CGROUP_PIDS are not enabled.

The sources and the downloaded Droidspaces patch are pinned in source-lock.txt.
A green comparison does not establish compatibility with existing signed GKI
modules or the installed out-of-tree vendor modules. Verify those before
repacking the device's original boot image. A failed compile or ABI comparison
must be investigated; do not flash these artifacts automatically.

GitHub Actions uses standard hosted Linux runners. Private repositories consume
your account's included Actions minutes and artifact storage. Full LTO may need
more RAM, disk space or build time than the standard runner allows.
