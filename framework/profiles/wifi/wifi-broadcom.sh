# Profile: wifi-broadcom (Broadcom & Cypress Wi-Fi: BCM4311/4312/4313/4321/4322/4331/4352/4360/43602/4356/4377 PCIe/USB/SDIO)
case "${1:-load}" in
  load)
    prof_load michael_mic libarc4 cfg80211 mac80211 ssb bcma cordic brcmutil \
              b43 b43legacy brcmsmac brcmfmac ;;
  post)
    prof_unblock_rfkill ;;
esac
