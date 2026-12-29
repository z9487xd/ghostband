"""Hand-crafted PyCairo Cold War Strategic Command Card, Key Art & War-Room UI generator for GHOSTBAND.

Generates:
- All 10 redesigned global-impact tactical command card illustrations (240x160 RGBA)
- Main Menu Cold War Graphic-Novel Key Art (1920x1080 RGBA, bg_main_menu.png)
- Battlefield Command Bunker Sandtable Backdrop (1920x1080 RGBA, bg_battle_warroom.png)
- Crisp chamfered 2XKO UI textures (ui_stripe_2xko.png, ui_panel_2xko.png)

Zero AI images. 100% deterministic procedural PyCairo + Pillow art.
"""

import math
import os
import sys
import cairo
import numpy as np
from PIL import Image

ROOT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
if os.path.dirname(os.path.abspath(__file__)) not in sys.path:
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT_DIR, "assets", "ui")

INK = (0.043, 0.055, 0.078, 1.0)
BG = (0.068, 0.095, 0.135, 1.0)
TEAL = (0.180, 0.769, 0.714, 1.0)
GOLD = (0.949, 0.718, 0.020, 1.0)
CRIMSON = (0.902, 0.224, 0.275, 1.0)
CYAN = (0.298, 0.788, 0.941, 1.0)
AMBER = (0.957, 0.635, 0.380, 1.0)
VIOLET = (0.710, 0.450, 0.960, 1.0)
IVORY = (0.945, 0.937, 0.914, 1.0)
FLASH = (1.000, 0.965, 0.839, 1.0)


def _surf_to_pil(surface: cairo.ImageSurface) -> Image.Image:
    w, h = surface.get_width(), surface.get_height()
    buf = np.frombuffer(surface.get_data(), dtype=np.uint8).reshape((h, w, 4)).copy()
    b, g, r, a = buf[:, :, 0], buf[:, :, 1], buf[:, :, 2], buf[:, :, 3]
    out = np.zeros_like(buf)
    mask = a > 0
    af = a[mask].astype(np.float32) / 255.0
    out[:, :, 0][mask] = np.clip(r[mask] / af, 0, 255).astype(np.uint8)
    out[:, :, 1][mask] = np.clip(g[mask] / af, 0, 255).astype(np.uint8)
    out[:, :, 2][mask] = np.clip(b[mask] / af, 0, 255).astype(np.uint8)
    out[:, :, 3] = a
    return Image.fromarray(out, mode="RGBA")


def _new_ctx(w: int, h: int):
    surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, w, h)
    ctx = cairo.Context(surf)
    ctx.set_antialias(cairo.ANTIALIAS_BEST)
    ctx.set_line_join(cairo.LINE_JOIN_ROUND)
    ctx.set_line_cap(cairo.LINE_CAP_ROUND)
    return surf, ctx


def _poly(ctx, pts, fill_col, stroke_col=INK, lw=7.0):
    ctx.new_path()
    ctx.move_to(*pts[0])
    for pt in pts[1:]:
        ctx.line_to(*pt)
    ctx.close_path()
    if fill_col is not None:
        ctx.set_source_rgba(*fill_col)
        ctx.fill_preserve()
    if stroke_col is not None and lw > 0:
        ctx.set_source_rgba(*stroke_col)
        ctx.set_line_width(lw)
        ctx.stroke()
    else:
        ctx.new_path()


