#!/usr/bin/env python3
"""Genera o valida docs/MODULOS.md: inventario de modulos por subsistema de las 2
ediciones oficiales del Framework (free/full) y los modulos que requiere cada perfil
de hardware, con los faltantes por edicion para poder integrarlos en los kernels.

Uso:
  python tools/gen_module_report.py [SALIDA.md]   # por defecto docs/MODULOS.md
  python tools/gen_module_report.py --check       # valida sin escribir
"""
import argparse
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
EDITIONS = ["free", "full"]
PROFILE_DIR = ROOT / "framework" / "base" / "profiles"
VALID_MOD_RE = re.compile(r"^[A-Za-z0-9_][A-Za-z0-9_-]*$")


def load_modules(ed):
    f = ROOT / "framework" / "flavors" / ed / "MODULES.txt"
    if not f.is_file():
        return set()
    return {line.strip() for line in f.read_text(encoding="utf-8", errors="ignore").splitlines() if line.strip()}


def load_builtins(ed):
    mod_root = ROOT / "framework" / "flavors" / ed / "modules" / "lib" / "modules"
    out = set()
    if mod_root.is_dir():
        for bf in mod_root.glob("*/modules.builtin"):
            for line in bf.read_text(encoding="utf-8", errors="ignore").splitlines():
                line = line.strip()
                if line:
                    out.add(norm(base_name(line)))
    return out


def norm(name):
    return name.replace("-", "_")


def base_name(rel):
    name = rel.split("/")[-1]
    for suf in (".ko.zst", ".ko.xz", ".ko.gz", ".ko"):
        if name.endswith(suf):
            return name[: -len(suf)]
    return name


def clean_shell_statements(raw_text):
    no_comments = []
    for line in raw_text.splitlines():
        stripped = line.lstrip()
        if stripped.startswith("#"):
            continue
        no_comments.append(line)
    joined = re.sub(r"\\\r?\n\s*", " ", "\n".join(no_comments))
    return [s.strip() for s in re.split(r"(?:;;|[;\n|&])+", joined) if s.strip()]


def extract_profile_modules(raw_text):
    mods = set()
    for stmt in clean_shell_statements(raw_text):
        stmt = re.sub(r"\d*>\s*\S+", "", stmt).strip()
        tokens = [t.strip("\"'") for t in stmt.split() if t.strip("\"'")]
        if not tokens:
            continue
        while tokens and tokens[0].endswith(")") and "(" not in tokens[0]:
            tokens = tokens[1:]
        if not tokens:
            continue
        cmd = tokens[0]
        if cmd == "prof_load":
            for tok in tokens[1:]:
                if VALID_MOD_RE.match(tok):
                    mods.add(norm(tok))
        elif cmd == "modprobe":
            args = [t for t in tokens[1:] if not t.startswith("-")]
            for tok in args:
                if "=" in tok:
                    continue
                if VALID_MOD_RE.match(tok):
                    mods.add(norm(tok))
    return sorted(mods)


