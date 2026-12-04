#!/bin/sh
# Build the 3 TapeOS Framework kernel + module + initramfs packages:
#   - free  (6.18.21-tapeos-free) : TapeOS Free (Sin Google, MBR Legacy + UEFI, 2004..2026 hardware)
#   - igpu  (6.18.21-tapeos-igpu) : TapeOS Normal (Graficos integrados Intel o AMD, UEFI/MBR)
#   - dgpu  (6.18.21-tapeos-dgpu) : TapeOS Dedicada (NVIDIA NVK + AMD RADV + Intel Arc + Workstation/Gaming)
#
# Usage:
#   sh framework/kernel/build_editions.sh [--config-only] [all|free|igpu|dgpu ...]
#
# Output structure (ready for Late-Binding injection by the TapeOS Installer):
#   framework/editions/<edition>/
#     BOOTX64.EFI              Bootable EFI-stub + BIOS GRUB bzImage with embedded stage0
#     stage0.cpio              Standalone stage0 initramfs (busybox + init + early storage + profiles)
#     kernel.config            Resolved Linux .config
#     EDITION.json             Machine-readable manifest (hashes, kernel release, module count)
#     MODULES.txt              Sorted list of all compiled .ko modules
#     tapeos.cfg               Default runtime config tailored for the edition
#     grub/grub.cfg            GRUB menu template with TapeOS identity and options= parameter
#     kmod/                    Standalone early Bluetooth .ko copies
#     modules/lib/modules/<krel>/  Full stripped & depmod'ed module tree + tapeos-build-id
set -e

HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
VOL=${TAPEOS_KERNEL_VOLUME:-gbos-ksrc}
JOBS=${JOBS:-$(nproc)}

CONFIG_ONLY=0
if [ "${1:-}" = "--config-only" ]; then
  CONFIG_ONLY=1
  shift
