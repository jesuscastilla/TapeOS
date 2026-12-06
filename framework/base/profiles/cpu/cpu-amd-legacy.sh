# Profile: cpu-amd-legacy (AMD Athlon 64 / Phenom II / FX Bulldozer / Piledriver / Bobcat / Jaguar)
case "${1:-load}" in
  load)
    prof_load k8temp k10temp fam15h_power powernow_k8 acpi_cpufreq sp5100_tco ;;
esac
