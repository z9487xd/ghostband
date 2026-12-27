"""Procedural Cold War C4I UI texture generator for GHOSTBAND V2.

Generates crisp military stencil panels, V2 9-slice C4I frames/buttons,
tactical card frames & 10 card icons, 17 unit silhouette badges,
17 high-contrast unit silhouette dossier portraits (with blueprint grid &
division corner tab), 6 division emblems, and 8 status icons in assets/ui/.
"""

import os
from PIL import Image, ImageDraw

OUT_DIR = os.path.join(
    os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
    "assets",
    "ui",
)

# Palette (RGBA)
BG_PANEL = (26, 33, 30, 240)
BG_DARK = (18, 24, 21, 245)
BORDER_STEEL = (92, 108, 98, 255)
BORDER_MUTED = (58, 70, 62, 255)
INK = (213, 209, 197, 255)
INK_DIM = (145, 144, 134, 255)
AMBER = (200, 138, 46, 255)
CRIMSON = (184, 66, 51, 255)
CYAN = (88, 155, 166, 255)
OLIVE = (108, 126, 92, 255)
GOLD_CRIMSON = (196, 138, 66, 255)
STEEL_BLUE = (92, 138, 162, 255)


def _save(img, subdir, name):
    folder = os.path.join(OUT_DIR, subdir) if subdir else OUT_DIR
    os.makedirs(folder, exist_ok=True)
    path = os.path.join(folder, name)
    img.save(path)
    return path


def _draw_chamfer_rect(draw, box, cut, fill, outline, width=3):
    x0, y0, x1, y1 = box
    pts = [
        (x0 + cut, y0),
        (x1 - cut, y0),
        (x1, y0 + cut),
        (x1, y1 - cut),
        (x1 - cut, y1),
        (x0 + cut, y1),
        (x0, y1 - cut),
        (x0, y0 + cut),
    ]
    draw.polygon(pts, fill=fill)
    if outline:
        draw.line(pts + [pts[0]], fill=outline, width=width)


