#!/bin/busybox sh
# TapeOS stage0 initramfs: universal hardware profile bring-up, partition mount
# (supports TapeOS Free EROFS/SquashFS/ext4, FydeOS/openFyde OverlayFS, and
# TapeOS Standard dynamic super.img), boot diagnostics, and switch_root to Android init.
export PATH=/bin:/sbin:/usr/bin:/usr/sbin

ui_msg() {
  if [ "${TAPEOS_VERBOSE:-0}" = "1" ]; then
    echo "[TapeOS] $*" > /dev/tty0 2>/dev/null || echo "[TapeOS] $*"
  fi
  echo "<6>tapeos-stage0: $*" > /dev/kmsg 2>/dev/null || true
}
log() { echo "<6>tapeos-stage0: $*" > /dev/kmsg 2>/dev/null || true; }
shell() {
  echo "7 4 1 7" > /proc/sys/kernel/printk 2>/dev/null || true
  echo "[TapeOS] BOOT ERROR ($1). Dropping to rescue shell on tty1 (type 'exit' to continue)." > /dev/tty0 2>/dev/null || true
  setsid cttyhack sh </dev/tty1 >/dev/tty1 2>&1
}
fail() {
  echo "7 4 1 7" > /proc/sys/kernel/printk 2>/dev/null || true
  echo "[TapeOS] FATAL: $*" > /dev/tty0 2>/dev/null || echo "[TapeOS] FATAL: $*"
  log "FATAL: $*"
  shell "failure"
}

detect_verbose_cmdline() {
  if grep -qE '(^| )(-v|tapeos\.verbose=1|loglevel=[456789]|debug|ignore_loglevel|mode=install|tapeos\.mode=install)( |$)' /proc/cmdline 2>/dev/null; then
    TAPEOS_VERBOSE=1
  else
    TAPEOS_VERBOSE=0
  fi
  export TAPEOS_VERBOSE
}

