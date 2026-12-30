#!/bin/sh
# TapeOS: instalador a disco interno (NVMe/SATA/eMMC, GPT/UEFI, dual-boot o MBR Legacy).
# Lo ejecuta stage0_init.sh cuando MODE=install (o mode=install en GRUB).
# Entorno esperado:
#   $T            -> directorio de payloads del volumen TapeOS (/tapeos/tapeos)
#   /tapeos_efi   -> volumen EFI del pendrive montado en ro (stage0 lo monta)
# Configuracion (tapeos.cfg o /proc/cmdline):
#   INSTALL_DISK=/dev/nvme0n1 (o sda), INSTALL_MODE=wipe|dualboot (alias TAPEOS_INSTALL_MODE),
#   ACTION=install|update, INSTALL_LAYOUT=auto|gpt|mbr, INSTALL_CONFIRM=1,
#   tapeos_install_confirm=<serial>.
# POSIX sh + busybox + herramientas musl de $T/installer/bin (sin bash).

log() {
  echo "install: $*"
  [ -w /dev/kmsg ] && echo "<6>tapeos-install: $*" > /dev/kmsg 2>/dev/null || true
}
die() {
  log "INSTALL FAILED: $*"
  echo "INSTALL FAILED: $*" >&2
  exit 1
}

T=${T:-/tapeos/tapeos}
[ -d "$T" ] || die "no se encuentra el directorio de payloads TapeOS (T=$T)"

# --- 1. Herramientas de particionado (musl, desde el propio volumen) y modulos ---
export PATH="$T/installer/bin:$PATH"
mkdir -p /lib
cp -a "$T/installer/lib/." /lib/ 2>/dev/null || true
for _tool in sfdisk mkfs.fat mke2fs blkid; do
  command -v "$_tool" >/dev/null 2>&1 || die "falta $_tool en $T/installer/bin (regenera con tools/fetch_installer_tools.sh)"
done

KVER=$(uname -r)
if [ ! -f "/lib/modules/$KVER/modules.dep" ] && [ -f "$T/modules/lib/modules/$KVER/modules.dep" ]; then
  mkdir -p "/lib/modules/$KVER"
  mount --bind "$T/modules/lib/modules/$KVER" "/lib/modules/$KVER" 2>/dev/null || true
fi
for _m in nvme ahci libahci ata_piix sdhci sdhci_pci sdhci_acpi cqhci mmc_block usbhid hid_generic; do
  modprobe -q "$_m" 2>/dev/null || true
done
mdev -s 2>/dev/null || true

# --- 2. Configuracion local y parametros de cmdline ---
[ -f "$T/tapeos.cfg" ] && . "$T/tapeos.cfg"
ACTION=${ACTION:-install}
INSTALL_MODE=${TAPEOS_INSTALL_MODE:-${INSTALL_MODE:-wipe}}
case "$INSTALL_MODE" in
  dual|dualboot) INSTALL_MODE=dualboot ;;
  wipe|"")       INSTALL_MODE=wipe ;;
  *)             die "INSTALL_MODE invalido: $INSTALL_MODE (usa wipe o dualboot)" ;;
esac
INSTALL_LAYOUT=${INSTALL_LAYOUT:-auto}
INSTALL_CONFIRM=${INSTALL_CONFIRM:-1}
CMD_CONFIRM=""
for _tok in $(cat /proc/cmdline 2>/dev/null); do
  case "$_tok" in
    tapeos_install_confirm=*) CMD_CONFIRM="${_tok#*=}" ;;
    tapeos_install_mode=*)
      _cm="${_tok#*=}"
      [ "$_cm" = "dual" ] && _cm="dualboot"
      INSTALL_MODE="$_cm"
      ;;
  esac
done

UEFI=0
[ -d /sys/firmware/efi ] && UEFI=1
log "instalador TapeOS: UEFI=$UEFI action=$ACTION mode=$INSTALL_MODE"

