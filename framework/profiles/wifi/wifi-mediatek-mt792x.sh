# Profile: wifi-mediatek-mt792x (MediaTek & AMD RZ Wi-Fi 6 / 6E / 7: MT7921/RZ608, MT7922/RZ616, MT7925/RZ717 PCIe/USB/SDIO)
case "${1:-load}" in
  modopts)
    # disable_clc=1 avoids firmware CLC table Oops on MSI/ASUS AMD laptops; disable_aspm=1 avoids PCIe L1 hangs
    prof_opt mt7921_common disable_clc=1
    prof_opt mt7921e disable_aspm=1
    prof_opt mt7925e disable_aspm=1 ;;
  load)
    prof_load michael_mic libarc4 cfg80211 mac80211 mt76 mt76_connac_lib mt792x_lib mt792x_usb \
              mt7921_common mt7921e mt7921u mt7921s \
              mt7925_common mt7925e mt7925u ;;
  post)
    prof_unblock_rfkill ;;
esac
