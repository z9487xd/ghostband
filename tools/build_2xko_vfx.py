"""Hand-crafted 2XKO Fighting-Game Painterly Flipbook VFX & Impact-Frame Generator.

Zero AI images. 100% procedural math, multi-octave domain-warped fBm turbulence,
dry-brush sumi-ink bristle strokes, morphological ink contours, and splatter physics
built with NumPy + PyCairo + Pillow.

Channel Encoding for GPU Cel-Ramp Shader (shaders/vfx_2xko_cel.gdshader):
  R = Cel luminance / heat value (0.0=deep shadow, 0.5=midtone, 1.0=white-hot core)
  G = Sumi-ink contour & negative-space dry-brush ink mask (1.0=pitch-black ink)
  B = Secondary accent flare / spark highlight mask (1.0=gold/complementary accent)
  A = Crisp hand-painted opacity

Outputs in assets/vfx/2xko/:
  - vfx_2xko_slash.png        (4x2 flipbook, 1536x768)
  - vfx_2xko_explosion.png    (4x2 flipbook, 1536x768)
  - vfx_2xko_beam.png         (4x2 flipbook, 1536x768)
  - vfx_2xko_emp.png          (4x2 flipbook, 1536x768)
  - vfx_2xko_radar.png        (4x2 flipbook, 1536x768)
  - vfx_2xko_shield.png       (4x2 flipbook, 1536x768)
  - vfx_2xko_vortex.png       (4x2 flipbook, 1536x768)
  - vfx_2xko_impact_frames.png (2x2 full-screen impact plates, 1280x720)
"""

import math
import os
import cairo
import numpy as np
from PIL import Image, ImageFilter

ROOT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT_DIR, "assets", "vfx", "2xko")
FRAME_SZ = 384


