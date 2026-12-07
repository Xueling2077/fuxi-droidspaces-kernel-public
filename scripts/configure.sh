#!/usr/bin/env bash
set -euo pipefail
ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
SRC=$(realpath "$1")
OUT=$(realpath -m "$2")
ART=$(realpath -m "$3")
mkdir -p "$OUT" "$ART"
profile=$(cat "$ROOT/build-profile")
[[ "$profile" == stock || "$profile" == expansion ]]
# shellcheck source=../source-lock.env
source "$ROOT/source-lock.env"
[[ "$(git -C "$SRC" rev-parse HEAD)" == "$KERNEL_COMMIT" ]]
[[ -z "$(git -C "$SRC" status --porcelain)" ]]
args=(-C "$SRC" O="$OUT" ARCH=arm64 LLVM=1 LLVM_IAS=1 LOCALVERSION= LD="$ROOT/scripts/ld-lowmem.sh")
base=(arch/arm64/configs/gki_defconfig arch/arm64/configs/vendor/kalama_GKI.config arch/arm64/configs/vendor/fuxi_GKI.config "$ROOT/configs/metadata.config")
( cd "$SRC"; scripts/kconfig/merge_config.sh -m -O "$OUT" "${base[@]}" )
make "${args[@]}" olddefconfig
cp "$OUT/.config" "$ART/config-los"
if [[ "$profile" == expansion ]]; then
  patches=("$ROOT"/patches/*.patch)
  [[ "${#patches[@]}" == 4 ]]
  git -C "$SRC" apply --check "${patches[@]}"
  git -C "$SRC" apply "${patches[@]}"
  git -C "$SRC" add -N drivers/misc/ntsync.c include/uapi/linux/ntsync.h
  ( cd "$SRC"; scripts/kconfig/merge_config.sh -m -O "$OUT" "$ART/config-los" "$ROOT/configs/expansion.config" )
  make "${args[@]}" olddefconfig
fi
git -C "$SRC" diff > "$ART/applied.patch"
if [[ "$profile" == stock ]]; then
  [[ ! -s "$ART/applied.patch" && -z "$(git -C "$SRC" status --porcelain)" ]]
fi
cp "$OUT/.config" "$ART/config-built"
"$SRC/scripts/diffconfig" "$ART/config-los" "$ART/config-built" | tee "$ART/config.diff"
python3 "$ROOT/scripts/check-config.py" "$ROOT" "$ART/config-los" "$ART/config-built"
release=$(make -s "${args[@]}" kernelrelease)
[[ "$release" == "$KERNEL_RELEASE" ]] || { echo "Unexpected release: $release"; exit 1; }
printf '%s\n' "$KERNEL_COMMIT" > "$ART/source-commit.txt"
printf '%s\n' "$release" > "$ART/kernel-release.txt"
