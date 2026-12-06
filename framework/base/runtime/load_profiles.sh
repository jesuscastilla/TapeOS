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
  _m=$1; _k=$2
  case " ${MODOPTS:-} $(cat "${TAPEOS_PROC_CMDLINE:-/proc/cmdline}" 2>/dev/null) " in
    *" ${_m}.${_k}="*) return 0 ;;
  esac
  return 1
}

prof_opt() {
  _mod=$1; shift
  [ -n "$_mod" ] && [ $# -gt 0 ] || return 0
  _filtered=""
  for _kv in "$@"; do
    _key=${_kv%%=*}
    if [ "$_key" != "$_kv" ] && prof_has_modopt_override "$_mod" "$_key"; then
      continue
    fi
    _filtered="${_filtered:+$_filtered }$_kv"
  done
  [ -n "$_filtered" ] || return 0
  mkdir -p /etc/modprobe.d 2>/dev/null || true
  _line="options $_mod $_filtered"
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

# Score PCI 0x0280* Wi-Fi adapters by wireless generation so dual-Wi-Fi machines
# (e.g. onboard Intel AX201 CNVi + M.2 Qualcomm FastConnect 7800 Wi-Fi 7) use ONLY
# the most modern card and block the older one to prevent wlan0/driver conflicts.
# Format: score|wifi_profile|bt_profile|driver_family|driver_modules_csv
tapeos_wifi_score_pci() {
  _wv=$1; _wd=$2
  case "$_wv" in
    0x17cb)
      case "$_wd" in
        0x1107*) echo "75|wifi-qualcomm-ath12k|bt-qualcomm|ath12k|ath12k" ;;
        0x1103*) echo "66|wifi-qualcomm-ath11k|bt-qualcomm|ath11k|ath11k_pci,ath11k" ;;
        *)       echo "62|wifi-qualcomm-ath11k|bt-qualcomm|ath11k|ath11k_pci,ath11k" ;;
      esac
      ;;
    0x8086)
      case "$_wd" in
        0x272b*|0xa840*|0x7740*|0x7f70*|0xe340*|0xe440*)
          echo "74|wifi-intel-ax-be|bt-intel|iwlwifi|iwlwifi,iwlmvm,iwlmld,iwldvm,btintel_pcie" ;;
        0x2725*|0x51f0*|0x51f1*|0x54f0*|0x7a70*|0x7af0*)
          echo "65|wifi-intel-ax-be|bt-intel|iwlwifi|iwlwifi,iwlmvm,iwlmld,iwldvm,btintel_pcie" ;;
        0x422*|0x423*|0x008*|0x088*|0x089*)
          echo "32|wifi-intel-legacy|bt-intel|iwllegacy|iwl4965,iwl3945,iwllegacy,iwldvm,iwlwifi" ;;
        0x095*|0x24f*|0x316*|0x2526*|0x9df0*|0x31dc*)
          echo "50|wifi-intel-ac-n|bt-intel|iwlwifi|iwlwifi,iwlmvm,iwldvm" ;;
        *)
          echo "60|wifi-intel-ax-be|bt-intel|iwlwifi|iwlwifi,iwlmvm,iwlmld,iwldvm,btintel_pcie" ;;
      esac
      ;;
    0x14c3)
      case "$_wd" in
        0x7925*|0x0717*) echo "73|wifi-mediatek-mt792x|bt-mediatek|mt792x|mt7925e,mt7925u,mt7925_common,mt7921e,mt7921u,mt7921s,mt7921_common,mt792x_lib,mt792x_usb" ;;
        0x7922*|0x0616*) echo "64|wifi-mediatek-mt792x|bt-mediatek|mt792x|mt7921e,mt7921u,mt7921s,mt7921_common,mt7925e,mt7925u,mt7925_common,mt792x_lib,mt792x_usb" ;;
        0x7961*|0x0608*) echo "59|wifi-mediatek-mt792x|bt-mediatek|mt792x|mt7921e,mt7921u,mt7921s,mt7921_common,mt792x_lib,mt792x_usb" ;;
        *)               echo "30|wifi-mediatek-ralink-legacy|bt-mediatek|rt2x00|rt2800pci,rt2800usb,rt2x00pci,rt2x00usb,mt7601u,mt76x2e,mt76x2u,mt7615e" ;;
      esac
      ;;
    0x10ec)
      case "$_wd" in
        0x892*)        echo "72|wifi-realtek-rtw89|bt-realtek|rtw89|rtw89_8922ae,rtw89_8922a,rtw89_pci,rtw89_usb,rtw89_core" ;;
        0xc85*)        echo "63|wifi-realtek-rtw89|bt-realtek|rtw89|rtw89_8852ce,rtw89_8852c,rtw89_pci,rtw89_usb,rtw89_core" ;;
        0x885*|0xb85*) echo "58|wifi-realtek-rtw89|bt-realtek|rtw89|rtw89_pci,rtw89_usb,rtw89_core" ;;
        0xb82*|0xc82*|0xd72*|0x8821*|0x8822*|0x8723d*)
          echo "48|wifi-realtek-rtw88|bt-realtek|rtw88|rtw88_pci,rtw88_usb,rtw88_sdio,rtw88_core" ;;
        *)             echo "28|wifi-realtek-legacy|bt-realtek|rtlwifi|rtl8192ce,rtl8192ee,rtl8723be,rtl8188ee,rtl8xxxu,rtlwifi" ;;
      esac
      ;;
    0x168c)
      case "$_wd" in
        0x003e*|0x004*|0x005*) echo "52|wifi-qualcomm-ath10k|bt-qualcomm|ath10k|ath10k_pci,ath10k_usb,ath10k_sdio,ath10k_core" ;;
        *)                     echo "35|wifi-atheros-legacy|bt-qualcomm|ath9k|ath9k,ath9k_htc,ath5k,carl9170,ath6kl_usb,ath6kl_sdio" ;;
      esac
      ;;
    0x14e4) echo "46|wifi-broadcom|bt-broadcom-apple|brcm|brcmfmac,brcmsmac,b43,b43legacy" ;;
    0x1814) echo "30|wifi-mediatek-ralink-legacy||rt2x00|rt2800pci,rt2800usb,rt2x00pci,rt2x00usb,mt7601u" ;;
    0x11ab|0x1b4b) echo "45|wifi-marvell-other||mwifiex|mwifiex_pcie,mwifiex_usb,mwifiex_sdio,mwifiex,mwl8k" ;;
    *) echo "" ;;
  esac
}

