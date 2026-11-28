# Profile: wifi-qualcomm-ath12k (Qualcomm FastConnect 7800 WCN7850 Wi-Fi 7 PCIe)
case "${1:-load}" in
  load)
    # michael_mic + libarc4 + mhi + qrtr + qrtr_mhi MUST load before ath12k probes
    prof_load michael_mic libarc4 cfg80211 mac80211 mhi qrtr qrtr_mhi qmi_helpers ath12k ;;
  post)
    prof_unblock_rfkill ;;
esac
