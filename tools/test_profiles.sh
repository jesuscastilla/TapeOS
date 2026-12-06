#!/bin/sh
# Unit & integration tests for TapeOS framework/base/runtime/load_profiles.sh,
# all 58+ framework/base/profiles/**/*.sh scripts, and framework/base/profiles/catalog.json.
set -eu

ROOT=$(cd "$(dirname "$0")/.." && pwd)
PDIR="$ROOT/framework/base/profiles"
LOADER="$ROOT/framework/base/runtime/load_profiles.sh"
CAT="$PDIR/catalog.json"

W=$(mktemp -d "${TMPDIR:-/tmp}/tapeos_proftest.XXXXXX")
trap 'rm -rf "$W"' EXIT

fails=0
checks=0
ok()  { checks=$((checks+1)); echo "ok   $*"; }
bad() { checks=$((checks+1)); fails=$((fails+1)); echo "FAIL $*" >&2; }

sh -n "$LOADER" && ok "sh -n load_profiles.sh" || bad "sh -n load_profiles.sh"
sh -n "$ROOT/framework/base/runtime/stage0_init.sh" && ok "sh -n stage0_init.sh" || bad "sh -n stage0_init.sh"
sh -n "$ROOT/framework/base/runtime/hwdetect.sh" && ok "sh -n hwdetect.sh" || bad "sh -n hwdetect.sh"
sh -n "$ROOT/framework/base/runtime/install.sh" && ok "sh -n install.sh" || bad "sh -n install.sh"
sh -n "$ROOT/framework/kernel/build_editions.sh" && ok "sh -n build_editions.sh" || bad "sh -n build_editions.sh"
sh -n "$ROOT/framework/assemble/make_tapeos_image.sh" && ok "sh -n make_tapeos_image.sh" || bad "sh -n make_tapeos_image.sh"
sh -n "$ROOT/tools/detect_hardware.sh" && ok "sh -n detect_hardware.sh" || bad "sh -n detect_hardware.sh"
sh -n "$ROOT/installer/linux/tapeos-installer.sh" && ok "sh -n linux/tapeos-installer.sh" || bad "sh -n linux/tapeos-installer.sh"
sh -n "$ROOT/installer/macos/tapeos-installer.sh" && ok "sh -n macos/tapeos-installer.sh" || bad "sh -n macos/tapeos-installer.sh"

script_count=0
for f in "$PDIR"/*/*.sh; do
  [ -f "$f" ] || continue
  script_count=$((script_count+1))
  if ! sh -n "$f"; then
    bad "sh -n $f"
  fi
done
[ "$script_count" -eq 67 ] && ok "syntax valid across all $script_count profile scripts" || bad "expected 67 profile scripts, got $script_count"

python3 - "$CAT" "$PDIR" <<'PY' && ok "catalog.json schema & 1:1 script coverage verified" || bad "catalog.json mismatch"
import json, pathlib, sys
cat_path, pdir = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
data = json.loads(cat_path.read_text())
assert len(data["editions"]) == 2, "expected 2 editions"
ed_ids = [e["id"] for e in data["editions"]]
assert ed_ids == ["free", "full"], f"unexpected editions: {ed_ids}"

cat_scripts = set()
for p in data["profiles"]:
    sp = pdir / p["script"]
    assert sp.is_file(), f"catalog references missing script: {sp}"
    assert sp.stem == p["id"], f"id {p['id']} != stem {sp.stem}"
    cat_scripts.add(sp.resolve())

disk_scripts = {p.resolve() for p in pdir.glob("*/*.sh")}
missing_in_cat = disk_scripts - cat_scripts
assert not missing_in_cat, f"scripts on disk missing from catalog.json: {missing_in_cat}"
PY

mkdir -p "$W/sys/bus/pci/devices/0000:01:00.0" "$W/sys/bus/pci/devices/0000:02:00.0" \
         "$W/sys/bus/pci/devices/0000:03:00.0" "$W/sys/class/dmi/id" "$W/sys/class/rfkill/rfkill0"
