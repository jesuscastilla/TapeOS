# Profile: wifi-intel-ac-n (Intel Wireless-AC & N: 3160, 3165, 3168, 7260, 7265, 8260, 8265)
case "${1:-load}" in
  modopts)
    # 11n_disable=8 enables TX AMPDU aggregation, fixing slow throughput on 7260/7265/3165/8265
    prof_opt iwlwifi 11n_disable=8 power_save=0 ;;
  load)
    prof_load michael_mic libarc4 cfg80211 mac80211 iwlwifi iwlmvm ;;
  post)
    prof_unblock_rfkill ;;
esac
