#!/usr/bin/env python3
"""Build stage0 initramfs CPIO for any TapeOS edition (free, full).

Embeds:
  1. busybox + stage0_init.sh (/init)
  2. framework/base/runtime/load_profiles.sh + framework/base/profiles/**/*.sh into /etc/tapeos-profiles
     so early storage/bus profiles run BEFORE the boot partition is mounted.
  3. Boot-critical storage, USB, MMC/SDHCI, UFS, PATA/SATA, FireWire, Virtio, HID/keyboard,
     and wireless/BT modules with full dependency closure from modules.dep.

Usage:
  make_edition_initramfs.py MODULES_ROOT OUT.cpio
"""
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile

HERE = pathlib.Path(__file__).resolve().parent
FRAMEWORK = HERE.parent
ROOT = FRAMEWORK.parent
sys.path.insert(0, str(HERE))
from cpio_tree import pack  # noqa: E402

STAGE0_MODULE_PATTERNS = [
    r'^kernel/drivers/acpi/video\.ko$',
    r'^kernel/drivers/block/(virtio_blk|zram/zram)\.ko$',
    r'^kernel/mm/zsmalloc\.ko$',
    r'^kernel/drivers/nvme/.*\.ko$',
    r'^kernel/drivers/pci/controller/vmd\.ko$',
    r'^kernel/drivers/ata/(ahci|libahci|ata_piix|ata_generic|pata_amd|pata_atiixp|pata_via|pata_sis|pata_jmicron|pata_marvell|pata_sch|pata_oldpiix|pata_acpi|sata_nv|sata_via|sata_sis|sata_sil|sata_sil24|sata_promise|sata_uli|sata_mv)\.ko$',
    r'^kernel/drivers/scsi/(sd_mod|sr_mod|sg|virtio_scsi|hv_storvsc|vmw_pvscsi|megaraid/megaraid_sas|mpt3sas/mpt3sas)\.ko$',
    r'^kernel/drivers/ufs/.*\.ko$',
    r'^kernel/drivers/mmc/.*\.ko$',
    r'^kernel/drivers/memstick/.*\.ko$',
    r'^kernel/drivers/misc/cardreader/.*\.ko$',
    r'^kernel/drivers/firewire/(firewire-core|firewire-ohci|firewire-sbp2)\.ko$',
    r'^kernel/drivers/usb/(storage/.*|host/.*|common/.*|core/.*|class/cdc-acm)\.ko$',
    r'^kernel/drivers/virtio/.*\.ko$',
    r'^kernel/drivers/hid/(hid|hid-generic|usbhid/usbhid|hid-multitouch|hid-apple|hid-microsoft|hid-lenovo|hid-logitech.*|i2c-hid/.*|intel-ish-hid/.*|intel-thc-hid/.*|amd-sfh-hid/.*|surface-hid/.*)\.ko$',
    r'^kernel/drivers/i2c/busses/(i2c-i801|i2c-piix4|i2c-designware-.*|i2c-amd-mp2.*)\.ko$',
    r'^kernel/drivers/platform/surface/(surface_aggregator.*)\.ko$',
    r'^kernel/drivers/platform/x86/(wmi|wmi-bmof)\.ko$',
    r'^kernel/drivers/thunderbolt/.*\.ko$',
    r'^kernel/fs/(exfat|ntfs3|f2fs|btrfs|overlayfs|squashfs|isofs|udf|fuse)/.*\.ko$',
    r'^kernel/drivers/bluetooth/(btusb|btintel|btintel_pcie|btrtl|btqca|btbcm|btmtk|ath3k|hci_uart)\.ko$',
    r'^kernel/net/bluetooth/.*\.ko$',
    r'^kernel/net/rfkill/.*\.ko$',
    r'^kernel/net/wireless/.*\.ko$',
    r'^kernel/net/mac80211/.*\.ko$',
    r'^kernel/lib/crypto/libarc4\.ko$',
    r'^kernel/crypto/michael_mic\.ko$',
]


