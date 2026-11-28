#!/system/bin/sh
# Hide incompatible base vendor modules before Android ueventd starts.
tapeos_mask_vendor_modules() {
  VENDOR_ROOT=${VENDOR_ROOT:-/new}
  VMOD=${VENDOR_MODULES_DIR:-$VENDOR_ROOT/vendor/lib/modules}
  MOUNTS=${MOUNTS_FILE:-/proc/mounts}
  if [ -L "$VMOD" ]; then
    VENDOR_MODULES_TARGET=$(readlink "$VMOD" 2>/dev/null)
    case "$VENDOR_MODULES_TARGET" in
      /vendor_dlkm/*) VMOD="$VENDOR_ROOT$VENDOR_MODULES_TARGET" ;;
      *)
        log "hook: cannot mask vendor modules: unsupported symlink $VMOD -> $VENDOR_MODULES_TARGET"
        return 1
        ;;
    esac
  fi
  [ -d "$VMOD" ] || return 0
  if mount -t tmpfs -o mode=0755,nosuid,nodev tmpfs "$VMOD" \
      && awk -v target="$VMOD" '$2 == target { found=1 } END { exit !found }' "$MOUNTS"; then
    log "hook: incompatible vendor modules masked at $VMOD; using TapeOS modules"
    return 0
  fi
  log "hook: failed to mask vendor modules"
  return 1
}
