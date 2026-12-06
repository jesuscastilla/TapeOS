#!/usr/bin/env python3
"""Genera o valida los fragmentos Kbuild de TapeOS (framework/kernel/configs/*.fragment).

Cada fragmento es el delta exacto entre framework/kernel/base.config (configuracion
base comun, integrada =y para EROFS/SquashFS/ISO9660/UDF/OverlayFS/BINDER/PSI) y el
.config resuelto de la edicion (framework/editions/<ed>/kernel.config, producido por
configure_editions.py + olddefconfig).

build_editions.sh prefiere fusionar base.config + <ed>.fragment con
scripts/kconfig/merge_config.sh (sin -m: base allnoconfig, porque base.config ya es
una configuracion completa); configure_editions.py queda como fallback y para
--check de simbolos requeridos.

Flujo de trabajo cuando cambia la politica de modulos:
  1. sh framework/kernel/build_editions.sh --config-only free full
  2. python tools/split_kernel_configs.py   (regenera los fragmentos desde kernel.config)
  3. python tools/split_kernel_configs.py --check

Uso:
  python tools/split_kernel_configs.py [--check]
"""
import argparse
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
EDITIONS = ("free", "full")
BASE = ROOT / "framework" / "kernel" / "base.config"
FRAG_DIR = ROOT / "framework" / "kernel" / "configs"
LINE_RE = re.compile(r"^CONFIG_([A-Za-z0-9_]+)=(.*)$")
UNSET_RE = re.compile(r"^# CONFIG_([A-Za-z0-9_]+) is not set$")


def parse_config(text: str) -> dict:
    values = {}
    for line in text.splitlines():
        match = LINE_RE.match(line)
        if match:
            values[match.group(1)] = match.group(2)
            continue
        match = UNSET_RE.match(line)
        if match:
            values[match.group(1)] = "n"
    return values


def fragment_lines(base: dict, resolved: dict) -> list:
    lines = []
    for key in sorted(resolved):
        value = resolved[key]
        if value == "n":
            if base.get(key) not in (None, "n"):
                lines.append(f"# CONFIG_{key} is not set")
        elif base.get(key) != value:
            lines.append(f"CONFIG_{key}={value}")
    return lines


def apply_fragment(base: dict, lines: list) -> dict:
    merged = dict(base)
    for line in lines:
        match = LINE_RE.match(line)
        if match:
            merged[match.group(1)] = match.group(2)
            continue
        match = UNSET_RE.match(line)
        if match:
            merged[match.group(1)] = "n"
    return merged


def render_fragment(base: dict, resolved: dict) -> str:
    return "\n".join(fragment_lines(base, resolved)) + "\n"


def main() -> int:
    parser = argparse.ArgumentParser(description="Genera o valida los fragmentos Kbuild de TapeOS.")
    parser.add_argument("--check", action="store_true", help="valida sin escribir")
    args = parser.parse_args()

    if not BASE.is_file():
        print(f"FAIL falta {BASE}", file=sys.stderr)
        return 1
    base = parse_config(BASE.read_text(encoding="utf-8", errors="ignore"))
    print(f"base.config: {len(base)} simbolos")
    FRAG_DIR.mkdir(parents=True, exist_ok=True)

    failures = 0
    for edition in EDITIONS:
        kcfg = ROOT / "framework" / "editions" / edition / "kernel.config"
        frag_path = FRAG_DIR / f"{edition}.fragment"
        if not kcfg.is_file():
            print(f"WARN [{edition}] kernel.config ausente; no se puede (re)generar el fragmento", file=sys.stderr)
            continue
        resolved = parse_config(kcfg.read_text(encoding="utf-8", errors="ignore"))
        expected = render_fragment(base, resolved)
        n_lines = sum(1 for _ in expected.splitlines())

        if args.check:
            if not frag_path.is_file():
                print(f"FAIL [{edition}] falta {frag_path}", file=sys.stderr)
                failures += 1
                continue
            current = frag_path.read_text(encoding="utf-8")
            if current != expected:
                print(f"FAIL [{edition}] fragmento desactualizado: ejecuta tools/split_kernel_configs.py", file=sys.stderr)
                failures += 1
            elif not all(apply_fragment(base, expected.splitlines()).get(k, "n") == resolved.get(k, "n")
                         for k in set(resolved) | set(apply_fragment(base, expected.splitlines()))):
                print(f"FAIL [{edition}] el fragmento no reproduce kernel.config", file=sys.stderr)
                failures += 1
            else:
                print(f"OK   [{edition}] fragmento reproduce kernel.config ({n_lines} lineas)")
        else:
            frag_path.write_text(expected, encoding="utf-8", newline="\n")
            print(f"OK   [{edition}] fragmento regenerado: {frag_path} ({n_lines} lineas)")

    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())