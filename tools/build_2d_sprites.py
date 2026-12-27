"""2XKO hand-drawn graphic-novel 2D/2.5D sprite generator for GHOSTBAND V3.

Uses Pillow + NumPy with 2x supersampling downsampled via Image.LANCZOS.
Every sprite features bold tapered black ink outlines (#0B0E14), hard 2-tone
cel shading, procedural Ben-Day halftone dot screens, angular graphic
silhouettes, and crisp off-white rim slash highlights.

Outputs into:
  - assets/sprites/units/      (34 standees: 17 x p1 + 17 x p2, 256x256 RGBA)
  - assets/sprites/portraits/  (17 comic portraits, 256x256 RGBA)
  - assets/sprites/terrain/    (7 terrain/prop sprites)
  - assets/sprites/vfx/        (8 comic VFX decals)
"""

import math
import os
import numpy as np
from PIL import Image, ImageDraw

ROOT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
UNITS_DIR = os.path.join(ROOT_DIR, "assets", "sprites", "units")
PORTRAITS_DIR = os.path.join(ROOT_DIR, "assets", "sprites", "portraits")
TERRAIN_DIR = os.path.join(ROOT_DIR, "assets", "sprites", "terrain")
VFX_DIR = os.path.join(ROOT_DIR, "assets", "sprites", "vfx")

# 2XKO Graphic-Novel Palette
INK = (11, 14, 20, 255)
INK_SHADOW = (11, 14, 20, 150)
BG_CHARCOAL = (19, 25, 34, 255)
TILE_DARK = (29, 38, 51, 255)
TILE_LIGHT = (36, 48, 66, 255)
GRID_INK = (54, 71, 94, 255)

P1_PAL = {
    "main": (46, 196, 182, 255),     # #2EC4B6 teal
    "shadow": (22, 107, 99, 255),    # #166B63 cel shadow
    "accent": (242, 183, 5, 255),    # #F2B705 gold
    "rim": (255, 246, 214, 255),     # #FFF6D6 flash rim
    "metal": (48, 62, 78, 255),
    "metal_hi": (88, 110, 132, 255),
    "visor": (76, 201, 240, 255),    # #4CC9F0
}
P2_PAL = {
    "main": (230, 57, 70, 255),      # #E63946 crimson
    "shadow": (122, 22, 32, 255),    # #7A1620 cel shadow
    "accent": (241, 239, 233, 255),  # #F1EFE9 ivory
    "rim": (255, 246, 214, 255),
    "metal": (42, 46, 56, 255),
    "metal_hi": (82, 88, 104, 255),
    "visor": (244, 162, 97, 255),    # #F4A261
}

DIV_COLORS = {
    "cmd": (242, 183, 5, 255),
    "reg": (46, 196, 182, 255),
    "ast": (230, 57, 70, 255),
    "def": (76, 201, 240, 255),
    "sup": (244, 162, 97, 255),
    "rcn": (114, 239, 221, 255),
}

UNIT_IDS = [
    "cmd_01",
    "reg_01", "reg_02", "reg_03", "reg_04", "reg_05",
    "ast_01", "ast_02", "ast_03", "ast_04",
    "def_01", "def_02", "def_03", "def_04",
    "sup_01", "sup_02", "sup_03", "sup_04",
    "rcn_01", "rcn_02", "rcn_03", "rcn_04",
]


# ---------------------------------------------------------------------------
# Comic Ink & Halftone Helpers
# ---------------------------------------------------------------------------
def make_halftone_mask(w, h, spacing=12, angle_deg=30.0, radius_scale=0.30):
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    rad = math.radians(angle_deg)
    ca, sa = math.cos(rad), math.sin(rad)
    u = xx * ca + yy * sa
    v = -xx * sa + yy * ca
    fu = (u % spacing) - spacing * 0.5
    fv = (v % spacing) - spacing * 0.5
    dist = np.sqrt(fu * fu + fv * fv)
    r = spacing * radius_scale
    return (dist <= r).astype(np.uint8) * 255