fi
if [ $# -eq 0 ] || [ "$1" = "all" ]; then
  EDITIONS="free igpu dgpu"
else
  EDITIONS="$*"
fi

W=$(mktemp -d "${TMPDIR:-/tmp}/tapeos_ked.XXXXXX")
trap 'rm -rf "$W"' EXIT

cp "$HERE/base.config" "$W/base.config"

echo "=== [Step 1] Verifying kernel 6.18 patches in $VOL ==="
docker run --rm -i --platform linux/amd64 -v "$VOL":/build -v "$ROOT":/host:ro gbos-kbuild bash -s <<'EOF'
set -e
git config --global --add safe.directory /build/inputs/KernelSU
cd /build/src
: > .scmversion
sed -i 's|^\tif ! head=\$(git rev-parse --verify HEAD 2>/dev/null); then|\tif test -e "\$srctree/.scmversion" \|\| ! head=\$(git rev-parse --verify HEAD 2>/dev/null); then|' scripts/setlocalversion
grep -q 'srctree/.scmversion' scripts/setlocalversion || { echo "setlocalversion patch failed" >&2; exit 1; }

export P=/host/framework/kernel/patches/isa_emu_patch
sh $P/apply.sh
P=/host/framework/kernel/patches/ashmem_shim sh /host/framework/kernel/patches/ashmem_shim/apply.sh
for s in i915_color_pipeline i915_edp_colorspace i915_edp_no_colorspace i915_edp_full_range \
         i915_ignore_gamma debug_selinux surface_sl7_sam alc269_hp_envy13_aq; do
  sh $P/$s.sh > /dev/null
done
python3 $P/sdw_sl7.py /build/src > /dev/null
python3 $P/sdw_link_skip.py /build/src > /dev/null
python3 $P/camera_7320.py /build/src
P=/host/framework/kernel/patches/kernelsu sh /host/framework/kernel/patches/kernelsu/apply.sh | tail -2

python3 - <<'PY'
import pathlib, re

# 1. sysfb handoff when KMS driver (nouveau/amdgpu/xe/i915) probes
sysfb = pathlib.Path('/build/src/drivers/firmware/sysfb.c')
txt = sysfb.read_text()
if 'if (!dev || !parent || dev == parent)' in txt and 'if (true || !dev || !parent || dev == parent)' not in txt:
    txt = txt.replace('if (!dev || !parent || dev == parent)', 'if (true || !dev || !parent || dev == parent)', 1)
    sysfb.write_text(txt)
    print('patched sysfb.c: unconditional firmware fb handoff on GPU driver probe')

# 2. drm_ioctl.c render-node dumb buffer allowance for minigbm+nouveau
ioctl_p = pathlib.Path('/build/src/drivers/gpu/drm/drm_ioctl.c')
itxt = ioctl_p.read_text()
changed = False
for ioctl_name in ('DRM_IOCTL_MODE_CREATE_DUMB', 'DRM_IOCTL_MODE_MAP_DUMB', 'DRM_IOCTL_MODE_DESTROY_DUMB'):
    pat = re.compile(r'(DRM_IOCTL_DEF\(' + ioctl_name + r',\s*\w+,\s*)([^)]+)(\))')
    m = pat.search(itxt)
    if m and 'DRM_RENDER_ALLOW' not in m.group(2):
        flags = m.group(2).strip()
        new_flags = 'DRM_RENDER_ALLOW' if flags == '0' else (flags + '|DRM_RENDER_ALLOW')
        itxt = itxt[:m.start()] + m.group(1) + new_flags + m.group(3) + itxt[m.end():]
        changed = True
if changed:
    ioctl_p.write_text(itxt)
    print('patched drm_ioctl.c: added DRM_RENDER_ALLOW to dumb buffer ioctls')

# 3. btusb.c Qualcomm FastConnect 7800 (0489:e10a) Wi-Fi 7 / BT 5.4 combo
btusb = pathlib.Path('/build/src/drivers/bluetooth/btusb.c')
btxt = btusb.read_text()
if not re.search(r'0x0489\s*,\s*0xe10a', btxt, re.I):
    anchor = 'static const struct usb_device_id quirks_table[] = {'
    if anchor in btxt:
        entry = '\n\t{ USB_DEVICE(0x0489, 0xe10a), .driver_info = BTUSB_QCA_WCN6855 | BTUSB_WIDEBAND_SPEECH | BTUSB_VALID_LE_STATES },'
        btusb.write_text(btxt.replace(anchor, anchor + entry, 1))
        print('patched btusb.c: added Qualcomm FastConnect 7800 (0489:e10a)')

# 4. dispnv50/head.c: disable broken pre-Volta ovly507e/ovly907e overlay plane
head_p = pathlib.Path('/build/src/drivers/gpu/drm/nouveau/dispnv50/head.c')
htxt = head_p.read_text()
old_ovly = '\tif (disp->disp->object.oclass < GV100_DISP) {\n\t\tret = nv50_base_new(drm, head->base.index, &base);\n\t\tret = nv50_ovly_new(drm, head->base.index, &ovly);\n\t}'
new_ovly = '\tif (disp->disp->object.oclass < GV100_DISP) {\n\t\tret = nv50_base_new(drm, head->base.index, &base);\n\t\tovly = NULL; /* pre-Volta ovly uses BEGIN_MODE_ASAP + OPAQUE_SUSPEND_BASE */\n\t}'
if 'ovly = NULL; /* pre-Volta ovly' not in htxt and old_ovly in htxt:
    head_p.write_text(htxt.replace(old_ovly, new_ovly, 1))
    print('patched dispnv50/head.c: disabled tearing pre-Volta ovly plane')

# 5. nouveau_connector.c: cap external modes to 1920x1080@60Hz on non-reclocked Maxwell/Pascal GPUs
conn_p = pathlib.Path('/build/src/drivers/gpu/drm/nouveau/nouveau_connector.c')
ctxt = conn_p.read_text()
if 'tapeos_cap_1080p' not in ctxt:
    if 'module_param_named(tapeos_cap_1080p, nouveau_tapeos_cap_1080p, int, 0644);' in ctxt:
        ctxt = ctxt.replace(
            'module_param_named(tapeos_cap_1080p, nouveau_tapeos_cap_1080p, int, 0644);',
            'module_param_named(tapeos_cap_1080p, nouveau_tapeos_cap_1080p, int, 0644);\n'
            'module_param_named(tapeos_cap_1080p, nouveau_tapeos_cap_1080p, int, 0644);',
            1,
        )
        conn_p.write_text(ctxt)
        print('patched nouveau_connector.c: added tapeos_cap_1080p parameter alias')
    else:
        inc_anchor = '#include <nvif/if0011.h>\n'
        param_code = inc_anchor + '''#include <linux/moduleparam.h>
static int nouveau_tapeos_cap_1080p = -1;
module_param_named(tapeos_cap_1080p, nouveau_tapeos_cap_1080p, int, 0644);
MODULE_PARM_DESC(tapeos_cap_1080p, "Cap external display modes to 1920x1080@60Hz when GPU lacks reclocking (-1=auto, 0=off, 1=on)");
'''
        ctxt = ctxt.replace(inc_anchor, param_code, 1)
        mv_anchor = '\tif (clock < min_clock)\n\t\treturn MODE_CLOCK_LOW;\n\tif (clock > max_clock)\n\t\treturn MODE_CLOCK_HIGH;\n\n\treturn MODE_OK;'
        mv_repl = '''\tif (clock < min_clock)
\t\treturn MODE_CLOCK_LOW;
\tif (clock > max_clock)
\t\treturn MODE_CLOCK_HIGH;

\tif (nv_encoder->dcb->type == DCB_OUTPUT_TMDS ||
\t    nv_encoder->dcb->type == DCB_OUTPUT_DP) {
\t\tstruct nouveau_drm *drm = nouveau_drm(connector->dev);
\t\tu16 chipset = drm->client.device.info.chipset;
\t\tint cap = nouveau_tapeos_cap_1080p;
\t\tif (cap < 0)
\t\t\tcap = (chipset >= 0x110 && chipset < 0x160) ? 1 : 0;
\t\tif (cap > 0 && (mode->hdisplay > 1920 || mode->vdisplay > 1200 ||
\t\t                drm_mode_vrefresh(mode) > 62)) {
\t\t\tconst struct drm_display_mode *m;
\t\t\tbool has_fhd = false;
\t\t\tlist_for_each_entry(m, &connector->probed_modes, head) {
\t\t\t\tif (m->hdisplay >= 1280 && m->hdisplay <= 1920 &&
\t\t\t\t    m->vdisplay <= 1200 && drm_mode_vrefresh(m) <= 62) {
\t\t\t\t\thas_fhd = true;
\t\t\t\t\tbreak;
\t\t\t\t}
\t\t\t}
\t\t\tif (has_fhd)
\t\t\t\treturn MODE_CLOCK_HIGH;
\t\t}
\t}

\treturn MODE_OK;'''
        ctxt = ctxt.replace(mv_anchor, mv_repl, 1)
        conn_p.write_text(ctxt)
        print('patched nouveau_connector.c: added tapeos_cap_1080p auto-60Hz cap')
PY
echo "Kernel patches verified."
EOF

for ED in $EDITIONS; do
  case "$ED" in
    free|igpu|dgpu) ;;
    *) echo "Unknown edition '$ED' (expected free, igpu, or dgpu)" >&2; exit 1 ;;
  esac

  echo ""
  echo "=================================================================="
  echo "=== [Step 2: $ED] Compiling kernel, modules & stage0 initramfs ==="
  echo "=================================================================="

  docker run --rm -i --platform linux/amd64 -v "$VOL":/build -v "$ROOT":/host:ro -v "$W":/cfg gbos-kbuild bash -s <<EOF
