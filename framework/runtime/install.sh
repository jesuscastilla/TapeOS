#!/bin/sh
# TapeOS: instalador a disco interno (NVMe/SATA/eMMC, GPT/UEFI o MBR Legacy).
# Lo ejecuta stage0_init.sh cuando MODE=install. Entorno esperado:
#   $T            -> directorio de payloads del volumen TapeOS (/tapeos/tapeos)
#   /tapeos_efi   -> volumen EFI del pendrive montado en ro (opcional; stage0 lo monta)
# Configuracion (tapeos.cfg): INSTALL_DISK=/dev/nvme0n1, INSTALL_MODE=wipe|dual,
#   INSTALL_CONFIRM=1 (pedir el identificador del disco antes de borrarlo).
# POSIX sh + busybox + herramientas musl de $T/installer/bin (sin bash).
log() { echo "<7>tapeos-install: $*" > /dev/kmsg; }
die() { log "FATAL: $*"; echo "ERROR: $*" >&2; exit 1; }

T=${T:-/tapeos/tapeos}
[ -d "$T" ] || die "no se encuentra el directorio de payloads TapeOS (T=$T)"

# --- 1. Herramientas de particionado (musl, desde el propio volumen) ---
export PATH="$T/installer/bin:$PATH"
mkdir -p /lib
cp -a "$T/installer/lib/." /lib/ 2>/dev/null || true
for _tool in sfdisk mkfs.fat mke2fs blkid; do
  command -v "$_tool" >/dev/null 2>&1 || die "falta $_tool en $T/installer/bin (regenera con tools/fetch_installer_tools.sh)"
done

# --- 2. Configuracion local ---
[ -f "$T/tapeos.cfg" ] && . "$T/tapeos.cfg"
INSTALL_MODE="${INSTALL_MODE:-wipe}"
INSTALL_CONFIRM="${INSTALL_CONFIRM:-1}"
UEFI=0
[ -d /sys/firmware/efi ] && UEFI=1
log "instalador TapeOS: UEFI=$UEFI mode=$INSTALL_MODE"

# --- 3. Disco destino ---
# Identificar el disco del propio volumen TapeOS para no borrarlo nunca
STICK_DEV=$(awk '$2 == " /tapeos " {print $1}' /proc/mounts 2>/dev/null)
STICK_DEV=${STICK_DEV%%[0-9]}
STICK_DEV=${STICK_DEV%/}     # /dev/sda1 -> /dev/sda

disk_serial() {
  _d=${1#/dev/}
  for _p in "/sys/class/block/$_d/device/serial" "/sys/block/$_d/device/serial"; do
    [ -f "$_p" ] && { tr -d '\r\n' < "$_p"; return 0; }
  done
  [ -f "/sys/class/block/$_d/device/model" ] && tr -d '\r\n' < "/sys/class/block/$_d/device/model" || echo "?"
}

candidates() {
  for _b in /sys/class/block/*; do
    _n=${_b##*/}
    [ -f "$_b/device" ] || continue
    [ "$(cat "$_b/removable" 2>/dev/null || echo 0)" = 0 ] || continue
    case "$_n" in sd*|nvme*|mmcblk*|vd*|hd*) ;; *) continue ;; esac
    [ "${_n%[0-9]}" = "$_n" ] || continue    # solo discos, no particiones
    _dev=/dev/$_n
    [ "$_dev" = "$STICK_DEV" ] && continue
    _sz=$(cat "/sys/class/block/$_n/size" 2>/dev/null || echo 0)
    [ "$_sz" -ge $(( 12 * 1024 * 1024 * 2 )) ] || continue
    echo "$_dev"
  done
}

