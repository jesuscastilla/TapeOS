#!/usr/bin/env python3
"""Generate docs/MODULOS.md: inventario de modulos por subsistema de las 3
ediciones del Framework (free/igpu/dgpu) y los modulos que requiere cada perfil
de hardware, con los faltantes por edicion para poder integrarlos en los kernels.

Uso:  python tools/gen_module_report.py [SALIDA.md]   (por defecto docs/MODULOS.md)
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
EDITIONS = ["free", "igpu", "dgpu"]
PROFILE_DIR = ROOT / "framework" / "profiles"
OUT = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "docs" / "MODULOS.md"


def load_modules(ed):
    f = ROOT / "framework" / "editions" / ed / "MODULES.txt"
    if not f.is_file():
        return set()
    return {line.strip() for line in f.read_text(errors="ignore").splitlines() if line.strip()}


def norm(name):
    return name.replace("-", "_")


def base_name(rel):
    return rel.split("/")[-1].removesuffix(".ko")


MODS = {ed: load_modules(ed) for ed in EDITIONS}
BY_BASE = {ed: {base_name(r): r for r in MODS[ed]} for ed in EDITIONS}

# Modulos requeridos por cada perfil (prof_load / modprobe en cada script)
profile_reqs = {}
for script in sorted(PROFILE_DIR.glob("*/*.sh")):
    text = script.read_text(errors="ignore")
    mods = set()
    for m in re.findall(r"prof_load\s+(.*)", text):
        for tok in m.split():
            tok = tok.strip("\"'")
            if tok and not tok.startswith("$") and not tok.endswith("@"):
                mods.add(norm(tok))
    for m in re.findall(r"modprobe\s+(?:-[A-Za-z]+\s+)*(\S+)", text):
        tok = m.strip("\"'")
        if tok and not tok.startswith("$") and tok not in ("-q",):
            mods.add(norm(tok))
    if mods:
        profile_reqs[f"{script.parent.name}/{script.stem}"] = sorted(mods)

# Modulos por subsistema (kernel/drivers/<subsistema>)
subsystems = {}
for ed in EDITIONS:
    for rel in MODS[ed]:
        parts = rel.split("/")
        subs = parts[2] if len(parts) >= 4 and parts[0] == "kernel" and parts[1] == "drivers" else "nucleo"
        subsystems.setdefault(subs, set()).add(base_name(rel))

lines = []
lines.append("# Modulos del Kernel por Edicion — TapeOS (docs/MODULOS.md)")
lines.append("")
lines.append("> Generado automaticamente por `tools/gen_module_report.py` a partir de")
lines.append("> `framework/editions/{free,igpu,dgpu}/MODULES.txt` y de los 67 perfiles de")
lines.append("> `framework/profiles/`. Sirve para saber que modulos faltan en cada edicion e")
lines.append("> irlos integrando en los kernels (`framework/kernel/configure_editions.py`).")
lines.append("")
lines.append("## Resumen de ediciones")
lines.append("")
lines.append("| Edicion | Kernel | Modulos compilados |")
lines.append("|---|---|---|")
for ed in EDITIONS:
    meta = ROOT / "framework" / "editions" / ed / "EDITION.json"
    krel = "?"
    if meta.is_file():
        import json
        try:
            krel = json.loads(meta.read_text())["kernel_release"]
        except Exception:
            pass
    lines.append(f"| `{ed}` | `{krel}` | {len(MODS[ed])} |")
lines.append("")
lines.append("## Modulos requeridos por cada perfil y su estado por edicion")
lines.append("")
lines.append("Leyenda: `SI` = el modulo existe en esa edicion; `--` = falta (pendiente de integrar).")
lines.append("")
for prof in sorted(profile_reqs):
    lines.append(f"### `{prof}`")
    lines.append("")
    lines.append("| Modulo | free | igpu | dgpu |")
    lines.append("|---|---|---|---|")
    for mod in profile_reqs[prof]:
        row = [f"`{mod}`"]
        for ed in EDITIONS:
            row.append("SI" if mod in BY_BASE[ed] else "--")
        lines.append("| " + " | ".join(row) + " |")
    lines.append("")

lines.append("## Inventario por subsistema")
lines.append("")
lines.append("| Subsistema | Modulos (compartidos entre las 3 ediciones) |")
lines.append("|---|---|")
for subs in sorted(subsystems):
    names = sorted(subsystems[subs])
    cell = ", ".join(f"`{n}`" for n in names[:40])
    if len(names) > 40:
        cell += f", ... (+{len(names) - 40})"
    lines.append(f"| `{subs}` | {cell} |")
lines.append("")

OUT.write_text("\n".join(lines) + "\n", encoding="utf-8")
print(f"Generado {OUT} ({len(profile_reqs)} perfiles con modulos, {sum(len(v) for v in subsystems.values())} modulos unicos)")
