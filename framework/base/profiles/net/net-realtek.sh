# Profile: net-realtek (Realtek 100M / 1GbE / 2.5GbE / 5GbE PCIe & Legacy PCI Ethernet: RTL8139, RTL8101/8111/8168, RTL8125, RTL8126)
case "${1:-load}" in
  load)
    # CRITICAL: realtek PHY module must load BEFORE r8169 or probe fails with -49 (ENODEV)
    prof_load mii realtek motorcomm r8169 8139too 8139cp ;;
esac
