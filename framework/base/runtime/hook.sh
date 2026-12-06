# TapeOS pre-Android runtime hook: sourced by stage0_init.sh before switch_root.
# Environment provided by stage0: /new (Android root), $T (/tapeos/tapeos or /tapeos),
# $DEV (boot block device), $L (logs/boot-N), $N (boot index), log/fail/shell helpers.

# 1. Ensure /dev/null is a character device (1,3) so zygote_next fd audits never fail
if [ ! -c /dev/null ]; then
  rm -f /dev/.tapeos-null
  if mknod -m 666 /dev/.tapeos-null c 1 3 && mv -f /dev/.tapeos-null /dev/null && [ -c /dev/null ]; then
    log "hook: recreated /dev/null character device"
  else
    rm -f /dev/.tapeos-null
  fi
fi

# MODE lo gestiona stage0_init.sh antes de llegar aqui:
#   boot | live | ask = arrancan Android; install = ejecuta install.sh (instalacion a disco).

# 2. AVX2 requirement check for Standard / Dedicated GPU editions (REQUIRE_AVX=0 on Free)
if [ "${REQUIRE_AVX:-1}" != 0 ]; then
  if ! grep -qw avx2 "${CPUINFO:-/proc/cpuinfo}"; then
    log "CPU: $(grep -m1 'model name' "${CPUINFO:-/proc/cpuinfo}")"
    fail "Esta CPU carece de AVX2, requerido por el enlazador dinamico de esta edicion. Usa TapeOS Free para equipos sin AVX2 (o REQUIRE_AVX=0 en tapeos.cfg)."
  fi
fi

modprobe -q zram 2>/dev/null && log "hook: zram loaded" || true
[ -e /sys/accessibility/speakup/synth ] && echo "none" > /sys/accessibility/speakup/synth 2>/dev/null || true

# Point late firmware requests (after switch_root) at /postinstall/tapeos/firmware
FWP=/sys/module/firmware_class/parameters/path
if [ -d /tapeos/tapeos/firmware ]; then
  echo -n /postinstall/tapeos/firmware > "$FWP" 2>/dev/null || true
elif [ -d /tapeos/firmware ]; then
  echo -n /postinstall/firmware > "$FWP" 2>/dev/null || true
fi

# 3. Mask incompatible vendor kernel modules when running on Standard/dGPU base
[ -f "$T/mask_vendor_modules.sh" ] && { . "$T/mask_vendor_modules.sh"; tapeos_mask_vendor_modules || true; }

# 4. SHA-256-anchored binary library patches (ISA hot-path & software KeyMint)
tapeos_bind_patches() {
  tp_ok=0; tp_bad=0
  [ -f "$T/patched/MANIFEST" ] || return 0
  mkdir -p -m 0755 /tmp/tapeos_rt/patched
  while read -r tp_kind tp_target tp_want tp_file tp_rest; do
    case "$tp_kind" in early|bind) ;; *) continue ;; esac
    if grep -q " $tp_target " /proc/mounts; then
      tp_ok=$((tp_ok+1))
    elif [ -f "$T/$tp_file" ] && [ -f "$tp_target" ]; then
      tp_have=$(sha256sum "$tp_target" | cut -d' ' -f1)
      if [ "$tp_have" = "$tp_want" ]; then
        _tp_src="$T/$tp_file"
        if cp -f "$_tp_src" "/tmp/tapeos_rt/$tp_file" 2>/dev/null && chmod 0755 "/tmp/tapeos_rt/$tp_file" 2>/dev/null; then
          _tp_src="/tmp/tapeos_rt/$tp_file"
        fi
        if mount --bind "$_tp_src" "$tp_target"; then
          log "hook: patched $tp_target ($tp_file) active"
          tp_ok=$((tp_ok+1))
        else
          tp_bad=$((tp_bad+1))
        fi
      else
        tp_bad=$((tp_bad+1))
      fi
    else
      tp_bad=$((tp_bad+1))
    fi
  done < "$T/patched/MANIFEST"
  log "hook: PATCH-STATUS $tp_ok applied, $tp_bad skipped"
}

# 5. Graphics & Vulkan HAL auto-selection (Intel ANV / NVIDIA NVK / AMD RADV / SwiftShader)
TAPEOS_GRALLOC_SHA=${TAPEOS_GRALLOC_SHA:-d48536951fd0e9643e71a5c8843e90833ce3e212e182782185470e2fbbfad673}
TAPEOS_LIBGBM_SHA=${TAPEOS_LIBGBM_SHA:-64a0f2537a5917822cb3f538dc74229e7ccf4ca45a30265bb97f742678ba294e}
TAPEOS_VKINTEL_SHA=${TAPEOS_VKINTEL_SHA:-5c687450523ea9ed9e8d4d9cc98ef4fef6c8d592d46db4bf425ad571dc6f7c73}

