# TapeOS Modular Hardware Profile Dispatcher (pure POSIX / BusyBox ash)
#
# Reads active hardware profiles from:
#   1. Kernel command line:  options=prof1,prof2,...  OR  tapeos.profiles=prof1,prof2,...
#   2. Config file (tapeos.cfg / profiles.conf):  PROFILES="prof1 prof2 ..."
#   3. Auto-detection fallback/augmentation when PROFILES_AUTO != 0
#
# Phases:
#   tapeos_profiles_run early    -> Early stage0 (before root mount): storage/bus drivers from /etc/tapeos-profiles
#   tapeos_profiles_run modopts  -> Writes /etc/modprobe.d/tapeos-profiles.conf options & blacklists before probe
#   tapeos_profiles_run load     -> Explicitly loads ordered module chains after /lib/modules/$(uname -r) is mounted
#   tapeos_profiles_run post     -> Post-coldplug op_modes, auxiliary buses, rfkill unblock, display/audio fixups

TAPEOS_MODPROBE_PROF=/etc/modprobe.d/tapeos-profiles.conf
TAPEOS_PROFILE_BLACKLIST=""

prof_log() {
  if command -v log >/dev/null 2>&1; then
    log "profile[${CURRENT_PROFILE:-core}]: $*"
  elif [ -w /dev/kmsg ]; then
    echo "<7>tapeos-profile[${CURRENT_PROFILE:-core}]: $*" > /dev/kmsg 2>/dev/null || true
  fi
}

prof_has_modopt_override() {
  _m=$1
  case " ${MODOPTS:-} $(cat "${TAPEOS_PROC_CMDLINE:-/proc/cmdline}" 2>/dev/null) " in
    *" ${_m}."*) return 0 ;;
  esac
  return 1
}

prof_opt() {
  _mod=$1; shift
  [ -n "$_mod" ] && [ $# -gt 0 ] || return 0
  prof_has_modopt_override "$_mod" && return 0
  mkdir -p /etc/modprobe.d 2>/dev/null || true
  _line="options $_mod $*"
  grep -Fxq "$_line" "$TAPEOS_MODPROBE_PROF" 2>/dev/null || echo "$_line" >> "$TAPEOS_MODPROBE_PROF"
}

prof_blacklist() {
  mkdir -p /etc/modprobe.d 2>/dev/null || true
  for _bm in "$@"; do
    [ -n "$_bm" ] || continue
    _bm_norm=$(echo "$_bm" | tr '-' '_')
    case " $TAPEOS_PROFILE_BLACKLIST " in
      *" $_bm_norm "*) ;;
      *) TAPEOS_PROFILE_BLACKLIST="$TAPEOS_PROFILE_BLACKLIST $_bm_norm" ;;
    esac
    grep -Fxq "blacklist $_bm" "$TAPEOS_MODPROBE_PROF" 2>/dev/null || echo "blacklist $_bm" >> "$TAPEOS_MODPROBE_PROF"
  done
}

prof_is_blacklisted() {
  _chk=$(echo "$1" | tr '-' '_')
  case " $TAPEOS_PROFILE_BLACKLIST ${MODOPTS:-} " in
    *" $_chk "*|*" blacklist=$1 "*|*" blacklist=$_chk "*) return 0 ;;
  esac
  return 1
}

prof_load() {
  _loaded=""
  _pmod=${TAPEOS_PROC_MODULES:-/proc/modules}
  for _lm in "$@"; do
    [ -n "$_lm" ] || continue
    prof_is_blacklisted "$_lm" && continue
    _lm_u=$(echo "$_lm" | tr '-' '_')
    grep -q "^${_lm_u} " "$_pmod" 2>/dev/null && continue
    if modprobe -q "$_lm" 2>/dev/null; then
      _loaded="${_loaded:+$_loaded }$_lm"
    fi
  done
  [ -n "$_loaded" ] && prof_log "loaded: $_loaded"
  return 0
}

