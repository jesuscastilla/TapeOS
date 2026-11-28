# Profile: platform-desktop-pc (Desktop & Workstation Motherboards: Super-I/O Sensors, AIO Coolers, USB4/Type-C & No-Battery UI)
case "${1:-load}" in
  load)
    prof_load uinput wmi wmi_bmof \
              nct6775_core nct6775 nct6683 it87 f71882fg w83627ehf drivetemp jc42 \
              asus_wmi gigabyte_wmi msi_wmi \
              corsair_cpro corsair_psu aquacomputer_d5next nzxt_kraken2 nzxt_smart2 gigabyte_waterforce asus_rog_ryujin \
              typec ucsi_acpi thunderbolt ;;
esac
