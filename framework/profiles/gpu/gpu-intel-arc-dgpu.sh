# Profile: gpu-intel-arc-dgpu (Intel Arc Alchemist A380/A580/A750/A770 & Battlemage B570/B580 Discrete GPUs)
case "${1:-load}" in
  modopts)
    prof_opt i915 modeset=1 enable_guc=3
    prof_opt xe enable_psr=0 ;;
  load)
    prof_load mei mei_me mei_gsc mei_gsc_proxy mei_hdcp mei_pxp \
              pmt_class pmt_telemetry pmt_crashlog \
              drm_gpuvm drm_exec drm_buddy drm_ttm_helper drm_display_helper \
              xe i915 ;;
esac
