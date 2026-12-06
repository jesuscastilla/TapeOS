#!/bin/sh
# Compile static x86_64 musl helper daemons into framework/base/runtime/:
#   - tapeos_splash      (/dev/fb0 bootsplash + KMS transition watcher)
#   - tapeos_ddcci       (VESA DDC/CI monitor brightness probe & daemon)
#   - tapeos_patch_diag  (in-place DEX patcher for DiagnosticsPrebuilt & SystemUITitan)
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
OUT=${1:-$ROOT/framework/base/runtime}
CC=${CC:-musl-gcc}
INC="-idirafter /usr/include -idirafter /usr/include/x86_64-linux-gnu"

mkdir -p "$OUT"
"$CC" -static -O2 -s -Wall -Wextra $INC "$ROOT/tools/splash/tapeos_splash.c"         -o "$OUT/tapeos_splash"
"$CC" -static -O2 -s -Wall -Wextra $INC "$ROOT/tools/ddcci/tapeos_ddcci.c"           -o "$OUT/tapeos_ddcci"
"$CC" -static -O2 -s -Wall -Wextra $INC "$ROOT/tools/patch-diag/tapeos_patch_diag.c" -o "$OUT/tapeos_patch_diag"
chmod 0755 "$OUT/tapeos_splash" "$OUT/tapeos_ddcci" "$OUT/tapeos_patch_diag"
ls -lh "$OUT/tapeos_splash" "$OUT/tapeos_ddcci" "$OUT/tapeos_patch_diag"
