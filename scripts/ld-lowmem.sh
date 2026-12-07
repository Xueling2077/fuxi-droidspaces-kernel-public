#!/usr/bin/env bash
# The Full LTO vmlinux.o link is the highest-memory operation.
set -euo pipefail
ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
case "${LOS_TARGET:-23.2}" in
  23.2) source "$ROOT/source-lock.env" ;;
  24.0) source "$ROOT/targets/lineage-24.0/source-lock.env" ;;
  *) echo "Unknown LOS target: $LOS_TARGET" >&2; exit 1 ;;
esac
LD="$ROOT/work/$CLANG_NAME/bin/ld.lld"
[[ -x "$LD" ]] || { echo "Pinned linker not found: $LD" >&2; exit 1; }
if [[ " $* " == *" -o vmlinux.o "* ]]; then
  echo "[lowmem] Full LTO link: --threads=1, jemalloc; LTO level unchanged." >&2
  export LD_PRELOAD=libjemalloc.so.2
  export MALLOC_CONF='narenas:1,background_thread:false,dirty_decay_ms:0,muzzy_decay_ms:0'
  exec "$LD" --threads=1 "$@"
fi
exec "$LD" "$@"
