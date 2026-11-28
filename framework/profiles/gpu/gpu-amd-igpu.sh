# Profile: gpu-amd-igpu (AMD Ryzen Vega / RDNA2 / RDNA3 / RDNA3.5 Strix Point & Strix Halo APUs + Ryzen AI XDNA NPU)
case "${1:-load}" in
  modopts)
    prof_opt amdgpu modeset=1 dc=1 ;;
  load)
    prof_load drm_exec drm_suballoc_helper drm_ttm_helper drm_buddy drm_display_helper i2c_algo_bit \
              video amdgpu amdxdna ;;
esac
