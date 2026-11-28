#!/usr/bin/env python3
"""Minimal ISO9660 extractor (pure Python, no dependencies).

Extracts files from an ISO9660 filesystem image (plain directory records,
multi-extent files included). Names are matched case-insensitively, so it
works for both the ASCII (8.3, e.g. SYSTEM.SFS) and longer names.

Usage:
  python tools/iso_extract.py IMAGE.iso path/in/iso FILE [OUTPUT]
  python tools/iso_extract.py --search IMAGE.iso name1,name2 OUT_DIR

Exit codes: 0 = extracted, 1 = not found, 2 = bad image.
"""
import os
import sys

SECTOR = 2048
CHUNK = 1 << 20


def _u16(b, off):
    return int.from_bytes(b[off:off + 2], "little")


def _u32(b, off):
    return int.from_bytes(b[off:off + 4], "little")


def _name(raw, name_len):
    ident = raw[33:33 + name_len]
    if ident in (b"\x00", b"\x01"):
        return None
    if ident.endswith(b";1") or ident.endswith(b";0"):
        ident = ident[:-2]
    if ident.endswith(b"."):
        ident = ident[:-1]
    return ident.decode("ascii", errors="replace")


def _iter_records(f, extent, size):
    """Yield (name, flags, extent, size) records of a directory (skipping . and ..)."""
    pos = 0
    while pos < size:
        f.seek(extent * SECTOR + pos)
        block = f.read(min(SECTOR, size - pos))
        if not block:
            break
        off = 0
        while off < len(block):
            length = block[off]
            if length == 0:
                break
            rec = block[off:off + length]
            if len(rec) < 34:
                break
            flags = rec[25]
            ext = _u32(rec, 2)
            sz = _u32(rec, 10)
            nl = rec[32]
            name = _name(rec, nl)
            if name is not None:
                yield name, flags, ext, sz
            off += length
        pos += SECTOR


def _find_pvd(f):
    for sector in range(16, 64):
        f.seek(sector * SECTOR)
        desc = f.read(SECTOR)
        if len(desc) < SECTOR:
            break
        if desc[0] == 1 and desc[1:6] == b"CD001":
            root_rec = desc[156:]
            return _u32(root_rec, 2), _u32(root_rec, 10), desc
        if desc[0] == 255:
            break
    return None


def _find_in_dir(f, extent, size, target, depth):
    """Case-insensitive recursive search for target; returns file extent list."""
    for name, flags, ext, sz in _iter_records(f, extent, size):
        if name.lower() == target.lower():
            return _collect_file(f, name, extent, size)
        if flags & 0x02 and depth > 0:
            found = _find_in_dir(f, ext, sz, target, depth - 1)
            if found:
                return found
    return None


def _collect_file(f, name, dir_extent, dir_size):
    """Collect (extent, size) pairs of a file, including multi-extent continuations."""
    pairs = []
    for rec_name, flags, ext, sz in _iter_records(f, dir_extent, dir_size):
        if rec_name.lower() != name.lower():
            continue
        pairs.append((ext, sz))
        if not flags & 0x80:  # last extent of the file
            break
    return pairs


def _write_extents(f, pairs, out_path):
    parent = os.path.dirname(os.path.abspath(out_path))
    if parent:
        os.makedirs(parent, exist_ok=True)
    with open(out_path, "wb") as out:
        for ext, sz in pairs:
            f.seek(ext * SECTOR)
            remaining = sz
            while remaining > 0:
                chunk = f.read(min(CHUNK, remaining))
                if not chunk:
                    break
                out.write(chunk)
                remaining -= len(chunk)


def extract_file(f, root_extent, root_size, path_parts, out_path):
    cur_ext, cur_size = root_extent, root_size
    for part in path_parts[:-1]:
        found = None
        for name, flags, ext, sz in _iter_records(f, cur_ext, cur_size):
            if name.lower() == part.lower() and flags & 0x02:
                found = (ext, sz)
                break
        if found is None:
            return False
        cur_ext, cur_size = found
    target = path_parts[-1]
    pairs = _find_in_dir(f, cur_ext, cur_size, target, 0)
    if not pairs:
        return False
    _write_extents(f, pairs, out_path)
    return True


def search_and_extract(f, root_extent, root_size, targets, out_dir):
    os.makedirs(out_dir, exist_ok=True)
    extracted = []
    for target in targets:
        pairs = _find_in_dir(f, root_extent, root_size, target, 3)
        if not pairs:
            continue
        dest = os.path.join(out_dir, target.lower())
        _write_extents(f, pairs, dest)
        extracted.append(dest)
        print(f"extracted: {dest} ({sum(s for _, s in pairs)} bytes)")
    return extracted


def main():
    if len(sys.argv) >= 2 and sys.argv[1] == "--search":
        if len(sys.argv) != 5:
            sys.exit("Usage: iso_extract.py --search IMAGE.iso name1,name2 OUT_DIR")
        image, targets, out_dir = sys.argv[2], sys.argv[3].split(","), sys.argv[4]
        with open(image, "rb") as f:
            pvd = _find_pvd(f)
            if not pvd:
                sys.exit("Not an ISO9660 image (no PVD found)")
            got = search_and_extract(f, pvd[0], pvd[1], targets, out_dir)
        sys.exit(0 if got else 1)

    if len(sys.argv) != 4:
        sys.exit("Usage: iso_extract.py IMAGE.iso path/in/iso FILE [OUTPUT]")
    image, path_parts, out_path = sys.argv[1], sys.argv[2].split("/"), sys.argv[3]
    with open(image, "rb") as f:
        pvd = _find_pvd(f)
        if not pvd:
            sys.exit("Not an ISO9660 image (no PVD found)")
        ok = extract_file(f, pvd[0], pvd[1], path_parts, out_path)
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
