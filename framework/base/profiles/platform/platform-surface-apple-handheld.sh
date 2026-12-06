# Profile: platform-surface-apple-handheld (Microsoft Surface, Apple Intel MacBook, Framework/Chromebook, GPD/OneXPlayer & Linux OEMs)
case "${1:-load}" in
  load)
    prof_load wmi wmi_bmof sparse_keymap \
              pinctrl_intel_platform surface_aggregator surface_aggregator_registry surface_aggregator_hub \
              surface_hid_core surface_hid surface_battery surface_charger surface_platform_profile surface_fan \
              applesmc apple_gmux hid_apple hid_appletb_bl hid_appletb_kbd appletbdrm bcm5974 \
              cros_ec cros_ec_lpcs cros_ec_ucsi hid_google_hammer hid_vivaldi \
              gpd_pocket_fan oxpec x86_android_tablets \
              huawei_wmi xiaomi_wmi redmi_wmi system76_acpi ;;
esac
