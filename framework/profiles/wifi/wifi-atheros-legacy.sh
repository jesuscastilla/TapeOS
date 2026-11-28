# Profile: wifi-atheros-legacy (Legacy Atheros 802.11a/b/g/n: AR5xxx, AR9280, AR9285, AR9287, AR9485, AR9462, AR9271 USB)
case "${1:-load}" in
  modopts)
    prof_opt ath9k nohwcrypt=0 btcoex_enable=1 ;;
  load)
    prof_load michael_mic libarc4 cfg80211 mac80211 ath ath5k ath9k_hw ath9k_common ath9k ath9k_htc carl9170 ath6kl_core ath6kl_usb ath6kl_sdio ;;
  post)
    prof_unblock_rfkill ;;
esac
