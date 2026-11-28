# Profile: storage-emmc-ufs-cardreader (eMMC, UFS 3.1/4.0, SD/UHS-II & Sony VAIO MemoryStick Readers)
case "${1:-load}" in
  early|load)
    prof_load mmc_core mmc_block cqhci \
              sdhci sdhci_pci sdhci_acpi sdhci_pltfm sdhci_uhs2 \
              rtsx_pci rtsx_pci_sdmmc rtsx_usb rtsx_usb_sdmmc \
              ufshcd_core ufshcd_pci ufshcd_pltfrm \
              memstick ms_block mspro_block rtsx_pci_ms rtsx_usb_ms jmb38x_ms r592 tifm_core tifm_sd tifm_ms \
              ums_realtek ums_eneub6250 ;;
esac