if [ -z "${TAPEOS_STAGE0_CHAINED:-}" ]; then
  /bin/busybox --install -s /bin 2>/dev/null || true
  mount -t proc proc /proc
  mount -t sysfs sysfs /sys
  mkdir -p /sys/kernel/debug 2>/dev/null || true
  mount -t debugfs debugfs /sys/kernel/debug 2>/dev/null || true
  mount -t devtmpfs devtmpfs /dev 2>/dev/null || mount -t tmpfs -o mode=0755 tmpfs /dev

  [ -c /dev/console ] || mknod -m 600 /dev/console c 5 1 2>/dev/null || true
  [ -c /dev/kmsg ]    || mknod -m 600 /dev/kmsg c 1 11 2>/dev/null || true
  [ -c /dev/null ]    || mknod -m 666 /dev/null c 1 3 2>/dev/null || true
  [ -c /dev/zero ]    || mknod -m 666 /dev/zero c 1 5 2>/dev/null || true
  [ -c /dev/tty ]     || mknod -m 666 /dev/tty c 5 0 2>/dev/null || true
  [ -c /dev/tty0 ]    || mknod -m 620 /dev/tty0 c 4 0 2>/dev/null || true
  [ -c /dev/tty1 ]    || mknod -m 620 /dev/tty1 c 4 1 2>/dev/null || true

  detect_verbose_cmdline
  if [ "$TAPEOS_VERBOSE" = "1" ]; then
    echo "7 4 1 7" > /proc/sys/kernel/printk 2>/dev/null || true
  else
    echo "0 4 0 0" > /proc/sys/kernel/printk 2>/dev/null || true
    printf '\033[?25l' > /dev/tty0 2>/dev/null || true
  fi
  exec </dev/console >/dev/console 2>&1

  mkdir -p -m 0755 /dev/pts /dev/shm /dev/socket /dev/block /dev/dm-user /dev/mapper /tmp /etc/modprobe.d
  mount -t devpts -o gid=5,mode=620,ptmxmode=666 devpts /dev/pts 2>/dev/null || mount -t devpts devpts /dev/pts 2>/dev/null || true
  if [ -e /dev/pts/ptmx ] && [ ! -e /dev/ptmx ]; then
    ln -sf /dev/pts/ptmx /dev/ptmx
  else
    [ -c /dev/ptmx ] || mknod -m 666 /dev/ptmx c 5 2 2>/dev/null || true
  fi
  chmod 0666 /dev/ptmx /dev/null /dev/zero /dev/tty 2>/dev/null || true
  mount -t tmpfs -o mode=1777 tmpfs /tmp 2>/dev/null || true

  # Evitar carga de sermouse y asegurar 4K + reclocking pstate=1 en nouveau desde el primer modprobe
  printf 'blacklist sermouse\ninstall sermouse /bin/true\n' > /etc/modprobe.d/tapeos-nosermouse.conf
  if ! grep -qw nomodeset /proc/cmdline 2>/dev/null; then
    printf 'options nouveau modeset=1 atomic=1 tapeos_cap_1080p=0 pstate=1\n' > /etc/modprobe.d/tapeos-nouveau.conf
  fi

  ui_msg "Iniciando TapeOS (Linux $(uname -r)) ..."
  mdev -s 2>/dev/null || true
  [ -c /dev/loop-control ] || mknod -m 660 /dev/loop-control c 10 237 2>/dev/null || true
  for i in $(seq 0 15); do [ -b /dev/loop$i ] || mknod -m 660 /dev/loop$i b 7 $i 2>/dev/null || true; done
  [ -c /dev/mapper/control ] || mknod -m 600 /dev/mapper/control c 10 236 2>/dev/null || true
  [ -c /dev/device-mapper ]  || mknod -m 600 /dev/device-mapper c 10 236 2>/dev/null || true

  # Early storage & bus profiles from embedded /etc/tapeos-profiles
  if [ -f /etc/tapeos-profiles/load_profiles.sh ]; then
    . /etc/tapeos-profiles/load_profiles.sh
    tapeos_profiles_run early
  fi
  for _em in xhci-hcd xhci-pci ehci-hcd ehci-pci uhci-hcd ohci-hcd ohci-pci usb-storage uas sd_mod nvme ahci libahci virtio_pci virtio_blk virtio_scsi mmc_block sdhci_pci sdhci_acpi; do
    modprobe -q "$_em" 2>/dev/null || true
  done

  ui_msg "Buscando volumen de sistema TapeOS ..."
  VOLDEV=""
  for i in $(seq 1 60); do
    mdev -s 2>/dev/null || true
    for lbl in TAPEOS TAPEOS_FREE TAPEOS_SYS; do
      VOLDEV=$(findfs LABEL=$lbl 2>/dev/null || blkid -L $lbl 2>/dev/null || true)
      [ -n "$VOLDEV" ] && [ -b "$VOLDEV" ] && break 2
    done
    sleep 1
  done
  [ -n "$VOLDEV" ] || fail "No se encontro el volumen TAPEOS tras 60s (bloques: $(ls /sys/class/block | tr '\n' ' '))"
  ui_msg "Volumen TapeOS detectado en $VOLDEV"

  mkdir -p /tapeos
  mount -t vfat -o rw,flush,umask=000 "$VOLDEV" /tapeos 2>/dev/null \
    || mount -t ext4 -o rw,noatime "$VOLDEV" /tapeos 2>/dev/null \
    || mount -o ro "$VOLDEV" /tapeos \
    || fail "No se pudo montar $VOLDEV"

  T=/tapeos/tapeos
  [ -d "$T" ] || T=/tapeos

  # Encadenar al stage0_init.sh del volumen si existe para aplicar actualizaciones del runtime al vuelo
  if [ -f "$T/stage0_init.sh" ]; then
    export TAPEOS_STAGE0_CHAINED=1 VOLDEV T
    exec /bin/sh "$T/stage0_init.sh"
  fi
fi

# Asegurar variables y devpts incluso si se encadeno desde un stage0 antiguo
detect_verbose_cmdline
mkdir -p /sys/kernel/debug 2>/dev/null || true
mountpoint -q /sys/kernel/debug 2>/dev/null || mount -t debugfs debugfs /sys/kernel/debug 2>/dev/null || true
if [ "$TAPEOS_VERBOSE" = "1" ]; then
  echo "7 4 1 7" > /proc/sys/kernel/printk 2>/dev/null || true
