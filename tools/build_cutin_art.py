"""Authentic In-Game Unit Cut-In Banner Compositor (GHOSTBAND).

Composites the ACTUAL in-game 2D unit sprites (assets/sprites/units/unit_*_p1.png)
onto crisp 2XKO halftone comic speedline banners (960x420 RGBA) -- ZERO external
or AI-generated art so cut-ins match the exact on-board models 100%.
"""

import math
import os
import shutil
import numpy as np
from PIL import Image, ImageDraw

ROOT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
UNITS_DIR = os.path.join(ROOT_DIR, "assets", "sprites", "units")
OUT_DIR = os.path.join(ROOT_DIR, "assets", "cutins")

W, H = 960, 420
INK = (10, 13, 19, 255)
FLASH = (255, 248, 224, 255)

SPECS = [
    ("cutin_cmd_scan", "cmd_01", (46, 196, 182), (18, 42, 54), (242, 183, 5)),
    ("cutin_cmd_cloak", "cmd_01", (46, 196, 182), (14, 48, 56), (76, 201, 240)),
    ("cutin_ast_01", "ast_01", (230, 57, 70), (54, 18, 24), (244, 140, 48)),
    ("cutin_ast_02", "ast_02", (230, 57, 70), (48, 14, 22), (242, 183, 5)),
    ("cutin_ast_03", "ast_03", (230, 57, 70), (36, 24, 34), (248, 250, 252)),
    ("cutin_def_01", "def_01", (76, 201, 240), (16, 40, 62), (242, 183, 5)),
    ("cutin_def_02", "def_02", (99, 102, 241), (22, 26, 62), (76, 201, 240)),
    ("cutin_def_03", "def_03", (242, 183, 5), (34, 34, 44), (76, 201, 240)),
    ("cutin_sup_01", "sup_01", (110, 148, 96), (26, 38, 28), (230, 57, 70)),
    ("cutin_sup_02", "sup_02", (46, 196, 182), (16, 46, 42), (124, 224, 124)),
    ("cutin_sup_03", "sup_03", (46, 196, 182), (20, 36, 48), (242, 183, 5)),
    ("cutin_reg_02", "reg_02", (32, 208, 136), (16, 48, 38), (248, 250, 252)),
    ("cutin_rcn_01", "rcn_01", (76, 201, 240), (16, 38, 52), (242, 183, 5)),
    ("cutin_rcn_02", "rcn_02", (76, 201, 240), (16, 34, 56), (184, 242, 255)),
    ("cutin_rcn_03", "rcn_03", (236, 72, 153), (44, 16, 40), (242, 183, 5)),
    ("cutin_crd_emp", "", (76, 201, 240), (18, 24, 62), (129, 140, 248)),
    ("cutin_crd_airstrike", "", (230, 57, 70), (54, 16, 22), (244, 120, 40)),
]


def _make_banner(unit_slug, main_rgb, dark_rgb, acc_rgb):
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    dx = (xx - W * 0.52) / (W * 0.65)
    dy = (yy - H * 0.48) / (H * 0.85)
    t = np.clip(1.0 - np.sqrt(dx * dx + dy * dy) * 0.82, 0.0, 1.0) ** 1.2

    bg = np.zeros((H, W, 4), dtype=np.uint8)
    for c in range(3):
        bg[:, :, c] = np.clip(dark_rgb[c] * (1.0 - t * 0.65) + main_rgb[c] * (t * 0.65), 0, 255).astype(np.uint8)
    bg[:, :, 3] = 255

    # Comic Ben-Day halftone shadow dots
    rad = math.radians(22.0)
    u = xx * math.cos(rad) + yy * math.sin(rad)
    v = -xx * math.sin(rad) + yy * math.cos(rad)
    sp = 12.0
    fu = (u % sp) - sp * 0.5
    fv = (v % sp) - sp * 0.5
    dots = (fu * fu + fv * fv) <= (sp * (0.32 - 0.16 * t)) ** 2
    for c in range(3):
        bg[dots, c] = np.clip(bg[dots, c] * 0.68 + main_rgb[c] * 0.32, 0, 255).astype(np.uint8)

    # Diagonal kinetic slash streaks
    diag = (yy + xx * 0.18) % 44.0
    streak = (diag < 3.5) & (t > 0.25)
    for c in range(3):
        bg[streak, c] = np.clip(bg[streak, c] * 0.72 + acc_rgb[c] * 0.28, 0, 255).astype(np.uint8)

    canvas = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    outer = [(0, 34), (W - 8, 0), (W, H - 34), (8, H)]
    inner = [(10, 44), (W - 16, 10), (W - 10, H - 44), (16, H - 10)]
    d = ImageDraw.Draw(canvas)
    d.polygon(outer, fill=INK)

    mask = Image.new("L", (W, H), 0)
    ImageDraw.Draw(mask).polygon(inner, fill=255)
    bg_img = Image.fromarray(bg, mode="RGBA")
    bg_img.putalpha(mask)
    canvas.alpha_composite(bg_img)

    # Composite the REAL in-game unit sprite cleanly if applicable
    if unit_slug:
        sp_path = os.path.join(UNITS_DIR, f"unit_{unit_slug}_p1.png")
        if os.path.exists(sp_path):
            sp = Image.open(sp_path).convert("RGBA")
            sp_big = sp.resize((340, 340), resample=Image.LANCZOS)
            canvas.alpha_composite(sp_big, dest=(int(W * 0.5 - 170), int(H * 0.5 - 170)))

    d = ImageDraw.Draw(canvas)
    d.line([(10, 44), (W - 16, 10)], fill=FLASH, width=5)
    d.line([(16, H - 10), (W - 10, H - 44)], fill=acc_rgb + (255,), width=7)
    return canvas


def build_all():
    os.makedirs(OUT_DIR, exist_ok=True)
    files = []
    for key, unit_slug, main_rgb, dark_rgb, acc_rgb in SPECS:
        img = _make_banner(unit_slug, main_rgb, dark_rgb, acc_rgb)
        p = os.path.join(OUT_DIR, f"{key}.png")
        img.save(p)
        files.append(p)
    compat_src = os.path.join(OUT_DIR, "cutin_sup_02.png")
    compat_dst = os.path.join(OUT_DIR, "cutin_support.png")
    shutil.copyfile(compat_src, compat_dst)
    files.append(compat_dst)
    return files


if __name__ == "__main__":
    out = build_all()
    print(f"[build_cutin_art] Built {len(out)} authentic in-game unit cut-in banners in {OUT_DIR}")
