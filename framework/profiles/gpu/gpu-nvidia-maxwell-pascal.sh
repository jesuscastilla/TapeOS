# Profile: gpu-nvidia-maxwell-pascal (NVIDIA GeForce GTX 750 / GTX 900 Maxwell & GTX 1000 Pascal + NVK Vulkan)
case "${1:-load}" in
  modopts)
    prof_opt nouveau modeset=1 atomic=1 tapeos_cap_1080p=0 pstate=1 ;;
  load)
    prof_load mxm_wmi wmi drm_gpuvm drm_exec drm_ttm_helper drm_display_helper i2c_algo_bit \
              video nouveau ;;
  post)
    # Boost Maxwell (e.g. GTX 750 / GTX 970 GM204) out of low boot clocks (07) when pstate=1 is exposed
    for _ps in ${TAPEOS_SYSFS_ROOT:-/sys}/kernel/debug/dri/*/pstate; do
      [ -w "$_ps" ] || continue
      _hi=$(awk '/^[0-9a-f][0-9a-f]:/ { sub(/:/, "", $1); last=$1 } END { print last }' "$_ps" 2>/dev/null)
      [ -n "$_hi" ] && echo "$_hi" > "$_ps" 2>/dev/null && prof_log "nouveau pstate boosted to $_hi" || true
    done ;;
esac