set -e
C=/build/inputs/clang-r584948c
[ -x "\$C/bin/clang" ] || C=/build/inputs/clang-r584948b
CC_BIN=\$(ls \$C/bin/clang-[0-9]* 2>/dev/null | head -1)
[ -n "\$CC_BIN" ] && [ -x "\$CC_BIN" ] || CC_BIN=\$C/bin/clang
export PATH=\$C/bin:\$PATH LD_LIBRARY_PATH=\$C/lib:\$LD_LIBRARY_PATH
git config --global --add safe.directory /build/inputs/KernelSU

OUTDIR=/build/out-$ED
MODROOT=/build/modroot-$ED
if [ "$CONFIG_ONLY" != "1" ] && [ "$ED" != "free" ] && [ ! -f "\$OUTDIR/vmlinux" ] && [ -f /build/out-free/vmlinux ]; then
  echo "[$ED] Seeding incremental Kbuild object cache from /build/out-free ..."
  rm -rf "\$OUTDIR"
  cp -a /build/out-free "\$OUTDIR"
  rm -f "\$OUTDIR/stage0.cpio"
fi
mkdir -p "\$OUTDIR"

python3 /host/framework/kernel/configure_editions.py --edition $ED --ksrc /build/src /cfg/base.config "\$OUTDIR/.config"
CMDLINE=\$(cat /host/framework/kernel/cmdline.txt)
if [ "$ED" = "free" ]; then
  CMDLINE=\$(echo "\$CMDLINE" | sed -e 's/androidboot\.hardware=[^ ]* *//g' -e 's/androidboot\.slot_suffix=[^ ]* *//g')
  CMDLINE="\$CMDLINE usbcore.autosuspend=-1"
