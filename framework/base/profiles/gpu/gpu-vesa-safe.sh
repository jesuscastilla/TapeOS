# Profile: gpu-vesa-safe (Safe Mode / VESA / UEFI GOP SimpleDRM: blacklists hardware KMS drivers)
case "${1:-load}" in
  modopts)
    prof_blacklist i915 xe amdgpu radeon nouveau gma500_gfx ;;
esac
