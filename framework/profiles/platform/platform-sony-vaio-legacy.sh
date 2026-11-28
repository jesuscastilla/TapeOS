# Profile: platform-sony-vaio-legacy (Sony VAIO, Toshiba/Dynabook, Fujitsu LifeBook, Panasonic Let's Note, Samsung Galaxy Book & LG Gram)
case "${1:-load}" in
  load)
    prof_load wmi wmi_bmof sparse_keymap \
              sony_laptop toshiba_acpi toshiba_wmi toshiba_bluetooth toshiba_haps \
              fujitsu_laptop fujitsu_tablet panasonic_laptop \
              samsung_laptop samsung_galaxybook lg_laptop compal_laptop ;;
esac