echo "0x030000" > "$W/sys/bus/pci/devices/0000:01:00.0/class"
echo "0x10de"   > "$W/sys/bus/pci/devices/0000:01:00.0/vendor"
echo "0x13c2"   > "$W/sys/bus/pci/devices/0000:01:00.0/device"
echo "0x028000" > "$W/sys/bus/pci/devices/0000:02:00.0/class"
echo "0x17cb"   > "$W/sys/bus/pci/devices/0000:02:00.0/vendor"
echo "0x1107"   > "$W/sys/bus/pci/devices/0000:02:00.0/device"
echo "0x020000" > "$W/sys/bus/pci/devices/0000:03:00.0/class"
echo "0x10ec"   > "$W/sys/bus/pci/devices/0000:03:00.0/vendor"
echo "0x8168"   > "$W/sys/bus/pci/devices/0000:03:00.0/device"
echo "ASUS"     > "$W/sys/class/dmi/id/sys_vendor"
echo "3"        > "$W/sys/class/dmi/id/chassis_type"
echo "1"        > "$W/sys/class/rfkill/rfkill0/soft"
printf 'vendor_id\t: AuthenticAMD\nflags\t\t: fpu avx avx2\n' > "$W/cpuinfo"
echo "console=tty0 options=storage-nvme-vmd,gpu-amd-gcn-si-cik" > "$W/cmdline"
: > "$W/proc_modules"
: > "$W/loaded.log"

(
  TAPEOS_PROFILES_DIR="$PDIR"
  TAPEOS_SYSFS_ROOT="$W/sys"
  TAPEOS_PROC_CPUINFO="$W/cpuinfo"
  TAPEOS_PROC_CMDLINE="$W/cmdline"
  TAPEOS_PROC_MODULES="$W/proc_modules"
  PROFILES="wifi-qualcomm-ath12k bt-qualcomm"
  PROFILES_AUTO=1
  . "$LOADER"
  TAPEOS_MODPROBE_PROF="$W/modprobe.conf"
  TAPEOS_MODPROBE_DEST="$W/tapeos.conf"
  TAPEOS_MODPROBE_LEGACY="$W/legacy.conf"
  modprobe() {
    shift
    echo "$1" >> "$W/loaded.log"
    echo "$(echo "$1" | tr '-' '_') 0 0 - Live 0x0" >> "$W/proc_modules"
  }
  tapeos_profiles_run early
  tapeos_profiles_run modopts
  tapeos_profiles_run load
  tapeos_profiles_run post

  l_phy=$(grep -n '^realtek$' "$W/loaded.log" | head -1 | cut -d: -f1)
  l_mac=$(grep -n '^r8169$' "$W/loaded.log" | head -1 | cut -d: -f1)
  [ -n "$l_phy" ] && [ -n "$l_mac" ] && [ "$l_phy" -lt "$l_mac" ] || exit 11

  l_mic=$(grep -n '^michael_mic$' "$W/loaded.log" | head -1 | cut -d: -f1)
  l_qrtr=$(grep -n '^qrtr_mhi$' "$W/loaded.log" | head -1 | cut -d: -f1)
  l_ath=$(grep -n '^ath12k$' "$W/loaded.log" | head -1 | cut -d: -f1)
  [ -n "$l_mic" ] && [ -n "$l_qrtr" ] && [ -n "$l_ath" ] && [ "$l_mic" -lt "$l_ath" ] && [ "$l_qrtr" -lt "$l_ath" ] || exit 12

  ! grep -qx 'radeon' "$W/loaded.log" || exit 13
  grep -Fq 'options amdgpu si_support=1 cik_support=1' "$W/modprobe.conf" || exit 14
  [ "$(cat "$W/sys/class/rfkill/rfkill0/soft")" = "0" ] || exit 15
) && ok "simulated desktop boot: cmdline options= + PROFILES= + auto-detect, strict load order & blacklists verified" \
  || bad "simulated profile execution failed (rc=$?)"

echo "console=tty0 nomodeset" > "$W/cmdline_safe"
: > "$W/proc_modules_safe"
: > "$W/loaded_safe.log"
(
  TAPEOS_PROFILES_DIR="$PDIR"
  TAPEOS_SYSFS_ROOT="$W/sys"
  TAPEOS_PROC_CPUINFO="$W/cpuinfo"
  TAPEOS_PROC_CMDLINE="$W/cmdline_safe"
  TAPEOS_PROC_MODULES="$W/proc_modules_safe"
  PROFILES="gpu-nvidia-maxwell-pascal gpu-intel-xe gpu-amd-dgpu-modern"
  PROFILES_AUTO=0
  . "$LOADER"
  TAPEOS_MODPROBE_PROF="$W/modprobe_safe.conf"
  TAPEOS_MODPROBE_DEST="$W/tapeos_safe.conf"
  TAPEOS_MODPROBE_LEGACY="$W/legacy_safe.conf"
  modprobe() { shift; echo "$1" >> "$W/loaded_safe.log"; }
  tapeos_profiles_run modopts
  tapeos_profiles_run load
  ! grep -Eq '^(i915|xe|amdgpu|radeon|nouveau)$' "$W/loaded_safe.log"
) && ok "nomodeset -> gpu-vesa-safe blocks i915/xe/amdgpu/radeon/nouveau cleanly" \
  || bad "nomodeset failed to block KMS drivers"

