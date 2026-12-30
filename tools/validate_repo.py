#!/usr/bin/env python3
"""Validador unico del repositorio TapeOS.

Comprueba: version unica (version.json / CHANGELOG / GUI), catalogos de perfiles y
bases, integridad de EDITION.json contra los binarios (si estan presentes),
docs/MODULOS.md sincronizado, manifiesto de dist/, formatos de archivo (.sh LF sin
BOM; .ps1/.psm1 BOM UTF-8 y CRLF simple) y ausencia de .vscode/settings.json en Git.

Uso:  python tools/validate_repo.py
"""
import hashlib
import json
import pathlib
import re
import shutil
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SEMVER_RE = re.compile(r"^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)(?:-[0-9A-Za-z.-]+)?$")
SHA_RE = re.compile(r"^[0-9a-f]{64}$")

ok_count = 0
warn_count = 0
fail_count = 0


def good(msg):
    global ok_count
    ok_count += 1
    print("OK   " + msg)


def warn(msg):
    global warn_count
    warn_count += 1
    print("WARN " + msg)


def bad(msg):
    global fail_count
    fail_count += 1
    print("FAIL " + msg)


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8"))


def check_version():
    version_file = ROOT / "version.json"
    if not version_file.is_file():
        bad("falta version.json en la raiz del repositorio")
        return
    try:
        version = str(read_json(version_file)["version"])
    except Exception:
        bad("version.json invalido")
        return
    if not SEMVER_RE.match(version):
        bad(f"version '{version}' no es semver")
        return
    good(f"version.json: {version}")

    changelog = ROOT / "CHANGELOG.md"
    if not changelog.is_file():
        bad("falta CHANGELOG.md")
        return
    changelog_ver = None
    for line in changelog.read_text(encoding="utf-8", errors="ignore").splitlines():
        match = re.match(r"^##\s+\[v?([^\]]+)\]", line)
        if match:
            changelog_ver = match.group(1).strip()
            break
    if changelog_ver == version:
        good(f"CHANGELOG primera entrada coincide: {version}")
    else:
        bad(f"CHANGELOG primera entrada ({changelog_ver}) no coincide con version.json ({version})")

    gui = ROOT / "installer" / "windows" / "TapeOS-Installer.ps1"
    if gui.is_file():
        text = gui.read_text(encoding="utf-8-sig", errors="ignore")
        match = re.search(r"\$Script:Version\s*=\s*\"([^\"]+)\"", text)
        if match and match.group(1) == version:
            good(f"GUI usa la version del version.json: {version}")
        elif match:
            bad(f"GUI hardcodea {match.group(1)}; version.json dice {version}")
        else:
            warn("no se encontro $Script:Version en TapeOS-Installer.ps1")


def check_profiles_catalog():
    cat_path = ROOT / "framework" / "base" / "profiles" / "catalog.json"
    if not cat_path.is_file():
        bad("falta framework/base/profiles/catalog.json")
        return
    data = read_json(cat_path)
    edition_ids = [e.get("id") for e in data.get("editions", [])]
    if edition_ids == ["free", "full"]:
        good("catalog de perfiles: ediciones free/full")
    else:
        bad(f"catalog de perfiles: ediciones inesperadas {edition_ids}")

    profile_dir = ROOT / "framework" / "base" / "profiles"
    cat_scripts = set()
    problems = 0
    for profile in data.get("profiles", []):
        script = profile_dir / profile.get("script", "")
        if not script.is_file():
            problems += 1
            bad(f"perfil {profile.get('id')} referencia script inexistente: {script}")
            continue
        if script.stem != profile.get("id"):
            problems += 1
            bad(f"perfil {profile.get('id')} no coincide con el stem {script.stem}")
        cat_scripts.add(script.resolve())
    disk_scripts = {p.resolve() for p in profile_dir.glob("*/*.sh")}
    missing_in_cat = disk_scripts - cat_scripts
    if missing_in_cat:
        problems += 1
        bad(f"scripts en disco sin entrada en catalog.json: {sorted(missing_in_cat)}")
    if problems == 0:
        good(f"catalog de perfiles: {len(cat_scripts)} scripts 1:1 con el disco")