def apply_halftone_tint(img, color_rgba, spacing=12, angle_deg=30.0, radius_scale=0.28, mask_img=None):
    w, h = img.size
    ht = make_halftone_mask(w, h, spacing=spacing, angle_deg=angle_deg, radius_scale=radius_scale)
    if mask_img is not None:
        m_arr = np.asarray(mask_img.convert("L"), dtype=np.uint16)
        ht = ((ht.astype(np.uint16) * m_arr) // 255).astype(np.uint8)
    overlay = Image.new("RGBA", (w, h), color_rgba)
    alpha = Image.fromarray(ht, mode="L")
    # Multiply by color alpha
    a_arr = (np.asarray(alpha, dtype=np.float32) * (color_rgba[3] / 255.0)).astype(np.uint8)
    overlay.putalpha(Image.fromarray(a_arr, mode="L"))
    img.alpha_composite(overlay)


def draw_ink_poly(draw, pts, fill, outline=INK, width=10, rim_indices=None, rim_col=(255, 246, 214, 255)):
    draw.polygon(pts, fill=fill)
    if outline and width > 0:
        draw.line(list(pts) + [pts[0]], fill=outline, width=width, joint="curve")
    if rim_indices:
        for i in rim_indices:
            p0 = pts[i % len(pts)]
            p1 = pts[(i + 1) % len(pts)]
            draw.line([p0, p1], fill=rim_col, width=max(3, width // 2))


def draw_cel_block(draw, pts, main_col, shadow_col, ink_w=10, shadow_frac=0.42):
    """Draws an angular polygon with hard diagonal 2-tone cel shadow + ink outline."""
    draw.polygon(pts, fill=main_col)
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    x0, x1 = min(xs), max(xs)
    y0, y1 = min(ys), max(ys)
    # Clipped diagonal shadow band on lower-right side
    layer = Image.new("RGBA", (int(x1 + 20), int(y1 + 20)), (0, 0, 0, 0))
    # Build polygon mask via ImageDraw on same image coordinate space
    cx = x0 + (x1 - x0) * (1.0 - shadow_frac)
    cy = y0 + (y1 - y0) * shadow_frac
    shadow_pts = [(cx - 10, y1 + 10), (x1 + 10, cy - 10), (x1 + 10, y1 + 10)]
    mask_poly = Image.new("L", (int(x1 + 20), int(y1 + 20)), 0)
    md = ImageDraw.Draw(mask_poly)
    md.polygon(pts, fill=255)
    ld = ImageDraw.Draw(layer)
    ld.polygon(shadow_pts, fill=shadow_col)
    # Note: composite directly using draw._image if available
    base_img = draw._image
    if base_img.size[0] >= layer.size[0] and base_img.size[1] >= layer.size[1]:
        clipped = Image.new("RGBA", layer.size, (0, 0, 0, 0))
        clipped.paste(layer, (0, 0), mask_poly)
        base_img.alpha_composite(clipped, (0, 0))
    draw.line(list(pts) + [pts[0]], fill=INK, width=ink_w, joint="curve")


def draw_plinth(draw, cx, cy, pal, ink_w=10):
    """2.5D slanted hexagonal tactical plinth + angled black-ink cast shadow."""
    # Cast shadow extending lower-right
    sh_pts = [
        (cx - 130, cy + 16), (cx + 185, cy + 6), (cx + 210, cy + 52),
        (cx + 105, cy + 92), (cx - 110, cy + 72),
    ]
    draw.polygon(sh_pts, fill=(11, 14, 20, 125))
    # Side skirt
    side_pts = [
        (cx - 148, cy - 4), (cx - 86, cy + 44), (cx + 86, cy + 44),
        (cx + 148, cy - 4), (cx + 148, cy + 28), (cx + 86, cy + 74),
        (cx - 86, cy + 74), (cx - 148, cy + 28),
    ]
    draw_ink_poly(draw, side_pts, pal["metal"], INK, ink_w)
    # Top hex face
    top_pts = [
        (cx - 148, cy - 4), (cx - 84, cy - 48), (cx + 84, cy - 48),
        (cx + 148, cy - 4), (cx + 84, cy + 44), (cx - 84, cy + 44),
    ]
    draw_ink_poly(draw, top_pts, pal["metal_hi"], INK, ink_w)
    # Inner faction ring stripe
    in_pts = [
        (cx - 116, cy - 4), (cx - 66, cy - 34), (cx + 66, cy - 34),
        (cx + 116, cy - 4), (cx + 66, cy + 30), (cx - 66, cy + 30),
    ]
    draw_ink_poly(draw, in_pts, pal["shadow"], INK, max(4, ink_w // 2))
    # Front directional chevron
    chev = [(cx - 38, cy + 24), (cx, cy + 42), (cx + 38, cy + 24), (cx + 22, cy + 16), (cx, cy + 28), (cx - 22, cy + 16)]
    draw_ink_poly(draw, chev, pal["accent"], INK, max(4, ink_w // 2))


def draw_torso_head(draw, cx, base_y, pal, width=108, height=130, ink_w=10, heavy=False):
    hw = width // 2
    pad = 16 if heavy else 0
    torso = [
        (cx - hw - pad, base_y - height + 26),
        (cx + hw + pad, base_y - height + 26),
        (cx + hw - 8, base_y),
        (cx - hw + 8, base_y),
    ]
    draw_cel_block(draw, torso, pal["main"], pal["shadow"], ink_w)
    # Chest armor strap
    draw_ink_poly(draw, [(cx - hw + 12, base_y - height + 54), (cx + hw - 12, base_y - height + 54),
                         (cx + hw - 16, base_y - height + 82), (cx - hw + 16, base_y - height + 82)],
                  pal["metal"], INK, max(4, ink_w // 2))
    # Helmet/head
    hy = base_y - height - 28
    helm = [
        (cx - 46, hy + 52), (cx - 42, hy + 8), (cx - 12, hy - 14),
        (cx + 24, hy - 10), (cx + 46, hy + 18), (cx + 40, hy + 56),
    ]
    draw_cel_block(draw, helm, pal["main"], pal["shadow"], ink_w)
    # Sharp angular visor slash
    visor = [(cx - 26, hy + 20), (cx + 36, hy + 16), (cx + 32, hy + 36), (cx - 20, hy + 40)]
    draw_ink_poly(draw, visor, pal["visor"], INK, max(4, ink_w // 2))
    draw.line([(cx - 14, hy + 25), (cx + 24, hy + 22)], fill=pal["rim"], width=5)


def draw_unit_art(img, uid, pal, is_portrait=False):
    d = ImageDraw.Draw(img)
    cx = 256
    base_y = 408 if not is_portrait else 486
    ink_w = 10

    if not is_portrait:
        draw_plinth(d, cx, 396, pal, ink_w)

    if uid == "cmd_01":
        # Armored command pedestal + twin tall whip masts + golden chevron
        d.line([(cx - 64, base_y - 160), (cx - 108, 48)], fill=INK, width=18)
        d.line([(cx - 64, base_y - 160), (cx - 108, 48)], fill=pal["metal_hi"], width=8)
        d.line([(cx + 64, base_y - 160), (cx + 104, 42)], fill=INK, width=18)
        d.line([(cx + 64, base_y - 160), (cx + 104, 42)], fill=pal["metal_hi"], width=8)
        draw_ink_poly(d, [(cx - 122, 34), (cx - 94, 34), (cx - 94, 64), (cx - 122, 64)], pal["accent"], INK, 7)
        draw_ink_poly(d, [(cx + 90, 28), (cx + 118, 28), (cx + 118, 58), (cx + 90, 58)], pal["accent"], INK, 7)
        draw_torso_head(d, cx, base_y - 24, pal, width=152, height=138, ink_w=ink_w, heavy=True)
        chev = [(cx - 62, base_y - 196), (cx, base_y - 228), (cx + 62, base_y - 196),
                (cx + 42, base_y - 180), (cx, base_y - 202), (cx - 42, base_y - 180)]
        draw_ink_poly(d, chev, pal["accent"], INK, 8)
    elif uid == "reg_01":
        # Jammer Trooper: EW backpack + twin helical coils
        draw_cel_block(d, [(cx - 96, base_y - 188), (cx - 24, base_y - 188), (cx - 24, base_y - 36), (cx - 96, base_y - 36)],
                       pal["metal"], pal["shadow"], ink_w)
        for ox in (-78, -46):
            d.line([(cx + ox, base_y - 188), (cx + ox, 78)], fill=INK, width=16)
            d.line([(cx + ox, base_y - 188), (cx + ox, 78)], fill=pal["visor"], width=7)
            for ry in (110, 146, 182):
                draw_ink_poly(d, [(cx + ox - 20, ry - 8), (cx + ox + 20, ry - 8), (cx + ox + 20, ry + 8), (cx + ox - 20, ry + 8)],
                              pal["accent"], INK, 5)
        draw_torso_head(d, cx + 18, base_y - 20, pal, width=116, height=132, ink_w=ink_w)
    elif uid == "reg_02":
        # Field Medic: oversized white/cross med-pack
        draw_cel_block(d, [(cx - 112, base_y - 196), (cx + 4, base_y - 196), (cx + 4, base_y - 40), (cx - 112, base_y - 40)],
                       (241, 239, 233, 255), (195, 192, 182, 255), ink_w)
        draw_ink_poly(d, [(cx - 66, base_y - 166), (cx - 42, base_y - 166), (cx - 42, base_y - 84), (cx - 66, base_y - 84)],
                      (230, 57, 70, 255), INK, 6)
        draw_ink_poly(d, [(cx - 94, base_y - 138), (cx - 14, base_y - 138), (cx - 14, base_y - 112), (cx - 94, base_y - 112)],
                      (230, 57, 70, 255), INK, 6)
        draw_torso_head(d, cx + 26, base_y - 16, pal, width=112, height=132, ink_w=ink_w)
    elif uid == "reg_03":
        # Ballistic Shield: tall angled riot shield slab
        draw_torso_head(d, cx - 28, base_y - 20, pal, width=110, height=130, ink_w=ink_w)
        shield = [(cx - 12, base_y - 246), (cx + 128, base_y - 220), (cx + 114, base_y - 6), (cx - 26, base_y - 28)]
        draw_cel_block(d, shield, pal["metal_hi"], pal["metal"], ink_w)
        draw_ink_poly(d, [(cx + 8, base_y - 198), (cx + 106, base_y - 180), (cx + 102, base_y - 150), (cx + 4, base_y - 168)],
                      pal["visor"], INK, 7)
        draw_ink_poly(d, [(cx - 6, base_y - 102), (cx + 106, base_y - 84), (cx + 104, base_y - 66), (cx - 8, base_y - 84)],
                      pal["accent"], INK, 5)
    elif uid == "reg_04":
        # Recon Sapper: radar dish tripod + swept wand
        draw_torso_head(d, cx - 26, base_y - 20, pal, width=108, height=124, ink_w=ink_w)
        d.line([(cx + 62, base_y - 14), (cx + 96, base_y - 160)], fill=INK, width=16)
        d.line([(cx + 62, base_y - 14), (cx + 96, base_y - 160)], fill=pal["metal_hi"], width=6)
        dish = [(cx + 26, base_y - 222), (cx + 148, base_y - 186), (cx + 132, base_y - 110), (cx + 38, base_y - 134)]
        draw_cel_block(d, dish, pal["visor"], pal["shadow"], ink_w)
        d.line([(cx + 38, base_y - 80), (cx + 142, base_y - 24)], fill=INK, width=14)
        draw_ink_poly(d, [(cx + 118, base_y - 38), (cx + 168, base_y - 32), (cx + 162, base_y - 8), (cx + 112, base_y - 14)],
                      pal["accent"], INK, 6)
    elif uid == "ast_01":
        # Siege Mortar: heavy angled tube + baseplate + ammo crate
        draw_cel_block(d, [(cx - 122, base_y - 96), (cx - 32, base_y - 96), (cx - 24, base_y - 18), (cx - 130, base_y - 18)],
                       pal["accent"], pal["shadow"], ink_w)
        tube = [(cx - 34, base_y - 38), (cx + 84, 72), (cx + 148, 108), (cx + 28, base_y - 16)]
        draw_cel_block(d, tube, pal["main"], pal["shadow"], ink_w)
        collar = [(cx + 68, 86), (cx + 150, 128), (cx + 136, 152), (cx + 54, 110)]
        draw_ink_poly(d, collar, pal["metal_hi"], INK, 8)
        d.line([(cx + 36, base_y - 128), (cx - 6, base_y - 18)], fill=INK, width=16)
        d.line([(cx + 36, base_y - 128), (cx + 98, base_y - 18)], fill=INK, width=16)
        d.line([(cx + 36, base_y - 128), (cx - 6, base_y - 18)], fill=pal["metal_hi"], width=6)
        d.line([(cx + 36, base_y - 128), (cx + 98, base_y - 18)], fill=pal["metal_hi"], width=6)
    elif uid == "ast_02":
        # Anti-Materiel Sniper: oversized diagonal rifle silhouette
        draw_torso_head(d, cx - 54, base_y - 18, pal, width=114, height=120, ink_w=ink_w)
        # Diagonal oversized fluted barrel
        barrel = [(cx - 88, base_y - 102), (cx + 196, 112), (cx + 212, 134), (cx - 72, base_y - 78)]
        draw_ink_poly(d, barrel, pal["metal_hi"], INK, ink_w, rim_indices=[0], rim_col=pal["rim"])
        # Rectangular muzzle brake
        brake = [(cx + 178, 96), (cx + 230, 108), (cx + 216, 152), (cx + 164, 136)]
        draw_ink_poly(d, brake, pal["accent"], INK, 8)
        # Thermal scope
        scope = [(cx - 26, base_y - 166), (cx + 68, base_y - 218), (cx + 80, base_y - 196), (cx - 14, base_y - 144)]
        draw_ink_poly(d, scope, pal["visor"], INK, 7)
        d.line([(cx + 64, base_y - 144), (cx + 104, base_y - 18)], fill=INK, width=14)
        d.line([(cx + 64, base_y - 144), (cx + 104, base_y - 18)], fill=pal["metal"], width=6)
    elif uid == "ast_03":
        # Breacher: heavy shoulders + front breaching ram
        draw_torso_head(d, cx - 18, base_y - 20, pal, width=148, height=146, ink_w=ink_w, heavy=True)
        ram = [(cx - 14, base_y - 126), (cx + 172, base_y - 146), (cx + 178, base_y - 84), (cx - 10, base_y - 68)]
        draw_cel_block(d, ram, pal["metal_hi"], pal["metal"], ink_w)
        head = [(cx + 146, base_y - 158), (cx + 194, base_y - 152), (cx + 198, base_y - 72), (cx + 150, base_y - 76)]
        draw_ink_poly(d, head, pal["accent"], INK, 9)
    elif uid == "def_01":
        # Heavy Riot Shield: huge curved electric fortress shield
        draw_torso_head(d, cx - 22, base_y - 20, pal, width=124, height=132, ink_w=ink_w, heavy=True)
        shield = [
            (cx - 108, base_y - 230), (cx + 12, base_y - 260), (cx + 132, base_y - 216),
            (cx + 124, base_y - 24), (cx + 8, base_y + 4), (cx - 102, base_y - 28),
        ]
        draw_cel_block(d, shield, pal["main"], pal["shadow"], ink_w + 2)
        draw_ink_poly(d, [(cx - 56, base_y - 196), (cx + 78, base_y - 192), (cx + 74, base_y - 152), (cx - 52, base_y - 156)],
                      pal["visor"], INK, 8)
        for ox in (-96, 114):
            draw_ink_poly(d, [(cx + ox - 16, base_y - 184), (cx + ox + 16, base_y - 184),
                              (cx + ox + 16, base_y - 74), (cx + ox - 16, base_y - 74)],
                          pal["accent"], INK, 7)
    elif uid == "def_02":
        # 6-wheel EW Jammer Vehicle + roof phased-array radome
        hull = [(cx - 148, base_y - 134), (cx + 88, base_y - 134), (cx + 152, base_y - 84),
                (cx + 152, base_y - 28), (cx - 148, base_y - 28)]
        draw_cel_block(d, hull, pal["main"], pal["shadow"], ink_w)
        draw_ink_poly(d, [(cx + 42, base_y - 122), (cx + 122, base_y - 88), (cx + 114, base_y - 68), (cx + 36, base_y - 98)],
                      pal["visor"], INK, 7)
        # 3 visible thick wheels
        for wx in (-92, 0, 92):
            d.ellipse((cx + wx - 36, base_y - 62, cx + wx + 36, base_y + 10), fill=pal["metal"], outline=INK, width=9)
            d.ellipse((cx + wx - 14, base_y - 40, cx + wx + 14, base_y - 12), fill=pal["accent"], outline=INK, width=5)
        # Roof phased-array panel
        d.line([(cx - 16, base_y - 134), (cx - 16, base_y - 196)], fill=INK, width=20)
        d.line([(cx - 16, base_y - 134), (cx - 16, base_y - 196)], fill=pal["metal_hi"], width=8)
        radar = [(cx - 124, base_y - 246), (cx + 106, base_y - 220), (cx + 96, base_y - 166), (cx - 134, base_y - 192)]
        draw_cel_block(d, radar, pal["visor"], pal["shadow"], ink_w)
    elif uid == "def_03":
        # APS Turret: splayed 3-leg tripod + dome + twin interceptor pods
        for tx in (-118, 0, 118):
            d.line([(cx, base_y - 128), (cx + tx, base_y - 12)], fill=INK, width=24)
            d.line([(cx, base_y - 128), (cx + tx, base_y - 12)], fill=pal["metal_hi"], width=10)
        d.pieslice((cx - 88, base_y - 252, cx + 88, base_y - 76), 180, 360, fill=pal["main"], outline=INK, width=ink_w)
        draw_ink_poly(d, [(cx - 136, base_y - 186), (cx - 72, base_y - 186), (cx - 72, base_y - 102), (cx - 136, base_y - 102)],
                      pal["accent"], INK, 8)
        draw_ink_poly(d, [(cx + 72, base_y - 186), (cx + 136, base_y - 186), (cx + 136, base_y - 102), (cx + 72, base_y - 102)],
                      pal["accent"], INK, 8)
        d.ellipse((cx - 32, base_y - 216, cx + 32, base_y - 152), fill=pal["visor"], outline=INK, width=8)
    elif uid == "sup_01":
        # Field Engineer: Claymore rack + angled detector wand
        draw_cel_block(d, [(cx - 104, base_y - 184), (cx - 26, base_y - 184), (cx - 26, base_y - 44), (cx - 104, base_y - 44)],
                       pal["accent"], pal["shadow"], ink_w)
        draw_torso_head(d, cx - 10, base_y - 18, pal, width=116, height=130, ink_w=ink_w)
        d.line([(cx + 32, base_y - 104), (cx + 148, base_y - 18)], fill=INK, width=16)
        d.line([(cx + 32, base_y - 104), (cx + 148, base_y - 18)], fill=pal["metal_hi"], width=6)
        d.ellipse((cx + 112, base_y - 42, cx + 188, base_y + 2), fill=pal["accent"], outline=INK, width=8)
    elif uid == "sup_02":
        # Drone Op: kneeling rig + hovering quad-ducted mini-drone
        draw_torso_head(d, cx, base_y - 18, pal, width=118, height=110, ink_w=ink_w)
        d.line([(cx, base_y - 156), (cx, 134)], fill=INK, width=12)
        d.line([(cx, base_y - 156), (cx, 134)], fill=pal["metal_hi"], width=4)
        # Quad drone X-bar
        d.line([(cx - 134, 114), (cx + 134, 114)], fill=INK, width=22)
        d.line([(cx - 134, 114), (cx + 134, 114)], fill=pal["metal_hi"], width=10)
        for rx in (-126, 126):
            d.ellipse((cx + rx - 46, 82, cx + rx + 46, 146), fill=pal["accent"], outline=INK, width=9)
            d.ellipse((cx + rx - 22, 98, cx + rx + 22, 130), fill=pal["metal"], outline=INK, width=5)
        draw_ink_poly(d, [(cx - 42, 92), (cx + 42, 92), (cx + 34, 142), (cx - 34, 142)], pal["visor"], INK, 8)
    elif uid == "sup_03":
        # Rappel Coordinator: big hip winch reel + twin-flare mast
        d.line([(cx - 66, base_y - 120), (cx - 66, 68)], fill=INK, width=16)
        d.line([(cx - 66, base_y - 120), (cx - 66, 68)], fill=pal["metal_hi"], width=6)
        draw_ink_poly(d, [(cx - 98, 56), (cx - 72, 56), (cx - 72, 108), (cx - 98, 108)], (230, 57, 70, 255), INK, 6)
        draw_ink_poly(d, [(cx - 60, 56), (cx - 34, 56), (cx - 34, 108), (cx - 60, 108)], pal["accent"], INK, 6)
        draw_torso_head(d, cx - 8, base_y - 18, pal, width=116, height=130, ink_w=ink_w)
        d.ellipse((cx + 34, base_y - 144, cx + 150, base_y - 28), fill=pal["metal"], outline=INK, width=10)
        d.ellipse((cx + 58, base_y - 120, cx + 126, base_y - 52), fill=pal["accent"], outline=INK, width=7)
    elif uid == "rcn_01":
        # DF Operator: wide 4-element H-Adcock cross-dipole antenna tower
        draw_cel_block(d, [(cx - 72, base_y - 120), (cx + 72, base_y - 120), (cx + 82, base_y - 18), (cx - 82, base_y - 18)],
                       pal["main"], pal["shadow"], ink_w)
        d.line([(cx, base_y - 120), (cx, 88)], fill=INK, width=22)
        d.line([(cx, base_y - 120), (cx, 88)], fill=pal["metal_hi"], width=10)
        d.line([(cx - 168, 146), (cx + 168, 146)], fill=INK, width=20)
        d.line([(cx - 168, 146), (cx + 168, 146)], fill=pal["metal_hi"], width=8)
        for dx in (-158, 0, 158):
            d.line([(cx + dx, 54), (cx + dx, 236)], fill=INK, width=22)
            d.line([(cx + dx, 54), (cx + dx, 236)], fill=pal["visor"], width=10)
            d.ellipse((cx + dx - 16, 40, cx + dx + 16, 72), fill=pal["accent"], outline=INK, width=6)
    elif uid == "rcn_02":
        # SAR Operator: wide horizontal slotted-waveguide T-bar
        for tx in (-96, 96):
            d.line([(cx, base_y - 134), (cx + tx, base_y - 18)], fill=INK, width=18)
            d.line([(cx, base_y - 134), (cx + tx, base_y - 18)], fill=pal["metal_hi"], width=8)
        draw_cel_block(d, [(cx - 64, base_y - 120), (cx + 64, base_y - 120), (cx + 72, base_y - 18), (cx - 72, base_y - 18)],
                       pal["main"], pal["shadow"], ink_w)
        d.line([(cx, base_y - 120), (cx, 128)], fill=INK, width=26)
        d.line([(cx, base_y - 120), (cx, 128)], fill=pal["metal_hi"], width=12)
        bar = [(cx - 196, 102), (cx + 196, 102), (cx + 188, 198), (cx - 188, 198)]
        draw_cel_block(d, bar, pal["visor"], pal["shadow"], ink_w + 2)
        draw_ink_poly(d, [(cx - 32, 92), (cx + 32, 92), (cx + 32, 208), (cx - 32, 208)], pal["accent"], INK, 8)
    elif uid == "rcn_03":
        # Signal Tracker: flared microwave horn + offset dish
        draw_cel_block(d, [(cx - 76, base_y - 128), (cx + 44, base_y - 128), (cx + 52, base_y - 18), (cx - 84, base_y - 18)],
                       pal["main"], pal["shadow"], ink_w)
        # Parabolic dish on left
        dish = [(cx - 166, 86), (cx - 54, 124), (cx - 68, 224), (cx - 154, 194)]
        draw_cel_block(d, dish, pal["visor"], pal["shadow"], ink_w)
        # Flared horn emitter pointing upper-right
        horn = [(cx - 28, base_y - 164), (cx + 156, 76), (cx + 192, 198), (cx - 14, base_y - 102)]
        draw_cel_block(d, horn, pal["metal_hi"], pal["metal"], ink_w)
        rim = [(cx + 148, 70), (cx + 182, 62), (cx + 216, 196), (cx + 182, 206)]
        draw_ink_poly(d, rim, pal["accent"], INK, 8)
    elif uid == "reg_05":
        # Heavy Riot Enforcer: bulky armored shoulders + raised electric stun baton
        draw_torso_head(d, cx - 22, base_y - 18, pal, width=144, height=144, ink_w=ink_w, heavy=True)
        # Diagonal stun baton raised right
        baton = [(cx + 30, base_y - 110), (cx + 158, 76), (cx + 184, 96), (cx + 54, base_y - 90)]
        draw_ink_poly(d, baton, pal["metal_hi"], INK, ink_w)
        tip = [(cx + 132, 92), (cx + 168, 56), (cx + 198, 80), (cx + 162, 118)]
        draw_ink_poly(d, tip, pal["visor"], INK, 8, rim_indices=[0, 1], rim_col=pal["rim"])
        # Electric prongs
        d.line([(cx + 168, 56), (cx + 192, 34)], fill=pal["accent"], width=10)
        d.line([(cx + 198, 80), (cx + 220, 62)], fill=pal["accent"], width=10)
        # Compact forearm buckler left
        buckler = [(cx - 134, base_y - 154), (cx - 64, base_y - 168), (cx - 58, base_y - 68), (cx - 128, base_y - 58)]
        draw_cel_block(d, buckler, pal["metal_hi"], pal["metal"], ink_w)
    elif uid == "ast_04":
        # Shadow Blade Infiltrator: hunched sleek assassin + twin crossed carbon blades
        # Back scarf / stealth cloak tail
        cloak = [(cx - 152, base_y - 134), (cx - 24, base_y - 186), (cx - 16, base_y - 60), (cx - 138, base_y - 38)]
        draw_cel_block(d, cloak, pal["shadow"], INK, ink_w)
        draw_torso_head(d, cx - 8, base_y - 24, pal, width=116, height=130, ink_w=ink_w)
        # Twin sweeping tactical blades
        blade_r = [(cx + 26, base_y - 122), (cx + 196, 98), (cx + 178, 138), (cx + 38, base_y - 92)]
        draw_ink_poly(d, blade_r, pal["rim"], INK, ink_w, rim_indices=[0], rim_col=pal["visor"])
        blade_l = [(cx - 32, base_y - 118), (cx - 182, 112), (cx - 156, 146), (cx - 42, base_y - 88)]
        draw_ink_poly(d, blade_l, pal["visor"], INK, ink_w, rim_indices=[0], rim_col=pal["rim"])
        # Glowing assassin eye slash
        d.line([(cx - 24, base_y - 168), (cx + 26, base_y - 178)], fill=pal["accent"], width=12)
    elif uid == "def_04":
        # Armored Shock-Ram Carrier: heavy tracked hull + massive hydraulic dozer plow + twin pistons
        hull = [(cx - 148, base_y - 162), (cx + 68, base_y - 162), (cx + 96, base_y - 42), (cx - 152, base_y - 42)]
        draw_cel_block(d, hull, pal["main"], pal["shadow"], ink_w + 2)
        # Armored track tread band
        draw_ink_poly(d, [(cx - 156, base_y - 68), (cx + 88, base_y - 68), (cx + 76, base_y - 6), (cx - 144, base_y - 6)],
                      pal["metal"], INK, 10)
        for wx in (-104, -36, 32):
            d.ellipse((cx + wx - 24, base_y - 58, cx + wx + 24, base_y - 12), fill=pal["accent"], outline=INK, width=7)
        # Massive front hydraulic shock-ram plow
        plow = [(cx + 76, base_y - 216), (cx + 178, base_y - 188), (cx + 192, base_y - 22), (cx + 88, base_y - 12)]
        draw_cel_block(d, plow, pal["metal_hi"], pal["metal"], ink_w + 2)
        draw_ink_poly(d, [(cx + 102, base_y - 168), (cx + 168, base_y - 152), (cx + 172, base_y - 120), (cx + 104, base_y - 134)],
                      pal["accent"], INK, 6)
        # Top shockwave emitter dome
        d.pieslice((cx - 98, base_y - 226, cx + 12, base_y - 116), 180, 360, fill=pal["visor"], outline=INK, width=9)
    elif uid == "sup_04":
        # Tactical Airdrop Coordinator: beacon officer + twin-rotor extraction drop-pod overhead
        draw_torso_head(d, cx - 18, base_y - 18, pal, width=116, height=122, ink_w=ink_w)
        # Glowing green/gold extraction flare raised in hand
        d.line([(cx + 34, base_y - 98), (cx + 126, base_y - 178)], fill=INK, width=16)
        d.line([(cx + 34, base_y - 98), (cx + 126, base_y - 178)], fill=pal["metal_hi"], width=6)
        d.ellipse((cx + 102, base_y - 214, cx + 162, base_y - 154), fill=pal["accent"], outline=INK, width=8)
        # Overhead twin-rotor beacon canopy
        canopy = [(cx - 146, 78), (cx + 114, 78), (cx + 82, 138), (cx - 114, 138)]
        draw_cel_block(d, canopy, pal["visor"], pal["shadow"], ink_w)
        d.line([(cx - 186, 68), (cx + 154, 68)], fill=INK, width=16)
        d.line([(cx - 186, 68), (cx + 154, 68)], fill=pal["rim"], width=6)
        d.line([(cx - 64, 138), (cx - 28, base_y - 158)], fill=INK, width=8)
        d.line([(cx + 36, 138), (cx + 6, base_y - 158)], fill=INK, width=8)
    elif uid == "rcn_04":
        # High-Altitude Recon Aerostat: grounded winch plinth + tethered radar blimp + optics pod
        draw_cel_block(d, [(cx - 76, base_y - 78), (cx + 76, base_y - 78), (cx + 88, base_y - 14), (cx - 88, base_y - 14)],
                       pal["metal"], pal["shadow"], ink_w)
        # Tether cable up to aerostat
        d.line([(cx, base_y - 78), (cx, 196)], fill=INK, width=12)
        d.line([(cx, base_y - 78), (cx, 196)], fill=pal["accent"], width=4)
        # Tail fins
        fin_u = [(cx - 154, 62), (cx - 82, 108), (cx - 102, 148), (cx - 174, 128)]
        fin_d = [(cx - 174, 152), (cx - 102, 152), (cx - 82, 206), (cx - 154, 224)]
        draw_ink_poly(d, fin_u, pal["accent"], INK, 8)
        draw_ink_poly(d, fin_d, pal["accent"], INK, 8)
        # Aerostat hull (sleek angled blimp)
        d.ellipse((cx - 142, 68, cx + 178, 212), fill=pal["main"], outline=INK, width=ink_w + 2)
        # Cel stripe along blimp
        draw_ink_poly(d, [(cx - 88, 122), (cx + 148, 122), (cx + 136, 156), (cx - 96, 156)], pal["visor"], INK, 7)
        # Hanging electro-optical turret pod
        d.ellipse((cx - 24, 192, cx + 48, 260), fill=pal["metal_hi"], outline=INK, width=9)
        d.ellipse((cx - 2, 210, cx + 28, 240), fill=pal["accent"], outline=INK, width=5)


def build_unit_standees():
    os.makedirs(UNITS_DIR, exist_ok=True)
    files = []
    for uid in UNIT_IDS:
        for side, pal in [("p1", P1_PAL), ("p2", P2_PAL)]:
            big = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
            draw_unit_art(big, uid, pal, is_portrait=False)
            out = big.resize((256, 256), resample=Image.LANCZOS)
            path = os.path.join(UNITS_DIR, f"unit_{uid}_{side}.png")
            out.save(path)
            files.append(path)
    return files


def build_unit_portraits():
    os.makedirs(PORTRAITS_DIR, exist_ok=True)
    files = []
    for uid in UNIT_IDS:
        div = uid.split("_")[0]
        div_col = DIV_COLORS[div]
        big = Image.new("RGBA", (512, 512), BG_CHARCOAL)
        d = ImageDraw.Draw(big)
        # Diagonal halftone backdrop slash
        slash = [(0, 260), (512, 80), (512, 512), (0, 512)]
        d.polygon(slash, fill=(div_col[0] // 3, div_col[1] // 3, div_col[2] // 3, 255))
        apply_halftone_tint(big, (div_col[0], div_col[1], div_col[2], 95), spacing=18, angle_deg=32, radius_scale=0.30)
        # Dramatic diagonal accent stripe
        d.polygon([(0, 40), (140, 0), (220, 0), (0, 140)], fill=div_col)
        # Draw unit bust
        pal = dict(P1_PAL)
        if div == "ast":
            pal = dict(P2_PAL)
        elif div == "cmd":
            pal["main"] = (242, 183, 5, 255)
            pal["shadow"] = (156, 108, 6, 255)
        draw_unit_art(big, uid, pal, is_portrait=True)
        # Bold graphic frame & division corner bar
        d.rectangle((8, 8, 503, 503), outline=INK, width=16)
        d.rectangle((20, 462, 492, 492), fill=div_col, outline=INK, width=6)
        out = big.resize((256, 256), resample=Image.LANCZOS)
        path = os.path.join(PORTRAITS_DIR, f"portrait_{uid}.png")
        out.save(path)
        files.append(path)
    return files


def build_terrain_props():
    os.makedirs(TERRAIN_DIR, exist_ok=True)
    files = []

    # 1-2. Slate-navy tactical tiles (128x128)
    for name, base in [("tile_dark.png", TILE_DARK), ("tile_light.png", TILE_LIGHT)]:
        big = Image.new("RGBA", (256, 256), base)
        d = ImageDraw.Draw(big)
        apply_halftone_tint(big, (11, 14, 20, 32), spacing=16, angle_deg=45, radius_scale=0.22)
        # Subtle topographic arc ink marks
        d.arc((-80, 120, 220, 340), 250, 360, fill=GRID_INK, width=3)
        d.arc((110, -90, 340, 160), 90, 210, fill=GRID_INK, width=3)
        # Crisp corner ticks + border
        d.rectangle((0, 0, 255, 255), outline=GRID_INK, width=4)
        for x, y, dx, dy in [(14, 14, 18, 18), (241, 14, -18, 18), (14, 241, 18, -18), (241, 241, -18, -18)]:
            d.line([(x, y), (x + dx, y)], fill=(86, 112, 144, 180), width=4)
            d.line([(x, y), (x, y + dy)], fill=(86, 112, 144, 180), width=4)
        p = os.path.join(TERRAIN_DIR, name)
        big.resize((128, 128), resample=Image.LANCZOS).save(p)
        files.append(p)

    # 3. Wall monolith (192x224)
    big = Image.new("RGBA", (384, 448), (0, 0, 0, 0))
    d = ImageDraw.Draw(big)
    d.polygon([(54, 340), (350, 326), (372, 412), (96, 430)], fill=(11, 14, 20, 130))
    front = [(48, 122), (288, 122), (288, 386), (48, 386)]
    top = [(48, 122), (108, 60), (344, 60), (288, 122)]
    side = [(288, 122), (344, 60), (344, 324), (288, 386)]
    draw_ink_poly(d, front, (78, 92, 108, 255), INK, 12)
    draw_ink_poly(d, top, (112, 128, 146, 255), INK, 12)
    draw_ink_poly(d, side, (46, 56, 68, 255), INK, 12)
    # Cross-hatch shading on front lower half
    for i in range(0, 220, 24):
        d.line([(56 + i, 378), (56 + min(220, i + 72), 268)], fill=INK, width=5)
    # Hazard stripe
    draw_ink_poly(d, [(54, 152), (282, 152), (282, 184), (54, 184)], (242, 183, 5, 255), INK, 6)
    for sx in range(64, 260, 44):
        d.polygon([(sx, 154), (sx + 22, 154), (sx + 8, 182), (sx - 14, 182)], fill=INK)
    p = os.path.join(TERRAIN_DIR, "wall_monolith.png")
    big.resize((192, 224), resample=Image.LANCZOS).save(p)
    files.append(p)

    # 4. Relay tower (192x240)
    big = Image.new("RGBA", (384, 480), (0, 0, 0, 0))
    d = ImageDraw.Draw(big)
    d.ellipse((54, 356, 336, 442), fill=(11, 14, 20, 120))
    draw_ink_poly(d, [(92, 392), (192, 344), (292, 392), (192, 434)], (54, 71, 94, 255), INK, 10)
    # Tripod legs
    for lx in (110, 192, 274):
        d.line([(192, 150), (lx, 394)], fill=INK, width=22)
        d.line([(192, 150), (lx, 394)], fill=(120, 140, 162, 255), width=10)
    # Cross braces
    d.line([(140, 290), (244, 290)], fill=INK, width=14)
    d.line([(140, 290), (244, 290)], fill=(76, 201, 240, 255), width=5)
    # Parabolic dish + antenna
    d.line([(192, 150), (192, 36)], fill=INK, width=14)
    d.line([(192, 150), (192, 36)], fill=(241, 239, 233, 255), width=5)
    dish = [(104, 114), (266, 78), (288, 178), (126, 212)]
    draw_cel_block(d, dish, (76, 201, 240, 255), (28, 118, 146, 255), 12)
    d.ellipse((174, 22, 210, 58), fill=(242, 183, 5, 255), outline=INK, width=7)
    p = os.path.join(TERRAIN_DIR, "relay_tower.png")
    big.resize((192, 240), resample=Image.LANCZOS).save(p)
    files.append(p)

    # 5. Prop mine (128x128)
    big = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    d = ImageDraw.Draw(big)
    d.ellipse((56, 166, 204, 214), fill=(11, 14, 20, 120))
    d.line([(84, 148), (64, 198)], fill=INK, width=12)
    d.line([(172, 148), (192, 198)], fill=INK, width=12)
    draw_cel_block(d, [(58, 92), (198, 92), (208, 156), (48, 156)], (46, 196, 182, 255), (22, 107, 99, 255), 10)
    draw_ink_poly(d, [(72, 108), (184, 108), (186, 124), (70, 124)], (242, 183, 5, 255), INK, 5)
    p = os.path.join(TERRAIN_DIR, "prop_mine.png")
    big.resize((128, 128), resample=Image.LANCZOS).save(p)
    files.append(p)

    # 6. Prop decoy (128x128)
    big = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    d = ImageDraw.Draw(big)
    d.line([(140, 104), (140, 26)], fill=INK, width=12)
    d.ellipse((78, 154, 178, 204), fill=(54, 71, 94, 255), outline=INK, width=10)
    draw_ink_poly(d, [(86, 94), (170, 94), (170, 172), (86, 172)], (244, 162, 97, 255), INK, 10)
    for ry in (116, 136, 154):
        d.line([(96, ry), (160, ry)], fill=INK, width=6)
    p = os.path.join(TERRAIN_DIR, "prop_decoy.png")
    big.resize((128, 128), resample=Image.LANCZOS).save(p)
    files.append(p)

    # 7. Prop wreckage (160x160)
    big = Image.new("RGBA", (320, 320), (0, 0, 0, 0))
    d = ImageDraw.Draw(big)
    d.ellipse((44, 188, 282, 266), fill=(11, 14, 20, 145))
    draw_ink_poly(d, [(54, 152), (186, 124), (222, 212), (74, 232)], (48, 52, 62, 255), INK, 11)
    draw_ink_poly(d, [(172, 168), (274, 182), (254, 236), (162, 224)], (122, 22, 32, 255), INK, 10)
    d.line([(116, 138), (162, 62)], fill=INK, width=12)
    d.line([(162, 62), (226, 78)], fill=INK, width=10)
    p = os.path.join(TERRAIN_DIR, "prop_wreckage.png")
    big.resize((160, 160), resample=Image.LANCZOS).save(p)
    files.append(p)

    return files


def build_vfx_decals():
    os.makedirs(VFX_DIR, exist_ok=True)
    files = []
    S = 512
    c = S // 2

    def save_vfx(img, name):
        p = os.path.join(VFX_DIR, name)
        img.resize((256, 256), resample=Image.LANCZOS).save(p)
        files.append(p)

    # 1. burst_star.png
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    pts = []
    for i in range(16):
        ang = i * math.pi / 8.0
        r = 232 if i % 2 == 0 else 96
        pts.append((c + math.cos(ang) * r, c + math.sin(ang) * r))
    draw_ink_poly(d, pts, (255, 246, 214, 255), INK, 12)
    pts2 = []
    for i in range(16):
        ang = i * math.pi / 8.0 + 0.19
        r = 152 if i % 2 == 0 else 58
        pts2.append((c + math.cos(ang) * r, c + math.sin(ang) * r))
    d.polygon(pts2, fill=(242, 183, 5, 255))
    save_vfx(img, "burst_star.png")

    # 2. burst_jagged.png
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    radii = [238, 120, 210, 92, 242, 114, 198, 86, 232, 108, 218, 98, 240, 124, 206, 94, 226, 116]
    pts = [(c + math.cos(i * 2 * math.pi / len(radii)) * r, c + math.sin(i * 2 * math.pi / len(radii)) * r) for i, r in enumerate(radii)]
    draw_ink_poly(d, pts, (230, 57, 70, 255), INK, 12)
    pts2 = [(c + math.cos(i * 2 * math.pi / len(radii)) * r * 0.56, c + math.sin(i * 2 * math.pi / len(radii)) * r * 0.56) for i, r in enumerate(radii)]
    d.polygon(pts2, fill=(255, 246, 214, 255))
    save_vfx(img, "burst_jagged.png")

    # 3. halftone_ring.png
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse((32, 32, S - 32, S - 32), outline=INK, width=28)
    d.ellipse((44, 44, S - 44, S - 44), outline=(241, 239, 233, 255), width=12)
    mask = Image.new("L", (S, S), 0)
    md = ImageDraw.Draw(mask)
    md.ellipse((24, 24, S - 24, S - 24), outline=255, width=64)
    apply_halftone_tint(img, (242, 183, 5, 220), spacing=18, angle_deg=25, radius_scale=0.34, mask_img=mask)
    save_vfx(img, "halftone_ring.png")

    # 4. smoke_puff_comic.png
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    blobs = [(186, 260, 118), (288, 224, 134), (336, 298, 96), (222, 324, 98), (154, 292, 82)]
    for bx, by, r in blobs:
        d.ellipse((bx - r, by - r, bx + r, by + r), fill=INK)
    for bx, by, r in blobs:
        rr = r - 12
        d.ellipse((bx - rr, by - rr, bx + rr, by + rr), fill=(214, 220, 228, 255))
    mask = Image.new("L", (S, S), 0)
    md = ImageDraw.Draw(mask)
    for bx, by, r in blobs:
        md.ellipse((bx - r + 14, by - r + 14, bx + r - 14, by + r - 14), fill=255)
    md.rectangle((0, 0, S, 240), fill=0)
    apply_halftone_tint(img, (54, 71, 94, 160), spacing=16, angle_deg=35, radius_scale=0.30, mask_img=mask)
    save_vfx(img, "smoke_puff_comic.png")

    # 5. electric_bolt.png
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    bolt = [(290, 28), (146, 242), (254, 242), (176, 484), (374, 206), (268, 206)]
    draw_ink_poly(d, bolt, (76, 201, 240, 255), INK, 14)
    inner = [(274, 74), (178, 228), (268, 228), (218, 404), (334, 222), (256, 222)]
    d.polygon(inner, fill=(255, 246, 214, 255))
    save_vfx(img, "electric_bolt.png")

    # 6. crosshair_comic.png
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse((96, 96, 416, 416), outline=INK, width=28)
    d.ellipse((104, 104, 408, 408), outline=(230, 57, 70, 255), width=14)
    for p0, p1 in [((256, 26), (256, 170)), ((256, 342), (256, 486)), ((26, 256), (170, 256)), ((342, 256), (486, 256))]:
        d.line([p0, p1], fill=INK, width=26)
        d.line([p0, p1], fill=(230, 57, 70, 255), width=12)
    d.ellipse((238, 238, 274, 274), fill=(255, 246, 214, 255), outline=INK, width=8)
    save_vfx(img, "crosshair_comic.png")

    # 7. shield_hex.png
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    pts = [(c + math.cos(math.radians(60 * i + 30)) * 212, c + math.sin(math.radians(60 * i + 30)) * 212) for i in range(6)]
    draw_ink_poly(d, pts, (76, 201, 240, 120), INK, 16)
    pts_in = [(c + math.cos(math.radians(60 * i + 30)) * 168, c + math.sin(math.radians(60 * i + 30)) * 168) for i in range(6)]
    d.line(pts_in + [pts_in[0]], fill=(255, 246, 214, 220), width=10)
    mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(mask).polygon(pts, fill=255)
    apply_halftone_tint(img, (242, 183, 5, 110), spacing=20, angle_deg=0, radius_scale=0.28, mask_img=mask)
    save_vfx(img, "shield_hex.png")

    # 8. slash_smear.png
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    smear = [(34, 410), (190, 220), (478, 72), (344, 294), (92, 444)]
    draw_ink_poly(d, smear, (255, 246, 214, 255), INK, 12)
    smear2 = [(72, 404), (218, 238), (446, 102), (316, 276)]
    d.polygon(smear2, fill=(46, 196, 182, 220))
    save_vfx(img, "slash_smear.png")

    return files


def build_all():
    u = build_unit_standees()
    p = build_unit_portraits()
    t = build_terrain_props()
    v = build_vfx_decals()
    return {"units": len(u), "portraits": len(p), "terrain": len(t), "vfx": len(v)}


if __name__ == "__main__":
    res = build_all()
    print("[build_2d_sprites] Complete:", res)
