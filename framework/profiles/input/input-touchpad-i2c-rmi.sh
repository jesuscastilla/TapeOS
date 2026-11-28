# Profile: input-touchpad-i2c-rmi (Modern I2C-HID, Synaptics RMI4, Elan I2C/SMBus, Cypress & Apple Trackpads)
case "${1:-load}" in
  load)
    prof_load i2c_i801 i2c_smbus i2c_piix4 i2c_amd_mp2_pci i2c_amd_mp2_plat \
              i2c_designware_core i2c_designware_platform i2c_designware_pci \
              i2c_hid i2c_hid_acpi hid_multitouch \
              rmi_core rmi_i2c rmi_smbus hid_rmi \
              elan_i2c cyapa synaptics_i2c bcm5974 appletouch hid_magicmouse ;;
esac
