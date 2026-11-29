#!/bin/busybox sh
# TapeOS stage0 initramfs: universal hardware profile bring-up, partition mount
# (supports both TapeOS Free SquashFS/ext4/OverlayFS and TapeOS Standard dynamic super.img),
# boot diagnostics, and switch_root to Android init.
export PATH=/bin:/sbin
/bin/busybox --install -s /bin
mount -t proc proc /proc
mount -t sysfs sysfs /sys
mount -t tmpfs -o mode=0755 tmpfs /dev

mknod -m 600 /dev/console c 5 1
mknod -m 600 /dev/kmsg c 1 11
mknod -m 666 /dev/null c 1 3
mknod -m 620 /dev/tty0 c 4 0
mknod -m 620 /dev/tty1 c 4 1
echo "1 1 1 1" > /proc/sys/kernel/printk 2>/dev/null || true
exec </dev/console >/dev/console 2>&1

log() { echo "<7>tapeos-stage0: $*" > /dev/kmsg; }
shell() {
  log "DROPPING TO SHELL ($1). Type 'exit' to continue."
  setsid cttyhack sh </dev/tty1 >/dev/tty1 2>&1
}
fail() { log "FATAL: $*"; shell "failure"; }

log "=== TapeOS boot, kernel $(uname -r) ==="
mdev -s
mknod -m 660 /dev/loop-control c 10 237 2>/dev/null
for i in $(seq 0 15); do mknod -m 660 /dev/loop$i b 7 $i 2>/dev/null; done
mkdir -p -m 0755 /dev/socket /dev/block /dev/pts /dev/dm-user /dev/mapper
mknod -m 600 /dev/mapper/control c 10 236 2>/dev/null
mknod -m 600 /dev/device-mapper c 10 236 2>/dev/null

# Early storage & bus profiles from embedded /etc/tapeos-profiles
if [ -f /etc/tapeos-profiles/load_profiles.sh ]; then
  . /etc/tapeos-profiles/load_profiles.sh
  tapeos_profiles_run early
fi

log "searching for TapeOS system volume ..."
VOLDEV=""
for i in $(seq 1 60); do
  mdev -s
  for lbl in TAPEOS TAPEOS_FREE TAPEOS_SYS; do
    VOLDEV=$(findfs LABEL=$lbl 2>/dev/null)
    [ -n "$VOLDEV" ] && break 2
  done
  sleep 1
done
[ -n "$VOLDEV" ] || fail "no TapeOS volume found after 60s (blocks: $(ls /sys/class/block | tr '\n' ' '))"
log "found tapeos volume at $VOLDEV"

mkdir -p /tapeos
mount -t vfat -o rw,flush,umask=000 "$VOLDEV" /tapeos 2>/dev/null \
  || mount -t ext4 -o rw,noatime "$VOLDEV" /tapeos 2>/dev/null \
  || mount -o ro "$VOLDEV" /tapeos \
  || fail "mount $VOLDEV failed"

T=/tapeos/tapeos
[ -d "$T" ] || T=/tapeos

N=1; while [ -e "$T/logs/boot-$N" ]; do N=$((N+1)); done
L="$T/logs/boot-$N"; mkdir -p "$L" 2>/dev/null || L=/tmp

[ -f "$T/tapeos.cfg" ] && . "$T/tapeos.cfg"

# Permitir override desde GRUB / linea de comandos del kernel (mode=install|boot|live)
for _tok in $(cat /proc/cmdline 2>/dev/null); do
  case "$_tok" in
    mode=*|tapeos.mode=*) MODE="${_tok#*=}" ;;
  esac
done

[ "${LOAD_I915:-1}" = 0 ] && MODOPTS="${MODOPTS:+$MODOPTS }blacklist=i915"

# Bind full kernel module tree for $(uname -r) and run modular hardware profiles + modalias coldplug
# BEFORE branching on MODE=install so NVMe/VMD, eMMC, SATA and USB keyboards are ready.
KVER=$(uname -r)
if [ -f "$T/modules/lib/modules/$KVER/modules.dep" ]; then
  mkdir -p "/lib/modules/$KVER"
  mount --bind "$T/modules/lib/modules/$KVER" "/lib/modules/$KVER" 2>/dev/null && \
    log "bound module tree $KVER"
fi
[ -d "$T/firmware" ] && echo -n "$T/firmware" > /sys/module/firmware_class/parameters/path 2>/dev/null || true

