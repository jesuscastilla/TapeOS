# Profile: input-intel-thc (Intel Lunar Lake & Panther Lake Touch Host Controller: QuickI2C & QuickSPI)
case "${1:-load}" in
  load)
    prof_load intel_thc intel_quicki2c intel_quickspi hid_multitouch ;;
esac