def parse_modules_dep(dep_file: pathlib.Path) -> dict[str, list[str]]:
    deps: dict[str, list[str]] = {}
    for line in dep_file.read_text(errors='ignore').splitlines():
        if ':' not in line:
            continue
        mod, rest = line.split(':', 1)
        deps[mod.strip()] = [d.strip() for d in rest.split() if d.strip()]
    return deps


def collect_with_deps(wanted: set[str], dep_map: dict[str, list[str]]) -> set[str]:
    resolved: set[str] = set()
    stack = list(wanted)
    while stack:
        m = stack.pop()
        if m in resolved:
            continue
        resolved.add(m)
        for d in dep_map.get(m, []):
            if d not in resolved:
                stack.append(d)
    return resolved


def main() -> None:
    if len(sys.argv) != 3:
        sys.exit('Usage: make_edition_initramfs.py MODULES_ROOT OUT.cpio')

    modroot = pathlib.Path(sys.argv[1])
    out_cpio = pathlib.Path(sys.argv[2])
    lib_mods = modroot / 'lib/modules'
    if not lib_mods.is_dir():
        sys.exit(f'No lib/modules in {modroot}')

    vers = sorted(p.name for p in lib_mods.iterdir() if p.is_dir())
    if not vers:
        sys.exit(f'Empty lib/modules in {modroot}')
    ver = vers[0]
    src_moddir = lib_mods / ver
    dep_file = src_moddir / 'modules.dep'
    if not dep_file.is_file():
        sys.exit(f'Missing {dep_file}')

    dep_map = parse_modules_dep(dep_file)
    compiled_regs = [re.compile(p) for p in STAGE0_MODULE_PATTERNS]

    seed_mods: set[str] = set()
    for rel_mod in dep_map:
        if any(r.search(rel_mod) for r in compiled_regs):
            seed_mods.add(rel_mod)

    final_mods = collect_with_deps(seed_mods, dep_map)

    with tempfile.TemporaryDirectory(prefix='tapeos_stage0_') as tmp:
        w = pathlib.Path(tmp)
        dest_moddir = w / 'lib/modules' / ver
        dest_moddir.mkdir(parents=True, exist_ok=True)

        copied = 0
        for rel_mod in sorted(final_mods):
            s = src_moddir / rel_mod
            if s.is_file():
                d = dest_moddir / rel_mod
                d.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(s, d)
                copied += 1

        for meta in src_moddir.glob('modules.*'):
            if meta.is_file():
                shutil.copy2(meta, dest_moddir / meta.name)
        if shutil.which('depmod'):
            subprocess.run(['depmod', '-b', str(w), ver], check=False)

        prof_src = FRAMEWORK / 'profiles'
        load_src = FRAMEWORK / 'runtime/load_profiles.sh'
        if prof_src.is_dir() and load_src.is_file():
            etc_prof = w / 'etc/tapeos-profiles'
            shutil.copytree(prof_src, etc_prof / 'profiles')
            shutil.copy2(load_src, etc_prof / 'load_profiles.sh')

        busybox = (FRAMEWORK / 'runtime/busybox').read_bytes()
        init_sh = (FRAMEWORK / 'runtime/stage0_init.sh').read_bytes()
        extra = [(d, 0o40755, b'', 0, 0) for d in ('dev', 'proc', 'sys', 'bin', 'etc', 'new', 'tapeos')]
        extra += [
            ('dev/console', 0o20600, b'', 5, 1),
            ('bin/busybox', 0o100755, busybox, 0, 0),
            ('init', 0o100755, init_sh, 0, 0),
        ]
        out_cpio.parent.mkdir(parents=True, exist_ok=True)
        out_cpio.write_bytes(pack(str(w), extra=extra))
        print(f'stage0 initramfs: {out_cpio} ({out_cpio.stat().st_size} bytes, {copied} stage0 modules for {ver})')


if __name__ == '__main__':
    main()
