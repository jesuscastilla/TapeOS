# Profile: audio-usb-dac (USB Headsets, Studio DACs, Elgato/Rode Microphones & USB-C Dongles)
case "${1:-load}" in
  load)
    prof_load snd_usbmidi_lib snd_hwdep snd_usb_audio ;;
esac