# Dual-Wi-Fi arbitration test: Intel AX201 (8086:43f0, Wi-Fi 6) + Qualcomm FastConnect 7800 (17cb:1107, Wi-Fi 7)
mkdir -p "$W/sys_dual/bus/pci/devices/0000:00:14.3" "$W/sys_dual/bus/pci/devices/0000:02:00.0" \
         "$W/sys_dual/class/dmi/id" "$W/sys_dual/class/rfkill/rfkill0"
echo "0x028000" > "$W/sys_dual/bus/pci/devices/0000:00:14.3/class"
echo "0x8086"   > "$W/sys_dual/bus/pci/devices/0000:00:14.3/vendor"
echo "0x43f0"   > "$W/sys_dual/bus/pci/devices/0000:00:14.3/device"
: > "$W/sys_dual/bus/pci/devices/0000:00:14.3/driver_override"
echo "0x028000" > "$W/sys_dual/bus/pci/devices/0000:02:00.0/class"
echo "0x17cb"   > "$W/sys_dual/bus/pci/devices/0000:02:00.0/vendor"
echo "0x1107"   > "$W/sys_dual/bus/pci/devices/0000:02:00.0/device"
: > "$W/sys_dual/bus/pci/devices/0000:02:00.0/driver_override"
echo "1"        > "$W/sys_dual/class/rfkill/rfkill0/soft"
echo "console=tty0" > "$W/cmdline_dual"
: > "$W/proc_modules_dual"
: > "$W/loaded_dual.log"
(
  TAPEOS_PROFILES_DIR="$PDIR"
  TAPEOS_SYSFS_ROOT="$W/sys_dual"
  TAPEOS_PROC_CPUINFO="$W/cpuinfo"
  TAPEOS_PROC_CMDLINE="$W/cmdline_dual"
  TAPEOS_PROC_MODULES="$W/proc_modules_dual"
  PROFILES="wifi-intel-ax-be bt-intel wifi-qualcomm-ath12k bt-qualcomm"
  PROFILES_AUTO=1
  . "$LOADER"
  TAPEOS_MODPROBE_PROF="$W/modprobe_dual.conf"
  TAPEOS_MODPROBE_DEST="$W/tapeos_dual.conf"
  TAPEOS_MODPROBE_LEGACY="$W/legacy_dual.conf"
  modprobe() {
    shift
    echo "$1" >> "$W/loaded_dual.log"
    echo "$(echo "$1" | tr '-' '_') 0 0 - Live 0x0" >> "$W/proc_modules_dual"
  }
  tapeos_profiles_run modopts
  tapeos_profiles_run load
  tapeos_profiles_run post

  grep -qx 'ath12k' "$W/loaded_dual.log" || exit 21
  ! grep -Eq '^(iwlwifi|iwlmvm|iwlmld|btintel_pcie)$' "$W/loaded_dual.log" || exit 22
  grep -Fq 'blacklist iwlwifi' "$W/modprobe_dual.conf" || exit 23
  [ "$(cat "$W/sys_dual/bus/pci/devices/0000:00:14.3/driver_override")" = "tapeos-blocked" ] || exit 24
  [ -z "$(cat "$W/sys_dual/bus/pci/devices/0000:02:00.0/driver_override")" ] || exit 25
) && ok "dual-Wi-Fi arbitration selects Qualcomm ath12k (Wi-Fi 7) and blocks Intel AX201 (iwlwifi + driver_override)" \
  || bad "dual-Wi-Fi arbitration failed (rc=$?)"

echo ""
echo "$checks checks, $fails failed"
[ "$fails" -eq 0 ] && echo "TAPEOS_PROFILES_TEST_PASS"
exit "$fails"
