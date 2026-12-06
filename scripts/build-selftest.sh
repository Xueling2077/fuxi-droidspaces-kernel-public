#!/usr/bin/env bash
set -euo pipefail
ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
SRC="$ROOT/work/kernel"
OUT="$ROOT/work/out"
ART="$ROOT/artifacts"
# Kernel config and ABI must already have passed before installing libc.
test -s "$ART/Image"
python3 -c 'import json,sys; assert json.load(open(sys.argv[1]))["gate_passed"]' "$ART/abi-summary.json"
( cd "$ART"; sha256sum -c SHA256SUMS )
# Build the upstream kernel selftest for execution on an ARM64 device.
# Use the exact new UAPI header and the 5.15 selftest harness.
mkdir -p "$OUT/ntsync-testsrc/drivers/ntsync" "$OUT/ntsync-testinclude/linux"
cp "$ROOT/tests/ntsync.c" "$OUT/ntsync-testsrc/drivers/ntsync/"
cp "$SRC/tools/testing/selftests/kselftest.h" "$SRC/tools/testing/selftests/kselftest_harness.h" "$OUT/ntsync-testsrc/"
cp "$SRC/include/uapi/linux/ntsync.h" "$OUT/ntsync-testinclude/linux/"
aarch64-linux-gnu-gcc -O2 -static -pthread -I "$OUT/ntsync-testinclude" "$OUT/ntsync-testsrc/drivers/ntsync/ntsync.c" -o "$ART/ntsync-selftest-arm64"
file "$ART/ntsync-selftest-arm64"
( cd "$ART"; sha256sum ntsync-selftest-arm64 >> SHA256SUMS )