tapeos_gpu_cards() {
  for c in ${SYSFS:-/sys}/class/drm/card*; do
    [ -e "$c" ] || continue
    case ${c##*/} in card*-*) continue ;; esac
    d=$(readlink "$c/device/driver" 2>/dev/null); d=${d##*/}
    echo "${c##*/} ${d:-none}"
  done
}

tapeos_gpu_real() {
  case "$1" in none|simpledrm|simple-framebuffer|efifb|vesafb|vkms) return 1 ;; esac
  return 0
}

tapeos_gpu_intel_has_vulkan() {
  [ "${1:-}" = xe ] && return 0
  _ver=$(dmesg 2>/dev/null | grep -m1 -o 'integrated display version [0-9]*' | awk '{print $4}')
  if [ -n "$_ver" ] && [ "$_ver" -lt 9 ] 2>/dev/null; then return 1; fi
  if dmesg 2>/dev/null | grep -qiE 'Found (broadwell|haswell|ivybridge|sandybridge|valleyview|cherryview)'; then return 1; fi
  for _d in ${SYSFS:-/sys}/bus/pci/devices/*; do
    [ -e "$_d/class" ] || continue
    case "$(cat "$_d/class" 2>/dev/null)" in 0x03*)
      [ "$(cat "$_d/vendor" 2>/dev/null)" = 0x8086 ] || continue
      _dev=$(cat "$_d/device" 2>/dev/null | tr '[:upper:]' '[:lower:]')
      case "$_dev" in
        0x16*|0x04*|0x0a*|0x0c*|0x0d*|0x0f*|0x22*|0x015*|0x016*|0x010*|0x011*|0x012*) return 1 ;;
      esac
      ;;
    esac
  done
  return 0
}

tapeos_gpu_decide() {
  GPU_SW=0
  case "${GPU_SOFTWARE:-auto}" in
    0) log "hook: non-Intel GPU replacement off (GPU_SOFTWARE=0)"; return 0 ;;
    1) GPU_SW=1; log "hook: non-Intel GPU replacement forced (GPU_SOFTWARE=1)"; return 0 ;;
  esac
  if grep -qw nomodeset /proc/cmdline 2>/dev/null; then
    GPU_SW=1
    log "hook: nomodeset active; enabling linear gralloc + SwiftShader Vulkan fallback"
    return 0
  fi
  w=0; real=""; intel=""
  while :; do
    real=""; intel=""
    for e in $(tapeos_gpu_cards | tr ' ' ','); do
      drv=${e#*,}
      case "$drv" in
        i915|xe) intel=$drv ;;
        *) tapeos_gpu_real "$drv" && real="$real ${e%%,*}:$drv" ;;
      esac
    done
    # On dedicated GPU desktops/laptops where nouveau or amdgpu drives the connected monitor,
    # prefer the dedicated GPU driver over an unconnected iGPU
    if [ -n "$real" ] && ! grep -q '^connected' /sys/class/drm/card*-eDP-*/status 2>/dev/null; then
      for _cs in /sys/class/drm/card*-*/status; do
        [ -f "$_cs" ] || continue
        if grep -q '^connected' "$_cs" 2>/dev/null; then
          _cc=${_cs%/status}; _cc=${_cc##*/}; _cc=${_cc%%-*}
          _cdrv=$(readlink "/sys/class/drm/$_cc/device/driver" 2>/dev/null); _cdrv=${_cdrv##*/}
          case "$_cdrv" in nouveau|amdgpu|radeon) intel="" ; break ;; esac
        fi
      done
    fi
    if [ -n "$intel" ]; then
      if tapeos_gpu_intel_has_vulkan "$intel"; then
        log "hook: Intel GPU ($intel Gen9+) active with native ANV Vulkan"
        return 0
      else
        GPU_SW=1
        log "hook: Intel Gen<=8 detected; selecting SwiftShader Vulkan fallback"
        return 0
      fi
    fi
    [ -n "$real" ] && break
    [ "$w" -ge "${1:-0}" ] && break
    sleep 1; w=$((w+1))
  done
  if [ -n "$real" ]; then
    GPU_SW=1
    log "hook: dedicated/non-Intel DRM GPU active ($real after ${w}s)"
  elif [ -e /sys/class/drm/card0 ]; then
    GPU_SW=1
    log "hook: framebuffer DRM only (no Intel/KMS GPU after ${w}s); enabling SwiftShader fallback"
  fi
}

tapeos_find_vk_asset() {
  if [ -f "$T/vulkan/$1" ]; then
    echo "$T/vulkan/$1"
  elif [ -f "$T/patched/$1" ]; then
    echo "$T/patched/$1"
  fi
}

tapeos_gpu_bind() {
  _src=$(tapeos_find_vk_asset "$2")
  if [ -z "$_src" ] || [ ! -f "$_src" ]; then
    log "hook: gpu asset $2 missing ($1 not bound)"
    return 1
  fi
  [ -f "$3" ] || return 1
  if [ "${GPU_STRICT_SHA:-0}" = 1 ] && [ -n "${4:-}" ] && [ "$(sha256sum "$3" | cut -d' ' -f1)" != "$4" ]; then
    log "hook: $1 NOT replaced (strict SHA mismatch on $3)"
    return 1
  fi
  mkdir -p -m 0755 /tmp/tapeos_rt/vulkan
  if cp -f "$_src" "/tmp/tapeos_rt/vulkan/$2" 2>/dev/null && chmod 0755 "/tmp/tapeos_rt/vulkan/$2" 2>/dev/null; then
    _src="/tmp/tapeos_rt/vulkan/$2"
  fi
  mount --bind "$_src" "$3" && log "hook: $1 bound ($_src)" || return 1
}

tapeos_gpu_vulkan() {
  case "${GPU_VULKAN:-auto}" in
    swiftshader|radv|nvk) echo "$GPU_VULKAN"; return 0 ;;
  esac
  if [ -n "$(tapeos_find_vk_asset vulkan.nvk.so)" ] && tapeos_gpu_cards | grep -q ' nouveau$'; then
    echo nvk
  elif [ -n "$(tapeos_find_vk_asset vulkan.radv.so)" ] && tapeos_gpu_cards | grep -q ' amdgpu$'; then
    echo radv
  else
    echo swiftshader
  fi
}

tapeos_gpu_enable() {
  GPU_HW_VK=0
  GPU_VK_NATIVE=0
  V=${NEWROOT:-/new}/vendor
  [ -d "$V/lib64" ] || return 0
  if [ -n "$(tapeos_find_vk_asset libminigbm_gralloc.nouveau.so)" ] && tapeos_gpu_cards | grep -q ' nouveau$'; then
    tapeos_gpu_bind "gralloc (nouveau block-linear)" libminigbm_gralloc.nouveau.so "$V/lib64/libminigbm_gralloc.so" "$TAPEOS_GRALLOC_SHA" || GPU_SW=0
    tapeos_gpu_bind "libgbm (nouveau)" libgbm.nouveau.so "$V/lib64/libgbm.so" "$TAPEOS_LIBGBM_SHA" || true
  else
    tapeos_gpu_bind "gralloc (amdgpu/linear)" libminigbm_gralloc.amdgpu.so "$V/lib64/libminigbm_gralloc.so" "$TAPEOS_GRALLOC_SHA" || GPU_SW=0
    tapeos_gpu_bind "libgbm (amdgpu/linear)" libgbm.amdgpu.so "$V/lib64/libgbm.so" "$TAPEOS_LIBGBM_SHA" || true
  fi
  _gvk=$(tapeos_gpu_vulkan)
  if [ "$_gvk" = nvk ] && tapeos_gpu_bind "Vulkan HAL (Mesa NVK NVIDIA)" vulkan.nvk.so "$V/lib64/hw/vulkan.intel.so" "$TAPEOS_VKINTEL_SHA"; then
    GPU_HW_VK=1
    GPU_VK_NATIVE=1
  elif [ "$_gvk" = radv ] && tapeos_gpu_bind "Vulkan HAL (Mesa RADV AMD)" vulkan.radv.so "$V/lib64/hw/vulkan.intel.so" "$TAPEOS_VKINTEL_SHA"; then
    GPU_HW_VK=1
  else
    tapeos_gpu_bind "Vulkan HAL (SwiftShader CPU)" vulkan.swiftshader.so "$V/lib64/hw/vulkan.intel.so" "$TAPEOS_VKINTEL_SHA" || GPU_SW=0
  fi
}

# 6. Primary DRM display node mapping (/dev/dri/card0 -> card with connected display + renderD128)
tapeos_drm_setup() {
  mkdir -p -m 0755 /dev/dri
  for _c in /sys/class/drm/card[0-9]* /sys/class/drm/renderD[0-9]*; do
    [ -f "$_c/dev" ] || continue
    _name=${_c##*/}; _dev=$(cat "$_c/dev")
    [ -c "/dev/dri/$_name" ] || mknod -m 0666 "/dev/dri/$_name" c "${_dev%:*}" "${_dev#*:}"
  done
  _prim=""
  for _s in /sys/class/drm/card*-*/status; do
    [ -f "$_s" ] || continue
    if grep -q '^connected' "$_s" 2>/dev/null; then
      _prim=${_s%/status}; _prim=${_prim##*/}; _prim=${_prim%%-*}; break
    fi
  done
  if [ -z "$_prim" ]; then
    for _c in /sys/class/drm/card[0-9]*; do
      case ${_c##*/} in card*-*) continue ;; esac
      _drv=$(readlink "$_c/device/driver" 2>/dev/null); _drv=${_drv##*/}
      case "$_drv" in i915|xe|amdgpu|nouveau|radeon) _prim=${_c##*/}; break ;; esac
    done
  fi
  if [ -n "$_prim" ] && [ "$_prim" != "card0" ] && [ -f "/sys/class/drm/$_prim/dev" ]; then
    _pdev=$(cat "/sys/class/drm/$_prim/dev")
    rm -f /dev/dri/card0
    mknod -m 0666 /dev/dri/card0 c "${_pdev%:*}" "${_pdev#*:}"
    # Also ensure /dev/dri/renderD128 points to primary GPU's render node when card0 was simpledrm/efifb
    for _rn in "/sys/class/drm/$_prim/device/drm"/renderD*; do
      [ -f "$_rn/dev" ] || continue
      _rdev=$(cat "$_rn/dev")
      if [ ! -c /dev/dri/renderD128 ]; then
        mknod -m 0666 /dev/dri/renderD128 c "${_rdev%:*}" "${_rdev#*:}"
      fi
      break
    done
    log "hook: primary display on $_prim ($_pdev) mapped to /dev/dri/card0"
  fi
  chmod 0666 /dev/dri/* 2>/dev/null || true
}

tapeos_drm_setup

tapeos_detect_no_battery() {
  case "${HIDE_BATTERY:-auto}" in
    0) echo 0; return 0 ;;
    1) echo 1; return 0 ;;
  esac
  _dmi_ch_nb=$(cat "${SYSFS:-/sys}/class/dmi/id/chassis_type" 2>/dev/null | tr -d '\r\n ')
  case "$_dmi_ch_nb" in
    3|4|5|6|7|13|15|16|24)
      echo 1
      return 0
      ;;
  esac
  for _ps in ${SYSFS:-/sys}/class/power_supply/*; do
    [ -f "$_ps/type" ] || continue
    [ "$(cat "$_ps/type" 2>/dev/null)" = "Battery" ] || continue
    [ "$(cat "$_ps/present" 2>/dev/null)" = "0" ] && continue
    [ "$(cat "$_ps/scope" 2>/dev/null)" = "Device" ] && continue
    _ps_name=${_ps##*/}
    _ps_real=$(readlink -f "$_ps" 2>/dev/null || echo "$_ps")
    case "$_ps_name" in
      hid-*|ucsi-*|*controller*|*mouse*|*keyboard*|*headset*|*buds*) continue ;;
    esac
    case "$_ps_real" in
      */usb*|*/hid*|*/bluetooth*|*/input*) continue ;;
    esac
    echo 0
    return 0
  done
  echo 1
}

tapeos_compute_edid_density() {
  if [ "${DENSITY:-auto}" != "auto" ] && [ -n "${DENSITY:-}" ]; then
    case "$DENSITY" in *[!0-9]*) ;; *) echo "$DENSITY"; return 0 ;; esac
  fi
  for _s in /sys/class/drm/card*-*/status; do
    [ -f "$_s" ] || continue
    grep -q '^connected$' "$_s" 2>/dev/null || continue
    _d=$(dirname "$_s")
    _cname=${_d##*/}
    _res=$(head -n1 "$_d/modes" 2>/dev/null | tr -d '\r\n')
    [ -n "$_res" ] || continue
    _w=$(echo "$_res" | cut -d'x' -f1)
    _h=$(echo "$_res" | cut -d'x' -f2)
    case "$_w" in ''|*[!0-9]*) continue ;; esac
    _wcm=0; _hcm=0
    if [ -r "$_d/edid" ]; then
      set -- $(od -An -j21 -N2 -tu1 "$_d/edid" 2>/dev/null)
      _wcm=${1:-0}; _hcm=${2:-0}
    fi
    _dpi=160
    case "$_cname" in
      *eDP*|*LVDS*|*DSI*) _internal=1 ;;
      *) [ "$_wcm" -gt 0 ] && [ "$_wcm" -le 38 ] && _internal=1 || _internal=0 ;;
    esac
    if [ "$_wcm" -ge 15 ] && [ "$_hcm" -ge 9 ]; then
      _ppi=$(( (_w * 254) / (_wcm * 100) ))
      if [ "$_internal" = 1 ]; then
        if   [ "$_ppi" -le 125 ]; then _dpi=140
        elif [ "$_ppi" -le 150 ]; then _dpi=160
        elif [ "$_ppi" -le 180 ]; then _dpi=180
        elif [ "$_ppi" -le 220 ]; then _dpi=220
        elif [ "$_ppi" -le 260 ]; then _dpi=260
        else _dpi=300; fi
      else
        if [ "$_w" -ge 3840 ]; then
          if   [ "$_wcm" -le 56 ]; then _dpi=260
          elif [ "$_wcm" -le 66 ]; then _dpi=240
          elif [ "$_wcm" -le 78 ]; then _dpi=210
          else _dpi=180; fi
        elif [ "$_w" -ge 2560 ]; then
          [ "$_wcm" -le 65 ] && _dpi=180 || _dpi=160
        elif [ "$_w" -le 1366 ]; then
          _dpi=140
        else
          _dpi=160
        fi
      fi
      log "hook: EDID display ${_cname} ${_res} (${_wcm}x${_hcm}cm, ~${_ppi} PPI) -> density $_dpi"
    else
      if   [ "$_w" -le 1366 ]; then _dpi=140
      elif [ "$_w" -le 1920 ]; then [ "${_h:-1080}" -ge 1200 ] && _dpi=170 || _dpi=160
      elif [ "$_w" -le 2560 ]; then _dpi=200
      else _dpi=240; fi
      log "hook: display ${_cname} ${_res} (no physical EDID size) -> density $_dpi"
    fi
    echo "$_dpi"
    return 0
  done
  echo ""
}