def _draw_card_backdrop(ctx, w: int, h: int, acc, code: str = ""):
    pat = cairo.RadialGradient(w * 0.5, h * 0.45, 24, w * 0.5, h * 0.5, w * 0.72)
    pat.add_color_stop_rgba(0.0, acc[0] * 0.48, acc[1] * 0.48, acc[2] * 0.48, 1.0)
    pat.add_color_stop_rgba(0.58, 0.085, 0.115, 0.165, 1.0)
    pat.add_color_stop_rgba(1.0, 0.032, 0.045, 0.070, 1.0)
    ctx.set_source(pat)
    ctx.rectangle(0, 0, w, h)
    ctx.fill()
    _poly(ctx, [(0, h * 0.78), (w, h * 0.08), (w, h * 0.44), (0, h)], (acc[0], acc[1], acc[2], 0.24), None, 0)
    ctx.set_source_rgba(acc[0], acc[1], acc[2], 0.18)
    for gx in range(24, w, 36):
        for gy in range(24, h, 36):
            ctx.arc(gx, gy, 3.0, 0, math.tau)
            ctx.fill()
    ctx.set_source_rgba(acc[0], acc[1], acc[2], 0.28)
    ctx.set_line_width(2.5)
    ctx.move_to(w * 0.5, 16)
    ctx.line_to(w * 0.5, h - 16)
    ctx.move_to(16, h * 0.5)
    ctx.line_to(w - 16, h * 0.5)
    ctx.stroke()
    if code:
        _poly(ctx, [(0, 0), (144, 0), (120, 38), (0, 38)], acc, INK, 4.5)
        ctx.select_font_face("Sans", cairo.FONT_SLANT_NORMAL, cairo.FONT_WEIGHT_BOLD)
        ctx.set_font_size(21)
        ctx.set_source_rgba(*INK)
        ctx.move_to(14, 27)
        ctx.show_text(code)


