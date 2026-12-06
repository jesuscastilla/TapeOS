#!/bin/sh
# Assemble a bootable TapeOS disk image (.img) for the 2 Framework editions:
#   - free : BIOS MBR Legacy + UEFI dual-bootable (Bliss OS / Android-x86 / AOSP, integrated or dedicated GPU)
#   - full : BIOS MBR Legacy + UEFI dual-bootable (Google services, integrated Intel/AMD + dedicated NVIDIA NVK / AMD RADV / Intel Arc)
#
# Usage:
#   sh framework/assemble/make_tapeos_image.sh --edition full [--profiles prof1,prof2] [--mbr] [--looper] [--persist N_GB] [OUT_DIR]
#   --persist N_GB: anade particion ext4 TAPEOS_DATA de N GiB (obligatoria con --looper)
set -e
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
OUT="$ROOT/dist"
EDITION="full"
PROVIDER="auto"
RECOVERY="auto"
LAYOUT="mbr"
MODE_TYPE="standard"
DATA_GB=32
PERSIST_GB=0
EXTRA_PROFILES=""

while [ $# -gt 0 ]; do
  case "$1" in
    --edition=*) EDITION="${1#*=}" ;;
    --edition) shift; EDITION="$1" ;;
    --provider=*) PROVIDER="${1#*=}" ;;
    --provider) shift; PROVIDER="$1" ;;
    --base=*|--recovery=*) RECOVERY="${1#*=}" ;;
    --base|--recovery) shift; RECOVERY="$1" ;;
    --profiles=*) EXTRA_PROFILES="${1#*=}" ;;
    --profiles) shift; EXTRA_PROFILES="$1" ;;
    --mbr) LAYOUT="mbr" ;;
    --gpt) LAYOUT="gpt" ;;
    --looper) MODE_TYPE="looper" ;;
    --data-size=*) DATA_GB="${1#*=}" ;;
    --data-size) shift; DATA_GB="$1" ;;
    --persist=*) PERSIST_GB="${1#*=}" ;;
    --persist) shift; PERSIST_GB="$1" ;;
    free|full|igpu|dgpu) EDITION="$1" ;;
    google|crostech|fydeos|androidx86) PROVIDER="$1" ;;
    ruby|lapis|moonstone|mica|quartz|fydeos-iris|fydeos-apu|fydeos-slim|fydeos-hd|openfyde|androidx86-9.0-r2|androidx86-8.1-r6|blissos-16-foss) RECOVERY="$1" ;;
    *) [ ! -e "$1" ] || [ -d "$1" ] && OUT="$1" ;;
  esac
  shift
done
case "$EDITION" in igpu|dgpu|standard) EDITION="full" ;; esac

if [ "$MODE_TYPE" = "looper" ] && [ "${PERSIST_GB:-0}" -le 0 ]; then
  echo "error: --looper requiere --persist N_GB (particion ext4 TAPEOS_DATA persistente)" >&2
  exit 1
fi
ED_DIR="$ROOT/framework/flavors/$EDITION"
RT_DIR="$ROOT/framework/base/runtime"
if [ ! -f "$ED_DIR/BOOTX64.EFI" ]; then
  FW_URL="https://github.com/jesuscastilla/TapeOS/releases/download/latest-build"
  if command -v curl >/dev/null 2>&1 && command -v unzip >/dev/null 2>&1; then
    echo "   Descargando paquete del Framework ($EDITION) desde Releases ..."
    mkdir -p "$ROOT/framework"
    curl -fL -o "$ROOT/framework/TapeOS-Framework-$EDITION.zip" "$FW_URL/TapeOS-Framework-$EDITION.zip" \
      && unzip -qo "$ROOT/framework/TapeOS-Framework-$EDITION.zip" -d "$ROOT/framework" \
      && rm -f "$ROOT/framework/TapeOS-Framework-$EDITION.zip" || true
    if [ ! -f "$RT_DIR/stage0_init.sh" ] || [ ! -d "$RT_DIR/installer" ]; then
      curl -fL -o "$ROOT/framework/TapeOS-Runtime.zip" "$FW_URL/TapeOS-Runtime.zip" \
        && unzip -qo "$ROOT/framework/TapeOS-Runtime.zip" -d "$ROOT/framework" \
        && rm -f "$ROOT/framework/TapeOS-Runtime.zip" || true
    fi
  fi
