#!/usr/bin/env bash
set -euo pipefail
ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
SRC="$ROOT/work/kernel"
OUT="$ROOT/work/out"
ART="$ROOT/artifacts"
# Select an independently pinned LOS target. The existing 23.2 path is unchanged.
case "${LOS_TARGET:-23.2}" in
  23.2)
    TARGET_DIR="$ROOT"
    profile=$(cat "$ROOT/build-profile")
    ;;
  24.0)
    TARGET_DIR="$ROOT/targets/lineage-24.0"
    profile="${KERNEL_PROFILE:-$(cat "$ROOT/build-profile")}"
    # The stock comparison can also run on the expansion branch.
    [[ "$profile" == stock || "$(cat "$ROOT/build-profile")" == expansion ]]
    ;;
  *) echo "Unknown LOS target: $LOS_TARGET" >&2; exit 1 ;;
esac
source "$TARGET_DIR/source-lock.env"
[[ "$profile" == stock || "$profile" == expansion ]]
TC="$ROOT/work/$CLANG_NAME"
CLANG_ARCHIVE="$CLANG_REPO/+archive/$CLANG_COMMIT/$CLANG_NAME.tar.gz"
mkdir -p "$SRC" "$OUT" "$TC" "$ART"
rm -f "$ART/Image" "$ART/STATUS.txt" "$ART/SHA256SUMS"
exec > >(tee "$ART/build.log") 2>&1
printf 'Build start: '; date -Is
uname -m; nproc; free -h; df -h "$ROOT"
if [[ ! -d "$SRC/.git" ]]; then
  git -C "$SRC" init
  git -C "$SRC" fetch --depth=1 "$KERNEL_REPO" "$KERNEL_COMMIT"
  git -C "$SRC" checkout --detach FETCH_HEAD
fi
[[ "$(git -C "$SRC" rev-parse HEAD)" == "$KERNEL_COMMIT" ]]
[[ -z "$(git -C "$SRC" status --porcelain)" ]]
# A successful HTTP response may still contain a truncated gzip archive.
# Each attempt downloads to a fresh file and extracts to an isolated directory.
toolchain_ok() {
  local dir="$1" version lld_version
  [[ -x "$dir/bin/clang" && -x "$dir/bin/ld.lld" ]] || return 1
  version=$("$dir/bin/clang" --version) || return 1
  lld_version=$("$dir/bin/ld.lld" --version) || return 1
  [[ "$version" == *"${CLANG_NAME#clang-}"* && "$version" == *"$CLANG_BUILD_ID"* && "$version" == *"$CLANG_VERSION"* && "$lld_version" == *"$CLANG_VERSION"* ]]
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
bash "$ROOT/scripts/configure.sh" "$SRC" "$OUT" "$ART"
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
if [[ "${LOS_TARGET:-23.2}" == 24.0 ]]; then
  # Bootstrap new references, never reuse old LOS CRCs or publish a deployable image.
  python3 "$ROOT/scripts/check-los24.py" candidate "$ART"
  sha256sum "$OUT/arch/arm64/boot/Image" | awk '{print $1}' > "$ART/candidate-image-sha256.txt"
  printf '%s\n' 'LOS 24.0 REFERENCE CANDIDATE ONLY — NOT FOR FLASHING' > "$ART/STATUS.txt"
  printf 'Reference build finished: '; date -Is
  exit 0
fi
python3 "$ROOT/scripts/check-abi.py" "$ROOT" "$ART/Module.symvers" "$SRC" "$ART"
# No Image is staged or uploaded on ABI gate failure.
file "$OUT/arch/arm64/boot/Image" "$OUT/vmlinux"
cp "$OUT/arch/arm64/boot/Image" "$ART/Image"
printf '%s: STATIC CONFIG AND ABI CHECKS PASSED; THIS BUILD HAS NOT BEEN VERIFIED ON DEVICE.\n' "$profile" > "$ART/STATUS.txt"
( cd "$OUT"; find . -type f -name '*.ko' -print0 | tar --null -T - -czf "$ART/in-tree-modules.tar.gz" )
( cd "$ART"; sha256sum Image Module.symvers in-tree-modules.tar.gz config-built applied.patch > SHA256SUMS )
printf 'Build finished: '; date -Is

