#!/bin/sh
# Assemble a bootable TapeOS disk image (.img) for any of the 3 Framework editions:
#   - free : BIOS MBR Legacy + UEFI dual-bootable (Android-x86 / AOSP system.sfs or system.img)
#   - igpu : UEFI GPT (or --mbr) with integrated Intel/AMD graphics stack
#   - dgpu : UEFI GPT (or --mbr) with dedicated NVIDIA NVK + AMD RADV + Intel Arc stack
#
# Usage:
#   sh tools/make_tapeos_image.sh --edition dgpu [--profiles prof1,prof2] [--mbr] [--looper] [--persist N_GB] [OUT_DIR]
#   --persist N_GB: anade particion ext4 TAPEOS_DATA de N GiB (obligatoria con --looper)
set -e
ROOT=$(cd "$(dirname "$0")/.." && pwd)
OUT="$ROOT/dist"
EDITION="dgpu"
RECOVERY="auto"
LAYOUT="gpt"
MODE_TYPE="standard"
DATA_GB=32
PERSIST_GB=0
EXTRA_PROFILES=""

while [ $# -gt 0 ]; do
  case "$1" in
    --edition=*) EDITION="${1#*=}" ;;
    --edition) shift; EDITION="$1" ;;
    --recovery=*) RECOVERY="${1#*=}" ;;
    --recovery) shift; RECOVERY="$1" ;;
    --profiles=*) EXTRA_PROFILES="${1#*=}" ;;
    --profiles) shift; EXTRA_PROFILES="$1" ;;
    --mbr) LAYOUT="mbr" ;;
    --gpt) LAYOUT="gpt" ;;
    --looper) MODE_TYPE="looper" ;;
    --data-size=*) DATA_GB="${1#*=}" ;;
    --data-size) shift; DATA_GB="$1" ;;
    --persist=*) PERSIST_GB="${1#*=}" ;;
    --persist) shift; PERSIST_GB="$1" ;;
    free|igpu|dgpu) EDITION="$1" ;;
    ruby|lapis|moonstone|mica|quartz) RECOVERY="$1" ;;
    *) [ ! -e "$1" ] || [ -d "$1" ] && OUT="$1" ;;
  esac
  shift
done

[ "$EDITION" = "free" ] && LAYOUT="mbr"
if [ "$MODE_TYPE" = "looper" ] && [ "${PERSIST_GB:-0}" -le 0 ]; then
  echo "error: --looper requiere --persist N_GB (particion ext4 TAPEOS_DATA persistente)" >&2
  exit 1
fi
ED_DIR="$ROOT/framework/editions/$EDITION"
RT_DIR="$ROOT/framework/runtime"
[ -f "$ED_DIR/BOOTX64.EFI" ] || { echo "Missing $ED_DIR/BOOTX64.EFI (run framework/kernel/build_editions.sh $EDITION first)" >&2; exit 1; }

NAME="TapeOS-${EDITION}-$(date +%Y%m%d)"
STAGE="$OUT/$NAME.stage"
mkdir -p "$OUT"
rm -rf "$STAGE"
mkdir -p "$STAGE/efi/EFI/BOOT" "$STAGE/efi/boot/grub" "$STAGE/sys/EFI/BOOT" "$STAGE/sys/tapeos"

echo "== [1/3] Preparing base system payload for edition '$EDITION'"
T="$STAGE/sys/tapeos"
if [ "$EDITION" = "free" ]; then
  if [ -f "$ROOT/base_sources/free/system.efs" ]; then
    cp "$ROOT/base_sources/free/system.efs" "$T/system.efs"
    [ -f "$ROOT/base_sources/free/ramdisk.img" ] && cp "$ROOT/base_sources/free/ramdisk.img" "$T/ramdisk.img"
  elif [ -f "$ROOT/base_sources/free/system.sfs" ]; then
    cp "$ROOT/base_sources/free/system.sfs" "$T/system.sfs"
  elif [ -f "$ROOT/base_sources/free/system.img" ]; then
    cp "$ROOT/base_sources/free/system.img" "$T/system.img"
  else
    echo "Missing Free AOSP base in base_sources/free/ (system.efs, system.sfs, or system.img)" >&2; exit 1
  fi
else
  if [ "$RECOVERY" = "auto" ]; then
    for _cand in moonstone ruby lapis mica quartz; do
      if [ -d "$ROOT/base_sources/$_cand/parts" ]; then
        RECOVERY="$_cand"
        break
      fi
    done
  fi
  P="$ROOT/base_sources/$RECOVERY/parts"
  echo "   Using recovery board: $RECOVERY ($P)"
  if [ -f "$ROOT/build/super-$RECOVERY.img" ] && [ -f "$ROOT/build/super-$RECOVERY.layout" ]; then
    cp "$ROOT/build/super-$RECOVERY.img" "$T/super.img"
    cp "$ROOT/build/super-$RECOVERY.layout" "$T/super.layout"
  else
    for n in system_a vendor_a product_a system_ext_a system_dlkm_a vendor_dlkm_a; do
      [ -f "$P/$n.img" ] || { echo "Missing $P/$n.img (run: python tools/fetch_base.py --download $RECOVERY)" >&2; exit 1; }
    done
    python3 "$ROOT/tools/make_super.py" "$T/super.img" "$T/super.layout" \
      system_a="$P/system_a.img" vendor_a="$P/vendor_a.img" product_a="$P/product_a.img" \
      system_ext_a="$P/system_ext_a.img" system_dlkm_a="$P/system_dlkm_a.img" vendor_dlkm_a="$P/vendor_dlkm_a.img"
  fi
