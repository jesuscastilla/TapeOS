#!/bin/sh
# TapeOS - Instalador / grabador para Linux (solo espanol).
# Uso:  sh installer/linux/tapeos-installer.sh
# Sin WSL, sin root previo (el propio script pide elevacion con sudo solo para grabar, conservando la seleccion).
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
DIST="$ROOT/dist"
CONFIG="$ROOT/tapeos-config.json"
CATALOG="$ROOT/installer/assets/images.json"

log() { echo "[tapeos] $*"; }
die() { echo "ERROR: $*" >&2; exit 1; }

command -v dd >/dev/null 2>&1 || die "se necesita dd"
command -v lsblk >/dev/null 2>&1 || die "se necesita lsblk (util-linux)"

catalog_field() {
  _ed=$1
  _key=$2
  if command -v python3 >/dev/null 2>&1; then
    python3 -c 'import json,sys
d=json.load(open(sys.argv[1], encoding="utf-8"))
hits=[i.get(sys.argv[3],"") for i in d.get("images",[]) if i.get("edition")==sys.argv[2]]
print(hits[0] if hits else "")' "$CATALOG" "$_ed" "$_key" 2>/dev/null || true
  else
    awk -v ed="$_ed" -v k="$_key" '
      /"edition"[[:space:]]*:/ { ok = ($0 ~ "\"" ed "\"") }
      ok && $0 ~ "\"" k "\"[[:space:]]*:" {
        sub(/.*:[[:space:]]*"/, ""); sub(/".*/, ""); print; exit
      }' "$CATALOG" 2>/dev/null || true
  fi
}

EDITION=${TAPEOS_PRE_EDITION:-}
IMG=${TAPEOS_PRE_IMG:-}
PROFS=${TAPEOS_PRE_PROFS:-}
OPTS=${TAPEOS_PRE_OPTS:-}

