# Profile: bt-realtek (Realtek USB & UART Bluetooth: RTL8723B/D, RTL8821C, RTL8822B/C, RTL8851B, RTL8852A/B/C, RTL8922A)
case "${1:-load}" in
  modopts)
    prof_opt btusb enable_autosuspend=0 ;;
  load)
    prof_load rfkill bluetooth btrtl btusb hci_uart rfcomm bnep hidp ;;
  post)
    prof_unblock_rfkill ;;
esac
