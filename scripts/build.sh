#!/usr/bin/env bash
set -Eeuo pipefail
root="$GITHUB_WORKSPACE"
out="$root/out"
art="$root/artifacts"
mkdir -p "$out" "$art"
exec > >(tee -a "$art/build.log") 2>&1
cd "$root/kernel"
case "$VARIANT" in
  stock) ;;
  droidspaces)
    # Abort on conflicts; never attempt a fuzzy/manual patch application.
    git apply --check "$root/patches/sysvipc-kabi.patch"
    git apply "$root/patches/sysvipc-kabi.patch"
    git diff --stat
    git diff > "$art/applied.patch"
    ;;
  *) exit 1 ;;
esac
cp "$root/fuxi-stock.config" "$out/.config"
# Force the same UTS kernel release for both variants; don't add -dirty.
scripts/config --file "$out/.config" --disable LOCALVERSION_AUTO
scripts/config --file "$out/.config" --set-str LOCALVERSION "-g${KERNEL_SHA:0:12}"
required=(SYSVIPC POSIX_MQUEUE IPC_NS PID_NS DEVTMPFS NETFILTER_XT_MATCH_ADDRTYPE)
if [[ "$VARIANT" == droidspaces ]]; then
  for sym in "${required[@]}"; do
    scripts/config --file "$out/.config" --enable "$sym"
  done
fi
# Keep compile options explicit and identical across the two runs.
makeargs=(O="$out" ARCH=arm64 LLVM=1 LLVM_IAS=1
          CROSS_COMPILE=aarch64-linux-gnu-
          CROSS_COMPILE_COMPAT=arm-linux-gnueabi-
          LOCALVERSION=)
make "${makeargs[@]}" olddefconfig
cp "$out/.config" "$art/kernel.config"
scripts/diffconfig "$root/fuxi-stock.config" "$out/.config" | tee "$art/config-diff.txt"
for sym in MODVERSIONS LTO_CLANG_FULL CFI_CLANG MODULES MODULE_SIG MODULE_SIG_PROTECT; do
  grep -Fxq "CONFIG_$sym=y" "$out/.config" || { echo "Critical config changed: $sym"; exit 1; }
done
for sym in CGROUP_PIDS CFS_BANDWIDTH; do
  grep -Fxq "# CONFIG_$sym is not set" "$out/.config" || { echo "Unexpected ABI-changing option: $sym"; exit 1; }
done
grep -q 'CONFIG_CC_VERSION_TEXT=.*14054515' "$out/.config"
if [[ "$VARIANT" == droidspaces ]]; then
  for sym in "${required[@]}"; do
    grep -Fxq "CONFIG_$sym=y" "$out/.config" || { echo "Droidspaces option did not enable: $sym"; exit 1; }
  done
else
  grep -Fxq '# CONFIG_PID_NS is not set' "$out/.config"
  grep -Fxq '# CONFIG_SYSVIPC is not set' "$out/.config"
fi
make "${makeargs[@]}" -s kernelrelease | tee "$art/kernel-release.txt"
test "$(tail -n 1 "$art/kernel-release.txt")" = "$EXPECTED_RELEASE"
# Full in-tree module build generates Module.symvers. External vendor
# modules are not rebuilt or uploaded. No signing private key is uploaded.
jobs="$(nproc)"

(
    while true; do
        echo "===== RESOURCE MONITOR $(date -u) ====="
        free -h
        df -h "$out"
        cat /proc/pressure/memory
        ps -eo pid,comm,rss,%mem,%cpu --sort=-rss | head -n 8 || true
        sleep 30
    done
) &
monitor_pid=$!
trap 'kill "$monitor_pid" 2>/dev/null || true' EXIT

make "${makeargs[@]}" -j"$jobs" Image modules
test -s "$out/arch/arm64/boot/Image"
test -s "$out/Module.symvers"
cp "$out/arch/arm64/boot/Image" "$art/Image"
cp "$out/Module.symvers" "$art/Module.symvers"
cp "$out/System.map" "$art/System.map"
if [[ -f "$out/certs/signing_key.x509" ]]; then
  # Only the public certificate, useful for diagnosing signature protection.
  cp "$out/certs/signing_key.x509" "$art/build-signing-public.x509"
fi
(cd "$art" && sha256sum Image Module.symvers kernel.config > SHA256SUMS)
df -h
