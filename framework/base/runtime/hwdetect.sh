# TapeOS dynamic hardware bring-up and boot diagnostics (sourced by stage0_init.sh).
# Pure POSIX / BusyBox ash. Complements framework/base/runtime/load_profiles.sh with full sysfs
# modalias coldplugging and generates logs/boot-N/hwdetect.txt for hardware bug reports.

TAPEOS_FWPATH=/sys/module/firmware_class/parameters/path

tapeos_load_opmodes() {
  _cmd_bl=$(cat /proc/cmdline 2>/dev/null)
  for _m in $(dmesg 2>/dev/null | sed -n 's/.*op_mode \(iwl[a-z]*\).*/\1/p' | sort -u); do
    case " ${TAPEOS_PROFILE_BLACKLIST:-} ${MODOPTS:-} $_cmd_bl " in
      *" $_m "*|*" blacklist=$_m "*|*" blacklist=iwlwifi "*|*modprobe.blacklist=*iwlwifi*|*modprobe.blacklist=*$_m*) continue ;;
    esac
    grep -q "^$_m " /proc/modules 2>/dev/null && continue
    modprobe -b -q "$_m" 2>/dev/null && log "hwdetect: loaded $_m (op_mode announced by iwlwifi)"
  done
}

tapeos_load_ipu6_isys() {
  grep -q '^intel_ipu6 ' /proc/modules 2>/dev/null || return 0
  grep -q '^intel_ipu6_isys ' /proc/modules 2>/dev/null && return 0
  modprobe -q intel_ipu6_isys 2>/dev/null && log "hwdetect: loaded intel_ipu6_isys"
}

