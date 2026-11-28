# Profile: gpu-intel-gma500 (Legacy Intel Atom Poulsbo / Cedarview / Oaktrail / Medfield Netbooks)
case "${1:-load}" in
  load)
    prof_load video i2c_algo_bit drm_kms_helper gma500_gfx ;;
esac
