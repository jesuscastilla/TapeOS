#!/usr/bin/env python3
"""
Build clean TapeOS v2 brand assets from G:/TapeOS/images/*.jpg.

Removes the baked-in grey checkerboard background and corner watermark from the
source JPEGs, preserving crisp alpha edges on app/tray icons and smooth ambient
emerald-teal glow on banners, bootsplash, bootanimation, and desktop wallpaper.
"""
from __future__ import annotations

from collections import deque
import io
import math
from pathlib import Path
import struct
import zipfile

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
SRC_DIR = ROOT / "images"
INST_ASSETS = ROOT / "installer" / "assets"
DOCS_ASSETS = ROOT / "docs" / "assets"
DISP_DIR = ROOT / "framework" / "runtime" / "display"


def estimate_checker_bg(rgb: np.ndarray, pad: int = 120) -> np.ndarray:
    """Estimate mean RGB of the neutral checkerboard from top/left/top-right borders."""
    patches = [
        rgb[:pad, :pad].reshape(-1, 3),
        rgb[:pad, -pad:].reshape(-1, 3),
        rgb[-pad:, :pad].reshape(-1, 3),
    ]
    sample = np.concatenate(patches, axis=0).astype(np.float32)
    med = np.median(sample, axis=0)
    keep = np.linalg.norm(sample - med, axis=-1) < 12.0
    return sample[keep].mean(axis=0)


def mask_bottom_right_watermark(rgb: np.ndarray, bg: np.ndarray, w_box: int = 240, h_box: int = 200) -> np.ndarray:
    out = rgb.copy()
    out[-h_box:, -w_box:] = np.round(bg).astype(np.uint8)
    return out


def extract_rounded_icon_rgba(src_path: Path) -> Image.Image:
    """
    Extract a centered rounded-square icon (icono_ppal / icono_simple) as clean RGBA
    using exterior flood-fill from the 4 corners + color unmixing on the 2px AA rim.
    """
    im = Image.open(src_path).convert("RGB")
    rgb = np.asarray(im, dtype=np.uint8)
    bg = estimate_checker_bg(rgb)
    rgb = mask_bottom_right_watermark(rgb, bg)

    arr = rgb.astype(np.float32)
    dist = np.linalg.norm(arr - bg, axis=-1)

    # Flood-fill exterior background from corners where color stays near checkerboard
    h, w = dist.shape
    bg_cand = dist < 13.5
    ext = np.zeros((h, w), dtype=bool)
    q: deque[tuple[int, int]] = deque()
    for sy, sx in [(0, 0), (0, w - 1), (h - 1, 0), (h - 1, w - 1)]:
        if bg_cand[sy, sx]:
            ext[sy, sx] = True
            q.append((sy, sx))

    # Downsample flood-fill is unnecessary for 2048x2048 if we slice outer ring,
    # or do fast iterative morphological dilation from border!
    # Iterative numpy border propagation is 50x faster than Python deque on 4M pixels:
    seed = np.zeros((h, w), dtype=bool)
    seed[0, :] = bg_cand[0, :]
    seed[-1, :] = bg_cand[-1, :]
    seed[:, 0] = bg_cand[:, 0]
    seed[:, -1] = bg_cand[:, -1]
    # First flood the big 500px margin instantly
    margin = 480
    seed[:margin, :] &= bg_cand[:margin, :]
    # Fast connected propagation via 4-px steps then 1-px refinement
    cur = seed.copy()
    while True:
        nxt = cur.copy()
        nxt[1:, :] |= cur[:-1, :]
        nxt[:-1, :] |= cur[1:, :]
        nxt[:, 1:] |= cur[:, :-1]
        nxt[:, :-1] |= cur[:, 1:]
        nxt &= bg_cand
        if np.array_equal(nxt, cur):
            break
        cur = nxt
    ext = cur

    # Compute smooth anti-aliased alpha along the outer rim of the icon
    # Interior (not ext) is 100% opaque except 2px transition right next to ext
    ext_dil1 = ext.copy()
    for _ in range(2):
        n = ext_dil1.copy()
        n[1:, :] |= ext_dil1[:-1, :]
        n[:-1, :] |= ext_dil1[1:, :]
        n[:, 1:] |= ext_dil1[:, :-1]
        n[:, :-1] |= ext_dil1[:, 1:]
        ext_dil1 = n

    alpha = np.ones((h, w), dtype=np.float32)
    alpha[ext] = 0.0
    rim = ext_dil1 & (~ext)
    alpha[rim] = np.clip((dist[rim] - 6.0) / 16.0, 0.0, 1.0)

    # Slight 0.6px AA feather on alpha only at the rim to avoid any stair-stepping
    alpha_img = Image.fromarray(np.round(alpha * 255.0).astype(np.uint8), mode="L")
    alpha_smooth = np.asarray(alpha_img.filter(ImageFilter.GaussianBlur(radius=0.65)), dtype=np.float32) / 255.0
    # Keep solid interior strictly 1.0 and far exterior strictly 0.0
    erode_int = ~ext_dil1
    alpha_final = np.where(erode_int, 1.0, np.where(ext & (dist < 8.0), 0.0, alpha_smooth))

    # Color unmixing on semi-transparent rim pixels so no grey fringe remains
    fg = arr.copy()
    semi = (alpha_final > 0.02) & (alpha_final < 0.99)
    a_s = alpha_final[semi][:, None]
    fg[semi] = np.clip((arr[semi] - (1.0 - a_s) * bg[None, :]) / np.maximum(a_s, 0.15), 0.0, 255.0)

    rgba = np.dstack([np.round(fg).astype(np.uint8), np.round(alpha_final * 255.0).astype(np.uint8)])

    # Tight crop to non-zero alpha + symmetric square padding (2% margin)
    ys, xs = np.where(rgba[:, :, 3] > 4)
    y0, y1 = int(ys.min()), int(ys.max()) + 1
    x0, x1 = int(xs.min()), int(xs.max()) + 1
    cropped = rgba[y0:y1, x0:x1]
    ch, cw = cropped.shape[:2]
    side = max(ch, cw)
    pad_px = int(round(side * 0.02))
    canvas_side = side + 2 * pad_px
    canvas = np.zeros((canvas_side, canvas_side, 4), dtype=np.uint8)
    oy = (canvas_side - ch) // 2
    ox = (canvas_side - cw) // 2
    canvas[oy : oy + ch, ox : ox + cw] = cropped
    return Image.fromarray(canvas, mode="RGBA")


