#!/usr/bin/env python3
"""TapeOS Base & Multi-Server Downloader / Extractor.

Supports automatic live resolution, hash-verified download, and streaming extraction from
all 4 upstream server ecosystems:
  1. google     -> dl.google.com (GoogleBook OS: moonstone [R6 default], ruby, lapis, mica, quartz -> super parts)
  2. crostech   -> cros.tech/googlebook/ (indice en vivo de GoogleBook OS: moonstone, ruby, lapis, mica, quartz -> super parts)
  3. fydeos     -> fydeos.io / download.fydeos.io / openFyde GitHub (fydeos-iris, fydeos-apu, fydeos-slim, fydeos-hd, openfyde -> rootfs.img)
  4. androidx86 -> SourceForge / OSDN (androidx86-9.0-r2, androidx86-8.1-r6, blissos-16-foss -> system.efs/.sfs + ramdisk.img)

Usage:
  python tools/fetch_base.py --list [--live]
  python tools/fetch_base.py --recommend [--provider auto|google|crostech|fydeos|androidx86] [--edition free|igpu|dgpu] [--cpu Intel|AMD] [--vendor Lenovo] [--avx2 1] [--sse42 1]
  python tools/fetch_base.py --download moonstone [--provider google|crostech]
  python tools/fetch_base.py --download fydeos-iris
  python tools/fetch_base.py --download androidx86-9.0-r2
"""
import argparse
import hashlib
import json
import lzma
import pathlib
import re
import struct
import subprocess
import sys
import urllib.request
import zipfile

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent
CATALOG_PATH = ROOT / "framework/assemble/bases/catalog.json"
PARTS = ["system_a", "vendor_a", "product_a", "system_ext_a", "system_dlkm_a", "vendor_dlkm_a"]
CHUNK = 4 << 20


def http_get_text(url: str, timeout: int = 15) -> str:
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0 (X11; Linux x86_64) TapeOS/2.0"})
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return resp.read().decode("utf-8", errors="replace").lstrip("\ufeff")


def load_catalog(live: bool = False) -> dict:
    cat = json.loads(CATALOG_PATH.read_text(encoding="utf-8"))
    if live:
        try:
            feed = json.loads(http_get_text(cat["standard_recoveries_feed"], timeout=15))
            by_code = {r["codename"]: r for r in cat["standard_recoveries"]}
            for item in feed:
                code = item.get("device", "")
                if code in by_code:
                    by_code[code]["url"] = item["url"]
                    by_code[code]["md5"] = item.get("md5", by_code[code]["md5"])
                    by_code[code]["build_identifier"] = item.get("buildidentifier", by_code[code]["build_identifier"])
                    by_code[code]["build_id"] = item["buildidentifier"].split("_")[0]
        except Exception as exc:
            print(f"[warn] Google live feed unavailable ({exc}); using local catalog.json", file=sys.stderr)
    return cat


def discover_crostech_googlebooks(cat: dict) -> list:
    known_by_code = {r["codename"]: dict(r) for r in cat["standard_recoveries"]}
    result = []
    seen = set()
    try:
        items = json.loads(http_get_text("https://cros.tech/search.json", timeout=12))
        for item in items:
            if item.get("platform") == "googlebook" and item.get("key"):
                code = item["key"].lower()
                seen.add(code)
                entry = dict(known_by_code.get(code, {
                    "codename": code,
                    "manufacturer": "",
                    "model": (item.get("brandNames") or [f"Googlebook {code}"])[0],
                    "build_id": "",
                    "build_identifier": "cros.tech",
                    "url": "",
                    "md5": "",
                }))
                entry["crostech_url"] = f"https://cros.tech/googlebook/{code}/"
                result.append(entry)
    except Exception:
        pass
    for r in cat["standard_recoveries"]:
        if r["codename"] not in seen:
            entry = dict(r)
            entry.setdefault("crostech_url", f"https://cros.tech/googlebook/{r['codename']}/")
            result.append(entry)
    return result


