"""2XKO angled graphic-novel UI asset generator for GHOSTBAND V3.

Generates 10 hand-drawn tactical card art illustrations (240x160 RGBA) plus
bold thick-ink 2XKO panel frames, chamfered buttons, and diagonal action stripes
in assets/ui/.
"""

import math
import os
import numpy as np
from PIL import Image, ImageDraw

ROOT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT_DIR, "assets", "ui")

INK = (11, 14, 20, 255)
BG = (19, 25, 34, 255)
CARD_BG = (29, 38, 51, 255)
GRID = (54, 71, 94, 255)
TEAL = (46, 196, 182, 255)
GOLD = (242, 183, 5, 255)
CRIMSON = (230, 57, 70, 255)
CYAN = (76, 201, 240, 255)
AMBER = (244, 162, 97, 255)
IVORY = (241, 239, 233, 255)
FLASH = (255, 246, 214, 255)


def _halftone(img, col, spacing=14, angle_deg=28.0, r_scale=0.28):
    w, h = img.size
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    rad = math.radians(angle_deg)
    u = xx * math.cos(rad) + yy * math.sin(rad)
    v = -xx * math.sin(rad) + yy * math.cos(rad)
    fu = (u % spacing) - spacing * 0.5
    fv = (v % spacing) - spacing * 0.5
    mask = (np.sqrt(fu * fu + fv * fv) <= spacing * r_scale).astype(np.uint8)
    layer = Image.new("RGBA", (w, h), (col[0], col[1], col[2], 255))
    layer.putalpha(Image.fromarray((mask * col[3]).astype(np.uint8), mode="L"))
    img.alpha_composite(layer)


def _poly(d, pts, fill, outline=INK, width=7):
    d.polygon(pts, fill=fill)
    if outline and width > 0:
        d.line(list(pts) + [pts[0]], fill=outline, width=width, joint="curve")


