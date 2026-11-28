#!/bin/sh
# TapeOS Host Hardware Analyzer (Linux / WSL reference implementation aligned with catalog.json).
# Probes CPU, firmware mode (BIOS/UEFI), GPUs (iGPU vs dGPU), Wi-Fi, BT, LAN, Audio, Storage, and DMI,
# then outputs the recommended TapeOS edition (free | igpu | dgpu) and the exact options= / PROFILES= string.
#
# Usage:
#   sh tools/detect_hardware.sh [--json]

set -eu
ROOT=$(cd "$(dirname "$0")/.." && pwd)
LOADER="$ROOT/framework/runtime/load_profiles.sh"

JSON_MODE=0
[ "${1:-}" = "--json" ] && JSON_MODE=1

CPU_NAME=$(grep -m1 'model name' /proc/cpuinfo 2>/dev/null | cut -d: -f2 | sed 's/^[ \t]*//' || echo "Unknown x86_64")
CPU_VENDOR=$(grep -m1 'vendor_id' /proc/cpuinfo 2>/dev/null | awk '{print $3}' || echo "Unknown")
HAS_AVX2=0
grep -qw avx2 /proc/cpuinfo 2>/dev/null && HAS_AVX2=1

FW_MODE="bios-mbr"
[ -d /sys/firmware/efi ] && FW_MODE="uefi-x64"

DMI_VENDOR=$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null | tr -d '\r\n' || echo "")
DMI_PRODUCT=$(cat /sys/class/dmi/id/product_name 2>/dev/null | tr -d '\r\n' || echo "")
CHASSIS_TYPE=$(cat /sys/class/dmi/id/chassis_type 2>/dev/null | tr -d '\r\n' || echo "")

IS_DESKTOP=0
case "$CHASSIS_TYPE" in
  3|4|5|6|7|13|15|16|24) IS_DESKTOP=1 ;;
esac

# Las 3 ediciones arrancan en UEFI x64 y en BIOS MBR Legacy: la recomendacion depende de CPU, GPU y chasis
EDITION="igpu"
if [ "$HAS_AVX2" = 0 ]; then
  EDITION="free"
elif [ "$IS_DESKTOP" = 1 ]; then
  EDITION="dgpu"
fi

GPU_SUMMARY=""
if [ -d /sys/bus/pci/devices ]; then
  for _d in /sys/bus/pci/devices/*; do
    [ -f "$_d/class" ] || continue
    case "$(cat "$_d/class" 2>/dev/null)" in
      0x03*)
        _v=$(cat "$_d/vendor" 2>/dev/null | tr '[:upper:]' '[:lower:]')
        _p=$(cat "$_d/device" 2>/dev/null | tr '[:upper:]' '[:lower:]')
        GPU_SUMMARY="${GPU_SUMMARY:+$GPU_SUMMARY, }${_v#0x}:${_p#0x}"
        if [ "$EDITION" != "free" ]; then
          [ "$_v" = "0x10de" ] && EDITION="dgpu"
          case "$_v:$_p" in
            0x8086:0x569*|0x8086:0x56a*|0x8086:0xe20*|0x1002:0x67*|0x1002:0x68*|0x1002:0x73*|0x1002:0x74*|0x1002:0x75*)
              EDITION="dgpu" ;;
          esac
        fi
        ;;
    esac
  done
fi

PROFILES_LIST=""
if [ -f "$LOADER" ]; then
  PROFILES_LIST=$(
    PROFILES=""
    PROFILES_AUTO=1
    . "$LOADER"
    tapeos_profiles_autodetect | tr -s ' ' | sed 's/^ //;s/ $//'
  )
  # Deduplicate preserving order
  PROFILES_LIST=$(
    PROFILES="$PROFILES_LIST"
    PROFILES_AUTO=0
    . "$LOADER"
    tapeos_profiles_resolve_list
  )
fi
OPTIONS_CSV=$(echo "$PROFILES_LIST" | tr ' ' ',')

if [ "$JSON_MODE" = 1 ]; then
  python3 - "$CPU_NAME" "$CPU_VENDOR" "$HAS_AVX2" "$FW_MODE" "$DMI_VENDOR" "$DMI_PRODUCT" "$GPU_SUMMARY" "$EDITION" "$PROFILES_LIST" "$OPTIONS_CSV" <<'PY'
import json, sys
cpu_name, cpu_vendor, avx2, fw, dv, dp, gpus, ed, profs, opts = sys.argv[1:11]
print(json.dumps({
    "cpu_name": cpu_name,
    "cpu_vendor": cpu_vendor,
    "avx2": avx2 == "1",
    "firmware_mode": fw,
    "dmi_vendor": dv,
    "dmi_product": dp,
    "pci_gpus": [g.strip() for g in gpus.split(",") if g.strip()],
    "recommended_edition": ed,
    "edition_bundle_path": f"framework/editions/{ed}",
    "profiles": profs.split(),
    "grub_cmdline_options": f"options={opts}",
    "tapeos_cfg_profiles": f'PROFILES="{profs}"',
}, indent=2, ensure_ascii=False))
PY
else
  echo "=== TapeOS Hardware Analysis ==="
  echo "  Model:               ${DMI_VENDOR} ${DMI_PRODUCT}"
  echo "  CPU:                 ${CPU_NAME} (AVX2=${HAS_AVX2})"
  echo "  Firmware Mode:       ${FW_MODE}"
  echo "  GPUs (PCI IDs):      ${GPU_SUMMARY:-none}"
  echo "  Recommended Edition: ${EDITION} (framework/editions/${EDITION})"
  echo "  GRUB cmdline:        options=${OPTIONS_CSV}"
  echo "  tapeos.cfg:          PROFILES=\"${PROFILES_LIST}\""
fi
