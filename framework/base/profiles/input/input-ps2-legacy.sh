# Profile: input-ps2-legacy (Legacy PS/2 Keyboards, TrackPoint, Synaptics/ALPS/Elan/LifeBook PS/2 Touchpads & Serial Mice)
case "${1:-load}" in
  load)
    prof_load serio_raw psmouse sermouse sparse_keymap hid_alps uvcvideo gspca_main ;;
esac