# --- 3. Utilidades de bloques y deteccion del pendrive de origen ---
whole_disk_of() {
  _p=${1#/dev/}
  [ -n "$_p" ] || return 0
  if [ -f "/sys/class/block/$_p/partition" ]; then
    _real=$(readlink -f "/sys/class/block/$_p" 2>/dev/null || true)
    _parent=$(dirname "$_real")
    echo "/dev/${_parent##*/}"
  elif [ -e "/sys/class/block/$_p" ]; then
    echo "/dev/$_p"
  fi
}

part_dev() {
  case "$1" in
    *[0-9]) echo "${1}p${2}" ;;
    *)      echo "${1}${2}" ;;
  esac
}

ensure_bdev() {
  _bd=$1
  _bn=${_bd#/dev/}
  _w=0
  while [ ! -b "$_bd" ] && [ $_w -lt 10 ]; do
    mdev -s 2>/dev/null || true
    if [ ! -b "$_bd" ] && [ -f "/sys/class/block/$_bn/dev" ]; then
      _mm=$(cat "/sys/class/block/$_bn/dev")
      mknod -m 660 "$_bd" b "${_mm%:*}" "${_mm#*:}" 2>/dev/null || true
    fi
    [ -b "$_bd" ] && break
    sleep 0.5
    _w=$((_w + 1))
  done
  [ -b "$_bd" ] || die "no aparecio el nodo de bloque $_bd"
}

STICK_PART=$(awk '$2 == "/tapeos" {print $1; exit}' /proc/mounts 2>/dev/null || true)
STICK_DEV=$(whole_disk_of "$STICK_PART")

write_boot_cfg() {
  _dst_cfg=$1
  if [ -f "$T/tapeos.cfg" ]; then
    if grep -q '^MODE=' "$T/tapeos.cfg" 2>/dev/null; then
      sed 's/^MODE=.*/MODE=boot/' "$T/tapeos.cfg" > "$_dst_cfg"
    else
      { echo "MODE=boot"; cat "$T/tapeos.cfg"; } > "$_dst_cfg"
    fi
  else
    echo "MODE=boot" > "$_dst_cfg"
  fi
}

copy_and_verify_payloads() {
  _dst_t=$1
  mkdir -p "$_dst_t"
  for _item in "$T"/*; do
    [ -e "$_item" ] || continue
    _base=${_item##*/}
    case "$_base" in
      install.sh|tapeos.cfg|logs) continue ;;
    esac
    rm -rf "$_dst_t/$_base" 2>/dev/null || true
    cp -a "$_item" "$_dst_t/$_base" || die "copia de $_base fallo"
  done
  mkdir -p "$_dst_t/logs"
  write_boot_cfg "$_dst_t/tapeos.cfg"

  log "Verifying payloads copiados ..."
  for _f in $(find "$T" -type f 2>/dev/null); do
    _rel=${_f#$T/}
    # Verificacion de integridad por tamano de los ficheros criticos
    case "$_rel" in
      install.sh|tapeos.cfg|logs/*) continue ;;
    esac
    _src_sz=$(stat -c %s "$_f" 2>/dev/null || wc -c < "$_f" | tr -d ' ')
    _dst_sz=$(stat -c %s "$_dst_t/$_rel" 2>/dev/null || echo -1)
    [ "$_src_sz" = "$_dst_sz" ] || die "verify failed for $_rel ($_src_sz vs $_dst_sz)"
    if command -v sha256sum >/dev/null 2>&1; then
      _src_hash=$(sha256sum "$_f" | awk '{print $1}')
      _dst_hash=$(sha256sum "$_dst_t/$_rel" | awk '{print $1}')
      [ -n "$_src_hash" ] && [ "$_src_hash" = "$_dst_hash" ] || die "SHA-256 verify failed for $_rel"
    else
      die "sha256sum unavailable; refusing unverified copy of $_rel"
    fi
  done

  chmod 0755 "$(dirname "$_dst_t")" "$_dst_t" 2>/dev/null || true
  chmod 0755 "$_dst_t"/*.sh "$_dst_t"/soft_gk "$_dst_t"/tapeos_lid_open "$_dst_t"/tapeos_fp \
    "$_dst_t"/tapeos_ddcci "$_dst_t"/tapeos_splash "$_dst_t"/tapeos_patch_diag \
    "$_dst_t"/crossystem "$_dst_t"/patched/*.so "$_dst_t"/vulkan/*.so "$_dst_t"/ksu/*.sh \
    "$_dst_t"/ksu/ksud "$_dst_t"/installer/bin/* 2>/dev/null || true
}

format_sys_part() {
  _sp=$1
  _max_sz=$(find "$T" -type f -exec stat -c %s {} + 2>/dev/null | sort -nr | head -n1)
  [ -n "$_max_sz" ] || _max_sz=0
  if [ "$_max_sz" -ge 4294967295 ]; then
    log "payload >= 4 GiB ($_max_sz B): formateando $_sp en ext4 (TAPEOS_SYS)"
    mke2fs -F -q -t ext4 -E nodiscard -m 0 -L TAPEOS_SYS "$_sp" || die "mke2fs en $_sp fallo"
  else
    mkfs.fat -F 32 -n TAPEOS_SYS "$_sp" >/dev/null || die "mkfs.fat en $_sp fallo"
  fi
}

find_kernel_src() {
  for _k in /tapeos_efi/EFI/BOOT/KERNELX64.EFI /tapeos/EFI/BOOT/BOOTX64.EFI /tapeos_efi/EFI/BOOT/BOOTX64.EFI "$T/BOOTX64.EFI"; do
    [ -f "$_k" ] && { echo "$_k"; return 0; }
  done
  return 1
}

# --- 4. Modo ACTION=update (actualizar instalacion existente sin tocar datos ni arranque ajeno) ---
if [ "$ACTION" = "update" ]; then
  UPD_SYS=""
  for _cand in $(blkid -t LABEL=TAPEOS_SYS -o device 2>/dev/null) $(blkid -t LABEL=TAPEOS -o device 2>/dev/null); do
    _wd=$(whole_disk_of "$_cand")
    [ -n "$STICK_DEV" ] && [ "$_wd" = "$STICK_DEV" ] && continue
    UPD_SYS=$_cand
    break
  done
  [ -n "$UPD_SYS" ] || die "no se encontro ninguna instalacion existente de TapeOS para actualizar"
  UPD_DISK=$(whole_disk_of "$UPD_SYS")
  log "actualizando instalacion en $UPD_SYS (disco $UPD_DISK)"

  mkdir -p /mnt/sys /mnt/efi
  mount -t vfat "$UPD_SYS" /mnt/sys || mount "$UPD_SYS" /mnt/sys || die "no se pudo montar $UPD_SYS"
  copy_and_verify_payloads /mnt/sys/tapeos

  KSRC=$(find_kernel_src || true)
  if [ -n "$KSRC" ]; then
    UPD_ESP=$(blkid -t LABEL=TAPEOS_EFI -o device 2>/dev/null | while read -r _p; do
      [ "$(whole_disk_of "$_p")" = "$UPD_DISK" ] && { echo "$_p"; break; }
    done)
    if [ -n "$UPD_ESP" ] && mount -t vfat "$UPD_ESP" /mnt/efi 2>/dev/null; then
      mkdir -p /mnt/efi/EFI/BOOT
      if [ -f /mnt/efi/EFI/BOOT/KERNELX64.EFI ]; then
        cp "$KSRC" /mnt/efi/EFI/BOOT/KERNELX64.EFI || die "no se pudo actualizar KERNELX64.EFI"
      else
        cp "$KSRC" /mnt/efi/EFI/BOOT/BOOTX64.EFI || die "no se pudo actualizar BOOTX64.EFI"
      fi
      umount /mnt/efi
    else
      # Dual-boot: buscar la ESP existente por GUID y actualizar SOLO EFI/tapeos/BOOTX64.EFI
      _esp_dev=$(sfdisk -d "$UPD_DISK" 2>/dev/null | awk 'tolower($0) ~ /type=c12a7328-f81f-11d2-ba4b-00a0c93ec93b/ {print $1; exit}')
      if [ -n "$_esp_dev" ] && mount -t vfat "$_esp_dev" /mnt/efi 2>/dev/null; then
        mkdir -p /mnt/efi/EFI/tapeos
        cp "$KSRC" /mnt/efi/EFI/tapeos/BOOTX64.EFI || die "no se pudo actualizar EFI/tapeos/BOOTX64.EFI"
        umount /mnt/efi
      fi
    fi
  fi

  umount /mnt/sys 2>/dev/null || true
  sync
  log "Update done."
  echo "Update done."
  exit 0
fi

# --- 5. Descubrimiento de discos internos (NVMe / eMMC / SATA, excluyendo USB y SD) ---
disk_bus_type() {
  _n=${1#/dev/}
  case "$_n" in
    nvme*)   echo "NVMe" ;;
    mmcblk*) echo "eMMC" ;;
    sd*|hd*) echo "SATA" ;;
    vd*)     echo "VirtIO" ;;
    *)       echo "Disk" ;;
  esac
}

disk_model() {
  _d=${1#/dev/}
  for _p in "/sys/class/block/$_d/device/model" "/sys/class/block/$_d/device/name"; do
    if [ -f "$_p" ]; then
      _m=$(tr -d '\r\n' < "$_p" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
      [ -n "$_m" ] && { echo "$_m"; return 0; }
    fi
  done
  echo "Generic Disk"
}

disk_serial() {
  _d=${1#/dev/}
  for _p in "/sys/class/block/$_d/device/serial" "/sys/block/$_d/device/serial" "/sys/class/block/$_d/device/cid"; do
    if [ -f "$_p" ]; then
      _s=$(tr -d '\r\n' < "$_p" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
      [ -n "$_s" ] && { echo "$_s"; return 0; }
    fi
  done
  disk_model "$1" | tr ' ' '_'
}

is_candidate_disk() {
  _n=$1
  _b="/sys/class/block/$_n"
  [ -e "$_b/device" ] || return 1
  [ ! -f "$_b/partition" ] || return 1
  case "$_n" in
    mmcblk*boot*|mmcblk*rpmb*) return 1 ;;
    nvme*|mmcblk*|sd*|hd*|vd*) ;;
    *) return 1 ;;
  esac
  [ "$(cat "$_b/removable" 2>/dev/null || echo 0)" = "0" ] || return 1
  _devpath=$(readlink -f "$_b/device" 2>/dev/null || true)
  case "$_devpath" in */usb[0-9]*/*) return 1 ;; esac
  case "$_n" in
    mmcblk*)
      _mtype=$(cat "$_b/device/type" 2>/dev/null || echo "")
      [ "$_mtype" = "MMC" ] || return 1
      ;;
  esac
  _dev="/dev/$_n"
  [ -n "$STICK_DEV" ] && [ "$_dev" = "$STICK_DEV" ] && return 1
  _sz=$(cat "$_b/size" 2>/dev/null || echo 0)
  [ "$_sz" -ge $(( 12 * 1024 * 1024 * 2 )) ] || return 1
  return 0
}

ALL_CANDS=""
NVME_CANDS=""
for _b in /sys/class/block/*; do
  [ -e "$_b" ] || continue
  _n=${_b##*/}
  if is_candidate_disk "$_n"; then
    ALL_CANDS="${ALL_CANDS:+$ALL_CANDS
}/dev/$_n"
    case "$_n" in
      nvme*) NVME_CANDS="${NVME_CANDS:+$NVME_CANDS
}/dev/$_n" ;;
    esac
  fi
