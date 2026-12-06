# Profile: bt-mediatek (MediaTek & AMD RZ Bluetooth: MT7663, MT7921/RZ608, MT7922/RZ616, MT7925/RZ717 USB/SDIO/UART)
case "${1:-load}" in
  modopts)
    prof_opt btusb enable_autosuspend=0 ;;
  load)
    prof_load rfkill bluetooth btmtk btusb btmtksdio btmtkuart rfcomm bnep hidp ;;
  post)
    prof_unblock_rfkill ;;
esac
