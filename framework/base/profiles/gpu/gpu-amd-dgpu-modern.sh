# Profile: gpu-amd-dgpu-modern (AMD Radeon RX 400/500 Polaris, Vega, RX 5000/6000/7000/9000 RDNA1..RDNA4)
case "${1:-load}" in
  modopts)
    prof_blacklist radeon
    prof_opt amdgpu modeset=1 dc=1 ;;
  load)
    prof_load drm_exec drm_suballoc_helper drm_ttm_helper drm_buddy drm_display_helper i2c_algo_bit \
              video amdgpu ;;
esac