def build_card_illustrations():
    os.makedirs(OUT_DIR, exist_ok=True)
    W2, H2 = 480, 320
    accents = {
        1: CYAN,
        2: TEAL,
        3: VIOLET,
        4: CYAN,
        5: VIOLET,
        6: CRIMSON,
        7: CRIMSON,
        8: AMBER,
        9: GOLD,
        10: TEAL,
    }
    files = []
    for i in range(1, 11):
        acc = accents[i]
        surf, ctx = _new_ctx(W2, H2)
        _draw_card_backdrop(ctx, W2, H2, acc, f"CRD-{i:02d}")

        if i == 1:  # CRD-01 Orbital Omniscan
            _poly(ctx, [(70, 160), (240, 72), (410, 160), (240, 248)], (CYAN[0], CYAN[1], CYAN[2], 0.28), CYAN, 8.0)
            ctx.arc(240, 160, 62, 0, math.tau)
            ctx.set_source_rgba(*GOLD)
            ctx.fill_preserve()
            ctx.set_source_rgba(*INK)
            ctx.set_line_width(9.0)
            ctx.stroke()
            ctx.arc(240, 160, 24, 0, math.tau)
            ctx.set_source_rgba(*INK)
            ctx.fill()
            ctx.set_source_rgba(*FLASH)
            ctx.set_line_width(6.0)
            ctx.move_to(40, 160)
            ctx.line_to(440, 160)
            ctx.stroke()

        elif i == 2:  # CRD-02 Global Optical Cloak
            _poly(ctx, [(240, 34), (392, 160), (240, 286), (88, 160)], (TEAL[0], TEAL[1], TEAL[2], 0.35), TEAL, 8.0)
            _poly(ctx, [(240, 68), (344, 160), (240, 252), (136, 160)], (CYAN[0], CYAN[1], CYAN[2], 0.55), INK, 8.0)
            _poly(ctx, [(240, 108), (294, 160), (240, 212), (186, 160)], FLASH, INK, 6.0)

        elif i == 3:  # CRD-03 Global Neural Collapse
            for r in (48, 92, 134):
                ctx.arc(240, 160, r, 0, math.tau)
                ctx.set_source_rgba(VIOLET[0], VIOLET[1], VIOLET[2], 0.72)
                ctx.set_line_width(8.0)
                ctx.stroke()
            _poly(ctx, [(262, 26), (176, 168), (240, 168), (202, 294), (312, 144), (246, 144)], FLASH, INK, 9.0)

        elif i == 4:  # CRD-04 Chronos Telemetry Rewind
            ctx.arc(240, 160, 110, math.radians(35), math.radians(325))
            ctx.set_source_rgba(*CYAN)
            ctx.set_line_width(14.0)
            ctx.stroke()
            _poly(ctx, [(332, 74), (368, 128), (304, 124)], FLASH, INK, 6.0)
            for dx in (-42, 24):
                _poly(ctx, [(240 + dx, 108), (176 + dx, 160), (240 + dx, 212)], GOLD, INK, 7.0)

        elif i == 5:  # CRD-05 Dual Air-Bridge Rift
            for px, col in ((128, CYAN), (352, VIOLET)):
                ctx.save()
                ctx.translate(px, 160)
                ctx.scale(0.68, 1.0)
                ctx.arc(0, 0, 96, 0, math.tau)
                ctx.set_source_rgba(col[0], col[1], col[2], 0.35)
                ctx.fill_preserve()
                ctx.set_source_rgba(*col)
                ctx.set_line_width(12.0)
                ctx.stroke()
                ctx.arc(0, 0, 52, 0, math.tau)
                ctx.set_source_rgba(*FLASH)
                ctx.set_line_width(6.0)
                ctx.stroke()
                ctx.restore()
            ctx.set_source_rgba(*FLASH)
            ctx.set_line_width(10.0)
            ctx.move_to(128, 160)
            ctx.curve_to(200, 82, 280, 238, 352, 160)
            ctx.stroke()

        elif i == 6:  # CRD-06 Laser Containment Wall
            for px in (72, 156, 240, 324, 408):
                _poly(ctx, [(px - 16, 256), (px - 12, 76), (px + 12, 76), (px + 16, 256)], IVORY, INK, 6.0)
            for ly in (110, 160, 210):
                ctx.set_source_rgba(*CRIMSON)
                ctx.set_line_width(14.0)
                ctx.move_to(56, ly)
                ctx.line_to(424, ly)
                ctx.stroke()
                ctx.set_source_rgba(*FLASH)
                ctx.set_line_width(4.5)
                ctx.move_to(56, ly)
                ctx.line_to(424, ly)
                ctx.stroke()

        elif i == 7:  # CRD-07 Theater Cataclysm 4x4
            for bx, by, rr in [(140, 128, 48), (242, 178, 62), (344, 118, 46), (222, 92, 36)]:
                ctx.set_source_rgba(*FLASH)
                ctx.set_line_width(8.0)
                ctx.move_to(bx - 64, by - 90)
                ctx.line_to(bx, by)
                ctx.stroke()
                ctx.arc(bx, by, rr, 0, math.tau)
                ctx.set_source_rgba(*CRIMSON)
                ctx.fill_preserve()
                ctx.set_source_rgba(*INK)
                ctx.set_line_width(8.0)
                ctx.stroke()
                ctx.arc(bx, by, rr * 0.45, 0, math.tau)
                ctx.set_source_rgba(*GOLD)
                ctx.fill()

        elif i == 8:  # CRD-08 Quadrant Phase Inversion
            ctx.set_source_rgba(*IVORY)
            ctx.set_line_width(7.0)
            ctx.move_to(240, 36)
            ctx.line_to(240, 284)
            ctx.move_to(72, 160)
            ctx.line_to(408, 160)
            ctx.stroke()
            _poly(ctx, [(112, 68), (206, 68), (206, 134), (112, 134)], (AMBER[0], AMBER[1], AMBER[2], 0.72), INK, 6.0)
            _poly(ctx, [(274, 186), (368, 186), (368, 252), (274, 252)], (CYAN[0], CYAN[1], CYAN[2], 0.72), INK, 6.0)
            ctx.set_source_rgba(*FLASH)
            ctx.set_line_width(10.0)
            ctx.move_to(170, 114)
            ctx.line_to(310, 208)
            ctx.stroke()

        elif i == 9:  # CRD-09 Orbital Kinetic Rod
            ctx.set_source_rgba(*GOLD)
            ctx.set_line_width(22.0)
            ctx.move_to(316, 16)
            ctx.line_to(196, 266)
            ctx.stroke()
            ctx.set_source_rgba(*FLASH)
            ctx.set_line_width(8.0)
            ctx.move_to(316, 16)
            ctx.line_to(196, 266)
            ctx.stroke()
            ctx.arc(196, 256, 56, 0, math.tau)
            ctx.set_source_rgba(CRIMSON[0], CRIMSON[1], CRIMSON[2], 0.65)
            ctx.fill_preserve()
            ctx.set_source_rgba(*FLASH)
            ctx.set_line_width(7.0)
            ctx.stroke()

        elif i == 10:  # CRD-10 Theater Nanite Overhaul
            _poly(ctx, [(240, 34), (364, 86), (340, 224), (240, 286), (140, 224), (116, 86)], TEAL, INK, 11.0)
            _poly(ctx, [(216, 94), (264, 94), (264, 224), (216, 224)], FLASH, INK, 6.0)
            _poly(ctx, [(174, 136), (306, 136), (306, 182), (174, 182)], FLASH, INK, 6.0)

        ctx.rectangle(6, 6, W2 - 12, H2 - 12)
        ctx.set_source_rgba(*INK)
        ctx.set_line_width(14.0)
        ctx.stroke()

        p = os.path.join(OUT_DIR, f"card_art_crd_{i:02d}.png")
        _surf_to_pil(surf).resize((240, 160), resample=Image.LANCZOS).save(p)
        files.append(p)
    return files