if [ -z "$EDITION" ] || [ -z "$IMG" ]; then
  # --- 1. Deteccion del equipo y edicion ---
  ED_AUTO="full"
  ED_JSON=""
  if [ -f "$ROOT/tools/detect_hardware.sh" ]; then
    ED_JSON=$(sh "$ROOT/tools/detect_hardware.sh" --json 2>/dev/null || true)
    if [ -n "$ED_JSON" ] && command -v python3 >/dev/null 2>&1; then
      ED_AUTO=$(printf '%s' "$ED_JSON" | python3 -c 'import json,sys;d=json.load(sys.stdin);print(d.get("recommended_edition") or d.get("edition") or "full")' 2>/dev/null || echo full)
      PROFS=$(printf '%s' "$ED_JSON" | python3 -c 'import json,sys;print(" ".join(json.load(sys.stdin).get("profiles",[])))' 2>/dev/null || true)
      OPTS=$(printf '%s' "$PROFS" | tr ' ' ',')
    fi
  fi
  if [ -z "$ED_JSON" ]; then
    grep -qw avx2 /proc/cpuinfo 2>/dev/null || ED_AUTO=free
  fi
  case "$ED_AUTO" in igpu|dgpu|standard) ED_AUTO=full ;; esac
  log "Hardware analizado. Edicion recomendada: $ED_AUTO"
  echo "Elige la edicion:"
  echo "  [A] Automatica ($ED_AUTO)"
  echo "  1) TapeOS Free (sin servicios de Google)"
  echo "  2) TapeOS Completa (con servicios de Google)"
  printf "> "; read ANS || die "no se pudo leer la respuesta"
  case "${ANS:-A}" in
    1|free) EDITION=free ;;
    2|full|igpu|dgpu) EDITION=full ;;
    *) EDITION=$ED_AUTO ;;
  esac
  log "Edicion elegida: $EDITION"

  # --- 2. Servidor oficial + Construccion local del Framework e imagen .img ---
  IMG=""
  echo ""
  echo "Servidor oficial compatible ($EDITION):"
  if [ "$EDITION" = "free" ]; then
    echo "  [A] Automatico   1) Android-x86 / Bliss OS FOSS   2) openFyde x86_64 FOSS"
  else
    echo "  [A] Automatico   1) Google (dl.google.com - GoogleBook OS)   2) cros.tech (GoogleBook OS)   3) FydeOS for PC"
  fi
  if [ -n "$(ls -t "$DIST"/TapeOS-$EDITION-*.img 2>/dev/null | head -n1 || true)" ]; then
    echo "  [L] Reutilizar imagen local ya generada en dist/"
  fi
  printf "> "; read PANS || die "no se pudo leer la respuesta"
  PROVIDER="auto"
  if [ "$EDITION" = "free" ]; then
    case "${PANS:-A}" in
      1) PROVIDER="androidx86" ;;
      2) PROVIDER="fydeos" ;;
      l|L) IMG=$(ls -t "$DIST"/TapeOS-$EDITION-*.img 2>/dev/null | head -n1 || true) ;;
      *) PROVIDER="auto" ;;
    esac
  else
    case "${PANS:-A}" in
      1) PROVIDER="google" ;;
      2) PROVIDER="crostech" ;;
      3) PROVIDER="fydeos" ;;
      l|L) IMG=$(ls -t "$DIST"/TapeOS-$EDITION-*.img 2>/dev/null | head -n1 || true) ;;
      *) PROVIDER="auto" ;;
    esac
  fi

  if [ -z "$IMG" ]; then
    if [ -f "$ROOT/framework/assemble/make_tapeos_image.sh" ] && command -v python3 >/dev/null 2>&1; then
      log "Descargando base oficial ($PROVIDER) y construyendo el Framework de TapeOS ($EDITION) ..."
      PROF_ARG=""
      [ -n "$OPTS" ] && PROF_ARG="--profiles=$OPTS"
      sh "$ROOT/framework/assemble/make_tapeos_image.sh" --edition "$EDITION" --provider "$PROVIDER" $PROF_ARG "$DIST"
      IMG=$(ls -t "$DIST"/TapeOS-$EDITION-*.img 2>/dev/null | head -n1 || true)
    fi
  fi

  if [ -z "$IMG" ]; then
    BASE=$(sed -n 's/.*"imagesBaseUrl"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$CONFIG" 2>/dev/null || true)
    [ -n "$BASE" ] || die "No se pudo construir localmente la imagen (revisa python3 / mtools / docker) ni hay imagesBaseUrl configurado"
    BASE="${BASE%/}/"
    FILE=$(catalog_field "$EDITION" "file")
    SHA=$(catalog_field "$EDITION" "sha256")
    [ -n "$FILE" ] || die "El catalogo installer/assets/images.json no tiene la edicion $EDITION"
    echo "$FILE" | grep -q YYYYMMDD && die "El catalogo aun no publica la imagen $EDITION."
    command -v curl >/dev/null 2>&1 || die "se necesita curl para descargar la imagen"
    mkdir -p "$DIST"
    log "Descargando ${BASE}${FILE} ..."
    curl -fL -C - -o "$DIST/$FILE" "${BASE}${FILE}" || die "descarga fallida"
    if [ -n "$SHA" ] && command -v sha256sum >/dev/null 2>&1; then
      GOT=$(sha256sum "$DIST/$FILE" | cut -d' ' -f1)
      [ "$GOT" = "$SHA" ] || { rm -f "$DIST/$FILE"; die "SHA256 no coincide: $GOT (esperado $SHA)"; }
      log "SHA256 verificado"
    fi
    IMG="$DIST/$FILE"
  fi
fi
log "Imagen: $IMG"

# --- 3. Elevacion a root (conservando edicion e imagen ya resueltas) y disco destino ---
if [ "$(id -u)" != 0 ]; then
  log "Solicitando permisos de administrador (sudo) para acceder a los discos ..."
  exec sudo \
    TAPEOS_PRE_EDITION="$EDITION" \
    TAPEOS_PRE_IMG="$IMG" \
    TAPEOS_PRE_PROFS="$PROFS" \
    TAPEOS_PRE_OPTS="$OPTS" \
    sh "$0" "$@"
fi

# Resolver todos los discos fisicos que respaldan /, /boot, /boot/efi o /home (incluyendo NVMe, eMMC, LVM y LUKS)
SYS_DISKS=""
for _mp in / /boot /boot/efi /home; do
  _src=$(findmnt -no SOURCE "$_mp" 2>/dev/null | sed 's/\[.*\]$//' || true)
  [ -b "$_src" ] || continue
  for _pk in $(lsblk -no PKNAME "$_src" 2>/dev/null || true); do
    [ -n "$_pk" ] && SYS_DISKS="$SYS_DISKS /dev/$_pk"
  done
  _dtype=$(lsblk -dn -o TYPE "$_src" 2>/dev/null || true)
  [ "$_dtype" = "disk" ] && SYS_DISKS="$SYS_DISKS $_src"
done

is_sys_disk() {
  for _sd in $SYS_DISKS; do
    [ "$_sd" = "$1" ] && return 0
  done
  return 1
}

echo ""
log "Discos disponibles (excluidos los discos del sistema):"
AVAIL_COUNT=0
for _d in $(lsblk -d -n -o NAME); do
  case "$_d" in loop*|zram*|ram*|sr*|fd*) continue ;; esac
  [ -b "/dev/$_d" ] || continue
  is_sys_disk "/dev/$_d" && continue
  _model=$(lsblk -d -n -o MODEL "/dev/$_d" 2>/dev/null || echo "?")
  _size=$(lsblk -d -n -o SIZE "/dev/$_d" 2>/dev/null || echo "?")
  _tran=$(lsblk -d -n -o TRAN "/dev/$_d" 2>/dev/null || echo "-")
  echo "   /dev/$_d  $_size  [${_tran:-disk}]  $_model"
  AVAIL_COUNT=$((AVAIL_COUNT + 1))