else
  echo "0 4 0 0" > /proc/sys/kernel/printk 2>/dev/null || true
  printf '\033[?25l' > /dev/tty0 2>/dev/null || true
fi
T=${T:-/tapeos/tapeos}
[ -d "$T" ] || T=/tapeos
mkdir -p -m 0755 /dev/pts /dev/shm /dev/socket /dev/block /dev/dm-user /dev/mapper /tmp /etc/modprobe.d
mountpoint -q /dev/pts 2>/dev/null || mount -t devpts -o gid=5,mode=620,ptmxmode=666 devpts /dev/pts 2>/dev/null || true
if [ -e /dev/pts/ptmx ] && [ ! -c /dev/ptmx ] && [ ! -L /dev/ptmx ]; then
  ln -sf /dev/pts/ptmx /dev/ptmx
else
  [ -e /dev/ptmx ] || mknod -m 666 /dev/ptmx c 5 2 2>/dev/null || true
fi
chmod 0666 /dev/ptmx 2>/dev/null || true
mountpoint -q /tmp 2>/dev/null || mount -t tmpfs -o mode=1777 tmpfs /tmp 2>/dev/null || true
printf 'blacklist sermouse\ninstall sermouse /bin/true\n' > /etc/modprobe.d/tapeos-nosermouse.conf
if ! grep -qw nomodeset /proc/cmdline 2>/dev/null; then
  printf 'options nouveau modeset=1 atomic=1 tapeos_cap_1080p=0 pstate=1\n' > /etc/modprobe.d/tapeos-nouveau.conf
fi

