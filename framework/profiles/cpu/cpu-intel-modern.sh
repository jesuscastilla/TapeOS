# Profile: cpu-intel-modern (Intel 6th Gen Skylake .. 15th/16th Gen Arrow/Lunar/Panther Lake)
case "${1:-load}" in
  early)
    prof_load crc32c_intel aesni_intel ghash_clmulni_intel sha256_ssse3 ;;
  load)
    prof_load coretemp x86_pkg_temp_thermal intel_pch_thermal \
              intel_pmc_core intel_rapl_common intel_rapl_msr \
              int3400_thermal int3403_thermal processor_thermal_device_pci \
              intel_vsec pmt_class pmt_telemetry ;;
esac