def build_main_menu_key_art() -> str:
    """Hand-crafted 1920x1080 Cold War Graphic-Novel War-Room Key Art (ZERO AI art)."""
    import build_2d_sprites as sp

    W, H = 1920, 1080
    surf, ctx = _new_ctx(W, H)

    # 1. Deep Cold War Subterranean Slate-Navy Gradient
    bg = cairo.RadialGradient(W * 0.68, H * 0.44, 60, W * 0.56, H * 0.50, W * 0.88)
    bg.add_color_stop_rgba(0.0, 0.115, 0.210, 0.265, 1.0)
    bg.add_color_stop_rgba(0.45, 0.062, 0.095, 0.145, 1.0)
    bg.add_color_stop_rgba(1.0, 0.028, 0.038, 0.062, 1.0)
    ctx.set_source(bg)
    ctx.rectangle(0, 0, W, H)
    ctx.fill()

    # 2. Cartographic Latitude / Longitude Tactical World Grid
    ctx.set_source_rgba(0.20, 0.66, 0.72, 0.12)
    ctx.set_line_width(2.0)
    for x in range(0, W + 1, 96):
        ctx.move_to(x, 0)
        ctx.line_to(x, H)
    for y in range(0, H + 1, 96):
        ctx.move_to(0, y)
        ctx.line_to(W, y)
    ctx.stroke()

    # Concentric giant radar range arcs centered on right key-art focal point
    rx, ry = W * 0.68, H * 0.48
    for rad, alp in ((180, 0.28), (320, 0.24), (470, 0.20), (640, 0.14), (820, 0.09)):
        ctx.arc(rx, ry, rad, 0, math.tau)
        ctx.set_source_rgba(0.18, 0.78, 0.73, alp)
        ctx.set_line_width(3.0 if rad == 470 else 2.0)
        ctx.stroke()

    # Radar degree ticks around the 470px ring
    ctx.set_source_rgba(0.95, 0.72, 0.05, 0.36)
    ctx.set_line_width(2.5)
    for deg in range(0, 360, 10):
        a = math.radians(deg)
        r0 = 456 if deg % 30 == 0 else 464
        ctx.move_to(rx + math.cos(a) * r0, ry + math.sin(a) * r0)
        ctx.line_to(rx + math.cos(a) * 480, ry + math.sin(a) * 480)
    ctx.stroke()

    # 3. Bold Persona 5 / 2XKO Diagonal Graphic-Novel Ribbon Slashes behind hero squad
    _poly(ctx, [(W * 0.42, H), (W * 0.74, 0), (W * 0.92, 0), (W * 0.60, H)], (0.902, 0.224, 0.275, 0.18), None, 0)
    _poly(ctx, [(W * 0.56, H), (W * 0.88, 0), (W, 0), (W, H * 0.38), (W * 0.72, H)], (0.180, 0.769, 0.714, 0.16), None, 0)
    _poly(ctx, [(W * 0.40, H), (W * 0.72, 0), (W * 0.74, 0), (W * 0.42, H)], (0.949, 0.718, 0.020, 0.85), INK, 4.0)

    # Shinkawa sweeping ink wash arcs & halftone dot clusters
    ctx.set_source_rgba(0.03, 0.04, 0.06, 0.55)
    for k in range(5):
        ctx.set_line_width(14.0 if k % 2 == 0 else 5.0)
        ctx.move_to(W * 0.38 + k * 145, H)
        ctx.line_to(W * 0.72 + k * 145, 0)
    ctx.stroke()

    # 4. Isometric Tactical Sandtable Projection Floor under Hero Squad
    _poly(ctx, [(W * 0.36, H * 0.84), (W * 0.72, H * 0.68), (W * 1.02, H * 0.82), (W * 0.66, H * 1.02)],
          (0.065, 0.105, 0.155, 0.86), TEAL, 4.5)
    for step in range(1, 6):
        u = step / 6.0
        x0 = W * 0.36 + (W * 0.36) * u
        y0 = H * 0.84 - (H * 0.16) * u
        ctx.set_source_rgba(0.18, 0.78, 0.73, 0.25)
        ctx.set_line_width(2.0)
        ctx.move_to(x0, y0)
        ctx.line_to(x0 + W * 0.30, y0 + H * 0.14)
        ctx.stroke()

    # 5. Heroic Multi-Unit Key Art Formation (Directly rendered via our PyCairo artists!)
    # Background airborne Recon Aerostat floating high right
    ctx.save()
    ctx.translate(W * 0.77, H * 0.04)
    ctx.scale(0.88, 0.88)
    sp._draw_aerostat_unit(ctx, sp.TEAM_PALETTES["p1"], sp.DIV_COLORS["RECON"], 0, 1)
    ctx.restore()

    # Left-rear Airborne Grapple Spec-Op (SUP-03) mid-leap!
    ctx.save()
    ctx.translate(W * 0.39, H * 0.20)
    ctx.scale(1.06, 1.06)
    sp._draw_human_operator(ctx, "rappel_op", sp.TEAM_PALETTES["p1"], sp.DIV_COLORS["SUPPORT"], 2, 1)
    ctx.restore()

    # Right-rear OPFOR Shadow Blade rival (AST-04, P2 crimson!) lunging in dramatic contrast!
    ctx.save()
    ctx.translate(W * 0.70, H * 0.28)
    ctx.scale(-1.12, 1.12)
    ctx.translate(-512.0, 0.0)
    sp._draw_human_operator(ctx, "blade", sp.TEAM_PALETTES["p2"], sp.DIV_COLORS["ASSAULT"], 2, 1)
    ctx.restore()

    # Center Hero Commander (CMD-01, P1 NATO teal & gold) anchoring the composition!
    ctx.save()
    ctx.translate(W * 0.49, H * 0.24)
    ctx.scale(1.36, 1.36)
    sp._draw_human_operator(ctx, "commander", sp.TEAM_PALETTES["p1"], sp.DIV_COLORS["COMMANDER"], 0, 1)
    ctx.restore()

    # 6. Dark Left Tactical Corridor Gradient for razor-sharp menu legibility!
    left_grad = cairo.LinearGradient(0, 0, W * 0.48, 0)
    left_grad.add_color_stop_rgba(0.0, 0.028, 0.040, 0.065, 0.96)
    left_grad.add_color_stop_rgba(0.66, 0.036, 0.052, 0.082, 0.86)
    left_grad.add_color_stop_rgba(1.0, 0.036, 0.052, 0.082, 0.0)
    ctx.set_source(left_grad)
    ctx.rectangle(0, 0, W * 0.48, H)
    ctx.fill()

    # 7. Frequency Oscilloscope Waveform & Cold War Telemetry Strip along bottom
    _poly(ctx, [(0, H - 54), (W, H - 54), (W, H), (0, H)], (0.025, 0.036, 0.058, 0.92), None, 0)
    ctx.set_source_rgba(*TEAL)
    ctx.set_line_width(3.0)
    ctx.move_to(0, H - 54)
    ctx.line_to(W, H - 54)
    ctx.stroke()
    ctx.set_source_rgba(0.298, 0.895, 0.965, 0.72)
    ctx.set_line_width(2.5)
    for x in range(40, W - 40, 10):
        amp = math.sin(x * 0.024) * 14.0 * math.sin(x * 0.004) + math.cos(x * 0.07) * 5.0
        if x == 40:
            ctx.move_to(x, H - 27 + amp)
        else:
            ctx.line_to(x, H - 27 + amp)
    ctx.stroke()

    # Subtle classification watermark top-right
    ctx.select_font_face("Sans", cairo.FONT_SLANT_NORMAL, cairo.FONT_WEIGHT_BOLD)
    ctx.set_font_size(22)
    ctx.set_source_rgba(0.95, 0.72, 0.05, 0.65)
    ctx.move_to(W - 560, 52)
    ctx.show_text("CLASSIFIED // FREQ 44.82 MHz // SECTOR 7B")

    out_path = os.path.join(OUT_DIR, "bg_main_menu.png")
    _surf_to_pil(surf).save(out_path)
    return out_path