def check_bases_catalog():
    cat_path = ROOT / "framework" / "assemble" / "bases" / "catalog.json"
    if not cat_path.is_file():
        bad("falta framework/assemble/bases/catalog.json")
        return
    data = read_json(cat_path)
    provider_ids = [p.get("id") for p in data.get("providers", [])]
    if len(provider_ids) != len(set(provider_ids)):
        bad("catalog de bases: ids de proveedor duplicados")
    else:
        good(f"catalog de bases: {len(provider_ids)} proveedores unicos")
    for provider in data.get("providers", []):
        editions = set(provider.get("recommended_editions", []))
        if editions - {"free", "full"}:
            bad(f"proveedor {provider.get('id')} referencia ediciones desconocidas: {editions - {'free', 'full'}}")
    base_ids = [b.get("id") for b in data.get("free_bases", [])]
    if len(base_ids) != len(set(base_ids)):
        bad("catalog de bases: ids de free_bases duplicados")
    recoveries = [r.get("codename") for r in data.get("standard_recoveries", [])]
    if len(recoveries) != len(set(recoveries)):
        bad("catalog de bases: codenames de recoveries duplicados")
    else:
        good(f"catalog de bases: {len(recoveries)} recoveries unicos")


def check_editions():
    for edition in ("free", "full"):
        meta_path = ROOT / "framework" / "flavors" / edition / "EDITION.json"
        if not meta_path.is_file():
            bad(f"[{edition}] falta EDITION.json")
            continue
        try:
            meta = read_json(meta_path)
        except Exception as exc:
            bad(f"[{edition}] EDITION.json invalido: {exc}")
            continue
        required = ("edition", "kernel_release", "module_build_id", "bootx64_efi_sha256",
                    "stage0_cpio_sha256", "module_count", "firmware_modes", "requires_avx2")
        missing = [field for field in required if field not in meta]
        if missing:
            bad(f"[{edition}] EDITION.json sin campos: {missing}")
            continue
        if meta["edition"] != edition:
            bad(f"[{edition}] EDITION.json edition={meta['edition']}")
        if not SHA_RE.match(str(meta["bootx64_efi_sha256"])) or not SHA_RE.match(str(meta["stage0_cpio_sha256"])):
            bad(f"[{edition}] hashes SHA-256 invalidos")
        if int(meta["module_count"]) <= 0:
            bad(f"[{edition}] module_count <= 0")
        if not str(meta["kernel_release"]).startswith("6.18.21-"):
            bad(f"[{edition}] kernel_release inesperado: {meta['kernel_release']}")
        expected = f"6.18.21-tapeos-{edition}"
        if meta["kernel_release"] == expected:
            good(f"[{edition}] EDITION.json coherente ({meta['kernel_release']}, {meta['module_count']} modulos)")
        else:
            warn(f"[{edition}] kernel_release {meta['kernel_release']} != {expected} (binario heredado; recompilar en Fase 1)")

        kernel = ROOT / "framework" / "flavors" / edition / "BOOTX64.EFI"
        stage0 = ROOT / "framework" / "flavors" / edition / "stage0.cpio"
        if kernel.is_file() and stage0.is_file():
            sys.path.insert(0, str(ROOT / "tools"))
            import refresh_edition_meta as rem
            try:
                problems = rem.diff_meta(rem.build_meta(edition), meta)
            except Exception as exc:
                problems = [str(exc)]
            if problems:
                bad(f"[{edition}] EDITION.json no coincide con los binarios: {problems}")
            else:
                good(f"[{edition}] EDITION.json coincide con los binarios")
        else:
            warn(f"[{edition}] binarios ausentes; omitida comprobacion de integridad")


def check_boot_templates():
    result = subprocess.run(
        [sys.executable, str(ROOT / "framework" / "assemble" / "render_boot_config.py"), "--check"],
        capture_output=True, text=True)
    if result.returncode == 0:
        good("plantillas grub.cfg/tapeos.cfg coinciden con framework/assemble/render_boot_config.py")
    else:
        bad("plantillas desincronizadas: " + result.stdout.strip() + result.stderr.strip())


def check_kernel_fragments():
    frag_dir = ROOT / "framework" / "kernel" / "configs"
    missing = [ed for ed in ("free", "full") if not (frag_dir / f"{ed}.fragment").is_file()]
    if missing:
        bad(f"faltan fragmentos Kbuild: {missing}")
        return
    if not any((ROOT / "framework" / "flavors" / ed / "kernel.config").is_file() for ed in ("free", "full")):
        warn("kernel.config ausente; omitida validacion de fragmentos Kbuild")
        return
    result = subprocess.run(
        [sys.executable, str(ROOT / "tools" / "split_kernel_configs.py"), "--check"],
        capture_output=True, text=True)
    if result.returncode == 0:
        good("fragmentos Kbuild reproducen kernel.config")
    else:
        bad("fragmentos Kbuild desactualizados: " + result.stdout.strip() + result.stderr.strip())