fi

echo "== [2/3] Injecting TapeOS Framework ($EDITION) + 67 hardware profiles"
cp "$ED_DIR/BOOTX64.EFI" "$STAGE/efi/EFI/BOOT/BOOTX64.EFI"
cp "$ED_DIR/BOOTX64.EFI" "$STAGE/sys/EFI/BOOT/BOOTX64.EFI"
cp "$ED_DIR/grub/grub.cfg" "$STAGE/efi/boot/grub/grub.cfg"
cp "$ED_DIR/grub/grub.cfg" "$STAGE/efi/EFI/BOOT/grub.cfg"
[ -f "$RT_DIR/display/bootsplash.png" ] && cp "$RT_DIR/display/bootsplash.png" "$STAGE/efi/boot/grub/bootsplash.png"
cp "$ED_DIR/tapeos.cfg" "$T/tapeos.cfg"

if [ -n "$EXTRA_PROFILES" ]; then
  PROFS_SP=$(echo "$EXTRA_PROFILES" | tr ',' ' ')
  sed -i "s|options=[^ ]*|options=$EXTRA_PROFILES|g" "$STAGE/efi/boot/grub/grub.cfg" "$STAGE/efi/EFI/BOOT/grub.cfg"
  sed -i "s|^PROFILES=.*|PROFILES=\"$PROFS_SP\"|" "$T/tapeos.cfg"
fi
[ "$MODE_TYPE" = "looper" ] && sed -i 's/^MODE=.*/MODE=boot/' "$T/tapeos.cfg"

cp -R "$ED_DIR/modules" "$T/modules"
cp -R "$ED_DIR/kmod" "$T/kmod"
cp -R "$ROOT/framework/profiles" "$T/profiles"

for f in stage0_init.sh load_profiles.sh hwdetect.sh hook.sh optimize.sh mask_vendor_modules.sh \
         native_zygote.sh apex_patch.sh early_patch.sh crossystem system_ext_manifest.xml \
         bootdisk.img tapeos_lid_open soft_gk tapeos_fp; do
  [ -f "$RT_DIR/$f" ] && cp "$RT_DIR/$f" "$T/$f"
done
for d in audio display vulkan patched firmware ksu installer surface thermal a11y; do
  [ -d "$RT_DIR/$d" ] && cp -R "$RT_DIR/$d" "$T/$d"
done
[ -f "$RT_DIR/busybox" ] && cp "$RT_DIR/busybox" "$STAGE/sys/busybox"
# Payloads para el instalador a disco (install.sh): sector MBR + core_gap y el propio script
[ -f "$RT_DIR/install.sh" ] && cp "$RT_DIR/install.sh" "$T/install.sh"
[ -f "$RT_DIR/bios/mbr_boot.bin" ] && cp "$RT_DIR/bios/mbr_boot.bin" "$T/mbr_boot.bin"
[ -f "$RT_DIR/bios/core_gap.bin" ] && cp "$RT_DIR/bios/core_gap.bin" "$T/core_gap.bin"
mkdir -p "$T/logs"