# Normalizar permisos POSIX (0755/0644 y propietario 0:0) cuando TAPEOS reside en ext4/f2fs/btrfs
_tapeos_fst=$(awk '$2 == "/tapeos" {print $3; exit}' /proc/mounts 2>/dev/null)
case "$_tapeos_fst" in
  vfat|msdos|exfat|iso9660|"") ;;
  *)
    chmod 0755 /tapeos "$T" 2>/dev/null || true
    for _pd in "$T/patched" "$T/vulkan" "$T/display" "$T/audio" "$T/ksu" "$T/installer" \
               "$T/installer/bin" "$T/installer/lib" "$T/profiles" "$T/firmware" \
               "$T/surface" "$T/thermal" "$T/a11y" "$T/a11y/bin" "$T/a11y/lib"; do
      [ -d "$_pd" ] && chmod 0755 "$_pd" 2>/dev/null || true
    done
    chmod 0755 "$T"/*.sh "$T"/soft_gk "$T"/tapeos_lid_open "$T"/tapeos_fp "$T"/tapeos_splash \
      "$T"/tapeos_ddcci "$T"/tapeos_patch_diag "$T"/crossystem \
      /tapeos/busybox "$T"/patched/*.so "$T"/vulkan/*.so "$T"/ksu/*.sh "$T"/ksu/ksud \
      "$T"/installer/bin/* "$T"/installer/lib/* "$T"/audio/*.sh "$T"/surface/*.sh \
      "$T"/a11y/*.sh "$T"/a11y/bin/* 2>/dev/null || true
    chmod 0644 "$T"/tapeos.cfg "$T"/system_ext_manifest.xml "$T"/patched/MANIFEST \
      "$T"/display/*.apk "$T"/display/*.png "$T"/display/*.rle "$T"/display/*.zip \
      "$T"/audio/*.xml "$T"/profiles/catalog.json 2>/dev/null || true
    [ -d "$T/profiles" ] && find "$T/profiles" -type d -exec chmod 0755 {} + 2>/dev/null || true
    [ -d "$T/profiles" ] && find "$T/profiles" -name '*.sh' -exec chmod 0755 {} + 2>/dev/null || true
    [ -d "$T/firmware" ] && find "$T/firmware" -type d -exec chmod 0755 {} + 2>/dev/null || true
    [ -d "$T/firmware" ] && find "$T/firmware" -type f -exec chmod 0644 {} + 2>/dev/null || true
    chown -R 0:0 "$T/patched" "$T/vulkan" "$T/soft_gk" "$T"/tapeos_lid_open "$T"/tapeos_fp \
      "$T"/tapeos_splash "$T"/tapeos_ddcci "$T"/tapeos_patch_diag "$T"/crossystem 2>/dev/null || true
    ;;
esac

N=1; while [ -e "$T/logs/boot-$N" ]; do N=$((N+1)); done
L="$T/logs/boot-$N"; mkdir -p "$L" 2>/dev/null || L=/tmp

[ -f "$T/tapeos.cfg" ] && . "$T/tapeos.cfg"

# Permitir override desde GRUB / linea de comandos del kernel (mode=install|boot|live)
for _tok in $(cat /proc/cmdline 2>/dev/null); do
  case "$_tok" in
    mode=*|tapeos.mode=*) MODE="${_tok#*=}" ;;
  esac
done

# En modo silencioso (por defecto salvo -v o mode=install), mostrar splash grafico TapeOS
# desde efifb/simpledrm y repintarlo automaticamente cuando KMS (nouveau/amdgpu/i915/xe) tome fb0
SPLASH_PID=""
if [ "$TAPEOS_VERBOSE" = "0" ] && [ "${MODE:-boot}" != "install" ] && \
   [ -f "$T/tapeos_splash" ] && [ -f "$T/display/bootsplash.rle" ]; then
  mkdir -p -m 0755 /tmp/tapeos_rt
  cp -f "$T/tapeos_splash" /tmp/tapeos_rt/tapeos_splash 2>/dev/null && chmod 0755 /tmp/tapeos_rt/tapeos_splash 2>/dev/null
  cp -f "$T/display/bootsplash.rle" /tmp/tapeos_rt/bootsplash.rle 2>/dev/null
  if [ -x /tmp/tapeos_rt/tapeos_splash ] && [ -f /tmp/tapeos_rt/bootsplash.rle ]; then
    /tmp/tapeos_rt/tapeos_splash /tmp/tapeos_rt/bootsplash.rle --watch >/dev/null 2>&1 &
    SPLASH_PID=$!
  fi
fi

[ "${LOAD_I915:-1}" = 0 ] && MODOPTS="${MODOPTS:+$MODOPTS }blacklist=i915"

# Bind full kernel module tree for $(uname -r) and run modular hardware profiles + modalias coldplug
# BEFORE branching on MODE=install so NVMe/VMD, eMMC, SATA and USB keyboards are ready.
KVER=$(uname -r)
if [ -f "$T/modules/lib/modules/$KVER/modules.dep" ]; then
  mkdir -p "/lib/modules/$KVER"
  mount --bind "$T/modules/lib/modules/$KVER" "/lib/modules/$KVER" 2>/dev/null && \
    log "bound module tree $KVER"
elif [ -f "$T/modules.sfs" ]; then
  mkdir -p /mnt_mod /lib/modules
  if mount -t squashfs -o loop,ro "$T/modules.sfs" /mnt_mod 2>/dev/null; then
    if [ -d "/mnt_mod/$KVER" ]; then
      ln -sfn "/mnt_mod/$KVER" "/lib/modules/$KVER"
    elif [ -d "/mnt_mod/lib/modules/$KVER" ]; then
      ln -sfn "/mnt_mod/lib/modules/$KVER" "/lib/modules/$KVER"
    else
      ln -sfn "/mnt_mod" "/lib/modules/$KVER"
    fi
    log "mounted squashfs module tree $KVER"
  fi
fi
[ -d "$T/firmware" ] && echo -n "$T/firmware" > /sys/module/firmware_class/parameters/path 2>/dev/null || true

ui_msg "Activando perfiles de hardware y controladores ..."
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
  find /sys/devices -name modalias -exec cat {} + 2>/dev/null | sort -u | while read -r _ma; do
    case "$_ma" in serio:ty02*) continue ;; esac
    modprobe -b -q "$_ma" 2>/dev/null || true
  done
  mdev -s 2>/dev/null || true
fi

command -v tapeos_profiles_run >/dev/null 2>&1 && tapeos_profiles_run post
modprobe -q i2c-dev 2>/dev/null || true
[ -w /sys/module/nouveau/parameters/tapeos_cap_1080p ] && echo 0 > /sys/module/nouveau/parameters/tapeos_cap_1080p 2>/dev/null || true
mdev -s 2>/dev/null || true

# MODE semantics (from tapeos.cfg or kernel cmdline mode=):
#   boot | live | ask  -> arrancar Android desde el volumen TapeOS (el menu de eleccion es GRUB)
#   install            -> ejecutar el instalador a disco interno ($T/install.sh) y apagar
case "${MODE:-ask}" in
  install)
    if [ -f "$T/install.sh" ]; then
      ui_msg "Modo instalacion a disco interno: iniciando asistente ..."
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
IS_FREE_AOSP=0
FREE_HW="x86"
mkdir -p /new /dev/block/by-name

unpack_aosp_ramdisk_if_needed() {
  # Legacy Android-x86 (e.g. 9.0-r2 / 8.1-r6) mounts /system directly (bin/init, no /init at root)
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
  IS_FREE_AOSP=1
  ui_msg "Montando imagen del sistema (TapeOS Free EROFS) ..."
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
  IS_FREE_AOSP=1
  ui_msg "Montando imagen del sistema (TapeOS Free SquashFS) ..."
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
  IS_FREE_AOSP=1
  ui_msg "Montando imagen del sistema (TapeOS Free system.img) ..."
  losetup -r /dev/loop0 "$T/system.img" || fail "losetup system.img failed"
  mount -o ro /dev/loop0 /new || fail "mount system.img failed"
  unpack_aosp_ramdisk_if_needed
elif [ -f "$T/rootfs.img" ]; then
  ui_msg "Montando sistema de escritorio con TapeOS OverlayFS ..."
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
  ui_msg "Montando particiones dinamicas del sistema (super.img) ..."
  dmctl() { LD_LIBRARY_PATH=/system/lib64/bootstrap:/system/lib64 chroot /new /system/bin/bootstrap/linker64 /system/bin/dmctl "$@"; }
  target() { case $1 in system_a) echo /new;; *) echo /new/${1%_a};; esac; }
  losetup -r /dev/loop7 "$T/super.img" || fail "losetup super.img failed"
  mknod -m 600 /dev/block/loop7 b 7 7 2>/dev/null || true
  ln -sf /dev/block/loop7 /dev/block/by-name/super
  i=0
  while read -r n start len; do
    t=$(target "$n"); mkdir -p "$t" 2>/dev/null
    losetup -r -o $((start * 512)) /dev/loop$i "$T/super.img" && mount -t erofs -o ro /dev/loop$i "$t" \
      || { [ "$n" = system_a ] && fail "system_a mount failed"; }
    i=$((i+1))
  done < "$T/super.layout"
  # Aplicar parches tempranos de ISA (p. ej. linker64 en CPUs sin SHA-NI) ANTES de invocar dmctl
  [ -f "$T/early_patch.sh" ] && . "$T/early_patch.sh"
  mount --bind /dev /new/dev; mount --bind /proc /new/proc; mount --bind /sys /new/sys
  while read -r n start len; do
    dmctl create "$n" -ro linear 0 "$len" /dev/block/loop7 "$start" >/dev/null 2>&1 || true
  done < "$T/super.layout"
  umount /new/sys; umount /new/proc; umount /new/dev
else
  fail "No se encontro ninguna imagen base valida (super.img, system.efs, system.sfs o rootfs.img) en $T"
fi

if [ "$IS_FYDE_ROOTFS" = "0" ]; then
  # Preparar puntos de montaje que first_stage_init habria creado antes de selinux_setup
  DATA_PART=$(findfs LABEL=TAPEOS_DATA 2>/dev/null || blkid -L TAPEOS_DATA 2>/dev/null || true)
  META_PART=$(findfs LABEL=TAPEOS_META 2>/dev/null || blkid -L TAPEOS_META 2>/dev/null || true)
  mkdir -p /new/data /new/metadata /new/apex /new/linkerconfig
  if [ -n "$META_PART" ]; then
    mount -t ext4 -o noatime,nosuid,nodev "$META_PART" /new/metadata 2>/dev/null || mount -t tmpfs tmpfs /new/metadata
  elif [ -f "$T/metadata.img" ]; then
    mount -t ext4 -o loop,noatime,nosuid,nodev "$T/metadata.img" /new/metadata 2>/dev/null || mount -t tmpfs tmpfs /new/metadata
  else
    mount -t tmpfs tmpfs /new/metadata 2>/dev/null || true
  fi
  if [ -n "$DATA_PART" ]; then
    mount -t ext4 -o noatime,nosuid,nodev "$DATA_PART" /new/data 2>/dev/null || mount -t tmpfs -o mode=0771,size=75% tmpfs /new/data
  elif [ -f "$T/data.img" ]; then
    mount -t ext4 -o loop,noatime,nosuid,nodev "$T/data.img" /new/data 2>/dev/null || mount -t tmpfs -o mode=0771,size=75% tmpfs /new/data
  else
    mount -t tmpfs -o mode=0771,size=75% tmpfs /new/data 2>/dev/null || true
  fi
  mkdir -p /new/data/misc/keystore /new/data/vendor /new/data/system 2>/dev/null || true

  mount -t tmpfs -o mode=0755 tmpfs /new/apex 2>/dev/null || true
  mount -t tmpfs -o mode=0755 tmpfs /new/linkerconfig 2>/dev/null || true
  [ -d /new/cache ] && mount -t tmpfs -o mode=0770 tmpfs /new/cache 2>/dev/null || true
  for _d in mnt debug_ramdisk second_stage_resources; do
    [ -d "/new/$_d" ] && mount -t tmpfs -o mode=0755 tmpfs "/new/$_d" 2>/dev/null || true
  done

  # Adaptaciones especificas para bases AOSP x86_64 (TapeOS Free: Bliss OS 16 / Android-x86) sobre Linux 6.18
  if [ "$IS_FREE_AOSP" = "1" ] || [ ! -f /new/vendor/build.prop ]; then
    IS_FREE_AOSP=1
    if [ -d "/lib/modules/$KVER" ]; then
      mkdir -p "/new/lib/modules/$KVER" 2>/dev/null || true
      mount --bind "/lib/modules/$KVER" "/new/lib/modules/$KVER" 2>/dev/null || true
    fi
    for _rt_sub in release debug ""; do
      _rt_src="/new/system/apex/com.android.runtime${_rt_sub:+.$_rt_sub}"
      if [ -d "$_rt_src" ]; then
        mkdir -p /new/apex/com.android.runtime
        cp -a "$_rt_src"/. /new/apex/com.android.runtime/ 2>/dev/null || true
        break
      fi
    done
    if [ -f /new/system/vendor/etc/vintf/manifest/android.hardware.boot@1.2.xml ] && \
       ! grep -q 'androidboot.slot_suffix=' /proc/cmdline 2>/dev/null; then
      printf '<?xml version="1.0" encoding="utf-8"?>\n<manifest version="1.0" type="device">\n</manifest>\n' > /tmp/tapeos_fakeboot.xml
      mount --bind /tmp/tapeos_fakeboot.xml /new/system/vendor/etc/vintf/manifest/android.hardware.boot@1.2.xml 2>/dev/null || true
    fi
    if [ -f /new/system/vendor/etc/device.prop ]; then
      cat > /tmp/tapeos_device.prop <<'DPEOF'
ro.product.bliss.device=tapeos
ro.product.bliss.name=TapeOS
ro.product.bliss.brand=TapeOS
ro.product.bliss.manufacturer=DiploTech
ro.product.bliss.model=TapeOS
ro.product.marketname=TapeOS
ro.product.board=x86_64
DPEOF
      mount --bind /tmp/tapeos_device.prop /new/system/vendor/etc/device.prop 2>/dev/null || true
    fi
    if [ -f /new/init.bliss_x86_64.rc ]; then
      FREE_HW="bliss_x86_64"
      # Evitar que init.bliss_x86_64.rc elimine /dev/dri/card1 y renderD129 en PCs con simpledrm en card0
      grep -v 'rm /dev/dri/' /new/init.bliss_x86_64.rc > /tmp/tapeos_init_bliss.rc
      mount --bind /tmp/tapeos_init_bliss.rc /new/init.bliss_x86_64.rc 2>/dev/null || true
    elif [ -f /new/init.android_x86_64.rc ]; then
      FREE_HW="android_x86_64"
    else
      FREE_HW="x86"
    fi
    if [ -f /new/system/etc/init.sh ]; then
      cat > /tmp/tapeos_free_hdr.sh <<'FHDR'
# Prefer dedicated KMS GPU with a connected display over an unconnected iGPU, and separate
# master KMS node (card*) from render node (renderD*) so unprivileged apps never open card* on nouveau.
_tp_best_c=""
_tp_best_d=""
for _cs in /sys/class/drm/card*-*/status; do
  [ -f "$_cs" ] || continue
  if grep -q '^connected' "$_cs" 2>/dev/null; then
    _cc=${_cs%/status}; _cc=${_cc##*/}; _cc=${_cc%%-*}
    _cd=$(readlink "/sys/class/drm/$_cc/device/driver" 2>/dev/null)
    case "$_cd" in
      *simple-framebuffer*|*simpledrm*|*efifb*|*vesafb*|*bochs*) continue ;;
      *virtio_gpu*|*virtio-pci*)
        dmesg 2>/dev/null | grep -q 'features:.*+virgl' || continue
        ;;
    esac
    _tp_best_c="$_cc"; _tp_best_d="$_cd"; break
  fi
