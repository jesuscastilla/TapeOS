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

catalog_field() {
  _ed=$1
  _key=$2
  if [ -x /usr/bin/python3 ] && /usr/bin/python3 -c 'import sys' >/dev/null 2>&1; then
    /usr/bin/python3 -c 'import json,sys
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

# --- 1. Equipo (informativo) ---
CPU=$(sysctl -n machdep.cpu.brand_string 2>/dev/null || echo "CPU desconocida")
ARCH=$(uname -m)
log "Equipo: $CPU ($ARCH)"
case "$ARCH" in
  arm64) echo "AVISO: este Mac es Apple Silicon; TapeOS es x86_64. La imagen se graba para usarla en un PC, no en este Mac." ;;
esac
# Los Macs Intel sin AVX2 necesitan TapeOS Free si el destino es este mismo Mac
ED_AUTO="full"
if [ "$ARCH" = "x86_64" ]; then
  FEAT="$(sysctl -n machdep.cpu.features 2>/dev/null || true) $(sysctl -n machdep.cpu.leaf7_features 2>/dev/null || true)"
  printf '%s' "$FEAT" | tr '[:upper:]' '[:lower:]' | grep -q avx2 2>/dev/null || ED_AUTO=free
fi

# --- 2. Edicion ---
log "Edicion recomendada: $ED_AUTO"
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

# --- 3. Servidor oficial + Construccion del Framework e imagen .img ---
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
    sh "$ROOT/framework/assemble/make_tapeos_image.sh" --edition "$EDITION" --provider "$PROVIDER" "$DIST"
    IMG=$(ls -t "$DIST"/TapeOS-$EDITION-*.img 2>/dev/null | head -n1 || true)
  fi
fi

if [ -z "$IMG" ]; then
  BASE=$(sed -n 's/.*"imagesBaseUrl"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$CONFIG" 2>/dev/null || true)
  [ -n "$BASE" ] || die "No se pudo construir localmente la imagen (requiere python3 + docker en macOS) ni hay imagesBaseUrl configurado"
  BASE="${BASE%/}/"
  FILE=$(catalog_field "$EDITION" "file")
  SHA=$(catalog_field "$EDITION" "sha256")
  [ -n "$FILE" ] || die "El catalogo installer/assets/images.json no tiene la edicion $EDITION"
  echo "$FILE" | grep -q YYYYMMDD && die "El catalogo aun no publica la imagen $EDITION."
  command -v curl >/dev/null 2>&1 || die "se necesita curl para descargar la imagen"
  mkdir -p "$DIST"
  log "Descargando ${BASE}${FILE} ..."
  curl -fL -C - -o "$DIST/$FILE" "${BASE}${FILE}" || die "descarga fallida"
  if [ -n "$SHA" ]; then
    GOT=$(shasum -a 256 "$DIST/$FILE" | awk '{print $1}')
    [ "$GOT" = "$SHA" ] || { rm -f "$DIST/$FILE"; die "SHA256 no coincide: $GOT (esperado $SHA)"; }
    log "SHA256 verificado"
  fi
  IMG="$DIST/$FILE"
fi
log "Imagen: $IMG"

# --- 4. Disco destino ---
echo ""
log "Discos externos disponibles:"
DISKS=$(diskutil list external physical 2>/dev/null | awk '/^\/dev\/disk[0-9]+(\s|$)/ {print $1}' || true)
if [ -z "$DISKS" ]; then
  die "no hay discos externos conectados. Conecta un pendrive USB y vuelve a intentarlo."
fi
for d in $DISKS; do
  INFO=$(diskutil info "$d" 2>/dev/null | awk -F': ' '/Device \/ Media Name|Disk Size|Protocol/ {gsub(/^ +/,""); print "     "$0}' | tr '\n' ' ')
  echo "   $d$INFO"
done
printf "Disco destino (ej. /dev/disk2): "; read TARGET || die "no se pudo leer"
diskutil info "$TARGET" >/dev/null 2>&1 || die "$TARGET no existe"
printf '%s\n' "$DISKS" | grep -qxF "$TARGET" || die "$TARGET no es un disco externo (por seguridad solo se graba en discos externos)"

SIZE=$(wc -c < "$IMG" | tr -d ' ')
DISK_BYTES=$(diskutil info "$TARGET" 2>/dev/null | awk -F'[()]' '/Disk Size:/ {gsub(/[^0-9]/, "", $2); print $2; exit}' || echo 0)
if [ "${DISK_BYTES:-0}" -gt 0 ] && [ "$DISK_BYTES" -lt "$SIZE" ]; then
  die "capacidad insuficiente en $TARGET ($((DISK_BYTES/1024/1024)) MB < $((SIZE/1024/1024)) MB)"
fi

echo ""
echo "ATENCION: se BORRARA por completo $TARGET"
printf "Escribe SI para confirmar: "; read CONFIRM || die "no se pudo leer"
[ "$CONFIRM" = "SI" ] || die "cancelado por el usuario"

# --- 5. Grabacion (requiere sudo en macOS para /dev/rdiskN) ---
SUDO=""
[ "$(id -u)" = 0 ] || SUDO="sudo"
$SUDO diskutil unmountDisk "$TARGET" >/dev/null || die "no se pudo desmontar $TARGET"
RAWTARGET=$(printf '%s' "$TARGET" | sed 's|^/dev/disk|/dev/rdisk|')
log "Grabando $IMG ($((SIZE/1024/1024)) MB) en $RAWTARGET (puede pedir contrasena de macOS) ..."
$SUDO dd if="$IMG" of="$RAWTARGET" bs=1m status=progress 2>/dev/null || $SUDO dd if="$IMG" of="$RAWTARGET" bs=1m || die "dd fallo"
sync
diskutil eject "$TARGET" >/dev/null 2>&1 || true
log "LISTO. Extrae y conecta el pendrive al PC destino y arranca desde el (F12/F11/ESC)."
exit 0