def resolve_crostech_googlebook(codename: str, cat: dict) -> dict:
    code = codename.lower()
    known = next((dict(r) for r in cat["standard_recoveries"] if r["codename"] == code), None)
    page_url = f"https://cros.tech/googlebook/{code}/"
    url = ""
    md5 = ""
    build_id = ""
    try:
        html = http_get_text(page_url, timeout=15)
        hits = re.findall(r'https://dl\.google\.com/device/recovery/[^\s"\'<>]+/recovery\.zip', html)
        if hits:
            url = hits[-1]
            m_bid = re.search(r"/(\d+)/recovery\.zip$", url)
            if m_bid:
                build_id = m_bid.group(1)
            m_md5 = re.findall(r"\b([0-9a-fA-F]{32})\b", html)
            if m_md5:
                md5 = m_md5[-1].lower()
    except Exception:
        pass

    if url:
        base = known or {
            "codename": code,
            "manufacturer": "",
            "model": f"Googlebook ({code})",
            "build_identifier": build_id,
        }
        base["url"] = url
        base["build_id"] = build_id or base.get("build_id", "")
        if md5:
            base["md5"] = md5
        base["provider"] = "crostech"
        return base

    if known:
        known["provider"] = "crostech"
        return known
    raise SystemExit(f"Could not resolve GoogleBook OS board '{code}' on cros.tech ({page_url})")


def resolve_fydeos_entry(entry: dict) -> dict:
    out = dict(entry)
    if entry["id"] == "openfyde" and entry.get("api_url"):
        try:
            rel = json.loads(http_get_text(entry["api_url"], timeout=15))
            for asset in rel.get("assets", []):
                if re.search(r"\.(bin\.xz|img\.xz|bin\.zip)$", asset.get("name", "")):
                    out["download_url"] = asset["browser_download_url"]
                    out["filename"] = asset["name"]
                    dig = asset.get("digest") or ""
                    if dig.startswith("sha256:"):
                        out["sha256"] = dig.split(":", 1)[1].lower()
                    break
        except Exception:
            pass
    elif entry.get("page_url"):
        try:
            html = http_get_text(entry["page_url"], timeout=15)
            um = re.search(r'https://download\.fydeos\.io/[^\s"\'<>]+\.(?:bin\.zip|img\.xz|bin\.xz)', html)
            sm = re.search(r"\b([0-9a-fA-F]{64})\b", html)
            if um:
                out["download_url"] = um.group(0)
                out["filename"] = um.group(0).rsplit("/", 1)[-1]
                out["sha256"] = sm.group(1).lower() if sm else ""
        except Exception:
            pass
    return out


def resolve_androidx86_entry(entry: dict) -> dict:
    out = dict(entry)
    if entry["id"] in ("androidx86-9.0-r2", "android-x86-legacy-foss"):
        try:
            sf = json.loads(http_get_text("https://sourceforge.net/projects/android-x86/best_release.json", timeout=12))
            rel = sf.get("release") or {}
            if rel.get("url") and re.search(r"x86_64.*\.iso$", rel.get("filename", "")):
                out["download_url"] = rel["url"]
                out["filename"] = rel["filename"].rsplit("/", 1)[-1]
                out["md5"] = rel.get("md5sum", out.get("md5", ""))
        except Exception:
            pass
    return out


def recommend_base(cat: dict, provider: str, edition: str, cpu: str, vendor: str, avx2: bool, sse42: bool) -> dict:
    prov = provider
    if prov == "auto":
        prov = "androidx86" if edition == "free" else "google"

    if prov == "androidx86":
        target_id = "blissos-16-foss" if sse42 else "androidx86-9.0-r2"
        for b in cat["free_bases"]:
            if b["id"] == target_id:
                return {"provider": "androidx86", "selected": b}
        return {"provider": "androidx86", "selected": cat["free_bases"][0]}

    if prov == "fydeos":
        if edition == "free":
            tid = "openfyde"
        elif (cpu or "").upper() == "AMD":
            tid = "fydeos-apu"
        elif not avx2:
            tid = "fydeos-hd"
        else:
            tid = "fydeos-iris"
        for f in cat.get("fydeos_bases", []):
            if f["id"] == tid:
                return {"provider": "fydeos", "selected": f}

    # Google Oficial (dl.google.com) y cros.tech (cros.tech/googlebook/) sirven los recoveries de GoogleBook OS
    rec_prov = "crostech" if prov == "crostech" else "google"
    candidates = discover_crostech_googlebooks(cat) if rec_prov == "crostech" else cat["standard_recoveries"]
    vlow = (vendor or "").lower()
    if vlow:
        for r in candidates:
            for tag in r.get("default_for", []):
                if tag.lower() not in ("full", "dgpu", "desktop", "generic") and tag.lower() in vlow:
                    return {"provider": rec_prov, "selected": r}
    for r in candidates:
        if r["codename"] == "moonstone":
            return {"provider": rec_prov, "selected": r}
    return {"provider": rec_prov, "selected": candidates[0]}