done
if [ -z "$_tp_best_c" ]; then
  for _c in /sys/class/drm/card[0-9]; do
    [ -e "$_c/device/driver" ] || continue
    _d=$(readlink "$_c/device/driver" 2>/dev/null)
    case "$_d" in
      *simple-framebuffer*|*simpledrm*|*efifb*|*vesafb*|*bochs*) continue ;;
      *virtio_gpu*|*virtio-pci*)
        if ! dmesg 2>/dev/null | grep -q 'features:.*+virgl'; then
          [ -z "${HWACCEL+x}" ] && export HWACCEL=0
          export TAPEOS_DRM_DRV="sw_fb"
          continue
        fi
        _tp_best_c=${_c##*/}; _tp_best_d="$_d"; break
        ;;
      *)
        _tp_best_c=${_c##*/}; _tp_best_d="$_d"; break
        ;;
    esac
  done
fi
if [ -n "$_tp_best_c" ]; then
  export TAPEOS_DRM_CARD="$_tp_best_c"
  export TAPEOS_DRM_DRV="$_tp_best_d"
  for _rn in "/sys/class/drm/$_tp_best_c/device/drm"/renderD*; do
    [ -e "$_rn" ] && { export TAPEOS_DRM_RENDER="${_rn##*/}"; break; }
  done
  case "$_tp_best_d" in
    *nouveau*)
      # Use standard drm HWC + single-plane scanout + gbm_hack on renderD* for Maxwell/Pascal/Turing stability
      [ -z "${HWC+x}" ] && export HWC=drm
      [ -z "${GRALLOC+x}" ] && export GRALLOC=gbm_hack
      export MULTI_PLANE=0
      ;;
  esac
