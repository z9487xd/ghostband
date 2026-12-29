#!/usr/bin/env python3
"""
18 Bespoke External 2XKO Painterly VFX Flipbook Generators (Zero AI Images).
Generates role-specific 4x2 (1536x768) hand-crafted cel-shaded VFX sheets for
Sniper Scope, AP Bullet Pierce, Medical Syringe, Mortar Barrage, Flashbang,
Claymore Tripwire, Repair Drone, Grapple Zip-Lines, Compass DF, SAR Radar Strip,
EM Tracking Tag, Armored Shock Ram, APS Flak Intercept, Chrono Clock Rewind,
Optical-Camo Cloak Prism, Spy Satellite, Laser Containment Wall, and Quad Swap.

Channel encoding matches vfx_2xko_cel.gdshader:
  R = Cel luminance / core heat (0..255)
  G = Sumi-e ink outline & negative-space detail (0..255)
  B = Secondary accent flare / sparks / laser highlight (0..255)
  A = Alpha mask (0..255)
"""

import math
import os
import cairo
import numpy as np
from PIL import Image, ImageFilter

FRAME_W = 384
FRAME_H = 384
COLS = 4
ROWS = 2
OUT_DIR = os.path.join(
    os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
    "assets",
    "vfx",
    "2xko",
)


def _new_ctx():
    surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, FRAME_W, FRAME_H)
    ctx = cairo.Context(surf)
    ctx.set_antialias(cairo.ANTIALIAS_BEST)
    ctx.set_line_join(cairo.LINE_JOIN_MITER)
    ctx.set_line_cap(cairo.LINE_CAP_SQUARE)
    return surf, ctx


def _surf_to_rgba(surf):
    arr = np.frombuffer(surf.get_data(), dtype=np.uint8).reshape((FRAME_H, FRAME_W, 4)).copy()
    # Cairo ARGB32 little-endian is BGRA premultiplied
    b = arr[:, :, 0].astype(np.float32)
    g = arr[:, :, 1].astype(np.float32)
    r = arr[:, :, 2].astype(np.float32)
    a = arr[:, :, 3].astype(np.float32)
    nz = a > 1.0
    out = np.zeros_like(arr)
    out[:, :, 0][nz] = np.clip(r[nz] * 255.0 / a[nz], 0, 255)
    out[:, :, 1][nz] = np.clip(g[nz] * 255.0 / a[nz], 0, 255)
    out[:, :, 2][nz] = np.clip(b[nz] * 255.0 / a[nz], 0, 255)
    out[:, :, 3] = arr[:, :, 3]
    return out


def _add_sumi_ink(rgba, radius=5):
    """Wrap arbitrary alpha silhouette with bold hand-inked sumi-e contour in G channel."""
    alpha_img = Image.fromarray(rgba[:, :, 3], mode="L")
    dil = np.array(alpha_img.filter(ImageFilter.MaxFilter(radius * 2 + 1)), dtype=np.float32)
    a_orig = rgba[:, :, 3].astype(np.float32)
    rim = np.clip(dil - a_orig * 0.72, 0.0, 255.0)
    out = rgba.copy()
    out[:, :, 1] = np.clip(np.maximum(out[:, :, 1].astype(np.float32), rim), 0, 255).astype(np.uint8)
    out[:, :, 3] = np.clip(np.maximum(a_orig, dil), 0, 255).astype(np.uint8)
    # Darken R where rim ink dominates so shader renders razor-black contour
    ink_mask = rim > 120.0
    out[:, :, 0][ink_mask] = np.minimum(out[:, :, 0][ink_mask], 25)
    return out


def _taper_poly(ctx, pts, w_start, w_end):
    """Draw a sharp 2XKO tapered polygonal ink ribbon along polyline pts."""
    if len(pts) < 2:
        return
    left, right = [], []
    n = len(pts)
    for i, (x, y) in enumerate(pts):
        t = i / max(1, n - 1)
        w = w_start * (1.0 - t) + w_end * t
        if i == 0:
            dx, dy = pts[1][0] - x, pts[1][1] - y
        elif i == n - 1:
            dx, dy = x - pts[i - 1][0], y - pts[i - 1][1]
        else:
            dx, dy = pts[i + 1][0] - pts[i - 1][0], pts[i + 1][1] - pts[i - 1][1]
        ln = max(1e-5, math.hypot(dx, dy))
        nx, ny = -dy / ln, dx / ln
        left.append((x + nx * w, y + ny * w))
        right.append((x - nx * w, y - ny * w))
    poly = left + list(reversed(right))
    ctx.move_to(poly[0][0], poly[0][1])
    for px, py in poly[1:]:
        ctx.line_to(px, py)
    ctx.close_path()
    ctx.fill()