fi
[ -f "$ED_DIR/BOOTX64.EFI" ] || { echo "Missing $ED_DIR/BOOTX64.EFI (run framework/kernel/build_editions.sh $EDITION first)" >&2; exit 1; }

if [ "$RECOVERY" = "auto" ]; then
  if [ "$PROVIDER" = "auto" ] && [ "$EDITION" != "free" ]; then
    for _cand in moonstone ruby lapis mica quartz; do
      if [ -d "$ROOT/base_sources/$_cand/parts" ]; then
        RECOVERY="$_cand"
        PROVIDER="google"
        break
      fi
    done
  fi
  if [ "$RECOVERY" = "auto" ]; then
    REC_JSON=$(python3 "$ROOT/tools/fetch_base.py" --recommend --provider "$PROVIDER" --edition "$EDITION")
    RECOVERY=$(printf '%s' "$REC_JSON" | python3 -c 'import json,sys; d=json.load(sys.stdin)["selected"]; print(d.get("id") or d.get("codename"))')
    PROVIDER=$(printf '%s' "$REC_JSON" | python3 -c 'import json,sys; print(json.load(sys.stdin)["provider"])')
  fi
fi

NAME="TapeOS-${EDITION}-${RECOVERY}-$(date +%Y%m%d)"
STAGE="$OUT/$NAME.stage"
mkdir -p "$OUT"
rm -rf "$STAGE"
mkdir -p "$STAGE/efi/EFI/BOOT" "$STAGE/efi/boot/grub" "$STAGE/sys/EFI/BOOT" "$STAGE/sys/tapeos"

echo "== [1/3] Preparing base system payload ($PROVIDER / $RECOVERY) for edition '$EDITION'"
T="$STAGE/sys/tapeos"
case "$RECOVERY" in
  androidx86-*|android-x86-*|blissos-*|cm-x86-*)
    if [ ! -f "$ROOT/base_sources/free/system.efs" ] && [ ! -f "$ROOT/base_sources/free/system.sfs" ] && [ ! -f "$ROOT/base_sources/free/system.img" ]; then
      python3 "$ROOT/tools/fetch_base.py" --live --download "$RECOVERY"
    fi
    if [ -f "$ROOT/base_sources/free/system.efs" ]; then
      cp "$ROOT/base_sources/free/system.efs" "$T/system.efs"
    elif [ -f "$ROOT/base_sources/free/system.sfs" ]; then
      cp "$ROOT/base_sources/free/system.sfs" "$T/system.sfs"
    elif [ -f "$ROOT/base_sources/free/system.img" ]; then
      cp "$ROOT/base_sources/free/system.img" "$T/system.img"
    else
      echo "Missing extracted AOSP rootfs in base_sources/free/" >&2; exit 1
    fi
    [ -f "$ROOT/base_sources/free/ramdisk.img" ] && cp "$ROOT/base_sources/free/ramdisk.img" "$T/ramdisk.img" || true
    ;;
  fydeos-*|openfyde)
    if [ ! -f "$ROOT/base_sources/$RECOVERY/rootfs.img" ]; then
      python3 "$ROOT/tools/fetch_base.py" --live --download "$RECOVERY"
    fi
    [ -f "$ROOT/base_sources/$RECOVERY/rootfs.img" ] || { echo "Missing base_sources/$RECOVERY/rootfs.img" >&2; exit 1; }
    cp "$ROOT/base_sources/$RECOVERY/rootfs.img" "$T/rootfs.img"
    ;;
  *)
    P="$ROOT/base_sources/$RECOVERY/parts"
    if [ ! -f "$P/system_a.img" ]; then
      python3 "$ROOT/tools/fetch_base.py" --live --provider "$PROVIDER" --download "$RECOVERY"
    fi
    echo "   Using GoogleBook OS recovery board: $RECOVERY ($P)"
    if [ -f "$ROOT/build/super-$RECOVERY.img" ] && [ -f "$ROOT/build/super-$RECOVERY.layout" ]; then
      cp "$ROOT/build/super-$RECOVERY.img" "$T/super.img"
      cp "$ROOT/build/super-$RECOVERY.layout" "$T/super.layout"
    else
      for n in system_a vendor_a product_a system_ext_a system_dlkm_a vendor_dlkm_a; do
        [ -f "$P/$n.img" ] || { echo "Missing $P/$n.img" >&2; exit 1; }
      done
      python3 "$ROOT/tools/make_super.py" "$T/super.img" "$T/super.layout" \
        system_a="$P/system_a.img" vendor_a="$P/vendor_a.img" product_a="$P/product_a.img" \
        system_ext_a="$P/system_ext_a.img" system_dlkm_a="$P/system_dlkm_a.img" vendor_dlkm_a="$P/vendor_dlkm_a.img"
    fi
    ;;
