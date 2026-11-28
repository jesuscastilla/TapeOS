# Profile: input-gaming-peripherals (Xbox, PlayStation DualSense/DS4, Nintendo Switch, Steam, Racing Wheels & Gaming Keyboards/Mice)
case "${1:-load}" in
  load)
    prof_load uinput joydev ff_memless \
              xpad hid_playstation hid_sony hid_nintendo hid_steam hid_nvidia_shield \
              hid_microsoft hid_logitech hid_logitech_dj hid_logitech_hidpp \
              hid_corsair hid_razer hid_roccat hid_steelseries hid_glorious hid_asus hid_redragon hid_thrustmaster ;;
esac