def _value_noise(h: int, w: int, grid: int, seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    coarse = rng.random((grid + 2, grid + 2), dtype=np.float32)
    y = np.linspace(0, grid, h, endpoint=False, dtype=np.float32)
    x = np.linspace(0, grid, w, endpoint=False, dtype=np.float32)
    yi = np.floor(y).astype(np.int32)
    xi = np.floor(x).astype(np.int32)
    yf = y - yi
    xf = x - xi
    # Smoothstep interpolation
    ys = (yf * yf * (3.0 - 2.0 * yf))[:, None]
    xs = (xf * xf * (3.0 - 2.0 * xf))[None, :]
    v00 = coarse[yi[:, None], xi[None, :]]
    v10 = coarse[yi[:, None], xi[None, :] + 1]
    v01 = coarse[yi[:, None] + 1, xi[None, :]]
    v11 = coarse[yi[:, None] + 1, xi[None, :] + 1]
    top = v00 * (1.0 - xs) + v10 * xs
    bot = v01 * (1.0 - xs) + v11 * xs
    return top * (1.0 - ys) + bot * ys


def _fbm(h: int, w: int, base_grid: int = 6, octaves: int = 4, seed: int = 101) -> np.ndarray:
    acc = np.zeros((h, w), dtype=np.float32)
    amp = 0.55
    norm = 0.0
    for o in range(octaves):
        g = base_grid * (2 ** o)
        acc += _value_noise(h, w, g, seed + o * 37) * amp
        norm += amp
        amp *= 0.52
    return acc / max(1e-5, norm)


def _dilate_mask(mask_f: np.ndarray, radius_px: int = 5) -> np.ndarray:
    k = radius_px * 2 + 1
    pil = Image.fromarray((np.clip(mask_f, 0.0, 1.0) * 255.0).astype(np.uint8), mode="L")
    dil = pil.filter(ImageFilter.MaxFilter(k))
    return np.asarray(dil, dtype=np.float32) / 255.0


def _blur_f(arr: np.ndarray, rad: float) -> np.ndarray:
    pil = Image.fromarray((np.clip(arr, 0.0, 1.0) * 255.0).astype(np.uint8), mode="L")
    b = pil.filter(ImageFilter.GaussianBlur(radius=rad))
    return np.asarray(b, dtype=np.float32) / 255.0


def _cairo_mask(sz: int, draw_fn) -> np.ndarray:
    surf = cairo.ImageSurface(cairo.FORMAT_A8, sz, sz)
    ctx = cairo.Context(surf)
    ctx.set_antialias(cairo.ANTIALIAS_BEST)
    ctx.set_line_join(cairo.LINE_JOIN_ROUND)
    ctx.set_line_cap(cairo.LINE_CAP_ROUND)
    draw_fn(ctx, sz)
    stride = surf.get_stride()
    raw = np.frombuffer(surf.get_data(), dtype=np.uint8).reshape((sz, stride))[:, :sz].copy()
    return raw.astype(np.float32) / 255.0


def _pack_rgba(cel_r: np.ndarray, ink_g: np.ndarray, acc_b: np.ndarray, alpha: np.ndarray) -> Image.Image:
    h, w = alpha.shape
    out = np.zeros((h, w, 4), dtype=np.uint8)
    out[:, :, 0] = np.clip(cel_r * 255.0, 0, 255).astype(np.uint8)
    out[:, :, 1] = np.clip(ink_g * 255.0, 0, 255).astype(np.uint8)
    out[:, :, 2] = np.clip(acc_b * 255.0, 0, 255).astype(np.uint8)
    out[:, :, 3] = np.clip(alpha * 255.0, 0, 255).astype(np.uint8)
    return Image.fromarray(out, mode="RGBA")


def _add_splatter_droplets(ctx, cx: float, cy: float, r_min: float, r_max: float, count: int, seed: int, a0=0.0, a1=math.tau):
    rng = np.random.default_rng(seed)
    for _ in range(count):
        ang = rng.uniform(a0, a1)
        dist = rng.uniform(r_min, r_max)
        rad = rng.uniform(2.2, 8.5)
        sx = cx + math.cos(ang) * dist
        sy = cy + math.sin(ang) * dist
        ctx.save()
        ctx.translate(sx, sy)
        ctx.rotate(ang)
        ctx.scale(rng.uniform(1.4, 3.6), rng.uniform(0.45, 0.85))
        ctx.arc(0, 0, rad, 0, math.tau)
        ctx.fill()
        ctx.restore()


# ============================================================================
# 1. 2XKO YASUO/DARIUS DRY-BRUSH INK & PLASMA SLASH (8 frames)
# ============================================================================
def build_slash_flipbook() -> Image.Image:
    sheet = Image.new("RGBA", (FRAME_SZ * 4, FRAME_SZ * 2), (0, 0, 0, 0))
    yy, xx = np.mgrid[0:FRAME_SZ, 0:FRAME_SZ].astype(np.float32)
    nx = (xx - FRAME_SZ * 0.5) / (FRAME_SZ * 0.5)
    ny = (yy - FRAME_SZ * 0.5) / (FRAME_SZ * 0.5)
    r = np.hypot(nx, ny)
    theta = np.arctan2(ny, nx)  # -pi..pi

    for idx in range(8):
        u = idx / 7.0
        # Sweeping massive 250-degree Yasuo/Darius arc across the full frame!
        span = 3.85 - u * 1.15
        head_a = -1.6 + u * 4.6
        # Compute wrapped signed angular distance behind head_a in [0, tau)
        behind = np.mod(head_a - theta, math.tau)
        in_arc = behind <= span
        # prog = 1.0 at razor leading edge (head_a), 0.0 at evaporating brush tail
        prog = np.where(in_arc, 1.0 - behind / max(0.05, span), 0.0)

        bristle = _fbm(FRAME_SZ, FRAME_SZ, base_grid=12, octaves=4, seed=200 + idx * 11)
        # Longitudinal dry-brush paint fibers running along the circular swipe!
        fibers = 0.5 + 0.5 * np.sin(r * 52.0 + bristle * 5.5 + idx * 1.2)
        thick_env = np.power(np.sin(np.clip(prog, 0.0, 1.0) * math.pi), 0.65) * (0.48 + 0.52 * prog)
        r_outer = 0.88 + (bristle - 0.5) * 0.09
        r_inner = r_outer - (0.52 * thick_env) * (1.0 - 0.50 * max(0.0, u - 0.55) / 0.45)

        in_band = (r <= r_outer) & (r >= r_inner) & in_arc
        # Carve jagged dry-brush bristle tails where prog is low!
        fiber_thresh = (1.0 - prog) * (0.52 + 0.38 * u)
        erode = np.where(in_band & ((fibers * 0.65 + bristle * 0.35) > fiber_thresh), 1.0, 0.0).astype(np.float32)

        def _draw_splat(ctx, sz):
            cx, cy = sz * 0.5, sz * 0.5
            ctx.set_source_rgba(1, 1, 1, 1)
            rng = np.random.default_rng(900 + idx * 19)
            # Swept tangential ink droplets & razor speed shards flung off the blade rim!
            for _ in range(34):
                b_off = rng.uniform(0.0, span * 1.05)
                a = head_a - b_off
                dist = sz * rng.uniform(0.32, 0.485)
                px, py = cx + math.cos(a) * dist, cy + math.sin(a) * dist
                tang = a + math.pi * 0.5
                ctx.save()
                ctx.translate(px, py)
                ctx.rotate(tang)
                w_sp = rng.uniform(10.0, 32.0) * (1.0 - u * 0.35)
                h_sp = rng.uniform(2.2, 6.2)
                ctx.move_to(-w_sp, 0)
                ctx.line_to(0, -h_sp)
                ctx.line_to(w_sp * 0.8, 0)
                ctx.line_to(0, h_sp)
                ctx.close_path()
                ctx.fill()
                ctx.restore()

        splat_m = _cairo_mask(FRAME_SZ, _draw_splat)
        solid = ((erode > 0.5) | (splat_m > 0.45)).astype(np.float32)

        # Negative-space jagged black ink slashes carved inside the mid-body!
        ink_cut = ((solid > 0.5) & (fibers < 0.24) & (prog < 0.72) & (r < r_outer - 0.08)).astype(np.float32)
        outline = np.clip(_dilate_mask(solid, 4) - solid, 0.0, 1.0)
        ink_g = np.clip(np.maximum(outline, ink_cut * 0.94), 0.0, 1.0)

        # Blinding white-hot outer razor edge -> vivid saturated mid -> deep crimson/indigo inner wake
        edge_heat = np.clip(1.0 - (r_outer - r) / 0.14, 0.0, 1.0)
        raw_heat = np.clip(prog * 0.62 + edge_heat * 0.65 - u * 0.22, 0.0, 1.0)
        cel_r = np.where(raw_heat > 0.78, 1.0, np.where(raw_heat > 0.40, 0.62, 0.22)) * solid
        acc_b = np.clip(splat_m * 0.92 + ((edge_heat > 0.72) & (prog > 0.55) & (solid > 0.5)).astype(np.float32), 0.0, 1.0)
        alpha = np.clip(np.maximum(solid, outline), 0.0, 1.0) * (1.0 if idx < 7 else 0.48)

        img = _pack_rgba(cel_r, ink_g, acc_b, alpha)
        sheet.paste(img, ((idx % 4) * FRAME_SZ, (idx // 4) * FRAME_SZ))
    return sheet


# ============================================================================
# 2. 2XKO / YUTAPON CEL-SHADED EXPLOSION & BILLOWING INK SMOKE (8 frames)
# ============================================================================
def build_explosion_flipbook() -> Image.Image:
    sheet = Image.new("RGBA", (FRAME_SZ * 4, FRAME_SZ * 2), (0, 0, 0, 0))
    yy, xx = np.mgrid[0:FRAME_SZ, 0:FRAME_SZ].astype(np.float32)
    nx = (xx - FRAME_SZ * 0.5) / (FRAME_SZ * 0.5)
    ny = (yy - FRAME_SZ * 0.5) / (FRAME_SZ * 0.5)
    r = np.hypot(nx, ny)
    ang = np.arctan2(ny, nx)

    for idx in range(8):
        u = idx / 7.0
        turb1 = _fbm(FRAME_SZ, FRAME_SZ, base_grid=5, octaves=4, seed=1100 + idx * 19)
        turb2 = _fbm(FRAME_SZ, FRAME_SZ, base_grid=11, octaves=3, seed=1400 + idx * 23)

        # Domain-warped organic billowing cloud radius (NEVER flat circles!)
        rad_expand = 0.24 + 0.66 * (1.0 - (1.0 - u) ** 2.2)
        billow = 0.24 * np.sin(ang * 5.0 + turb1 * 4.2) + 0.28 * (turb1 - 0.48) + 0.14 * (turb2 - 0.5)
        dist = r / max(0.1, rad_expand) - billow

        # Hollowing core in late smoke frames (frames 4-7 break into dramatic smoke rings!)
        hollow = np.clip((r - max(0.0, (u - 0.42) * 0.78)) * 4.0 + (turb1 - 0.42) * 1.4, 0.0, 1.0)
        density = np.clip((1.0 - dist) * 1.65, 0.0, 1.0) * hollow

        # Frame 0-1: Sharp violent diamond Sakuga star-spike burst + Yutapon blocky rubble shards!
        def _draw_spikes_and_debris(ctx, sz):
            cx, cy = sz * 0.5, sz * 0.5
            ctx.set_source_rgba(1, 1, 1, 1)
            if idx <= 2:
                # Razor star impact spikes
                n_sp = 16
                ctx.new_path()
                for k in range(n_sp * 2):
                    a = k * math.pi / n_sp + idx * 0.14
                    rr = sz * (0.48 if k % 2 == 0 else 0.14) * (1.0 - idx * 0.15)
                    px, py = cx + math.cos(a) * rr, cy + math.sin(a) * rr
                    if k == 0:
                        ctx.move_to(px, py)
                    else:
                        ctx.line_to(px, py)
                ctx.close_path()
                ctx.fill()
            # Flying angular Yutapon debris cubes + radial ink streaks
            rng = np.random.default_rng(1700)
            for _ in range(18):
                da = rng.uniform(0, math.tau)
                spd = rng.uniform(0.28, 0.48)
                d_r = sz * (0.14 + spd * (1.0 - (1.0 - u) ** 1.8))
                px = cx + math.cos(da) * d_r
                py = cy + math.sin(da) * d_r
                bsz = rng.uniform(6.0, 16.0) * (1.0 - u * 0.5)
                ctx.save()
                ctx.translate(px, py)
                ctx.rotate(da + u * rng.uniform(-5.0, 5.0))
                ctx.rectangle(-bsz * 0.5, -bsz * 0.35, bsz, bsz * 0.7)
                ctx.fill()
                ctx.restore()
            _add_splatter_droplets(ctx, cx, cy, sz * (0.18 + u * 0.22), sz * min(0.49, 0.34 + u * 0.22), 24, 1850 + idx)

        debris_m = _cairo_mask(FRAME_SZ, _draw_spikes_and_debris)
        solid = ((density > 0.26) | (debris_m > 0.45)).astype(np.float32)

        # Thick sculpted sumi-ink outline + internal billow crease lines!
        outline = np.clip(_dilate_mask(solid, 5) - solid, 0.0, 1.0)
        # Upper-left key light shading for true 3D cel-shaded billowing volume!
        light_dir = np.clip(0.55 - nx * 0.42 - ny * 0.52 + (turb2 - 0.5) * 0.45, 0.0, 1.0)
        heat = np.clip(density * 0.72 + light_dir * 0.55 - u * 0.48 + (0.45 if idx <= 1 else 0.0), 0.0, 1.0)
        # Internal comic ink shadow pockets where heat is very low
        ink_crease = ((solid > 0.5) & (heat < 0.20) & (turb2 < 0.45)).astype(np.float32)
        ink_g = np.clip(np.maximum(outline, ink_crease * 0.90), 0.0, 1.0)

        cel_r = np.where(heat > 0.72, 1.0, np.where(heat > 0.40, 0.62, 0.22)) * solid
        acc_b = np.clip(((heat > 0.80) | (debris_m > 0.55)).astype(np.float32), 0.0, 1.0)
        alpha = np.clip(np.maximum(solid, outline), 0.0, 1.0) * (1.0 if idx < 7 else 0.55)

        img = _pack_rgba(cel_r, ink_g, acc_b, alpha)
        sheet.paste(img, ((idx % 4) * FRAME_SZ, (idx // 4) * FRAME_SZ))
    return sheet


# ============================================================================
# 3. 2XKO SUPERHEATED ENERGY BEAM / ORBITAL LANCE (8 frames, vertical/rotatable)
# ============================================================================
def build_beam_flipbook() -> Image.Image:
    sheet = Image.new("RGBA", (FRAME_SZ * 4, FRAME_SZ * 2), (0, 0, 0, 0))
    yy, xx = np.mgrid[0:FRAME_SZ, 0:FRAME_SZ].astype(np.float32)
    nx = (xx - FRAME_SZ * 0.5) / (FRAME_SZ * 0.5)
    ny = (yy - FRAME_SZ * 0.5) / (FRAME_SZ * 0.5)

    for idx in range(8):
        u = idx / 7.0
        # Stretch noise vertically along the beam axis for raging plasma flow!
        flow = _fbm(FRAME_SZ, FRAME_SZ, base_grid=8, octaves=4, seed=2100 + idx * 13)
        # Beam swells explosively on frames 1-3 then tightens and crackles out
        half_w = [0.10, 0.36, 0.44, 0.38, 0.30, 0.22, 0.14, 0.07][idx]
        # Helical twisting plasma ribbons wrapping around core
        helix_a = np.sin(ny * 10.5 - idx * 1.45) * (half_w * 0.95)
        helix_b = np.cos(ny * 8.0 + idx * 1.25) * (half_w * 1.15)
        dist_core = np.abs(nx + (flow - 0.5) * 0.18)
        core_field = np.clip(1.0 - dist_core / max(0.04, half_w), 0.0, 1.0)
        ribbon_a = np.clip(1.0 - np.abs(nx - helix_a) / 0.09, 0.0, 1.0) * (0.85 if idx >= 1 else 0.3)
        ribbon_b = np.clip(1.0 - np.abs(nx - helix_b) / 0.07, 0.0, 1.0) * (0.75 if idx >= 2 else 0.0)

        def _draw_arcs(ctx, sz):
            ctx.set_source_rgba(1, 1, 1, 1)
            rng = np.random.default_rng(2500 + idx)
            # Jagged electrical lightning forks leaping off beam sides
            for _ in range(7):
                ctx.set_line_width(rng.uniform(3.5, 7.5))
                y0 = rng.uniform(20, sz - 20)
                side = -1.0 if rng.random() < 0.5 else 1.0
                ctx.move_to(sz * 0.5 + side * sz * half_w * 0.4, y0)
                cur_x = sz * 0.5 + side * sz * half_w * 0.4
                cur_y = y0
                for _s in range(4):
                    cur_x += side * rng.uniform(14, 42)
                    cur_y += rng.uniform(-34, 34)
                    ctx.line_to(cur_x, cur_y)
                ctx.stroke()
            # Rising plasma sparks
            for _ in range(20):
                px = sz * (0.5 + rng.uniform(-half_w * 1.35, half_w * 1.35))
                py = rng.uniform(10, sz - 10)
                ctx.rectangle(px - 2.5, py - 14.0, 5.0, 28.0)
                ctx.fill()

        arcs_m = _cairo_mask(FRAME_SZ, _draw_arcs)
        field = np.maximum(np.maximum(core_field, ribbon_a * 0.82), np.maximum(ribbon_b * 0.72, arcs_m * 0.9))
        # Taper cleanly at top/bottom 4% edge
        edge_fade = np.clip((1.0 - np.abs(ny)) * 12.0, 0.0, 1.0)
        solid = ((field * edge_fade) > 0.30).astype(np.float32)
        outline = np.clip(_dilate_mask(solid, 4) - solid, 0.0, 1.0)
        ink_streak = ((solid > 0.5) & (flow < 0.28) & (core_field < 0.55)).astype(np.float32)

        cel_r = np.where(core_field > 0.58, 1.0, np.where(field > 0.46, 0.64, 0.26)) * solid
        ink_g = np.clip(np.maximum(outline, ink_streak * 0.85), 0.0, 1.0)
        acc_b = np.clip(np.maximum(arcs_m, ribbon_b), 0.0, 1.0)
        alpha = np.clip(np.maximum(solid, outline), 0.0, 1.0)

        img = _pack_rgba(cel_r, ink_g, acc_b, alpha)
        sheet.paste(img, ((idx % 4) * FRAME_SZ, (idx // 4) * FRAME_SZ))
    return sheet


# ============================================================================
# 4. 2XKO EKKO CHRONOBREAK EMP TAPERED POLYGONAL LIGHTNING & GLITCH (8 frames)
# ============================================================================
def _draw_tapered_bolt(ctx, pts, w_start: float, w_end: float):
    left = []
    right = []
    n = len(pts)
    for i in range(n):
        u = i / max(1, n - 1)
        w = w_start * (1.0 - u) + w_end * u
        if i == 0:
            dx, dy = pts[1][0] - pts[0][0], pts[1][1] - pts[0][1]
        elif i == n - 1:
            dx, dy = pts[-1][0] - pts[-2][0], pts[-1][1] - pts[-2][1]
        else:
            dx, dy = pts[i + 1][0] - pts[i - 1][0], pts[i + 1][1] - pts[i - 1][1]
        d = max(0.001, math.hypot(dx, dy))
        nx, ny = -dy / d, dx / d
        left.append((pts[i][0] + nx * w, pts[i][1] + ny * w))
        right.append((pts[i][0] - nx * w, pts[i][1] - ny * w))
    poly = left + list(reversed(right))
    ctx.new_path()
    ctx.move_to(*poly[0])
    for pt in poly[1:]:
        ctx.line_to(*pt)
    ctx.close_path()
    ctx.fill()


def build_emp_flipbook() -> Image.Image:
    sheet = Image.new("RGBA", (FRAME_SZ * 4, FRAME_SZ * 2), (0, 0, 0, 0))
    for idx in range(8):
        u = idx / 7.0

        def _draw_core(ctx, sz):
            cx, cy = sz * 0.5, sz * 0.5
            ctx.set_source_rgba(1, 1, 1, 1)
            rng = np.random.default_rng(3100 + idx * 41)
            # Jagged angular exploding core star
            if idx <= 4:
                n_sp = 10
                ctx.new_path()
                for k in range(n_sp * 2):
                    a = k * math.pi / n_sp + idx * 0.25
                    rr = sz * ((0.18 if k % 2 == 0 else 0.06) * (1.15 - u * 0.7))
                    px, py = cx + math.cos(a) * rr, cy + math.sin(a) * rr
                    if k == 0:
                        ctx.move_to(px, py)
                    else:
                        ctx.line_to(px, py)
                ctx.close_path()
                ctx.fill()
            # 10 Tapered razor-sharp polygonal lightning bolts (thick root -> needle tip!)
            for b in range(10):
                ang = b * math.tau / 10.0 + rng.uniform(-0.22, 0.22)
                max_len = sz * (0.28 + 0.20 * math.sin(u * math.pi + 0.30))
                pts = [(cx, cy)]
                for st in range(1, 7):
                    f = st / 6.0
                    perp = ang + math.pi * 0.5
                    jit = rng.uniform(-26.0, 26.0) * math.sin(f * math.pi)
                    pts.append((cx + math.cos(ang) * max_len * f + math.cos(perp) * jit,
                                cy + math.sin(ang) * max_len * f + math.sin(perp) * jit))
                _draw_tapered_bolt(ctx, pts, 13.0 * (1.0 - u * 0.45), 1.0)
                # Sharp side fork!
                if len(pts) >= 4:
                    fork_a = ang + rng.choice([-0.55, 0.55])
                    p0 = pts[3]
                    p1 = (p0[0] + math.cos(fork_a) * 42.0, p0[1] + math.sin(fork_a) * 42.0)
                    p2 = (p1[0] + math.cos(fork_a + 0.2) * 34.0, p1[1] + math.sin(fork_a + 0.2) * 34.0)
                    _draw_tapered_bolt(ctx, [p0, p1, p2], 6.5, 0.8)

        def _draw_mid_and_acc(ctx, sz):
            cx, cy = sz * 0.5, sz * 0.5
            ctx.set_source_rgba(1, 1, 1, 1)
            rng = np.random.default_rng(3500 + idx * 29)
            # Shattered angular shockwave ring wedges!
            ring_r = sz * (0.14 + 0.33 * (1.0 - (1.0 - u) ** 2.0))
            for s in range(12):
                if rng.random() < 0.25 + u * 0.2:
                    continue
                a0 = s * math.tau / 12.0
                a1 = a0 + 0.36
                w_r = 18.0 * (1.0 - u * 0.55)
                ctx.new_path()
                ctx.move_to(cx + math.cos(a0) * (ring_r - w_r), cy + math.sin(a0) * (ring_r - w_r))
                ctx.line_to(cx + math.cos(a0) * (ring_r + w_r), cy + math.sin(a0) * (ring_r + w_r))
                ctx.line_to(cx + math.cos(a1) * (ring_r + w_r * 0.4), cy + math.sin(a1) * (ring_r + w_r * 0.4))
                ctx.line_to(cx + math.cos(a1) * (ring_r - w_r * 0.3), cy + math.sin(a1) * (ring_r - w_r * 0.3))
                ctx.close_path()
                ctx.fill()
            # Glitch horizontal slash blocks
            for _ in range(9):
                gw = rng.uniform(44, 140)
                gh = rng.uniform(5, 13)
                ctx.rectangle(cx + rng.uniform(-sz * 0.40, sz * 0.40) - gw * 0.5,
                              cy + rng.uniform(-sz * 0.36, sz * 0.36) - gh * 0.5, gw, gh)
                ctx.fill()

        core_m = _cairo_mask(FRAME_SZ, _draw_core)
        acc_m = _cairo_mask(FRAME_SZ, _draw_mid_and_acc)
        solid = ((core_m > 0.35) | (acc_m > 0.35)).astype(np.float32)
        outline = np.clip(_dilate_mask(solid, 4) - solid, 0.0, 1.0)
        cel_r = np.where(core_m > 0.65, 1.0, np.where(acc_m > 0.35, 0.56, 0.25)) * solid
        alpha = np.clip(np.maximum(solid, outline), 0.0, 1.0) * (1.0 if idx < 7 else 0.48)
        img = _pack_rgba(cel_r, outline, acc_m * (1.0 - core_m), alpha)
        sheet.paste(img, ((idx % 4) * FRAME_SZ, (idx // 4) * FRAME_SZ))
    return sheet


# ============================================================================
# 5. 2XKO CALLIGRAPHIC CHAMFERED TACTICAL LOCK-ON & SONAR FLARE (8 frames)
# ============================================================================
def build_radar_flipbook() -> Image.Image:
    sheet = Image.new("RGBA", (FRAME_SZ * 4, FRAME_SZ * 2), (0, 0, 0, 0))
    yy, xx = np.mgrid[0:FRAME_SZ, 0:FRAME_SZ].astype(np.float32)
    nx = (xx - FRAME_SZ * 0.5) / (FRAME_SZ * 0.5)
    ny = (yy - FRAME_SZ * 0.5) / (FRAME_SZ * 0.5)
    r = np.hypot(nx, ny)
    theta = np.arctan2(ny, nx)

    for idx in range(8):
        u = idx / 7.0
        lock = min(1.0, u * 1.55)
        sweep_a = -2.2 + u * 5.2
        behind = np.mod(sweep_a - theta, math.tau)
        # Sweeping glowing radar-pie cone!
        pie_m = np.where((behind < 1.35) & (r < 0.82) & (r > 0.12), np.power(1.0 - behind / 1.35, 1.4), 0.0).astype(np.float32)

        def _draw_brackets(ctx, sz):
            cx, cy = sz * 0.5, sz * 0.5
            ctx.set_source_rgba(1, 1, 1, 1)
            # 4 Heavy chamfered armored corner lock brackets slamming inward!
            d = sz * (0.42 - 0.19 * (1.0 - (1.0 - lock) ** 3.0))
            rot = (1.0 - lock) * 0.65
            ctx.save()
            ctx.translate(cx, cy)
            ctx.rotate(rot)
            for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                ctx.new_path()
                ctx.move_to(sx * d, sy * (d - 48))
                ctx.line_to(sx * d, sy * d)
                ctx.line_to(sx * (d - 48), sy * d)
                ctx.line_to(sx * (d - 34), sy * (d - 16))
                ctx.line_to(sx * (d - 16), sy * (d - 16))
                ctx.line_to(sx * (d - 16), sy * (d - 34))
                ctx.close_path()
                ctx.fill()
            ctx.restore()
            # Razor sweeping scanner needle!
            ctx.save()
            ctx.translate(cx, cy)
            ctx.rotate(sweep_a)
            ctx.move_to(12, -5)
            ctx.line_to(sz * 0.45, 0)
            ctx.line_to(12, 5)
            ctx.close_path()
            ctx.fill()
            ctx.restore()

        def _draw_acc(ctx, sz):
            cx, cy = sz * 0.5, sz * 0.5
            ctx.set_source_rgba(1, 1, 1, 1)
            if idx >= 3:
                # Target-locked star reticle + explosive splatter flecks!
                for k in range(8):
                    a = k * math.tau / 8.0 + 0.4
                    ctx.save()
                    ctx.translate(cx, cy)
                    ctx.rotate(a)
                    ll = 52.0 if k % 2 == 0 else 28.0
                    ctx.move_to(18, -4)
                    ctx.line_to(18 + ll, 0)
                    ctx.line_to(18, 4)
                    ctx.close_path()
                    ctx.fill()
                    ctx.restore()
                _add_splatter_droplets(ctx, cx, cy, sz * 0.22, sz * 0.46, 22, 4200 + idx)

        br_m = _cairo_mask(FRAME_SZ, _draw_brackets)
        acc_m = _cairo_mask(FRAME_SZ, _draw_acc)
        solid = ((br_m > 0.35) | (acc_m > 0.35) | (pie_m > 0.28)).astype(np.float32)
        outline = np.clip(_dilate_mask((br_m > 0.35).astype(np.float32), 4) - (br_m > 0.35).astype(np.float32), 0.0, 1.0)
        cel_r = np.where(acc_m > 0.5, 1.0, np.where(br_m > 0.4, 0.72, 0.32)) * solid
        alpha = np.clip(np.maximum(np.maximum((br_m > 0.35).astype(np.float32), (acc_m > 0.35).astype(np.float32)), np.maximum(outline, pie_m * 0.65)), 0.0, 1.0)
        img = _pack_rgba(cel_r, outline, acc_m, alpha)
        sheet.paste(img, ((idx % 4) * FRAME_SZ, (idx // 4) * FRAME_SZ))
    return sheet


# ============================================================================
# 6. 2XKO BRAUM CRYSTALLINE HEX-BARRIER FACETED IMPACT & SHATTER (8 frames)
# ============================================================================
def build_shield_flipbook() -> Image.Image:
    sheet = Image.new("RGBA", (FRAME_SZ * 4, FRAME_SZ * 2), (0, 0, 0, 0))
    yy, xx = np.mgrid[0:FRAME_SZ, 0:FRAME_SZ].astype(np.float32)
    nx = (xx - FRAME_SZ * 0.5) / (FRAME_SZ * 0.5)
    ny = (yy - FRAME_SZ * 0.5) / (FRAME_SZ * 0.5)

    for idx in range(8):
        u = idx / 7.0
        turb = _fbm(FRAME_SZ, FRAME_SZ, base_grid=8, octaves=3, seed=5200 + idx * 13)
        # Solid hexagonal prism dome SDF
        ax, ay = np.abs(nx), np.abs(ny)
        hex_d = np.maximum(ax * 0.866025 + ay * 0.5, ay)
        max_r = 0.42 + 0.40 * (1.0 - (1.0 - u) ** 2.2)
        in_hex = (hex_d <= max_r).astype(np.float32)
        rim_band = ((hex_d <= max_r) & (hex_d >= max_r - 0.11)).astype(np.float32)
        # Diagonal crystalline specular glass glints across the faceted shield!
        glint = ((np.abs((nx + ny) - (-0.35 + u * 0.8)) < 0.12) | (np.abs((nx + ny) - (0.25 - u * 0.4)) < 0.05)).astype(np.float32) * in_hex

        def _draw_cracks(ctx, sz):
            cx, cy = sz * 0.5, sz * 0.5
            ctx.set_source_rgba(1, 1, 1, 1)
            rng = np.random.default_rng(5100)
            # Thick tapered comic impact cracks spider-webbing from center!
            for k in range(9):
                a = k * math.tau / 9.0 + rng.uniform(-0.18, 0.18)
                l = sz * (0.14 + u * 0.30)
                pts = [(cx, cy)]
                for s in range(1, 5):
                    f = s / 4.0
                    pts.append((cx + math.cos(a) * l * f + rng.uniform(-16, 16) * f,
                                cy + math.sin(a) * l * f + rng.uniform(-16, 16) * f))
                _draw_tapered_bolt(ctx, pts, 7.5, 1.2)

        def _draw_shards(ctx, sz):
            cx, cy = sz * 0.5, sz * 0.5
            ctx.set_source_rgba(1, 1, 1, 1)
            rng = np.random.default_rng(5400)
            for _ in range(20):
                a = rng.uniform(0, math.tau)
                d = sz * (0.14 + u * rng.uniform(0.24, 0.36))
                px, py = cx + math.cos(a) * d, cy + math.sin(a) * d
                ctx.save()
                ctx.translate(px, py)
                ctx.rotate(a + u * 3.5)
                ctx.move_to(-16, -9)
                ctx.line_to(18, -3)
                ctx.line_to(8, 13)
                ctx.close_path()
                ctx.fill()
                ctx.restore()

        cracks_m = _cairo_mask(FRAME_SZ, _draw_cracks)
        shards_m = _cairo_mask(FRAME_SZ, _draw_shards)
        # Erode center facets slightly on frames 5-7 as shield shatters!
        shatter_cut = (turb > (u - 0.38) * 1.45).astype(np.float32) if idx >= 4 else np.ones_like(in_hex)
        body = np.clip(in_hex * shatter_cut, 0.0, 1.0)
        solid = ((body > 0.5) | (shards_m > 0.4)).astype(np.float32)
        outline = np.clip(_dilate_mask(solid, 5) - solid, 0.0, 1.0)
        ink_g = np.clip(np.maximum(outline, cracks_m * in_hex * 0.92), 0.0, 1.0)

        # Cel-shaded crystal facets: bright rim + specular glint + midtone upper half + cool shadow lower half
        facet_val = np.where((rim_band > 0.5) | (glint > 0.5) | (shards_m > 0.5), 0.98, np.where(ny < 0.08, 0.62, 0.28))
        cel_r = facet_val * solid
        acc_b = np.clip(np.maximum(glint * 0.8, shards_m), 0.0, 1.0)
        alpha = np.clip(np.maximum(solid * 0.88, np.maximum(outline, rim_band)), 0.0, 1.0) * (1.0 if idx < 7 else 0.45)
        img = _pack_rgba(cel_r, ink_g, acc_b, alpha)
        sheet.paste(img, ((idx % 4) * FRAME_SZ, (idx // 4) * FRAME_SZ))
    return sheet


# ============================================================================
# 7. 2XKO PAINTERLY SPACETIME VORTEX / CHRONOS SPIRAL (8 frames)
# ============================================================================
def build_vortex_flipbook() -> Image.Image:
    sheet = Image.new("RGBA", (FRAME_SZ * 4, FRAME_SZ * 2), (0, 0, 0, 0))
    yy, xx = np.mgrid[0:FRAME_SZ, 0:FRAME_SZ].astype(np.float32)
    nx = (xx - FRAME_SZ * 0.5) / (FRAME_SZ * 0.5)
    ny = (yy - FRAME_SZ * 0.5) / (FRAME_SZ * 0.5)
    r = np.hypot(nx, ny)
    ang = np.arctan2(ny, nx)

    for idx in range(8):
        u = idx / 7.0
        turb = _fbm(FRAME_SZ, FRAME_SZ, base_grid=7, octaves=4, seed=6100 + idx * 17)
        # 4-arm twisting calligraphic brush vortex
        spiral_phase = ang * 4.0 + r * 9.5 - u * 6.5 + (turb - 0.5) * 2.4
        arms = np.sin(spiral_phase)
        radial_env = np.clip((0.92 - r) * 2.4, 0.0, 1.0) * np.clip((r - 0.06) * 6.0, 0.0, 1.0)
        density = np.clip((arms * 0.5 + 0.5) * radial_env * 1.45 - 0.32, 0.0, 1.0)
        core = np.clip(1.0 - r / (0.26 + 0.08 * math.sin(u * math.pi)), 0.0, 1.0)
        field = np.maximum(density, core)
        solid = (field > 0.34).astype(np.float32)
        outline = np.clip(_dilate_mask(solid, 4) - solid, 0.0, 1.0)
        ink_cut = ((solid > 0.5) & (turb < 0.32) & (r > 0.25)).astype(np.float32)

        cel_r = np.where(core > 0.58, 1.0, np.where(field > 0.58, 0.68, 0.32)) * solid
        ink_g = np.clip(np.maximum(outline, ink_cut * 0.85), 0.0, 1.0)
        acc_b = np.clip(((arms > 0.72) & (radial_env > 0.35)).astype(np.float32), 0.0, 1.0)
        alpha = np.clip(np.maximum(solid, outline), 0.0, 1.0)
        img = _pack_rgba(cel_r, ink_g, acc_b, alpha)
        sheet.paste(img, ((idx % 4) * FRAME_SZ, (idx // 4) * FRAME_SZ))
    return sheet


# ============================================================================
# 8. TRUE 2XKO / SAKUGA FULL-SCREEN BLACK & WHITE IMPACT FRAMES (2x2 = 4 plates)
# ============================================================================
def build_impact_frames() -> Image.Image:
    pw, ph = 640, 360
    sheet = Image.new("RGBA", (pw * 2, ph * 2), (0, 0, 0, 0))

    for idx in range(4):
        surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, pw, ph)
        ctx = cairo.Context(surf)
        ctx.set_antialias(cairo.ANTIALIAS_BEST)
        cx, cy = pw * 0.5, ph * 0.5
        rng = np.random.default_rng(7700 + idx * 53)

        invert = (idx % 2 == 1)
        bg_c = (0.98, 0.96, 0.90, 1.0) if invert else (0.025, 0.032, 0.048, 1.0)
        fg_c = (0.025, 0.032, 0.048, 1.0) if invert else (0.99, 0.97, 0.91, 1.0)
        ctx.set_source_rgba(*bg_c)
        ctx.rectangle(0, 0, pw, ph)
        ctx.fill()

        # Violent radial Sakuga focus brush rays & sharp negative-space wedges!
        ctx.set_source_rgba(*fg_c)
        for k in range(36):
            a = k * math.tau / 36.0 + rng.uniform(-0.04, 0.04)
            r_in = rng.uniform(42.0, 138.0)
            r_out = 460.0
            half_ang = rng.uniform(0.012, 0.048)
            ctx.new_path()
            ctx.move_to(cx + math.cos(a) * r_in, cy + math.sin(a) * r_in)
            ctx.line_to(cx + math.cos(a - half_ang) * r_out, cy + math.sin(a - half_ang) * r_out)
            ctx.line_to(cx + math.cos(a + half_ang) * r_out, cy + math.sin(a + half_ang) * r_out)
            ctx.close_path()
            ctx.fill()

        # Massive jagged diagonal lightning/slash scar tearing across the impact plate!
        ctx.set_line_width(14.0 if idx < 2 else 18.0)
        ctx.move_to(-20, ph * (0.82 if idx % 2 == 0 else 0.18))
        px, py = -20.0, ph * (0.82 if idx % 2 == 0 else 0.18)
        ty = ph * (0.18 if idx % 2 == 0 else 0.82)
        for s in range(1, 9):
            f = s / 8.0
            px = -20.0 + (pw + 40.0) * f
            py = (ph * 0.82 + (ty - ph * 0.82) * f) if idx % 2 == 0 else (ph * 0.18 + (ty - ph * 0.18) * f)
            py += rng.uniform(-32.0, 32.0) * math.sin(f * math.pi)
            ctx.line_to(px, py)
        ctx.stroke()

        # Explosive ink splatter flecks across frame
        _add_splatter_droplets(ctx, cx, cy, 45.0, 310.0, 42, 8100 + idx)

        # Convert Cairo BGRA premultiplied to PIL RGBA
        buf = np.frombuffer(surf.get_data(), dtype=np.uint8).reshape((ph, pw, 4)).copy()
        rgba = np.zeros_like(buf)
        rgba[:, :, 0] = buf[:, :, 2]
        rgba[:, :, 1] = buf[:, :, 1]
        rgba[:, :, 2] = buf[:, :, 0]
        rgba[:, :, 3] = 255
        sheet.paste(Image.fromarray(rgba, mode="RGBA"), ((idx % 2) * pw, (idx // 2) * ph))
    return sheet


def _render_color_preview(flipbook: Image.Image, c_main, c_shadow, c_acc) -> Image.Image:
    """Apply the exact same 2XKO cel-ramp mapping used in shaders/vfx_2xko_cel.gdshader for visual inspection."""
    arr = np.asarray(flipbook, dtype=np.float32) / 255.0
    r, g, b, a = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2], arr[:, :, 3]
    out = np.zeros_like(arr)
    core = np.array([1.0, 0.975, 0.90], dtype=np.float32)
    cm = np.array(c_main, dtype=np.float32)
    cs = np.array(c_shadow, dtype=np.float32)
    ca = np.array(c_acc, dtype=np.float32)
    ink = np.array([0.028, 0.036, 0.055], dtype=np.float32)
    # 3-step cel shading
    col = np.where(r[:, :, None] > 0.78, core, np.where(r[:, :, None] > 0.38, cm, cs))
    col = col * (1.0 - b[:, :, None] * 0.65) + ca * (b[:, :, None] * 0.65)
    col = col * (1.0 - g[:, :, None]) + ink * g[:, :, None]
    out[:, :, :3] = col
    out[:, :, 3] = a
    return Image.fromarray((np.clip(out, 0.0, 1.0) * 255.0).astype(np.uint8), mode="RGBA")


def build_all(save_preview_path: str = ""):
    os.makedirs(OUT_DIR, exist_ok=True)
    builders = [
        ("vfx_2xko_slash.png", build_slash_flipbook, (0.95, 0.24, 0.36), (0.34, 0.06, 0.14), (0.98, 0.76, 0.12)),
        ("vfx_2xko_explosion.png", build_explosion_flipbook, (0.96, 0.34, 0.18), (0.24, 0.12, 0.22), (0.99, 0.80, 0.16)),
        ("vfx_2xko_beam.png", build_beam_flipbook, (0.96, 0.74, 0.10), (0.48, 0.16, 0.08), (0.30, 0.90, 0.98)),
        ("vfx_2xko_emp.png", build_emp_flipbook, (0.30, 0.82, 0.98), (0.20, 0.14, 0.48), (0.85, 0.38, 0.98)),
        ("vfx_2xko_radar.png", build_radar_flipbook, (0.18, 0.84, 0.76), (0.06, 0.26, 0.32), (0.98, 0.72, 0.10)),
        ("vfx_2xko_shield.png", build_shield_flipbook, (0.28, 0.80, 0.96), (0.08, 0.22, 0.38), (0.98, 0.92, 0.64)),
        ("vfx_2xko_vortex.png", build_vortex_flipbook, (0.68, 0.36, 0.98), (0.14, 0.08, 0.32), (0.28, 0.88, 0.96)),
    ]
    previews = []
    for fname, fn, cm, cs, ca in builders:
        fb = fn()
        fb.save(os.path.join(OUT_DIR, fname))
        # Grab peak frame (col 2, row 0) for visual contact sheet
        peak = fb.crop((FRAME_SZ * 2, 0, FRAME_SZ * 3, FRAME_SZ))
        previews.append((fname, _render_color_preview(peak, cm, cs, ca)))

    imp = build_impact_frames()
    imp.save(os.path.join(OUT_DIR, "vfx_2xko_impact_frames.png"))

    if save_preview_path:
        grid = Image.new("RGBA", (FRAME_SZ * 4, FRAME_SZ * 2), (10, 14, 22, 255))
        for i, (_, pimg) in enumerate(previews):
            grid.alpha_composite(pimg, ((i % 4) * FRAME_SZ, (i // 4) * FRAME_SZ))
        imp_thumb = imp.crop((0, 0, 640, 360)).resize((FRAME_SZ, FRAME_SZ), Image.LANCZOS)
        grid.alpha_composite(imp_thumb, (3 * FRAME_SZ, FRAME_SZ))
        grid.save(save_preview_path)
    print(f"[build_2xko_vfx] Hand-crafted 8 2XKO painterly flipbook VFX & Impact Frames in {OUT_DIR}")


if __name__ == "__main__":
    prev = "/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/3bfdbccc-ad78-4b39-a0ed-f5e563b5b4d8/scratch/vfx_2xko_preview.png"
    os.makedirs(os.path.dirname(prev), exist_ok=True)
    build_all(prev)