tapeos_find_lineout_events() {
  for _ev in /sys/class/input/event*; do
    [ -r "$_ev/device/name" ] || continue
    _enm=$(cat "$_ev/device/name" 2>/dev/null)
    case "$_enm" in
      *"Line Out"*|*"line out"*|*"LINE OUT"*)
        echo "/dev/input/${_ev##*/}"
        ;;
    esac
  done
}

tapeos_stage_ui_and_hw_polish() {
  TAPEOS_NO_BATTERY=$(tapeos_detect_no_battery)
  TAPEOS_HAS_BACKLIGHT=0
  for _bl in /sys/class/backlight/*; do
    [ -e "$_bl" ] && { TAPEOS_HAS_BACKLIGHT=1; break; }
  done
  TAPEOS_HAS_DDCCI=0
  mkdir -p -m 0755 /tmp/tapeos_rt
  for _bin in tapeos_ddcci tapeos_patch_diag tapeos_splash tapeos_lid_open soft_gk tapeos_fp optimize.sh; do
    if [ -f "$T/$_bin" ] && [ ! -f "/tmp/tapeos_rt/$_bin" ]; then
      cp -f "$T/$_bin" "/tmp/tapeos_rt/$_bin" 2>/dev/null && chmod 0755 "/tmp/tapeos_rt/$_bin" 2>/dev/null || true
    fi
  done
  if [ "$TAPEOS_HAS_BACKLIGHT" = 0 ] && [ -x /tmp/tapeos_rt/tapeos_ddcci ]; then
    modprobe -q i2c-dev 2>/dev/null || true
    mdev -s 2>/dev/null || true
    if /tmp/tapeos_rt/tapeos_ddcci --probe >/dev/null 2>&1; then
      TAPEOS_HAS_DDCCI=1
      log "hook: external monitor supports VESA DDC/CI hardware brightness"
    fi
  fi
  TAPEOS_HIDE_BRIGHTNESS=0
  if [ "$TAPEOS_HAS_BACKLIGHT" = 0 ] && [ "$TAPEOS_HAS_DDCCI" = 0 ]; then
    TAPEOS_HIDE_BRIGHTNESS=1
    log "hook: no backlight or DDC/CI monitor detected; hiding Quick Settings brightness slider"
  fi

  # Bind TapeOS bootanimation.zip onto system/product media paths
  if [ -s "$T/display/bootanimation.zip" ]; then
    cp -f "$T/display/bootanimation.zip" /tmp/tapeos_rt/bootanimation.zip 2>/dev/null && \
      chmod 0644 /tmp/tapeos_rt/bootanimation.zip 2>/dev/null || true
    _ba_src=/tmp/tapeos_rt/bootanimation.zip
    [ -s "$_ba_src" ] || _ba_src="$T/display/bootanimation.zip"
    for _ba_dst in /new/product/media/bootanimation.zip \
                   /new/product/media/bootanimation-dark.zip \
                   /new/system/product/media/bootanimation.zip \
                   /new/system/media/bootanimation.zip; do
      [ -f "$_ba_dst" ] && mount --bind "$_ba_src" "$_ba_dst" 2>/dev/null || true
    done
  fi

  # Mask OEM system_ext wallpaper overlays so TapeOS default_wallpaper wins cleanly
  mkdir -p /tmp/empty_ovl
  for _wov in /new/system_ext/overlay/*Wallpaper* /new/system/system_ext/overlay/*Wallpaper*; do
    if [ -d "$_wov" ]; then
      mount --bind /tmp/empty_ovl "$_wov" 2>/dev/null || true
    fi
  done

  # Stage static RRO overlays into /product/overlay (excluding Gesture Navigation & OEM Wallpaper overlays)
  _ov_dir=""
  for _cand_ov in /new/product/overlay /new/system/product/overlay /new/system_ext/overlay; do
    if [ -d "$_cand_ov" ]; then _ov_dir="$_cand_ov"; break; fi
  done
  if [ -n "$_ov_dir" ]; then
    mkdir -p /tmp/poverlay
    if ! grep -q ' /tmp/poverlay ' /proc/mounts 2>/dev/null && \
       mount --bind "$_ov_dir" /tmp/poverlay && \
       mount -t tmpfs -o mode=0755 tmpfs "$_ov_dir"; then
      for _po in /tmp/poverlay/*; do
        [ -e "$_po" ] || continue
        _pn=${_po##*/}
        case "$_pn" in
          NavigationBarModeGestural*|*WallpaperOverlay*) continue ;;
        esac
        { [ -d "$_po" ] && mkdir -p "$_ov_dir/$_pn" || : > "$_ov_dir/$_pn"; } && \
          mount --bind "$_po" "$_ov_dir/$_pn"
      done
    fi
    _ov_list="tapeos-theme-framework.apk tapeos-theme-systemui.apk"
    if [ "$TAPEOS_NO_BATTERY" = 1 ]; then
      _ov_list="$_ov_list tapeos-nobattery-settings.apk tapeos-nobattery-systemui.apk tapeos-nobattery-framework.apk tapeos-nobattery-diagnostics.apk"
    fi
    if [ "$TAPEOS_HIDE_BRIGHTNESS" = 1 ]; then
      _ov_list="$_ov_list tapeos-nobrightness-systemui.apk"
    fi
    _ov_cnt=0
    for _ov_apk in $_ov_list; do
      if [ -s "$T/display/$_ov_apk" ] && cp -f "$T/display/$_ov_apk" "$_ov_dir/$_ov_apk" && \
         chmod 0644 "$_ov_dir/$_ov_apk"; then
        _ov_cnt=$((_ov_cnt + 1))
      fi
    done
    log "hook: staged $_ov_cnt TapeOS RRO overlays into $_ov_dir (no_battery=$TAPEOS_NO_BATTERY hide_brightness=$TAPEOS_HIDE_BRIGHTNESS)"
  fi

  # Patch DiagnosticsPrebuilt.apk in RAM on desktop PCs to hide BatteryCard in OverviewPage
  _diag_apk=/new/product/priv-app/DiagnosticsPrebuilt/DiagnosticsPrebuilt.apk
  if [ "$TAPEOS_NO_BATTERY" = 1 ] && [ -f "$_diag_apk" ] && [ -x /tmp/tapeos_rt/tapeos_patch_diag ]; then
    if /tmp/tapeos_rt/tapeos_patch_diag --diagnostics "$_diag_apk" /tmp/tapeos_rt/DiagnosticsPrebuilt.apk 2>/dev/null; then
      chmod 0644 /tmp/tapeos_rt/DiagnosticsPrebuilt.apk
      if [ ! -f /new/data/misc/tapeos_diag_nobat_v1 ]; then
        rm -f /new/data/dalvik-cache/*/*DiagnosticsPrebuilt* 2>/dev/null || true
      fi
      mount --bind /tmp/tapeos_rt/DiagnosticsPrebuilt.apk "$_diag_apk" && \
        log "hook: patched DiagnosticsPrebuilt.apk (BatteryCard hidden on desktop PC)"
    fi
  elif [ "$TAPEOS_NO_BATTERY" = 0 ] && [ -f /new/data/misc/tapeos_diag_nobat_v1 ]; then
    rm -f /new/data/misc/tapeos_diag_nobat_v1 /new/data/dalvik-cache/*/*DiagnosticsPrebuilt* 2>/dev/null || true
  fi

  # Patch SystemUITitan.apk in RAM when desktop monitor lacks both backlight & DDC/CI
  _titan_apk=/new/system_ext/priv-app/SystemUITitan/SystemUITitan.apk
  if [ "$TAPEOS_HIDE_BRIGHTNESS" = 1 ] && [ -f "$_titan_apk" ] && [ -x /tmp/tapeos_rt/tapeos_patch_diag ]; then
    if /tmp/tapeos_rt/tapeos_patch_diag --hide-titan-brightness "$_titan_apk" /tmp/tapeos_rt/SystemUITitan.apk 2>/dev/null; then
      chmod 0644 /tmp/tapeos_rt/SystemUITitan.apk
      if [ ! -f /new/data/misc/tapeos_titan_nobright_v1 ]; then
        rm -f /new/data/dalvik-cache/*/*SystemUITitan* 2>/dev/null || true
      fi
      mount --bind /tmp/tapeos_rt/SystemUITitan.apk "$_titan_apk" && \
        log "hook: patched SystemUITitan.apk (Quick Settings brightness slider hidden)"
    fi
  elif [ "$TAPEOS_HIDE_BRIGHTNESS" = 0 ] && [ -f /new/data/misc/tapeos_titan_nobright_v1 ]; then
    rm -f /new/data/misc/tapeos_titan_nobright_v1 /new/data/dalvik-cache/*/*SystemUITitan* 2>/dev/null || true
  fi
}