def build_report():
    mods = {ed: load_modules(ed) for ed in EDITIONS}
    by_base = {ed: {norm(base_name(r)): r for r in mods[ed]} for ed in EDITIONS}
    builtins = {ed: load_builtins(ed) for ed in EDITIONS}

    profile_reqs = {}
    for script in sorted(PROFILE_DIR.glob("*/*.sh")):
        text = script.read_text(encoding="utf-8", errors="ignore")
        reqs = extract_profile_modules(text)
        if reqs:
            profile_reqs[f"{script.parent.name}/{script.stem}"] = reqs

    subsystems = {}
    for ed in EDITIONS:
        for rel in mods[ed]:
            parts = rel.split("/")
            subs = parts[2] if len(parts) >= 4 and parts[0] == "kernel" and parts[1] == "drivers" else "nucleo"
            subsystems.setdefault(subs, set()).add(norm(base_name(rel)))

    lines = []
    lines.append("# Modulos del Kernel por Edicion — TapeOS (docs/MODULOS.md)")
    lines.append("")
    lines.append("> Generado automaticamente por `tools/gen_module_report.py` a partir de")
    lines.append("> `framework/flavors/{free,full}/MODULES.txt`, `modules.builtin` y de los 67 perfiles de")
    lines.append("> `framework/base/profiles/`. Ambas ediciones incluyen soporte automatico para GPUs integradas y dedicadas.")
    lines.append("")
    lines.append("## Resumen de ediciones")
    lines.append("")
    lines.append("| Edicion | Descripcion | Kernel | Modulos compilados (`.ko`) | Integrados (`=y`) |")
    lines.append("|---|---|---|---|---|")
    ed_desc = {
        "free": "TapeOS Free (sin servicios de Google)",
        "full": "TapeOS Completa (con servicios de Google)",
    }
    for ed in EDITIONS:
        meta = ROOT / "framework" / "flavors" / ed / "EDITION.json"
        krel = "?"
        if meta.is_file():
            try:
                krel = json.loads(meta.read_text(encoding="utf-8"))["kernel_release"]
            except Exception:
                pass
        lines.append(f"| `{ed}` | {ed_desc.get(ed, ed)} | `{krel}` | {len(mods[ed])} | {len(builtins[ed])} |")
    lines.append("")
    lines.append("## Modulos requeridos por cada perfil y su estado por edicion")
    lines.append("")
    lines.append("Leyenda: `SI` = modulo `.ko` presente; `SI (=y)` = integrado en `vmlinux`; `--` = no incluido en esa edicion.")
    lines.append("")
    for prof in sorted(profile_reqs):
        lines.append(f"### `{prof}`")
        lines.append("")
        lines.append("| Modulo | free | full |")
        lines.append("|---|---|---|")
        for mod in profile_reqs[prof]:
            row = [f"`{mod}`"]
            for ed in EDITIONS:
                if mod in by_base[ed]:
                    row.append("SI")
                elif mod in builtins[ed]:
                    row.append("SI (=y)")
                else:
                    row.append("--")
            lines.append("| " + " | ".join(row) + " |")
        lines.append("")

    lines.append("## Inventario por subsistema")
    lines.append("")
    lines.append("| Subsistema | Modulos incluidos |")
    lines.append("|---|---|")
    for subs in sorted(subsystems):
        names = sorted(subsystems[subs])
        cell = ", ".join(f"`{n}`" for n in names[:40])
        if len(names) > 40:
            cell += f", ... (+{len(names) - 40})"
        lines.append(f"| `{subs}` | {cell} |")
    lines.append("")

    return "\n".join(lines) + "\n", len(profile_reqs), sum(len(v) for v in subsystems.values())


def main() -> int:
    parser = argparse.ArgumentParser(description="Genera o valida docs/MODULOS.md.")
    parser.add_argument("output", nargs="?", default=None, help="archivo de salida (por defecto docs/MODULOS.md)")
    parser.add_argument("--check", action="store_true", help="valida sin escribir")
    args = parser.parse_args()

    out_path = pathlib.Path(args.output) if args.output else ROOT / "docs" / "MODULOS.md"
    text, n_profiles, n_unique = build_report()

    if args.check:
        if not out_path.is_file():
            print(f"FAIL falta {out_path}", file=sys.stderr)
            return 1
        current = out_path.read_text(encoding="utf-8")
        if current != text:
            print(f"FAIL {out_path} desactualizado: ejecuta tools/gen_module_report.py", file=sys.stderr)
            return 1
        print(f"OK   {out_path} sincronizado ({n_profiles} perfiles, {n_unique} modulos unicos)")
        return 0

    out_path.write_text(text, encoding="utf-8")
    print(f"Generado {out_path} ({n_profiles} perfiles con modulos, {n_unique} modulos unicos)")
    return 0


if __name__ == "__main__":
    sys.exit(main())