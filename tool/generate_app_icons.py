#!/usr/bin/env python3
"""Generate FilmVault cross-platform App Icons from the ApertureLogo master spec.

Exact visual spec:
- Apple continuous superellipse (Squircle): |x / (S/2)|^5 + |y / (S/2)|^5 = 1
- Optical sky-blue 150° gradient:
    0.00 #1E8BFF -> 0.48 #006CE6 -> 1.00 #004CB8
- Top dome glow: radial center (0.50*S, 0.18*S), radius 0.72*S, #38FFFFFF -> #00FFFFFF
- Specular inner rim (Squircle only): inset 0.6%*S, width 1.2%*S,
    135° gradient #99FFFFFF -> #1AFFFFFF @0.45 -> #40FFFFFF
- Outer hairline outline (Squircle only): 0.25%*S #1F001A4D
- 6-blade geometric aperture copied verbatim from lib/widgets/aperture_logo.dart:
    R = 0.28125*S (9/32), W = 0.0625*S (2/32; optical boost 0.072*S when size <= 32px)
    drop shadow dy=+0.01*S, blur=0.016*S, #2E002266
"""

from __future__ import annotations

import io
import json
import math
import struct
from pathlib import Path
from typing import Iterable, List, Tuple

import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parent.parent

# Exact normalized blade segments from lib/widgets/aperture_logo.dart (lines 78-85)
BLADE_SEGMENTS: List[Tuple[Tuple[float, float], Tuple[float, float]]] = [
    ((0.231, -0.400), (0.805, 0.594)),
    ((-0.231, -0.400), (0.917, -0.400)),
    ((-0.462, 0.000), (0.112, -0.994)),
    ((-0.231, 0.400), (-0.805, -0.594)),
    ((0.231, 0.400), (-0.917, 0.400)),
    ((0.462, 0.000), (-0.112, 0.994)),
]


def hex_rgba(h: str) -> np.ndarray:
    """Parse #RRGGBB or #AARRGGBB (Flutter ARGB hex) to float32 RGBA in [0, 1]."""
    h = h.lstrip("#")
    if len(h) == 6:
        a, r, g, b = 255, int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)
    elif len(h) == 8:
        a, r, g, b = (
            int(h[0:2], 16),
            int(h[2:4], 16),
            int(h[4:6], 16),
            int(h[6:8], 16),
        )
    else:
        raise ValueError(f"Unsupported color: {h}")
    return np.array([r, g, b, a], dtype=np.float32) / 255.0


BG_STOPS = [
    (0.00, hex_rgba("#1E8BFF")),
    (0.48, hex_rgba("#006CE6")),
    (1.00, hex_rgba("#004CB8")),
]
GLOW_COLOR = hex_rgba("#38FFFFFF")
RIM_STOPS = [
    (0.00, hex_rgba("#99FFFFFF")),
    (0.45, hex_rgba("#1AFFFFFF")),
    (1.00, hex_rgba("#40FFFFFF")),
]
OUTER_OUTLINE_COLOR = hex_rgba("#1F001A4D")
APERTURE_COLOR = hex_rgba("#FFFFFFFF")
APERTURE_SHADOW_COLOR = hex_rgba("#2E002266")
MAC_PRIMARY_SHADOW_COLOR = hex_rgba("#3D001438")
MAC_CONTACT_SHADOW_COLOR = hex_rgba("#29000000")
WIN_SHADOW_COLOR = hex_rgba("#28000000")


def smooth_clamp(x: np.ndarray) -> np.ndarray:
    return np.clip(x, 0.0, 1.0)


def linear_gradient_rgba(
    u: np.ndarray, stops: List[Tuple[float, np.ndarray]]
) -> np.ndarray:
    """Evaluate piecewise-linear RGBA gradient at scalar field u in [0, 1]."""
    u = smooth_clamp(u)
    out = np.zeros((*u.shape, 4), dtype=np.float32)
    for idx in range(len(stops) - 1):
        t0, c0 = stops[idx]
        t1, c1 = stops[idx + 1]
        if idx == 0:
            mask = u <= t1
        elif idx == len(stops) - 2:
            mask = u > t0
        else:
            mask = (u > t0) & (u <= t1)
        if np.any(mask):
            local = smooth_clamp((u[mask] - t0) / max(t1 - t0, 1e-6))
            out[mask] = c0[None, :] + (c1 - c0)[None, :] * local[:, None]
    return out


