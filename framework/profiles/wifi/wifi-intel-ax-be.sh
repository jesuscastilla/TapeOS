# Profile: wifi-intel-ax-be (Intel Wi-Fi 6 / 6E / 7: 9260, 9560, AX200, AX201, AX210, AX211, AX411, BE200, BE201, BE202)
case "${1:-load}" in
  modopts)
    prof_opt iwlwifi power_save=0 ;;
  load)
    prof_load michael_mic libarc4 cfg80211 mac80211 iwlwifi iwlmvm iwlmld ;;
  post)
    prof_unblock_rfkill ;;
esac
