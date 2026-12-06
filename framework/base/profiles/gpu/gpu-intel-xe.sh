# Profile: gpu-intel-xe (Intel Core Ultra Meteor Lake, Lunar Lake Xe2, Arrow Lake, Panther Lake + AI Boost NPU)
case "${1:-load}" in
  modopts)
    # PSR2 selective fetch causes FIFO underruns on several Lunar/Meteor Lake eDP panels; disable PSR safely
    prof_opt xe enable_psr=0 ;;
  load)
    prof_load mei mei_me mei_gsc mei_gsc_proxy mei_hdcp mei_pxp \
              drm_gpuvm drm_gpusvm drm_exec drm_buddy drm_suballoc_helper drm_ttm_helper drm_display_helper \
              video xe intel_vpu ;;
esac
