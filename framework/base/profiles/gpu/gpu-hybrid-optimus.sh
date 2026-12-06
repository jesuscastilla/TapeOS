# Profile: gpu-hybrid-optimus (Hybrid Gaming Laptops: Intel/AMD iGPU + NVIDIA dGPU Optimus / Advanced Optimus / MUX)
case "${1:-load}" in
  modopts)
    prof_opt nouveau modeset=1 atomic=1 runpm=1 ;;
  load)
    prof_load nvidia_wmi_ec_backlight mxm_wmi video i915 xe amdgpu nouveau ;;
esac