def verify_file(dest: pathlib.Path, expected_sha256: str = "", expected_sha1: str = "", expected_md5: str = "") -> bool:
    if not dest.is_file():
        return False
    if expected_sha256:
        h = hashlib.sha256()
        with dest.open("rb") as f:
            for chunk in iter(lambda: f.read(1 << 20), b""):
                h.update(chunk)
        return h.hexdigest().lower() == expected_sha256.lower()
    if expected_sha1:
        h = hashlib.sha1()
        with dest.open("rb") as f:
            for chunk in iter(lambda: f.read(1 << 20), b""):
                h.update(chunk)
        return h.hexdigest().lower() == expected_sha1.lower()
    if expected_md5:
        h = hashlib.md5()
        with dest.open("rb") as f:
            for chunk in iter(lambda: f.read(1 << 20), b""):
                h.update(chunk)
        return h.hexdigest().lower() == expected_md5.lower()
    return False


def download_file(url: str, dest: pathlib.Path, expected_md5: str = "", expected_sha1: str = "", expected_sha256: str = "") -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    if (expected_sha256 or expected_sha1 or expected_md5) and verify_file(dest, expected_sha256, expected_sha1, expected_md5):
        print(f"Already downloaded and verified: {dest}")
        return
    print(f"Downloading {url} -> {dest} ...")
    subprocess.run(["curl", "-fL", "--retry", "5", "-C", "-", "-o", str(dest), url], check=True)
    if expected_sha256 or expected_sha1 or expected_md5:
        if not verify_file(dest, expected_sha256, expected_sha1, expected_md5):
            dest.unlink(missing_ok=True)
            raise SystemExit(f"Integrity hash mismatch on {dest}")
        print(f"Hash verified OK: {dest.name}")