done

TARGET=""
if [ -n "${INSTALL_DISK:-}" ]; then
  case "$INSTALL_DISK" in
    /dev/*) TARGET="$INSTALL_DISK" ;;
    *)      TARGET="/dev/$INSTALL_DISK" ;;
  esac
  [ -b "$TARGET" ] || die "INSTALL_DISK=$TARGET no existe"
  [ -n "$STICK_DEV" ] && [ "$TARGET" = "$STICK_DEV" ] && die "el disco destino coincide con el volumen TapeOS ($STICK_DEV)"
  is_candidate_disk "${TARGET#/dev/}" || die "$TARGET is not one of the internal candidate disks"
else
  [ -n "$ALL_CANDS" ] || die "no internal NVMe, eMMC or SATA disk found (>= 12 GiB)"
  _pool="$ALL_CANDS"
  [ -n "$NVME_CANDS" ] && _pool="$NVME_CANDS"
  _cnt=$(printf '%s\n' "$_pool" | grep -c '^/dev/' || true)
  if [ "$_cnt" -eq 1 ]; then
    TARGET=$(printf '%s\n' "$_pool" | head -n1)
  elif [ -z "$CMD_CONFIRM" ] && [ -t 0 ]; then
    echo "Discos internos disponibles:"
    _i=1
    for _c in $_pool; do
      echo "  $_i) $_c ($(disk_bus_type "$_c"), $(disk_model "$_c"), serial: $(disk_serial "$_c"))"
      _i=$((_i + 1))
    done
    printf "Elige el numero de disco destino: "
    read _sel || die "no se pudo leer la seleccion"
    TARGET=$(printf '%s\n' "$_pool" | sed -n "${_sel}p")
    [ -n "$TARGET" ] || die "seleccion invalida"
  else
    die "more than one internal disk found; set INSTALL_DISK in tapeos.cfg"
  fi
fi

BUS_TYPE=$(disk_bus_type "$TARGET")
MODEL=$(disk_model "$TARGET")
SERIAL=$(disk_serial "$TARGET")
echo "Target disk: $TARGET ($BUS_TYPE)"
log "model:  $MODEL"
log "serial: $SERIAL"
log "mode taken from tapeos.cfg: $INSTALL_MODE"

# --- 6. Validaciones previas para dual-boot (antes de escribir ni pedir confirmacion) ---
DUAL_ESP=""
if [ "$INSTALL_MODE" = "dualboot" ]; then
  _existing_to=$(blkid 2>/dev/null | grep "^$TARGET" | grep -E 'LABEL="TAPEOS(_SYS|_DATA)?"' || true)
  [ -z "$_existing_to" ] || die "Found an existing TapeOS install on $TARGET; never a second dual-boot (use ACTION=update)"

  _sfd=$(sfdisk -d "$TARGET" 2>/dev/null || true)
  echo "$_sfd" | grep -qi 'label: gpt' || die "dual-boot requiere un disco GPT con particion EFI existente"
  DUAL_ESP=$(echo "$_sfd" | awk 'tolower($0) ~ /type=c12a7328-f81f-11d2-ba4b-00a0c93ec93b/ {print $1; exit}')
  [ -n "$DUAL_ESP" ] && [ -b "$DUAL_ESP" ] || die "no se encontro la particion EFI (ESP) existente en $TARGET"

  _tot_sec=$(cat "/sys/class/block/${TARGET#/dev/}/size" 2>/dev/null || echo 0)
  _last_end=$(echo "$_sfd" | awk '
    /^\/dev\// {
      st=0; sz=0;
      for (i=1; i<=NF; i++) {
        if ($i ~ /^start=/) { sub(/^start=/, "", $i); gsub(/,/, "", $i); st=$i+0 }
        if ($i ~ /^size=/)  { sub(/^size=/, "", $i);  gsub(/,/, "", $i); sz=$i+0 }
      }
      if (st + sz > max) max = st + sz
    }
    END { print max+0 }')
  _free_sec=$(( _tot_sec - 34 - _last_end ))
  echo "Layout actual de $TARGET:"
  for _p in $(echo "$_sfd" | awk '/^\/dev\// {print $1}'); do
    _fst=$(blkid -s TYPE -o value "$_p" 2>/dev/null || echo "raw")
    echo "  $_p [$_fst]"
  done
  if [ "$_free_sec" -gt 0 ]; then
    echo "  [Unallocated free space] $(( _free_sec / 2048 )) MiB"
  fi
  if [ "$_free_sec" -lt $(( 17 * 1024 * 2048 )) ]; then
    die "dual-boot needs 17 GB unallocated free space at the end of $TARGET (only $(( _free_sec / 2097152 )) GB free)"
  fi
fi

# --- 7. Confirmacion destructiva por numero de serie ---
if [ "$INSTALL_CONFIRM" = "1" ]; then
  if [ -n "$CMD_CONFIRM" ]; then
    _ans="$CMD_CONFIRM"
  else
    echo ""
    if [ "$INSTALL_MODE" = "dualboot" ]; then
      echo "Se instalara TapeOS junto al sistema actual en el espacio libre de $TARGET."
    else
      echo "ATENCION: se va a BORRAR COMPLETAMENTE el disco $TARGET ($MODEL)."
    fi
    echo "Escribe su identificador para confirmar: $SERIAL"
    printf "> "
    read _ans || die "no se pudo leer la confirmacion"
  fi
  if [ "$_ans" != "$SERIAL" ]; then
    echo "Cancelled. Nothing was written."
    log "Cancelled. Nothing was written."
    exit 1
  fi
fi

# --- 8. Particionado y sistemas de archivos ---
ESP_SIZE_MB=512
SYS_SIZE_MB=8192
META_SIZE_MB=64
_disk=${TARGET#/dev/}

for _mp in /mnt/efi /mnt/sys /mnt/data; do umount "$_mp" 2>/dev/null || true; done
for _p in "/sys/class/block/${_disk}"/"${_disk}"*; do
  [ -d "$_p" ] || continue
  umount "/dev/${_p##*/}" 2>/dev/null || true
