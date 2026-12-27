"""Procedural matte PBR texture generator for GHOSTBAND.

Generates albedo, roughness, and tangent-space normal maps (.png) into
assets/textures/ using numpy and Pillow.
Enforces Cold War matte roughness values (0.72-0.92 for non-metals).
"""

import os
import numpy as np
from PIL import Image, ImageDraw

OUT_DIR = os.path.join(
    os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
    "assets",
    "textures",
)


def _fbm(h, w, seed=1, octaves=4):
    rng = np.random.default_rng(seed)
    acc = np.zeros((h, w), dtype=np.float32)
    amp = 1.0
    norm = 0.0
    for oct_idx in range(octaves):
        scale = 2 ** (oct_idx + 2)
        gh = max(2, h // scale)
        gw = max(2, w // scale)
        grid = rng.random((gh, gw), dtype=np.float32)
        img = Image.fromarray((grid * 255).astype(np.uint8), mode="L")
        up = img.resize((w, h), resample=Image.BICUBIC)
        acc += (np.asarray(up, dtype=np.float32) / 255.0) * amp
        norm += amp
        amp *= 0.5
    return acc / max(norm, 1e-6)


def _height_to_normal(height, strength=2.2):
    dy = np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)
    dx = np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)
    nx = -dx * strength
    ny = -dy * strength
    nz = np.ones_like(height)
    length = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-8
    nx /= length
    ny /= length
    nz /= length
    rgb = np.stack([(nx * 0.5 + 0.5), (ny * 0.5 + 0.5), (nz * 0.5 + 0.5)], axis=-1)
    return np.clip(rgb * 255.0, 0, 255).astype(np.uint8)


def _save_rgb(arr, name):
    path = os.path.join(OUT_DIR, name)
    Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), mode="RGB").save(path)
    return path


def _save_gray(arr, name):
    path = os.path.join(OUT_DIR, name)
    Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), mode="L").save(path)
    return path


def build_board_felt(size=1024):
    """Tactical 8x8 map surface with muted contour lines, felt grain, and grid."""
    noise = _fbm(size, size, seed=101, octaves=5)
    fine = _fbm(size, size, seed=102, octaves=2)
    base = np.zeros((size, size, 3), dtype=np.float32)
    base[..., 0] = 36 + noise * 14 + fine * 6
    base[..., 1] = 48 + noise * 16 + fine * 7
    base[..., 2] = 41 + noise * 13 + fine * 6

    # Subtle topographic contour bands
    contour_field = _fbm(size, size, seed=103, octaves=3)
    bands = np.abs(np.sin(contour_field * np.pi * 10.0))
    contour_mask = (bands < 0.08).astype(np.float32)
    base[..., 0] += contour_mask * 12
    base[..., 1] += contour_mask * 15
    base[..., 2] += contour_mask * 11

    # Subtle grime around wall cells (3,4),(4,3),(4,1),(3,6) and relay cells (3,1),(4,6)
    grime = np.zeros((size, size), dtype=np.float32)
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    for wr, wc, rad, strength in [
        (3, 4, 0.72, 0.22),
        (4, 3, 0.72, 0.22),
        (4, 1, 0.72, 0.22),
        (3, 6, 0.72, 0.22),
        (3, 1, 0.65, 0.14),
        (4, 6, 0.65, 0.14),
    ]:
        cx = (wc + 0.5) * (size / 8.0)
        cy = (wr + 0.5) * (size / 8.0)
        dist = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2) / (rad * (size / 8.0))
        grime += np.clip(1.0 - dist, 0.0, 1.0) ** 2 * strength
    grime = np.clip(grime, 0.0, 0.35)
    base *= (1.0 - grime[..., None])

    img = Image.fromarray(np.clip(base, 0, 255).astype(np.uint8), mode="RGB")
    draw = ImageDraw.Draw(img)
    cell = size // 8
    for i in range(9):
        p = min(size - 1, i * cell)
        draw.line([(p, 0), (p, size)], fill=(62, 76, 66), width=3)
        draw.line([(0, p), (size, p)], fill=(62, 76, 66), width=3)
    # Center cross ticks inside each cell
    for r in range(8):
        for c in range(8):
            cx = c * cell + cell // 2
            cy = r * cell + cell // 2
            draw.line([(cx - 6, cy), (cx + 6, cy)], fill=(54, 68, 58), width=1)
            draw.line([(cx, cy - 6), (cx, cy + 6)], fill=(54, 68, 58), width=1)
    # Subtle coordinate corner marks
    for r in range(8):
        for c in range(8):
            x0 = c * cell + 6
            y0 = r * cell + 6
            draw.line([(x0, y0), (x0 + 8, y0)], fill=(70, 84, 73), width=1)
            draw.line([(x0, y0), (x0, y0 + 8)], fill=(70, 84, 73), width=1)

    albedo_arr = np.asarray(img, dtype=np.float32)
    rough = (0.86 + fine * 0.06) * 255.0
    height = noise * 0.55 + fine * 0.45 - contour_mask * 0.12
    return [
        _save_rgb(albedo_arr, "board_felt_albedo.png"),
        _save_gray(rough, "board_felt_roughness.png"),
        _save_rgb(_height_to_normal(height, strength=1.4), "board_felt_normal.png"),
    ]


