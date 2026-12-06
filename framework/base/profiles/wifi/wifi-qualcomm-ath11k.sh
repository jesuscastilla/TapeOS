# Profile: wifi-qualcomm-ath11k (Qualcomm FastConnect 6800/6900 WCN6855 & QCA6390 Wi-Fi 6/6E PCIe)
case "${1:-load}" in
  load)
    prof_load michael_mic libarc4 cfg80211 mac80211 mhi qrtr qrtr_mhi qmi_helpers ath11k ath11k_pci ;;
  post)
    prof_unblock_rfkill ;;
esac