echo "== [3/3] Packing disk image ($LAYOUT, $MODE_TYPE) -> $OUT/$NAME.img"
if [ "$LAYOUT" = "mbr" ]; then
  cp "$RT_DIR/bios/mbr_boot.bin" "$STAGE/mbr_boot.bin"
  cp "$RT_DIR/bios/core_gap.bin" "$STAGE/core_gap.bin"
  DATA_MB=$((PERSIST_GB * 1024))
  docker run --rm --platform linux/amd64 -v "$OUT":/o alpine:latest sh -c '
    set -e
    apk add -q mtools dosfstools sfdisk coreutils e2fsprogs >/dev/null
    cd /o; S='"$NAME"'.stage
    EFI_MB=256; SYS_MB=7168; DATA_MB='"$DATA_MB"'
    rm -f p1.fat p2.fat p3.ext4 '"$NAME"'.img
    truncate -s ${EFI_MB}M p1.fat; mkfs.fat -F 32 -n TAPEOS_EFI p1.fat >/dev/null; mcopy -s -i p1.fat $S/efi/* ::/
    truncate -s ${SYS_MB}M p2.fat; mkfs.fat -F 32 -n TAPEOS p2.fat >/dev/null; mcopy -s -i p2.fat $S/sys/* ::/
    if [ "$DATA_MB" -gt 0 ]; then
      truncate -s ${DATA_MB}M p3.ext4
      mke2fs -F -q -t ext4 -E nodiscard -m 0 -L TAPEOS_DATA p3.ext4
    fi
    TOTAL_MB=$(( EFI_MB + SYS_MB + 2 ))
    [ "$DATA_MB" -gt 0 ] && TOTAL_MB=$(( TOTAL_MB + DATA_MB ))
    truncate -s $(( TOTAL_MB * 1048576 )) '"$NAME"'.img
    if [ "$DATA_MB" -gt 0 ]; then
      printf "label: dos\nstart=2048, size=$((EFI_MB*2048)), type=c, bootable\nsize=$((SYS_MB*2048)), type=c\nsize=$((DATA_MB*2048)), type=83\n" | sfdisk -q '"$NAME"'.img
    else
      printf "label: dos\nstart=2048, size=$((EFI_MB*2048)), type=c, bootable\nsize=$((SYS_MB*2048)), type=c\n" | sfdisk -q '"$NAME"'.img
    fi
    dd if=$S/mbr_boot.bin of='"$NAME"'.img bs=440 count=1 conv=notrunc status=none
    dd if=$S/core_gap.bin of='"$NAME"'.img bs=512 seek=1 conv=notrunc status=none
    dd if=p1.fat of='"$NAME"'.img bs=1M seek=1 conv=notrunc,sparse status=none
    dd if=p2.fat of='"$NAME"'.img bs=1M seek=$((1 + EFI_MB)) conv=notrunc,sparse status=none
    [ "$DATA_MB" -gt 0 ] && dd if=p3.ext4 of='"$NAME"'.img bs=1M seek=$((1 + EFI_MB + SYS_MB)) conv=notrunc,sparse status=none || true
    rm -f p1.fat p2.fat p3.ext4'
else
  DATA_MB=$((PERSIST_GB * 1024))
  docker run --rm --platform linux/amd64 -v "$OUT":/o alpine:latest sh -c '
    set -e
    apk add -q mtools dosfstools sfdisk coreutils e2fsprogs >/dev/null
    cd /o; S='"$NAME"'.stage
    EFI_MB=256; SYS_MB=7168; DATA_MB='"$DATA_MB"'
    rm -f p1.fat p2.fat p3.ext4 '"$NAME"'.img
    truncate -s ${EFI_MB}M p1.fat; mkfs.fat -F 32 -n TAPEOS_EFI p1.fat >/dev/null; mcopy -s -i p1.fat $S/efi/* ::/
    truncate -s ${SYS_MB}M p2.fat; mkfs.fat -F 32 -n TAPEOS p2.fat >/dev/null; mcopy -s -i p2.fat $S/sys/* ::/
    if [ "$DATA_MB" -gt 0 ]; then
      truncate -s ${DATA_MB}M p3.ext4
      mke2fs -F -q -t ext4 -E nodiscard -m 0 -L TAPEOS_DATA p3.ext4
    fi
    TOTAL_MB=$(( EFI_MB + SYS_MB + 2 ))
    [ "$DATA_MB" -gt 0 ] && TOTAL_MB=$(( TOTAL_MB + DATA_MB ))
    truncate -s $(( TOTAL_MB * 1048576 )) '"$NAME"'.img
    if [ "$DATA_MB" -gt 0 ]; then
      printf "label: gpt\nstart=2048, size=$((EFI_MB*2048)), type=C12A7328-F81F-11D2-BA4B-00A0C93EC93B, name=\"TAPEOS_EFI\"\nsize=$((SYS_MB*2048)), type=EBD0A0A2-B9E5-4433-87C0-68B6B72699C7, name=\"TAPEOS\"\nsize=$((DATA_MB*2048)), type=0FC63DAF-8483-4772-8E79-3D69D8477DE4, name=\"TAPEOS_DATA\"\n" | sfdisk -q '"$NAME"'.img
    else
      printf "label: gpt\nstart=2048, size=$((EFI_MB*2048)), type=C12A7328-F81F-11D2-BA4B-00A0C93EC93B, name=\"TAPEOS_EFI\"\nsize=$((SYS_MB*2048)), type=EBD0A0A2-B9E5-4433-87C0-68B6B72699C7, name=\"TAPEOS\"\n" | sfdisk -q '"$NAME"'.img
    fi
    dd if=p1.fat of='"$NAME"'.img bs=1M seek=1 conv=notrunc,sparse status=none
    dd if=p2.fat of='"$NAME"'.img bs=1M seek=$((1 + EFI_MB)) conv=notrunc,sparse status=none
    [ "$DATA_MB" -gt 0 ] && dd if=p3.ext4 of='"$NAME"'.img bs=1M seek=$((1 + EFI_MB + SYS_MB)) conv=notrunc,sparse status=none || true
    rm -f p1.fat p2.fat p3.ext4'
fi

rm -rf "$STAGE"
(cd "$OUT" && sha256sum "$NAME.img" > "$NAME.img.sha256" && cat "$NAME.img.sha256")
echo "TapeOS image ready: $OUT/$NAME.img"
