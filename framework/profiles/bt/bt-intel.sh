# Profile: bt-intel (Intel USB & PCIe Bluetooth: 7260..AX211 USB & Lunar/Arrow/Panther Lake BE200/BE201 PCIe)
case "${1:-load}" in
  modopts)
    prof_opt btusb enable_autosuspend=0 ;;
  load)
    prof_load rfkill bluetooth btbcm btintel btusb btintel_pcie rfcomm bnep hidp ;;
  post)
    prof_unblock_rfkill ;;
esac