if [ -f "$T/load_profiles.sh" ]; then
  . "$T/load_profiles.sh"
elif [ -f /etc/tapeos-profiles/load_profiles.sh ]; then
  . /etc/tapeos-profiles/load_profiles.sh
fi

if command -v tapeos_profiles_run >/dev/null 2>&1; then
  tapeos_profiles_run modopts
  tapeos_profiles_run load
fi

_hw_wait=8
[ "${MODE:-ask}" = "install" ] && _hw_wait=0
if [ -f "$T/hwdetect.sh" ]; then
  . "$T/hwdetect.sh"
  tapeos_hwdetect "$_hw_wait"
else
  find /sys/devices -name modalias 2>/dev/null | xargs cat 2>/dev/null | sort -u | xargs modprobe -a -b -q 2>/dev/null || true
  mdev -s 2>/dev/null || true
fi

command -v tapeos_profiles_run >/dev/null 2>&1 && tapeos_profiles_run post

# MODE semantics (from tapeos.cfg or kernel cmdline mode=):
#   boot | live | ask  -> arrancar Android desde el volumen TapeOS (el menu de eleccion es GRUB)
#   install            -> ejecutar el instalador a disco interno ($T/install.sh) y apagar
case "${MODE:-ask}" in
  install)
    if [ -f "$T/install.sh" ]; then
      log "MODE=install: ejecutando el instalador a disco de TapeOS"
      mkdir -p /tapeos_efi
      EFIDEV=$(findfs LABEL=TAPEOS_EFI 2>/dev/null || findfs LABEL=EFI 2>/dev/null || true)
      [ -n "$EFIDEV" ] && mount -o ro "$EFIDEV" /tapeos_efi 2>/dev/null || true
      if T="$T" sh "$T/install.sh"; then
        dmesg > "$L/stage0-dmesg.txt" 2>/dev/null || true
        umount /tapeos_efi 2>/dev/null || true
        sync
        grep -q 'tapeos_install_confirm=' /proc/cmdline 2>/dev/null || sleep 3
        poweroff -f 2>/dev/null || halt -f 2>/dev/null || exit 0
      else
        dmesg > "$L/stage0-dmesg.txt" 2>/dev/null || true
        umount /tapeos_efi 2>/dev/null || true
        sync
        grep -q 'tapeos_install_confirm=' /proc/cmdline 2>/dev/null || sleep 5
        poweroff -f 2>/dev/null || fail "install.sh termino con error"
      fi
    else
      fail "MODE=install pero $T/install.sh no existe en el volumen TapeOS"
    fi
    ;;
  boot|live|ask|"")
    ;;
  *)
    log "MODE='$MODE' desconocido; arrancando Android (modos validos: boot, live, ask, install)"
    ;;
esac

modprobe -q zram 2>/dev/null || true

# Mount rootfs:
#   1) Android-x86 / Bliss OS FOSS (system.efs EROFS, system.sfs SquashFS, or system.img + optional ramdisk.img)
#   2) GoogleBook OS / Aluminium OS via Google o cros.tech (super.img dynamic EROFS partitions: moonstone/ruby/lapis/mica/quartz)
#   3) FydeOS / openFyde (rootfs.img GPT ROOT-A with OverlayFS + TapeOS modules/firmware)
IS_FYDE_ROOTFS=0
mkdir -p /new /dev/block/by-name

unpack_aosp_ramdisk_if_needed() {
  # Legacy Android-x86 (e.g. 9.0-r2) mounts /system directly (bin/init, no /init at root)
  # and provides root skeleton + /init inside ramdisk.img.
  if [ ! -x /new/system/bin/init ] && [ ! -x /new/init ] && [ -x /new/bin/init ]; then
    if [ -f "$T/ramdisk.img" ]; then
      log "unpacking legacy Android-x86 ramdisk.img + mounting /system"
      mkdir -p /new_root
      mount -t tmpfs -o mode=0755 tmpfs /new_root
      (cd /new_root && (gzip -dc "$T/ramdisk.img" 2>/dev/null || cat "$T/ramdisk.img") | cpio -idm 2>/dev/null) || true
      mkdir -p /new_root/system /new_root/data /new_root/cache /new_root/mnt /new_root/proc /new_root/sys /new_root/dev
      mount --move /new /new_root/system
      mount --move /new_root /new
    elif [ -x /new/bin/init ]; then
      ln -sf /bin/init /new/init 2>/dev/null || true
    fi
  elif [ ! -x /new/init ] && [ -x /new/system/bin/init ]; then
    ln -sf /system/bin/init /new/init 2>/dev/null || true
  fi
}