fi
FHDR
      cat /tmp/tapeos_free_hdr.sh /new/system/etc/init.sh | \
        sed -e 's|$(readlink /sys/class/graphics/fb0/device/driver)|${TAPEOS_DRM_DRV:-$(readlink /sys/class/graphics/fb0/device/driver)}|' \
            -e 's|start vendor.hwcomposer-2-1$|start vendor.hwcomposer-2-1; set_property persist.bliss.disable_navigation_bar true|' \
            -e '/# Set default GPU render/i\
	if [ -n "${TAPEOS_DRM_RENDER:-}" ]; then set_property gralloc.gbm.device /dev/dri/$TAPEOS_DRM_RENDER; fi\
	if [ -n "${TAPEOS_DRM_CARD:-}" ]; then set_property vendor.hwc.drm.device /dev/dri/$TAPEOS_DRM_CARD; set_property hwc.drm.device /dev/dri/$TAPEOS_DRM_CARD; fi' \
            > /tmp/tapeos_free_init.sh
      chmod 0755 /tmp/tapeos_free_init.sh
      mount --bind /tmp/tapeos_free_init.sh /new/system/etc/init.sh 2>/dev/null || true
    fi
  fi

  ui_msg "Configurando graficos, audio y runtime de TapeOS ..."
  [ -f "$T/hook.sh" ] && { DEV="$VOLDEV" . "$T/hook.sh"; }
