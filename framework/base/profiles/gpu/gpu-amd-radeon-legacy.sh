# Profile: gpu-amd-radeon-legacy (Legacy ATI/AMD Radeon R100..R700 & HD 2000/3000/4000/5000/6000 TeraScale)
case "${1:-load}" in
  modopts)
    prof_opt radeon modeset=1 ;;
  load)
    prof_load drm_ttm_helper drm_suballoc_helper drm_display_helper i2c_algo_bit video radeon ;;
esac
