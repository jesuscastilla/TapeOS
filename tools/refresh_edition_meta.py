#!/usr/bin/env python3
"""Regenera o valida framework/editions/<ed>/EDITION.json desde los binarios reales.

La fuente de verdad de cada manifiesto son los archivos del propio paquete:
BOOTX64.EFI, stage0.cpio, MODULES.txt y modules/lib/modules/<krel>/tapeos-build-id.

Uso:
  python tools/refresh_edition_meta.py                 # regenera free y full
  python tools/refresh_edition_meta.py --edition full  # solo una edicion
  python tools/refresh_edition_meta.py --check         # valida sin escribir
"""
import argparse
import datetime
import hashlib
import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
EDITIONS = ("free", "full")

GRAPHICS_STACK = {
    "free": ["i915", "xe", "gma500", "radeon", "amdgpu", "nouveau", "vesafb", "simpledrm", "virtio_gpu"],
    "full": ["i915 (ANV)", "xe (Xe2/Arc)", "amdgpu (RADV iGPU/dGPU)", "nouveau (NVK)", "radeon", "ivpu", "amdxdna"],
}
FIRMWARE_MODES = {
    "free": ["bios-mbr", "uefi-x64"],
    "full": ["uefi-x64", "bios-mbr"],
}
INTEGRITY_FIELDS = (
    "edition",
    "kernel_release",
    "module_build_id",
    "bootx64_efi_bytes",
    "bootx64_efi_sha256",
    "stage0_cpio_bytes",
    "stage0_cpio_sha256",
    "module_count",
    "firmware_modes",
    "requires_avx2",
    "graphics_stack",
)


def sha256(path: pathlib.Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def module_info(edition_dir: pathlib.Path):
    modules_root = edition_dir / "modules" / "lib" / "modules"
    if not modules_root.is_dir():
        return None, None
    releases = sorted(path.name for path in modules_root.iterdir() if path.is_dir())
    if len(releases) != 1:
        raise SystemExit(
            f"[{edition_dir.name}] se esperaba un unico directorio de modulos, encontrados: {releases}"
        )
    krel = releases[0]
    build_id_file = modules_root / krel / "tapeos-build-id"
    build_id = ""
    if build_id_file.is_file():
        build_id = build_id_file.read_text(encoding="utf-8", errors="ignore").strip()
    return krel, build_id


def build_meta(edition: str) -> dict:
    edition_dir = ROOT / "framework" / "editions" / edition
    kernel = edition_dir / "BOOTX64.EFI"
    stage0 = edition_dir / "stage0.cpio"
    modules_txt = edition_dir / "MODULES.txt"
    for required in (kernel, stage0, modules_txt):
        if not required.is_file():
            raise FileNotFoundError(f"[{edition}] falta el artefacto requerido: {required}")

    krel, build_id = module_info(edition_dir)
    if not krel:
        raise FileNotFoundError(f"[{edition}] falta modules/lib/modules/<krel>")

    module_count = 0
    for line in modules_txt.read_text(encoding="utf-8", errors="ignore").splitlines():
        if line.strip():
            module_count += 1

    return {
        "edition": edition,
        "kernel_release": krel,
        "module_build_id": build_id,
        "built_at_utc": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "bootx64_efi_bytes": kernel.stat().st_size,
        "bootx64_efi_sha256": sha256(kernel),
        "stage0_cpio_bytes": stage0.stat().st_size,
        "stage0_cpio_sha256": sha256(stage0),
        "module_count": module_count,
        "firmware_modes": FIRMWARE_MODES[edition],
        "requires_avx2": edition != "free",
        "graphics_stack": GRAPHICS_STACK[edition],
    }


def render(meta: dict) -> str:
    return json.dumps(meta, indent=2, ensure_ascii=False) + "\n"


def diff_meta(expected: dict, current: dict) -> list:
    problems = []
    for field in INTEGRITY_FIELDS:
        if expected.get(field) != current.get(field):
            problems.append(
                f"{field}: esperado {expected.get(field)!r}, actual {current.get(field)!r}"
            )
    return problems


def main() -> int:
    parser = argparse.ArgumentParser(description="Regenera o valida los EDITION.json de TapeOS.")
    parser.add_argument("--edition", choices=("free", "full", "all"), default="all")
    parser.add_argument("--check", action="store_true", help="valida sin escribir")
    args = parser.parse_args()

    editions = EDITIONS if args.edition == "all" else (args.edition,)
    failures = 0

    for edition in editions:
        meta_path = ROOT / "framework" / "editions" / edition / "EDITION.json"
        try:
            expected = build_meta(edition)
        except (FileNotFoundError, SystemExit) as exc:
            print(f"FAIL [{edition}] {exc}", file=sys.stderr)
            failures += 1
            continue

        if args.check:
            if not meta_path.is_file():
                print(f"FAIL [{edition}] falta {meta_path}", file=sys.stderr)
                failures += 1
                continue
            try:
                current = json.loads(meta_path.read_text(encoding="utf-8"))
            except json.JSONDecodeError as exc:
                print(f"FAIL [{edition}] EDITION.json invalido: {exc}", file=sys.stderr)
                failures += 1
                continue
            problems = diff_meta(expected, current)
            if problems:
                print(f"FAIL [{edition}] EDITION.json desactualizado:", file=sys.stderr)
                for problem in problems:
                    print(f"  - {problem}", file=sys.stderr)
                failures += 1
            else:
                print(f"OK   [{edition}] EDITION.json coincide con los binarios")
        else:
            meta_path.write_text(render(expected), encoding="utf-8", newline="\n")
            print(
                f"OK   [{edition}] EDITION.json actualizado: "
                f"{expected['kernel_release']}, {expected['module_count']} modulos"
            )

    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())