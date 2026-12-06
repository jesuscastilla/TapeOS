#!/usr/bin/env python3
"""Empaqueta o valida el firmware desacoplado de TapeOS por edicion.

Genera dist/firmware-{free,full}.zip desde framework/base/runtime/firmware segun
los conjuntos declarados en framework/base/firmware-manifest.json, junto con
dist/firmware-manifest.json (tamanos y SHA-256). Los volumenes se montan en
/postinstall/tapeos/firmware, de modo que actualizar blobs no recompila nada.

Uso:
  python tools/pack_firmware.py [--check] [--edition free|full]
"""
import argparse
import hashlib
import json
import pathlib
import sys
import zipfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
MANIFEST = ROOT / "framework" / "base" / "firmware-manifest.json"
SOURCE = ROOT / "framework" / "base" / "runtime" / "firmware"
EDITIONS = ("free", "full")


def load_manifest():
    return json.loads(MANIFEST.read_text(encoding="utf-8"))


def file_set(sets, edition):
    patterns = sets.get(edition, [])
    files = []
    if not SOURCE.is_dir():
        return files
    for path in sorted(p for p in SOURCE.rglob("*") if p.is_file()):
        rel = path.relative_to(SOURCE).as_posix()
        if "*" in patterns or rel in patterns or any(
            pat.endswith("/") and rel.startswith(pat) for pat in patterns
        ):
            files.append((rel, path))
    return files


def sha256(path):
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def build_zip(edition, out_dir, files):
    zip_path = out_dir / f"firmware-{edition}.zip"
    if zip_path.exists():
        zip_path.unlink()
    with zipfile.ZipFile(zip_path, "w", compression=zipfile.ZIP_STORED) as zf:
        for rel, path in files:
            zf.write(path, arcname=rel)
    return zip_path


def main() -> int:
    parser = argparse.ArgumentParser(description="Empaqueta o valida el firmware desacoplado de TapeOS.")
    parser.add_argument("--check", action="store_true", help="valida sin escribir")
    parser.add_argument("--edition", choices=("free", "full"), default=None)
    args = parser.parse_args()

    if not MANIFEST.is_file():
        print(f"FAIL falta {MANIFEST}", file=sys.stderr)
        return 1
    manifest = load_manifest()
    sets = manifest.get("sets", {})
    out_dir = ROOT / "dist"

    editions = (args.edition,) if args.edition else EDITIONS
    packages = []
    failures = 0

    for edition in editions:
        files = file_set(sets, edition)
        if not files:
            print(f"FAIL [{edition}] sin archivos de firmware en {SOURCE}", file=sys.stderr)
            failures += 1
            continue

        if args.check:
            zip_path = out_dir / f"firmware-{edition}.zip"
            if not zip_path.is_file():
                print(f"FAIL [{edition}] falta {zip_path}", file=sys.stderr)
                failures += 1
                continue
            with zipfile.ZipFile(zip_path) as zf:
                names = set(zf.namelist())
            expected_names = {rel for rel, _ in files}
            if names != expected_names:
                print(f"FAIL [{edition}] el zip no refleja el arbol de firmware ({len(names)} vs {len(expected_names)})", file=sys.stderr)
                failures += 1
            else:
                print(f"OK   [{edition}] {zip_path.name} refleja el arbol ({len(names)} archivos)")
        else:
            zip_path = build_zip(edition, out_dir, files)
            packages.append({
                "name": zip_path.name,
                "bytes": zip_path.stat().st_size,
                "sha256": sha256(zip_path),
            })
            print(f"OK   [{edition}] {zip_path} ({len(files)} archivos, {zip_path.stat().st_size} bytes)")

    if not args.check and packages:
        out_manifest = out_dir / "firmware-manifest.json"
        payload = {
            "generated": __import__("datetime").datetime.now().strftime("%Y-%m-%dT%H:%M:%SZ"),
            "schema_version": manifest.get("schema_version"),
            "packages": packages,
        }
        out_manifest.write_text(json.dumps(payload, indent=2) + "\n", encoding="utf-8")
        print(f"OK   manifiesto en {out_manifest}")

    if args.check and (out_dir / "firmware-manifest.json").is_file():
        data = json.loads((out_dir / "firmware-manifest.json").read_text(encoding="utf-8"))
        for package in data.get("packages", []):
            zip_path = out_dir / package["name"]
            if not zip_path.is_file():
                print(f"FAIL {package['name']} listado pero ausente", file=sys.stderr)
                failures += 1
            elif zip_path.stat().st_size != package.get("bytes") or sha256(zip_path) != package.get("sha256"):
                print(f"FAIL {package['name']} no coincide con firmware-manifest.json", file=sys.stderr)
                failures += 1
        if failures == 0:
            print("OK   dist/firmware-manifest.json verificado")

    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())