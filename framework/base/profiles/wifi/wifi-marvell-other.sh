# Profile: wifi-marvell-other (Marvell Avastar Surface/Pixelbook 88W8897, Libertas, Zydas ZD1211, Intersil P54, Redpine RSI)
case "${1:-load}" in
  load)
    prof_load michael_mic libarc4 cfg80211 mac80211 \
              mwifiex mwifiex_pcie mwifiex_usb mwifiex_sdio mwl8k libertas libertas_tf_usb \
              zd1211rw p54common p54usb p54pci rsi_91x rsi_usb rsi_sdio at76c50x_usb ;;
  post)
    prof_unblock_rfkill ;;
esac