def alpha_over(dst: np.ndarray, src: np.ndarray) -> np.ndarray:
    """Standard Porter-Duff src-over compositing for straight float32 RGBA."""
    sa = src[..., 3:4]
    da = dst[..., 3:4]
    out_a = sa + da * (1.0 - sa)
    safe_a = np.where(out_a > 1e-6, out_a, 1.0)
    out_rgb = (src[..., :3] * sa + dst[..., :3] * da * (1.0 - sa)) / safe_a
    return np.concatenate([out_rgb, out_a], axis=-1)


def squircle_sdf(px: np.ndarray, py: np.ndarray, half_s: float, n: float = 5.0) -> np.ndarray:
    """Approximate signed pixel distance to superellipse |x/a|^n + |y/a|^n = 1.

    Negative inside, positive outside, unit slope near boundary for crisp AA.
    """
    ax = np.abs(px) / max(half_s, 1e-6)
    ay = np.abs(py) / max(half_s, 1e-6)
    # Use log-safe power to avoid overflow while maintaining precision
    p_sum = ax**n + ay**n
    f = p_sum ** (1.0 / n) - 1.0
    # Gradient magnitude of f: |df/dpx, df/dpy|
    denom = np.maximum(p_sum, 1e-12) ** ((n - 1.0) / n)
    gx = (ax ** (n - 1.0)) / (denom * max(half_s, 1e-6))
    gy = (ay ** (n - 1.0)) / (denom * max(half_s, 1e-6))
    gmag = np.maximum(np.sqrt(gx * gx + gy * gy), 1e-6)
    return f / gmag


def segment_distance(
    px: np.ndarray,
    py: np.ndarray,
    x0: float,
    y0: float,
    x1: float,
    y1: float,
) -> np.ndarray:
    vx, vy = x1 - x0, y1 - y0
    l2 = vx * vx + vy * vy
    t = np.clip(((px - x0) * vx + (py - y0) * vy) / max(l2, 1e-9), 0.0, 1.0)
    dx = px - (x0 + t * vx)
    dy = py - (y0 + t * vy)
    return np.sqrt(dx * dx + dy * dy)


def aperture_mask_sdf(
    px: np.ndarray,
    py: np.ndarray,
    radius: float,
    stroke_w: float,
) -> np.ndarray:
    """Return smooth AA alpha mask in [0, 1] for the 6-blade geometric aperture."""
    d_circle = np.abs(np.sqrt(px * px + py * py) - radius)
    d = d_circle
    for (sx0, sy0), (sx1, sy1) in BLADE_SEGMENTS:
        ds = segment_distance(
            px, py, sx0 * radius, sy0 * radius, sx1 * radius, sy1 * radius
        )
        d = np.minimum(d, ds)
    half_w = stroke_w * 0.5
    return smooth_clamp(0.5 - (d - half_w))


def blurred_shape_layer(
    mask: np.ndarray,
    color_rgba: np.ndarray,
    dy_px: float,
    sigma_px: float,
    size: int,
) -> np.ndarray:
    """Create a shifted Gaussian-blurred RGBA shadow layer from an alpha mask."""
    alpha_img = Image.fromarray(
        np.clip(mask * 255.0, 0, 255).astype(np.uint8), mode="L"
    )
    if dy_px != 0.0:
        shifted = Image.new("L", (size, size), 0)
        # Use affine subpixel shift for smooth centering
        shifted = alpha_img.transform(
            (size, size),
            Image.Transform.AFFINE,
            (1, 0, 0, 0, 1, -dy_px),
            resample=Image.Resampling.BICUBIC,
        )
        alpha_img = shifted
    if sigma_px > 0.0:
        alpha_img = alpha_img.filter(ImageFilter.GaussianBlur(radius=sigma_px))
    a = np.asarray(alpha_img, dtype=np.float32) / 255.0 * color_rgba[3]
    layer = np.zeros((size, size, 4), dtype=np.float32)
    layer[..., :3] = color_rgba[:3]
    layer[..., 3] = a
    return layer


