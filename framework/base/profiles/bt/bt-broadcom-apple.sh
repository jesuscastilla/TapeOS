# Profile: bt-broadcom-apple (Broadcom/Cypress USB/UART/SDIO & Apple MacBook BCM4377 PCIe Bluetooth)
case "${1:-load}" in
  modopts)
    prof_opt btusb enable_autosuspend=0 ;;
  load)
    prof_load rfkill bluetooth btbcm btusb btsdio hci_uart hci_bcm4377 bcm203x rfcomm bnep hidp ;;
  post)
    prof_unblock_rfkill ;;
esac