# Detect first-boot locale state before switch_root (default to en-US only if user has never chosen a locale)
TAPEOS_FIRST_LOCALE=0
if [ ! -f /new/data/property/persist.sys.locale ] && [ ! -f /new/data/misc/tapeos_locale_init ]; then
  TAPEOS_FIRST_LOCALE=1
fi
DENSITY=$(tapeos_compute_edid_density)
PI_SUB=""
[ "$T" = "/tapeos/tapeos" ] && PI_SUB="/tapeos"

# TapeOS Free (AOSP / Bliss OS 16 / Android-x86) runtime integration
if [ ! -f /new/vendor/build.prop ] || [ ! -d /new/system/etc/init ]; then
  mkdir -p /new/postinstall 2>/dev/null || true
  if mount --bind /tapeos /new/postinstall 2>/dev/null; then
    mkdir -p -m 0755 /tmp/tapeos_rt
    for _rtb in tapeos_lid_open tapeos_ddcci optimize.sh; do
      if [ -f "$T/$_rtb" ] && cp -f "$T/$_rtb" "/tmp/tapeos_rt/$_rtb" 2>/dev/null && chmod 0755 "/tmp/tapeos_rt/$_rtb" 2>/dev/null; then
        mount --bind "/tmp/tapeos_rt/$_rtb" "/new/postinstall${PI_SUB}/$_rtb" 2>/dev/null || true
      fi
    done
    [ "${POSTINSTALL_RW:-0}" != 1 ] && mount -o remount,bind,ro,nosuid,nodev /new/postinstall 2>/dev/null || true
  fi
  tapeos_stage_ui_and_hw_polish
  if [ -d /new/system/etc/init ]; then
    mkdir -p /tmp/free_sysinit && cp -a /new/system/etc/init/. /tmp/free_sysinit/
    _free_lo_cmds=""
    if [ "$TAPEOS_NO_BATTERY" = 1 ]; then
      for _lo_dev in $(tapeos_find_lineout_events); do
        chmod 000 "$_lo_dev" 2>/dev/null || true
        _free_lo_cmds="${_free_lo_cmds}
    chmod 0000 $_lo_dev"
      done
    fi
    _free_lid_svc=""; _free_lid_start=""
    if [ "${DESKTOP_LID_OPEN:-1}" != 0 ] && [ -x /tmp/tapeos_rt/tapeos_lid_open ] && \
       ! grep -qi 'Lid Switch' /proc/bus/input/devices 2>/dev/null; then
      modprobe -q uinput 2>/dev/null || true
      if [ -c /dev/uinput ] || [ -c /dev/misc/uinput ]; then
        _free_lid_svc="service tapeos_lid_open /postinstall${PI_SUB}/tapeos_lid_open
    user root
    group root input
    seclabel u:r:init:s0
    disabled"
        _free_lid_start="    start tapeos_lid_open"
      fi
    fi
    _free_ddcci_svc=""; _free_ddcci_start=""
    if [ "$TAPEOS_HAS_DDCCI" = 1 ] && [ -x /tmp/tapeos_rt/tapeos_ddcci ]; then
      _free_ddcci_svc="service tapeos_ddcci /postinstall${PI_SUB}/tapeos_ddcci --daemon
    user root
    group root system
    seclabel u:r:init:s0
    disabled"
      _free_ddcci_start="    start tapeos_ddcci"
    fi
    _free_loc_prop=""
    [ "$TAPEOS_FIRST_LOCALE" = 1 ] && _free_loc_prop="    setprop persist.sys.locale en-US
    setprop ro.product.locale en-US"
    _free_den_prop=""
    [ -n "$DENSITY" ] && _free_den_prop="    setprop ro.sf.lcd_density $DENSITY"
    cat > /tmp/free_sysinit/tapeos-free.rc <<FREERC
service tapeos_optimize /system/bin/sh /postinstall${PI_SUB}/optimize.sh
    user root
    group root
    seclabel u:r:init:s0
    oneshot
    disabled

$_free_lid_svc

$_free_ddcci_svc

on early-init
    restorecon_recursive /product/overlay
    restorecon_recursive /system/product/overlay
    setprop ro.tapeos.edition free
    setprop ro.tapeos.no_battery $TAPEOS_NO_BATTERY
    setprop ro.tapeos.hide_brightness $TAPEOS_HIDE_BRIGHTNESS
    setprop ro.tapeos.has_ddcci $TAPEOS_HAS_DDCCI
    setprop net.hostname TapeOS
$_free_loc_prop
$_free_den_prop$_free_lo_cmds
$_free_lid_start

on property:sys.boot_completed=1
$_free_lo_cmds
$_free_ddcci_start
    start tapeos_optimize
FREERC
    mount -t tmpfs -o mode=0755 tmpfs /new/system/etc/init && cp -a /tmp/free_sysinit/. /new/system/etc/init/ || true
  fi
  log "hook: TapeOS Free desktop polish & postinstall firmware active"
  return 0 2>/dev/null || exit 0
fi

tapeos_bind_patches
tapeos_gpu_decide "${GPU_WAIT:-20}"
[ "$GPU_SW" = 1 ] && tapeos_gpu_enable

for _g in /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor; do echo performance > "$_g" 2>/dev/null || true; done
for _e in /sys/devices/system/cpu/cpu*/cpufreq/energy_performance_preference; do echo performance > "$_e" 2>/dev/null || true; done

# 7. Fake bootdisk for boot HAL (RAM copy so boot volume can remount cleanly)
if [ -f "$T/bootdisk.img" ]; then
  _bdi="$T/bootdisk.img"
  [ "${BOOTDISK_RAM:-1}" != 0 ] && mkdir -p /tmp && cp "$T/bootdisk.img" /tmp/bootdisk.img 2>/dev/null && _bdi=/tmp/bootdisk.img
  losetup -P /dev/loop6 "$_bdi" 2>/dev/null; sleep 1; mdev -s 2>/dev/null
  mknod -m 600 /dev/block/loop6 b 7 6 2>/dev/null
  i=1
  for n in misc vbmeta_a vbmeta_b; do
    [ -f "/sys/class/block/loop6p$i/dev" ] || continue
    [ -e "/dev/block/loop6p$i" ] || mknod -m 600 "/dev/block/loop6p$i" b $(tr : ' ' < "/sys/class/block/loop6p$i/dev")
    ln -sf "/dev/block/loop6p$i" "/dev/block/by-name/$n"
    i=$((i+1))
  done
  for b in boot_a boot_b vendor_boot_a vendor_boot_b init_boot_a init_boot_b; do
    ln -sf /dev/block/loop6p1 "/dev/block/by-name/$b"
  done
