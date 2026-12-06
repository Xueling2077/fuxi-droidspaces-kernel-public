#!/usr/bin/env bash
set -euo pipefail
ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
SRC="$ROOT/work/kernel"
OUT="$ROOT/work/out"
TC="$ROOT/work/clang-r563880c"
ART="$ROOT/artifacts"
REPO=https://github.com/LineageOS/android_kernel_xiaomi_sm8550.git
COMMIT=093e3da978e7b954d041a261d40975957c7fe6f1
CLANG_ARCHIVE=https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86/+archive/531a564ba5426707dee226eccb19f104a7af5a5f/clang-r563880c.tar.gz
mkdir -p "$SRC" "$OUT" "$TC" "$ART"
exec > >(tee "$ART/build.log") 2>&1
printf 'Build start: '; date -Is
uname -m; nproc; free -h; df -h "$ROOT"
if [[ ! -d "$SRC/.git" ]]; then
  git -C "$SRC" init
  git -C "$SRC" fetch --depth=1 "$REPO" "$COMMIT"
  git -C "$SRC" checkout --detach FETCH_HEAD
fi
[[ "$(git -C "$SRC" rev-parse HEAD)" == "$COMMIT" ]]
[[ -z "$(git -C "$SRC" status --porcelain)" ]]
# A successful HTTP response may still contain a truncated gzip archive.
# Each attempt downloads to a fresh file and extracts to an isolated directory.
CLANG_REPO=https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86
CLANG_COMMIT=531a564ba5426707dee226eccb19f104a7af5a5f
CLANG_NAME=clang-r563880c
toolchain_ok() {
  local dir="$1" version lld_version
  [[ -x "$dir/bin/clang" && -x "$dir/bin/ld.lld" ]] || return 1
  version=$("$dir/bin/clang" --version) || return 1
  lld_version=$("$dir/bin/ld.lld" --version) || return 1
  [[ "$version" == *r563880c* && "$version" == *14054515* && "$version" == *21.0.0* && "$lld_version" == *21.0.0* ]]
}
if ! toolchain_ok "$TC"; then
  archive="$ROOT/work/clang.tar.gz"
  for attempt in 1 2; do
    printf 'Downloading pinned Clang archive (attempt %s/2)\n' "$attempt"
    unpack=$(mktemp -d "$ROOT/work/.clang-unpack.XXXXXX")
    rm -f -- "$archive"
    if curl --fail --location --retry 2 --retry-all-errors --retry-delay 3 \
          --connect-timeout 30 --max-time 1200 --speed-limit 32768 --speed-time 60 \
          "$CLANG_ARCHIVE" -o "$archive" \
       && gzip -t "$archive" \
       && tar -xzf "$archive" -C "$unpack" \
       && toolchain_ok "$unpack"; then
      rm -rf -- "$TC"
      mv -- "$unpack" "$TC"
      rm -f -- "$archive"
      break
    fi
    echo "::warning::Clang archive attempt $attempt failed or was incomplete."
    rm -rf -- "$unpack"
    rm -f -- "$archive"
  done
  if ! toolchain_ok "$TC"; then
    echo 'Archive download failed twice; using pinned sparse Git checkout.'
    gitdir=$(mktemp -d "$ROOT/work/.clang-git.XXXXXX")
    git -C "$gitdir" init
    git -C "$gitdir" remote add origin "$CLANG_REPO"
    git -C "$gitdir" sparse-checkout init --cone
    git -C "$gitdir" sparse-checkout set "$CLANG_NAME"
    git -C "$gitdir" -c http.version=HTTP/1.1 fetch --depth=1 --filter=blob:none origin "$CLANG_COMMIT"
    git -C "$gitdir" -c http.version=HTTP/1.1 checkout --detach FETCH_HEAD
    [[ "$(git -C "$gitdir" rev-parse HEAD)" == "$CLANG_COMMIT" ]]
    toolchain_ok "$gitdir/$CLANG_NAME"
    rm -rf -- "$TC"
    mv -- "$gitdir/$CLANG_NAME" "$TC"
    rm -rf -- "$gitdir"
  fi
