# Profile: gpu-intel-i915-gen9plus (Intel 6th Gen Skylake .. 13th/14th Gen Raptor Lake UHD / Iris Plus / Iris Xe)
case "${1:-load}" in
  modopts)
    prof_opt i915 modeset=1 enable_guc=2 fastboot=1 ;;
  load)
    prof_load mei mei_me mei_hdcp mei_pxp drm_buddy drm_display_helper i2c_algo_bit video i915 ;;
esac