done
sync

USE_MBR=0
if [ "$INSTALL_MODE" = "wipe" ]; then
  if [ "$INSTALL_LAYOUT" = "mbr" ]; then
    USE_MBR=1
  elif [ "$INSTALL_LAYOUT" = "auto" ] && [ "$UEFI" = "0" ] && [ -f "$T/mbr_boot.bin" ]; then
    USE_MBR=1
  fi
fi

ESP_PART=""
SYS_PART=""
META_PART=""
DATA_PART=""

if [ "$INSTALL_MODE" = "dualboot" ]; then
  sfdisk --no-reread -f -q --append "$TARGET" <<SF || die "sfdisk --append fallo en $TARGET"
size=$((SYS_SIZE_MB * 2048)), type=EBD0A0A2-B9E5-4433-87C0-68B6B72699C7, name="TAPEOS_SYS"
size=+, type=0FC63DAF-8483-4772-8E79-3D69D8477DE4, name="TAPEOS_DATA"
SF
  partx -u "$TARGET" 2>/dev/null || true
  mdev -s 2>/dev/null || true
  sleep 1
  ESP_PART="$DUAL_ESP"
  _new_parts=$(sfdisk -d "$TARGET" 2>/dev/null | awk '
    /name="TAPEOS_SYS"/  { sys=$1 }
    /name="TAPEOS_DATA"/ { dat=$1 }
    END { print sys; print dat }')
  SYS_PART=$(printf '%s\n' "$_new_parts" | sed -n '1p')
  DATA_PART=$(printf '%s\n' "$_new_parts" | sed -n '2p')
  [ -n "$SYS_PART" ] && [ -n "$DATA_PART" ] || die "no se localizaron las particiones TAPEOS_SYS / TAPEOS_DATA tras sfdisk --append"
  ensure_bdev "$SYS_PART"
  ensure_bdev "$DATA_PART"

  log "creando sistemas de archivos (dual-boot, ESP existente intacta)"
  format_sys_part "$SYS_PART"
  mke2fs -F -q -t ext4 -E lazy_itable_init=1,lazy_journal_init=1,nodiscard -m 0 -L TAPEOS_DATA "$DATA_PART" || die "mke2fs en $DATA_PART fallo"
elif [ "$USE_MBR" = "1" ]; then
  printf 'label: dos\nstart=2048, size=%d, type=c, bootable\nsize=%d, type=c\nsize=+, type=83\n' \
    $((ESP_SIZE_MB * 2048)) $((SYS_SIZE_MB * 2048)) | sfdisk --no-reread -f -q "$TARGET" || die "sfdisk fallo (MBR)"
  [ -f "$T/mbr_boot.bin" ] && dd if="$T/mbr_boot.bin" of="$TARGET" bs=440 count=1 conv=notrunc 2>/dev/null || true
  [ -f "$T/core_gap.bin" ] && dd if="$T/core_gap.bin" of="$TARGET" bs=512 seek=1 conv=notrunc 2>/dev/null || true
  partx -u "$TARGET" 2>/dev/null || true
  mdev -s 2>/dev/null || true
  ESP_PART=$(part_dev "$TARGET" 1)
  SYS_PART=$(part_dev "$TARGET" 2)
  DATA_PART=$(part_dev "$TARGET" 3)
  ensure_bdev "$ESP_PART"
  ensure_bdev "$SYS_PART"
  ensure_bdev "$DATA_PART"

  log "creando sistemas de archivos (MBR Legacy)"
  mkfs.fat -F 32 -n TAPEOS_EFI "$ESP_PART" >/dev/null || die "mkfs.fat en $ESP_PART fallo"
  format_sys_part "$SYS_PART"
  mke2fs -F -q -t ext4 -E lazy_itable_init=1,lazy_journal_init=1,nodiscard -m 0 -L TAPEOS_DATA "$DATA_PART" || die "mke2fs en $DATA_PART fallo"
else
  printf 'label: gpt\nstart=2048, size=%d, type=C12A7328-F81F-11D2-BA4B-00A0C93EC93B, name="TAPEOS_EFI"\nsize=%d, type=EBD0A0A2-B9E5-4433-87C0-68B6B72699C7, name="TAPEOS_SYS"\nsize=%d, type=0FC63DAF-8483-4772-8E79-3D69D8477DE4, name="TAPEOS_META"\nsize=+, type=0FC63DAF-8483-4772-8E79-3D69D8477DE4, name="TAPEOS_DATA"\n' \
    $((ESP_SIZE_MB * 2048)) $((SYS_SIZE_MB * 2048)) $((META_SIZE_MB * 2048)) | sfdisk --no-reread -f -q "$TARGET" || die "sfdisk fallo (GPT wipe)"
  partx -u "$TARGET" 2>/dev/null || true
  mdev -s 2>/dev/null || true
  ESP_PART=$(part_dev "$TARGET" 1)
  SYS_PART=$(part_dev "$TARGET" 2)
  META_PART=$(part_dev "$TARGET" 3)
  DATA_PART=$(part_dev "$TARGET" 4)
  ensure_bdev "$ESP_PART"
  ensure_bdev "$SYS_PART"
  ensure_bdev "$META_PART"
  ensure_bdev "$DATA_PART"

  log "creando sistemas de archivos (GPT)"
  mkfs.fat -F 32 -n TAPEOS_EFI "$ESP_PART" >/dev/null || die "mkfs.fat en $ESP_PART fallo"
  format_sys_part "$SYS_PART"
  mke2fs -F -q -t ext4 -E nodiscard -m 0 -L TAPEOS_META "$META_PART" || die "mke2fs en $META_PART fallo"
  mke2fs -F -q -t ext4 -E lazy_itable_init=1,lazy_journal_init=1,nodiscard -m 0 -L TAPEOS_DATA "$DATA_PART" || die "mke2fs en $DATA_PART fallo"
fi

# --- 9. Copia y verificacion de payloads + cargador EFI ---
mkdir -p /mnt/efi /mnt/sys
mount -t vfat "$SYS_PART" /mnt/sys 2>/dev/null || mount -t ext4 "$SYS_PART" /mnt/sys || die "no se pudo montar $SYS_PART"
mount -t vfat "$ESP_PART" /mnt/efi || die "no se pudo montar $ESP_PART"

log "copiando payloads TapeOS a $SYS_PART ..."
copy_and_verify_payloads /mnt/sys/tapeos

if [ -z "$META_PART" ]; then
  log "creando imagen /metadata (64 MiB ext4) en TAPEOS_SYS ..."
  dd if=/dev/zero of=/mnt/sys/tapeos/metadata.img bs=1M count=64 status=none 2>/dev/null || \
    dd if=/dev/zero of=/mnt/sys/tapeos/metadata.img bs=1048576 count=64 2>/dev/null || die "no se pudo crear metadata.img"
  mke2fs -F -q -t ext4 -E nodiscard -m 0 -L TAPEOS_META /mnt/sys/tapeos/metadata.img || die "mke2fs metadata.img fallo"
fi

KSRC=$(find_kernel_src || true)
EFI_LOADER='\\EFI\\BOOT\\BOOTX64.EFI'
if [ "$INSTALL_MODE" = "dualboot" ]; then
  [ -n "$KSRC" ] || die "no se encontro BOOTX64.EFI para instalar en EFI/tapeos/"
  mkdir -p /mnt/efi/EFI/tapeos
  cp "$KSRC" /mnt/efi/EFI/tapeos/BOOTX64.EFI || die "copia de EFI/tapeos/BOOTX64.EFI fallo"
  EFI_LOADER='\\EFI\\tapeos\\BOOTX64.EFI'
else
  if [ -d /tapeos_efi ] && [ -n "$(ls -A /tapeos_efi 2>/dev/null)" ]; then
    cp -a /tapeos_efi/. /mnt/efi/ || die "copia de volumen EFI fallo"
  elif [ -n "$KSRC" ]; then
    mkdir -p /mnt/efi/EFI/BOOT
    cp "$KSRC" /mnt/efi/EFI/BOOT/BOOTX64.EFI || die "copia de BOOTX64.EFI fallo"
  else
    die "no se encontro el volumen EFI ni BOOTX64.EFI de origen"
  fi
fi
sync

# --- 10. Entrada de arranque UEFI ---
if [ "$UEFI" = 1 ] && command -v efibootmgr >/dev/null 2>&1; then
  _pnum=${ESP_PART#$TARGET}
  _pnum=${_pnum#p}
  [ -n "$_pnum" ] && efibootmgr -q -c -d "$TARGET" -p "$_pnum" -L "TapeOS" -l "$EFI_LOADER" 2>/dev/null \
    || log "efibootmgr no pudo crear la entrada (el arranque F12 sigue disponible)"
fi

umount /mnt/efi /mnt/sys 2>/dev/null || true
sync

if [ "$INSTALL_MODE" = "dualboot" ]; then
  log "TapeOS is installed on $TARGET alongside existing partitions."
  echo "TapeOS is installed on $TARGET alongside existing partitions."
else
  log "TapeOS is installed on $TARGET."
  echo "TapeOS is installed on $TARGET."
fi
echo "Reinicia el equipo y elige TapeOS en el menu de arranque."
exit 0

