# Profile: platform-hp-omen (HP EliteBook, ProBook, ZBook, Spectre, Envy, Pavilion, Victus & OMEN Laptops)
case "${1:-load}" in
  load)
    prof_load wmi wmi_bmof sparse_keymap firmware_attributes_class \
              hp_wmi hp_accel hp_bioscfg wireless_hotkey intel_hid intel_vbtn typec ucsi_acpi thunderbolt ;;
esac