def build_panels():
    files = []
    # Legacy base panel frame
    img = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    _draw_chamfer_rect(d, (4, 4, 251, 251), 16, BG_PANEL, BORDER_STEEL, width=3)
    _draw_chamfer_rect(d, (12, 12, 243, 243), 12, None, BORDER_MUTED, width=1)
    for rx, ry in [(24, 24), (232, 24), (24, 232), (232, 232)]:
        d.ellipse((rx - 3, ry - 3, rx + 3, ry + 3), fill=BORDER_STEEL)
    files.append(_save(img, "", "panel_frame.png"))

    # Legacy card frame base
    cimg = Image.new("RGBA", (180, 240), (0, 0, 0, 0))
    cd = ImageDraw.Draw(cimg)
    _draw_chamfer_rect(cd, (3, 3, 176, 236), 12, BG_DARK, BORDER_STEEL, width=3)
    cd.rectangle((14, 14, 165, 118), fill=(28, 37, 33, 255), outline=BORDER_MUTED, width=2)
    cd.rectangle((14, 130, 165, 152), fill=(38, 48, 42, 255))
    cd.line([(14, 206), (165, 206)], fill=BORDER_MUTED, width=1)
    files.append(_save(cimg, "", "card_frame.png"))

    # Legacy buttons
    for name, fill, outline in [
        ("button_normal.png", (36, 46, 40, 245), BORDER_STEEL),
        ("button_hover.png", (52, 66, 56, 250), AMBER),
        ("button_disabled.png", (24, 29, 26, 200), BORDER_MUTED),
    ]:
        bimg = Image.new("RGBA", (256, 64), (0, 0, 0, 0))
        bd = ImageDraw.Draw(bimg)
        _draw_chamfer_rect(bd, (2, 2, 253, 61), 8, fill, outline, width=2)
        files.append(_save(bimg, "", name))

    # V2 9-slice C4I panel frames
    v2_panels = [
        ("panel_dossier.png", (24, 31, 28, 246), BORDER_STEEL, AMBER),
        ("panel_inset.png", (16, 21, 19, 246), BORDER_MUTED, None),
        ("panel_tooltip.png", (19, 25, 22, 250), AMBER, AMBER),
    ]
    for name, fill, outline, corner_accent in v2_panels:
        pimg = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
        pd = ImageDraw.Draw(pimg)
        _draw_chamfer_rect(pd, (2, 2, 125, 125), 10, fill, outline, width=2)
        _draw_chamfer_rect(pd, (7, 7, 120, 120), 7, None, (58, 70, 62, 160), width=1)
        if corner_accent:
            pd.line([(10, 2), (28, 2)], fill=corner_accent, width=3)
            pd.line([(100, 125), (118, 125)], fill=corner_accent, width=3)
        files.append(_save(pimg, "", name))

    # V2 9-slice C4I buttons
    v2_buttons = [
        ("btn_primary_normal.png", (38, 49, 42, 248), BORDER_STEEL),
        ("btn_primary_hover.png", (52, 68, 56, 252), AMBER),
        ("btn_primary_pressed.png", (28, 36, 31, 252), AMBER),
        ("btn_danger_normal.png", (62, 32, 28, 248), CRIMSON),
        ("btn_danger_hover.png", (88, 42, 36, 252), AMBER),
        ("btn_danger_pressed.png", (46, 22, 20, 252), CRIMSON),
    ]
    for name, fill, outline in v2_buttons:
        bimg = Image.new("RGBA", (128, 48), (0, 0, 0, 0))
        bd = ImageDraw.Draw(bimg)
        _draw_chamfer_rect(bd, (2, 2, 125, 45), 7, fill, outline, width=2)
        bd.line([(10, 42), (117, 42)], fill=(0, 0, 0, 90), width=2)
        files.append(_save(bimg, "", name))

    # V2 tactical card frame
    timg = Image.new("RGBA", (180, 248), (0, 0, 0, 0))
    td = ImageDraw.Draw(timg)
    _draw_chamfer_rect(td, (3, 3, 176, 244), 12, (20, 27, 24, 248), BORDER_STEEL, width=3)
    td.rectangle((12, 12, 167, 124), fill=(26, 34, 30, 255), outline=BORDER_MUTED, width=2)
    td.rectangle((12, 134, 167, 158), fill=(36, 46, 40, 255), outline=BORDER_MUTED, width=1)
    td.line([(12, 214), (167, 214)], fill=BORDER_MUTED, width=1)
    td.line([(14, 4), (48, 4)], fill=AMBER, width=3)
    files.append(_save(timg, "", "card_frame_tactical.png"))
    return files


