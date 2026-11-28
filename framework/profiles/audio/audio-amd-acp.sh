# Profile: audio-amd-acp (AMD Ryzen Audio Co-Processor ACP / ACP3x / ACP5x / ACP6x / ACP6.3 / ACP7.0 Strix + SoundWire + HDA)
case "${1:-load}" in
  load)
    prof_load soundwire_bus soundwire_amd \
              snd_soc_rt711_sdca snd_soc_rt712_sdca snd_soc_rt1316_sdw snd_soc_cs35l56_sdw \
              snd_soc_dmic snd_acp_config \
              snd_pci_acp3x snd_rn_pci_acp3x snd_pci_acp5x snd_pci_acp6x snd_acp_pci snd_pci_ps \
              snd_acp_rembrandt snd_acp63 snd_acp70 \
              snd_sof_amd_acp snd_sof_amd_renoir snd_sof_amd_rembrandt snd_sof_amd_vangogh snd_sof_amd_acp63 snd_sof_amd_acp70 \
              snd_soc_acp_rt5682_mach snd_acp3x_rn snd_soc_acp5x_mach snd_soc_acp6x_mach snd_ps_sdw_dma \
              snd_hda_codec_realtek snd_hda_codec_hdmi snd_hda_intel ;;
esac
