# Profile: platform-asus-rog (ASUS Zenbook, Vivobook, ExpertBook, TUF Gaming, ROG Zephyrus/Strix & ROG Ally)
case "${1:-load}" in
  load)
    prof_load wmi wmi_bmof sparse_keymap firmware_attributes_class \
              asus_wmi asus_nb_wmi asus_wireless asus_laptop eeepc_wmi hid_asus \
              intel_hid intel_vbtn typec ucsi_acpi thunderbolt ;;
esac