def build_card_illustrations():
    os.makedirs(OUT_DIR, exist_ok=True)
    W2, H2 = 480, 320
    files = []
    bg_accents = {
        1: CRIMSON, 2: CYAN, 3: (120, 140, 160, 255), 4: CYAN, 5: AMBER,
        6: CRIMSON, 7: GOLD, 8: TEAL, 9: CYAN, 10: TEAL,
    }
    for i in range(1, 11):
        acc = bg_accents[i]
        big = Image.new("RGBA", (W2, H2), CARD_BG)
        d = ImageDraw.Draw(big)
        # Diagonal halftone slash backdrop
        d.polygon([(0, 220), (W2, 40), (W2, H2), (0, H2)], fill=(acc[0] // 3, acc[1] // 3, acc[2] // 3, 255))
        _halftone(big, (acc[0], acc[1], acc[2], 110), spacing=18, angle_deg=26, r_scale=0.30)

        if i == 1:  # HE Cluster Airstrike
            for bx, by in [(160, 120), (260, 170), (350, 110)]:
                d.line([(bx - 60, by - 70), (bx, by)], fill=FLASH, width=8)
                d.ellipse((bx - 36, by - 36, bx + 36, by + 36), fill=CRIMSON, outline=INK, width=10)
            _poly(d, [(180, 260), (260, 190), (340, 260)], GOLD, INK, 8)
        elif i == 2:  # EMP Pulse
            for r in (44, 92, 138):
                d.ellipse((240 - r, 160 - r, 240 + r, 160 + r), outline=INK, width=14)
                d.ellipse((240 - r, 160 - r, 240 + r, 160 + r), outline=CYAN, width=6)
            _poly(d, [(256, 36), (186, 170), (246, 170), (208, 286), (304, 146), (242, 146)], FLASH, INK, 8)
        elif i == 3:  # Smoke Screen
            for bx, by, r in [(156, 170, 68), (240, 136, 86), (326, 178, 66), (218, 206, 62)]:
                d.ellipse((bx - r, by - r, bx + r, by + r), fill=INK)
            for bx, by, r in [(156, 170, 58), (240, 136, 76), (326, 178, 56), (218, 206, 52)]:
                d.ellipse((bx - r, by - r, bx + r, by + r), fill=IVORY)
        elif i == 4:  # Wideband Jammer
            d.line([(240, 270), (240, 110)], fill=INK, width=18)
            d.line([(240, 270), (240, 110)], fill=IVORY, width=8)
            for r in (62, 108, 152):
                d.arc((240 - r, 110 - r, 240 + r, 110 + r), 205, 335, fill=CYAN, width=10)
            d.ellipse((220, 90, 260, 130), fill=GOLD, outline=INK, width=7)
        elif i == 5:  # Acoustic Decoy
            _poly(d, [(196, 86), (284, 86), (294, 246), (186, 246)], AMBER, INK, 10)
            for r in (76, 122):
                d.arc((240 - r, 156 - r, 240 + r, 156 + r), 135, 225, fill=GOLD, width=10)
                d.arc((240 - r, 156 - r, 240 + r, 156 + r), 315, 45, fill=GOLD, width=10)
        elif i == 6:  # Global Silence
            d.ellipse((136, 56, 344, 264), outline=INK, width=26)
            d.ellipse((142, 62, 338, 258), outline=CRIMSON, width=14)
            d.line([(168, 88), (312, 232)], fill=CRIMSON, width=18)
            _poly(d, [(216, 112), (264, 112), (264, 184), (216, 184)], IVORY, INK, 7)
        elif i == 7:  # Overclock / BW Surge
            _poly(d, [(276, 36), (156, 178), (242, 178), (202, 286), (336, 136), (248, 136)], GOLD, INK, 10)
            d.polygon([(264, 72), (192, 166), (256, 166), (228, 244), (304, 148), (242, 148)], fill=FLASH)
        elif i == 8:  # Tactical Forced March
            for dx in (-82, 12):
                _poly(d, [(210 + dx, 76), (308 + dx, 160), (210 + dx, 244), (246 + dx, 244), (344 + dx, 160), (246 + dx, 76)], TEAL, INK, 9)
        elif i == 9:  # Satellite Sweep
            d.rectangle((48, 118, 432, 202), fill=(76, 201, 240, 120), outline=CYAN, width=10)
            d.line([(20, 160), (460, 160)], fill=FLASH, width=8)
            d.ellipse((196, 116, 284, 204), outline=GOLD, width=10)
        elif i == 10:  # Emergency Repair / Shield
            _poly(d, [(240, 44), (356, 94), (336, 224), (240, 284), (144, 224), (124, 94)], TEAL, INK, 12)
            _poly(d, [(218, 104), (262, 104), (262, 224), (218, 224)], IVORY, INK, 6)
            _poly(d, [(180, 142), (300, 142), (300, 186), (180, 186)], IVORY, INK, 6)

        # Thick graphic border
        d.rectangle((4, 4, W2 - 5, H2 - 5), outline=INK, width=14)
        out = big.resize((240, 160), resample=Image.LANCZOS)
        p = os.path.join(OUT_DIR, f"card_art_crd_{i:02d}.png")
        out.save(p)
        files.append(p)
    return files


def build_2xko_panels():
    os.makedirs(OUT_DIR, exist_ok=True)
    files = []
    # Diagonal comic action stripe texture
    stripe = Image.new("RGBA", (256, 64), BG)
    sd = ImageDraw.Draw(stripe)
    for x in range(-64, 320, 48):
        sd.polygon([(x, 64), (x + 28, 0), (x + 48, 0), (x + 20, 64)], fill=(29, 38, 51, 255))
    sd.line([(0, 60), (256, 60)], fill=TEAL, width=4)
    p_stripe = os.path.join(OUT_DIR, "ui_stripe_2xko.png")
    stripe.save(p_stripe)
    files.append(p_stripe)

    # Thick-ink chamfered 2XKO panel frame
    panel = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    pd = ImageDraw.Draw(panel)
    pts = [(12, 3), (124, 3), (124, 115), (115, 124), (3, 124), (3, 12)]
    _poly(pd, pts, (19, 25, 34, 246), INK, 5)
    pd.line([(12, 4), (44, 4)], fill=TEAL, width=4)
    p_panel = os.path.join(OUT_DIR, "ui_panel_2xko.png")
    panel.save(p_panel)
    files.append(p_panel)

    return files


def build_all():
    c = build_card_illustrations()
    p = build_2xko_panels()
    return c + p


if __name__ == "__main__":
    out = build_all()
    print(f"[build_2d_ui] Generated {len(out)} 2XKO UI assets in {OUT_DIR}")
