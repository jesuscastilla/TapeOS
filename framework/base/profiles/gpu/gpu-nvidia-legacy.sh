# Profile: gpu-nvidia-legacy (Legacy NVIDIA GeForce 6/7/8/9/200/300/400/500/600/700 NV4x/Tesla/Fermi/Kepler)
case "${1:-load}" in
  modopts)
    prof_opt nouveau modeset=1 atomic=1 ;;
  load)
    prof_load mxm_wmi wmi drm_gpuvm drm_exec drm_ttm_helper drm_display_helper i2c_algo_bit \
              video nouveau ;;
esac
