# Profile: gpu-amd-gcn-si-cik (AMD Radeon HD 7000/8000 & R7/R9 200/300 GCN 1.0 Southern Islands & GCN 1.1 Sea Islands)
# Switches GCN 1.0/1.1 cards from legacy radeon to amdgpu so RADV Vulkan works natively!
case "${1:-load}" in
  modopts)
    prof_blacklist radeon
    prof_opt radeon si_support=0 cik_support=0
    prof_opt amdgpu si_support=1 cik_support=1 modeset=1 dc=1 ;;
  load)
    prof_load drm_exec drm_suballoc_helper drm_ttm_helper drm_buddy drm_display_helper i2c_algo_bit \
              video amdgpu ;;
esac
