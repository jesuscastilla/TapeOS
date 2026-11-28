# Profile: wifi-realtek-legacy (Legacy Realtek 802.11b/g/n PCIe & USB: RTL8188EE/EU, 8192CE/SE/DE/EE/CU, 8723AE/BE, 8187, rtl8xxxu)
case "${1:-load}" in
  modopts)
    prof_opt rtl8723be fwlps=0 ips=0
    prof_opt rtl8188ee fwlps=0 ips=0 ;;
  load)
    prof_load michael_mic libarc4 cfg80211 mac80211 rtlwifi rtl_pci rtl_usb \
              rtl8192c_common rtl8192ce rtl8192cu rtl8192se rtl8192de rtl8192ee \
              rtl8723_common rtl8723ae rtl8723be rtl8188ee rtl8821ae \
              rtl818x_pci rtl8187 rtl8xxxu r8712u ;;
  post)
    prof_unblock_rfkill ;;
esac