def _draw_card_icon(draw, cid):
    c = 64
    if cid == "CRD-01":
        for dx, dy in [(-18, -12), (0, 0), (18, -12)]:
            draw.ellipse((c + dx - 10, c + dy - 10, c + dx + 10, c + dy + 10), outline=CRIMSON, width=4)
        draw.line([(c, 18), (c, 42)], fill=INK, width=4)
        draw.polygon([(c - 7, 38), (c + 7, 38), (c, 50)], fill=INK)
    elif cid == "CRD-02":
        for r in (14, 28, 42):
            draw.ellipse((c - r, c - r, c + r, c + r), outline=CYAN, width=3)
        draw.polygon([(c - 4, 28), (c + 10, 28), (c + 2, 62), (c + 12, 62), (c - 10, 96), (c - 2, 66), (c - 12, 66)], fill=INK)
    elif cid == "CRD-03":
        for dx, dy, r in [(-18, 8, 22), (6, -6, 26), (22, 10, 20), (-2, 18, 22)]:
            draw.ellipse((c + dx - r, c + dy - r, c + dx + r, c + dy + r), fill=(120, 128, 122, 210), outline=INK_DIM, width=2)
    elif cid == "CRD-04":
        draw.line([(c, 98), (c, 36)], fill=INK, width=5)
        draw.ellipse((c - 7, 29, c + 7, 43), fill=CYAN)
        for r in (20, 34):
            draw.arc((c - r, 36 - r, c + r, 36 + r), 210, 330, fill=CYAN, width=4)
            draw.arc((c - r, 36 - r, c + r, 36 + r), 30, 150, fill=CYAN, width=4)
    elif cid == "CRD-05":
        draw.rectangle((c - 14, 34, c + 14, 92), fill=OLIVE, outline=INK, width=3)
        draw.ellipse((c - 6, 48, c + 6, 60), fill=AMBER)
        for r in (24, 36):
            draw.arc((c - r, c - r - 6, c + r, c + r - 6), 140, 220, fill=AMBER, width=3)
            draw.arc((c - r, c - r - 6, c + r, c + r - 6), 320, 40, fill=AMBER, width=3)
    elif cid == "CRD-06":
        draw.ellipse((c - 36, c - 36, c + 36, c + 36), outline=CRIMSON, width=5)
        draw.line([(c - 26, c - 26), (c + 26, c + 26)], fill=CRIMSON, width=6)
        draw.rectangle((c - 8, 42, c + 8, 72), fill=INK)
        draw.line([(c, 72), (c, 88)], fill=INK, width=4)
    elif cid == "CRD-07":
        draw.polygon([(c + 6, 22), (c - 18, 66), (c + 2, 66), (c - 6, 106), (c + 20, 58), (c, 58)], fill=AMBER, outline=INK, width=2)
    elif cid == "CRD-08":
        for dx in (-20, 4):
            draw.polygon([(c + dx, 36), (c + dx + 22, 64), (c + dx, 92), (c + dx + 9, 92), (c + dx + 31, 64), (c + dx + 9, 36)], fill=OLIVE, outline=INK, width=2)
    elif cid == "CRD-09":
        draw.rectangle((22, 46, 106, 82), fill=(50, 92, 98, 120), outline=CYAN, width=3)
        draw.line([(16, c), (112, c)], fill=INK, width=3)
        draw.ellipse((c - 12, c - 12, c + 12, c + 12), outline=AMBER, width=3)
    elif cid == "CRD-10":
        draw.polygon([(c, 22), (100, 38), (94, 80), (c, 108), (34, 80), (28, 38)], fill=OLIVE, outline=INK, width=4)
        draw.rectangle((c - 6, 44, c + 6, 84), fill=INK)
        draw.rectangle((c - 20, 58, c + 20, 70), fill=INK)


def build_card_icons():
    files = []
    for i in range(1, 11):
        cid = f"CRD-{i:02d}"
        img = Image.new("RGBA", (128, 128), (22, 29, 26, 255))
        d = ImageDraw.Draw(img)
        d.rectangle((4, 4, 123, 123), outline=BORDER_STEEL, width=2)
        _draw_card_icon(d, cid)
        files.append(_save(img, "cards", f"card_{i:02d}.png"))
    return files