def dechecker_glow_artwork(
    src_path: Path,
    target_bg_rgb: tuple[int, int, int],
    crop_box: tuple[int, int, int, int] | None = None,
) -> tuple[np.ndarray, np.ndarray]:
    """
    Remove neutral checkerboard from glowing neon artwork (banner / bootsplash),
    returning (unmixed_fg_float, alpha_float) ready to composite onto any dark canvas.
    """
    im = Image.open(src_path).convert("RGB")
    rgb = np.asarray(im, dtype=np.uint8)
    bg = estimate_checker_bg(rgb)
    rgb = mask_bottom_right_watermark(rgb, bg)
    if crop_box is not None:
        x0, y0, x1, y1 = crop_box
        rgb = rgb[y0:y1, x0:x1]

    arr = rgb.astype(np.float32)
    # Blur copy averages out the tiny +/-2 RGB checkerboard in faint glow zones
    arr_blur = np.asarray(
        Image.fromarray(rgb).filter(ImageFilter.GaussianBlur(radius=5.0)),
        dtype=np.float32,
    )

    dist_raw = np.linalg.norm(arr - bg, axis=-1)
    dist_blur = np.linalg.norm(arr_blur - bg, axis=-1)

    # Use blurred distance in faint ambient glow (< 28) and raw distance on crisp features (>= 28)
    blend_w = np.clip((dist_raw - 16.0) / 18.0, 0.0, 1.0)
    dist = blend_w * dist_raw + (1.0 - blend_w) * dist_blur
    src_clean = blend_w[:, :, None] * arr + (1.0 - blend_w[:, :, None]) * arr_blur

    # Smoothstep alpha from dist=5.5 (pure checkerboard) to dist=42.0 (solid artwork)
    t = np.clip((dist - 5.5) / 36.5, 0.0, 1.0)
    alpha = t * t * (3.0 - 2.0 * t)

    # Also ensure bright/saturated neon pixels and dark cassette recesses are 100% preserved
    chroma_g = src_clean[:, :, 1] - 0.5 * (src_clean[:, :, 0] + src_clean[:, :, 2])
    lum = 0.299 * src_clean[:, :, 0] + 0.587 * src_clean[:, :, 1] + 0.114 * src_clean[:, :, 2]
    strong = (dist_raw > 34.0) | (lum > 88.0) | (chroma_g > 14.0)
    alpha = np.where(strong, 1.0, alpha)

    # Unmix C_bg so compositing onto target_bg_rgb has zero grey haze
    tgt = np.array(target_bg_rgb, dtype=np.float32)
    fg = np.zeros_like(src_clean)
    nz = alpha > 1e-3
    a_nz = alpha[nz][:, None]
    # I = a * F + (1 - a) * bg  =>  a * F = I - (1 - a) * bg
    # However, for additive teal glow where I is only slightly greenish above bg,
    # subtracting full (1-a)*bg when a is small can dip below 0; clamping to tgt keeps it silky.
    unmixed = (src_clean[nz] - (1.0 - a_nz) * bg[None, :]) / np.maximum(a_nz, 0.22)
    fg[nz] = np.clip(unmixed, 0.0, 255.0)
    return fg, alpha


