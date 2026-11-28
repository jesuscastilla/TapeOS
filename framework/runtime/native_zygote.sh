#!/system/bin/sh
# Keep Android 17's Native Framework Prototype (zygote_next) off on PCs so isolated
# Chrome / WebView renderer processes spawn reliably via standard app_zygote.
N=$1
L=${TAPEOS_NZ_LOGDIR:-/postinstall/tapeos/logs/boot-$N}
SLEEP=${TAPEOS_NZ_SLEEP:-5}
O=$L/native-zygote.txt
NS=android_os
FLAG=native_framework_prototype

mkdir -p "$L" 2>/dev/null
log() { echo "$(date +%T 2>/dev/null) $*" >> "$O"; }

setprop persist.zygote.zygote_next.start_on_boot false 2>/dev/null

apply_flag() {
  cur=$(device_config get $NS $FLAG 2>/dev/null)
  [ "$cur" = false ] && return 0
  if device_config put $NS $FLAG false >/dev/null 2>&1; then
    log "device_config $NS/$FLAG set to false (was '${cur:-unset}')"
    return 0
  fi
  return 1
}

log "native_zygote.sh start: boot $N (/dev/null: $(ls -l /dev/null 2>&1))"
tick=0
flag_ok=""
while :; do
  if [ $((tick % 12)) -eq 0 ] || [ -z "$flag_ok" ]; then
    apply_flag && flag_ok=1
  fi
  tick=$((tick + 1))
  [ -n "${TAPEOS_NZ_TICKS:-}" ] && [ "$tick" -ge "$TAPEOS_NZ_TICKS" ] && break
  sleep "$SLEEP"
done