esac

echo "== [2/3] Injecting TapeOS Framework ($EDITION) + 67 hardware profiles"
if [ -f "$RT_DIR/efi/grubx64.efi" ]; then
  cp "$RT_DIR/efi/grubx64.efi" "$STAGE/efi/EFI/BOOT/BOOTX64.EFI"
  cp "$ED_DIR/BOOTX64.EFI" "$STAGE/efi/EFI/BOOT/KERNELX64.EFI"
else
  cp "$ED_DIR/BOOTX64.EFI" "$STAGE/efi/EFI/BOOT/BOOTX64.EFI"
  cp "$ED_DIR/BOOTX64.EFI" "$STAGE/efi/EFI/BOOT/KERNELX64.EFI"
fi
cp "$ED_DIR/BOOTX64.EFI" "$STAGE/sys/EFI/BOOT/BOOTX64.EFI"
cp "$ED_DIR/grub/grub.cfg" "$STAGE/efi/boot/grub/grub.cfg"
cp "$ED_DIR/grub/grub.cfg" "$STAGE/efi/EFI/BOOT/grub.cfg"
[ -f "$RT_DIR/display/bootsplash.png" ] && cp "$RT_DIR/display/bootsplash.png" "$STAGE/efi/boot/grub/bootsplash.png"
cp "$ED_DIR/tapeos.cfg" "$T/tapeos.cfg"

if [ -n "$EXTRA_PROFILES" ]; then
  python3 "$ROOT/framework/assemble/render_boot_config.py" --edition "$EDITION" --profiles "$EXTRA_PROFILES" --out "$STAGE/bootcfg"
  cp "$STAGE/bootcfg/grub.cfg" "$STAGE/efi/boot/grub/grub.cfg"
  cp "$STAGE/bootcfg/grub.cfg" "$STAGE/efi/EFI/BOOT/grub.cfg"
  cp "$STAGE/bootcfg/tapeos.cfg" "$T/tapeos.cfg"
  rm -rf "$STAGE/bootcfg"
fi
[ "$MODE_TYPE" = "looper" ] && sed -i 's/^MODE=.*/MODE=boot/' "$T/tapeos.cfg"

cp -R "$ED_DIR/modules" "$T/modules"
cp -R "$ED_DIR/kmod" "$T/kmod"
cp -R "$ROOT/framework/base/profiles" "$T/profiles"

for f in stage0_init.sh load_profiles.sh hwdetect.sh hook.sh optimize.sh mask_vendor_modules.sh \
         native_zygote.sh apex_patch.sh early_patch.sh crossystem system_ext_manifest.xml \
         bootdisk.img tapeos_lid_open soft_gk tapeos_fp tapeos_ddcci tapeos_splash tapeos_patch_diag; do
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
DATA_MB=$((PERSIST_GB * 1024))
if [ "$LAYOUT" = "mbr" ]; then
  [ -f "$RT_DIR/bios/mbr_boot.bin" ] && cp "$RT_DIR/bios/mbr_boot.bin" "$STAGE/mbr_boot.bin"
  [ -f "$RT_DIR/bios/core_gap.bin" ] && cp "$RT_DIR/bios/core_gap.bin" "$STAGE/core_gap.bin"