def build_dark_steel(size=512):
    """Parkerized matte dark steel with subtle brushed streaks."""
    rng = np.random.default_rng(201)
    streak = rng.random((size, 1), dtype=np.float32)
    streak = np.repeat(streak, size, axis=1)
    n1 = _fbm(size, size, seed=202, octaves=4)
    mix = 0.65 * n1 + 0.35 * streak
    albedo = np.zeros((size, size, 3), dtype=np.float32)
    albedo[..., 0] = 48 + mix * 22
    albedo[..., 1] = 52 + mix * 22
    albedo[..., 2] = 50 + mix * 20
    rough = (0.58 + n1 * 0.18) * 255.0
    return [
        _save_rgb(albedo, "dark_steel_albedo.png"),
        _save_gray(rough, "dark_steel_roughness.png"),
        _save_rgb(_height_to_normal(mix, strength=1.8), "dark_steel_normal.png"),
    ]


def build_concrete_bunker(size=512):
    """Weathered matte concrete for wall pillars."""
    n1 = _fbm(size, size, seed=301, octaves=5)
    n2 = _fbm(size, size, seed=302, octaves=2)
    albedo = np.zeros((size, size, 3), dtype=np.float32)
    albedo[..., 0] = 84 + n1 * 28 + n2 * 10
    albedo[..., 1] = 88 + n1 * 28 + n2 * 10
    albedo[..., 2] = 80 + n1 * 24 + n2 * 9
    rough = (0.84 + n2 * 0.08) * 255.0
    return [
        _save_rgb(albedo, "concrete_bunker_albedo.png"),
        _save_gray(rough, "concrete_bunker_roughness.png"),
        _save_rgb(_height_to_normal(n1 * 0.7 + n2 * 0.3, strength=3.2), "concrete_bunker_normal.png"),
    ]


def build_oak_frame(size=512):
    """Aged war-room oak wood grain."""
    y = np.linspace(0, 1, size, dtype=np.float32)[:, None]
    n = _fbm(size, size, seed=401, octaves=4)
    grain = 0.5 + 0.5 * np.sin((y * 28.0 + n * 4.5) * np.pi)
    albedo = np.zeros((size, size, 3), dtype=np.float32)
    albedo[..., 0] = 56 + grain * 28
    albedo[..., 1] = 42 + grain * 20
    albedo[..., 2] = 28 + grain * 14
    rough = (0.76 + (1.0 - grain) * 0.12) * 255.0
    return [
        _save_rgb(albedo, "oak_frame_albedo.png"),
        _save_gray(rough, "oak_frame_roughness.png"),
        _save_rgb(_height_to_normal(grain * 0.6 + n * 0.4, strength=1.8), "oak_frame_normal.png"),
    ]


def build_faction_trim(name, base_rgb, accent_rgb, seed, size=512):
    """Matte painted cast-resin/armor finish for P1 NATO olive and P2 OpFor slate."""
    n1 = _fbm(size, size, seed=seed, octaves=4)
    n2 = _fbm(size, size, seed=seed + 1, octaves=2)
    albedo = np.zeros((size, size, 3), dtype=np.float32)
    for ch in range(3):
        albedo[..., ch] = base_rgb[ch] + (n1 - 0.5) * 22 + (n2 - 0.5) * 10
    # Subtle wear edge band near top/bottom for tactical trim strips
    img = Image.fromarray(np.clip(albedo, 0, 255).astype(np.uint8), mode="RGB")
    draw = ImageDraw.Draw(img)
    draw.rectangle([0, size - 44, size, size - 18], fill=tuple(accent_rgb))
    albedo_arr = np.asarray(img, dtype=np.float32)
    rough = (0.76 + n2 * 0.14) * 255.0
    return [
        _save_rgb(albedo_arr, f"{name}_albedo.png"),
        _save_gray(rough, f"{name}_roughness.png"),
        _save_rgb(_height_to_normal(n1 * 0.5 + n2 * 0.5, strength=1.5), f"{name}_normal.png"),
    ]


def build_all():
    os.makedirs(OUT_DIR, exist_ok=True)
    files = []
    files.extend(build_board_felt())
    files.extend(build_dark_steel())
    files.extend(build_concrete_bunker())
    files.extend(build_oak_frame())
    files.extend(build_faction_trim("faction_p1_nato", (88, 99, 75), (162, 140, 84), seed=501))
    files.extend(build_faction_trim("faction_p2_opfor", (73, 80, 84), (140, 59, 50), seed=601))
    return files


if __name__ == "__main__":
    out = build_all()
    print(f"[build_textures] Generated {len(out)} PBR PNG textures in {OUT_DIR}")