tapeos_modopts() {
  mkdir -p /etc/modprobe.d 2>/dev/null || true
  : > /etc/modprobe.d/tapeos-user.conf
  _all_opts="${MODOPTS:-} $(cat /proc/cmdline 2>/dev/null)"
  if [ -n "$_all_opts" ]; then
    echo "$_all_opts" | tr ' ' '\n' | awk '
      /^modprobe\.blacklist=/ {
        n = split(substr($0, 20), bl, ",")
        for (k = 1; k <= n; k++) if (bl[k] != "") b[bl[k]] = 1
        next
      }
      /^options=/ || /^tapeos\./ || /^mode=/ || /^loglevel=/ || /^console=/ || /^root=/ { next }
      index($0,".")>1 && index($0,"=")>index($0,".") {
        i=index($0,"."); m=substr($0,1,i-1); o[m]=o[m] " " substr($0,i+1)
      }
      /^blacklist=/ {
        n = split(substr($0, 11), bl, ",")
        for (k = 1; k <= n; k++) if (bl[k] != "") b[bl[k]] = 1
      }
      END {
        for(m in o) print "options " m o[m]
        for(m in b) print "blacklist " m
      }' >> /etc/modprobe.d/tapeos-user.conf
  fi
  cat /etc/modprobe.d/*.conf > /etc/modprobe.conf 2>/dev/null || true
}

tapeos_settle_devices() {
  _sd_last=$(find /sys/devices -name modalias 2>/dev/null | wc -l)
  _sd_same=0; _sd_t=0
  while [ $_sd_t -lt 5 ]; do
    sleep 0.2; _sd_t=$((_sd_t+1))
    _sd_n=$(find /sys/devices -name modalias 2>/dev/null | wc -l)
    if [ "$_sd_n" = "$_sd_last" ]; then
      _sd_same=$((_sd_same+1))
      [ $_sd_same -ge 2 ] && return 0
    else
      _sd_same=0; _sd_last=$_sd_n
    fi
  done
}

tapeos_coldplug_pass() {
  find /sys/devices -name modalias 2>/dev/null | xargs cat 2>/dev/null | sort -u \
    | xargs modprobe -a -b -q 2>/dev/null || true
  tapeos_load_ipu6_isys
}

tapeos_coldplug() {
  [ -f "/lib/modules/$(uname -r)/modules.alias" ] || { log "hwdetect: no modules.alias, skipping coldplug"; return 1; }
  modprobe -a -q michael_mic libarc4 realtek 2>/dev/null || true
  _p=1
  _before=$(wc -l < /proc/modules 2>/dev/null || echo 0)
  while [ $_p -le 4 ]; do
    tapeos_coldplug_pass
    _now=$(wc -l < /proc/modules 2>/dev/null || echo 0)
    if [ "$_now" -ne "$_before" ]; then
      tapeos_settle_devices
    fi
    tapeos_load_opmodes
    mdev -s 2>/dev/null || true
    _now=$(wc -l < /proc/modules 2>/dev/null || echo 0)
    log "hwdetect: coldplug pass $_p: $_now modules loaded (was $_before)"
    [ "$_now" -eq "$_before" ] && break
    _before=$_now; _p=$((_p+1))
  done
}

tapeos_wait_devices() {
  _i=0
  _max=${1:-10}
  while [ $_i -lt $_max ]; do
    _w=$(ls /sys/class/net 2>/dev/null | grep -c '^wl' || true)
    _b=$(ls /sys/class/bluetooth 2>/dev/null | wc -l)
    _s=$(grep -c '\[' /proc/asound/cards 2>/dev/null || true)
    if [ "${_w:-0}" -gt 0 ] && [ "${_b:-0}" -gt 0 ] && [ "${_s:-0}" -gt 0 ]; then
      break
    fi
    [ "${_w:-0}" -eq 0 ] && grep -q '^iwlwifi ' /proc/modules 2>/dev/null && tapeos_load_opmodes
    [ $((_i % 2)) -eq 1 ] && tapeos_coldplug_pass
    sleep 1; _i=$((_i+1))
  done
}

tapeos_hw_report() {
  [ -n "${L:-}" ] && [ -d "$L" ] || return 0
  {
    echo "== TapeOS Hardware Report"
    echo "== kernel"; uname -a
    echo "== cmdline"; cat /proc/cmdline 2>/dev/null
    echo "== cpu"; grep -m1 'model name' /proc/cpuinfo 2>/dev/null
    for _f in avx avx2 fma bmi2 sha_ni gfni avx_vnni avx512f; do
      grep -m1 -qw "$_f" /proc/cpuinfo 2>/dev/null && echo "$_f yes" || echo "$_f NO"
    done
    echo "== firmware_mode"
    [ -d /sys/firmware/efi ] && echo "uefi-x64" || echo "bios-mbr"
    echo "== dmi"
    for _df in sys_vendor product_name product_version bios_version board_name chassis_type; do
      echo "$_df=$(cat /sys/class/dmi/id/$_df 2>/dev/null)"
    done
    if command -v tapeos_profiles_resolve_list >/dev/null 2>&1; then
      echo "== active_profiles"
      tapeos_profiles_resolve_list
    fi
    echo "== pci_unbound (slot class vendor:device modalias)"
    for _d in /sys/bus/pci/devices/*; do
      [ -e "$_d" ] || continue
      [ -e "$_d/driver" ] || echo "${_d##*/} $(cat "$_d/class" 2>/dev/null) $(cat "$_d/vendor" 2>/dev/null):$(cat "$_d/device" 2>/dev/null) $(cat "$_d/modalias" 2>/dev/null)"
    done
    echo "== pci_bound (slot class vendor:device driver)"
    for _d in /sys/bus/pci/devices/*; do
      [ -e "$_d/driver" ] || continue
      _drv=$(readlink "$_d/driver" 2>/dev/null)
      echo "${_d##*/} $(cat "$_d/class" 2>/dev/null) $(cat "$_d/vendor" 2>/dev/null):$(cat "$_d/device" 2>/dev/null) ${_drv##*/}"
    done
    echo "== usb_devices"
    for _u in /sys/bus/usb/devices/[0-9]*-[0-9.]*; do
      [ -f "$_u/idVendor" ] && echo "$(cat "$_u/idVendor"):$(cat "$_u/idProduct") $(cat "$_u/product" 2>/dev/null)"
    done
    echo "== drm_cards"
    for _c in /sys/class/drm/card[0-9]*; do
      case ${_c##*/} in card*-*) continue ;; esac
      [ -e "$_c" ] && echo "${_c##*/}: $(readlink "$_c/device/driver" 2>/dev/null | sed 's#.*/##') $(cat "$_c/device/vendor" "$_c/device/device" 2>/dev/null | tr '\n' ' ')"
    done
    echo "== net_interfaces"; ls /sys/class/net 2>/dev/null
    echo "== bluetooth"; ls /sys/class/bluetooth 2>/dev/null
    echo "== sound_cards"; cat /proc/asound/cards 2>/dev/null
    echo "== missing_firmware"
    dmesg 2>/dev/null | grep -iE 'firmware.*(failed|not found|-2\))|Direct firmware load.*failed' | sort -u
    echo "== lsmod"; lsmod 2>/dev/null
  } > "$L/hwdetect.txt" 2>&1
  log "hwdetect: report written ($L/hwdetect.txt)"
}

tapeos_hwdetect() {
  [ "${HWDETECT:-1}" = 0 ] && return 0
  tapeos_modopts
  tapeos_coldplug && tapeos_wait_devices "${1:-10}"
  [ -d /sys/class/backlight ] && [ -z "$(ls /sys/class/backlight 2>/dev/null)" ] && modprobe -q video 2>/dev/null || true
  tapeos_hw_report
}
