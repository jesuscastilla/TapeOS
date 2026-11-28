# Profile: net-usb-tethering (USB-C / USB 3.0 1G/2.5G/5G Ethernet Docks + Android RNDIS/NCM & iPhone USB Tethering)
case "${1:-load}" in
  load)
    prof_load mii usbnet cdc_ether cdc_ncm cdc_eem cdc_mbim rndis_host ipheth \
              r8152 r8153_ecm rtl8150 asix ax88179_178a aqc111 lan78xx smsc75xx smsc95xx dm9601 pegasus ;;
esac