def build_battle_warroom_backdrop() -> str:
    """Hand-crafted 1920x1080 Cold War Subterranean Command Bunker Sandtable Desk."""
    W, H = 1920, 1080
    surf, ctx = _new_ctx(W, H)

    # 1. Brushed gunmetal steel tactical table surface with central spotlight vignette
    pat = cairo.RadialGradient(W * 0.5, H * 0.48, 120, W * 0.5, H * 0.5, W * 0.70)
    pat.add_color_stop_rgba(0.0, 0.105, 0.148, 0.205, 1.0)
    pat.add_color_stop_rgba(0.55, 0.058, 0.082, 0.118, 1.0)
    pat.add_color_stop_rgba(1.0, 0.026, 0.036, 0.056, 1.0)
    ctx.set_source(pat)
    ctx.rectangle(0, 0, W, H)
    ctx.fill()

    # 2. Architectural Bunker Desk Blueprint Grid + Topographic Contour Rings
    ctx.set_source_rgba(0.18, 0.52, 0.60, 0.11)
    ctx.set_line_width(1.8)
    for x in range(0, W + 1, 80):
        ctx.move_to(x, 0)
        ctx.line_to(x, H)
    for y in range(0, H + 1, 80):
        ctx.move_to(0, y)
        ctx.line_to(W, y)
    ctx.stroke()

    # Concentric radar arcs & crosshair extending from table center
    cx, cy = W * 0.5, H * 0.49
    for rad, alp in ((340, 0.22), (480, 0.18), (640, 0.13), (820, 0.09)):
        ctx.arc(cx, cy, rad, 0, math.tau)
        ctx.set_source_rgba(0.18, 0.77, 0.72, alp)
        ctx.set_line_width(2.5 if rad == 480 else 1.8)
        ctx.stroke()

    # Brass degree ticks around 480px perimeter ring
    ctx.set_source_rgba(0.94, 0.72, 0.05, 0.24)
    ctx.set_line_width(2.2)
    for deg in range(0, 360, 5):
        a = math.radians(deg)
        r0 = 466 if deg % 15 == 0 else 474
        ctx.move_to(cx + math.cos(a) * r0, cy + math.sin(a) * r0)
        ctx.line_to(cx + math.cos(a) * 486, cy + math.sin(a) * 486)
    ctx.stroke()

    # 3. Engraved Compass Rose in bottom-left table corner & telemetry dossier block top-right
    crx, cry = 188, H - 186
    ctx.arc(crx, cry, 84, 0, math.tau)
    ctx.set_source_rgba(0.94, 0.72, 0.05, 0.22)
    ctx.set_line_width(3.0)
    ctx.stroke()
    for a_deg in (0, 90, 180, 270):
        a = math.radians(a_deg)
        _poly(ctx, [
            (crx + math.cos(a) * 76, cry + math.sin(a) * 76),
            (crx + math.cos(a + 1.57) * 12, cry + math.sin(a + 1.57) * 12),
            (crx - math.cos(a) * 14, cry - math.sin(a) * 14),
            (crx + math.cos(a - 1.57) * 12, cry + math.sin(a - 1.57) * 12),
        ], (0.94, 0.72, 0.05, 0.24), None, 0)

    # 4. Heavy Armored Steel Desk Frame & Corner Rivet Plates
    for bx, by, sx, sy in ((32, 32, 1, 1), (W - 32, 32, -1, 1), (32, H - 32, 1, -1), (W - 32, H - 32, -1, -1)):
        ctx.set_source_rgba(0.18, 0.77, 0.72, 0.45)
        ctx.set_line_width(5.0)
        ctx.move_to(bx, by + sy * 92)
        ctx.line_to(bx, by)
        ctx.line_to(bx + sx * 120, by)
        ctx.stroke()
        ctx.arc(bx + sx * 24, by + sy * 24, 7.0, 0, math.tau)
        ctx.set_source_rgba(0.55, 0.64, 0.74, 0.55)
        ctx.fill()

    # Diagonal hazard accent strips on far left & right bunker margins
    for y in range(160, H - 160, 44):
        _poly(ctx, [(0, y), (18, y - 12), (18, y + 6), (0, y + 18)], (0.94, 0.72, 0.05, 0.22), None, 0)
        _poly(ctx, [(W - 18, y - 12), (W, y), (W, y + 18), (W - 18, y + 6)], (0.90, 0.22, 0.27, 0.22), None, 0)

    # Technical stencil labels etched onto table surface
    ctx.select_font_face("Sans", cairo.FONT_SLANT_NORMAL, cairo.FONT_WEIGHT_BOLD)
    ctx.set_font_size(18)
    ctx.set_source_rgba(0.45, 0.76, 0.80, 0.34)
    ctx.move_to(72, 92)
    ctx.show_text("GHOSTBAND // SUBTERRANEAN COMMAND TABLE 07")
    ctx.move_to(W - 520, H - 62)
    ctx.show_text("GRID 8x8 // ELECTRONIC WARFARE THEATER")

    out_path = os.path.join(OUT_DIR, "bg_battle_warroom.png")
    _surf_to_pil(surf).save(out_path)
    return out_path


