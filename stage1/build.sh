#!/usr/bin/env bash
set -euo pipefail
ROOT=$(cd -- "$(dirname -- "$0")" && pwd)
cd "$ROOT"
SRC="$ROOT/work/kernel"
OUT="$ROOT/work/out"
TC="$ROOT/work/clang-r563880c"
ART="$ROOT/artifacts"
REPO=https://github.com/LineageOS/android_kernel_xiaomi_sm8550.git
COMMIT=093e3da978e7b954d041a261d40975957c7fe6f1
CLANG_ARCHIVE=https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86/+archive/531a564ba5426707dee226eccb19f104a7af5a5f/clang-r563880c.tar.gz
mkdir -p "$SRC" "$OUT" "$TC" "$ART"
exec > >(tee -a "$ART/build.log") 2>&1
printf 'Build start: '; date -Is
uname -m; nproc; free -h; df -h "$ROOT"
if [[ ! -d "$SRC/.git" ]]; then
  git -C "$SRC" init
  git -C "$SRC" fetch --depth=1 "$REPO" "$COMMIT"
  git -C "$SRC" checkout --detach FETCH_HEAD
fi
[[ "$(git -C "$SRC" rev-parse HEAD)" == "$COMMIT" ]]
[[ -z "$(git -C "$SRC" status --porcelain)" ]]
if [[ ! -x "$TC/bin/clang" ]]; then
  curl --fail --location --retry 3 --retry-delay 2 "$CLANG_ARCHIVE" -o "$ROOT/work/clang.tar.gz"
  tar -xzf "$ROOT/work/clang.tar.gz" -C "$TC"
  rm "$ROOT/work/clang.tar.gz"
fi
export PATH="$TC/bin:$PATH"
export KBUILD_BUILD_USER=cloud KBUILD_BUILD_HOST=fuxi-build
clang --version; ld.lld --version; pahole --version
expected=$(sed -n 's/^CONFIG_CC_VERSION_TEXT="\(.*\)"$/\1/p' "$ROOT/kernel.config")
actual=$(clang --version | sed -n '1p')
[[ "$actual" == "$expected" ]] || { echo 'Compiler metadata mismatch'; exit 1; }
cp "$ROOT/kernel.config" "$OUT/.config"
args=(-C "$SRC" O="$OUT" ARCH=arm64 LLVM=1 LLVM_IAS=1 LOCALVERSION=)
make "${args[@]}" olddefconfig
"$SRC/scripts/diffconfig" "$ROOT/kernel.config" "$OUT/.config" | tee "$ART/config.diff"
cp "$OUT/.config" "$ART/config-built"
cp "$ROOT/kernel.config" "$ART/config-original"
unexpected=$(grep -vE '^ PAHOLE_VERSION [0-9]+ -> [0-9]+$|^$' "$ART/config.diff" || true)
if [[ -n "$unexpected" ]]; then
  printf 'Unexpected configuration change; refusing to build until reviewed.\n%s\n' "$unexpected"; exit 1
fi
release=$(make -s "${args[@]}" kernelrelease)
[[ "$release" == '5.15.211-g093e3da978e7' ]] || { echo "Unexpected release: $release"; exit 1; }
(
  while true; do
    echo "===== RESOURCE MONITOR $(date -u) ====="
    free -h
    df -h "$OUT"
    ps -eo pid,comm,rss,%mem,%cpu --sort=-rss | head -n 8 || true
    sleep 30
  done
) &
monitor_pid=$!
trap 'kill "$monitor_pid" 2>/dev/null || true' EXIT
make "${args[@]}" -j"${JOBS:-$(nproc)}" Image modules
kill "$monitor_pid" 2>/dev/null || true
trap - EXIT
file "$OUT/arch/arm64/boot/Image" "$OUT/vmlinux"
cp "$OUT/arch/arm64/boot/Image" "$ART/Image"
cp "$OUT/Module.symvers" "$OUT/modules.order" "$OUT/System.map" "$ART/"
( cd "$OUT"; find . -type f -name '*.ko' -print0 | tar --null -T - -czf "$ART/in-tree-modules.tar.gz" )
( cd "$ART"; sha256sum Image Module.symvers in-tree-modules.tar.gz > SHA256SUMS )
printf '%s\n' "$COMMIT" > "$ART/source-commit.txt"
printf '%s\n' "$release" > "$ART/kernel-release.txt"
printf 'Build finished: '; date -Is
