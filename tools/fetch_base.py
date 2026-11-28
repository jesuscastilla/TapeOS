#!/usr/bin/env python3
"""TapeOS Base & Multi-Recovery Manager.

Supports:
  - Querying all official recoveries (moonstone [R6 default for desktop/dGPU], ruby Lenovo,
    lapis ASUS, mica Dell, quartz HP) from framework/bases/catalog.json and live
    Google feed (production_recovery.json).
  - Querying modern AOSP FOSS bases for TapeOS Free (Bliss OS 16 FOSS Android 13,
    Bliss OS Zenith FOSS Android 13/14, and legacy Android-x86 fallback for pre-SSE4.2 CPUs).
  - Downloading and extracting partition payloads into base_sources/<target>/.

Usage:
  python tools/fetch_base.py --list [--live]
  python tools/fetch_base.py --recommend [--edition free|igpu|dgpu] [--vendor Lenovo] [--sse42 1]
  python tools/fetch_base.py --download ruby
  python tools/fetch_base.py --download blissos-16-foss
"""
import argparse
import hashlib
import json
import pathlib
import subprocess
import sys
import urllib.request

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent
CATALOG_PATH = ROOT / "framework/bases/catalog.json"
PARTS = ["system_a", "vendor_a", "product_a", "system_ext_a", "system_dlkm_a", "vendor_dlkm_a"]


def load_catalog(live: bool = False) -> dict:
    cat = json.loads(CATALOG_PATH.read_text(encoding="utf-8"))
    if live:
        try:
            req = urllib.request.Request(cat["standard_recoveries_feed"], headers={"User-Agent": "Mozilla/5.0"})
            feed = json.loads(urllib.request.urlopen(req, timeout=15).read().decode("utf-8"))
            by_code = {r["codename"]: r for r in cat["standard_recoveries"]}
            for item in feed:
                code = item.get("device", "")
                if code in by_code:
                    by_code[code]["url"] = item["url"]
                    by_code[code]["md5"] = item.get("md5", by_code[code]["md5"])
                    by_code[code]["build_identifier"] = item.get("buildidentifier", by_code[code]["build_identifier"])
                    by_code[code]["build_id"] = item["buildidentifier"].split("_")[0]
        except Exception as exc:
            print(f"[warn] live feed unavailable ({exc}); using local catalog.json", file=sys.stderr)
    return cat


def recommend_base(cat: dict, edition: str, vendor: str, sse42: bool) -> dict:
    if edition == "free":
        target_id = "blissos-16-foss" if sse42 else "android-x86-legacy-foss"
        for b in cat["free_bases"]:
            if b["id"] == target_id:
                return {"kind": "free", "selected": b}
        return {"kind": "free", "selected": cat["free_bases"][0]}

    # Standard / dGPU: 'moonstone' (R6) is the default for dGPU / desktop / generic PCs
    vlow = (vendor or "").lower()
    if edition != "dgpu" and vlow:
        for r in cat["standard_recoveries"]:
            for tag in r.get("default_for", []):
                if tag.lower() not in ("dgpu", "desktop", "generic") and tag.lower() in vlow:
                    return {"kind": "recovery", "selected": r}
    for r in cat["standard_recoveries"]:
        if r["codename"] == "moonstone":
            return {"kind": "recovery", "selected": r}
    return {"kind": "recovery", "selected": cat["standard_recoveries"][0]}