fi

# Mask SetupWizard and fake crossystem
mkdir -p /tmp/empty_suw
for suw_dir in /new/product/priv-app/*SetupWizard* /new/system_ext/priv-app/*SetupWizard* /new/product/priv-app/*setupwizard* /new/system_ext/priv-app/*setupwizard*; do
  [ -d "$suw_dir" ] && mount --bind /tmp/empty_suw "$suw_dir" 2>/dev/null
done
[ -f "$T/crossystem" ] && [ -f /new/vendor/bin/crossystem ] && {
  mkdir -p -m 0755 /tmp/tapeos_rt
  if cp -f "$T/crossystem" /tmp/tapeos_rt/crossystem 2>/dev/null && chmod 0755 /tmp/tapeos_rt/crossystem 2>/dev/null; then
    mount --bind /tmp/tapeos_rt/crossystem /new/vendor/bin/crossystem
  else
    mount --bind "$T/crossystem" /new/vendor/bin/crossystem
  fi
}

# Stage UI theme, no-battery/no-brightness RROs, DEX patches & DDC/CI probe after GPU/KMS bring-up
tapeos_stage_ui_and_hw_polish

# IIO sensor permissions + desktop Line Out jack exclusion (prevents permanent false headphone icon)
if [ -d /new/vendor/etc/ueventd ] && [ -f /new/vendor/etc/ueventd.rc ]; then
  mkdir -p /tmp/tapeos-ueventd && cp -a /new/vendor/etc/ueventd/. /tmp/tapeos-ueventd/ && {
    {
      printf '%s\n' \
        '/sys/bus/iio/devices/iio:device* in_accel_sampling_frequency 0660 system system' \
        '/sys/bus/iio/devices/iio:device* in_anglvel_sampling_frequency 0660 system system'
      if [ "$TAPEOS_NO_BATTERY" = 1 ]; then
        for _lo_dev in $(tapeos_find_lineout_events); do
          chmod 000 "$_lo_dev" 2>/dev/null || true
          printf '%s 0000 root root\n' "$_lo_dev"
        done
      fi
    } > /tmp/tapeos-ueventd/ueventd.tapeos-sensors.rc
    mount -t tmpfs -o mode=0755,nosuid,nodev tmpfs /new/vendor/etc/ueventd && \
      cp -a /tmp/tapeos-ueventd/. /new/vendor/etc/ueventd/ || true
  }
fi

tapeos_touchpads() {
  awk -v RS= -F'\n' '{
    bus = ""; v = ""; p = ""; name = ""
    for (i = 1; i <= NF; i++) {
      if ($i ~ /^I: /) { n = split($i, a, " "); for (j = 1; j <= n; j++) {
        if (a[j] ~ /^Bus=/) bus = substr(a[j], 5); if (a[j] ~ /^Vendor=/) v = substr(a[j], 8); if (a[j] ~ /^Product=/) p = substr(a[j], 9) } }
      if ($i ~ /^N: Name=/) name = tolower($i)
    }
    if (name ~ /touchpad|trackpad/ && bus != "0003" && v != "" && p != "") print tolower(v) ":" tolower(p)
  }' "${INPUTS:-/proc/bus/input/devices}" 2>/dev/null | sort -u
}

# 8. Mount /postinstall read-only for Android apps and stage /system/etc/init/tapeos.rc
PI_SUB=""
[ "$T" = "/tapeos/tapeos" ] && PI_SUB="/tapeos"
if mount --bind /tapeos /new/postinstall; then
  # Stage runtime daemons & APEX patches in tmpfs (0755, 0:0) so ext4/read-only volumes
  # with restrictive modes or unlabeled xattrs never fail execv/dlopen after switch_root.
  mkdir -p -m 0755 /tmp/tapeos_rt /tmp/tapeos_rt/patched
  for _rtb in soft_gk tapeos_lid_open tapeos_fp tapeos_ddcci apex_patch.sh native_zygote.sh optimize.sh; do
    if [ -f "$T/$_rtb" ] && cp -f "$T/$_rtb" "/tmp/tapeos_rt/$_rtb" 2>/dev/null && chmod 0755 "/tmp/tapeos_rt/$_rtb" 2>/dev/null; then
      mount --bind "/tmp/tapeos_rt/$_rtb" "/new/postinstall${PI_SUB}/$_rtb" 2>/dev/null || true
    fi
  done
  if [ -d "$T/patched" ]; then
    cp -a "$T/patched/." /tmp/tapeos_rt/patched/ 2>/dev/null || true
    chmod 0755 /tmp/tapeos_rt/patched /tmp/tapeos_rt/patched/*.so 2>/dev/null || true
    chmod 0644 /tmp/tapeos_rt/patched/MANIFEST 2>/dev/null || true
    mount --bind /tmp/tapeos_rt/patched "/new/postinstall${PI_SUB}/patched" 2>/dev/null || true
  fi
  if [ "${POSTINSTALL_RW:-0}" != 1 ]; then
    mount -o remount,bind,ro,nosuid,nodev /new/postinstall 2>/dev/null || true
    if [ -d "/new/postinstall${PI_SUB}/logs" ] && mount -t tmpfs -o mode=0700,size=64k,nosuid,nodev,noexec tapeos-logs "/new/postinstall${PI_SUB}/logs" 2>/dev/null; then
      mkdir -m 0700 "/new/postinstall${PI_SUB}/logs/boot-$N" && mount --bind "$L" "/new/postinstall${PI_SUB}/logs/boot-$N" 2>/dev/null || true
    fi
  fi

  mkdir -p /tmp/sysinit && cp -a /new/system/etc/init/. /tmp/sysinit/
  rm -f /tmp/sysinit/gscutil.rc /tmp/sysinit/gscd.rc /tmp/sysinit/timberslide.rc /tmp/sysinit/udsattestation.rc /tmp/sysinit/mmd.rc

  case "${RESOLUTION:-}" in [0-9]*x[0-9]*) WMSIZE=$RESOLUTION ;; *) WMSIZE=reset ;; esac
  [ "${TRUSTY_VM:-0}" = 1 ] && TRUSTYSTOP="# keep Trusty VM" || TRUSTYSTOP="stop trusty_security_protected_vm_launcher"

  # Touchpad low-latency IDC files
  IDCRC=""
  if [ "${TOUCHPAD_FLICK:-1}" != 0 ]; then
    for tp in $(tapeos_touchpads); do
      IDCN=Vendor_${tp%:*}_Product_${tp#*:}.idc
      printf 'device.internal = 1\ntouch.deviceType = touchPad\ngestureProp.Drumroll_Suppression_Enable = 0\ngestureProp.Change_Timeout = 0.02\n' > "$L/$IDCN" && \
      IDCRC="$IDCRC
    copy /postinstall${PI_SUB}/logs/boot-$N/$IDCN /data/system/devices/idc/$IDCN
    chown system system /data/system/devices/idc/$IDCN
    chmod 0644 /data/system/devices/idc/$IDCN"
    done
    [ -n "$IDCRC" ] && IDCRC="    mkdir /data/system 0775 system system
    mkdir /data/system/devices 0775 system system
    mkdir /data/system/devices/idc 0775 system system$IDCRC"
  fi

  # GPU IRQ symlink for i915 power HAL
  TAPEOS_GPU_IRQ_LINK=""
  if ! ls -d /proc/irq/*/xe >/dev/null 2>&1; then
    for _gi in /proc/irq/*/i915; do
      [ -e "$_gi" ] || break
      _gi=${_gi%/i915}; _gi=/proc/irq/${_gi##*/}
      TAPEOS_GPU_IRQ_LINK="on property:init.svc.vendor.set_power_symlinks=stopped
    symlink $_gi /dev/power/irq-by-name/xe"
      break
    done
  fi

  # Desktop PC virtual open Lid Switch (prevents DesktopAudioVolumeService from muting audio on PCs without SW_LID)
  TAPEOS_LID_SERVICE=""
  TAPEOS_LID_START=""
  if [ "${DESKTOP_LID_OPEN:-1}" != 0 ] && [ -s "$T/tapeos_lid_open" ] && \
     ! grep -qi 'Lid Switch' /proc/bus/input/devices 2>/dev/null; then
    modprobe -q uinput 2>/dev/null || true
    if [ -c /dev/uinput ] || [ -c /dev/misc/uinput ]; then
      TAPEOS_LID_SERVICE="service tapeos_lid_open /postinstall${PI_SUB}/tapeos_lid_open
    user root
    group root input
    seclabel u:r:shell:s0
    disabled"
      TAPEOS_LID_START="    start tapeos_lid_open"
      log "hook: desktop PC without Lid Switch detected; enabling virtual open Lid Switch"
    fi
  fi

  # External monitor VESA DDC/CI hardware brightness daemon (only when --probe succeeded)
  TAPEOS_DDCCI_SERVICE=""
  TAPEOS_DDCCI_START=""
  if [ "$TAPEOS_HAS_DDCCI" = 1 ] && [ -x /tmp/tapeos_rt/tapeos_ddcci ]; then
    TAPEOS_DDCCI_SERVICE="service tapeos_ddcci /postinstall${PI_SUB}/tapeos_ddcci --daemon
    user root
    group root system
    seclabel u:r:shell:s0
    disabled"
    TAPEOS_DDCCI_START="    start tapeos_ddcci"
  fi

  # Desktop PC No-Battery & Theme properties + SELinux restorecon on /product/overlay
  TAPEOS_OVERLAY_RESTORECON="    restorecon_recursive /product/overlay"
  TAPEOS_NOBATTERY_PROP="    setprop ro.tapeos.no_battery $TAPEOS_NO_BATTERY
    setprop ro.tapeos.hide_brightness $TAPEOS_HIDE_BRIGHTNESS
    setprop ro.tapeos.has_ddcci $TAPEOS_HAS_DDCCI
    setprop ro.tapeos.edition full
    setprop net.hostname TapeOS"
  [ "$TAPEOS_FIRST_LOCALE" = 1 ] && TAPEOS_NOBATTERY_PROP="$TAPEOS_NOBATTERY_PROP
    setprop persist.sys.locale en-US"
  TAPEOS_NOBATTERY_BOOT_CMD=""
  if [ "$TAPEOS_NO_BATTERY" = 1 ]; then
    TAPEOS_NOBATTERY_BOOT_CMD="settings put --user 0 secure icon_blacklist battery; settings put --user 10 secure icon_blacklist battery; settings put secure icon_blacklist battery; settings put --user 0 system status_bar_show_battery_percent 0; settings put --user 10 system status_bar_show_battery_percent 0; "
    for _lo_dev in $(tapeos_find_lineout_events); do
      TAPEOS_NOBATTERY_PROP="$TAPEOS_NOBATTERY_PROP
    chmod 0000 $_lo_dev"
    done
    if [ -f /new/system_ext/etc/init/lowbatteryalert.rc ]; then
      : > /tmp/empty_lowbat.rc && mount --bind /tmp/empty_lowbat.rc /new/system_ext/etc/init/lowbatteryalert.rc 2>/dev/null || true
    fi
  fi

  cat > /tmp/sysinit/tapeos.rc <<RC
