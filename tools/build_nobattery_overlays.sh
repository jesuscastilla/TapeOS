#!/bin/sh
# Build (or, with --check, verify) the three signed static RRO APKs in
# framework/runtime/display/ that hide battery settings & indicators on desktop PCs:
#   - tapeos-nobattery-settings.apk   (target: com.android.settings, priority 999)
#   - tapeos-nobattery-systemui.apk   (target: com.android.systemui, priority 999)
#   - tapeos-nobattery-framework.apk  (target: android,              priority 999)
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
SRC=$ROOT/tools/nobattery-overlays
OUT=${2:-$ROOT/framework/runtime/display}
mkdir -p "$OUT"

cmd=build
[ "${1:-}" = --check ] && cmd=verify

run_rro() {
  python3 -I "$ROOT/tools/build_static_rro.py" "$cmd" \
    --package "$1" --target "$2" --priority 999 --values "$SRC/$3" "$OUT/$4"
}

run_rro es.diplotech.tapeos.overlay.nobattery.settings  com.android.settings settings.xml  tapeos-nobattery-settings.apk
run_rro es.diplotech.tapeos.overlay.nobattery.systemui  com.android.systemui systemui.xml  tapeos-nobattery-systemui.apk
run_rro es.diplotech.tapeos.overlay.nobattery.framework android              framework.xml tapeos-nobattery-framework.apk