def composite_on_canvas(
    fg: np.ndarray,
    alpha: np.ndarray,
    canvas_rgb: np.ndarray,
    dest_xy: tuple[int, int],
) -> np.ndarray:
    out = canvas_rgb.astype(np.float32).copy()
    x0, y0 = dest_xy
    h, w = alpha.shape
    roi = out[y0 : y0 + h, x0 : x0 + w]
    a = alpha[:, :, None]
    out[y0 : y0 + h, x0 : x0 + w] = roi * (1.0 - a) + fg * a
    return np.clip(np.round(out), 0, 255).astype(np.uint8)


def make_radial_canvas(
    width: int,
    height: int,
    inner_rgb: tuple[int, int, int],
    outer_rgb: tuple[int, int, int],
    rx_scale: float = 0.48,
    ry_scale: float = 0.48,
    center_xy: tuple[float, float] = (0.5, 0.5),
) -> np.ndarray:
    ys = (np.arange(height, dtype=np.float32) - height * center_xy[1]) / (height * ry_scale)
    xs = (np.arange(width, dtype=np.float32) - width * center_xy[0]) / (width * rx_scale)
    r2 = xs[None, :] ** 2 + ys[:, None] ** 2
    r = np.clip(np.sqrt(r2), 0.0, 1.0)
    # Smooth cosine falloff so outer edges are 100% exact outer_rgb
    w = 0.5 * (1.0 + np.cos(np.pi * r))
    inner = np.array(inner_rgb, dtype=np.float32)[None, None, :]
    outer = np.array(outer_rgb, dtype=np.float32)[None, None, :]
    return np.clip(np.round(outer + (inner - outer) * w[:, :, None]), 0, 255).astype(np.uint8)


def save_multi_ico(out_path: Path, icon_small_rgba: Image.Image, icon_large_rgba: Image.Image) -> None:
    """Write a multi-resolution PNG-compressed Windows .ico file."""
    entries: list[tuple[int, bytes]] = []
    for sz in [16, 24, 32, 48, 64, 128, 256]:
        src = icon_small_rgba if sz <= 48 else icon_large_rgba
        resized = src.resize((sz, sz), Image.Resampling.LANCZOS)
        buf = io.BytesIO()
        resized.save(buf, format="PNG", optimize=True)
        entries.append((sz, buf.getvalue()))

    header = struct.pack("<HHH", 0, 1, len(entries))
    offset = 6 + 16 * len(entries)
    dir_bytes = bytearray()
    payload = bytearray()
    for sz, png_data in entries:
        b_sz = 0 if sz >= 256 else sz
        dir_bytes += struct.pack(
            "<BBBBHHII",
            b_sz,
            b_sz,
            0,
            0,
            1,
            32,
            len(png_data),
            offset,
        )
        payload += png_data
        offset += len(png_data)

    out_path.write_bytes(bytes(header) + bytes(dir_bytes) + bytes(payload))


