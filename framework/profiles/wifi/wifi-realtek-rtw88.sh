# Profile: wifi-realtek-rtw88 (Realtek 802.11ac PCIe/USB/SDIO: RTL8821CE/CU, 8822BE/BU, 8822CE/CU, 8723DE/DU, 8812AU, 8814AU)
case "${1:-load}" in
  modopts)
    prof_opt rtw88_pci disable_aspm=1 ;;
  load)
    prof_load michael_mic libarc4 cfg80211 mac80211 rtw88_core rtw88_pci rtw88_usb rtw88_sdio \
              rtw88_8822b rtw88_8822be rtw88_8822bu \
              rtw88_8822c rtw88_8822ce rtw88_8822cu \
              rtw88_8723d rtw88_8723de rtw88_8723du \
              rtw88_8821c rtw88_8821ce rtw88_8821cu \
              rtw88_8812a rtw88_8812au rtw88_8814a rtw88_8814ae rtw88_8814au ;;
  post)
    prof_unblock_rfkill ;;
esac
