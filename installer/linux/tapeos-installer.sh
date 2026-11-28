#!/bin/sh
# TapeOS - Instalador / grabador para Linux (solo espanol).
# Uso:  sh installer/linux/tapeos-installer.sh
# Sin WSL, sin root previo (el propio script pide elevacion con sudo cuando hace falta).
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
DIST="$ROOT/dist"
CONFIG="$ROOT/tapeos-config.json"
CATALOG="$ROOT/installer/assets/images.json"

log() { echo "[tapeos] $*"; }
die() { echo "ERROR: $*" >&2; exit 1; }
need_root() {
  [ "$(id -u)" = 0 ] || exec sudo sh "$0" "$@"
}

command -v dd >/dev/null 2>&1 || die "se necesita dd"
command -v lsblk >/dev/null 2>&1 || die "se necesita lsblk (util-linux)"
command -v curl >/dev/null 2>&1 || true
command -v sha256sum >/dev/null 2>&1 || true

# --- 1. Deteccion del equipo y edicion ---
ED_AUTO="igpu"
if [ -f "$ROOT/tools/detect_hardware.sh" ]; then
  ED_JSON=$(sh "$ROOT/tools/detect_hardware.sh" --json 2>/dev/null || true)
  [ -n "$ED_JSON" ] && ED_AUTO=$(echo "$ED_JSON" | python3 -c "import json,sys;print(json.load(sys.stdin).get('edition','igpu'))" 2>/dev/null || echo igpu)
fi
if [ -z "$ED_JSON" ]; then
  grep -qw avx2 /proc/cpuinfo 2>/dev/null || ED_AUTO=free
fi
log "Hardware analizado. Edicion recomendada: $ED_AUTO"
echo "Elige la edicion:  [A] Automatica ($ED_AUTO)   1) Free   2) Integrada   3) Dedicada"
printf "> "; read ANS || die "no se pudo leer la respuesta"
case "${ANS:-A}" in
  1) EDITION=free ;;
  2) EDITION=igpu ;;
  3) EDITION=dgpu ;;
  *) EDITION=$ED_AUTO ;;
esac
log "Edicion elegida: $EDITION"

# --- 2. Imagen (local o descarga verificada) ---
IMG=""
for _d in "$DIST" "$ROOT"; do
  IMG=$(ls -t "$_d"/TapeOS-$EDITION-*.img 2>/dev/null | head -n1 || true)
  [ -n "$IMG" ] && break
done
if [ -z "$IMG" ]; then
  BASE=$(sed -n 's/.*"imagesBaseUrl"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$CONFIG" 2>/dev/null || true)
  [ -n "$BASE" ] || die "No hay imagen local (TapeOS-$EDITION-*.img en dist/) ni imagesBaseUrl en tapeos-config.json"
  FILE=$(python3 -c "import json;d=json.load(open('$CATALOG'));print([i['file'] for i in d['images'] if i['edition']=='$EDITION'][0])" 2>/dev/null || true)
  SHA=$(python3 -c "import json;d=json.load(open('$CATALOG'));print([i['sha256'] for i in d['images'] if i['edition']=='$EDITION'][0])" 2>/dev/null || true)
  [ -n "$FILE" ] || die "El catalogo installer/assets/images.json no tiene la edicion $EDITION"
  echo "$FILE" | grep -q YYYYMMDD && die "El catalogo aun no publica la imagen $EDITION (nombre con YYYYMMDD). Genera y publica la imagen antes."
  mkdir -p "$DIST"
  log "Descargando $BASE$FILE ..."
  curl -fL -C - -o "$DIST/$FILE" "$BASE$FILE" || die "descarga fallida"
  if [ -n "$SHA" ] && command -v sha256sum >/dev/null 2>&1; then
    GOT=$(sha256sum "$DIST/$FILE" | cut -d' ' -f1)
    [ "$GOT" = "$SHA" ] || die "SHA256 no coincide: $GOT (esperado $SHA)"
    log "SHA256 verificado"
  fi
  IMG="$DIST/$FILE"
fi
log "Imagen: $IMG"

# --- 3. Disco destino ---
need_root
echo ""
log "Discos disponibles (sin particiones):"
ROOTDEV=$(findmnt -no SOURCE / 2>/dev/null | sed 's/[0-9]\+$//' || true)
for _d in $(lsblk -d -n -o NAME); do
  [ -b "/dev/$_d" ] || continue
  [ "/dev/$_d" = "$ROOTDEV" ] && continue
  _model=$(lsblk -d -n -o MODEL "/dev/$_d" 2>/dev/null || echo "?")
  _size=$(lsblk -d -n -o SIZE "/dev/$_d" 2>/dev/null || echo "?")
  echo "   /dev/$_d  $_size  $_model"
done
printf "Disco destino (ej. /dev/sdb): "; read TARGET || die "no se pudo leer"
[ -b "$TARGET" ] || die "$TARGET no existe"
[ "$TARGET" = "$ROOTDEV" ] && die "el destino coincide con el disco del sistema"
echo ""
echo "ATENCION: se BORRARA por completo $TARGET"
printf "Escribe SI para confirmar: "; read CONFIRM || die "no se pudo leer"
[ "$CONFIRM" = "SI" ] || die "cancelado por el usuario"

# --- 4. Grabacion ---
SIZE=$(wc -c < "$IMG" | tr -d ' ')
log "Grabando $IMG ($((SIZE/1024/1024)) MB) en $TARGET ..."
if dd if="$IMG" of="$TARGET" bs=1M status=progress 2>/dev/null; then
  :
else
  dd if="$IMG" of="$TARGET" bs=1M || die "dd fallo"
fi
sync
log "Grabacion completada en $TARGET."

# --- 5. Configuracion de arranque por hardware (si es posible montar) ---
CFG_TMP=$(mktemp -d "${TMPDIR:-/tmp}/tapeos-cfg.XXXXXX")
trap 'rm -rf "$CFG_TMP"' EXIT
mountpoint -q "$CFG_TMP" 2>/dev/null || true
PROFS=""
[ -n "$ED_JSON" ] && PROFS=$(echo "$ED_JSON" | python3 -c "import json,sys;print(' '.join(json.load(sys.stdin).get('profiles',[])))" 2>/dev/null || true)
if [ -n "$PROFS" ]; then
  for _part in "${TARGET}"[0-9]* "${TARGET}p"[0-9]*; do
    [ -b "$_part" ] || continue
    _label=$(blkid -s LABEL -o value "$_part" 2>/dev/null || true)
    if [ "$_label" = "TAPEOS" ]; then
      mkdir -p "$CFG_TMP/sys"
      if mount "$_part" "$CFG_TMP/sys" 2>/dev/null; then
        if [ -f "$CFG_TMP/sys/tapeos/tapeos.cfg" ]; then
          sed -i "s/^PROFILES=.*/PROFILES=\"$PROFS\"/" "$CFG_TMP/sys/tapeos/tapeos.cfg"
          sed -i "s/^EDITION=.*/EDITION=$EDITION/" "$CFG_TMP/sys/tapeos/tapeos.cfg"
          log "tapeos.cfg actualizado con los perfiles detectados"
        fi
        umount "$CFG_TMP/sys"
      fi
    fi
  done
fi

log "LISTO. Reinicia el equipo y arranca desde $TARGET (F12/F11/ESC)."
exit 0
