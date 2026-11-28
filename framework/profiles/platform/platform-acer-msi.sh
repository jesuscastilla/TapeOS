# Profile: platform-acer-msi (Acer Swift/Aspire/Spin/Nitro/Predator & MSI Modern/Prestige/Summit/Raider/Stealth/Claw)
case "${1:-load}" in
  load)
    prof_load wmi wmi_bmof sparse_keymap \
              acer_wmi acer_wireless acerhdf \
              msi_wmi msi_ec msi_laptop msi_wmi_platform \
              intel_hid intel_vbtn typec ucsi_acpi thunderbolt ;;
esac