def download_file(url: str, dest: pathlib.Path, expected_md5: str = "") -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    print(f"Downloading {url} -> {dest} ...")
    subprocess.run(["curl", "-fL", "--retry", "5", "-C", "-", "-o", str(dest), url], check=True)
    if expected_md5:
        h = hashlib.md5()
        with dest.open("rb") as f:
            for chunk in iter(lambda: f.read(1 << 20), b""):
                h.update(chunk)
        got = h.hexdigest()
        if got.lower() != expected_md5.lower():
            raise SystemExit(f"MD5 mismatch on {dest}: got {got}, expected {expected_md5}")
        print(f"MD5 verified: {got}")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--list", action="store_true", help="List available Free AOSP bases and official recoveries")
    ap.add_argument("--live", action="store_true", help="Refresh recovery URLs from dl.google.com")
    ap.add_argument("--recommend", action="store_true", help="Print recommended base/recovery JSON")
    ap.add_argument("--edition", default="dgpu", choices=["free", "igpu", "dgpu"])
    ap.add_argument("--vendor", default="")
    ap.add_argument("--sse42", type=int, default=1)
    ap.add_argument("--download", metavar="ID_OR_CODENAME", help="Download and extract a recovery codename (e.g. ruby) or Free base id")
    args = ap.parse_args()

    cat = load_catalog(live=args.live)
    if args.list:
        print("=== TapeOS Free (AOSP sin Google) ===")
        for b in cat["free_bases"]:
            mark = " [DEFAULT]" if b.get("default") else ""
            print(f"  {b['id']:24s} | {b['name']}{mark} | {b['rootfs_format']}")
        print("\n=== TapeOS Integrada / Dedicada — Official Recoveries ===")
        for r in cat["standard_recoveries"]:
            mark = " [DEFAULT dGPU/Desktop]" if "dgpu" in r.get("default_for", []) else ""
            print(f"  {r['codename']:10s} | {r['manufacturer']:7s} | {r['model']:22s} | {r['build_identifier']}{mark}")
        return

    if args.recommend:
        print(json.dumps(recommend_base(cat, args.edition, args.vendor, bool(args.sse42)), indent=2))
        return

    if args.download:
        target = args.download.strip().lower()
        for r in cat["standard_recoveries"]:
            if r["codename"] == target:
                out_dir = ROOT / "base_sources" / target
                zip_path = out_dir / "recovery.zip"
                parts_dir = out_dir / "parts"
                if all((parts_dir / f"{p}.img").is_file() for p in PARTS):
                    print(f"Recovery '{target}' already extracted at {parts_dir}")
                    return
                download_file(r["url"], zip_path, r.get("md5", ""))
                subprocess.run([sys.executable, str(HERE / "fetch_google_parts.py"), str(zip_path), str(parts_dir), *PARTS], check=True)
                (out_dir / "BUILD").write_text(
                    f"BOARD={r['codename']}\nBUILD_ID={r['build_id']}\nIDENTIFIER={r['build_identifier']}\nURL={r['url']}\n",
                    encoding="utf-8",
                )
                zip_path.unlink(missing_ok=True)
                print(f"Extracted '{target}' ({r['model']}) partitions to {parts_dir}")
                return

        for b in cat["free_bases"]:
            if b["id"] == target:
                url = b.get("download_url")
                if not url:
                    raise SystemExit(f"Base '{target}' uses manual/browse URL: {b.get('browse_url')}")
                out_dir = ROOT / "base_sources/free"
                out_dir.mkdir(parents=True, exist_ok=True)
                iso_path = out_dir / b["filename"]
                download_file(url, iso_path)
                print(f"Downloaded Free AOSP ISO to {iso_path}")

                # Verification portable (SHA-256 puro de la libreria estandar, funciona
                # en cualquier CPU/SO). Se guarda un sidecar .sha256 y, si el catalogo
                # publica un hash esperado, se compara de forma estricta.
                sha = hashlib.sha256()
                with iso_path.open("rb") as f:
                    for chunk in iter(lambda: f.read(1 << 20), b""):
                        sha.update(chunk)
                hexdigest = sha.hexdigest()
                (out_dir / (b["filename"] + ".sha256")).write_text(
                    f"{hexdigest}  {b['filename']}\n", encoding="utf-8")
                expected = b.get("sha256", "").lower()
                if expected:
                    if hexdigest != expected:
                        iso_path.unlink(missing_ok=True)
                        raise SystemExit(
                            f"SHA-256 mismatch on {b['filename']}: got {hexdigest}, expected {expected}")
                    print(f"SHA-256 verified against catalog: {hexdigest}")
                else:
                    print(f"SHA-256 recorded (no expected hash in catalog): {hexdigest}")

                # Extraer el rootfs que espera el generador de imagenes Free
                # (system.efs EROFS, system.sfs SquashFS o system.img) y los
                # payloads de arranque opcionales.
                for want in ("system.efs", "system.sfs", "system.img"):
                    if (out_dir / want).is_file():
                        break
                    found = subprocess.run(
                        [sys.executable, str(HERE / "iso_extract.py"), "--search",
                         str(iso_path), want, str(out_dir)],
                        check=False)
                    if found.returncode == 0:
                        break
                else:
                    raise SystemExit(
                        f"No se encontro system.efs/.sfs/.img dentro de {b['filename']}; "
                        f"revisa la estructura del ISO o pasalo a tools/iso_extract.py a mano.")
                for extra in ("ramdisk.img", "initrd.img", "kernel"):
                    subprocess.run(
                        [sys.executable, str(HERE / "iso_extract.py"), "--search",
                         str(iso_path), extra, str(out_dir)],
                        check=False)
                print(f"Extraido el rootfs de TapeOS Free en {out_dir}")
                return

        raise SystemExit(f"Unknown base or recovery '{target}'. Run with --list to see valid IDs.")


if __name__ == "__main__":
    main()