def _draw_unit_silhouette(d, uid):
    d.ellipse((24, 96, 104, 112), fill=BORDER_MUTED, outline=BORDER_STEEL, width=2)
    col = INK
    acc = AMBER
    if uid == "unit_cmd_01":
        d.rectangle((34, 58, 94, 98), fill=col)
        d.rectangle((42, 44, 86, 60), fill=col)
        d.line([(44, 44), (38, 14)], fill=col, width=4)
        d.line([(84, 44), (90, 14)], fill=col, width=4)
        d.rectangle((46, 36, 82, 42), fill=acc)
    elif uid == "unit_reg_01":
        d.rectangle((48, 52, 80, 98), fill=col)
        d.ellipse((50, 32, 78, 56), fill=col)
        d.arc((24, 24, 62, 62), 110, 290, fill=CYAN, width=6)
        d.line([(84, 62), (84, 18)], fill=col, width=4)
    elif uid == "unit_reg_02":
        d.rectangle((46, 52, 82, 98), fill=col)
        d.ellipse((50, 32, 78, 56), fill=col)
        d.rectangle((58, 16, 70, 44), fill=CRIMSON)
        d.rectangle((48, 24, 80, 36), fill=CRIMSON)
    elif uid == "unit_reg_03":
        d.rectangle((32, 34, 96, 98), fill=col, outline=BORDER_STEEL, width=3)
        d.rectangle((44, 48, 84, 60), fill=CYAN)
    elif uid == "unit_reg_04":
        d.polygon([(36, 98), (64, 56), (92, 98)], outline=col, width=5)
        d.rectangle((46, 36, 82, 58), fill=col)
        d.rectangle((50, 28, 78, 36), fill=CYAN)
    elif uid == "unit_ast_01":
        d.ellipse((32, 84, 96, 102), fill=col)
        d.line([(50, 90), (88, 26)], fill=col, width=16)
        d.line([(68, 58), (38, 92)], fill=col, width=5)
        d.rectangle((80, 74, 104, 98), fill=acc)
    elif uid == "unit_ast_02":
        d.rectangle((22, 66, 62, 94), fill=col)
        d.rectangle((30, 56, 112, 66), fill=col)
        d.rectangle((102, 50, 116, 72), fill=CRIMSON)
        d.line([(72, 66), (86, 96)], fill=col, width=4)
    elif uid == "unit_ast_03":
        d.rectangle((30, 48, 98, 98), fill=col)
        d.ellipse((48, 28, 80, 54), fill=col)
        d.rectangle((66, 60, 112, 78), fill=CRIMSON)
    elif uid == "unit_def_01":
        d.arc((20, 28, 108, 112), 180, 360, fill=col, width=16)
        d.rectangle((24, 56, 104, 98), fill=col)
        d.rectangle((18, 44, 30, 82), fill=CYAN)
        d.rectangle((98, 44, 110, 82), fill=CYAN)
    elif uid == "unit_def_02":
        d.rectangle((24, 54, 104, 88), fill=col)
        for wx in (34, 64, 94):
            d.ellipse((wx - 10, 80, wx + 10, 100), fill=BORDER_STEEL)
        d.rectangle((38, 30, 90, 44), fill=CYAN)
    elif uid == "unit_def_03":
        d.polygon([(28, 98), (64, 48), (100, 98)], outline=col, width=7)
        d.pieslice((44, 24, 84, 64), 180, 360, fill=col)
        d.rectangle((24, 44, 42, 72), fill=acc)
        d.rectangle((86, 44, 104, 72), fill=acc)
    elif uid == "unit_sup_01":
        d.rectangle((34, 48, 72, 96), fill=col)
        d.ellipse((38, 28, 68, 52), fill=col)
        d.line([(68, 62), (104, 92)], fill=col, width=5)
        d.ellipse((90, 84, 114, 102), fill=acc)
    elif uid == "unit_sup_02":
        d.rectangle((42, 76, 86, 98), fill=col)
        d.line([(64, 76), (64, 38)], fill=col, width=4)
        d.line([(28, 38), (100, 38)], fill=col, width=5)
        d.ellipse((18, 28, 42, 48), outline=acc, width=5)
        d.ellipse((86, 28, 110, 48), outline=acc, width=5)
    elif uid == "unit_sup_03":
        d.rectangle((38, 48, 74, 96), fill=col)
        d.ellipse((42, 28, 70, 52), fill=col)
        d.ellipse((74, 54, 106, 86), outline=acc, width=6)
        d.line([(36, 56), (36, 16)], fill=CRIMSON, width=5)
    elif uid == "unit_rcn_01":
        d.line([(64, 98), (64, 30)], fill=col, width=6)
        d.line([(24, 44), (104, 44)], fill=col, width=5)
        for lx in (28, 64, 100):
            d.line([(lx, 24), (lx, 64)], fill=CYAN, width=6)
    elif uid == "unit_rcn_02":
        d.rectangle((46, 62, 82, 98), fill=col)
        d.line([(64, 62), (64, 42)], fill=col, width=6)
        d.rectangle((14, 28, 114, 48), fill=CYAN, outline=col, width=3)
    elif uid == "unit_rcn_03":
        d.rectangle((40, 62, 82, 98), fill=col)
        d.polygon([(52, 52), (104, 24), (104, 68), (52, 60)], fill=col)
        d.arc((22, 22, 58, 58), 110, 250, fill=CYAN, width=6)