fi
toolchain_ok "$TC" || { echo 'Pinned Clang toolchain verification failed'; exit 1; }
printf '%s\n' "$CLANG_COMMIT" > "$ART/clang-source-commit.txt"
export PATH="$TC/bin:$PATH"
export KBUILD_BUILD_USER=cloud KBUILD_BUILD_HOST=fuxi-build
clang --version; ld.lld --version; pahole --version
( clang --version; ld.lld --version; pahole --version ) > "$ART/toolchain.txt"
# Linker wrapper only changes worker count/allocator, not kernel config or LTO optimizations.
chmod +x "$ROOT/scripts/ld-lowmem.sh"
args=(-C "$SRC" O="$OUT" ARCH=arm64 LLVM=1 LLVM_IAS=1 LOCALVERSION= LD="$ROOT/scripts/ld-lowmem.sh")
base=(arch/arm64/configs/gki_defconfig arch/arm64/configs/vendor/kalama_GKI.config arch/arm64/configs/vendor/fuxi_GKI.config "$ROOT/configs/metadata.config")
( cd "$SRC"; scripts/kconfig/merge_config.sh -m -O "$OUT" "${base[@]}" )
make "${args[@]}" olddefconfig
cp "$OUT/.config" "$ART/config-los"
# Apply known Droidspaces struct task_struct KABI patch before building features.
git -C "$SRC" apply --check "$ROOT/patches/0001-droidspaces-sysvipc-kabi.patch"
git -C "$SRC" apply "$ROOT/patches/0001-droidspaces-sysvipc-kabi.patch"
git -C "$SRC" diff >"$ART/applied.patch"
( cd "$SRC"; scripts/kconfig/merge_config.sh -m -O "$OUT" "${base[@]}" "$ROOT/configs/containers.config" "$ROOT/configs/networking.config" )
make "${args[@]}" olddefconfig
cp "$OUT/.config" "$ART/config-stage1"
( cd "$SRC"; scripts/kconfig/merge_config.sh -m -O "$OUT" "$ART/config-stage1" "$ROOT/configs/peripherals.config" )
make "${args[@]}" olddefconfig
cp "$OUT/.config" "$ART/config-stage2a"
python3 "$ROOT/scripts/check-stage2-config.py" "$ART/config-stage1" "$ART/config-stage2a"
"$SRC/scripts/diffconfig" "$ART/config-stage1" "$ART/config-stage2a" | tee "$ART/config-stage2a.diff"
# Apply a real KABI-preserving layout fix before enabling nftables.
git -C "$SRC" apply --check "$ROOT/patches/0002-nftables-gencursor-kabi.patch"
git -C "$SRC" apply "$ROOT/patches/0002-nftables-gencursor-kabi.patch"
git -C "$SRC" diff >"$ART/applied.patch"
( cd "$SRC"; scripts/kconfig/merge_config.sh -m -O "$OUT" "$ART/config-stage2a" "$ROOT/configs/nftables.config" )
make "${args[@]}" olddefconfig
cp "$OUT/.config" "$ART/config-stage2b"
"$SRC/scripts/diffconfig" "$ART/config-stage2a" "$ART/config-stage2b" | tee "$ART/config-stage2b.diff"
python3 "$ROOT/scripts/check-stage2b-config.py" "$ART/config-stage2a" "$ART/config-stage2b" "$ROOT/reference/stage2b-config-delta.tsv" "$ROOT/reference/stage2a-config-sha256.txt"
git -C "$SRC" apply --check "$ROOT/patches/0003-ntsync-base.patch" "$ROOT/patches/0004-ntsync-android13-5.15.patch"
git -C "$SRC" apply "$ROOT/patches/0003-ntsync-base.patch" "$ROOT/patches/0004-ntsync-android13-5.15.patch"
# Make sure the newly added files are included in the published patch.
git -C "$SRC" add -N drivers/misc/ntsync.c include/uapi/linux/ntsync.h
git -C "$SRC" diff >"$ART/applied.patch"
( cd "$SRC"; scripts/kconfig/merge_config.sh -m -O "$OUT" "$ART/config-stage2b" "$ROOT/configs/ntsync.config" )
make "${args[@]}" olddefconfig
cp "$OUT/.config" "$ART/config-stage2c"
"$SRC/scripts/diffconfig" "$ART/config-stage2b" "$ART/config-stage2c" | tee "$ART/config-stage2c.diff"
python3 "$ROOT/scripts/check-stage2c-config.py" "$ART/config-stage2b" "$ART/config-stage2c" "$ROOT/reference/stage2c-config-delta.tsv" "$ROOT/reference/stage2b-config-sha256.txt"
# All reviewed native additions in one cumulative build, no new source patches.
( cd "$SRC"; scripts/kconfig/merge_config.sh -m -O "$OUT" "$ART/config-stage2c" "$ROOT/configs/expansion.config" )
make "${args[@]}" olddefconfig
cp "$OUT/.config" "$ART/config-built"
"$SRC/scripts/diffconfig" "$ART/config-stage2c" "$ART/config-built" | tee "$ART/config-expansion.diff"
python3 "$ROOT/scripts/check-expansion-config.py" "$ART/config-stage2c" "$ART/config-built" "$ROOT/reference/expansion-config-delta.tsv" "$ROOT/reference/stage2c-config-sha256.txt"
python3 "$ROOT/scripts/check-config.py" "$OUT/.config" "$ROOT"/configs/*.config
"$SRC/scripts/diffconfig" "$ART/config-los" "$ART/config-built" | tee "$ART/config.diff"
release=$(make -s "${args[@]}" kernelrelease)
[[ "$release" == '5.15.211-g093e3da978e7' ]] || { echo "Unexpected release: $release"; exit 1; }
printf '%s\n' "$COMMIT" > "$ART/source-commit.txt"
printf '%s\n' "$release" > "$ART/kernel-release.txt"
(
  while true; do
    echo "===== RESOURCE MONITOR $(date -u) ====="
    free -h
    cat /proc/pressure/memory /proc/pressure/io || true
    df -h "$OUT"
    ps -eo pid,comm,rss,%mem,%cpu --sort=-rss | head -n 8 || true
    sleep 30
  done
) &
monitor_pid=$!
python3 "$ROOT/scripts/monitor-resources.py" "$ART" >"$ART/resource-monitor.log" 2>&1 &
stats_pid=$!
stop_monitors() {
  kill "$monitor_pid" "$stats_pid" 2>/dev/null || true
  wait "$monitor_pid" 2>/dev/null || true
  wait "$stats_pid" 2>/dev/null || true
}
trap stop_monitors EXIT
make "${args[@]}" -j"${JOBS:-$(nproc)}" Image modules
stop_monitors
trap - EXIT
cp "$OUT/Module.symvers" "$OUT/modules.order" "$OUT/System.map" "$ART/"
python3 "$ROOT/scripts/check-abi.py" "$ROOT/reference/stock-exports.tsv.gz" "$ART/Module.symvers" "$SRC" "$ART" "$ROOT/reference/stage1-extra-exports.tsv" "$ROOT/reference/stage2a-extra-exports.tsv" "$ROOT/reference/stage2b-extra-exports.tsv"
# No Image is staged or uploaded on ABI gate failure.
file "$OUT/arch/arm64/boot/Image" "$OUT/vmlinux"
cp "$OUT/arch/arm64/boot/Image" "$ART/Image"
printf 'CUMULATIVE EXPANSION STATIC ABI CHECK PASSED (STOCK THROUGH STAGE 2C); NOT VERIFIED ON DEVICE.\n' > "$ART/STATUS.txt"
( cd "$OUT"; find . -type f -name '*.ko' -print0 | tar --null -T - -czf "$ART/in-tree-modules.tar.gz" )
( cd "$ART"; sha256sum Image Module.symvers in-tree-modules.tar.gz config-built applied.patch > SHA256SUMS )
printf 'Build finished: '; date -Is

