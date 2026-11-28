#!/bin/sh
# TapeOS - Instalador / grabador para macOS (solo espanol).
# Compatible con bash 3.2 (macOS) en Macs Intel y Apple Silicon (un script universal).
# Uso:  sh installer/macos/tapeos-installer.sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
DIST="$ROOT/dist"
CONFIG="$ROOT/tapeos-config.json"
CATALOG="$ROOT/installer/assets/images.json"

log() { echo "[tapeos] $*"; }
die() { echo "ERROR: $*" >&2; exit 1; }

command -v diskutil >/dev/null 2>&1 || die "se necesita diskutil (esto no es macOS)"
command -v dd >/dev/null 2>&1 || die "se necesita dd"

# --- 1. Equipo (informativo) ---
CPU=$(sysctl -n machdep.cpu.brand_string 2>/dev/null || echo "CPU desconocida")
ARCH=$(uname -m)
log "Equipo: $CPU ($ARCH)"
case "$ARCH" in
  arm64) echo "AVISO: este Mac es Apple Silicon; TapeOS es x86_64. La imagen se graba para usarla en un PC, no en este Mac." ;;
esac
# Los Macs Intel no ejecutan las imagenes de Google sin AVX2; se avisa si el equipo destino es este Mac
FEAT=$(sysctl -n machdep.cpu.features 2>/dev/null | tr '[:upper:]' '[:lower:]')
echo "$FEAT" | grep -q avx2 2>/dev/null || ED_AUTO=free

# --- 2. Edicion ---
ED_AUTO=${ED_AUTO:-igpu}
log "Edicion recomendada: $ED_AUTO"
echo "Elige la edicion:  [A] Automatica ($ED_AUTO)   1) Free   2) Integrada   3) Dedicada"
printf "> "; read ANS || die "no se pudo leer la respuesta"
case "${ANS:-A}" in
  1) EDITION=free ;;
  2) EDITION=igpu ;;
  3) EDITION=dgpu ;;
  *) EDITION=$ED_AUTO ;;
esac

# --- 3. Imagen (local o descarga verificada) ---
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
  echo "$FILE" | grep -q YYYYMMDD && die "El catalogo aun no publica la imagen $EDITION. Genera y publica la imagen antes."
  mkdir -p "$DIST"
  log "Descargando $BASE$FILE ..."
  curl -fL -C - -o "$DIST/$FILE" "$BASE$FILE" || die "descarga fallida"
  if [ -n "$SHA" ]; then
    GOT=$(shasum -a 256 "$DIST/$FILE" | awk '{print $1}')
    [ "$GOT" = "$SHA" ] || die "SHA256 no coincide: $GOT (esperado $SHA)"
    log "SHA256 verificado"
  fi
  IMG="$DIST/$FILE"
fi
log "Imagen: $IMG"

# --- 4. Disco destino ---
echo ""
log "Discos externos disponibles:"
DISKS=$(diskutil list external physical 2>/dev/null | awk '/^\/dev\/disk[0-9]+$/ {print $1}' || true)
if [ -z "$DISKS" ]; then
  echo "  (no hay discos externos conectados)"
else
  for d in $DISKS; do
    INFO=$(diskutil info "$d" 2>/dev/null | awk -F': ' '/Device \/ Media Name|Disk Size|Protocol/ {gsub(/^ +/,""); print "     "$0}' | tr '\n' ' ')
    echo "   $d$INFO"
  done
fi
printf "Disco destino (ej. /dev/disk2): "; read TARGET || die "no se pudo leer"
diskutil info "$TARGET" >/dev/null 2>&1 || die "$TARGET no existe"
case "$DISKS" in *"$TARGET"*) ;; *) die "$TARGET no es un disco externo (por seguridad solo se graba en discos externos)" ;; esac
echo ""
echo "ATENCION: se BORRARA por completo $TARGET"
printf "Escribe SI para confirmar: "; read CONFIRM || die "no se pudo leer"
[ "$CONFIRM" = "SI" ] || die "cancelado por el usuario"

# --- 5. Grabacion ---
diskutil unmountDisk "$TARGET" >/dev/null 2>&1 || true
RAWTARGET=$(echo "$TARGET" | sed 's/\/dev\/disk/\/dev\/rdisk/')
SIZE=$(wc -c < "$IMG" | tr -d ' ')
log "Grabando $IMG ($((SIZE/1024/1024)) MB) en $RAWTARGET ..."
dd if="$IMG" of="$RAWTARGET" bs=1m 2>/dev/null || dd if="$IMG" of="$RAWTARGET" bs=1M 2>/dev/null || die "dd fallo"
sync
diskutil eject "$TARGET" >/dev/null 2>&1 || true
log "LISTO. Extrae y conecta el pendrive al PC destino y arranca desde el (F12/F11/ESC)."
exit 0
