# Profile: wifi-qualcomm-ath10k (Qualcomm Atheros QCA6174, QCA9377, QCA988x, QCA9984 802.11ac PCIe/USB/SDIO)
case "${1:-load}" in
  load)
    prof_load michael_mic libarc4 cfg80211 mac80211 ath ath10k_core ath10k_pci ath10k_usb ath10k_sdio ;;
  post)
    prof_unblock_rfkill ;;
esac
