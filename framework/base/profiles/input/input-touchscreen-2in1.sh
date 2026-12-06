# Profile: input-touchscreen-2in1 (2-in-1 Convertibles, Stylus & Tablet Rotation Sensors: Intel ISH, AMD SFH, Wacom, Goodix, Elan)
case "${1:-load}" in
  load)
    prof_load intel_ishtp intel_ish_ipc intel_ishtp_hid amd_sfh \
              hid_sensor_hub hid_sensor_iio_common hid_sensor_trigger \
              hid_sensor_accel_3d hid_sensor_gyro_3d hid_sensor_magn_3d \
              hid_sensor_als hid_sensor_prox hid_sensor_incl_3d hid_sensor_rotation hid_sensor_custom \
              hid_multitouch wacom wacom_i2c wacom_w8001 \
              goodix_ts goodix_berlin_core goodix_berlin_i2c goodix_berlin_spi hid_goodix_spi \
              elants_i2c atmel_mxt_ts silead chipone_icn8505 edt_ft5x06 ilitek_ts_i2c usbtouchscreen \
              intel_vbtn intel_hid soc_button_array ;;
esac