def build_blue_background(
    size: int,
    entity_s: float,
    center: float,
) -> np.ndarray:
    """150° sky-blue gradient + top dome radial glow, evaluated across full canvas."""
    coords = np.arange(size, dtype=np.float32) + 0.5
    gx, gy = np.meshgrid(coords, coords)
    # Normalize relative to entity square [-0.5, 0.5]
    nx = (gx - center) / entity_s
    ny = (gy - center) / entity_s

    # Vector (-0.7, -1.0) -> (0.7, 1.0)
    dx, dy = 1.4, 2.0
    len2 = dx * dx + dy * dy
    u = ((nx + 0.7) * dx + (ny + 1.0) * dy) / len2
    bg = linear_gradient_rgba(u, BG_STOPS)

    # Top dome radial glow: center (0.50*S, 0.18*S), radius 0.72*S
    dist_g = np.sqrt((nx - 0.0) ** 2 + (ny - (0.18 - 0.50)) ** 2) / 0.72
    glow_a = (1.0 - smooth_clamp(dist_g)) ** 1.35 * GLOW_COLOR[3]
    glow = np.zeros((size, size, 4), dtype=np.float32)
    glow[..., :3] = GLOW_COLOR[:3]
    glow[..., 3] = glow_a
    return alpha_over(bg, glow)


def render_icon(
    output_size: int,
    *,
    entity_ratio: float = 1.0,
    full_bleed: bool = False,
    opaque: bool = False,
    aperture_radius_ratio: float = 0.28125,
    shadows: Iterable[Tuple[float, float, np.ndarray]] = (),
    foreground_only: bool = False,
    supersample: int = 4,
) -> Image.Image:
    """Render an icon at `output_size * supersample` and Lanczos-downsample."""
    # Ensure tiny icons still get generous supersampling for crisp round caps
    ss = max(supersample, 8 if output_size <= 32 else 4)
    size = output_size * ss
    scale_ref = size / 1024.0
    entity_s = size * entity_ratio
    center = size * 0.5

    coords = np.arange(size, dtype=np.float32) + 0.5
    gx, gy = np.meshgrid(coords, coords)
    px = gx - center
    py = gy - center

    # Aperture geometry (keep stroke proportional to radius so 6 blades match ApertureLogo)
    stroke_over_radius = (0.072 if output_size <= 32 else 0.0625) / 0.28125
    if full_bleed:
        ap_r = size * aperture_radius_ratio
        ap_w = ap_r * stroke_over_radius
    else:
        ap_r = entity_s * aperture_radius_ratio
        ap_w = ap_r * stroke_over_radius

    ap_mask = aperture_mask_sdf(px, py, ap_r, ap_w)
    ap_layer = np.zeros((size, size, 4), dtype=np.float32)
    ap_layer[..., :3] = APERTURE_COLOR[:3]
    ap_layer[..., 3] = ap_mask

    ap_shadow_ref = size if full_bleed else entity_s
    ap_shadow = blurred_shape_layer(
        ap_mask,
        APERTURE_SHADOW_COLOR,
        dy_px=0.01 * ap_shadow_ref,
        sigma_px=0.008 * ap_shadow_ref,  # blur 0.016*S -> sigma 0.008*S
        size=size,
    )

    if foreground_only:
        canvas = np.zeros((size, size, 4), dtype=np.float32)
        canvas = alpha_over(canvas, ap_shadow)
        canvas = alpha_over(canvas, ap_layer)
    else:
        canvas = np.zeros((size, size, 4), dtype=np.float32)

        if full_bleed:
            bg = build_blue_background(size, float(size), center)
            canvas = bg
            canvas = alpha_over(canvas, ap_shadow)
            canvas = alpha_over(canvas, ap_layer)
        else:
            sdf = squircle_sdf(px, py, entity_s * 0.5, n=5.0)
            sq_mask = smooth_clamp(0.5 - sdf)

            # Outer shadows (expressed relative to 1024 master canvas)
            for dy_1024, blur_1024, col in shadows:
                sh = blurred_shape_layer(
                    sq_mask,
                    col,
                    dy_px=dy_1024 * scale_ref,
                    sigma_px=(blur_1024 * 0.5) * scale_ref,
                    size=size,
                )
                canvas = alpha_over(canvas, sh)

            # Clipped Squircle body
            body = build_blue_background(size, entity_s, center)
            body = alpha_over(body, ap_shadow)
            body = alpha_over(body, ap_layer)

            # Inner specular rim: inset 0.6%*S, width 1.2%*S, 135° topLeft->bottomRight
            rim_inset = 0.006 * entity_s
            rim_w = 0.012 * entity_s
            rim_center_d = sdf + rim_inset + rim_w * 0.5
            rim_a = smooth_clamp(0.5 - (np.abs(rim_center_d) - rim_w * 0.5))
            u135 = ((px + entity_s * 0.5) + (py + entity_s * 0.5)) / (2.0 * entity_s)
            rim_col = linear_gradient_rgba(u135, RIM_STOPS)
            rim_col[..., 3] *= rim_a
            body = alpha_over(body, rim_col)

            # Outer hairline dark blue outline: 0.25%*S inside the outermost boundary
            out_w = max(0.0025 * entity_s, 1.0)
            out_center_d = sdf + out_w * 0.5
            out_a = smooth_clamp(0.5 - (np.abs(out_center_d) - out_w * 0.5))
            out_layer = np.zeros((size, size, 4), dtype=np.float32)
            out_layer[..., :3] = OUTER_OUTLINE_COLOR[:3]
            out_layer[..., 3] = OUTER_OUTLINE_COLOR[3] * out_a
            body = alpha_over(body, out_layer)

            # Clip body to squircle AA mask
            body[..., 3] *= sq_mask
            canvas = alpha_over(canvas, body)

    arr = np.clip(canvas * 255.0 + 0.5, 0, 255).astype(np.uint8)
    img = Image.fromarray(arr, mode="RGBA")
    if ss > 1:
        img = img.resize((output_size, output_size), Image.Resampling.LANCZOS)
    if opaque:
        rgb = Image.new("RGB", img.size, (0, 108, 230))
        rgb.paste(img, mask=img.split()[3])
        return rgb
    return img


