# Profile: audio-legacy-pci-ac97 (Vintage MBR PCs: AC'97 ICH/VIA/ATI/SiS + Sound Blaster Live/Audigy/X-Fi, Ensoniq, CMI, Xonar, Yamaha)
case "${1:-load}" in
  load)
    prof_load snd_ac97_codec snd_mpu401_uart snd_rawmidi \
              snd_intel8x0 snd_via82xx snd_atiixp snd_sis7019 snd_ali5451 snd_cs5535audio \
              snd_ens1370 snd_ens1371 snd_cmipci snd_emu10k1 snd_ca0106 snd_ctxfi \
              snd_oxygen_lib snd_oxygen snd_virtuoso snd_ice1712 snd_ice1724 \
              snd_cs46xx snd_cs4281 snd_es1938 snd_es1968 snd_maestro3 snd_nm256 snd_ymfpci snd_trident ;;
esac
