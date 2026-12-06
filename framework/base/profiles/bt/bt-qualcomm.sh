# Profile: bt-qualcomm (Qualcomm QCA6174/9377/6390, WCN6855/7850 FastConnect & Legacy Atheros AR3011/AR3012)
case "${1:-load}" in
  modopts)
    prof_opt btusb enable_autosuspend=0 ;;
  load)
    prof_load rfkill bluetooth btqca ath3k btusb hci_uart rfcomm bnep hidp ;;
  post)
    prof_unblock_rfkill ;;
esac
