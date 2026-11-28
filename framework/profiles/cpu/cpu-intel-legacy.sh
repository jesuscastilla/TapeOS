# Profile: cpu-intel-legacy (Pentium 4 / Core 2 Duo / Atom / Nehalem / Sandy & Ivy Bridge / Haswell)
case "${1:-load}" in
  early)
    prof_load crc32c_intel aesni_intel ghash_clmulni_intel ;;
  load)
    prof_load coretemp acpi_cpufreq intel_ips lpc_ich iTCO_wdt ;;
esac