TARGET=${INSTALL_DISK:-}
if [ -z "$TARGET" ]; then
  _cands=$(candidates)
  [ -n "$_cands" ] || die "no se encontro ningun disco interno de 12 GB o mas"
  if [ "$(echo "$_cands" | wc -l)" -gt 1 ]; then
    echo "Discos internos disponibles:"
    _i=1
    for _c in $_cands; do
      echo "  $_i) $_c  ($(disk_serial "$_c"))"
      _i=$((_i+1))
    done
    printf "Elige el numero de disco destino: "
    read _sel || die "no se pudo leer la seleccion"
    TARGET=$(echo "$_cands" | sed -n "${_sel}p")
    [ -n "$TARGET" ] || die "seleccion invalida"
  else
    TARGET=$(echo "$_cands" | head -n1)
  fi
fi
[ -b "$TARGET" ] || die "el disco destino $TARGET no existe"
case "$TARGET" in *"$STICK_DEV"*) die "el disco destino coincide con el volumen TapeOS" ;; esac
log "disco destino: $TARGET ($(disk_serial "$TARGET"))"

# Confirmacion destructiva (solo en modo wipe)
if [ "$INSTALL_MODE" = "wipe" ] && [ "${INSTALL_CONFIRM:-1}" = 1 ]; then
  _ser=$(disk_serial "$TARGET")
  echo ""
  echo "ATENCION: se va a BORRAR COMPLETAMENTE el disco $TARGET."
  echo "Escribe su identificador para confirmar: $_ser"
  printf "> "
  read _ans || die "no se pudo leer la confirmacion"
  [ "$_ans" = "$_ser" ] || die "la confirmacion no coincide; operacion cancelada"
fi

# --- 4. Particionado ---
ESP_SIZE_MB=512
SYS_SIZE_MB=7168
_disk=${TARGET#/dev/}

# Desmontar lo que hubiera montado del disco destino
for _mp in /mnt/efi /mnt/sys /mnt/data; do umount "$_mp" 2>/dev/null || true; done
for _p in "/sys/class/block/${_disk}"/*; do
  [ -d "$_p" ] || continue
  umount "/dev/${_p##*/}" 2>/dev/null || true
done
sync

if [ "$UEFI" = 1 ]; then
  if [ "$INSTALL_MODE" = "wipe" ]; then
    printf 'label: gpt\nstart=2048, size=%d, type=C12A7328-F81F-11D2-BA4B-00A0C93EC93B, name="TAPEOS_EFI"\nsize=%d, type=EBD0A0A2-B9E5-4433-87C0-68B6B72699C7, name="TAPEOS"\n' \
      $((ESP_SIZE_MB * 2048)) $((SYS_SIZE_MB * 2048)) | sfdisk --no-reread -f "$TARGET" || die "sfdisk fallo (GPT wipe)"
  else
    # dual-boot: anadir TAPEOS y TAPEOS_DATA al final del disco (requiere espacio libre)
    sfdisk --no-reread -f -q --append "$TARGET" <<SF || die "sfdisk --append fallo: crea espacio sin particionar al final del disco"
size=$((SYS_SIZE_MB * 2048)), type=EBD0A0A2-B9E5-4433-87C0-68B6B72699C7, name="TAPEOS"
size=+, type=0FC63DAF-8483-4772-8E79-3D69D8477DE4, name="TAPEOS_DATA"
SF
  fi
  partx -u "$TARGET" 2>/dev/null || true
  sleep 2
  ESP_PART=$(blkid -t LABEL=TAPEOS_EFI -o device 2>/dev/null | grep "^$TARGET" | head -n1 || true)
  SYS_PART=$(blkid -t LABEL=TAPEOS -o device 2>/dev/null | grep "^$TARGET" | head -n1 || true)
  DATA_PART=$(blkid -t LABEL=TAPEOS_DATA -o device 2>/dev/null | grep "^$TARGET" | head -n1 || true)
  [ -n "$SYS_PART" ] || die "no se localizo la particion TAPEOS recien creada (¿falta partx?)"
