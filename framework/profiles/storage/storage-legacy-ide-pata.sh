# Profile: storage-legacy-ide-pata (MBR Legacy BIOS PATA/IDE, Early SATA1/2, PCMCIA, FireWire & Optical Drives)
case "${1:-load}" in
  early|load)
    prof_load ata_piix ata_generic pata_acpi \
              pata_amd pata_atiixp pata_via pata_sis pata_jmicron pata_marvell \
              pata_oldpiix pata_sch pata_ali pata_cmd64x pata_hpt366 pata_hpt37x \
              pata_it821x pata_it8213 pata_pdc2027x pata_sil680 pata_serverworks pata_toshiba \
              sata_nv sata_via sata_sis sata_sil sata_sil24 sata_promise sata_uli sata_mv sata_svw \
              sd_mod sr_mod cdrom yenta_socket pcmcia \
              firewire_core firewire_ohci firewire_sbp2 ;;
esac