service tapeos_crashlog /system/bin/logcat -b crash -v threadtime -f /postinstall${PI_SUB}/logs/boot-$N/crash.txt
    user root
    group root log
    seclabel u:r:shell:s0

service tapeos_skip_setup /system/bin/sh -c "sleep 1; ${TAPEOS_NOBATTERY_BOOT_CMD}settings put global device_name TapeOS; settings put --user 0 secure bluetooth_name TapeOS; settings put --user 10 secure bluetooth_name TapeOS; settings put --user 0 secure navigation_mode 0; settings put --user 10 secure navigation_mode 0; settings put --user 0 system accelerometer_rotation 0; settings put --user 10 system accelerometer_rotation 0; settings put --user 0 secure user_setup_complete 1; settings put --user 10 secure user_setup_complete 1; settings put secure user_setup_complete 1; settings put global device_provisioned 1; settings put global setup_wizard_has_run 1; settings put global force_resizable_activities 1; settings put global enable_freeform_support 1; settings put global ota_disable_automatic_update 1; settings put global auto_system_update 0; setprop ro.setupwizard.mode DISABLED; am start --user 10 -a android.intent.action.MAIN -c android.intent.category.HOME 2>/dev/null; am start -n com.google.android.apps.nexuslauncher/.NexusLauncherActivity -a android.intent.action.MAIN -c android.intent.category.HOME 2>/dev/null"
    user root
    group root
    seclabel u:r:shell:s0
    oneshot

service tapeos_optimize /system/bin/sh /postinstall${PI_SUB}/optimize.sh
    user root
    group root
    seclabel u:r:shell:s0
    oneshot

service tapeos_nativezygote /system/bin/sh /postinstall${PI_SUB}/native_zygote.sh $N
    user root
    group root
    seclabel u:r:shell:s0
    oneshot
    disabled

service tapeos_wmsize /system/bin/wm size $WMSIZE
    user root
    group root
    seclabel u:r:shell:s0
    oneshot
    disabled

service tapeos_soft_gk /postinstall${PI_SUB}/soft_gk
    class hal
    user system
    group system
    seclabel u:r:hal_gatekeeper_default:s0
    interface aidl android.hardware.gatekeeper.IGatekeeper/default

service tapeos_ksu /system/bin/sh /postinstall${PI_SUB}/ksu/install.sh $N ${KSU_MANAGER:-1}
    user root
    group root
    seclabel u:r:shell:s0
    oneshot
    disabled

$TAPEOS_LID_SERVICE

$TAPEOS_DDCCI_SERVICE

on early-init
    restorecon_recursive /dev/input
    restorecon_recursive /dev/dri
    restorecon_recursive /dev/snd
$TAPEOS_OVERLAY_RESTORECON
    setprop ro.boot.hypervisor.vm.supported 1
    setprop sys.use_memfd true
    setprop sys.tapeos_dri_fixed 1
$TAPEOS_LID_START
$TAPEOS_NOBATTERY_PROP

on property:sys.tapeos_dri_fixed=1
    restart vendor.drm-widevine-hal

$TAPEOS_GPU_IRQ_LINK

on init && property:trusty.security_vm.enabled=1
    setprop desktop.security_vm.vm_image /system_ext/etc/vm/trusty_vm/desktop_trusty_ext_boot_signed.elf
    setprop trusty.security_vm.vm_cid 200
    setprop trusty.security_vm.nonsecure_vm_ready 1
    setprop ro.hardware.trusty_ipc_dev.gatekeeper VSOCK:200:0
    setprop storageproxyd_system.trusty_ipc_dev VSOCK:200:0

on early-fs
    start trusty_security_protected_vm_launcher

on post-fs
    start tapeos_crashlog

on post-fs-data
    start tapeos_crashlog
    start tapeos_ksu
$IDCRC

on boot
    setprop persist.zygote.zygote_next.start_on_boot false
    start tapeos_nativezygote

on property:sys.boot_completed=1
    write /sys/accessibility/speakup/synth none
    $TRUSTYSTOP
    start tapeos_skip_setup
    start tapeos_optimize
    start tapeos_wmsize
    start tapeos_ksu
$TAPEOS_DDCCI_START
RC

  if [ -f "$T/apex_patch.sh" ] && [ -f /tmp/sysinit/hw/init.rc ] && \
     [ "$(grep -c '^    wait_for_prop apexd.status activated$' /tmp/sysinit/hw/init.rc)" = 1 ]; then
    sed -i "s#^    wait_for_prop apexd.status activated\$#&\n    exec u:r:shell:s0 root root -- /system/bin/sh /postinstall${PI_SUB}/apex_patch.sh#" /tmp/sysinit/hw/init.rc
  fi

  mount -t tmpfs -o mode=0755 tmpfs /new/system/etc/init && cp -a /tmp/sysinit/. /new/system/etc/init/ && \
    log "hook: TapeOS init overlay active"
fi

# 9. Dynamic EDID PPI UI density, neutral TapeOS marketname (preserving certified ro.product.model for Play Store), & GPU properties
DENSITY=$(tapeos_compute_edid_density)
case "${DENSITY:-}" in ''|*[!0-9]*) DENSITY="" ;; esac
DEVICE_NAME=${DEVICE_NAME:-TapeOS}