else
  # BIOS Legacy MBR: esquema completo con sector de arranque GRUB
  [ "$INSTALL_MODE" = "wipe" ] || die "en BIOS Legacy solo se soporta instalacion completa (INSTALL_MODE=wipe)"
  printf 'label: dos\nstart=2048, size=%d, type=c, bootable\nsize=%d, type=c\nsize=+, type=83\n' \
    $((ESP_SIZE_MB * 2048)) $((SYS_SIZE_MB * 2048)) | sfdisk --no-reread -f "$TARGET" || die "sfdisk fallo (MBR)"
  [ -f "$T/mbr_boot.bin" ] && dd if="$T/mbr_boot.bin" of="$TARGET" bs=440 count=1 conv=notrunc 2>/dev/null || true
  [ -f "$T/core_gap.bin" ] && dd if="$T/core_gap.bin" of="$TARGET" bs=512 seek=1 conv=notrunc 2>/dev/null || true
  partx -u "$TARGET" 2>/dev/null || true
  sleep 2
  ESP_PART="${TARGET}1"
  SYS_PART="${TARGET}2"
  DATA_PART="${TARGET}3"
fi

# --- 5. Sistemas de archivos ---
log "creando sistemas de archivos"
mkfs.fat -F 32 -n TAPEOS_EFI "$ESP_PART" >/dev/null || die "mkfs.fat en $ESP_PART fallo"
mkfs.fat -F 32 -n TAPEOS "$SYS_PART" >/dev/null || die "mkfs.fat en $SYS_PART fallo"
mke2fs -F -q -t ext4 -m 0 -L TAPEOS_DATA "$DATA_PART" || die "mke2fs en $DATA_PART fallo"

# --- 6. Copia de payloads ---
mkdir -p /mnt/efi /mnt/sys
mount -t vfat "$SYS_PART" /mnt/sys || die "no se pudo montar $SYS_PART"
mount -t vfat "$ESP_PART" /mnt/efi || die "no se pudo montar $ESP_PART"

log "copiando payloads TapeOS (puede tardar varios minutos)"
mkdir -p /mnt/sys/tapeos
cp -a "$T/." /mnt/sys/tapeos/ || die "copia de payloads fallo"
mkdir -p /mnt/sys/tapeos/logs

if [ -d /tapeos_efi ] && [ -n "$(ls -A /tapeos_efi 2>/dev/null)" ]; then
  cp -a /tapeos_efi/. /mnt/efi/ || die "copia de EFI fallo"
else
  log "sin volumen EFI de origen; solo se instala el arranque de particion"
fi

# Verificacion de integridad por tamano de los ficheros criticos
for _f in super.img system.efs system.sfs system.img; do
  [ -f "$T/$_f" ] || continue
  _src=$(stat -c %s "$T/$_f" 2>/dev/null || echo 0)
  _dst=$(stat -c %s "/mnt/sys/tapeos/$_f" 2>/dev/null || echo 0)
  [ "$_src" = "$_dst" ] || die "verificacion fallida para $_f ($_src vs $_dst)"
done
sync

# --- 7. Entrada de arranque UEFI ---
if [ "$UEFI" = 1 ] && command -v efibootmgr >/dev/null 2>&1; then
  _pnum=${ESP_PART#$TARGET}
  [ -n "$_pnum" ] && efibootmgr -q -c -d "$TARGET" -p "$_pnum" -L "TapeOS" -l '\\EFI\\BOOT\\BOOTX64.EFI' 2>/dev/null \
    || log "efibootmgr no pudo crear la entrada (el arranque manual F12 sigue disponible)"
fi

umount /mnt/efi /mnt/sys 2>/dev/null || true
sync
log "instalacion completada en $TARGET. Reinicia y elige TapeOS en el menu de arranque."
echo ""
echo "TapeOS instalado en $TARGET."
echo "Reinicia el equipo y elige la entrada TapeOS (o el disco) en el menu de arranque."
exit 0

