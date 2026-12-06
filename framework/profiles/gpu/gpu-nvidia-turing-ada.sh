# Profile: gpu-nvidia-turing-ada (NVIDIA GeForce GTX 16xx & RTX 2000/3000/4000 Turing/Ampere/Ada with GSP + NVK Vulkan)
case "${1:-load}" in
  modopts)
    prof_opt nouveau modeset=1 atomic=1 tapeos_cap_1080p=0 config=NvGspRm=1 ;;
  load)
    prof_load mxm_wmi wmi i2c_nvidia_gpu typec_nvidia drm_gpuvm drm_exec drm_ttm_helper drm_display_helper \
              i2c_algo_bit video nouveau ;;
esac
