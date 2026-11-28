#!/system/bin/sh
# Bind SHA-NI-free libcrypto over matching activated APEXes (verified by SHA-256).
M=/postinstall/tapeos/patched/MANIFEST
[ -f "$M" ] || exit 0
while read -r kind rel want file rest; do
  [ "$kind" = apex ] || continue
  P=/postinstall/tapeos/$file
  [ -f "$P" ] || continue
  for d in /apex/*; do
    case "$d" in *@*) continue ;; esac
    f=$d/$rel
    [ -f "$f" ] || continue
    have=$(sha256sum "$f" | cut -d' ' -f1)
    if [ "$have" = "$want" ]; then
      mount -o bind "$P" "$f" && log -t tapeos "apex_patch: patched $f" || log -t tapeos "apex_patch: bind FAILED $f"
    fi
  done
done < "$M"