elif [ "$ED" = "dgpu" ]; then
  CMDLINE="\$CMDLINE nouveau.modeset=1 nouveau.atomic=1 usbcore.autosuspend=-1"
else
  CMDLINE="\$CMDLINE usbcore.autosuspend=-1"
fi
/build/src/scripts/config --file "\$OUTDIR/.config" \\
  --set-str CMDLINE "\$CMDLINE" \\
  --set-str INITRAMFS_SOURCE ""

make -C /build/src O="\$OUTDIR" ARCH=x86_64 LLVM=\$C/bin/ CC=\$CC_BIN olddefconfig > /dev/null
python3 /host/framework/kernel/configure_editions.py --check $ED "\$OUTDIR/.config"
if [ "$CONFIG_ONLY" = "1" ]; then
  exit 0
fi

make -C /build/src O="\$OUTDIR" ARCH=x86_64 LLVM=\$C/bin/ CC=\$CC_BIN -j$JOBS bzImage modules

rm -rf "\$MODROOT"
make -C /build/src O="\$OUTDIR" ARCH=x86_64 LLVM=\$C/bin/ CC=\$CC_BIN \\
  modules_install INSTALL_MOD_PATH="\$MODROOT" INSTALL_MOD_STRIP=1 > /dev/null

python3 /host/framework/kernel/make_edition_initramfs.py "\$MODROOT" "\$OUTDIR/stage0.cpio"
/build/src/scripts/config --file "\$OUTDIR/.config" --set-str INITRAMFS_SOURCE "\$OUTDIR/stage0.cpio"
make -C /build/src O="\$OUTDIR" ARCH=x86_64 LLVM=\$C/bin/ CC=\$CC_BIN olddefconfig > /dev/null
make -C /build/src O="\$OUTDIR" ARCH=x86_64 LLVM=\$C/bin/ CC=\$CC_BIN -j$JOBS bzImage
echo "[$ED] Kernel + modules + embedded stage0 build complete."
EOF

  [ "$CONFIG_ONLY" = "1" ] && continue

  echo "=== [Step 3: $ED] Exporting package to framework/editions/$ED/ ==="
  ED_DST="$ROOT/framework/editions/$ED"
  rm -rf "$ED_DST"
  mkdir -p "$ED_DST/modules/lib" "$ED_DST/kmod" "$ED_DST/grub"

  docker run --rm -i --platform linux/amd64 -v "$VOL":/build -v "$ROOT":/host gbos-kbuild bash -s <<EOF
set -e
OUTDIR=/build/out-$ED
MODROOT=/build/modroot-$ED
DST=/host/framework/editions/$ED

REL=\$(cat "\$OUTDIR/include/config/kernel.release")
[ -f "\$MODROOT/lib/modules/\$REL/modules.dep" ] || { echo "Missing modules.dep for \$REL" >&2; exit 1; }
SAMPLE_KO=\$(find "\$MODROOT/lib/modules/\$REL/kernel" -name '*.ko' | head -1)
grep -aq "vermagic=\$REL " "\$SAMPLE_KO" || { echo "vermagic mismatch in \$SAMPLE_KO (expected \$REL)" >&2; exit 1; }
rm -f "\$MODROOT/lib/modules/\$REL/build" "\$MODROOT/lib/modules/\$REL/source" 2>/dev/null || true

sh /host/framework/kernel/module_build_id.sh "\$OUTDIR/arch/x86/boot/bzImage" "\$MODROOT/lib/modules/\$REL" > "\$MODROOT/lib/modules/\$REL/tapeos-build-id"
(cd "\$MODROOT/lib/modules/\$REL" && find kernel -name '*.ko' | LC_ALL=C sort) > "\$DST/MODULES.txt"

cp "\$OUTDIR/arch/x86/boot/bzImage" "\$DST/BOOTX64.EFI"
cp "\$OUTDIR/stage0.cpio" "\$DST/stage0.cpio"
cp "\$OUTDIR/.config" "\$DST/kernel.config"
cp -a "\$MODROOT/lib/modules" "\$DST/modules/lib/"

for m in btusb btintel btintel_pcie btrtl btqca btbcm btmtk ath3k; do
  f=\$(find "\$MODROOT/lib/modules/\$REL/kernel/drivers/bluetooth" -name "\$m.ko" 2>/dev/null | head -1)
  [ -n "\$f" ] && cp "\$f" "\$DST/kmod/\$m.ko"
