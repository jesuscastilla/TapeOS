# Sourced early in stage0 so dmctl uses SHA-NI-free libz/libcrypto on older CPUs.
tapeos_early_patch() {
  _t=${T:-/tapeos/tapeos}
  [ -f "$_t/patched/MANIFEST" ] || return 0
  while read -r ep_kind ep_target ep_want ep_file ep_rest; do
    [ "$ep_kind" = early ] || continue
    [ -f "$_t/$ep_file" ] && [ -f "$ep_target" ] || continue
    if [ "$(sha256sum "$ep_target" | cut -d' ' -f1)" = "$ep_want" ]; then
      mount --bind "$_t/$ep_file" "$ep_target" && log "early: patched $ep_target"
    fi
  done < "$_t/patched/MANIFEST"
}
chroot() {
  if [ -z "${TAPEOS_EARLY_DONE:-}" ] && [ "${1:-}" = /new ]; then
    TAPEOS_EARLY_DONE=1
    tapeos_early_patch
  fi
  command chroot "$@"
}