def render_background_only(output_size: int) -> Image.Image:
    ss = 2
    size = output_size * ss
    bg = build_blue_background(size, float(size), size * 0.5)
    arr = np.clip(bg[..., :3] * 255.0 + 0.5, 0, 255).astype(np.uint8)
    img = Image.fromarray(arr, mode="RGB")
    return img.resize((output_size, output_size), Image.Resampling.LANCZOS)


def save_multi_frame_ico(frames: List[Image.Image], path: Path) -> None:
    """Write a lossless PNG-compressed multi-resolution ICO file."""
    blobs: List[bytes] = []
    for img in frames:
        buf = io.BytesIO()
        img.save(buf, format="PNG")
        blobs.append(buf.getvalue())

    header = struct.pack("<HHH", 0, 1, len(frames))
    offset = 6 + 16 * len(frames)
    entries = bytearray()
    for img, blob in zip(frames, blobs):
        w, h = img.size
        bw = 0 if w >= 256 else w
        bh = 0 if h >= 256 else h
        entries.extend(
            struct.pack("<BBBBHHII", bw, bh, 0, 0, 1, 32, len(blob), offset)
        )
        offset += len(blob)

    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("wb") as f:
        f.write(header)
        f.write(entries)
        for blob in blobs:
            f.write(blob)


def generate_macos() -> None:
    base = ROOT / "macos/Runner/Assets.xcassets/AppIcon.appiconset"
    shadows = [
        (24.0, 40.0, MAC_PRIMARY_SHADOW_COLOR),
        (6.0, 12.0, MAC_CONTACT_SHADOW_COLOR),
    ]
    for s in (16, 32, 64, 128, 256, 512, 1024):
        img = render_icon(
            s,
            entity_ratio=824.0 / 1024.0,
            full_bleed=False,
            opaque=False,
            shadows=shadows,
        )
        out = base / f"app_icon_{s}.png"
        img.save(out, format="PNG", optimize=True)
        print(f"  macOS {out.name}: {img.size} {img.mode}")


def generate_ios() -> None:
    base = ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
    contents = json.loads((base / "Contents.json").read_text())
    targets = {}
    for entry in contents["images"]:
        fn = entry["filename"]
        w_pt = float(entry["size"].split("x")[0])
        scale = float(entry["scale"].rstrip("x"))
        px = int(round(w_pt * scale))
        targets[fn] = px

    for fn, px in sorted(targets.items(), key=lambda kv: (kv[1], kv[0])):
        img = render_icon(
            px,
            entity_ratio=1.0,
            full_bleed=True,
            opaque=True,  # App Store strictly requires NO alpha channel
            aperture_radius_ratio=288.0 / 1024.0,
        )
        out = base / fn
        img.save(out, format="PNG", optimize=True)
        print(f"  iOS   {fn}: {img.size} {img.mode}")