done
[ "$AVAIL_COUNT" -gt 0 ] || die "no se encontro ningun disco externo/disponible para grabar"

printf "Disco destino (ej. /dev/sdb): "; read TARGET || die "no se pudo leer"
[ -b "$TARGET" ] || die "$TARGET no existe"
[ "$(lsblk -dn -o TYPE "$TARGET" 2>/dev/null || true)" = "disk" ] || die "$TARGET no es un disco completo (indica el disco, no una particion)"
is_sys_disk "$TARGET" && die "SEGURIDAD: $TARGET respalda el sistema actual. Operacion cancelada."

SIZE=$(wc -c < "$IMG" | tr -d ' ')
DISK_BYTES=$(lsblk -bdn -o SIZE "$TARGET" 2>/dev/null | tr -d ' ' || echo 0)
if [ "${DISK_BYTES:-0}" -gt 0 ] && [ "$DISK_BYTES" -lt "$SIZE" ]; then
  die "capacidad insuficiente en $TARGET ($((DISK_BYTES/1024/1024)) MB < $((SIZE/1024/1024)) MB)"
fi

echo ""
echo "ATENCION: se BORRARA por completo $TARGET"
printf "Escribe SI para confirmar: "; read CONFIRM || die "no se pudo leer"
[ "$CONFIRM" = "SI" ] || die "cancelado por el usuario"

# --- 4. Desmontado previo y grabacion ---
for _mp_part in $(lsblk -ln -o NAME "$TARGET" 2>/dev/null | tail -n +2); do
  umount "/dev/$_mp_part" 2>/dev/null || true
done
log "Grabando $IMG ($((SIZE/1024/1024)) MB) en $TARGET ..."
if dd if="$IMG" of="$TARGET" bs=1M conv=fsync status=progress 2>/dev/null; then
  :
else
  dd if="$IMG" of="$TARGET" bs=1M || die "dd fallo"
fi
sync
partprobe "$TARGET" 2>/dev/null || blockdev --rereadpt "$TARGET" 2>/dev/null || partx -u "$TARGET" 2>/dev/null || true
command -v udevadm >/dev/null 2>&1 && udevadm settle 2>/dev/null || sleep 2
log "Grabacion completada en $TARGET."

# --- 5. Configuracion de arranque por hardware (grub.cfg + tapeos.cfg) ---
CFG_TMP=$(mktemp -d "${TMPDIR:-/tmp}/tapeos-cfg.XXXXXX")
trap 'umount "$CFG_TMP/efi" "$CFG_TMP/sys" 2>/dev/null || true; rm -rf "$CFG_TMP"' EXIT
if [ -n "$PROFS" ]; then
  for _pname in $(lsblk -ln -o NAME "$TARGET" 2>/dev/null | tail -n +2); do
    _part="/dev/$_pname"
    [ -b "$_part" ] || continue
    _label=$(blkid -s LABEL -o value "$_part" 2>/dev/null || true)
    case "$_label" in
      TAPEOS_EFI)
        mkdir -p "$CFG_TMP/efi"
        if [ -n "$OPTS" ] && mount "$_part" "$CFG_TMP/efi" 2>/dev/null; then
          for _g in "$CFG_TMP/efi/EFI/BOOT/grub.cfg" "$CFG_TMP/efi/boot/grub/grub.cfg"; do
            [ -f "$_g" ] || continue
            sed -i "s|options=gpu-vesa-safe,[^ ]*|__SAFE_OPTS__|g; s|options=[^ ]*|options=$OPTS|g; s|__SAFE_OPTS__|options=gpu-vesa-safe,$OPTS|g" "$_g"
          done
          umount "$CFG_TMP/efi"
          log "grub.cfg actualizado con options=$OPTS"
        fi
        ;;
      TAPEOS|TAPEOS_SYS)
        mkdir -p "$CFG_TMP/sys"
        if mount "$_part" "$CFG_TMP/sys" 2>/dev/null; then
          if [ -f "$CFG_TMP/sys/tapeos/tapeos.cfg" ]; then
            sed -i "s/^PROFILES=.*/PROFILES=\"$PROFS\"/" "$CFG_TMP/sys/tapeos/tapeos.cfg"
            sed -i "s/^EDITION=.*/EDITION=$EDITION/" "$CFG_TMP/sys/tapeos/tapeos.cfg"
            log "tapeos.cfg actualizado con los perfiles detectados"
          fi
          umount "$CFG_TMP/sys"
        fi
        ;;
    esac
  done
fi

log "LISTO. Reinicia el equipo y arranca desde $TARGET (F12/F11/ESC)."
exit 0