fi

# Desactivar helper hotplug heredado y restaurar permisos criticos de /dev tras todos los mdev -s
echo "" > /proc/sys/kernel/hotplug 2>/dev/null || true
mkdir -p -m 0755 /dev/dri /dev/graphics
for _c in /sys/class/drm/card[0-9]* /sys/class/drm/renderD[0-9]*; do
  [ -f "$_c/dev" ] || continue
  _name=${_c##*/}; _dev=$(cat "$_c/dev")
  [ -c "/dev/dri/$_name" ] || mknod -m 0666 "/dev/dri/$_name" c ${_dev%:*} ${_dev#*:}
done
[ -e /dev/fb0 ] && [ ! -e /dev/graphics/fb0 ] && ln -sf /dev/fb0 /dev/graphics/fb0 2>/dev/null || true
chown 0:1003 /dev/fb* /dev/dri/* 2>/dev/null || true
chmod 0666 /dev/fb* /dev/dri/* 2>/dev/null || true
chmod 0666 /dev/null /dev/zero /dev/full /dev/random /dev/urandom /dev/tty /dev/ptmx 2>/dev/null || true

ui_msg "Arrancando el escritorio Android de TapeOS ..."
if [ -n "${SPLASH_PID:-}" ]; then
  kill "$SPLASH_PID" 2>/dev/null || true
  wait "$SPLASH_PID" 2>/dev/null || true
  [ -x /tmp/tapeos_rt/tapeos_splash ] && [ -f /tmp/tapeos_rt/bootsplash.rle ] && \
    /tmp/tapeos_rt/tapeos_splash /tmp/tapeos_rt/bootsplash.rle >/dev/null 2>&1 || true
fi
dmesg > "$L/stage0-dmesg.txt" 2>/dev/null || true
sync

if [ "$IS_FREE_AOSP" = "1" ]; then
  _clean_cmd=$(sed -e 's/androidboot\.hardware=[^ ]*//g' -e 's/androidboot\.slot_suffix=[^ ]*//g' /proc/cmdline 2>/dev/null)
  echo "androidboot.hardware=$FREE_HW androidboot.selinux=permissive $_clean_cmd" > /tmp/tapeos_free_cmdline
fi

mount --move /dev /new/dev
mount --move /proc /new/proc
if [ "$IS_FREE_AOSP" = "1" ] && [ -f /tmp/tapeos_free_cmdline ]; then
  cp /tmp/tapeos_free_cmdline /new/dev/.tapeos_cmdline 2>/dev/null && \
    mount --bind /new/dev/.tapeos_cmdline /new/proc/cmdline 2>/dev/null || true
fi
mount --move /sys /new/sys
[ -d /new/sys/fs/selinux ] && mount -t selinuxfs selinuxfs /new/sys/fs/selinux 2>/dev/null || true

if [ "$IS_FREE_AOSP" = "1" ] && [ -x /new/init ]; then
  export ANDROID_ROOT=/system
  exec switch_root /new /init
elif [ -x /new/system/bin/init ]; then
  exec switch_root /new /system/bin/init selinux_setup
elif [ -x /new/init ]; then
  exec switch_root /new /init
elif [ -x /new/sbin/init ]; then
  exec switch_root /new /sbin/init
else
  fail "no Android/OS init found in /new"
fi
