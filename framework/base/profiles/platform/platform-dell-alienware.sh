# Profile: platform-dell-alienware (Dell Latitude, XPS, Inspiron, Vostro, Precision & Alienware Laptops/2-in-1s)
case "${1:-load}" in
  load)
    prof_load wmi wmi_bmof dcdbas dell_smbios dell_wmi_descriptor dell_wmi dell_laptop \
              dell_rbtn dell_smo8800 dell_wmi_sysman dell_wmi_ddv alienware_wmi \
              intel_hid intel_vbtn typec ucsi_acpi thunderbolt \
              clk_tps68470 tps68470_regulator gpio_tps68470 intel_skl_int3472_tps68470 \
              intel_skl_int3472_discrete ipu_bridge intel_ipu6 intel_ipu6_isys ov5675 ov8856 dw9714 ;;
esac
