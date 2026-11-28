# Profile: wifi-intel-legacy (Legacy Intel PRO/Wireless & Centrino: 3945ABG, 4965AGN, 5100, 5300, 6200, 6205, 6235, 6300, 1000, 2230)
case "${1:-load}" in
  modopts)
    prof_opt iwlwifi 11n_disable=8 bt_coex_active=0 power_save=0 ;;
  load)
    prof_load michael_mic libarc4 cfg80211 mac80211 iwllegacy iwl3945 iwl4965 iwlwifi iwldvm ;;
  post)
    prof_unblock_rfkill ;;
esac