fi
pack_disk_image() {
  set -e
  cd "$OUT"
  S="$NAME.stage"
  EFI_MB=256; SYS_MB=7168
  rm -f p1.fat p2.part p3.ext4 "$NAME.img"
  truncate -s ${EFI_MB}M p1.fat; mkfs.fat -F 32 -n TAPEOS_EFI p1.fat >/dev/null; mcopy -s -i p1.fat "$S"/efi/* ::/

  MAX_FILE=$(find "$S/sys" -type f -exec stat -c %s {} + 2>/dev/null | sort -nr | head -n1)
  [ -n "$MAX_FILE" ] || MAX_FILE=0
  truncate -s ${SYS_MB}M p2.part
  if [ "$MAX_FILE" -ge 4294967295 ]; then
    echo "   [aviso] payload >= 4 GiB ($MAX_FILE B): formateando TAPEOS en ext4 para superar el limite de FAT32"
    SYS_MBR_TYPE=83
    SYS_GPT_TYPE=0FC63DAF-8483-4772-8E79-3D69D8477DE4
    chmod 0755 "$S" "$S/sys" "$S/sys/tapeos" 2>/dev/null || true
    find "$S/sys/tapeos" -type d -exec chmod 0755 {} + 2>/dev/null || true
    chmod 0755 "$S/sys/tapeos"/*.sh "$S/sys/tapeos"/soft_gk "$S/sys/tapeos"/tapeos_lid_open \
      "$S/sys/tapeos"/tapeos_fp "$S/sys/tapeos"/tapeos_ddcci "$S/sys/tapeos"/tapeos_splash \
      "$S/sys/tapeos"/tapeos_patch_diag "$S/sys/tapeos"/crossystem "$S/sys/busybox" \
      "$S/sys/tapeos"/patched/*.so "$S/sys/tapeos"/vulkan/*.so "$S/sys/tapeos"/ksu/*.sh \
      "$S/sys/tapeos"/ksu/ksud "$S/sys/tapeos"/installer/bin/* 2>/dev/null || true
    mke2fs -F -q -t ext4 -E nodiscard -m 0 -L TAPEOS -d "$S/sys" p2.part
  else
    SYS_MBR_TYPE=c
    SYS_GPT_TYPE=EBD0A0A2-B9E5-4433-87C0-68B6B72699C7
    mkfs.fat -F 32 -n TAPEOS p2.part >/dev/null
    mcopy -s -i p2.part "$S"/sys/* ::/
  fi

  if [ "$DATA_MB" -gt 0 ]; then
    truncate -s ${DATA_MB}M p3.ext4
    mke2fs -F -q -t ext4 -E nodiscard -m 0 -L TAPEOS_DATA p3.ext4
  fi
  TOTAL_MB=$(( EFI_MB + SYS_MB + 2 ))
  [ "$DATA_MB" -gt 0 ] && TOTAL_MB=$(( TOTAL_MB + DATA_MB ))
  truncate -s $(( TOTAL_MB * 1048576 )) "$NAME.img"

  if [ "$LAYOUT" = "mbr" ]; then
    if [ "$DATA_MB" -gt 0 ]; then
      printf "label: dos\nstart=2048, size=$((EFI_MB*2048)), type=c, bootable\nsize=$((SYS_MB*2048)), type=${SYS_MBR_TYPE}\nsize=$((DATA_MB*2048)), type=83\n" | sfdisk -q "$NAME.img"
    else
      printf "label: dos\nstart=2048, size=$((EFI_MB*2048)), type=c, bootable\nsize=$((SYS_MB*2048)), type=${SYS_MBR_TYPE}\n" | sfdisk -q "$NAME.img"
    fi
    [ -f "$S/mbr_boot.bin" ] && dd if="$S/mbr_boot.bin" of="$NAME.img" bs=440 count=1 conv=notrunc status=none
    [ -f "$S/core_gap.bin" ] && dd if="$S/core_gap.bin" of="$NAME.img" bs=512 seek=1 conv=notrunc status=none
  else
    if [ "$DATA_MB" -gt 0 ]; then
      printf "label: gpt\nstart=2048, size=$((EFI_MB*2048)), type=C12A7328-F81F-11D2-BA4B-00A0C93EC93B, name=\"TAPEOS_EFI\"\nsize=$((SYS_MB*2048)), type=${SYS_GPT_TYPE}, name=\"TAPEOS\"\nsize=$((DATA_MB*2048)), type=0FC63DAF-8483-4772-8E79-3D69D8477DE4, name=\"TAPEOS_DATA\"\n" | sfdisk -q "$NAME.img"
    else
      printf "label: gpt\nstart=2048, size=$((EFI_MB*2048)), type=C12A7328-F81F-11D2-BA4B-00A0C93EC93B, name=\"TAPEOS_EFI\"\nsize=$((SYS_MB*2048)), type=${SYS_GPT_TYPE}, name=\"TAPEOS\"\n" | sfdisk -q "$NAME.img"
    fi
  fi

  dd if=p1.fat of="$NAME.img" bs=1M seek=1 conv=notrunc,sparse status=none
  dd if=p2.part of="$NAME.img" bs=1M seek=$((1 + EFI_MB)) conv=notrunc,sparse status=none
  [ "$DATA_MB" -gt 0 ] && dd if=p3.ext4 of="$NAME.img" bs=1M seek=$((1 + EFI_MB + SYS_MB)) conv=notrunc,sparse status=none || true
  rm -f p1.fat p2.part p3.ext4
}

if command -v mkfs.fat >/dev/null 2>&1 && command -v mcopy >/dev/null 2>&1 && command -v sfdisk >/dev/null 2>&1 && [ "$(uname -s)" = "Linux" ]; then
  (pack_disk_image)
elif command -v docker >/dev/null 2>&1; then
  docker run --rm --platform linux/amd64 -v "$OUT":/o alpine:latest sh -c '
    set -e
    apk add -q mtools dosfstools sfdisk coreutils e2fsprogs >/dev/null
    cd /o; S='"$NAME"'.stage; LAYOUT='"$LAYOUT"'
    EFI_MB=256; SYS_MB=7168; DATA_MB='"$DATA_MB"'
    rm -f p1.fat p2.part p3.ext4 '"$NAME"'.img
    truncate -s ${EFI_MB}M p1.fat; mkfs.fat -F 32 -n TAPEOS_EFI p1.fat >/dev/null; mcopy -s -i p1.fat $S/efi/* ::/

    MAX_FILE=$(find "$S/sys" -type f -exec stat -c %s {} + 2>/dev/null | sort -nr | head -n1)
    [ -n "$MAX_FILE" ] || MAX_FILE=0
    truncate -s ${SYS_MB}M p2.part
    if [ "$MAX_FILE" -ge 4294967295 ]; then
      echo "   [aviso] payload >= 4 GiB ($MAX_FILE B): formateando TAPEOS en ext4 para superar el limite de FAT32"
      SYS_MBR_TYPE=83
      SYS_GPT_TYPE=0FC63DAF-8483-4772-8E79-3D69D8477DE4
      chmod 0755 "$S" "$S/sys" "$S/sys/tapeos" 2>/dev/null || true
      find "$S/sys/tapeos" -type d -exec chmod 0755 {} + 2>/dev/null || true
      chmod 0755 "$S/sys/tapeos"/*.sh "$S/sys/tapeos"/soft_gk "$S/sys/tapeos"/tapeos_lid_open \
        "$S/sys/tapeos"/tapeos_fp "$S/sys/tapeos"/tapeos_ddcci "$S/sys/tapeos"/tapeos_splash \
        "$S/sys/tapeos"/tapeos_patch_diag "$S/sys/tapeos"/crossystem "$S/sys/busybox" \
        "$S/sys/tapeos"/patched/*.so "$S/sys/tapeos"/vulkan/*.so "$S/sys/tapeos"/ksu/*.sh \
        "$S/sys/tapeos"/ksu/ksud "$S/sys/tapeos"/installer/bin/* 2>/dev/null || true
      mke2fs -F -q -t ext4 -E nodiscard -m 0 -L TAPEOS -d "$S/sys" p2.part
    else
      SYS_MBR_TYPE=c
      SYS_GPT_TYPE=EBD0A0A2-B9E5-4433-87C0-68B6B72699C7
      mkfs.fat -F 32 -n TAPEOS p2.part >/dev/null
      mcopy -s -i p2.part $S/sys/* ::/
    fi

    if [ "$DATA_MB" -gt 0 ]; then
      truncate -s ${DATA_MB}M p3.ext4
      mke2fs -F -q -t ext4 -E nodiscard -m 0 -L TAPEOS_DATA p3.ext4
    fi
    TOTAL_MB=$(( EFI_MB + SYS_MB + 2 ))
    [ "$DATA_MB" -gt 0 ] && TOTAL_MB=$(( TOTAL_MB + DATA_MB ))
    truncate -s $(( TOTAL_MB * 1048576 )) '"$NAME"'.img

    if [ "$LAYOUT" = "mbr" ]; then
      if [ "$DATA_MB" -gt 0 ]; then
        printf "label: dos\nstart=2048, size=$((EFI_MB*2048)), type=c, bootable\nsize=$((SYS_MB*2048)), type=${SYS_MBR_TYPE}\nsize=$((DATA_MB*2048)), type=83\n" | sfdisk -q '"$NAME"'.img
      else
        printf "label: dos\nstart=2048, size=$((EFI_MB*2048)), type=c, bootable\nsize=$((SYS_MB*2048)), type=${SYS_MBR_TYPE}\n" | sfdisk -q '"$NAME"'.img
      fi
      [ -f "$S/mbr_boot.bin" ] && dd if="$S/mbr_boot.bin" of='"$NAME"'.img bs=440 count=1 conv=notrunc status=none
      [ -f "$S/core_gap.bin" ] && dd if="$S/core_gap.bin" of='"$NAME"'.img bs=512 seek=1 conv=notrunc status=none
    else
      if [ "$DATA_MB" -gt 0 ]; then
        printf "label: gpt\nstart=2048, size=$((EFI_MB*2048)), type=C12A7328-F81F-11D2-BA4B-00A0C93EC93B, name=\"TAPEOS_EFI\"\nsize=$((SYS_MB*2048)), type=${SYS_GPT_TYPE}, name=\"TAPEOS\"\nsize=$((DATA_MB*2048)), type=0FC63DAF-8483-4772-8E79-3D69D8477DE4, name=\"TAPEOS_DATA\"\n" | sfdisk -q '"$NAME"'.img
      else
        printf "label: gpt\nstart=2048, size=$((EFI_MB*2048)), type=C12A7328-F81F-11D2-BA4B-00A0C93EC93B, name=\"TAPEOS_EFI\"\nsize=$((SYS_MB*2048)), type=${SYS_GPT_TYPE}, name=\"TAPEOS\"\n" | sfdisk -q '"$NAME"'.img
      fi
    fi

    dd if=p1.fat of='"$NAME"'.img bs=1M seek=1 conv=notrunc,sparse status=none
    dd if=p2.part of='"$NAME"'.img bs=1M seek=$((1 + EFI_MB)) conv=notrunc,sparse status=none
    [ "$DATA_MB" -gt 0 ] && dd if=p3.ext4 of='"$NAME"'.img bs=1M seek=$((1 + EFI_MB + SYS_MB)) conv=notrunc,sparse status=none || true
    rm -f p1.fat p2.part p3.ext4'
else
  echo "error: instala mtools + dosfstools + util-linux (sfdisk) o docker para empaquetar la imagen .img" >&2
  exit 1
fi

rm -rf "$STAGE"
(cd "$OUT" && sha256sum "$NAME.img" > "$NAME.img.sha256" && cat "$NAME.img.sha256")
echo "TapeOS image ready: $OUT/$NAME.img"