UNIT_LIST = [
    ("cmd_01", GOLD_CRIMSON),
    ("reg_01", OLIVE), ("reg_02", OLIVE), ("reg_03", OLIVE), ("reg_04", OLIVE),
    ("ast_01", CRIMSON), ("ast_02", CRIMSON), ("ast_03", CRIMSON),
    ("def_01", STEEL_BLUE), ("def_02", STEEL_BLUE), ("def_03", STEEL_BLUE),
    ("sup_01", AMBER), ("sup_02", AMBER), ("sup_03", AMBER),
    ("rcn_01", CYAN), ("rcn_02", CYAN), ("rcn_03", CYAN),
]


def build_unit_badges():
    files = []
    for short_id, _ in UNIT_LIST:
        uid = f"unit_{short_id}"
        img = Image.new("RGBA", (128, 128), (22, 29, 26, 255))
        d = ImageDraw.Draw(img)
        d.rectangle((3, 3, 124, 124), outline=BORDER_STEEL, width=2)
        _draw_unit_silhouette(d, uid)
        files.append(_save(img, "units", f"{uid}.png"))
    return files


def build_unit_portraits():
    """V2 high-contrast unit silhouette dossier portraits with blueprint grid & division tab."""
    files = []
    for short_id, div_col in UNIT_LIST:
        uid = f"unit_{short_id}"
        img = Image.new("RGBA", (192, 192), (17, 23, 21, 255))
        d = ImageDraw.Draw(img)
        # Blueprint grid backdrop
        for g in range(16, 192, 16):
            d.line([(g, 0), (g, 192)], fill=(36, 48, 43, 180), width=1)
            d.line([(0, g), (192, g)], fill=(36, 48, 43, 180), width=1)
        # Outer frame
        _draw_chamfer_rect(d, (2, 2, 189, 189), 10, None, BORDER_STEEL, width=2)
        # Subtle crosshair reticle behind silhouette
        d.ellipse((46, 46, 146, 146), outline=(58, 74, 66, 180), width=1)
        d.line([(96, 24), (96, 168)], fill=(58, 74, 66, 140), width=1)
        d.line([(24, 96), (168, 96)], fill=(58, 74, 66, 140), width=1)
        # Division corner tab (top-right)
        d.polygon([(138, 4), (188, 4), (188, 54)], fill=div_col)
        # Bottom division stripe
        d.rectangle((8, 174, 183, 182), fill=div_col)
        # Scaled silhouette centered on canvas
        sil = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
        sd = ImageDraw.Draw(sil)
        _draw_unit_silhouette(sd, uid)
        sil_big = sil.resize((148, 148), resample=Image.BICUBIC)
        img.alpha_composite(sil_big, (22, 16))
        # Corner registration ticks
        d.line([(12, 12), (26, 12)], fill=INK_DIM, width=2)
        d.line([(12, 12), (12, 26)], fill=INK_DIM, width=2)
        d.line([(12, 166), (26, 166)], fill=INK_DIM, width=2)
        files.append(_save(img, "", f"unit_portrait_{short_id}.png"))
    return files