def build_2xko_panels():
    os.makedirs(OUT_DIR, exist_ok=True)
    files = []
    surf, ctx = _new_ctx(256, 64)
    ctx.rectangle(0, 0, 256, 64)
    ctx.set_source_rgba(*BG)
    ctx.fill()
    for x in range(-64, 320, 48):
        _poly(ctx, [(x, 64), (x + 28, 0), (x + 48, 0), (x + 20, 64)], (0.114, 0.149, 0.200, 1.0), None, 0)
    ctx.set_source_rgba(*TEAL)
    ctx.set_line_width(5.0)
    ctx.move_to(0, 61)
    ctx.line_to(256, 61)
    ctx.stroke()
    p_stripe = os.path.join(OUT_DIR, "ui_stripe_2xko.png")
    _surf_to_pil(surf).save(p_stripe)
    files.append(p_stripe)

    surf, ctx = _new_ctx(128, 128)
    pts = [(12, 3), (124, 3), (124, 115), (115, 124), (3, 124), (3, 12)]
    _poly(ctx, pts, (0.075, 0.098, 0.133, 0.96), INK, 5.0)
    ctx.set_source_rgba(*TEAL)
    ctx.set_line_width(4.0)
    ctx.move_to(12, 4)
    ctx.line_to(48, 4)
    ctx.stroke()
    p_panel = os.path.join(OUT_DIR, "ui_panel_2xko.png")
    _surf_to_pil(surf).save(p_panel)
    files.append(p_panel)
    return files


def build_all():
    c = build_card_illustrations()
    p = build_2xko_panels()
    mm = build_main_menu_key_art()
    wr = build_battle_warroom_backdrop()
    return c + p + [mm, wr]


if __name__ == "__main__":
    out = build_all()
    print(f"[build_2d_ui] Generated {len(out)} hand-crafted PyCairo UI, card & key-art assets in {OUT_DIR}")