def encode_bootsplash_rle(rgba_or_rgb: Image.Image, out_path: Path) -> None:
    """
    Save compact RLE BGRA8888 splash asset for static C `tapeos_splash`.
    Header: magic b'TRLE' (4B), width u16le, height u16le.
    Stream of packets: (run_len u16le, B u8, G u8, R u8, A u8).
     Quantizes subtle glow steps to 2-bit LSBs so flat/smooth regions compress >10x.
    """
    rgb = np.asarray(rgba_or_rgb.convert("RGB"), dtype=np.uint8)
    h, w, _ = rgb.shape
    # Quantize low-luminance background slightly to boost RLE ratio without banding
    q = (rgb & 0xFC).astype(np.uint8)
    # Zero stays exact zero (#000000 border)
    flat = q.reshape(-1, 3)
    # Pack R,G,B into u32 for fast run-length detection
    packed = (
        (flat[:, 2].astype(np.uint32))
        | (flat[:, 1].astype(np.uint32) << 8)
        | (flat[:, 0].astype(np.uint32) << 16)
        | (0xFF000000)
    )
    changes = np.nonzero(packed[1:] != packed[:-1])[0] + 1
    starts = np.concatenate([[0], changes])
    ends = np.concatenate([changes, [len(packed)]])

    out = bytearray(struct.pack("<4sHH", b"TRLE", w, h))
    for s, e in zip(starts.tolist(), ends.tolist()):
        px = int(packed[s])
        b = px & 0xFF
        g = (px >> 8) & 0xFF
        r = (px >> 16) & 0xFF
        rem = e - s
        while rem > 0:
            chunk = min(rem, 65535)
            out += struct.pack("<HBBBB", chunk, b, g, r, 255)
            rem -= chunk
    out_path.write_bytes(bytes(out))


def build_bootanimation_zip(emblem_fg: np.ndarray, emblem_alpha: np.ndarray, out_zip: Path) -> None:
    """
    Build Android bootanimation.zip (strictly ZIP_STORED / method 0).
    Uses a 640x640 canvas fading to pure #000000 at the edges so SurfaceFlinger
    centers it seamlessly on 1080p, 1440p, and 4K displays with zero border seam.
    """
    side = 640
    # Scale emblem to 480x480 inside 640x640
    fg_img = Image.fromarray(np.clip(np.round(emblem_fg), 0, 255).astype(np.uint8), mode="RGB")
    al_img = Image.fromarray(np.clip(np.round(emblem_alpha * 255.0), 0, 255).astype(np.uint8), mode="L")
    em_sz = 472
    fg_s = np.asarray(fg_img.resize((em_sz, em_sz), Image.Resampling.LANCZOS), dtype=np.float32)
    al_s = np.asarray(al_img.resize((em_sz, em_sz), Image.Resampling.LANCZOS), dtype=np.float32) / 255.0

    # Circular edge fade on alpha so outer border of 640x640 is guaranteed #000000
    yy, xx = np.mgrid[0:em_sz, 0:em_sz].astype(np.float32)
    rr = np.sqrt(((xx - em_sz * 0.5) / (em_sz * 0.5)) ** 2 + ((yy - em_sz * 0.5) / (em_sz * 0.5)) ** 2)
    fade = np.clip((1.02 - rr) / 0.18, 0.0, 1.0)
    al_s *= fade

    ox = (side - em_sz) // 2
    oy = (side - em_sz) // 2

    def render_frame(glow_strength: float, brightness: float = 1.0) -> bytes:
        inner_c = (
            int(round(13 * glow_strength)),
            int(round(36 * glow_strength)),
            int(round(38 * glow_strength)),
        )
        canvas = make_radial_canvas(side, side, inner_c, (0, 0, 0), rx_scale=0.46, ry_scale=0.46)
        frame = composite_on_canvas(np.clip(fg_s * brightness, 0, 255), al_s * min(brightness, 1.0), canvas, (ox, oy))
        buf = io.BytesIO()
        # Palette / RGB PNG optimized
        Image.fromarray(frame, mode="RGB").save(buf, format="PNG", compress_level=9)
        return buf.getvalue()

    with zipfile.ZipFile(out_zip, "w", compression=zipfile.ZIP_STORED) as zf:
        desc = f"{side} {side} 20\np 1 0 part0\np 0 0 part1\n"
        zf.writestr(zipfile.ZipInfo("desc.txt"), desc.encode("ascii"), compress_type=zipfile.ZIP_STORED)

        # part0: smooth fade-in (8 frames)
        for i in range(8):
            t = (i + 1) / 8.0
            ease = t * t * (3.0 - 2.0 * t)
            png = render_frame(glow_strength=0.6 * ease, brightness=ease)
            zf.writestr(zipfile.ZipInfo(f"part0/{i:03d}.png"), png, compress_type=zipfile.ZIP_STORED)

        # part1: gentle breathing neon pulse (24 frames @ 20fps = 1.2s seamless cycle)
        for i in range(24):
            phase = 2.0 * math.pi * i / 24.0
            wave = 0.5 * (1.0 - math.cos(phase))  # 0 -> 1 -> 0
            glow = 0.60 + 0.45 * wave
            bright = 0.96 + 0.08 * wave
            png = render_frame(glow_strength=glow, brightness=bright)
            zf.writestr(zipfile.ZipInfo(f"part1/{i:03d}.png"), png, compress_type=zipfile.ZIP_STORED)