def build_division_emblems():
    divs = [
        ("COMMANDER", AMBER),
        ("REGULAR", OLIVE),
        ("ASSAULT", CRIMSON),
        ("DEFENSE", CYAN),
        ("SUPPORT", AMBER),
        ("RECON", CYAN),
    ]
    files = []
    for name, color in divs:
        img = Image.new("RGBA", (96, 96), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        _draw_chamfer_rect(d, (6, 6, 89, 89), 14, BG_DARK, color, width=4)
        c = 48
        if name == "COMMANDER":
            d.polygon([(c, 18), (58, 38), (80, 38), (62, 52), (69, 74), (c, 60), (27, 74), (34, 52), (16, 38), (38, 38)], fill=color)
        elif name == "REGULAR":
            d.polygon([(c, 28), (74, 54), (74, 68), (c, 42), (22, 68), (22, 54)], fill=color)
        elif name == "ASSAULT":
            d.polygon([(c, 18), (72, 68), (58, 68), (c, 38), (38, 68), (24, 68)], fill=color)
            d.rectangle((32, 68, 64, 76), fill=color)
        elif name == "DEFENSE":
            d.polygon([(c, 18), (76, 30), (70, 62), (c, 78), (26, 62), (20, 30)], outline=color, width=5)
        elif name == "SUPPORT":
            d.rectangle((40, 22, 56, 74), fill=color)
            d.rectangle((22, 40, 74, 56), fill=color)
        elif name == "RECON":
            d.ellipse((24, 24, 72, 72), outline=color, width=4)
            d.line([(c, 16), (c, 80)], fill=color, width=3)
            d.line([(16, c), (80, c)], fill=color, width=3)
        files.append(_save(img, "divisions", f"div_{name.lower()}.png"))
    return files


def build_status_icons():
    statuses = [
        ("burn", CRIMSON),
        ("crippled", AMBER),
        ("stunned", AMBER),
        ("jammed", CYAN),
        ("marked", CRIMSON),
        ("tracked", CYAN),
        ("cloaked", INK_DIM),
        ("shield", OLIVE),
    ]
    files = []
    for name, color in statuses:
        img = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.ellipse((4, 4, 59, 59), fill=BG_DARK, outline=color, width=3)
        c = 32
        if name == "burn":
            d.polygon([(c, 14), (44, 34), (38, 48), (26, 48), (20, 34)], fill=color)
        elif name == "crippled":
            d.line([(18, 18), (46, 46)], fill=color, width=5)
            d.line([(46, 18), (18, 46)], fill=color, width=5)
        elif name == "stunned":
            d.polygon([(34, 14), (20, 34), (32, 34), (28, 50), (44, 28), (32, 28)], fill=color)
        elif name == "jammed":
            d.arc((14, 14, 50, 50), 200, 340, fill=color, width=4)
            d.arc((20, 20, 44, 44), 200, 340, fill=color, width=3)
            d.ellipse((28, 36, 36, 44), fill=color)
        elif name == "marked":
            d.ellipse((18, 18, 46, 46), outline=color, width=3)
            d.ellipse((28, 28, 36, 36), fill=color)
        elif name == "tracked":
            d.ellipse((16, 16, 48, 48), outline=color, width=3)
            d.line([(c, 12), (c, 22)], fill=color, width=3)
            d.line([(c, 42), (c, 52)], fill=color, width=3)
            d.line([(12, c), (22, c)], fill=color, width=3)
            d.line([(42, c), (52, c)], fill=color, width=3)
        elif name == "cloaked":
            d.arc((16, 18, 48, 46), 180, 360, fill=color, width=4)
            d.line([(16, 42), (48, 22)], fill=color, width=3)
        elif name == "shield":
            d.polygon([(c, 14), (48, 22), (44, 40), (c, 50), (20, 40), (16, 22)], fill=color)
        files.append(_save(img, "status", f"status_{name}.png"))
    return files


def build_all():
    os.makedirs(OUT_DIR, exist_ok=True)
    files = []
    files.extend(build_panels())
    files.extend(build_card_icons())
    files.extend(build_unit_badges())
    files.extend(build_unit_portraits())
    files.extend(build_division_emblems())
    files.extend(build_status_icons())
    return files


if __name__ == "__main__":
    out = build_all()
    print(f"[ui_textures] Generated {len(out)} V2 UI PNG assets in {OUT_DIR}")