done

chown -R $(id -u):$(id -g) "\$DST" 2>/dev/null || true
EOF

  case "$ED" in
    free)
      DEF_OPTS="storage-legacy-ide-pata,storage-sata-ahci,storage-nvme-vmd,storage-filesystems,input-ps2-legacy,input-touchpad-i2c-rmi"
      cat > "$ED_DST/grub/grub.cfg" <<GRUBEOF
set timeout=5
set default=0

if [ -e /EFI/BOOT/KERNELX64.EFI ]; then
    set kimg=/EFI/BOOT/KERNELX64.EFI
else
    set kimg=/EFI/BOOT/BOOTX64.EFI
fi

menuentry "TapeOS Free" {
    linux \$kimg options=$DEF_OPTS usbcore.autosuspend=-1
}

menuentry "TapeOS Free (Modo seguro / graficos VESA)" {
    linux \$kimg nomodeset HWACCEL=0 options=gpu-vesa-safe,$DEF_OPTS loglevel=7 usbcore.autosuspend=-1
}

menuentry "TapeOS Free (Diagnostico detallado)" {
    linux \$kimg options=$DEF_OPTS loglevel=7 usbcore.autosuspend=-1
}

menuentry "Instalar TapeOS Free en disco interno" {
    linux \$kimg mode=install options=$DEF_OPTS usbcore.autosuspend=-1
}

menuentry "Apagar el equipo" {
    halt
}
GRUBEOF
      cat > "$ED_DST/tapeos.cfg" <<CFGEOF
# MODE: boot | live | ask = arrancar Android; install = ejecutar install.sh
MODE=boot
EDITION=free
REQUIRE_AVX=0
DENSITY=auto
HIDE_BATTERY=auto
HWDETECT=1
PROFILES="$(echo "$DEF_OPTS" | tr ',' ' ')"
PROFILES_AUTO=1
MODOPTS="btusb.enable_autosuspend=0 mt7921_common.disable_clc=1"
CFGEOF
      for b in mbr_boot.bin core_gap.bin; do
        [ -f "$ROOT/framework/runtime/bios/$b" ] && cp "$ROOT/framework/runtime/bios/$b" "$ED_DST/grub/$b"
      done
      ;;
    igpu)
      DEF_OPTS="storage-nvme-vmd,storage-emmc-ufs-cardreader,input-touchpad-i2c-rmi,audio-intel-sof-soundwire,audio-amd-acp"
      cat > "$ED_DST/grub/grub.cfg" <<GRUBEOF
set timeout=4
set default=0

if [ -e /EFI/BOOT/KERNELX64.EFI ]; then
    set kimg=/EFI/BOOT/KERNELX64.EFI
else
    set kimg=/EFI/BOOT/BOOTX64.EFI
fi

menuentry "TapeOS" {
    linux \$kimg options=$DEF_OPTS usbcore.autosuspend=-1
}

menuentry "TapeOS (Modo seguro / sin aceleracion grafica)" {
    linux \$kimg nomodeset options=gpu-vesa-safe,$DEF_OPTS loglevel=7 usbcore.autosuspend=-1
}

menuentry "TapeOS (Diagnostico detallado)" {
    linux \$kimg options=$DEF_OPTS loglevel=7 usbcore.autosuspend=-1
}

menuentry "Instalar TapeOS en disco interno" {
    linux \$kimg mode=install options=$DEF_OPTS usbcore.autosuspend=-1
}

menuentry "Apagar el equipo" {
    halt
}
GRUBEOF
      cat > "$ED_DST/tapeos.cfg" <<CFGEOF
# MODE: boot | live | ask = arrancar Android; install = ejecutar install.sh
MODE=boot
EDITION=igpu
REQUIRE_AVX=1
DENSITY=auto
HIDE_BATTERY=auto
HWDETECT=1
PROFILES="$(echo "$DEF_OPTS" | tr ',' ' ')"
PROFILES_AUTO=1
MODOPTS="btusb.enable_autosuspend=0 mt7921_common.disable_clc=1"
CFGEOF
      ;;
    dgpu)
      DEF_OPTS="storage-nvme-vmd,storage-sata-ahci,gpu-nvidia-maxwell-pascal,gpu-nvidia-turing-ada,gpu-amd-dgpu-modern,gpu-intel-arc-dgpu,input-gaming-peripherals"
      cat > "$ED_DST/grub/grub.cfg" <<GRUBEOF