def _save_sheet(name, frame_fn):
    sheet = Image.new("RGBA", (FRAME_W * COLS, FRAME_H * ROWS), (0, 0, 0, 0))
    for i in range(COLS * ROWS):
        t = i / float(COLS * ROWS - 1)
        rgba = frame_fn(i, t)
        img = Image.fromarray(rgba, mode="RGBA")
        sheet.paste(img, ((i % COLS) * FRAME_W, (i // COLS) * FRAME_H))
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, name)
    sheet.save(path)
    return path


# ---------------------------------------------------------------------------
# 1. SNIPER TELESCOPIC SCOPE (AST-02 / RCN-05)
# ---------------------------------------------------------------------------
def _frame_scope(idx, t):
    surf, ctx = _new_ctx()
    cx, cy = 192.0, 192.0
    # Zooms in tightly & snaps dead center
    r_outer = 166.0 - 26.0 * math.sin(min(1.0, t * 1.4) * math.pi * 0.5)
    rot = (1.0 - t) * 0.55

    # Heavy tactical bezel ring (mid cel)
    ctx.set_source_rgba(0.55, 0.12, 0.15, 0.96)
    ctx.set_line_width(14.0)
    ctx.arc(cx, cy, r_outer, 0, math.tau)
    ctx.stroke()

    # Rotating segmented mil-ring ticks (accent B)
    ctx.save()
    ctx.translate(cx, cy)
    ctx.rotate(rot)
    for k in range(12):
        a = k * math.tau / 12.0
        r1 = r_outer - (24.0 if k % 3 == 0 else 13.0)
        r2 = r_outer - 3.0
        ctx.set_source_rgba(0.95, 0.0, 0.90 if k % 3 == 0 else 0.35, 1.0)
        ctx.set_line_width(6.0 if k % 3 == 0 else 3.0)
        ctx.move_to(math.cos(a) * r1, math.sin(a) * r1)
        ctx.line_to(math.cos(a) * r2, math.sin(a) * r2)
        ctx.stroke()
    ctx.restore()

    # Crosshair stadia lines + mil-dots
    gap = max(12.0, 56.0 * (1.0 - t * 1.15))
    ctx.set_source_rgba(0.92, 0.05, 0.30, 1.0)
    ctx.set_line_width(4.5)
    for dx, dy in [(1, 0), (-1, 0), (0, 1), (0, -1)]:
        ctx.move_to(cx + dx * gap, cy + dy * gap)
        ctx.line_to(cx + dx * (r_outer - 6.0), cy + dy * (r_outer - 6.0))
        ctx.stroke()
        for m in range(1, 5):
            px = cx + dx * (gap + m * 22.0)
            py = cy + dy * (gap + m * 22.0)
            ctx.arc(px, py, 3.8, 0, math.tau)
            ctx.fill()

    # Inner diamond lock-on jaws snapping shut on frames 4..7
    jaw_d = 95.0 * (1.0 - min(1.0, t * 1.35)) + 26.0
    ctx.set_source_rgba(1.0, 0.0, 1.0, 1.0)
    for sx, sy in [(-1, -1), (1, -1), (1, 1), (-1, 1)]:
        px, py = cx + sx * jaw_d, cy + sy * jaw_d
        ctx.move_to(px, py - sy * 22.0)
        ctx.line_to(px, py)
        ctx.line_to(px - sx * 22.0, py)
        ctx.set_line_width(7.0)
        ctx.stroke()

    # Center blazing laser lock dot & lens glint flare on late frames
    dot_r = 7.0 + (12.0 if idx >= 5 else 0.0)
    ctx.set_source_rgba(1.0, 0.0, 1.0, 1.0)
    ctx.arc(cx, cy, dot_r, 0, math.tau)
    ctx.fill()
    if idx >= 4:
        fl = 65.0 + 95.0 * ((idx - 3) / 4.0)
        ctx.set_source_rgba(1.0, 0.0, 0.85, 0.96)
        _taper_poly(ctx, [(cx - fl, cy), (cx, cy), (cx + fl, cy)], 1.0, 1.0)
        ctx.move_to(cx - fl, cy)
        ctx.line_to(cx, cy - 11.0)
        ctx.line_to(cx + fl, cy)
        ctx.line_to(cx, cy + 11.0)
        ctx.close_path()
        ctx.fill()

    return _add_sumi_ink(_surf_to_rgba(surf), radius=4)


# ---------------------------------------------------------------------------
# 2. ARMOR-PIERCING TUNGSTEN ROUND SHATTERING PLATES (AST-02 / CRD-09)
# ---------------------------------------------------------------------------
def _frame_bullet_pierce(idx, t):
    surf, ctx = _new_ctx()
    cy = 192.0
    bx = 42.0 + t * 305.0

    # 3 vertical armor plates that shatter as the supersonic AP round rips through!
    plate_xs = [110.0, 192.0, 274.0]
    for pi, px in enumerate(plate_xs):
        hit = bx >= px - 12.0
        ctx.set_source_rgba(0.42, 0.20, 0.20, 0.94)
        if not hit:
            ctx.rectangle(px - 8.0, cy - 120.0, 16.0, 240.0)
            ctx.fill()
        else:
            dt = min(1.0, (bx - px + 12.0) / 140.0)
            # Top & bottom split halves recoiling outward
            ctx.save()
            ctx.translate(px + dt * 16.0, cy - 68.0 - dt * 28.0)
            ctx.rotate(-dt * 0.45)
            ctx.rectangle(-8.0, -56.0, 16.0, 96.0)
            ctx.fill()
            ctx.restore()
            ctx.save()
            ctx.translate(px + dt * 16.0, cy + 68.0 + dt * 28.0)
            ctx.rotate(dt * 0.45)
            ctx.rectangle(-8.0, -40.0, 16.0, 96.0)
            ctx.fill()
            ctx.restore()
            # Spall shards bursting forward
            ctx.set_source_rgba(1.0, 0.0, 0.95, 1.0)
            for si in range(5):
                ang = -0.7 + si * 0.35 + pi * 0.12
                dist = 20.0 + dt * (95.0 + (si % 3) * 28.0)
                sx = px + math.cos(ang) * dist
                sy = cy + math.sin(ang) * dist
                _taper_poly(ctx, [(sx - math.cos(ang) * 26.0, sy - math.sin(ang) * 26.0), (sx, sy)], 6.5, 1.0)

    # Supersonic Mach shock-cone wake trailing behind bullet
    ctx.set_source_rgba(0.88, 0.0, 0.72, 0.95)
    _taper_poly(ctx, [(max(8.0, bx - 220.0), cy), (bx - 20.0, cy)], 4.0, 22.0)
    # Angled Mach V-wings
    ctx.set_source_rgba(1.0, 0.0, 0.95, 0.95)
    for sy in (-1.0, 1.0):
        _taper_poly(
            ctx,
            [(bx + 12.0, cy), (bx - 75.0, cy + sy * 58.0), (bx - 135.0, cy + sy * 102.0)],
            11.0,
            1.5,
        )

    # Razor-sharp AP tungsten warhead silhouette
    ctx.set_source_rgba(1.0, 0.0, 0.25, 1.0)
    ctx.move_to(bx + 36.0, cy)
    ctx.line_to(bx - 16.0, cy - 16.0)
    ctx.line_to(bx - 30.0, cy - 10.0)
    ctx.line_to(bx - 30.0, cy + 10.0)
    ctx.line_to(bx - 16.0, cy + 16.0)
    ctx.close_path()
    ctx.fill()

    return _add_sumi_ink(_surf_to_rgba(surf), radius=4)


# ---------------------------------------------------------------------------
# 3. FIELD MEDICAL SYRINGE INJECTION + BIO-CROSS & EKG PULSE (REG-02 / SUP-05 / CRD-10)
# ---------------------------------------------------------------------------
def _frame_syringe(idx, t):
    surf, ctx = _new_ctx()
    # Diagonal giant stylized syringe plunging from top-right to center-left!
    plunge = min(1.0, t * 1.45)
    ctx.save()
    ctx.translate(192.0, 192.0)
    ctx.rotate(-0.68)

    # Syringe body barrel
    slide = -45.0 * (1.0 - plunge)
    ctx.set_source_rgba(0.55, 0.15, 0.25, 0.96)
    ctx.rectangle(-75.0 + slide, -28.0, 150.0, 56.0)
    ctx.fill()

    # Glowing serum level emptying as plunger slams in!
    serum_w = max(14.0, 132.0 * (1.0 - t * 0.78))
    ctx.set_source_rgba(0.95, 0.0, 0.85, 1.0)
    ctx.rectangle(-68.0 + slide, -20.0, serum_w, 40.0)
    ctx.fill()

    # Measurement ticks on barrel
    ctx.set_source_rgba(0.08, 0.95, 0.0, 1.0)
    ctx.set_line_width(4.0)
    for k in range(5):
        tx = -52.0 + k * 24.0 + slide
        ctx.move_to(tx, -24.0)
        ctx.line_to(tx, -6.0)
        ctx.stroke()

    # Plunger rod slamming inward
    pl_x = 75.0 + (1.0 - plunge) * 65.0 + slide
    ctx.set_source_rgba(0.85, 0.0, 0.45, 1.0)
    ctx.rectangle(75.0 + slide, -8.0, pl_x - (75.0 + slide) + 18.0, 16.0)
    ctx.fill()
    ctx.rectangle(pl_x + 14.0, -34.0, 14.0, 68.0)
    ctx.fill()

    # Tapered steel needle tip
    ctx.set_source_rgba(1.0, 0.0, 0.55, 1.0)
    ctx.move_to(-75.0 + slide, -10.0)
    ctx.line_to(-155.0 + slide, 0.0)
    ctx.line_to(-75.0 + slide, 10.0)
    ctx.close_path()
    ctx.fill()
    ctx.restore()

    # Bio-serum spray + bold floating medical crosses + EKG heartbeat waveform!
    if idx >= 2:
        st = (idx - 1) / 6.0
        # Bold medical crosses bursting outward
        crosses = [
            (92.0 - st * 48.0, 265.0 + st * 32.0, 22.0),
            (142.0 - st * 35.0, 310.0 + st * 22.0, 16.0),
            (255.0 + st * 48.0, 118.0 - st * 34.0, 20.0),
            (300.0 + st * 35.0, 248.0 + st * 28.0, 18.0),
            (105.0 - st * 28.0, 130.0 - st * 32.0, 15.0),
        ]
        for mx, my, ms in crosses:
            ctx.set_source_rgba(1.0, 0.0, 0.90, 1.0)
            ctx.rectangle(mx - ms * 0.28, my - ms, ms * 0.56, ms * 2.0)
            ctx.rectangle(mx - ms, my - ms * 0.28, ms * 2.0, ms * 0.56)
            ctx.fill()

        # Crisp EKG pulse wave racing across lower half
        ekg = [
            (24.0, 298.0), (96.0, 298.0), (122.0, 276.0), (144.0, 326.0),
            (172.0, 210.0), (198.0, 344.0), (226.0, 286.0), (252.0, 298.0),
            (360.0, 298.0),
        ]
        n_show = max(2, int(len(ekg) * min(1.0, st * 1.35)))
        ctx.set_source_rgba(1.0, 0.0, 1.0, 1.0)
        _taper_poly(ctx, ekg[:n_show], 5.0, 9.0)

    return _add_sumi_ink(_surf_to_rgba(surf), radius=4)


# ---------------------------------------------------------------------------
# 4. PARABOLIC MORTAR / CLUSTER ARTILLERY SHELLS (AST-01 / CRD-07)
# ---------------------------------------------------------------------------
def _frame_mortar_shell(idx, t):
    surf, ctx = _new_ctx()
    shells = [
        (78.0, -45.0, 0.0, 1.05),
        (192.0, -90.0, 0.14, 1.25),
        (302.0, -65.0, 0.26, 0.98),
    ]
    for sx0, sy0, d0, sc in shells:
        lt = max(0.0, min(1.0, (t - d0) / 0.72))
        if lt <= 0.01:
            continue
        x = sx0 + lt * 32.0
        y = sy0 + (lt ** 1.55) * 410.0
        # Inked smoke contrail ribbon behind shell
        ctx.set_source_rgba(0.62, 0.15, 0.65, 0.92)
        _taper_poly(ctx, [(sx0 - 16.0, max(8.0, y - 165.0)), (x - 8.0, y - 22.0)], 3.0, 18.0 * sc)
        # Warhead body + tail fins
        ctx.save()
        ctx.translate(x, y)
        ctx.rotate(0.14)
        ctx.scale(sc, sc)
        ctx.set_source_rgba(0.95, 0.0, 0.30, 1.0)
        ctx.move_to(0.0, 34.0)
        ctx.line_to(14.0, 2.0)
        ctx.line_to(12.0, -26.0)
        ctx.line_to(-12.0, -26.0)
        ctx.line_to(-14.0, 2.0)
        ctx.close_path()
        ctx.fill()
        # Tail stabilizer fins (accent)
        ctx.set_source_rgba(1.0, 0.0, 0.95, 1.0)
        ctx.move_to(-18.0, -40.0)
        ctx.line_to(18.0, -40.0)
        ctx.line_to(12.0, -22.0)
        ctx.line_to(-12.0, -22.0)
        ctx.close_path()
        ctx.fill()
        ctx.restore()

        # Ground impact shock ring once shell hits lower zone
        if lt > 0.72:
            ir = (lt - 0.72) / 0.28
            ctx.set_source_rgba(1.0, 0.0, 0.95, 0.95)
            ctx.set_line_width(9.0 * (1.0 - ir * 0.5))
            ctx.save()
            ctx.translate(x, 336.0)
            ctx.scale(1.0, 0.35)
            ctx.arc(0, 0, 24.0 + ir * 88.0, 0, math.tau)
            ctx.stroke()
            ctx.restore()

    return _add_sumi_ink(_surf_to_rgba(surf), radius=4)


# ---------------------------------------------------------------------------
# 5. FLASHBANG CANISTER + PRISMATIC STARBURST SHATTER (AST-03)
# ---------------------------------------------------------------------------
def _frame_flashbang(idx, t):
    surf, ctx = _new_ctx()
    cx, cy = 192.0, 192.0
    if idx <= 2:
        # Tumbling hexagonal stun grenade + flying safety spoon & pin ring!
        gx = 85.0 + t * 290.0
        gy = 240.0 - math.sin(t * 2.8) * 115.0
        ctx.save()
        ctx.translate(gx, gy)
        ctx.rotate(idx * 0.95)
        ctx.set_source_rgba(0.65, 0.12, 0.35, 1.0)
        ctx.rectangle(-20.0, -38.0, 40.0, 76.0)
        ctx.fill()
        ctx.set_source_rgba(1.0, 0.0, 0.95, 1.0)
        ctx.rectangle(-22.0, -14.0, 44.0, 12.0)
        ctx.rectangle(-22.0, 8.0, 44.0, 12.0)
        ctx.fill()
        # Pin ring flying off
        ctx.set_line_width(5.0)
        ctx.arc(38.0 + idx * 14.0, -32.0 - idx * 10.0, 13.0, 0, math.tau)
        ctx.stroke()
        ctx.restore()
    else:
        # Blinding asymmetric jagged prism burst + acoustic tinnitus rings!
        bt = (idx - 2) / 5.0
        spikes = 14
        ctx.set_source_rgba(1.0, 0.0, 0.95, 1.0)
        ctx.move_to(cx, cy)
        pts = []
        for k in range(spikes * 2):
            a = k * math.tau / (spikes * 2) + 0.12
            if k % 2 == 0:
                r = (110.0 + ((k * 37) % 72)) * (0.55 + bt * 0.52)
            else:
                r = 30.0 + bt * 26.0
            pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
        ctx.move_to(pts[0][0], pts[0][1])
        for px, py in pts[1:]:
            ctx.line_to(px, py)
        ctx.close_path()
        ctx.fill()

        # Inner blinding pure-white star core
        ctx.set_source_rgba(1.0, 0.0, 0.15, 1.0)
        ctx.arc(cx, cy, 42.0 * (1.0 - bt * 0.35), 0, math.tau)
        ctx.fill()

        # Jagged acoustic tinnitus shock rings
        for ring_i in range(2):
            rr = 72.0 + bt * 105.0 + ring_i * 34.0
            ctx.set_source_rgba(0.95, 0.0, 1.0, 0.92)
            ctx.set_line_width(7.0 - ring_i * 2.5)
            ctx.arc(cx, cy, min(176.0, rr), 0, math.tau)
            ctx.stroke()

    return _add_sumi_ink(_surf_to_rgba(surf), radius=4)


# ---------------------------------------------------------------------------
# 6. CLAYMORE TRIPWIRE LASER GRID + DIRECTIONAL PELLET BLAST (SUP-01)
# ---------------------------------------------------------------------------
def _frame_claymore(idx, t):
    surf, ctx = _new_ctx()
    cx, cy = 192.0, 278.0
    # Criss-crossing red laser tripwire mesh
    ctx.set_source_rgba(1.0, 0.0, 1.0, 0.95)
    wires = [
        ((24, 340), (360, 165)),
        ((24, 210), (360, 325)),
        ((70, 360), (315, 95)),
    ]
    for p0, p1 in wires:
        if idx < 4:
            ctx.set_line_width(5.5 if idx == 3 else 3.5)
            ctx.move_to(p0[0], p0[1])
            ctx.line_to(p1[0], p1[1])
            ctx.stroke()

    # Curved Claymore directional mine silhouette
    ctx.set_source_rgba(0.48, 0.18, 0.25, 1.0)
    ctx.move_to(cx - 56.0, cy - 12.0)
    ctx.curve_to(cx - 20.0, cy - 34.0, cx + 20.0, cy - 34.0, cx + 56.0, cy - 12.0)
    ctx.line_to(cx + 52.0, cy + 32.0)
    ctx.line_to(cx - 52.0, cy + 32.0)
    ctx.close_path()
    ctx.fill()
    # Scissor legs
    ctx.set_line_width(7.0)
    ctx.move_to(cx - 38.0, cy + 30.0)
    ctx.line_to(cx - 52.0, cy + 68.0)
    ctx.move_to(cx + 38.0, cy + 30.0)
    ctx.line_to(cx + 52.0, cy + 68.0)
    ctx.stroke()

    # Directional fan-shaped tungsten pellet cone blast on frames 3..7!
    if idx >= 3:
        bt = (idx - 2) / 5.0
        # Cone flash wedge
        ctx.set_source_rgba(0.95, 0.0, 0.85, 0.92)
        fan_r = 120.0 + bt * 155.0
        ctx.move_to(cx, cy - 22.0)
        ctx.line_to(cx - fan_r * 0.78, cy - 22.0 - fan_r * 0.82)
        ctx.line_to(cx + fan_r * 0.78, cy - 22.0 - fan_r * 0.82)
        ctx.close_path()
        ctx.fill()
        # High-velocity shrapnel streaks shooting upward in 60-deg arc
        for k in range(11):
            ang = -math.pi * 0.5 + (k - 5) * 0.14
            d1 = 38.0 + bt * 140.0 + (k % 3) * 24.0
            d2 = min(310.0, d1 + 78.0)
            ctx.set_source_rgba(1.0, 0.0, 1.0 if k % 2 == 0 else 0.25, 1.0)
            _taper_poly(
                ctx,
                [
                    (cx + math.cos(ang) * d1, cy - 22.0 + math.sin(ang) * d1),
                    (cx + math.cos(ang) * d2, cy - 22.0 + math.sin(ang) * d2),
                ],
                3.0,
                9.5,
            )

    return _add_sumi_ink(_surf_to_rgba(surf), radius=4)


# ---------------------------------------------------------------------------
# 7. QUADCOPTER REPAIR / EXTRACTION DRONE + DROP BEAM (SUP-02 / SUP-04 / CRD-10)
# ---------------------------------------------------------------------------
def _frame_drone_drop(idx, t):
    surf, ctx = _new_ctx()
    cx = 192.0 + math.sin(t * math.pi * 2.0) * 14.0
    cy = 104.0 - math.sin(t * math.pi) * 16.0

    # Downward glowing emerald/gold airdrop tractor beam
    beam_w = 48.0 + 78.0 * min(1.0, t * 1.4)
    ctx.set_source_rgba(0.75, 0.0, 0.92, 0.88)
    ctx.move_to(cx - 28.0, cy + 20.0)
    ctx.line_to(cx + 28.0, cy + 20.0)
    ctx.line_to(cx + beam_w, 362.0)
    ctx.line_to(cx - beam_w, 362.0)
    ctx.close_path()
    ctx.fill()

    # Descending supply/med canister with bold cross emblem
    pod_y = cy + 36.0 + t * 185.0
    ctx.set_source_rgba(1.0, 0.0, 0.35, 1.0)
    ctx.rectangle(cx - 28.0, pod_y - 22.0, 56.0, 44.0)
    ctx.fill()
    ctx.set_source_rgba(0.08, 0.95, 0.95, 1.0)
    ctx.rectangle(cx - 5.0, pod_y - 14.0, 10.0, 28.0)
    ctx.rectangle(cx - 14.0, pod_y - 5.0, 28.0, 10.0)
    ctx.fill()

    # Bold quadcopter chassis & rotor arms
    ctx.set_source_rgba(0.50, 0.15, 0.25, 1.0)
    ctx.move_to(cx - 108.0, cy - 6.0)
    ctx.line_to(cx + 108.0, cy - 6.0)
    ctx.line_to(cx + 96.0, cy + 12.0)
    ctx.line_to(cx - 96.0, cy + 12.0)
    ctx.close_path()
    ctx.fill()
    ctx.rectangle(cx - 38.0, cy - 18.0, 76.0, 36.0)
    ctx.fill()

    # Spinning rotor motion-blur ellipses (alternating spin frames!)
    for rx in (-104.0, -56.0, 56.0, 104.0):
        rw = 38.0 if (idx % 2 == 0) else 26.0
        ctx.set_source_rgba(1.0, 0.0, 0.95, 0.95)
        ctx.save()
        ctx.translate(cx + rx, cy - 22.0)
        ctx.scale(1.0, 0.24)
        ctx.arc(0, 0, rw, 0, math.tau)
        ctx.fill()
        ctx.restore()

    return _add_sumi_ink(_surf_to_rgba(surf), radius=4)


# ---------------------------------------------------------------------------
# 8. RAPPEL OFFICER TWIN GRAPPLE ZIP-LINES + SPEED CHEVRONS (SUP-03 / CRD-05)
# ---------------------------------------------------------------------------
def _frame_grapple_zip(idx, t):
    surf, ctx = _new_ctx()
    # Two taut high-tension steel rappel cables snapping across diagonal screen
    for i_c, (y0, y1) in enumerate([(82.0, 250.0), (142.0, 315.0)]):
        ctx.set_source_rgba(0.95, 0.0, 0.90 if i_c == 0 else 0.45, 1.0)
        _taper_poly(ctx, [(14.0, y0), (370.0, y1)], 8.5, 4.5)

    # Pulley spark burst racing along the top cable!
    px = 45.0 + t * 295.0
    py = 82.0 + t * 168.0
    ctx.set_source_rgba(1.0, 0.0, 1.0, 1.0)
    for k in range(7):
        ang = math.pi + (k - 3) * 0.22
        dist = 36.0 + (k % 3) * 28.0
        _taper_poly(ctx, [(px, py), (px + math.cos(ang) * dist, py + math.sin(ang) * dist)], 7.0, 1.0)

    # Three giant kinetic forward-mobility chevrons surging across screen!
    for k in range(3):
        cx = ((70.0 + k * 110.0 + t * 180.0) % 340.0) + 22.0
        cy = 192.0 + (k - 1) * 32.0
        ctx.set_source_rgba(0.92 if k != 1 else 1.0, 0.0, 0.88 if k == 1 else 0.40, 0.95)
        ctx.move_to(cx - 38.0, cy - 58.0)
        ctx.line_to(cx + 28.0, cy)
        ctx.line_to(cx - 38.0, cy + 58.0)
        ctx.line_to(cx - 6.0, cy + 58.0)
        ctx.line_to(cx + 58.0, cy)
        ctx.line_to(cx - 6.0, cy - 58.0)
        ctx.close_path()
        ctx.fill()

    return _add_sumi_ink(_surf_to_rgba(surf), radius=4)


# ---------------------------------------------------------------------------
# 9. RADIO DIRECTION-FINDING 8-SECTOR COMPASS ROSE (RCN-01)
# ---------------------------------------------------------------------------
def _frame_compass_df(idx, t):
    surf, ctx = _new_ctx()
    cx, cy = 192.0, 192.0
    # 8-sector military azimuth ring
    ctx.set_source_rgba(0.50, 0.12, 0.35, 0.94)
    ctx.set_line_width(12.0)
    ctx.arc(cx, cy, 156.0, 0, math.tau)
    ctx.stroke()

    for s in range(8):
        a = s * math.tau / 8.0
        ctx.set_source_rgba(0.75, 0.08, 0.60, 0.92)
        ctx.set_line_width(5.0 if s % 2 == 0 else 2.5)
        ctx.move_to(cx + math.cos(a) * 116.0, cy + math.sin(a) * 116.0)
        ctx.line_to(cx + math.cos(a) * 158.0, cy + math.sin(a) * 158.0)
        ctx.stroke()

    # Two sweeping DF bearing needles locking onto two enemy vectors!
    a1 = -2.2 + min(1.0, t * 1.4) * 1.55
    a2 = 2.6 - min(1.0, t * 1.3) * 1.45
    for ang, col_b in [(a1, 1.0), (a2, 0.65)]:
        # Glowing directional wedge
        ctx.set_source_rgba(0.88, 0.0, col_b, 0.88)
        ctx.move_to(cx, cy)
        ctx.line_to(cx + math.cos(ang - 0.18) * 150.0, cy + math.sin(ang - 0.18) * 150.0)
        ctx.line_to(cx + math.cos(ang + 0.18) * 150.0, cy + math.sin(ang + 0.18) * 150.0)
        ctx.close_path()
        ctx.fill()
        # Razor compass needle arrow
        ctx.set_source_rgba(1.0, 0.0, 1.0, 1.0)
        _taper_poly(ctx, [(cx, cy), (cx + math.cos(ang) * 165.0, cy + math.sin(ang) * 165.0)], 11.0, 2.0)

    # Center pivot hub
    ctx.set_source_rgba(1.0, 0.0, 0.30, 1.0)
    ctx.arc(cx, cy, 18.0, 0, math.tau)
    ctx.fill()

    return _add_sumi_ink(_surf_to_rgba(surf), radius=4)


# ---------------------------------------------------------------------------
# 10. SAR LINEAR STRIP-RADAR SWEEP BAR (RCN-02 / CRD-01)
# ---------------------------------------------------------------------------
def _frame_radar_strip(idx, t):
    surf, ctx = _new_ctx()
    sx = 30.0 + t * 324.0
    # Phosphor grid trace behind scanner bar
    ctx.set_source_rgba(0.55, 0.08, 0.65, 0.82)
    for gx in range(32, int(sx), 36):
        ctx.set_line_width(3.0)
        ctx.move_to(gx, 24.0)
        ctx.line_to(gx, 360.0)
        ctx.stroke()
    for gy in range(44, 350, 48):
        ctx.set_line_width(3.0)
        ctx.move_to(max(24.0, sx - 160.0), gy)
        ctx.line_to(sx, gy)
        ctx.stroke()

    # Glowing phosphor trail wedge
    ctx.set_source_rgba(0.85, 0.0, 0.90, 0.85)
    ctx.rectangle(max(18.0, sx - 64.0), 18.0, min(64.0, sx - 18.0), 348.0)
    ctx.fill()

    # Blazing razor laser scanner bar
    ctx.set_source_rgba(1.0, 0.0, 1.0, 1.0)
    ctx.rectangle(sx - 9.0, 12.0, 18.0, 360.0)
    ctx.fill()

    # Revealed target pings popping up behind the sweep!
    blips = [(92.0, 118.0), (168.0, 262.0), (244.0, 146.0), (310.0, 240.0)]
    for bx, by in blips:
        if sx >= bx:
            ctx.set_source_rgba(1.0, 0.0, 1.0, 1.0)
            ctx.move_to(bx, by - 22.0)
            ctx.line_to(bx + 22.0, by)
            ctx.line_to(bx, by + 22.0)
            ctx.line_to(bx - 22.0, by)
            ctx.close_path()
            ctx.fill()

    return _add_sumi_ink(_surf_to_rgba(surf), radius=4)


# ---------------------------------------------------------------------------
# 11. MAGNETIC EM TRACKING DART + RF BEACON RINGS (RCN-03 / RCN-05)
# ---------------------------------------------------------------------------
def _frame_em_tag(idx, t):
    surf, ctx = _new_ctx()
    cx, cy = 192.0, 192.0
    # Concentric RF wave arcs pulsing outward from tagged target
    for k in range(3):
        rt = (t * 1.6 + k * 0.33) % 1.0
        r = 26.0 + rt * 145.0
        ctx.set_source_rgba(0.95, 0.0, 0.95 if k == 0 else 0.45, 1.0 - rt * 0.45)
        ctx.set_line_width(9.0 * (1.0 - rt * 0.5))
        ctx.arc(cx, cy, r, -0.7, 0.7)
        ctx.stroke()
        ctx.arc(cx, cy, r, math.pi - 0.7, math.pi + 0.7)
        ctx.stroke()

    # Tracking microchip dart slamming diagonally into bullseye
    d_off = max(0.0, (1.0 - t * 2.2) * 140.0)
    ctx.save()
    ctx.translate(cx + d_off, cy - d_off * 0.7)
    ctx.rotate(0.62)
    ctx.set_source_rgba(1.0, 0.0, 0.95, 1.0)
    ctx.move_to(-32.0, 0.0)
    ctx.line_to(12.0, -18.0)
    ctx.line_to(54.0, -12.0)
    ctx.line_to(44.0, 0.0)
    ctx.line_to(54.0, 12.0)
    ctx.line_to(12.0, 18.0)
    ctx.close_path()
    ctx.fill()
    ctx.restore()

    # Center blinking RF core
    ctx.set_source_rgba(1.0, 0.0, 0.25, 1.0)
    ctx.arc(cx, cy, 20.0 + (8.0 if idx % 2 == 0 else 0.0), 0, math.tau)
    ctx.fill()

    return _add_sumi_ink(_surf_to_rgba(surf), radius=4)


# ---------------------------------------------------------------------------
# 12. ARMORED RAM SEISMIC SHOCKWAVE & DEBRIS (DEF-04 / SUP-04)
# ---------------------------------------------------------------------------
def _frame_shock_ram(idx, t):
    surf, ctx = _new_ctx()
    cx, cy = 192.0, 215.0
    # Expanding perspective seismic rings smashing outward
    for k in range(3):
        rt = max(0.0, min(1.0, (t - k * 0.14) / 0.72))
        if rt <= 0.01:
            continue
        ctx.save()
        ctx.translate(cx, cy)
        ctx.scale(1.0, 0.44)
        ctx.set_source_rgba(1.0 if k == 0 else 0.78, 0.0, 0.92 if k == 1 else 0.35, 1.0)
        ctx.set_line_width(18.0 * (1.0 - rt * 0.45))
        ctx.arc(0, 0, 26.0 + rt * 155.0, 0, math.tau)
        ctx.stroke()
        ctx.restore()

    # Angular concrete rubble chunks launching outward!
    for k in range(8):
        ang = -math.pi + (k + 0.5) * (math.pi / 8.0)
        dist = 32.0 + t * (125.0 + (k % 3) * 35.0)
        rx = cx + math.cos(ang) * dist
        ry = cy + math.sin(ang) * dist * 0.85 - math.sin(t * math.pi) * 45.0
        sz = 18.0 + (k % 3) * 6.0
        ctx.save()
        ctx.translate(rx, ry)
        ctx.rotate(t * 4.5 + k)
        ctx.set_source_rgba(0.62 if k % 2 == 0 else 0.95, 0.12, 0.75 if k % 3 == 0 else 0.2, 1.0)
        ctx.move_to(-sz, -sz * 0.6)
        ctx.line_to(sz * 0.8, -sz * 0.9)
        ctx.line_to(sz, sz * 0.7)
        ctx.line_to(-sz * 0.7, sz * 0.9)
        ctx.close_path()
        ctx.fill()
        ctx.restore()

    return _add_sumi_ink(_surf_to_rgba(surf), radius=4)


# ---------------------------------------------------------------------------
# 13. APS / CIWS MID-AIR INTERCEPT FLAK BURSTS (DEF-03)
# ---------------------------------------------------------------------------
def _frame_aps_flak(idx, t):
    surf, ctx = _new_ctx()
    # Twin rotary cannon tracer streams converging from bottom-left & bottom-right
    tx, ty = 192.0, 148.0
    for ox in (26.0, 358.0):
        ctx.set_source_rgba(1.0, 0.0, 0.95, 1.0)
        _taper_poly(ctx, [(ox, 355.0), (tx, ty)], 10.0, 3.0)
        _taper_poly(ctx, [(ox + (28 if ox < 100 else -28), 360.0), (tx + (-26 if ox < 100 else 26), ty + 28.0)], 7.0, 2.0)

    # Multiple jagged flak-intercept explosion clouds shattering incoming missile!
    bursts = [(192.0, 148.0, 0.0), (132.0, 192.0, 0.22), (254.0, 178.0, 0.36)]
    for bx, by, d0 in bursts:
        bt = max(0.0, min(1.0, (t - d0) / 0.64))
        if bt <= 0.02:
            continue
        r = 22.0 + bt * 68.0
        ctx.set_source_rgba(0.96, 0.0, 0.85, 1.0)
        pts = []
        for k in range(16):
            a = k * math.tau / 16.0
            rr = r * (1.0 if k % 2 == 0 else 0.56)
            pts.append((bx + math.cos(a) * rr, by + math.sin(a) * rr))
        ctx.move_to(pts[0][0], pts[0][1])
        for px, py in pts[1:]:
            ctx.line_to(px, py)
        ctx.close_path()
        ctx.fill()

    return _add_sumi_ink(_surf_to_rgba(surf), radius=4)


# ---------------------------------------------------------------------------
# 14. SHATTERED COLD-WAR CHRONOGRAPH CLOCK REWIND (DEF-05 / CRD-04)
# ---------------------------------------------------------------------------
def _frame_clock_rewind(idx, t):
    surf, ctx = _new_ctx()
    cx, cy = 192.0, 192.0
    # Giant broken tactical clock dial
    ctx.set_source_rgba(0.58, 0.12, 0.45, 0.96)
    ctx.set_line_width(14.0)
    ctx.arc(cx, cy, 152.0, 0.25, math.tau - 0.18)
    ctx.stroke()

    # 12 sharp hour markers
    for h in range(12):
        a = h * math.tau / 12.0
        r1 = 114.0 if h % 3 == 0 else 128.0
        ctx.set_source_rgba(0.95, 0.0, 0.85 if h % 3 == 0 else 0.35, 1.0)
        ctx.set_line_width(7.0 if h % 3 == 0 else 3.5)
        ctx.move_to(cx + math.cos(a) * r1, cy + math.sin(a) * r1)
        ctx.line_to(cx + math.cos(a) * 146.0, cy + math.sin(a) * 146.0)
        ctx.stroke()

    # Clock hands whipping VIOLENTLY COUNTER-CLOCKWISE (rewind!)
    a_min = -math.pi * 0.5 - t * math.tau * 2.2
    a_hr = -math.pi * 0.5 - t * math.tau * 0.65
    # Motion smear arc behind minute hand
    ctx.set_source_rgba(0.88, 0.0, 0.95, 0.72)
    ctx.move_to(cx, cy)
    ctx.arc(cx, cy, 122.0, a_min, a_min + 1.15)
    ctx.close_path()
    ctx.fill()

    ctx.set_source_rgba(1.0, 0.0, 0.25, 1.0)
    _taper_poly(ctx, [(cx, cy), (cx + math.cos(a_min) * 132.0, cy + math.sin(a_min) * 132.0)], 11.0, 2.5)
    _taper_poly(ctx, [(cx, cy), (cx + math.cos(a_hr) * 86.0, cy + math.sin(a_hr) * 86.0)], 13.0, 3.5)

    # Double VHS REWIND (<<) symbol chevrons in lower-right
    for ox in (265.0, 305.0):
        ctx.set_source_rgba(1.0, 0.0, 1.0, 1.0)
        ctx.move_to(ox, 275.0)
        ctx.line_to(ox - 34.0, 302.0)
        ctx.line_to(ox, 329.0)
        ctx.close_path()
        ctx.fill()

    return _add_sumi_ink(_surf_to_rgba(surf), radius=4)


# ---------------------------------------------------------------------------
# 15. OPTICAL-CAMO STEALTH PRISM TILES (CMD-01 Cloak / DEF-02 / CRD-02)
# ---------------------------------------------------------------------------
def _frame_cloak_prism(idx, t):
    surf, ctx = _new_ctx()
    # Cascading triangular active-camo glass tiles flipping across frame!
    cell = 58.0
    for row in range(6):
        for col in range(6):
            wave = (col + row) / 10.0
            vis = abs(t * 1.45 - wave)
            if vis > 0.55:
                continue
            flip = max(0.15, 1.0 - vis * 1.7)
            px = 42.0 + col * cell
            py = 42.0 + row * cell
            ctx.save()
            ctx.translate(px, py)
            ctx.scale(flip, 1.0)
            ctx.set_source_rgba(0.65 + 0.35 * flip, 0.05, 0.95 if (row + col) % 2 == 0 else 0.45, 0.94)
            ctx.move_to(0.0, -28.0)
            ctx.line_to(26.0, 22.0)
            ctx.line_to(-26.0, 22.0)
            ctx.close_path()
            ctx.fill()
            ctx.restore()

    # Horizontal optical scan shimmer band sweeping top to bottom
    sy = 24.0 + t * 336.0
    ctx.set_source_rgba(1.0, 0.0, 1.0, 0.95)
    ctx.rectangle(16.0, sy - 7.0, 352.0, 14.0)
    ctx.fill()

    return _add_sumi_ink(_surf_to_rgba(surf), radius=4)


# ---------------------------------------------------------------------------
# 16. COLD-WAR ORBITAL SPY SATELLITE & SHUTTER APERTURE (CMD-01 Scan / CRD-01 / CRD-09 / RCN-04)
# ---------------------------------------------------------------------------
def _frame_satellite(idx, t):
    surf, ctx = _new_ctx()
    cx, cy = 192.0, 128.0
    wing = 45.0 + min(1.0, t * 1.6) * 115.0

    # Downward orbital scan/targeting cone
    if idx >= 2:
        cone_w = 34.0 + ((idx - 1) / 6.0) * 125.0
        ctx.set_source_rgba(0.82, 0.0, 0.95, 0.88)
        ctx.move_to(cx - 22.0, cy + 36.0)
        ctx.line_to(cx + 22.0, cy + 36.0)
        ctx.line_to(cx + cone_w, 368.0)
        ctx.line_to(cx - cone_w, 368.0)
        ctx.close_path()
        ctx.fill()

    # Unfolding solar array wings left & right
    for side in (-1.0, 1.0):
        ctx.set_source_rgba(0.68, 0.12, 0.85, 1.0)
        x0 = cx + side * 42.0
        x1 = cx + side * (42.0 + wing)
        ctx.rectangle(min(x0, x1), cy - 30.0, abs(x1 - x0), 60.0)
        ctx.fill()
        # Grid dividers on solar panels
        ctx.set_source_rgba(0.08, 0.95, 0.0, 1.0)
        ctx.set_line_width(3.5)
        ctx.move_to(min(x0, x1), cy)
        ctx.line_to(max(x0, x1), cy)
        ctx.stroke()

    # Central hexagonal spy-satellite bus + glowing optical camera lens
    ctx.set_source_rgba(0.95, 0.0, 0.35, 1.0)
    ctx.move_to(cx - 42.0, cy - 36.0)
    ctx.line_to(cx + 42.0, cy - 36.0)
    ctx.line_to(cx + 48.0, cy + 16.0)
    ctx.line_to(cx, cy + 44.0)
    ctx.line_to(cx - 48.0, cy + 16.0)
    ctx.close_path()
    ctx.fill()

    ctx.set_source_rgba(1.0, 0.0, 1.0, 1.0)
    ctx.arc(cx, cy + 16.0, 16.0 + (6.0 if idx >= 4 else 0.0), 0, math.tau)
    ctx.fill()

    return _add_sumi_ink(_surf_to_rgba(surf), radius=4)


# ---------------------------------------------------------------------------
# 17. TWIN EMITTERS + 5 BLAZING LASER CONTAINMENT WALL BARS (CRD-06)
# ---------------------------------------------------------------------------
def _frame_laser_wall(idx, t):
    surf, ctx = _new_ctx()
    # Heavy industrial pylon emitters slamming in on left & right
    slide = max(0.0, (1.0 - t * 2.4) * 55.0)
    for px in (36.0 - slide, 348.0 + slide):
        ctx.set_source_rgba(0.50, 0.16, 0.30, 1.0)
        ctx.rectangle(px - 22.0, 26.0, 44.0, 332.0)
        ctx.fill()

    # 5 horizontal high-voltage containment laser bars igniting sequentially!
    for k in range(5):
        by = 62.0 + k * 65.0
        bt = max(0.0, min(1.0, (t - k * 0.08) * 2.4))
        if bt <= 0.02:
            continue
        w = 304.0 * bt
        th = 16.0 + (6.0 if (idx + k) % 2 == 0 else 0.0)
        ctx.set_source_rgba(0.95, 0.0, 0.92, 1.0)
        ctx.rectangle(40.0, by - th * 0.5, w, th)
        ctx.fill()
        ctx.set_source_rgba(1.0, 0.0, 0.18, 1.0)
        ctx.rectangle(40.0, by - th * 0.22, w, th * 0.44)
        ctx.fill()

    return _add_sumi_ink(_surf_to_rgba(surf), radius=4)


# ---------------------------------------------------------------------------
# 18. FOUR-QUADRANT SPATIAL FOLD & SWAP GRID (CRD-08)
# ---------------------------------------------------------------------------
def _frame_quad_swap(idx, t):
    surf, ctx = _new_ctx()
    cx, cy = 192.0, 192.0
    # Razor cross slicing the entire board into 4 quadrants
    ctx.set_source_rgba(1.0, 0.0, 1.0, 1.0)
    ctx.rectangle(cx - 8.0, 14.0, 16.0, 356.0)
    ctx.rectangle(14.0, cy - 8.0, 356.0, 16.0)
    ctx.fill()

    # Two opposing quadrant blocks sliding diagonally across to swap places!
    swap_t = math.sin(min(1.0, t * 1.15) * math.pi * 0.5)
    p1x = 96.0 + swap_t * 192.0
    p1y = 96.0 + swap_t * 192.0
    p2x = 288.0 - swap_t * 192.0
    p2y = 288.0 - swap_t * 192.0

    for (qx, qy, col_b) in [(p1x, p1y, 0.95), (p2x, p2y, 0.35)]:
        ctx.set_source_rgba(0.85, 0.0, col_b, 0.94)
        ctx.rectangle(qx - 58.0, qy - 58.0, 116.0, 116.0)
        ctx.fill()
        ctx.set_source_rgba(0.08, 0.95, 0.0, 1.0)
        ctx.set_line_width(4.0)
        ctx.move_to(qx - 58.0, qy)
        ctx.line_to(qx + 58.0, qy)
        ctx.move_to(qx, qy - 58.0)
        ctx.line_to(qx, qy + 58.0)
        ctx.stroke()

    # Curved double-headed swap arrows framing the exchange
    ctx.set_source_rgba(1.0, 0.0, 1.0, 1.0)
    ctx.set_line_width(11.0)
    ctx.arc(cx, cy, 148.0, -2.4, -0.7)
    ctx.stroke()
    ctx.arc(cx, cy, 148.0, 0.7, 2.4)
    ctx.stroke()

    return _add_sumi_ink(_surf_to_rgba(surf), radius=4)


EXTRA_GENERATORS = [
    ("vfx_2xko_scope.png", _frame_scope),
    ("vfx_2xko_bullet_pierce.png", _frame_bullet_pierce),
    ("vfx_2xko_syringe.png", _frame_syringe),
    ("vfx_2xko_mortar_shell.png", _frame_mortar_shell),
    ("vfx_2xko_flashbang.png", _frame_flashbang),
    ("vfx_2xko_claymore.png", _frame_claymore),
    ("vfx_2xko_drone_drop.png", _frame_drone_drop),
    ("vfx_2xko_grapple_zip.png", _frame_grapple_zip),
    ("vfx_2xko_compass_df.png", _frame_compass_df),
    ("vfx_2xko_radar_strip.png", _frame_radar_strip),
    ("vfx_2xko_em_tag.png", _frame_em_tag),
    ("vfx_2xko_shock_ram.png", _frame_shock_ram),
    ("vfx_2xko_aps_flak.png", _frame_aps_flak),
    ("vfx_2xko_clock_rewind.png", _frame_clock_rewind),
    ("vfx_2xko_cloak_prism.png", _frame_cloak_prism),
    ("vfx_2xko_satellite.png", _frame_satellite),
    ("vfx_2xko_laser_wall.png", _frame_laser_wall),
    ("vfx_2xko_quad_swap.png", _frame_quad_swap),
]


def build_extra_vfx():
    paths = []
    for fname, fn in EXTRA_GENERATORS:
        p = _save_sheet(fname, fn)
        paths.append(p)
        print(f"  [2XKO-EXTRA] {fname}: {os.path.getsize(p):,} bytes")
    return paths


if __name__ == "__main__":
    print(f"Generating {len(EXTRA_GENERATORS)} bespoke 2XKO VFX flipbooks...")
    build_extra_vfx()
    print("DONE.")