prof_unblock_rfkill() {
  for _rf in ${TAPEOS_SYSFS_ROOT:-/sys}/class/rfkill/*/soft; do
    [ -w "$_rf" ] && echo 0 > "$_rf" 2>/dev/null || true
  done
}

tapeos_profiles_dir() {
  if [ -n "${TAPEOS_PROFILES_DIR:-}" ] && [ -d "$TAPEOS_PROFILES_DIR" ]; then
    echo "$TAPEOS_PROFILES_DIR"
  elif [ -n "${T:-}" ] && [ -d "$T/profiles" ]; then
    echo "$T/profiles"
  elif [ -d /tapeos/tapeos/profiles ]; then
    echo /tapeos/tapeos/profiles
  elif [ -d /etc/tapeos-profiles/profiles ]; then
    echo /etc/tapeos-profiles/profiles
  fi
}

tapeos_profiles_configured() {
  _cmd=$(cat "${TAPEOS_PROC_CMDLINE:-/proc/cmdline}" 2>/dev/null)
  _list=""
  for _tok in $_cmd; do
    case "$_tok" in
      options=*|tapeos.profiles=*|tapeos_profiles=*)
        _val=${_tok#*=}
        _list="$_list $(echo "$_val" | tr ',;' '  ')"
        ;;
      nomodeset)
        _list="$_list gpu-vesa-safe"
        ;;
    esac
  done
  if [ -n "${PROFILES:-}" ]; then
    _list="$_list $(echo "$PROFILES" | tr ',;' '  ')"
  fi
  if [ -n "${T:-}" ] && [ -f "$T/profiles.conf" ]; then
    _fprof=$(grep -v '^[[:space:]]*#' "$T/profiles.conf" 2>/dev/null | tr '\r\n,;' '    ')
    _list="$_list $_fprof"
  fi
  echo "$_list"
}

tapeos_profiles_autodetect() {
  _sys=${TAPEOS_SYSFS_ROOT:-/sys}
  _cpu=${TAPEOS_PROC_CPUINFO:-/proc/cpuinfo}
  _auto="storage-filesystems input-touchpad-i2c-rmi net-usb-tethering"

  [ ! -d "$_sys/firmware/efi" ] && _auto="$_auto storage-legacy-ide-pata input-ps2-legacy"
  for _p in "$_sys"/bus/pci/devices/*; do
    [ -f "$_p/class" ] || continue
    _cl=$(cat "$_p/class" 2>/dev/null)
    _vn=$(cat "$_p/vendor" 2>/dev/null | tr '[:upper:]' '[:lower:]')
    _dv=$(cat "$_p/device" 2>/dev/null | tr '[:upper:]' '[:lower:]')
    case "$_cl" in
      0x0108*) _auto="$_auto storage-nvme-vmd" ;;
      0x0106*|0x0104*) _auto="$_auto storage-sata-ahci" ;;
      0x0101*|0x0180*) _auto="$_auto storage-legacy-ide-pata" ;;
      0x0805*|0x0109*) _auto="$_auto storage-emmc-ufs-cardreader" ;;
      0x03*)
        case "$_vn" in
          0x8086)
            case "$_dv" in
              0x569*|0x56a*|0x56b*|0xe20*|0xe21*) _auto="$_auto gpu-intel-arc-dgpu" ;;
              0x7d*|0x64*|0xe2*|0xb0*|0xa78*) _auto="$_auto gpu-intel-xe" ;;
              0x01*|0x04*|0x0a*|0x0c*|0x0d*|0x16*|0x0f*|0x22*|0x2a*|0x2e*) _auto="$_auto gpu-intel-i915-legacy" ;;
              0x0be*|0x08c*|0x810*) _auto="$_auto gpu-intel-gma500" ;;
              *) _auto="$_auto gpu-intel-i915-gen9plus" ;;
            esac
            ;;
          0x1002)
            case "$_dv" in
              0x678*|0x679*|0x680*|0x681*|0x660*|0x661*|0x664*|0x665*|0x983*|0x985*|0x130*|0x131*) _auto="$_auto gpu-amd-gcn-si-cik" ;;
              0x688*|0x689*|0x68b*|0x68c*|0x68d*|0x68e*|0x68f*|0x670*|0x671*|0x672*|0x673*|0x674*|0x675*|0x94*|0x95*|0x96*|0x97*|0x71*) _auto="$_auto gpu-amd-radeon-legacy" ;;
              *) _auto="$_auto gpu-amd-igpu gpu-amd-dgpu-modern" ;;
            esac
            ;;
          0x10de)
            case "$_dv" in
              0x13*|0x14*|0x15*|0x16*|0x17*|0x1b*|0x1c*|0x1d*) _auto="$_auto gpu-nvidia-maxwell-pascal" ;;
              0x1e*|0x1f*|0x21*|0x22*|0x24*|0x25*|0x26*|0x27*|0x28*|0x29*|0x2b*|0x2c*) _auto="$_auto gpu-nvidia-turing-ada" ;;
              *) _auto="$_auto gpu-nvidia-legacy" ;;
            esac
            ;;
          0x1af4|0x1234|0x1b36|0x15ad|0x80ee|0x1414)
            _auto="$_auto gpu-virtual-guest" ;;
        esac
        ;;
      0x0280*)
        case "$_vn" in
          0x8086)
            case "$_dv" in
              0x422*|0x423*|0x008*|0x088*|0x089*) _auto="$_auto wifi-intel-legacy bt-intel" ;;
              0x095*|0x24f*|0x316*) _auto="$_auto wifi-intel-ac-n bt-intel" ;;
              *) _auto="$_auto wifi-intel-ax-be bt-intel" ;;
            esac
            ;;
          0x17cb)
            case "$_dv" in
              0x1107*) _auto="$_auto wifi-qualcomm-ath12k bt-qualcomm" ;;
              *) _auto="$_auto wifi-qualcomm-ath11k bt-qualcomm" ;;
            esac
            ;;
          0x168c)
            case "$_dv" in
              0x003e*|0x004*|0x005*) _auto="$_auto wifi-qualcomm-ath10k bt-qualcomm" ;;
              *) _auto="$_auto wifi-atheros-legacy bt-qualcomm" ;;
            esac
            ;;
          0x10ec)
            case "$_dv" in
              0x885*|0xb85*|0xc85*|0x892*) _auto="$_auto wifi-realtek-rtw89 bt-realtek" ;;
              0xb82*|0xc82*|0xd72*|0x8821*|0x8822*|0x8723d*) _auto="$_auto wifi-realtek-rtw88 bt-realtek" ;;
              *) _auto="$_auto wifi-realtek-legacy bt-realtek" ;;
            esac
            ;;
          0x14c3)
            case "$_dv" in
              0x7961*|0x7922*|0x0608*|0x0616*|0x7925*|0x0717*) _auto="$_auto wifi-mediatek-mt792x bt-mediatek" ;;
              *) _auto="$_auto wifi-mediatek-ralink-legacy bt-mediatek" ;;
            esac
            ;;
          0x1814) _auto="$_auto wifi-mediatek-ralink-legacy" ;;
          0x14e4) _auto="$_auto wifi-broadcom bt-broadcom-apple" ;;
          0x11ab|0x1b4b) _auto="$_auto wifi-marvell-other" ;;
        esac
        ;;
      0x0200*)
        case "$_vn" in
          0x10ec) _auto="$_auto net-realtek" ;;
          0x8086) _auto="$_auto net-intel" ;;
          0x1969|0x168c|0x11ab|0x14e4|0x1d6a|0x15b3) _auto="$_auto net-qualcomm-marvell-broadcom" ;;
          *) _auto="$_auto net-legacy-pci" ;;
        esac
        ;;
      0x0401*)
        case "$_vn" in
          0x8086) _auto="$_auto audio-intel-sof-soundwire audio-legacy-pci-ac97" ;;
          0x1002|0x1022) _auto="$_auto audio-amd-acp" ;;
          *) _auto="$_auto audio-legacy-pci-ac97" ;;
        esac
        ;;
      0x0403*)
        case "$_vn" in
          0x8086) _auto="$_auto audio-intel-hda audio-intel-sof-soundwire" ;;
          0x1002|0x1022) _auto="$_auto audio-amd-acp audio-intel-hda" ;;
          *) _auto="$_auto audio-intel-hda" ;;
        esac
        ;;
      0x0480*)
        [ "$_vn" = "0x1022" ] || [ "$_vn" = "0x1002" ] && _auto="$_auto audio-amd-acp"
        ;;
      0x0780*)
        [ "$_vn" = "0x8086" ] && _auto="$_auto input-touchscreen-2in1"
        ;;
      0x1180*)
        [ "$_vn" = "0x1022" ] && _auto="$_auto input-touchscreen-2in1"
        ;;
    esac
  done

  if grep -q 'GenuineIntel' "$_cpu" 2>/dev/null; then
    if grep -qw 'avx2' "$_cpu" 2>/dev/null; then
      _auto="cpu-intel-modern $_auto"
    else
      _auto="cpu-intel-legacy $_auto"
    fi
  elif grep -q 'AuthenticAMD' "$_cpu" 2>/dev/null; then
    if grep -qw 'avx2' "$_cpu" 2>/dev/null; then
      _auto="cpu-amd-zen $_auto"
    else
      _auto="cpu-amd-legacy $_auto"
    fi
  fi

  _dmi_v=$(cat "$_sys/class/dmi/id/sys_vendor" 2>/dev/null)
  _dmi_ch=$(cat "$_sys/class/dmi/id/chassis_type" 2>/dev/null)
  case "$_dmi_ch" in
    3|4|5|6|7|13|15|16|24) _auto="$_auto platform-desktop-pc input-gaming-peripherals audio-usb-dac" ;;
  esac
  case "$_dmi_v" in
    *Dell*|*Alienware*) _auto="$_auto platform-dell-alienware" ;;
    *LENOVO*|*Lenovo*) _auto="$_auto platform-lenovo-thinkpad" ;;
    *HP*|*Hewlett*) _auto="$_auto platform-hp-omen" ;;
    *ASUS*|*ASUSTeK*) _auto="$_auto platform-asus-rog" ;;
    *Acer*|*Micro-Star*|*MSI*) _auto="$_auto platform-acer-msi" ;;
    *Sony*|*VAIO*|*TOSHIBA*|*Dynabook*|*FUJITSU*|*Panasonic*|*SAMSUNG*|*LG*) _auto="$_auto platform-sony-vaio-legacy" ;;
    *Microsoft*|*Apple*|*Framework*|*Google*|*GPD*|*ONE-NETBOOK*|*System76*|*TUXEDO*|*HUAWEI*|*Xiaomi*) _auto="$_auto platform-surface-apple-handheld" ;;
  esac

  echo "$_auto"
}

tapeos_profile_script() {
  _pdir=$1; _name=$2
  [ -n "$_pdir" ] && [ -n "$_name" ] || return 1
  for _sub in cpu gpu wifi bt net storage audio input platform .; do
    if [ -f "$_pdir/$_sub/$_name.sh" ]; then
      echo "$_pdir/$_sub/$_name.sh"
      return 0
    fi
  done
  return 1
}

tapeos_profiles_resolve_list() {
  _raw="$(tapeos_profiles_configured)"
  if [ "${PROFILES_AUTO:-1}" != 0 ]; then
    _raw="$_raw $(tapeos_profiles_autodetect)"
  fi
  _seen=" "
  _out=""
  for _item in $_raw; do
    [ -n "$_item" ] || continue
    case "$_seen" in
      *" $_item "*) continue ;;
    esac
    _seen="$_seen$_item "
    _out="${_out:+$_out }$_item"
  done
  echo "$_out"
}

tapeos_profiles_run() {
  _phase=${1:-load}
  _pdir=$(tapeos_profiles_dir)
  [ -n "$_pdir" ] && [ -d "$_pdir" ] || return 0

  if [ "$_phase" = "modopts" ]; then
    mkdir -p /etc/modprobe.d 2>/dev/null || true
    : > "$TAPEOS_MODPROBE_PROF"
  fi

  _plist=$(tapeos_profiles_resolve_list)
  [ "$_phase" = "load" ] && prof_log "active profiles: ${_plist:-(none)}"

  for _prof in $_plist; do
    _script=$(tapeos_profile_script "$_pdir" "$_prof") || continue
    CURRENT_PROFILE="$_prof"
    if [ "$_phase" = "early" ]; then
      case "$_prof" in
        storage-*|cpu-*) ;;
        *) continue ;;
      esac
    fi
    . "$_script" "$_phase"
  done
  CURRENT_PROFILE=""

  if [ "$_phase" = "modopts" ] && [ -s "$TAPEOS_MODPROBE_PROF" ]; then
    _mp_dst=${TAPEOS_MODPROBE_DEST:-/etc/modprobe.d/tapeos.conf}
    _mp_leg=${TAPEOS_MODPROBE_LEGACY:-/etc/modprobe.conf}
    if [ -w "$_mp_dst" ] || [ -w "$(dirname "$_mp_dst")" ]; then
      cat "$TAPEOS_MODPROBE_PROF" >> "$_mp_dst" 2>/dev/null || true
      cp "$_mp_dst" "$_mp_leg" 2>/dev/null || true
    fi
  fi
  return 0
}