set timeout=4
set default=0

if [ -e /EFI/BOOT/KERNELX64.EFI ]; then
    set kimg=/EFI/BOOT/KERNELX64.EFI
else
    set kimg=/EFI/BOOT/BOOTX64.EFI
fi

menuentry "TapeOS" {
    linux \$kimg options=$DEF_OPTS nouveau.modeset=1 nouveau.atomic=1 usbcore.autosuspend=-1
}

menuentry "TapeOS (Alta resolucion 4K sin limite de reloj)" {
    linux \$kimg options=$DEF_OPTS nouveau.modeset=1 nouveau.atomic=1 nouveau.tapeos_cap_1080p=0 usbcore.autosuspend=-1
}

menuentry "TapeOS (Modo seguro / sin aceleracion grafica)" {
    linux \$kimg nomodeset options=gpu-vesa-safe,$DEF_OPTS loglevel=7 usbcore.autosuspend=-1
}

menuentry "TapeOS (Diagnostico detallado)" {
    linux \$kimg options=$DEF_OPTS loglevel=7 nouveau.modeset=1 nouveau.atomic=1 usbcore.autosuspend=-1
}

menuentry "Instalar TapeOS en disco interno" {
    linux \$kimg mode=install options=$DEF_OPTS nouveau.modeset=1 nouveau.atomic=1 usbcore.autosuspend=-1
}

menuentry "Apagar el equipo" {
    halt
}
GRUBEOF
      cat > "$ED_DST/tapeos.cfg" <<CFGEOF
# MODE: boot | live | ask = arrancar Android; install = ejecutar install.sh
MODE=boot
EDITION=dgpu
REQUIRE_AVX=1
DENSITY=auto
HIDE_BATTERY=auto
HWDETECT=1
PROFILES="$(echo "$DEF_OPTS" | tr ',' ' ')"
PROFILES_AUTO=1
MODOPTS="nouveau.modeset=1 nouveau.atomic=1 btusb.enable_autosuspend=0 mt7921_common.disable_clc=1"
CFGEOF
      ;;
  esac

  python3 - "$ED" "$ED_DST" <<'PY'
import datetime, hashlib, json, pathlib, sys
ed, dst = sys.argv[1], pathlib.Path(sys.argv[2])
kfile = dst / 'BOOTX64.EFI'
cfile = dst / 'stage0.cpio'
mods_dir = next((dst / 'modules/lib/modules').iterdir())
krel = mods_dir.name
build_id = (mods_dir / 'tapeos-build-id').read_text().strip()
mod_list = [l for l in (dst / 'MODULES.txt').read_text().splitlines() if l.strip()]

def sha256(p: pathlib.Path) -> str:
    h = hashlib.sha256()
    with p.open('rb') as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b''):
            h.update(chunk)
    return h.hexdigest()

meta = {
    "edition": ed,
    "kernel_release": krel,
    "module_build_id": build_id,
    "built_at_utc": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
    "bootx64_efi_bytes": kfile.stat().st_size,
    "bootx64_efi_sha256": sha256(kfile),
    "stage0_cpio_bytes": cfile.stat().st_size,
    "stage0_cpio_sha256": sha256(cfile),
    "module_count": len(mod_list),
    "firmware_modes": ["bios-mbr", "uefi-x64"] if ed == "free" else ["uefi-x64", "bios-mbr"],
    "requires_avx2": False if ed == "free" else True,
    "graphics_stack": {
        "free": ["i915", "xe", "gma500", "radeon", "amdgpu", "nouveau", "vesafb", "simpledrm", "virtio_gpu"],
        "igpu": ["i915", "xe", "amdgpu", "radeon", "ivpu", "amdxdna"],
        "dgpu": ["nouveau (NVK)", "amdgpu (RADV)", "xe/i915 (Arc)", "radeon"],
    }[ed],
}
(dst / 'EDITION.json').write_text(json.dumps(meta, indent=2) + '\n')
print(f"[{ed}] EDITION.json written: kernel={krel}, modules={len(mod_list)}, sha256={meta['bootx64_efi_sha256'][:16]}...")
PY
done

echo ""
echo "=== All requested TapeOS editions built successfully! ==="
for ED in $EDITIONS; do
  [ -f "$ROOT/framework/editions/$ED/EDITION.json" ] && echo "--- $ED ---" && cat "$ROOT/framework/editions/$ED/EDITION.json" || true
done