def build_desktop_wallpaper(icon_simple_rgba: Image.Image, out_path: Path) -> None:
    """
    Build crisp 2560x1440 dark slate-emerald TapeOS desktop wallpaper.
    Clean architectural dark gradient + subtle glowing circuit horizon + refined
    low-contrast TapeOS cassette emblem in the center so desktop icons/windows pop.
    """
    w, h = 2560, 1440
    yy = np.linspace(0.0, 1.0, h, dtype=np.float32)[:, None]
    xx = np.linspace(0.0, 1.0, w, dtype=np.float32)[None, :]

    # Base deep slate-teal gradient (#070E12 top-left -> #0B1A20 center -> #061014 bottom)
    r = 7.0 + 5.0 * (1.0 - yy) * xx
    g = 14.0 + 16.0 * np.exp(-((xx - 0.5) ** 2 / 0.18 + (yy - 0.46) ** 2 / 0.16))
    b = 18.0 + 18.0 * np.exp(-((xx - 0.5) ** 2 / 0.20 + (yy - 0.46) ** 2 / 0.18))

    # Subtle secondary emerald aurora sweep
    aurora = np.exp(-((xx - 0.62) ** 2 / 0.09 + (yy - 0.38 + 0.12 * (xx - 0.5)) ** 2 / 0.045))
    r += 4.0 * aurora
    g += 24.0 * aurora
    b += 20.0 * aurora

    aurora2 = np.exp(-((xx - 0.36) ** 2 / 0.08 + (yy - 0.58 - 0.10 * (xx - 0.5)) ** 2 / 0.05))
    r += 3.0 * aurora2
    g += 16.0 * aurora2
    b += 18.0 * aurora2

    # Tiny deterministic dither (+/-0.45 LSB) to eliminate 8-bit gradient banding on 4K monitors
    rng = np.random.default_rng(20260420)
    dither = rng.uniform(-0.45, 0.45, size=(h, w, 1)).astype(np.float32)
    base = np.clip(np.round(np.dstack([r, g, b]) + dither), 0, 255).astype(np.uint8)
    wall = Image.fromarray(base, mode="RGB").convert("RGBA")

    # Subtle geometric circuit accent lines + central TapeOS mark at 18% opacity
    overlay = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(overlay)
    cx, cy = w // 2, int(h * 0.47)
    line_col = (45, 212, 191, 26)
    node_col = (94, 234, 212, 40)
    for dy, span in [(-24, 520), (0, 680), (24, 520)]:
        draw.line([(cx - span, cy + dy), (cx - 170, cy + dy)], fill=line_col, width=2)
        draw.line([(cx + 170, cy + dy), (cx + span, cy + dy)], fill=line_col, width=2)
        for sx in (-span, span):
            draw.ellipse([cx + sx - 4, cy + dy - 4, cx + sx + 4, cy + dy + 4], fill=node_col)

    # Place subtle centered TapeOS simple icon (240x240) blended softly into the dark backdrop
    mark_sz = 236
    mark = icon_simple_rgba.resize((mark_sz, mark_sz), Image.Resampling.LANCZOS)
    m_arr = np.asarray(mark, dtype=np.float32).copy()
    m_arr[:, :, 3] *= 0.32  # understated, premium desktop watermark
    mark_soft = Image.fromarray(np.round(m_arr).astype(np.uint8), mode="RGBA")
    overlay.alpha_composite(mark_soft, dest=(cx - mark_sz // 2, cy - mark_sz // 2))

    final_rgb = Image.alpha_composite(wall, overlay).convert("RGB")
    out_path.parent.mkdir(parents=True, exist_ok=True)
    final_rgb.save(out_path, format="PNG", optimize=True)


def main() -> None:
    INST_ASSETS.mkdir(parents=True, exist_ok=True)
    DOCS_ASSETS.mkdir(parents=True, exist_ok=True)
    DISP_DIR.mkdir(parents=True, exist_ok=True)

    src_ppal = SRC_DIR / "icono_ppal(launcher, accesos directos, docs).jpg"
    src_simple = SRC_DIR / "icono_simple(favicon, bandeja, peq).jpg"
    src_banner = SRC_DIR / "banner_instaladorwin.jpg"
    src_splash = SRC_DIR / "icono_bootsplash.jpg"

    print("[1/5] Extracting RGBA icons (icono_ppal + icono_simple)...")
    ico_ppal = extract_rounded_icon_rgba(src_ppal)
    ico_simple = extract_rounded_icon_rgba(src_simple)

    ico_ppal.resize((256, 256), Image.Resampling.LANCZOS).save(INST_ASSETS / "tapeos-logo.png", optimize=True)
    ico_ppal.resize((512, 512), Image.Resampling.LANCZOS).save(DOCS_ASSETS / "tapeos-logo.png", optimize=True)
    ico_simple.resize((64, 64), Image.Resampling.LANCZOS).save(INST_ASSETS / "tapeos-tray.png", optimize=True)
    ico_simple.resize((128, 128), Image.Resampling.LANCZOS).save(DOCS_ASSETS / "tapeos-favicon.png", optimize=True)
    save_multi_ico(INST_ASSETS / "tapeos.ico", ico_simple, ico_ppal)

    print("[2/5] Building Windows installer banner (installer-banner.png + docs banner)...")
    # Crop horizontal emblem tightly from 2400x1792 -> (40, 390, 2360, 1390) = 2320x1000
    banner_bg = (11, 21, 25)  # #0B1519
    fg_b, al_b = dechecker_glow_artwork(src_banner, banner_bg, crop_box=(40, 390, 2360, 1390))
    # Resize artwork to height 200 (width 464) centered on a wide 1960x200 (2x DPI for 980x100 WinForms header)
    bh_out, bw_out = 200, 1960
    art_h = 192
    art_w = int(round(fg_b.shape[1] * (art_h / fg_b.shape[0])))
    fg_bs = np.asarray(
        Image.fromarray(np.round(fg_b).astype(np.uint8)).resize((art_w, art_h), Image.Resampling.LANCZOS),
        dtype=np.float32,
    )
    al_bs = (
        np.asarray(
            Image.fromarray(np.round(al_b * 255.0).astype(np.uint8)).resize((art_w, art_h), Image.Resampling.LANCZOS),
            dtype=np.float32,
        )
        / 255.0
    )
    # Fade horizontal/vertical edges of the artwork box into banner_bg so seam is 0.0
    yy, xx = np.mgrid[0:art_h, 0:art_w].astype(np.float32)
    fx = np.clip(np.minimum(xx, art_w - 1 - xx) / 28.0, 0.0, 1.0)
    fy = np.clip(np.minimum(yy, art_h - 1 - yy) / 16.0, 0.0, 1.0)
    al_bs *= fx * fy

    b_canvas = make_radial_canvas(bw_out, bh_out, (16, 38, 42), banner_bg, rx_scale=0.28, ry_scale=0.65)
    banner_img = composite_on_canvas(fg_bs, al_bs, b_canvas, ((bw_out - art_w) // 2, (bh_out - art_h) // 2))
    Image.fromarray(banner_img, mode="RGB").save(INST_ASSETS / "installer-banner.png", optimize=True)

    # Docs banner (1280x420)
    dw, dh = 1280, 420
    dart_h = 360
    dart_w = int(round(fg_b.shape[1] * (dart_h / fg_b.shape[0])))
    fg_ds = np.asarray(
        Image.fromarray(np.round(fg_b).astype(np.uint8)).resize((dart_w, dart_h), Image.Resampling.LANCZOS),
        dtype=np.float32,
    )
    al_ds = (
        np.asarray(
            Image.fromarray(np.round(al_b * 255.0).astype(np.uint8)).resize((dart_w, dart_h), Image.Resampling.LANCZOS),
            dtype=np.float32,
        )
        / 255.0
    )
    d_canvas = make_radial_canvas(dw, dh, (18, 42, 46), banner_bg, rx_scale=0.45, ry_scale=0.55)
    docs_banner = composite_on_canvas(fg_ds, al_ds, d_canvas, ((dw - dart_w) // 2, (dh - dart_h) // 2))
    Image.fromarray(docs_banner, mode="RGB").save(DOCS_ASSETS / "tapeos-banner.png", optimize=True)

    print("[3/5] Building GRUB/kernel bootsplash (1920x1080 + RLE)...")
    # Square crop around central bootsplash emblem in 2752x1536 -> (676, 68, 2076, 1468) = 1400x1400
    fg_sp, al_sp = dechecker_glow_artwork(src_splash, (0, 0, 0), crop_box=(676, 68, 2076, 1468))

    sw, sh = 1920, 1080
    em_h = 540
    fg_sps = np.asarray(
        Image.fromarray(np.round(fg_sp).astype(np.uint8)).resize((em_h, em_h), Image.Resampling.LANCZOS),
        dtype=np.float32,
    )
    al_sps = (
        np.asarray(
            Image.fromarray(np.round(al_sp * 255.0).astype(np.uint8)).resize((em_h, em_h), Image.Resampling.LANCZOS),
            dtype=np.float32,
        )
        / 255.0
    )
    yy2, xx2 = np.mgrid[0:em_h, 0:em_h].astype(np.float32)
    rr2 = np.sqrt(((xx2 - em_h * 0.5) / (em_h * 0.5)) ** 2 + ((yy2 - em_h * 0.5) / (em_h * 0.5)) ** 2)
    al_sps *= np.clip((1.02 - rr2) / 0.18, 0.0, 1.0)

    sp_canvas = make_radial_canvas(sw, sh, (13, 35, 39), (0, 0, 0), rx_scale=0.34, ry_scale=0.48)
    splash_rgb = composite_on_canvas(fg_sps, al_sps, sp_canvas, ((sw - em_h) // 2, (sh - em_h) // 2))
    splash_pil = Image.fromarray(splash_rgb, mode="RGB")
    splash_pil.save(DISP_DIR / "bootsplash.png", optimize=True)
    splash_pil.resize((1280, 720), Image.Resampling.LANCZOS).save(DOCS_ASSETS / "tapeos-bootsplash.png", optimize=True)

    # Compact 560x560 RLE emblem fading to #000000 for C `tapeos_splash` daemon
    rle_side = 560
    rle_canvas = make_radial_canvas(rle_side, rle_side, (13, 35, 39), (0, 0, 0), rx_scale=0.46, ry_scale=0.46)
    rle_rgb = composite_on_canvas(fg_sps, al_sps, rle_canvas, ((rle_side - em_h) // 2, (rle_side - em_h) // 2))
    encode_bootsplash_rle(Image.fromarray(rle_rgb, mode="RGB"), DISP_DIR / "bootsplash.rle")

    print("[4/5] Building Android bootanimation.zip (ZIP_STORED)...")
    build_bootanimation_zip(fg_sp, al_sp, DISP_DIR / "bootanimation.zip")

    print("[5/5] Building TapeOS default desktop wallpaper...")
    build_desktop_wallpaper(ico_simple, DISP_DIR / "default_wallpaper.png")

    for p in [
        INST_ASSETS / "tapeos-logo.png",
        INST_ASSETS / "tapeos-tray.png",
        INST_ASSETS / "tapeos.ico",
        INST_ASSETS / "installer-banner.png",
        DISP_DIR / "bootsplash.png",
        DISP_DIR / "bootsplash.rle",
        DISP_DIR / "bootanimation.zip",
        DISP_DIR / "default_wallpaper.png",
    ]:
        print(f"  OK {p.relative_to(ROOT)} ({p.stat().st_size:,} bytes)")


if __name__ == "__main__":
    main()
