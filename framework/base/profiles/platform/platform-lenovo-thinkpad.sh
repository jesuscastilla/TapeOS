# Profile: platform-lenovo-thinkpad (Lenovo ThinkPad, IdeaPad, Yoga, ThinkBook & Legion Laptops)
case "${1:-load}" in
  load)
    prof_load wmi wmi_bmof sparse_keymap firmware_attributes_class \
              thinkpad_acpi ideapad_laptop lenovo_ymc think_lmi \
              snd_hda_scodec_tas2781_i2c intel_hid intel_vbtn typec ucsi_acpi thunderbolt ;;
esac