def check_firmware_manifest():
    manifest = ROOT / "dist" / "firmware-manifest.json"
    if not manifest.is_file():
        warn("dist/firmware-manifest.json ausente; omitida validacion del firmware desacoplado")
        return
    result = subprocess.run(
        [sys.executable, str(ROOT / "tools" / "pack_firmware.py"), "--check"],
        capture_output=True, text=True)
    if result.returncode == 0:
        good("firmware desacoplado verificado (pack_firmware.py --check)")
    else:
        bad("firmware desacoplado desincronizado: " + result.stdout.strip() + result.stderr.strip())


def check_module_doc():
    both = all((ROOT / "framework" / "flavors" / ed / "modules" / "lib" / "modules").is_dir()
               for ed in ("free", "full"))
    if not both:
        warn("arbol de modulos ausente; omitida validacion de docs/MODULOS.md")
        return
    result = subprocess.run([sys.executable, str(ROOT / "tools" / "gen_module_report.py"), "--check"],
                            capture_output=True, text=True)
    if result.returncode == 0:
        good("docs/MODULOS.md sincronizado con MODULES.txt y perfiles")
    else:
        bad("docs/MODULOS.md desactualizado: " + result.stdout.strip() + result.stderr.strip())


def check_dist_manifest():
    manifest = ROOT / "dist" / "framework-manifest.json"
    if not manifest.is_file():
        warn("dist/framework-manifest.json ausente; omitida validacion")
        return
    data = read_json(manifest)
    problems = 0
    for package in data.get("packages", []):
        name = package.get("name")
        zip_path = ROOT / "dist" / name
        if not zip_path.is_file():
            problems += 1
            bad(f"dist/{name} listado en el manifiesto pero ausente")
            continue
        size = zip_path.stat().st_size
        digest = hashlib.sha256(zip_path.read_bytes()).hexdigest()
        if size != package.get("bytes") or digest != package.get("sha256"):
            problems += 1
            bad(f"dist/{name} no coincide con el manifiesto")
    if problems == 0:
        good(f"dist/framework-manifest.json: {len(data.get('packages', []))} paquetes verificados")


def check_git_ignore():
    git = shutil.which("git")
    if not git:
        warn("git no disponible; omitidas comprobaciones de versionado")
        return
    tracked_files = []
    for tracked in (".vscode/settings.json", "CONTEXT.md", "REGLAS.md"):
        result = subprocess.run([git, "-C", str(ROOT), "ls-files", "--error-unmatch", tracked],
                                capture_output=True, text=True)
        if result.returncode == 0:
            tracked_files.append(tracked)
        elif result.returncode != 1:
            bad(f"no se pudo comprobar el estado Git de {tracked}: {result.stderr.strip()}")
            return
    if tracked_files:
        for tracked in tracked_files:
            bad(f"{tracked} esta versionado en Git y no deberia")
    else:
        good("archivos privados/IDE no versionados")


def check_file_formats():
    bad_sh = []
    bad_ps = []
    sh_files = list((ROOT / "framework").rglob("*.sh")) + list((ROOT / "tools").rglob("*.sh")) + \
        list((ROOT / "installer" / "linux").rglob("*.sh")) + list((ROOT / "installer" / "macos").rglob("*.sh"))
    for f in sh_files:
        try:
            data = f.read_bytes()
        except OSError:
            continue
        if data.startswith(b"\xef\xbb\xbf") or b"\r" in data:
            bad_sh.append(str(f.relative_to(ROOT)))
    ps_files = list((ROOT / "installer" / "windows").rglob("*.ps1")) + \
        list((ROOT / "installer" / "windows").rglob("*.psm1")) + list((ROOT / "tools").rglob("*.ps1"))
    for f in ps_files:
        try:
            data = f.read_bytes()
        except OSError:
            continue
        if not data.startswith(b"\xef\xbb\xbf") or b"\r\r\n" in data:
            bad_ps.append(str(f.relative_to(ROOT)))
    if bad_sh:
        bad(f"scripts .sh con BOM o CRLF: {sorted(set(bad_sh))}")
    else:
        good(f"{len(sh_files)} scripts .sh en LF sin BOM")
    if bad_ps:
        bad(f"archivos .ps1/.psm1 sin BOM UTF-8 o con CRLF doble: {sorted(set(bad_ps))}")
    else:
        good(f"{len(ps_files)} archivos .ps1/.psm1 con BOM UTF-8 y CRLF simple")


def main() -> int:
    print("[TapeOS] validate_repo.py")
    check_version()
    check_profiles_catalog()
    check_bases_catalog()
    check_editions()
    check_boot_templates()
    check_kernel_fragments()
    check_module_doc()
    check_dist_manifest()
    check_firmware_manifest()
    check_git_ignore()
    check_file_formats()
    print(f"\nResumen: {ok_count} OK, {warn_count} WARN, {fail_count} FAIL")
    return 1 if fail_count else 0


if __name__ == "__main__":
    sys.exit(main())