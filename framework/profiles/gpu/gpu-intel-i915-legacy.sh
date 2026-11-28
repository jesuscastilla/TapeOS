# Profile: gpu-intel-i915-legacy (Intel GMA Gen3/4, Ironlake, Sandy Bridge, Ivy Bridge, Haswell, Broadwell, Atom)
case "${1:-load}" in
  modopts)
    # Disable PSR and FBC on older panels to prevent FIFO underruns and flickering
    prof_opt i915 modeset=1 enable_psr=0 enable_fbc=0 fastboot=1 ;;
  load)
    prof_load intel_gtt drm_buddy drm_display_helper i2c_algo_bit video i915 ;;
esac