def extract_gpt_rootfs_stream(archive_path: pathlib.Path, out_rootfs: pathlib.Path) -> None:
    """Stream ROOT-A out of a .bin.zip, .img.xz, .bin.xz or raw GPT image without unpacking 16+ GB."""
    name_low = archive_path.name.lower()
    zf = None
    if name_low.endswith(".zip"):
        zf = zipfile.ZipFile(archive_path)
        big = max(zf.infolist(), key=lambda i: i.file_size)
        stream = zf.open(big)
    elif name_low.endswith(".xz"):
        stream = lzma.open(archive_path, "rb")
    else:
        stream = archive_path.open("rb")

    pos = 0

    def read_exact(n: int) -> bytes:
        nonlocal pos
        chunks = []
        rem = n
        while rem > 0:
            b = stream.read(rem)
            if not b:
                raise EOFError("Archive ended unexpectedly while reading GPT")
            chunks.append(b)
            pos += len(b)
            rem -= len(b)
        return b"".join(chunks)

    def skip_to(target_off: int) -> None:
        nonlocal pos
        if target_off < pos:
            raise ValueError(f"Backward seek requested ({target_off} < {pos})")
        rem = target_off - pos
        while rem > 0:
            b = stream.read(min(rem, CHUNK))
            if not b:
                raise EOFError("Archive ended unexpectedly while seeking to ROOT-A")
            pos += len(b)
            rem -= len(b)

    try:
        skip_to(512)
        hdr = read_exact(512)
        if hdr[:8] != b"EFI PART":
            raise SystemExit(f"No GPT header found inside {archive_path}")
        entries_lba, count, esz = struct.unpack_from("<QII", hdr, 72)
        skip_to(entries_lba * 512)
        table = read_exact(count * esz)

        root_range = None
        part3_range = None
        for idx in range(count):
            ent = table[idx * esz : (idx + 1) * esz]
            if ent[:16] == b"\x00" * 16:
                continue
            first_lba, last_lba = struct.unpack_from("<QQ", ent, 32)
            pname = ent[56:128].decode("utf-16-le", errors="ignore").rstrip("\x00")
            if idx == 2:
                part3_range = (first_lba * 512, (last_lba - first_lba + 1) * 512)
            if pname in ("ROOT-A", "ROOT"):
                root_range = (first_lba * 512, (last_lba - first_lba + 1) * 512)
                break
        target_range = root_range or part3_range
        if not target_range:
            raise SystemExit(f"Could not locate ROOT-A partition in {archive_path}")

        start_byte, total_bytes = target_range
        skip_to(start_byte)
        head4k = read_exact(4096)
        copy_bytes = total_bytes
        ext_magic = struct.unpack_from("<H", head4k, 1024 + 56)[0]
        if ext_magic == 0xEF53:
            blocks_lo = struct.unpack_from("<I", head4k, 1024 + 4)[0]
            log_block = struct.unpack_from("<I", head4k, 1024 + 24)[0]
            incompat = struct.unpack_from("<I", head4k, 1024 + 96)[0]
            blocks = blocks_lo | ((struct.unpack_from("<I", head4k, 1024 + 336)[0] << 32) if (incompat & 0x80) else 0)
            if log_block <= 6 and blocks > 0:
                fs_bytes = blocks * (1024 << log_block)
                if (64 << 20) <= fs_bytes < total_bytes:
                    copy_bytes = ((fs_bytes + 4095) // 4096) * 4096
        print(f"Streaming ROOT-A ({copy_bytes / (1 << 20):.1f} MiB) -> {out_rootfs} ...")
        out_rootfs.parent.mkdir(parents=True, exist_ok=True)
        done = len(head4k)
        with out_rootfs.open("wb") as out:
            out.write(head4k)
            rem = copy_bytes - len(head4k)
            while rem > 0:
                b = stream.read(min(rem, CHUNK))
                if not b:
                    raise EOFError("Archive ended inside ROOT-A")
                out.write(b)
                rem -= len(b)
                done += len(b)
        print(f"Wrote {out_rootfs} ({done / (1 << 20):.1f} MiB)")
    finally:
        stream.close()
        if zf is not None:
            zf.close()


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--list", action="store_true", help="List available bases across Google, cros.tech, FydeOS and Android-x86")
    ap.add_argument("--live", action="store_true", help="Refresh live feeds from upstream servers")
    ap.add_argument("--recommend", action="store_true", help="Print recommended base/recovery JSON")
    ap.add_argument("--provider", default="auto", choices=["auto", "google", "crostech", "fydeos", "androidx86"])
    ap.add_argument("--edition", default="full", choices=["free", "full", "igpu", "dgpu"])
    ap.add_argument("--cpu", default="Intel")
    ap.add_argument("--vendor", default="")
    ap.add_argument("--avx2", type=int, default=1)
    ap.add_argument("--sse42", type=int, default=1)
    ap.add_argument("--download", metavar="ID_OR_CODENAME", help="Download and extract any base/recovery ID (moonstone, ruby, fydeos-iris, androidx86-9.0-r2, ...)")
    args = ap.parse_args()
    if args.edition in ("igpu", "dgpu"):
        args.edition = "full"

    cat = load_catalog(live=args.live)
    if args.list:
        print("=== [1] Google Oficial (dl.google.com — GoogleBook OS) ===")
        for r in cat["standard_recoveries"]:
            mark = " [DEFAULT Full/Desktop]" if ("full" in r.get("default_for", []) or "desktop" in r.get("default_for", [])) else ""
            print(f"  {r['codename']:20s} | {r['manufacturer']:7s} | {r['model']:22s} | {r['build_identifier']}{mark}")
        print("\n=== [2] cros.tech (https://cros.tech/googlebook/ — GoogleBook OS) ===")
        ct_list = discover_crostech_googlebooks(cat) if args.live else cat["standard_recoveries"]
        for c in ct_list:
            ct_url = c.get("crostech_url", f"https://cros.tech/googlebook/{c['codename']}/")
            print(f"  {c['codename']:20s} | {c.get('model','Googlebook'):22s} | {ct_url}")
        print("\n=== [3] FydeOS / openFyde (fydeos.io / GitHub) ===")
        for f in cat.get("fydeos_bases", []):
            print(f"  {f['id']:20s} | cpu={f['cpu_family']:5s}      | {f['name']}")
        print("\n=== [4] Android-x86 / Bliss OS FOSS (SourceForge / OSDN) ===")
        for b in cat["free_bases"]:
            mark = " [DEFAULT Free]" if b.get("default") else ""
            print(f"  {b['id']:20s} | {b['name']}{mark} | {b['rootfs_format']}")
        return

    if args.recommend:
        print(json.dumps(recommend_base(cat, args.provider, args.edition, args.cpu, args.vendor, bool(args.avx2), bool(args.sse42)), indent=2))
        return

    if args.download:
        target = args.download.strip().lower()

        # 1) FydeOS / openFyde
        for f in cat.get("fydeos_bases", []):
            if target in (f["id"], f["slug"]):
                resolved = resolve_fydeos_entry(f)
                out_dir = ROOT / "base_sources" / f["id"]
                rootfs_path = out_dir / "rootfs.img"
                if rootfs_path.is_file():
                    print(f"FydeOS '{f['id']}' rootfs already extracted at {rootfs_path}")
                    return
                dl_path = out_dir / resolved["filename"]
                download_file(resolved["download_url"], dl_path, expected_sha256=resolved.get("sha256", ""))
                extract_gpt_rootfs_stream(dl_path, rootfs_path)
                (out_dir / "BUILD").write_text(
                    f"PROVIDER=fydeos\nID={f['id']}\nURL={resolved['download_url']}\n",
                    encoding="utf-8",
                )
                dl_path.unlink(missing_ok=True)
                return

        # 2) Android-x86 / Bliss OS FOSS ISOs
        for b in cat["free_bases"]:
            if b["id"] == target:
                resolved = resolve_androidx86_entry(b)
                url = resolved.get("download_url")
                if not url:
                    raise SystemExit(f"Base '{target}' uses manual/browse URL: {b.get('browse_url')}")
                out_dir = ROOT / "base_sources" / "free"
                out_dir.mkdir(parents=True, exist_ok=True)
                iso_path = out_dir / resolved["filename"]
                download_file(url, iso_path, expected_md5=resolved.get("md5", ""), expected_sha256=resolved.get("sha256", ""))

                sha = hashlib.sha256()
                with iso_path.open("rb") as fh:
                    for chunk in iter(lambda: fh.read(1 << 20), b""):
                        sha.update(chunk)
                hexdigest = sha.hexdigest()
                (out_dir / (resolved["filename"] + ".sha256")).write_text(
                    f"{hexdigest}  {resolved['filename']}\n", encoding="utf-8"
                )

                for old in ("system.efs", "system.sfs", "system.img", "ramdisk.img", "initrd.img"):
                    (out_dir / old).unlink(missing_ok=True)

                for want in ("system.efs", "system.sfs", "system.img"):
                    found = subprocess.run(
                        [sys.executable, str(HERE / "iso_extract.py"), "--search", str(iso_path), want, str(out_dir)],
                        check=False,
                    )
                    if found.returncode == 0 and (out_dir / want).is_file():
                        break
                else:
                    raise SystemExit(f"No se encontro system.efs/.sfs/.img dentro de {resolved['filename']}")

                for extra in ("ramdisk.img", "initrd.img"):
                    subprocess.run(
                        [sys.executable, str(HERE / "iso_extract.py"), "--search", str(iso_path), extra, str(out_dir)],
                        check=False,
                    )
                print(f"Extraido el rootfs de Android-x86 / Free en {out_dir}")
                return

        # 3) GoogleBook OS recoveries (desde cros.tech/googlebook/ o desde dl.google.com)
        use_crostech = args.provider == "crostech"
        gb_entry = None
        if use_crostech:
            gb_entry = resolve_crostech_googlebook(target, cat)
        else:
            for r in cat["standard_recoveries"]:
                if r["codename"] == target:
                    if args.live:
                        cat = load_catalog(live=True)
                        r = next(x for x in cat["standard_recoveries"] if x["codename"] == target)
                    gb_entry = dict(r)
                    gb_entry["provider"] = "google"
                    break
            if gb_entry is None:
                # Si es un nuevo modelo GoogleBook OS publicado en cros.tech que aun no estaba en la tabla local
                try:
                    gb_entry = resolve_crostech_googlebook(target, cat)
                except SystemExit:
                    gb_entry = None

        if gb_entry is not None:
            out_dir = ROOT / "base_sources" / gb_entry["codename"]
            zip_path = out_dir / "recovery.zip"
            parts_dir = out_dir / "parts"
            if all((parts_dir / f"{p}.img").is_file() for p in PARTS):
                print(f"GoogleBook OS '{gb_entry['codename']}' already extracted at {parts_dir}")
                return
            download_file(gb_entry["url"], zip_path, expected_md5=gb_entry.get("md5", ""))
            subprocess.run([sys.executable, str(HERE / "fetch_google_parts.py"), str(zip_path), str(parts_dir), *PARTS], check=True)
            (out_dir / "BUILD").write_text(
                f"PROVIDER={gb_entry.get('provider', 'google')}\nBOARD={gb_entry['codename']}\nBUILD_ID={gb_entry.get('build_id','')}\nIDENTIFIER={gb_entry.get('build_identifier','')}\nURL={gb_entry['url']}\n",
                encoding="utf-8",
            )
            zip_path.unlink(missing_ok=True)
            print(f"Extracted GoogleBook OS '{gb_entry['codename']}' ({gb_entry.get('model','')}) partitions to {parts_dir}")
            return

        raise SystemExit(f"Unknown base or recovery '{target}'. Run with --list to see valid IDs.")


if __name__ == "__main__":
    main()
