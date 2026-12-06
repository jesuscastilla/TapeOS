#!/usr/bin/env python3
"""Fuente unica de las plantillas de arranque de TapeOS: grub.cfg y tapeos.cfg.

Genera o valida las plantillas estaticas de framework/flavors/<ed>/ y permite
renderizar variantes por equipo (perfiles y blacklists) para instaladores y
ensambladores. BootManager.psm1 es el puerto PowerShell de esta misma plantilla.

Uso:
  python tools/render_boot_config.py [--check]
  python tools/render_boot_config.py --edition free --profiles p1,p2 --blacklists m1 --out DIR
"""
import argparse
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent.parent
EDITIONS = ("free", "full")

DEFAULT_PROFILES = {
    "free": "storage-legacy-ide-pata,storage-sata-ahci,storage-nvme-vmd,storage-filesystems,input-ps2-legacy,input-touchpad-i2c-rmi",
    "full": "storage-nvme-vmd,storage-sata-ahci,storage-emmc-ufs-cardreader,input-touchpad-i2c-rmi,audio-intel-sof-soundwire,audio-amd-acp",
}
GPU_KARGS = "nouveau.modeset=1 nouveau.atomic=1 nouveau.tapeos_cap_1080p=0 nouveau.pstate=1"
INSTALL_GPU_KARGS = "nouveau.modeset=1 nouveau.atomic=1 nouveau.tapeos_cap_1080p=0"
MODOPTS = "nouveau.modeset=1 nouveau.atomic=1 nouveau.tapeos_cap_1080p=0 nouveau.pstate=1 btusb.enable_autosuspend=0 mt7921_common.disable_clc=1"


def grub_cfg(edition: str, options_csv: str, blocked) -> str:
    title = "TapeOS Free" if edition == "free" else "TapeOS"
    safe_extra = "HWACCEL=0 " if edition == "free" else ""
    bl = " modprobe.blacklist=" + ",".join(blocked) if blocked else ""
    lines = [
        "set timeout=4",
        "set default=0",
        "set menu_color_normal=cyan/black",
        "set menu_color_highlight=black/cyan",
        "",
        "set kimg=/EFI/BOOT/KERNELX64.EFI",
        "",
        f"menuentry \"{title}\" {{",
        f"    linux $kimg quiet loglevel=0 vt.global_cursor_default=0 fbcon=vc:2-6 options={options_csv} {GPU_KARGS} usbcore.autosuspend=-1{bl}",
        "}",
        "",
        f"menuentry \"{title} (Safe Mode - No Hardware Acceleration)\" {{",
        f"    linux $kimg nomodeset {safe_extra}-v loglevel=7 options=gpu-vesa-safe,{options_csv} usbcore.autosuspend=-1{bl}",
        "}",
        "",
        f"menuentry \"{title} (Verbose Diagnostics)\" {{",
        f"    linux $kimg -v loglevel=7 options={options_csv} {GPU_KARGS} usbcore.autosuspend=-1{bl}",
        "}",
        "",
        f"menuentry \"Install {title} to Internal Disk\" {{",
        f"    linux $kimg mode=install -v loglevel=4 options={options_csv} {INSTALL_GPU_KARGS} usbcore.autosuspend=-1{bl}",
        "}",
        "",
        "menuentry \"Power Off\" {",
        "    halt",
        "}",
    ]
    return "\n".join(lines) + "\n"


def tapeos_cfg(edition: str, options_csv: str, blocked) -> str:
    req_avx = "0" if edition == "free" else "1"
    profiles = " ".join(options_csv.split(","))
    modopts = MODOPTS
    if blocked:
        modopts += " " + " ".join(f"blacklist={m}" for m in blocked)
    lines = [
        "# MODE: boot | live | ask = boot Android; install = run install.sh",
        "MODE=boot",
        f"EDITION={edition}",
        f"REQUIRE_AVX={req_avx}",
        "DENSITY=auto",
        "DEVICE_NAME=TapeOS",
        "HIDE_BATTERY=auto",
        "DESKTOP_LID_OPEN=1",
        "HWDETECT=1",
        f'PROFILES="{profiles}"',
        "PROFILES_AUTO=1",
        f'MODOPTS="{modopts}"',
    ]
    return "\n".join(lines) + "\n"


def render(edition: str, profiles_csv: str, blocked: list):
    return grub_cfg(edition, profiles_csv, blocked), tapeos_cfg(edition, profiles_csv, blocked)


def main() -> int:
    parser = argparse.ArgumentParser(description="Renderiza o valida grub.cfg y tapeos.cfg de TapeOS.")
    parser.add_argument("--edition", choices=("free", "full"), default=None)
    parser.add_argument("--profiles", default=None, help="CSV de perfiles (sustituye los de la edicion)")
    parser.add_argument("--blacklists", default="", help="CSV de modulos a bloquear")
    parser.add_argument("--out", default=None, help="directorio de salida para variantes")
    parser.add_argument("--check", action="store_true", help="valida las plantillas estaticas sin escribir")
    args = parser.parse_args()

    blocked = [m for m in args.blacklists.split(",") if m.strip()]

    if args.check:
        failures = 0
        for edition in EDITIONS:
            grub_path = ROOT / "framework" / "flavors" / edition / "grub" / "grub.cfg"
            cfg_path = ROOT / "framework" / "flavors" / edition / "tapeos.cfg"
            g, c = render(edition, DEFAULT_PROFILES[edition], [])
            for expected, path in ((g, grub_path), (c, cfg_path)):
                if not path.is_file():
                    print(f"FAIL [{edition}] falta {path}", file=sys.stderr)
                    failures += 1
                elif path.read_text(encoding="utf-8") != expected:
                    print(f"FAIL [{edition}] {path} no coincide con la plantilla: ejecuta tools/render_boot_config.py", file=sys.stderr)
                    failures += 1
                else:
                    print(f"OK   [{edition}] {path.name} coincide con la plantilla")
        return 1 if failures else 0

    editions = (args.edition,) if args.edition else EDITIONS
    for edition in editions:
        profiles = args.profiles if args.profiles is not None else DEFAULT_PROFILES[edition]
        g, c = render(edition, profiles, blocked)
        if args.out:
            out_dir = pathlib.Path(args.out)
            out_dir.mkdir(parents=True, exist_ok=True)
            (out_dir / "grub.cfg").write_text(g, encoding="utf-8", newline="\n")
            (out_dir / "tapeos.cfg").write_text(c, encoding="utf-8", newline="\n")
            print(f"OK   [{edition}] renderizado en {out_dir}")
        else:
            ed_dir = ROOT / "framework" / "flavors" / edition
            (ed_dir / "grub" / "grub.cfg").write_text(g, encoding="utf-8", newline="\n")
            (ed_dir / "tapeos.cfg").write_text(c, encoding="utf-8", newline="\n")
            print(f"OK   [{edition}] plantillas regeneradas")
    return 0


if __name__ == "__main__":
    sys.exit(main())