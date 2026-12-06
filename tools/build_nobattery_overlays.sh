#!/bin/sh
# Build (or, with --check, verify) the signed static RRO APKs in
# framework/base/runtime/display/ for desktop hardware polish & TapeOS visual theme:
#   - tapeos-nobattery-settings.apk     (target: com.android.settings,                   prio 999)
#   - tapeos-nobattery-systemui.apk     (target: com.android.systemui,                   prio 999)
#   - tapeos-nobattery-framework.apk    (target: android,                                prio 999)
#   - tapeos-nobattery-diagnostics.apk  (target: com.google.android.factory.diagnostics, prio 999)
#   - tapeos-nobrightness-systemui.apk  (target: com.android.systemui,                   prio 999)
#   - tapeos-theme-framework.apk        (target: android,                                prio 9999)
#   - tapeos-theme-systemui.apk         (target: com.android.systemui,                   prio 9999)
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
SRC=$ROOT/tools/nobattery-overlays
OUT=${2:-$ROOT/framework/base/runtime/display}
mkdir -p "$OUT"

cmd=build
[ "${1:-}" = --check ] && cmd=verify

run_rro() {
  prio="$5"
  python3 -I "$ROOT/tools/build_static_rro.py" "$cmd" \
    --package "$1" --target "$2" --priority "$prio" --values "$SRC/$3" "$OUT/$4"
}

run_rro es.diplotech.tapeos.overlay.nobattery.settings     com.android.settings                   settings.xml              tapeos-nobattery-settings.apk     999
run_rro es.diplotech.tapeos.overlay.nobattery.systemui     com.android.systemui                   systemui.xml              tapeos-nobattery-systemui.apk     999
run_rro es.diplotech.tapeos.overlay.nobattery.framework    android                                framework.xml             tapeos-nobattery-framework.apk    999
run_rro es.diplotech.tapeos.overlay.nobattery.diagnostics  com.google.android.factory.diagnostics diagnostics.xml           tapeos-nobattery-diagnostics.apk  999
run_rro es.diplotech.tapeos.overlay.nobrightness.systemui  com.android.systemui                   nobrightness_systemui.xml tapeos-nobrightness-systemui.apk  999
run_rro es.diplotech.tapeos.overlay.theme.framework        android                                theme_framework.xml       tapeos-theme-framework.apk        9999
run_rro es.diplotech.tapeos.overlay.theme.systemui         com.android.systemui                   theme_systemui.xml        tapeos-theme-systemui.apk         9999

