# Profile: gpu-nvidia-maxwell-pascal (NVIDIA GeForce GTX 750 / GTX 900 Maxwell & GTX 1000 Pascal + NVK Vulkan)
case "${1:-load}" in
  modopts)
    prof_opt nouveau modeset=1 atomic=1 ;;
  load)
    prof_load mxm_wmi wmi drm_gpuvm drm_exec drm_ttm_helper drm_display_helper i2c_algo_bit \
              video nouveau ;;
esac