def generate_windows() -> None:
    out = ROOT / "windows/runner/resources/app_icon.ico"
    shadows = [(8.0, 18.0, WIN_SHADOW_COLOR)]
    sizes = [16, 24, 32, 48, 64, 128, 256]
    frames = [
        render_icon(
            s,
            entity_ratio=920.0 / 1024.0,
            full_bleed=False,
            opaque=False,
            shadows=shadows,
        )
        for s in sizes
    ]
    save_multi_frame_ico(frames, out)
    print(f"  Win   {out.name}: {len(frames)} frames {sizes}")


def generate_android() -> None:
    res = ROOT / "android/app/src/main/res"
    densities = {
        "mipmap-mdpi": 48,
        "mipmap-hdpi": 72,
        "mipmap-xhdpi": 96,
        "mipmap-xxhdpi": 144,
        "mipmap-xxxhdpi": 192,
    }
    shadows = [(8.0, 18.0, WIN_SHADOW_COLOR)]
    for folder, px in densities.items():
        img = render_icon(
            px,
            entity_ratio=900.0 / 1024.0,
            full_bleed=False,
            opaque=False,
            shadows=shadows,
        )
        out = res / folder / "ic_launcher.png"
        out.parent.mkdir(parents=True, exist_ok=True)
        img.save(out, format="PNG", optimize=True)
        print(f"  Android {folder}/ic_launcher.png: {img.size} {img.mode}")

    # Adaptive icon (API 26+): full-bleed background + safe-zone foreground (R=220/1024)
    nodpi = res / "drawable-nodpi"
    nodpi.mkdir(parents=True, exist_ok=True)
    bg = render_background_only(432)
    bg_path = nodpi / "ic_launcher_background.png"
    bg.save(bg_path, format="PNG", optimize=True)
    print(f"  Android drawable-nodpi/ic_launcher_background.png: {bg.size} {bg.mode}")

    fg = render_icon(
        432,
        entity_ratio=1.0,
        full_bleed=True,
        opaque=False,
        aperture_radius_ratio=220.0 / 1024.0,
        foreground_only=True,
    )
    fg_path = nodpi / "ic_launcher_foreground.png"
    fg.save(fg_path, format="PNG", optimize=True)
    print(f"  Android drawable-nodpi/ic_launcher_foreground.png: {fg.size} {fg.mode}")

    anydpi = res / "mipmap-anydpi-v26"
    anydpi.mkdir(parents=True, exist_ok=True)
    xml_path = anydpi / "ic_launcher.xml"
    xml_path.write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@drawable/ic_launcher_background" />\n'
        '    <foreground android:drawable="@drawable/ic_launcher_foreground" />\n'
        '</adaptive-icon>\n',
        encoding="utf-8",
    )
    print(f"  Android mipmap-anydpi-v26/ic_launcher.xml updated")


def generate_web() -> None:
    shadows = [(8.0, 18.0, WIN_SHADOW_COLOR)]
    fav = render_icon(
        32,
        entity_ratio=940.0 / 1024.0,
        full_bleed=False,
        opaque=False,
        shadows=shadows,
    )
    fav.save(ROOT / "web/favicon.png", format="PNG", optimize=True)
    print(f"  Web   favicon.png: {fav.size} {fav.mode}")

    for s in (192, 512):
        normal = render_icon(
            s,
            entity_ratio=940.0 / 1024.0,
            full_bleed=False,
            opaque=False,
            shadows=shadows,
        )
        normal.save(ROOT / f"web/icons/Icon-{s}.png", format="PNG", optimize=True)
        print(f"  Web   icons/Icon-{s}.png: {normal.size} {normal.mode}")

        maskable = render_icon(
            s,
            entity_ratio=1.0,
            full_bleed=True,
            opaque=True,
            aperture_radius_ratio=232.0 / 1024.0,
        )
        maskable.save(
            ROOT / f"web/icons/Icon-maskable-{s}.png", format="PNG", optimize=True
        )
        print(f"  Web   icons/Icon-maskable-{s}.png: {maskable.size} {maskable.mode}")


def main() -> None:
    print("Generating FilmVault App Icons (ApertureLogo blue master)...")
    generate_macos()
    generate_ios()
    generate_windows()
    generate_android()
    generate_web()
    print("Done.")


if __name__ == "__main__":
    main()
