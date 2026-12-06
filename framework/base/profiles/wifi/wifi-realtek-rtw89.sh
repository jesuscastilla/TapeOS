# Profile: wifi-realtek-rtw89 (Realtek Wi-Fi 6 / 6E / 7: RTL8851BE, 8852AE, 8852BE, 8852BTE, 8852CE, 8922AE PCIe & USB)
case "${1:-load}" in
  modopts)
    # Prevent PCIe ASPM L1.2 link drops on budget laptop motherboards
    prof_opt rtw89_pci disable_aspm_l1=y disable_aspm_l1ss=y ;;
  load)
    prof_load michael_mic libarc4 cfg80211 mac80211 rtw89_core rtw89_pci rtw89_usb \
              rtw89_8851b rtw89_8851be rtw89_8852a rtw89_8852ae \
              rtw89_8852b_common rtw89_8852b rtw89_8852be rtw89_8852bt rtw89_8852bte \
              rtw89_8852c rtw89_8852ce rtw89_8922a rtw89_8922ae ;;
  post)
    prof_unblock_rfkill ;;
esac