if [ -f "$T/system.efs" ]; then
  log "mounting TapeOS Free modern AOSP system.efs (EROFS)"
  mkdir -p /efs
  losetup -r /dev/loop0 "$T/system.efs" || fail "losetup system.efs failed"
  if mount -t erofs -o ro /dev/loop0 /efs 2>/dev/null || mount -t squashfs -o ro /dev/loop0 /efs 2>/dev/null; then
    if [ -f /efs/system.img ]; then
      losetup -r /dev/loop1 /efs/system.img || fail "losetup inner system.img failed"
      mount -t erofs -o ro /dev/loop1 /new 2>/dev/null || mount -o ro /dev/loop1 /new || fail "mount inner system.img failed"
    else
      mount --bind /efs /new
    fi
  else
    fail "mount system.efs failed"
  fi
  unpack_aosp_ramdisk_if_needed
elif [ -f "$T/system.sfs" ]; then
  log "mounting TapeOS Free Android-x86 system.sfs (SquashFS)"
  mkdir -p /sfs
  losetup -r /dev/loop0 "$T/system.sfs" || fail "losetup system.sfs failed"
  mount -t squashfs -o ro /dev/loop0 /sfs || fail "mount system.sfs failed"
  if [ -f /sfs/system.img ]; then
    losetup -r /dev/loop1 /sfs/system.img || fail "losetup inner system.img failed"
    mount -o ro /dev/loop1 /new || fail "mount inner system.img failed"
  else
    mount --bind /sfs /new
  fi
  unpack_aosp_ramdisk_if_needed
elif [ -f "$T/system.img" ] && [ ! -f "$T/super.layout" ]; then
  log "mounting TapeOS Free system.img"
  losetup -r /dev/loop0 "$T/system.img" || fail "losetup system.img failed"
  mount -o ro /dev/loop0 /new || fail "mount system.img failed"
  unpack_aosp_ramdisk_if_needed
elif [ -f "$T/rootfs.img" ]; then
  log "mounting FydeOS / openFyde rootfs.img with TapeOS OverlayFS"
  IS_FYDE_ROOTFS=1
  mkdir -p /ro_root /stateful
  losetup -r /dev/loop0 "$T/rootfs.img" || fail "losetup rootfs.img failed"
  mount -t ext4 -o ro,noload /dev/loop0 /ro_root 2>/dev/null \
    || mount -t ext2 -o ro /dev/loop0 /ro_root 2>/dev/null \
    || mount -o ro /dev/loop0 /ro_root \
    || fail "mount rootfs.img failed"
  DATA_FYDE=$(findfs LABEL=TAPEOS_DATA 2>/dev/null || findfs LABEL=STATE 2>/dev/null || true)
  if [ -n "$DATA_FYDE" ]; then
    mount -t ext4 -o noatime "$DATA_FYDE" /stateful 2>/dev/null || mount -t tmpfs -o size=75% tmpfs /stateful
  else
    mount -t tmpfs -o size=75% tmpfs /stateful
  fi
  mkdir -p /stateful/tapeos_ovl/upper /stateful/tapeos_ovl/work /stateful/tapeos_fw_work
  mount -t overlay overlay -o "lowerdir=/ro_root,upperdir=/stateful/tapeos_ovl/upper,workdir=/stateful/tapeos_ovl/work" /new \
    || fail "overlayfs over rootfs.img failed"
  if [ -d "/lib/modules/$KVER" ]; then
    mkdir -p "/new/lib/modules/$KVER"
    mount --bind "/lib/modules/$KVER" "/new/lib/modules/$KVER" 2>/dev/null || true
  fi
  if [ -d "$T/firmware" ] && [ -d /ro_root/lib/firmware ]; then
    mkdir -p /stateful/tapeos_fw_upper /new/lib/firmware
    mount -t overlay overlay -o "lowerdir=$T/firmware:/ro_root/lib/firmware,upperdir=/stateful/tapeos_fw_upper,workdir=/stateful/tapeos_fw_work" /new/lib/firmware 2>/dev/null || true
  fi
  mkdir -p /new/mnt/stateful_partition
  mount --bind /stateful /new/mnt/stateful_partition 2>/dev/null || true
  if [ -f /new/etc/lsb-release ]; then
    sed -i 's/_RELEASE_DESCRIPTION=.*/_RELEASE_DESCRIPTION=TapeOS/' /new/etc/lsb-release 2>/dev/null || true
  fi
