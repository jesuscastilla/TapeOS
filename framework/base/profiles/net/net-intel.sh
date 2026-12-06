# Profile: net-intel (Intel 100M / 1GbE / 2.5GbE / 10GbE / 25GbE Ethernet: PRO/100, e1000, I217/I219, I210/I211, I225/I226, X520/X550, X710)
case "${1:-load}" in
  load)
    prof_load pps_core ptp e100 e1000 e1000e igb igc ixgbe i40e ice ;;
esac
