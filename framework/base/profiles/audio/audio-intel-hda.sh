# Profile: audio-intel-hda (Classic Intel & AMD Azalia HDA Controllers + All Codecs & I2C/SPI Smart Amps)
case "${1:-load}" in
  load)
    prof_load snd_hda_codec_generic snd_hda_codec_realtek snd_hda_codec_hdmi \
              snd_hda_codec_cirrus snd_hda_codec_cs8409 snd_hda_codec_conexant \
              snd_hda_codec_analog snd_hda_codec_via snd_hda_codec_cmedia snd_hda_codec_ca0132 \
              snd_hda_scodec_component snd_hda_scodec_cs35l41_i2c snd_hda_scodec_cs35l41_spi \
              snd_hda_scodec_cs35l56_i2c snd_hda_scodec_cs35l56_spi \
              snd_hda_scodec_tas2781_i2c snd_hda_scodec_tas2781_spi \
              snd_hda_intel ;;
esac