elif [ -f "$T/super.img" ] && [ -f "$T/super.layout" ]; then
  log "mounting TapeOS Standard super.img"
  dmctl() { LD_LIBRARY_PATH=/system/lib64/bootstrap:/system/lib64 chroot /new /system/bin/bootstrap/linker64 /system/bin/dmctl "$@"; }
  target() { case $1 in system_a) echo /new;; *) echo /new/${1%_a};; esac; }
  losetup -r /dev/loop7 "$T/super.img" || fail "losetup super.img failed"
  mknod -m 600 /dev/block/loop7 b 7 7 2>/dev/null; ln -sf /dev/block/loop7 /dev/block/by-name/super
  i=0
  while read -r n start len; do
    t=$(target "$n"); mkdir -p "$t" 2>/dev/null
    losetup -r -o $((start * 512)) /dev/loop$i "$T/super.img" && mount -t erofs -o ro /dev/loop$i "$t" \
      || { [ "$n" = system_a ] && fail "system_a mount failed"; }
    i=$((i+1))
  done < "$T/super.layout"
  mount --bind /dev /new/dev; mount --bind /proc /new/proc; mount --bind /sys /new/sys
  while read -r n start len; do
    dmctl create "$n" -ro linear 0 "$len" /dev/block/loop7 "$start" >/dev/null 2>&1 || true
  done < "$T/super.layout"
  umount /new/sys; umount /new/proc; umount /new/dev
fi

if [ "$IS_FYDE_ROOTFS" = "0" ]; then
  [ -f "$T/hook.sh" ] && { DEV="$VOLDEV" . "$T/hook.sh"; }

  DATA_PART=$(findfs LABEL=TAPEOS_DATA 2>/dev/null || true)
  META_PART=$(findfs LABEL=TAPEOS_META 2>/dev/null || true)
  mkdir -p /new/data /new/metadata
  if [ -n "$META_PART" ]; then
    mount -t ext4 -o noatime,nosuid,nodev "$META_PART" /new/metadata 2>/dev/null || mount -t tmpfs tmpfs /new/metadata
  elif [ -f "$T/metadata.img" ]; then
    mount -t ext4 -o loop,noatime,nosuid,nodev "$T/metadata.img" /new/metadata 2>/dev/null || mount -t tmpfs tmpfs /new/metadata
  else
    mount -t tmpfs tmpfs /new/metadata 2>/dev/null || true
  fi
  if [ -n "$DATA_PART" ]; then
    mount -t ext4 -o noatime,nosuid,nodev "$DATA_PART" /new/data 2>/dev/null || mount -t tmpfs -o mode=0771 tmpfs /new/data
  else
    mount -t tmpfs -o mode=0771 tmpfs /new/data 2>/dev/null || true
  fi
fi

mkdir -p -m 0755 /dev/dri
for _c in /sys/class/drm/card[0-9]* /sys/class/drm/renderD[0-9]*; do
  [ -f "$_c/dev" ] || continue
  _name=${_c##*/}; _dev=$(cat "$_c/dev")
  [ -c "/dev/dri/$_name" ] || mknod -m 0666 "/dev/dri/$_name" c ${_dev%:*} ${_dev#*:}
done
chmod 0666 /dev/dri/* 2>/dev/null || true

dmesg > "$L/stage0-dmesg.txt" 2>/dev/null || true
sync
mount --move /dev /new/dev
mount --move /proc /new/proc
mount --move /sys /new/sys
[ -d /new/sys/fs/selinux ] && mount -t selinuxfs selinuxfs /new/sys/fs/selinux 2>/dev/null || true
if [ "$IS_FYDE_ROOTFS" = "0" ]; then
  for d in mnt debug_ramdisk second_stage_resources; do [ -d "/new/$d" ] && mount -t tmpfs -o mode=0755 tmpfs "/new/$d" 2>/dev/null || true; done
fi

if [ -x /new/system/bin/init ]; then
  exec switch_root /new /system/bin/init selinux_setup
elif [ -x /new/init ]; then
  exec switch_root /new /init
elif [ -x /new/sbin/init ]; then
  exec switch_root /new /sbin/init
else
  fail "no Android/OS init found in /new"
fi
