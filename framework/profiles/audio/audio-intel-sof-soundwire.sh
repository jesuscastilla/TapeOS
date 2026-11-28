# Profile: audio-intel-sof-soundwire (Modern Intel SOF IPC3/IPC4, DMIC & SoundWire: Ice/Tiger/Alder/Raptor/Meteor/Lunar/Arrow Lake)
# Preloads SoundWire & I2S codecs BEFORE SoundWire bus & SOF PCI controller probe so topology DAI links succeed!
case "${1:-load}" in
  load)
    prof_load soundwire_bus snd_soc_rt700 snd_soc_rt711 snd_soc_rt711_sdca \
              snd_soc_rt712_sdca snd_soc_rt715 snd_soc_rt715_sdca \
              snd_soc_rt721_sdca snd_soc_rt722_sdca \
              snd_soc_rt1308_sdw snd_soc_rt1316_sdw snd_soc_rt1318_sdw snd_soc_rt1320_sdw \
              snd_soc_cs35l56_sdw snd_soc_cs42l42_sdw snd_soc_cs42l43 snd_soc_cs42l43_sdw \
              snd_soc_rt5682 snd_soc_rt5682_i2c snd_soc_rt5682_sdw \
              snd_soc_max98357a snd_soc_max98373_i2c snd_soc_max98373_sdw snd_soc_max98390 \
              snd_soc_es8336 snd_soc_nau8825 snd_soc_da7219 snd_soc_dmic snd_soc_hdac_hdmi \
              soundwire_intel snd_sof snd_sof_pci snd_sof_acpi \
              snd_sof_intel_hda_common snd_sof_intel_hda_generic snd_sof_intel_hda_mlink \
              snd_sof_pci_intel_icl snd_sof_pci_intel_tgl snd_sof_pci_intel_mtl snd_sof_pci_intel_lnl \
              snd_soc_intel_sof_board_helpers snd_soc_intel_hda_dsp_common \
              snd_soc_skl_hda_dsp snd_soc_sof_sdw ;;
esac
