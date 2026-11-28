# Profile: net-legacy-pci (Vintage MBR-era PCI/CardBus Ethernet: NVIDIA nForce, 3Com, VIA, SiS, DEC Tulip, PCnet32, JMicron, NE2000)
case "${1:-load}" in
  load)
    prof_load mii davicom lxt cicada national ste10Xp vitesse \
              forcedeth 3c59x typhoon via_rhine via_velocity sis900 sis190 \
              tulip de2104x dmfe uli526x winbond_840 \
              pcnet32 amd8111e ne2k_pci jme et131x fealnx natsemi sundance dl2k r6040 \
              virtio_net vmxnet3 hv_netvsc ;;
esac