DROP='^ro.boot.hypervisor.protected_vm.supported=|^ro.surface_flinger.has_wide_color_display=|^ro.surface_flinger.has_HDR_display=|^ro.vendor.hwc.drm.min_refresh_rate=|^log.tag.drmhwc=|^persist.log.tag.drmhwc=|^ro.product.marketname=|^ro.product.vendor.marketname='
[ "$GPU_SW" = 1 ] && DROP="$DROP|^ro.surface_flinger.supports_background_blur=|^persist.sys.sf.disable_blurs=|^ro.launcher.blur.appLaunch=|^ro.vendor.hwc.use_overlay_planes=|^vendor.hwc.drm.use_overlay_planes=|^vendor.hwc.drm.scale_with_gpu=|^vendor.hwc.drm.enable_color_pipeline=|^vendor.hwc.drm.force_color_mode=|^vendor.hwc.drm.persistent_hdr=|^vendor.hwc.drm.use_log_gamma_lut=|^vendor.hwc.use_log_gamma_lut=|^ro.hwui.use_vulkan=|^ro.surface_flinger.default_composition_pixel_format=|^debug.renderengine.backend=|^debug.renderengine.graphite=|^debug.renderengine.graphite_desktop_optin=|^debug.renderengine.vulkan=|^ro.hwui.render_ahead=|^ro.surface_flinger.max_frame_buffer_acquired_buffers=|^debug.sf.enable_gl_backpressure="
[ -n "$DENSITY" ] && DROP="$DROP|^ro.sf.lcd_density="
[ "$TAPEOS_FIRST_LOCALE" = 1 ] && DROP="$DROP|^ro.product.locale="

{
  grep -v -E "$DROP" /new/vendor/build.prop
  echo "ro.surface_flinger.has_wide_color_display=false"
  echo "ro.surface_flinger.has_HDR_display=false"
  echo "log.tag.drmhwc=WARN"
  echo "persist.log.tag.drmhwc=WARN"
  echo "log.tag.touchpad-inhibitor=ERROR"
  if [ "$GPU_SW" = 1 ]; then
    echo "ro.surface_flinger.supports_background_blur=0"
    if [ "${GPU_HW_VK:-0}" = 1 ]; then
      echo "ro.tapeos.software_rendering=0"
    else
      echo "ro.tapeos.software_rendering=1"
    fi
    echo "persist.sys.sf.disable_blurs=1"
    echo "ro.launcher.blur.appLaunch=0"
    echo "vendor.hwc.drm.enable_color_pipeline=false"
    echo "vendor.hwc.drm.force_color_mode=7"
    echo "vendor.hwc.drm.persistent_hdr=false"
    echo "vendor.hwc.drm.use_log_gamma_lut=false"
    echo "vendor.hwc.use_log_gamma_lut=false"
    echo "ro.surface_flinger.default_composition_pixel_format=2"
    if [ "${GPU_VK_NATIVE:-0}" = 1 ]; then
      # Hardware Vulkan GPU with native SkiaVk (NVIDIA NVK): zero-copy KMS scanout + hardware cursor + triple-buffering
      echo "ro.vendor.hwc.use_overlay_planes=true"
      echo "ro.hwui.use_vulkan=true"
      echo "debug.renderengine.backend=skiavkthreaded"
      echo "debug.renderengine.graphite=false"
      echo "debug.renderengine.graphite_desktop_optin=false"
      echo "debug.renderengine.vulkan=true"
      echo "ro.surface_flinger.max_frame_buffer_acquired_buffers=3"
      echo "debug.sf.rounded_corner_opaque_optimization=true"
    else
      if tapeos_gpu_cards 2>/dev/null | grep -qE " (i915|xe|nouveau)$"; then
        echo "ro.vendor.hwc.use_overlay_planes=true"
        echo "vendor.hwc.drm.use_overlay_planes=0"
      else
        echo "ro.vendor.hwc.use_overlay_planes=false"
        echo "vendor.hwc.drm.use_overlay_planes=0"
        echo "vendor.hwc.drm.scale_with_gpu=1"
      fi
      echo "ro.hwui.use_vulkan=false"
      echo "debug.renderengine.backend=skiaglthreaded"
      echo "debug.renderengine.graphite=false"
      echo "debug.renderengine.graphite_desktop_optin=false"
      echo "debug.renderengine.vulkan=false"
      echo "ro.hwui.render_ahead=0"
      echo "ro.surface_flinger.max_frame_buffer_acquired_buffers=2"
      echo "debug.sf.enable_gl_backpressure=0"
      echo "debug.sf.rounded_corner_opaque_optimization=true"
    fi
  fi
  [ -n "$DENSITY" ] && echo "ro.sf.lcd_density=$DENSITY"
  [ "$TAPEOS_FIRST_LOCALE" = 1 ] && echo "ro.product.locale=en-US"
  echo "ro.product.marketname=$DEVICE_NAME"
  echo "ro.product.vendor.marketname=$DEVICE_NAME"
} > /tmp/vendor.build.prop && mount --bind /tmp/vendor.build.prop /new/vendor/build.prop

# 10. AMD CPU native bridge switch (Houdini -> Berberis libndk_translation.so)
if grep -q 'AuthenticAMD' /proc/cpuinfo 2>/dev/null && [ -f /new/system/lib64/libndk_translation.so ]; then
  _nb_i=0
  for _nb_f in /new/system/build.prop /new/system/etc/prop.default /new/system_ext/etc/build.prop /new/product/etc/build.prop /new/vendor/default.prop /new/vendor/build.prop /new/odm/etc/build.prop; do
    if [ -f "$_nb_f" ] && grep -q '^ro\.dalvik\.vm\.native\.bridge=libhoudini\.so$' "$_nb_f" 2>/dev/null; then
      _nb_i=$((_nb_i + 1))
      sed 's/^ro\.dalvik\.vm\.native\.bridge=libhoudini\.so$/ro.dalvik.vm.native.bridge=libndk_translation.so/' "$_nb_f" > "/tmp/nb_prop_${_nb_i}.prop" && \
        mount --bind "/tmp/nb_prop_${_nb_i}.prop" "$_nb_f"
    fi
  done
fi

# 11. USB camera fallbacks on non-Intel GPUs (disable Intel VA-API JPEG & Vulkan stream manipulators)
if [ "$GPU_SW" = 1 ] && [ -f /new/vendor/etc/camera/internal_usb_camera_info.txtpb ]; then
  sed 's/^use_hardware_jpeg_decoder: true$/use_hardware_jpeg_decoder: false/' /new/vendor/etc/camera/internal_usb_camera_info.txtpb > /tmp/internal_usb_camera_info.txtpb && \
    mount --bind /tmp/internal_usb_camera_info.txtpb /new/vendor/etc/camera/internal_usb_camera_info.txtpb
fi
if [ "$GPU_SW" = 1 ] && [ -f /new/vendor/etc/camera/effect_config_usb.json ]; then
  printf '{\n    "stream_manipulators": []\n}\n' > /tmp/effect_config_usb.json && \
    mount --bind /tmp/effect_config_usb.json /new/vendor/etc/camera/effect_config_usb.json
fi

# 12. Software KeyMint / Gatekeeper & VINTF overrides for PCs without GSC chip
R=/new/system_ext/etc/init/desktop-trusty_security_vm_launcher.rc
[ -f "$R" ] && sed 's/^    start trusty_security_vm_launcher$/    # plain launcher disabled/' "$R" > /tmp/vm_launcher.rc && mount --bind /tmp/vm_launcher.rc "$R"

tapeos_bind_patches
[ -f "$T/system_ext_manifest.xml" ] && [ -f /new/system_ext/etc/vintf/manifest.xml ] && \
  mount --bind "$T/system_ext_manifest.xml" /new/system_ext/etc/vintf/manifest.xml

if [ -d /new/vendor/apex ]; then
  mkdir -p /tmp/vapex && mount --bind /new/vendor/apex /tmp/vapex && \
    mount -t tmpfs -o mode=0755 tmpfs /new/vendor/apex && \
    for f in /tmp/vapex/*; do
      n=${f##*/}
      case "$n" in com.android.hardware.keymint.strongbox.desktop.apex) continue ;; esac
      touch "/new/vendor/apex/$n" && mount --bind "$f" "/new/vendor/apex/$n"
    done
fi

W=/new/vendor/etc/vintf/manifest/android.hardware.weaver-service.android-desktop.xml
[ -f "$W" ] && echo '<manifest version="9.0" type="device"/>' > /tmp/weaver.xml && mount --bind /tmp/weaver.xml "$W"

SK=/new/vendor/etc/vintf/manifest/android.hardware.security.secretkeeper.trusty.xml
if [ -f "$SK" ]; then
  echo '<manifest version="9.0" type="device"/>' > /tmp/secretkeeper.xml && mount --bind /tmp/secretkeeper.xml "$SK"
  : > /tmp/empty.rc
  [ -f /new/vendor/etc/init/android.hardware.security.secretkeeper.trusty.desktop.rc ] && \
    mount --bind /tmp/empty.rc /new/vendor/etc/init/android.hardware.security.secretkeeper.trusty.desktop.rc
fi

