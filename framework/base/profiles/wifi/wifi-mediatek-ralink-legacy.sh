# Profile: wifi-mediatek-ralink-legacy (Legacy Ralink & MediaTek: RT2500/RT61/RT73/RT2800/RT3090/RT3290/RT5390/MT7601U/MT7610/MT7612/MT7615/MT7663)
case "${1:-load}" in
  load)
    prof_load michael_mic libarc4 cfg80211 mac80211 \
              rt2x00lib rt2x00pci rt2x00mmio rt2x00usb \
              rt2800lib rt2800mmio rt2800pci rt2800usb \
              rt2400pci rt2500pci rt2500usb rt61pci rt73usb \
              mt76 mt7601u mt76x02_lib mt76x02_usb mt76x0_common mt76x0e mt76x0u \
              mt76x2_common mt76x2e mt76x2u mt7615_common mt7615e mt7663u ;;
  post)
    prof_unblock_rfkill ;;
esac