# Inspect all PCI 0x0280* Wi-Fi devices; prints:
#   count|best_bdf|best_wifi_prof|best_bt_prof|best_drv_fam|loser_entries_space_sep
# where each loser entry is bdf@vendor@drv_fam@mods_csv@wifi_prof@bt_prof
tapeos_wifi_scan_pci() {
  _wsys=${TAPEOS_SYSFS_ROOT:-/sys}
  _wcnt=0
  _best_sc=-1; _best_bdf=""; _best_wp=""; _best_bp=""; _best_fam=""
  _all_items=""
  for _wp in "$_wsys"/bus/pci/devices/*; do
    [ -f "$_wp/class" ] || continue
    case "$(cat "$_wp/class" 2>/dev/null)" in
      0x0280*) ;;
      *) continue ;;
    esac
    _wvn=$(cat "$_wp/vendor" 2>/dev/null | tr '[:upper:]' '[:lower:]')
    _wdv=$(cat "$_wp/device" 2>/dev/null | tr '[:upper:]' '[:lower:]')
    _winfo=$(tapeos_wifi_score_pci "$_wvn" "$_wdv")
    [ -n "$_winfo" ] || continue
    _wcnt=$((_wcnt + 1))
    _wbdf=${_wp##*/}
    _wsc=${_winfo%%|*}; _r1=${_winfo#*|}
    _wwp=${_r1%%|*};    _r2=${_r1#*|}
    _wbp=${_r2%%|*};    _r3=${_r2#*|}
    _wfam=${_r3%%|*};   _wmods=${_r3#*|}
    _all_items="${_all_items:+$_all_items }${_wbdf}@${_wvn}@${_wsc}@${_wwp}@${_wbp}@${_wfam}@${_wmods}"
    if [ "$_wsc" -gt "$_best_sc" ]; then
      _best_sc=$_wsc; _best_bdf=$_wbdf; _best_wp=$_wwp; _best_bp=$_wbp; _best_fam=$_wfam
    fi
  done
  _losers=""
  if [ "$_wcnt" -gt 1 ]; then
    for _it in $_all_items; do
      _ibdf=${_it%%@*}; _ir1=${_it#*@}
      [ "$_ibdf" = "$_best_bdf" ] && continue
      _ivn=${_ir1%%@*}; _ir2=${_ir1#*@}
      _isc=${_ir2%%@*}; _ir3=${_ir2#*@}
      _iwp=${_ir3%%@*}; _ir4=${_ir3#*@}
      _ibp=${_ir4%%@*}; _ir5=${_ir4#*@}
      _ifam=${_ir5%%@*}; _imods=${_ir5#*@}
      _losers="${_losers:+$_losers }${_ibdf}@${_ivn}@${_ifam}@${_imods}@${_iwp}@${_ibp}"
    done
  fi
  echo "${_wcnt}|${_best_bdf}|${_best_wp}|${_best_bp}|${_best_fam}|${_losers}"
}

tapeos_wifi_enforce_single() {
  [ "${WIFI_MULTI:-0}" = "1" ] && return 0
  _wsys=${TAPEOS_SYSFS_ROOT:-/sys}
  _scan=$(tapeos_wifi_scan_pci)
  _wcnt=${_scan%%|*}; _sr1=${_scan#*|}
  [ "${_wcnt:-0}" -gt 1 ] || return 0
  _best_bdf=${_sr1%%|*}; _sr2=${_sr1#*|}
  _best_wp=${_sr2%%|*};  _sr3=${_sr2#*|}
  _best_bp=${_sr3%%|*};  _sr4=${_sr3#*|}
  _best_fam=${_sr4%%|*}; _losers=${_sr4#*|}

  _blocked_intel_wifi=0
  for _le in $_losers; do
    _lbdf=${_le%%@*}; _lr1=${_le#*@}
    _lvn=${_lr1%%@*}; _lr2=${_lr1#*@}
    _lfam=${_lr2%%@*}; _lr3=${_lr2#*@}
    _lmods=${_lr3%%@*}
    [ "$_lvn" = "0x8086" ] && _blocked_intel_wifi=1
    _lpci="$_wsys/bus/pci/devices/$_lbdf"
    if [ -e "$_lpci/driver/unbind" ] && [ -w "$_lpci/driver/unbind" ]; then
      echo "$_lbdf" > "$_lpci/driver/unbind" 2>/dev/null || true
    fi
    if [ -w "$_lpci/driver_override" ]; then
      echo "tapeos-blocked" > "$_lpci/driver_override" 2>/dev/null || true
    fi
    if [ "$_lfam" != "$_best_fam" ] && [ -n "$_lmods" ]; then
      # shellcheck disable=SC2086
      prof_blacklist $(echo "$_lmods" | tr ',' ' ')
    fi
    prof_log "dual-wifi: selected $_best_bdf ($_best_wp), blocked secondary $_lbdf ($_lfam)"
  done

  # If Intel CNVi/PCIe Wi-Fi was blocked in favor of a non-Intel card (e.g. Qualcomm WCN7850)
  # and a non-Intel USB Bluetooth controller is present, deauthorize orphaned Intel USB BT (8087:*)
  # so Android binds hci0 on the active card's Bluetooth controller.
  if [ "$_blocked_intel_wifi" = 1 ] && [ "$_best_bp" != "bt-intel" ] && [ -d "$_wsys/bus/usb/devices" ]; then
    _has_non_intel_bt=0
    for _ud in "$_wsys"/bus/usb/devices/[0-9]*-[0-9.]*; do
      [ -f "$_ud/idVendor" ] || continue
      _uv=$(cat "$_ud/idVendor" 2>/dev/null | tr '[:upper:]' '[:lower:]')
      _up=$(cat "$_ud/idProduct" 2>/dev/null | tr '[:upper:]' '[:lower:]')
      case "$_uv:$_up" in
        0489:e0*|0489:e1*|13d3:35*|13d3:36*|0cf3:*|0e8d:*|0bda:88*|0bda:b8*|0bda:c8*)
          _has_non_intel_bt=1; break ;;
      esac
    done
    if [ "$_has_non_intel_bt" = 1 ]; then
      for _ud in "$_wsys"/bus/usb/devices/[0-9]*-[0-9.]*; do
        [ -f "$_ud/idVendor" ] || continue
        if [ "$(cat "$_ud/idVendor" 2>/dev/null | tr '[:upper:]' '[:lower:]')" = "8087" ]; then
          [ -w "$_ud/authorized" ] && echo 0 > "$_ud/authorized" 2>/dev/null || true
          prof_log "dual-wifi: deauthorized secondary Intel USB Bluetooth (${_ud##*/})"
        fi
      done
    fi
  fi
  return 0
}

tapeos_wifi_normalize_wlan0() {
  _wsys=${TAPEOS_SYSFS_ROOT:-/sys}
  [ -e "$_wsys/class/net/wlan0" ] && return 0
  for _wn in "$_wsys"/class/net/wl*; do
    [ -e "$_wn" ] || continue
    _wif=${_wn##*/}
    if command -v ip >/dev/null 2>&1; then
      ip link set "$_wif" down 2>/dev/null || true
      ip link set "$_wif" name wlan0 2>/dev/null && prof_log "renamed $_wif -> wlan0" || true
    fi
    break
  done
  return 0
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
  _cmd=$(cat "${TAPEOS_PROC_CMDLINE:-/proc/cmdline}" 2>/dev/null || true)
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
        # Handled after PCI loop by tapeos_wifi_scan_pci so dual-Wi-Fi hosts only enable the newest card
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

  _wscan=$(tapeos_wifi_scan_pci)
  _wcnt=${_wscan%%|*}; _ws1=${_wscan#*|}
  if [ "${_wcnt:-0}" -ge 1 ]; then
    _ws_bdf=${_ws1%%|*}; _ws2=${_ws1#*|}
    _ws_wp=${_ws2%%|*};  _ws3=${_ws2#*|}
    _ws_bp=${_ws3%%|*}
    [ -n "$_ws_wp" ] && _auto="$_auto $_ws_wp"
    [ -n "$_ws_bp" ] && _auto="$_auto $_ws_bp"
  fi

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

  _dmi_v=$(cat "$_sys/class/dmi/id/sys_vendor" 2>/dev/null || true)
  _dmi_ch=$(cat "$_sys/class/dmi/id/chassis_type" 2>/dev/null || true)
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

  _drop_profs=" "
  if [ "${WIFI_MULTI:-0}" != "1" ]; then
    _rscan=$(tapeos_wifi_scan_pci)
    _rcnt=${_rscan%%|*}; _rr1=${_rscan#*|}
    if [ "${_rcnt:-0}" -gt 1 ]; then
      _rbdf=${_rr1%%|*}; _rr2=${_rr1#*|}
      _rwp=${_rr2%%|*};  _rr3=${_rr2#*|}
      _rbp=${_rr3%%|*};  _rr4=${_rr3#*|}
      _rfam=${_rr4%%|*}; _rlosers=${_rr4#*|}
      for _rle in $_rlosers; do
        _x1=${_rle#*@}; _x2=${_x1#*@}; _x3=${_x2#*@}; _x4=${_x3#*@}
        _lwp=${_x4%%@*}; _lbp=${_x4#*@}
        [ -n "$_lwp" ] && [ "$_lwp" != "$_rwp" ] && _drop_profs="${_drop_profs}${_lwp} "
        [ -n "$_lbp" ] && [ -n "$_rbp" ] && [ "$_lbp" != "$_rbp" ] && _drop_profs="${_drop_profs}${_lbp} "
      done
    fi
  fi

  _seen=" "
  _out=""
  for _item in $_raw; do
    [ -n "$_item" ] || continue
    case "$_drop_profs" in
      *" $_item "*) continue ;;
    esac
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
    for _ctok in $(cat "${TAPEOS_PROC_CMDLINE:-/proc/cmdline}" 2>/dev/null) ${MODOPTS:-}; do
      case "$_ctok" in
        modprobe.blacklist=*|blacklist=*)
          # shellcheck disable=SC2086
          prof_blacklist $(echo "${_ctok#*=}" | tr ',;' '  ')
          ;;
      esac
    done
    tapeos_wifi_enforce_single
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

  if [ "$_phase" = "post" ]; then
    tapeos_wifi_enforce_single
    tapeos_wifi_normalize_wlan0
  fi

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