# Strip hardcoded laptop RAPL power limits across all OEM recoveries (ruby, lapis, moonstone, mica, quartz, fatcat)
for LR in /new/vendor/etc/init/init.*.rc; do
  [ -f "$LR" ] || continue
  case "$(basename "$LR")" in init.lapis.rc|init.moonstone.rc|init.ruby.rc|init.mica.rc|init.quartz.rc|init.fatcat.rc) ;; *) continue ;; esac
  _lr_tmp=/tmp/$(basename "$LR")
  grep -v -E '^[[:space:]]*write[[:space:]]+/sys/(class/powercap/[^[:space:]]+/constraint_[0-9]+_(power_limit_uw|time_window_us)|devices/[^[:space:]]+/tcc_offset_degree_celsius)[[:space:]]' "$LR" > "$_lr_tmp" || true
  ! cmp -s "$LR" "$_lr_tmp" && mount --bind "$_lr_tmp" "$LR" || true
done

GK=/new/vendor/etc/vintf/manifest/android.hardware.gatekeeper-service.trusty.xml
: > /tmp/empty.rc
[ -f /new/vendor/etc/init/android.hardware.gatekeeper-service.trusty.rc ] && \
  mount --bind /tmp/empty.rc /new/vendor/etc/init/android.hardware.gatekeeper-service.trusty.rc
if [ ! -x "$T/soft_gk" ] && [ -f "$GK" ]; then
  echo '<manifest version="9.0" type="device"/>' > /tmp/gatekeeper.xml && mount --bind /tmp/gatekeeper.xml "$GK"
fi

# 13. Hide USB boot drive from Android vold & skip duplicate userdata wait in fstab
F=/new/vendor/etc/fstab.android-desktop
if [ -f "$F" ]; then
  VOLD_OK=0
  if [ -n "${DEV:-}" ]; then
    _bname=${DEV##*/}
    _bsys=$(readlink -f "/sys/class/block/$_bname" 2>/dev/null || true)
    [ -f "$_bsys/partition" ] && _bsys=${_bsys%/*}
    case "$_bsys" in
      */usb*)
        mkdir -p /dev/tapeos-vold-exclude && mount --bind /dev/tapeos-vold-exclude "$_bsys" 2>/dev/null && VOLD_OK=1
        ;;
      *) VOLD_OK=1 ;;
    esac
  fi
  if [ "$VOLD_OK" = 1 ]; then
    sed 's#^/dev/block/by-name/userdata[[:space:]][[:space:]]*#LABEL=tapeos-data-mounted #' "$F" > /tmp/fstab.android-desktop
  else
    sed -e '/voldmanaged=usb/d' -e 's#^/dev/block/by-name/userdata[[:space:]][[:space:]]*#LABEL=tapeos-data-mounted #' "$F" > /tmp/fstab.android-desktop
  fi
  mount --bind /tmp/fstab.android-desktop "$F" 2>/dev/null || true
fi

# 14. Dynamic ALSA sound card configuration (laptops, SoundWire/SOF, and desktop motherboards with dGPU HDMI)
tapeos_audio_card() {
  _as=${ASOUND:-/proc/asound}
  for _n in $(sed -n 's/^ *\([0-9][0-9]*\) \[.*/\1/p' "$_as/cards" 2>/dev/null); do
    if cat "$_as/card$_n"/codec#* 2>/dev/null | grep '^Codec:' | grep -q -v -i -E 'hdmi|displayport'; then
      grep "^ *$_n \[" "$_as/cards"; return 0
    fi
  done
  grep '\[' "$_as/cards" 2>/dev/null | grep -v -i -E 'hdmi|nvidia|HDA ATI|radeon' | head -n 1
}

A=/new/vendor/etc/audio
if [ -d "$A" ] && [ -f "$T/audio/hda-pch/audio_config.xml" ]; then
  CARD=$(tapeos_audio_card)
  CID=$(echo "$CARD" | sed -n 's/^ *[0-9]* \[\([^] ]*\) *\].*/\1/p')
  CNAME=$(echo "$CARD" | sed -n 's/.* - //p')
  # If a dedicated GPU HDMI card grabbed the clean slot first leaving e.g. PCH_1, unbind HDMI and re-probe internal audio
  case "$CID" in *[!A-Za-z0-9]*)
    CNO=$(echo "$CARD" | sed -n 's/^ *\([0-9][0-9]*\) \[.*/\1/p')
    BCNO=""
    for _cn in $(sed -n 's/^ *\([0-9][0-9]*\) \[.*/\1/p' /proc/asound/cards 2>/dev/null); do
      [ "$_cn" = "$CNO" ] && continue
      if grep -h '^Codec:' /proc/asound/card$_cn/codec#* 2>/dev/null | grep -qiE 'HDMI|DisplayPort'; then BCNO=$_cn; break; fi
    done
    D=/sys/bus/pci/drivers/snd_hda_intel
    MDEV=$(readlink -f /sys/class/sound/card$CNO/device 2>/dev/null); MDEV=${MDEV##*/}
    BDEV=$(readlink -f /sys/class/sound/card$BCNO/device 2>/dev/null); BDEV=${BDEV##*/}
    if [ -n "$BCNO" ] && [ -d "$D/$MDEV" ] && [ -d "$D/$BDEV" ] && \
       echo "$BDEV" > "$D/unbind" && echo "$MDEV" > "$D/unbind" && echo "$MDEV" > "$D/bind"; then
      CARD=""
      _try=0
      while [ -z "$CARD" ] && [ "$_try" -lt 20 ]; do
        CARD=$(tapeos_audio_card)
        [ -n "$CARD" ] || sleep 0.1
        _try=$((_try + 1))
      done
      CID=$(echo "$CARD" | sed -n 's/^ *[0-9]* \[\([^] ]*\) *\].*/\1/p')
      CNAME=$(echo "$CARD" | sed -n 's/.* - //p')
      if [ -n "$CID" ]; then
        mkdir -p /dev/snd; rm -f /dev/snd/*
        for _snd in /sys/class/sound/*; do
          [ -r "$_snd/dev" ] || continue
          _snd_name=${_snd##*/}
          case "$_snd_name" in card[0-9]*) continue ;; esac
          _snd_dev=$(cat "$_snd/dev")
          mknod -m 0660 "/dev/snd/$_snd_name" c "${_snd_dev%:*}" "${_snd_dev#*:}" 2>/dev/null || true
        done
        log "hook: unbound GPU HDMI audio; internal audio card is '$CARD'"
      fi
    fi
    ;;
  esac
  if [ -n "$CID" ]; then
    mkdir -p /tmp/tapeos-audio
    AC=tapeos-audio
    if [ -f "$T/audio/gen_config.sh" ] && AMSG=$(sh "$T/audio/gen_config.sh" "$T/audio/hda-pch" "$T/audio/audio_default.xml" /tmp/tapeos-audio "$AC" "$CID" "$CNAME" 2>&1); then
      log "hook: audio $AMSG"
      ASRC=/tmp/tapeos-audio/$AC; ADEF=/tmp/tapeos-audio/audio_default.xml
    else
      rm -rf "/tmp/tapeos-audio/$AC"; cp -r "$T/audio/hda-pch" "/tmp/tapeos-audio/$AC"
      sed -i "s/HDA Intel PCH/$CNAME/g; s/PCH/$CID/g" "/tmp/tapeos-audio/$AC"/*.xml
      sed "s/<soundcard>PCH/<soundcard>$CID/; s#hda-pch#$AC#" "$T/audio/audio_default.xml" > /tmp/tapeos-audio/audio_default.xml
      ASRC=/tmp/tapeos-audio/$AC; ADEF=/tmp/tapeos-audio/audio_default.xml
    fi
    mkdir -p /tmp/vaudio && mount --bind "$A" /tmp/vaudio && mount -t tmpfs -o mode=0755 tmpfs "$A" && \
      for f in /tmp/vaudio/*; do n=${f##*/}; { [ -d "$f" ] && mkdir -p "$A/$n" || touch "$A/$n"; } && mount --bind "$f" "$A/$n"; done && \
      mkdir -p "$A/$AC" && cp -r "$ASRC/." "$A/$AC/" && \
      mount --bind "$ADEF" /new/vendor/etc/data/hal_configs/audio_default.xml && \
      log "hook: audio config active for card '$CID' ($CNAME)"
  fi
fi

: > /tmp/empty.rc
for _rc in /new/system_ext/etc/init/apgetty.rc \
           /new/vendor/etc/init/hal_desktop_charge_control_default.rc \
           /new/vendor/etc/init/suspend_notification_service.rc \
           /new/vendor/etc/init/suspend_diagnostics.rc; do
  [ -f "$_rc" ] && mount --bind /tmp/empty.rc "$_rc" 2>/dev/null || true
done
[ "$GPU_SW" = 1 ] && [ -f /new/vendor/etc/init/powertool.rc ] && mount --bind /tmp/empty.rc /new/vendor/etc/init/powertool.rc 2>/dev/null || true
