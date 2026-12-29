"""Hand-crafted PyCairo procedural art & animated sprite-sheet generator for GHOSTBAND.

Art direction grounded in:
- Yoji Shinkawa (Metal Gear Solid Cold War ink-wash & tapered brush linework)
- Mike Mignola / Hades (solid-black chiaroscuro shadow sculpting & high-contrast rim light)
- Into the Breach / TF2 (100% distinct silhouette readability across all 26 units)
- Disney / ArcSys 12 Principles (anticipation, smear arcs, follow-through, secondary motion)

Zero AI images. 100% deterministic procedural vector-ink rendering via PyCairo + Pillow + NumPy.

Outputs:
- assets/sprites/units/sheet_{slug}_{p1|p2}.png (1024x1024, 4x4 frames of 256x256:
    Row 0 = IDLE, Row 1 = MOVE, Row 2 = ACTION, Row 3 = HURT)
- assets/sprites/units/unit_{slug}_{p1|p2}.png (256x256 crisp idle frame for compatibility)
- assets/sprites/portraits/portrait_{slug}.png (256x256 Shinkawa ink-wash close-up bust)
- assets/sprites/terrain/*.png (Cold War cartographic tiles, monolith wall, relay tower, props)
"""

import math
import os
import cairo
import numpy as np
from PIL import Image

ROOT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
UNIT_DIR = os.path.join(ROOT_DIR, "assets", "sprites", "units")
PORTRAIT_DIR = os.path.join(ROOT_DIR, "assets", "sprites", "portraits")
TERRAIN_DIR = os.path.join(ROOT_DIR, "assets", "sprites", "terrain")

# Cold War Graphic-Novel Palette (0..1 RGBA tuples for Cairo)
INK = (0.043, 0.055, 0.078, 1.0)          # #0B0E14 Deep charcoal ink
PAPER = (0.945, 0.937, 0.914, 1.0)        # #F1EFE9 Tactical dossier ivory
FLASH = (1.000, 0.965, 0.839, 1.0)        # #FFF6D6 Impact highlight
BRASS = (0.860, 0.670, 0.240, 1.0)        # Cold War brass / copper hardware
STEEL = (0.420, 0.485, 0.560, 1.0)        # Gunmetal steel highlight

TEAM_PALETTES = {
    "p1": {
        "main": (0.145, 0.675, 0.655, 1.0),     # Cold War NATO slate-teal
        "dark": (0.060, 0.240, 0.285, 1.0),     # Deep shadow teal
        "coat": (0.185, 0.248, 0.310, 1.0),     # Tactical slate-navy fatigues
        "coat_dark": (0.088, 0.118, 0.165, 1.0),
        "rim": (0.455, 0.975, 0.935, 1.0),      # Crisp cyan-jade rim light
        "glow": (0.298, 0.895, 0.965, 1.0),     # Visor / tech glow
        "accent": (0.950, 0.720, 0.050, 1.0),   # NATO tactical gold trim
    },
    "p2": {
        "main": (0.855, 0.235, 0.275, 1.0),     # Cold War OPFOR crimson-ochre
        "dark": (0.365, 0.080, 0.110, 1.0),     # Deep shadow crimson
        "coat": (0.270, 0.215, 0.205, 1.0),     # Warm charcoal-olive fatigues
        "coat_dark": (0.125, 0.092, 0.092, 1.0),
        "rim": (1.000, 0.565, 0.445, 1.0),      # Crisp coral-amber rim light
        "glow": (1.000, 0.320, 0.250, 1.0),     # Visor / tech glow
        "accent": (0.960, 0.640, 0.220, 1.0),   # OPFOR brass-amber trim
    },
}

DIV_COLORS = {
    "COMMANDER": (0.950, 0.720, 0.050, 1.0),
    "REGULAR": (0.610, 0.710, 0.810, 1.0),
    "ASSAULT": (0.930, 0.255, 0.305, 1.0),
    "DEFENSE": (0.298, 0.788, 0.941, 1.0),
    "SUPPORT": (0.180, 0.785, 0.725, 1.0),
    "RECON": (0.965, 0.635, 0.360, 1.0),
}

UNITS_META = [
    ("cmd_01", "COMMANDER", "human", "commander", "CMD-01"),
    ("reg_01", "REGULAR", "human", "jammer_troop", "REG-01"),
    ("reg_02", "REGULAR", "human", "medic", "REG-02"),
    ("reg_03", "REGULAR", "human", "ballistic_shield", "REG-03"),
    ("reg_04", "REGULAR", "human", "sapper", "REG-04"),
    ("reg_05", "REGULAR", "human", "enforcer", "REG-05"),
    ("ast_01", "ASSAULT", "human", "mortar", "AST-01"),
    ("ast_02", "ASSAULT", "human", "sniper", "AST-02"),
    ("ast_03", "ASSAULT", "human", "breacher", "AST-03"),
    ("ast_04", "ASSAULT", "human", "blade", "AST-04"),
    ("ast_05", "ASSAULT", "human", "siphon", "AST-05"),
    ("def_01", "DEFENSE", "human", "heavy_shield", "DEF-01"),
    ("def_02", "DEFENSE", "vehicle", "ew_truck", "DEF-02"),
    ("def_03", "DEFENSE", "turret", "aps_turret", "DEF-03"),
    ("def_04", "DEFENSE", "vehicle", "ram_apc", "DEF-04"),
    ("def_05", "DEFENSE", "vehicle", "chrono_apc", "DEF-05"),
    ("sup_01", "SUPPORT", "human", "engineer", "SUP-01"),
    ("sup_02", "SUPPORT", "human", "drone_op", "SUP-02"),
    ("sup_03", "SUPPORT", "human", "rappel_op", "SUP-03"),
    ("sup_04", "SUPPORT", "human", "airdrop_op", "SUP-04"),
    ("sup_05", "SUPPORT", "human", "purge_op", "SUP-05"),
    ("rcn_01", "RECON", "human", "df_op", "RCN-01"),
    ("rcn_02", "RECON", "human", "sar_op", "RCN-02"),
    ("rcn_03", "RECON", "human", "tracker", "RCN-03"),
    ("rcn_04", "RECON", "aerostat", "aerostat", "RCN-04"),
    ("rcn_05", "RECON", "human", "ew_sniper", "RCN-05"),
]

# Per-role distinct anatomical proportions and stance profiles so every unit has a unique silhouette
ROLE_PROFILES = {
    "commander":        {"hip_y": 296.0, "torso_h": 94.0, "torso_w": 36.0, "head_r": 27.0, "lean_bias": -0.05, "stance": "command"},
    "jammer_troop":     {"hip_y": 314.0, "torso_h": 80.0, "torso_w": 33.0, "head_r": 26.0, "lean_bias": 0.14,  "stance": "hunched"},
    "medic":            {"hip_y": 304.0, "torso_h": 84.0, "torso_w": 29.0, "head_r": 27.0, "lean_bias": 0.08,  "stance": "agile"},
    "ballistic_shield": {"hip_y": 316.0, "torso_h": 82.0, "torso_w": 38.0, "head_r": 27.0, "lean_bias": 0.04,  "stance": "brace"},
    "sapper":           {"hip_y": 324.0, "torso_h": 78.0, "torso_w": 31.0, "head_r": 26.0, "lean_bias": 0.22,  "stance": "crouch"},
    "enforcer":         {"hip_y": 298.0, "torso_h": 92.0, "torso_w": 46.0, "head_r": 29.0, "lean_bias": 0.06,  "stance": "bruiser"},
    "mortar":           {"hip_y": 344.0, "torso_h": 78.0, "torso_w": 36.0, "head_r": 27.0, "lean_bias": 0.16,  "stance": "kneel"},
    "sniper":           {"hip_y": 340.0, "torso_h": 76.0, "torso_w": 32.0, "head_r": 26.0, "lean_bias": 0.20,  "stance": "kneel"},
    "breacher":         {"hip_y": 304.0, "torso_h": 88.0, "torso_w": 44.0, "head_r": 29.0, "lean_bias": 0.10,  "stance": "bruiser"},
    "blade":            {"hip_y": 330.0, "torso_h": 78.0, "torso_w": 25.0, "head_r": 25.0, "lean_bias": 0.34,  "stance": "predator"},
    "siphon":           {"hip_y": 302.0, "torso_h": 88.0, "torso_w": 38.0, "head_r": 28.0, "lean_bias": 0.05,  "stance": "upright"},
    "heavy_shield":     {"hip_y": 292.0, "torso_h": 98.0, "torso_w": 52.0, "head_r": 30.0, "lean_bias": 0.02,  "stance": "juggernaut"},
    "engineer":         {"hip_y": 318.0, "torso_h": 80.0, "torso_w": 34.0, "head_r": 27.0, "lean_bias": 0.15,  "stance": "hunched"},
    "drone_op":         {"hip_y": 302.0, "torso_h": 86.0, "torso_w": 30.0, "head_r": 27.0, "lean_bias": -0.02, "stance": "upright"},
    "rappel_op":        {"hip_y": 266.0, "torso_h": 82.0, "torso_w": 30.0, "head_r": 26.0, "lean_bias": 0.16,  "stance": "airborne"},
    "airdrop_op":       {"hip_y": 302.0, "torso_h": 88.0, "torso_w": 33.0, "head_r": 27.0, "lean_bias": -0.04, "stance": "marshal"},
    "purge_op":         {"hip_y": 304.0, "torso_h": 88.0, "torso_w": 43.0, "head_r": 32.0, "lean_bias": 0.06,  "stance": "hazmat"},
    "df_op":            {"hip_y": 306.0, "torso_h": 84.0, "torso_w": 30.0, "head_r": 26.0, "lean_bias": 0.12,  "stance": "agile"},
    "sar_op":           {"hip_y": 300.0, "torso_h": 88.0, "torso_w": 33.0, "head_r": 26.0, "lean_bias": 0.04,  "stance": "upright"},
    "tracker":          {"hip_y": 326.0, "torso_h": 76.0, "torso_w": 26.0, "head_r": 25.0, "lean_bias": 0.28,  "stance": "predator"},
    "ew_sniper":        {"hip_y": 298.0, "torso_h": 92.0, "torso_w": 30.0, "head_r": 26.0, "lean_bias": 0.06,  "stance": "tall_scout"},
}


def _surface_to_pil(surface: cairo.ImageSurface) -> Image.Image:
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


def _fill_stroke_poly(ctx, pts, fill_col, stroke_col=INK, lw=5.0):
    if not pts:
        return
    ctx.new_path()
    ctx.move_to(pts[0][0], pts[0][1])
    for x, y in pts[1:]:
        ctx.line_to(x, y)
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


def _draw_capsule(ctx, p0, p1, r0, r1, fill_col, dark_col=None, lw=4.5):
    """Draw a tapered articulated limb/barrel segment with Mignola shadow side."""
    x0, y0 = p0
    x1, y1 = p1
    dx, dy = x1 - x0, y1 - y0
    dist = max(0.001, math.hypot(dx, dy))
    nx, ny = -dy / dist, dx / dist
    pts = [
        (x0 + nx * r0, y0 + ny * r0),
        (x1 + nx * r1, y1 + ny * r1),
        (x1 - nx * r1, y1 - ny * r1),
        (x0 - nx * r0, y0 - ny * r0),
    ]
    ctx.new_path()
    ctx.move_to(*pts[0])
    ctx.line_to(*pts[1])
    ctx.line_to(*pts[2])
    ctx.line_to(*pts[3])
    ctx.close_path()
    ctx.set_source_rgba(*fill_col)
    ctx.fill()
    if dark_col is not None:
        ctx.new_path()
        ctx.move_to(x0, y0)
        ctx.line_to(x1, y1)
        ctx.line_to(x1 - nx * r1, y1 - ny * r1)
        ctx.line_to(x0 - nx * r0, y0 - ny * r0)
        ctx.close_path()
        ctx.set_source_rgba(*dark_col)
        ctx.fill()
    ctx.set_source_rgba(*INK)
    ctx.set_line_width(lw)
    ctx.new_path()
    ctx.move_to(*pts[0])
    ctx.line_to(*pts[1])
    ctx.line_to(*pts[2])
    ctx.line_to(*pts[3])
    ctx.close_path()
    ctx.stroke()
    ctx.arc(x0, y0, r0 * 0.85, 0, math.tau)
    ctx.set_source_rgba(*fill_col)
    ctx.fill()
    ctx.arc(x1, y1, r1 * 0.85, 0, math.tau)
    ctx.set_source_rgba(*fill_col)
    ctx.fill()


def _draw_smear_arc(ctx, cx, cy, r_outer, r_inner, a0, a1, col_main, col_core=FLASH):
    """Shinkawa/ArcSys tapered motion smear crescent for ACTION frames."""
    steps = 18
    outer_pts = []
    inner_pts = []
    for i in range(steps + 1):
        u = i / steps
        ang = a0 + (a1 - a0) * u
        taper = math.sin(u * math.pi)
        ro = r_outer * (0.88 + 0.12 * taper)
        ri = r_outer - (r_outer - r_inner) * taper
        outer_pts.append((cx + math.cos(ang) * ro, cy + math.sin(ang) * ro))
        inner_pts.append((cx + math.cos(ang) * ri, cy + math.sin(ang) * ri))
    pts = outer_pts + list(reversed(inner_pts))
    _fill_stroke_poly(ctx, pts, (col_main[0], col_main[1], col_main[2], 0.90), INK, 4.0)
    core_pts = []
    for i in range(steps + 1):
        u = i / steps
        ang = a0 + (a1 - a0) * (0.14 + 0.72 * u)
        taper = math.sin(u * math.pi)
        rm = r_outer - (r_outer - r_inner) * 0.35
        core_pts.append((cx + math.cos(ang) * (rm + 7 * taper), cy + math.sin(ang) * (rm + 7 * taper)))
    for i in range(steps, -1, -1):
        u = i / steps
        ang = a0 + (a1 - a0) * (0.14 + 0.72 * u)
        taper = math.sin(u * math.pi)
        rm = r_outer - (r_outer - r_inner) * 0.35
        core_pts.append((cx + math.cos(ang) * (rm - 5 * taper), cy + math.sin(ang) * (rm - 5 * taper)))
    _fill_stroke_poly(ctx, core_pts, (col_core[0], col_core[1], col_core[2], 0.95), None, 0.0)


def _draw_ground_shadow(ctx, cx, cy, rx, ry, team_pal, div_col, phase_pulse=0.0):
    ctx.save()
    ctx.translate(cx, cy)
    ctx.scale(1.0, ry / rx)
    ctx.arc(0, 0, rx, 0, math.tau)
    ctx.set_source_rgba(0.03, 0.04, 0.06, 0.64)
    ctx.fill()
    ctx.set_line_width(6.5)
    ctx.arc(0, 0, rx * 0.95, math.radians(14), math.radians(166))
    ctx.set_source_rgba(team_pal["main"][0], team_pal["main"][1], team_pal["main"][2], 0.88 + 0.1 * phase_pulse)
    ctx.stroke()
    ctx.set_line_width(4.2)
    ctx.arc(0, 0, rx * 0.95, math.radians(194), math.radians(346))
    ctx.set_source_rgba(div_col[0], div_col[1], div_col[2], 0.62)
    ctx.stroke()
    ctx.restore()


def _compute_human_pose(state_idx: int, frame_idx: int, role_tag: str):
    """Return kinematic pose dict tailored per role archetype across IDLE/MOVE/ACTION/HURT."""
    prof = ROLE_PROFILES.get(role_tag, ROLE_PROFILES["medic"])
    stance = prof["stance"]
    p = {
        "bob_y": 0.0,
        "shift_x": 0.0,
        "lean": prof["lean_bias"],
        "head_tilt": 0.0,
        "l_knee": (-30.0, 58.0), "l_foot": (-40.0, 124.0),
        "r_knee": (28.0, 56.0), "r_foot": (38.0, 124.0),
        "l_elbow": (-42.0, 26.0), "l_hand": (24.0, 24.0),
        "r_elbow": (26.0, 32.0), "r_hand": (62.0, 14.0),
        "cape_sway": 0.0,
        "weapon_ang": -0.22,
        "weapon_kick": 0.0,
        "action_stage": -1,
        "glow_boost": 0.0,
        "hurt_flash": 0.0,
    }
    t = frame_idx / 4.0

    # Baseline stance legs & arms for IDLE before state animation
    if stance == "kneel":
        p["l_knee"], p["l_foot"] = (-38.0, 76.0), (-72.0, 86.0)
        p["r_knee"], p["r_foot"] = (48.0, 26.0), (42.0, 88.0)
        p["l_elbow"], p["l_hand"] = (-20.0, 24.0), (36.0, 18.0)
        p["r_elbow"], p["r_hand"] = (22.0, 26.0), (58.0, 16.0)
    elif stance == "airborne":
        p["l_knee"], p["l_foot"] = (-32.0, 52.0), (-64.0, 96.0)
        p["r_knee"], p["r_foot"] = (40.0, 34.0), (14.0, 92.0)
        p["l_elbow"], p["l_hand"] = (-52.0, -8.0), (-76.0, -34.0)
        p["r_elbow"], p["r_hand"] = (36.0, 12.0), (74.0, -14.0)
    elif stance == "predator":
        p["l_knee"], p["l_foot"] = (-56.0, 44.0), (-82.0, 98.0)
        p["r_knee"], p["r_foot"] = (52.0, 38.0), (68.0, 100.0)
        p["l_elbow"], p["l_hand"] = (-58.0, 12.0), (-86.0, 28.0)
        p["r_elbow"], p["r_hand"] = (32.0, 24.0), (72.0, 20.0)
    elif stance == "juggernaut":
        p["l_knee"], p["l_foot"] = (-36.0, 66.0), (-48.0, 134.0)
        p["r_knee"], p["r_foot"] = (36.0, 64.0), (46.0, 134.0)
        p["l_elbow"], p["l_hand"] = (-48.0, 24.0), (-16.0, 34.0)
        p["r_elbow"], p["r_hand"] = (38.0, 26.0), (62.0, 12.0)
    elif stance == "marshal":
        p["l_elbow"], p["l_hand"] = (-44.0, -14.0), (-78.0, -56.0)
        p["r_elbow"], p["r_hand"] = (44.0, -14.0), (78.0, -56.0)
    elif stance == "command":
        p["l_elbow"], p["l_hand"] = (-44.0, 18.0), (-22.0, 28.0)
        p["r_elbow"], p["r_hand"] = (38.0, 12.0), (74.0, -8.0)
    elif stance == "crouch":
        p["l_knee"], p["l_foot"] = (-44.0, 48.0), (-64.0, 104.0)
        p["r_knee"], p["r_foot"] = (40.0, 44.0), (54.0, 104.0)

    if state_idx == 0:  # IDLE
        breath = math.sin(t * math.tau)
        p["bob_y"] = breath * (9.0 if stance == "airborne" else 4.5)
        p["lean"] = prof["lean_bias"] + breath * 0.03
        p["head_tilt"] = math.cos(t * math.tau) * 0.04
        p["cape_sway"] = math.sin(t * math.tau + 0.7) * 18.0
        if stance == "marshal":
            wave = math.sin(t * math.tau) * 16.0
            p["l_hand"] = (-78.0 + wave * 0.4, -56.0 - wave)
            p["r_hand"] = (78.0 - wave * 0.4, -56.0 + wave)
            p["weapon_ang"] = -0.85 + breath * 0.25
        else:
            p["r_hand"] = (p["r_hand"][0] + breath * 2.5, p["r_hand"][1] + breath * 4.0)
            p["weapon_ang"] = (-0.06 if stance == "kneel" else -0.22) + breath * 0.04
        p["glow_boost"] = 0.35 + 0.30 * math.sin(t * math.tau)

    elif state_idx == 1:  # MOVE
        strides = [
            ((-48, 52), (-68, 114), (48, 46), (66, 112), -6.0, 0.22),
            ((-14, 60), (-22, 128), (22, 36), (12, 96), -14.0, 0.18),
            ((46, 48), (64, 114), (-46, 54), (-66, 116), -6.0, 0.24),
            ((20, 38), (14, 96), (-14, 60), (-22, 128), -14.0, 0.18),
        ]
        lk, lf, rk, rf, by, lean = strides[frame_idx]
        if stance == "airborne":
            p["bob_y"] = -14.0 + math.sin(t * math.tau) * 12.0
            p["lean"] = 0.32
            p["l_knee"], p["l_foot"] = (-52, 46), (-86, 86)
            p["r_knee"], p["r_foot"] = (32, 42), (4, 88)
        else:
            y_scale = 0.82 if stance in ("kneel", "predator", "crouch") else 1.0
            p["l_knee"], p["l_foot"] = (lk[0], lk[1] * y_scale), (lf[0], lf[1] * y_scale)
            p["r_knee"], p["r_foot"] = (rk[0], rk[1] * y_scale), (rf[0], rf[1] * y_scale)
            p["bob_y"] = by
            p["lean"] = lean + prof["lean_bias"] * 0.4
        arm_swing = (1.0 if frame_idx in (0, 1) else -1.0) * 16.0
        p["l_elbow"] = (-36.0 - arm_swing * 0.6, 22.0)
        p["l_hand"] = (16.0 - arm_swing * 0.4, 18.0)
        p["r_elbow"] = (28.0 + arm_swing * 0.5, 24.0)
        p["r_hand"] = (62.0 + arm_swing * 0.4, 10.0)
        p["cape_sway"] = -48.0 - (14.0 if frame_idx in (0, 2) else 0.0)
        p["weapon_ang"] = -0.32

    elif state_idx == 2:  # ACTION: 0=Anticipation, 1=Active+Smear, 2=Follow-through, 3=Recover
        p["action_stage"] = frame_idx
        if frame_idx == 0:
            p["shift_x"] = -28.0
            p["bob_y"] = 14.0 if stance != "airborne" else -16.0
            p["lean"] = -0.24
            if stance != "kneel":
                p["l_knee"], p["l_foot"] = (-44, 56), (-60, 124)
                p["r_knee"], p["r_foot"] = (24, 60), (34, 126)
            p["r_elbow"], p["r_hand"] = (4, -22), (24, -48)
            p["l_elbow"], p["l_hand"] = (-48, 6), (-18, 12)
            p["cape_sway"] = 30.0
            p["weapon_ang"] = -0.88
            p["glow_boost"] = 0.85
        elif frame_idx == 1:
            p["shift_x"] = 38.0
            p["bob_y"] = -6.0 if stance != "airborne" else -24.0
            p["lean"] = 0.32
            if stance != "kneel":
                p["l_knee"], p["l_foot"] = (-42, 58), (-72, 126)
                p["r_knee"], p["r_foot"] = (54, 50), (74, 126)
            p["r_elbow"], p["r_hand"] = (56, -8), (106, -14)
            p["l_elbow"], p["l_hand"] = (-16, 10), (38, 10)
            p["cape_sway"] = -66.0
            p["weapon_ang"] = 0.04
            p["weapon_kick"] = 15.0
            p["glow_boost"] = 1.0
        elif frame_idx == 2:
            p["shift_x"] = 18.0
            p["bob_y"] = 2.0
            p["lean"] = 0.16
            if stance != "kneel":
                p["l_knee"], p["l_foot"] = (-36, 60), (-56, 126)
                p["r_knee"], p["r_foot"] = (40, 56), (54, 126)
            p["r_elbow"], p["r_hand"] = (42, -16), (84, -28)
            p["l_elbow"], p["l_hand"] = (-26, 14), (22, 12)
            p["cape_sway"] = -38.0
            p["weapon_ang"] = -0.34
            p["weapon_kick"] = 8.0
            p["glow_boost"] = 0.65
        else:
            p["shift_x"] = 4.0
            p["bob_y"] = 3.0
            p["lean"] = prof["lean_bias"] + 0.04
            p["r_elbow"], p["r_hand"] = (28, 28), (60, 14)
            p["cape_sway"] = -12.0
            p["weapon_ang"] = -0.22
            p["glow_boost"] = 0.30

    else:  # HURT
        flinch = [1.0, 0.72, 0.38, 0.12][frame_idx]
        p["shift_x"] = -32.0 * flinch
        p["bob_y"] = 10.0 * flinch
        p["lean"] = -0.34 * flinch
        p["head_tilt"] = -0.26 * flinch
        p["r_elbow"] = (16.0 - 22.0 * flinch, 16.0 - 28.0 * flinch)
        p["r_hand"] = (44.0 - 32.0 * flinch, 0.0 - 30.0 * flinch)
        p["l_elbow"] = (-44.0, 8.0 - 24.0 * flinch)
        p["l_hand"] = (-16.0, 4.0 - 18.0 * flinch)
        p["cape_sway"] = 44.0 * flinch
        p["hurt_flash"] = flinch

    if role_tag in ("heavy_shield", "ballistic_shield"):
        p["r_hand"] = (p["r_hand"][0] - 6.0, p["r_hand"][1] - 4.0)
        p["weapon_ang"] = 0.0
    elif role_tag == "blade" and state_idx == 0:
        p["weapon_ang"] = 0.36
    elif role_tag == "sapper" and state_idx == 0:
        p["weapon_ang"] = 0.42
    return p


def _draw_rear_gear(ctx, role_tag: str, cx: float, hip_y: float, sh_x: float, sh_y: float,
                    sway: float, team_pal: dict, div_col, state_idx: int, frame_idx: int):
    """Distinct oversized back silhouettes: capes, Tesla spires, SAR dishes, hazmat tanks, ghillie."""
    if role_tag == "commander":
        # Sweeping asymmetrical Cold War officer greatcoat / mantle with gold trim!
        coat_pts = [
            (sh_x - 38, sh_y - 2),
            (cx - 28, hip_y + 18),
            (cx - 98 + sway * 1.15, hip_y + 122),
            (cx + 22 + sway * 0.5, hip_y + 114),
            (cx + 24, hip_y + 12),
        ]
        _fill_stroke_poly(ctx, coat_pts, team_pal["dark"], INK, 5.5)
        # Gold officer hem stripe along bottom of cloak
        ctx.set_source_rgba(*div_col)
        ctx.set_line_width(6.0)
        ctx.move_to(cx - 90 + sway * 1.1, hip_y + 112)
        ctx.line_to(cx + 18 + sway * 0.5, hip_y + 104)
        ctx.stroke()

    elif role_tag == "sniper":
        # Jagged foliage Ghillie Mantle breaking up upper silhouette completely!
        mantle = [
            (sh_x - 52, sh_y - 22),
            (sh_x - 86 + sway * 0.6, sh_y + 24),
            (cx - 72 + sway * 0.8, hip_y + 46),
            (cx - 92 + sway * 0.9, hip_y + 78),
            (cx - 28 + sway * 0.5, hip_y + 84),
            (cx + 12, hip_y + 44),
            (sh_x + 28, sh_y + 14),
        ]
        _fill_stroke_poly(ctx, mantle, (0.14, 0.24, 0.20, 1.0), INK, 5.5)
        # Ghillie leaf strips
        for lx, ly in ((-46, 12), (-62, 46), (-32, 58)):
            _fill_stroke_poly(ctx, [
                (sh_x + lx, sh_y + ly),
                (sh_x + lx - 24 + sway * 0.4, sh_y + ly + 18),
                (sh_x + lx - 4 + sway * 0.3, sh_y + ly + 26),
            ], team_pal["main"], INK, 3.5)

    elif role_tag == "ew_sniper":
        # High-tech asymmetrical cyber-recon half-cape with glowing telemetry strip
        cape = [
            (sh_x - 32, sh_y - 6),
            (sh_x - 84 + sway * 1.1, hip_y + 92),
            (cx - 24 + sway * 0.8, hip_y + 108),
            (cx + 4, hip_y + 14),
        ]
        _fill_stroke_poly(ctx, cape, team_pal["coat_dark"], INK, 5.0)
        ctx.set_source_rgba(*div_col)
        ctx.set_line_width(4.5)
        ctx.move_to(sh_x - 36, sh_y + 14)
        ctx.line_to(sh_x - 74 + sway * 1.0, hip_y + 86)
        ctx.stroke()

    elif role_tag == "blade":
        # Twin long flowing Shinobi-Cold-War crimson/gold scarf ribbons + reverse back scabbard
        _fill_stroke_poly(ctx, [(sh_x - 28, sh_y + 8), (sh_x - 108 + sway * 1.3, sh_y - 14),
                                (sh_x - 94 + sway * 1.2, sh_y + 12), (sh_x - 18, sh_y + 24)], div_col, INK, 4.5)
        _fill_stroke_poly(ctx, [(sh_x - 24, sh_y + 20), (sh_x - 122 + sway * 1.5, sh_y + 38),
                                (sh_x - 102 + sway * 1.3, sh_y + 62), (sh_x - 14, sh_y + 34)], team_pal["glow"], INK, 4.0)

    elif role_tag == "jammer_troop":
        # Oversized boxy Cold War Manpack EW Jammer with 3 tall staggering whip antennas!
        pack = [(sh_x - 78, sh_y - 26), (sh_x - 14, sh_y - 26), (sh_x - 12, hip_y + 10), (sh_x - 82, hip_y + 6)]
        _fill_stroke_poly(ctx, pack, team_pal["coat_dark"], INK, 5.5)
        _fill_stroke_poly(ctx, [(sh_x - 68, sh_y - 14), (sh_x - 26, sh_y - 14), (sh_x - 26, sh_y + 12), (sh_x - 68, sh_y + 12)], team_pal["main"], INK, 3.5)
        for ax, ah, tip_r in ((-70, 146, 8), (-48, 124, 6), (-26, 98, 5)):
            tip_x = sh_x + ax - 16 + sway * 0.45
            tip_y = sh_y - ah
            ctx.set_source_rgba(*INK)
            ctx.set_line_width(6.5)
            ctx.move_to(sh_x + ax, sh_y - 26)
            ctx.line_to(tip_x, tip_y)
            ctx.stroke()
            ctx.arc(tip_x, tip_y, tip_r, 0, math.tau)
            ctx.set_source_rgba(*team_pal["glow"])
            ctx.fill_preserve()
            ctx.set_source_rgba(*INK)
            ctx.set_line_width(3.0)
            ctx.stroke()

    elif role_tag == "siphon":
        # Towering TWIN TESLA SPIRES behind shoulders with crackling lightning arcs!
        for sx_off, ang in ((-46, -0.32), (24, 0.24)):
            ctx.save()
            ctx.translate(sh_x + sx_off, sh_y - 14)
            ctx.rotate(ang)
            _fill_stroke_poly(ctx, [(-12, 16), (-8, -92), (8, -92), (12, 16)], STEEL, INK, 4.5)
            for ry in (-24, -46, -68):
                _fill_stroke_poly(ctx, [(-22, ry - 5), (22, ry - 5), (22, ry + 5), (-22, ry + 5)], BRASS, INK, 3.0)
            ctx.arc(0, -100, 15, 0, math.tau)
            ctx.set_source_rgba(*div_col)
            ctx.fill_preserve()
            ctx.set_source_rgba(*INK)
            ctx.set_line_width(4.0)
            ctx.stroke()
            ctx.restore()
        # Crackling arc bridging the two spires!
        ctx.set_source_rgba(*FLASH)
        ctx.set_line_width(4.5)
        ctx.move_to(sh_x - 76, sh_y - 108)
        ctx.line_to(sh_x - 32, sh_y - 132 + (12 if frame_idx % 2 == 0 else -8))
        ctx.line_to(sh_x + 48, sh_y - 110)
        ctx.stroke()

    elif role_tag == "sar_op":
        # MASSIVE curved white Parabolic SAR Radar Dish towering over back shoulder!
        ctx.save()
        ctx.translate(sh_x - 58, sh_y - 46)
        ctx.rotate(-0.42 + sway * 0.004)
        ctx.arc(0, 0, 68, math.radians(-82), math.radians(82))
        ctx.close_path()
        ctx.set_source_rgba(*PAPER)
        ctx.fill_preserve()
        ctx.set_source_rgba(*INK)
        ctx.set_line_width(6.0)
        ctx.stroke()
        # Inner dish contour ring & feed horn
        ctx.arc(0, 0, 46, math.radians(-68), math.radians(68))
        ctx.set_source_rgba(*div_col)
        ctx.set_line_width(4.5)
        ctx.stroke()
        ctx.set_source_rgba(*INK)
        ctx.set_line_width(5.5)
        ctx.move_to(0, 0)
        ctx.line_to(56, 0)
        ctx.stroke()
        ctx.arc(58, 0, 9, 0, math.tau)
        ctx.set_source_rgba(*div_col)
        ctx.fill_preserve()
        ctx.set_source_rgba(*INK)
        ctx.set_line_width(3.0)
        ctx.stroke()
        ctx.restore()

    elif role_tag == "purge_op":
        # Twin bulky glowing pressurized decontamination tanks on back + feed hoses!
        for tx, ty in ((-64, -28), (-36, -34)):
            _fill_stroke_poly(ctx, [(sh_x + tx - 14, sh_y + ty), (sh_x + tx + 14, sh_y + ty),
                                    (sh_x + tx + 16, hip_y + 12), (sh_x + tx - 16, hip_y + 12)], div_col, INK, 5.0)
            _fill_stroke_poly(ctx, [(sh_x + tx - 14, sh_y + ty + 24), (sh_x + tx + 14, sh_y + ty + 24),
                                    (sh_x + tx + 14, sh_y + ty + 40), (sh_x + tx - 14, sh_y + ty + 40)], PAPER, INK, 3.0)
            ctx.arc(sh_x + tx, sh_y + ty, 14, math.pi, math.tau)
            ctx.set_source_rgba(*BRASS)
            ctx.fill_preserve()
            ctx.set_source_rgba(*INK)
            ctx.set_line_width(4.0)
            ctx.stroke()

    elif role_tag == "rappel_op":
        # Twin high-speed motorized grapple winch drums + airborne suspension lines shooting up!
        for wx, wy in ((-52, -12), (-36, 18)):
            ctx.arc(sh_x + wx, sh_y + wy, 20, 0, math.tau)
            ctx.set_source_rgba(*div_col)
            ctx.fill_preserve()
            ctx.set_source_rgba(*INK)
            ctx.set_line_width(5.0)
            ctx.stroke()
            ctx.arc(sh_x + wx, sh_y + wy, 8, 0, math.tau)
            ctx.set_source_rgba(*PAPER)
            ctx.fill()
        # Twin angled grapple suspension cables anchoring into sky!
        ctx.set_source_rgba(*FLASH)
        ctx.set_line_width(4.5)
        ctx.move_to(sh_x - 42, sh_y - 24)
        ctx.line_to(sh_x - 135, 16)
        ctx.move_to(sh_x + 12, sh_y - 20)
        ctx.line_to(sh_x + 120, 14)
        ctx.stroke()

    elif role_tag == "medic":
        # White Cryo-Med pack with glowing green/cyan vials
        _fill_stroke_poly(ctx, [(sh_x - 60, sh_y - 14), (sh_x - 18, sh_y - 14), (sh_x - 18, hip_y - 2), (sh_x - 62, hip_y - 2)], PAPER, INK, 5.0)
        _fill_stroke_poly(ctx, [(sh_x - 50, sh_y - 4), (sh_x - 28, sh_y - 4), (sh_x - 28, sh_y + 24), (sh_x - 50, sh_y + 24)], (0.90, 0.20, 0.24, 1.0), INK, 2.5)

    elif role_tag == "airdrop_op":
        # Orange/gold flare-chute supply pack + upright beacon rod
        _fill_stroke_poly(ctx, [(sh_x - 62, sh_y - 16), (sh_x - 18, sh_y - 16), (sh_x - 18, hip_y + 2), (sh_x - 62, hip_y + 2)], div_col, INK, 5.0)
        ctx.set_source_rgba(*INK)
        ctx.set_line_width(6.0)
        ctx.move_to(sh_x - 44, sh_y - 16)
        ctx.line_to(sh_x - 52, sh_y - 94)
        ctx.stroke()
        ctx.arc(sh_x - 52, sh_y - 98, 12, 0, math.tau)
        ctx.set_source_rgba(*FLASH)
        ctx.fill_preserve()
        ctx.set_source_rgba(*div_col)
        ctx.set_line_width(4.0)
        ctx.stroke()

    elif role_tag == "engineer":
        # Heavy industrial tool-rig backpack + glowing amber caution strobe lamp over shoulder
        _fill_stroke_poly(ctx, [(sh_x - 66, sh_y - 18), (sh_x - 16, sh_y - 18), (sh_x - 14, hip_y + 8), (sh_x - 68, hip_y + 8)], team_pal["coat_dark"], INK, 5.0)
        ctx.set_source_rgba(*INK)
        ctx.set_line_width(6.0)
        ctx.move_to(sh_x - 46, sh_y - 18)
        ctx.line_to(sh_x - 46, sh_y - 62)
        ctx.stroke()
        ctx.arc(sh_x - 46, sh_y - 68, 13, 0, math.tau)
        ctx.set_source_rgba(*BRASS)
        ctx.fill_preserve()
        ctx.set_source_rgba(*INK)
        ctx.set_line_width(4.0)
        ctx.stroke()


def _draw_bespoke_head(ctx, role_tag: str, head_r: float, team_pal: dict, div_col, sway: float):
    """Draw 100% distinct headgear/helmet/visor/mask silhouettes for each unit."""
    # Neck collar
    _fill_stroke_poly(ctx, [(-14, 14), (14, 14), (18, 30), (-18, 30)], INK, INK, 2.0)

    if role_tag == "purge_op":
        # Bulbous glass HAZMAT bubble dome helmet + twin circular gas filters!
        ctx.arc(0, -4, 36, 0, math.tau)
        ctx.set_source_rgba(div_col[0] * 0.45 + 0.15, div_col[1] * 0.55 + 0.2, div_col[2] * 0.55 + 0.2, 0.92)
        ctx.fill_preserve()
        ctx.set_source_rgba(*INK)
        ctx.set_line_width(6.0)
        ctx.stroke()
        # Specular glass reflection crescent
        ctx.arc(-8, -14, 18, math.radians(200), math.radians(310))
        ctx.set_source_rgba(*FLASH)
        ctx.set_line_width(5.5)
        ctx.stroke()
        # Heavy brass neck ring + twin respirator canisters
        _fill_stroke_poly(ctx, [(-30, 20), (30, 20), (34, 34), (-34, 34)], BRASS, INK, 4.5)
        for fx in (-22, 24):
            ctx.arc(fx, 14, 12, 0, math.tau)
            ctx.set_source_rgba(*PAPER)
            ctx.fill_preserve()
            ctx.set_source_rgba(*INK)
            ctx.set_line_width(4.0)
            ctx.stroke()
        return

    # Base cranium / balaclava
    ctx.arc(0, 0, head_r, 0, math.tau)
    ctx.set_source_rgba(*team_pal["coat_dark"])
    ctx.fill_preserve()
    ctx.set_source_rgba(*INK)
    ctx.set_line_width(5.5)
    ctx.stroke()

    if role_tag == "commander":
        # Tall Cold War General Peaked Officer Cap + Gold Eagle Crest + Tactical Monocle!
        _fill_stroke_poly(ctx, [(-42, -16), (48, -22), (38, -46), (-34, -40)], team_pal["main"], INK, 5.5)
        _fill_stroke_poly(ctx, [(-28, -16), (52, -14), (56, -4), (-22, -6)], INK, INK, 2.5)
        _fill_stroke_poly(ctx, [(-12, -38), (16, -38), (12, -20), (-8, -20)], div_col, INK, 3.0)
        ctx.arc(14, 2, 10, 0, math.tau)
        ctx.set_source_rgba(*team_pal["glow"])
        ctx.fill_preserve()
        ctx.set_source_rgba(*INK)
        ctx.set_line_width(3.0)
        ctx.stroke()

    elif role_tag == "blade":
        # Sharp aerodynamic pointed assassin cowl + blazing slanted eye slit
        _fill_stroke_poly(ctx, [(-36, 12), (-30, -34), (16, -38), (34, -4), (18, 22), (-22, 22)], team_pal["dark"], INK, 5.5)
        _fill_stroke_poly(ctx, [(2, -8), (32, -14), (28, 2), (4, 6)], div_col, INK, 2.5)

    elif role_tag == "sniper":
        # Deep jagged Ghillie Hood + oversized asymmetric sniper monocle optic
        _fill_stroke_poly(ctx, [(-38, 18), (-34, -34), (26, -38), (40, -6), (26, 20)], (0.14, 0.25, 0.20, 1.0), INK, 5.5)
        ctx.arc(18, -2, 12, 0, math.tau)
        ctx.set_source_rgba(*div_col)
        ctx.fill_preserve()
        ctx.set_source_rgba(*INK)
        ctx.set_line_width(4.0)
        ctx.stroke()
        ctx.arc(18, -2, 4, 0, math.tau)
        ctx.set_source_rgba(*FLASH)
        ctx.fill()

    elif role_tag == "ew_sniper":
        # Sleek angular recon cowl + 3-dot triangular tri-optic cyber NVG!
        _fill_stroke_poly(ctx, [(-34, 14), (-28, -32), (26, -30), (34, 0), (20, 18)], team_pal["coat"], INK, 5.0)
        for ox, oy in ((12, -10), (24, -4), (14, 6)):
            ctx.arc(ox, oy, 5.5, 0, math.tau)
            ctx.set_source_rgba(*div_col)
            ctx.fill_preserve()
            ctx.set_source_rgba(*INK)
            ctx.set_line_width(2.5)
            ctx.stroke()

    elif role_tag == "sapper":
        # Wide-brim recon boonie hat + QUAD-LENS NVG bar jutting forward!
        _fill_stroke_poly(ctx, [(-44, -10), (44, -10), (32, -26), (-32, -26)], team_pal["main"], INK, 5.0)
        _fill_stroke_poly(ctx, [(-24, -26), (24, -26), (20, -38), (-20, -38)], team_pal["coat"], INK, 4.5)
        for ox, oy in ((10, -2), (24, -4), (34, 0)):
            ctx.arc(ox, oy, 6.5, 0, math.tau)
            ctx.set_source_rgba(*team_pal["glow"])
            ctx.fill_preserve()
            ctx.set_source_rgba(*INK)
            ctx.set_line_width(2.5)
            ctx.stroke()

    elif role_tag == "medic":
        # Crisp bright WHITE medic helmet with bold crimson cross
        ctx.arc(0, -4, 31, math.pi, math.tau)
        ctx.close_path()
        ctx.set_source_rgba(*PAPER)
        ctx.fill_preserve()
        ctx.set_source_rgba(*INK)
        ctx.set_line_width(5.5)
        ctx.stroke()
        _fill_stroke_poly(ctx, [(-5, -28), (7, -28), (7, -8), (-5, -8)], (0.92, 0.18, 0.22, 1.0), None, 0)
        _fill_stroke_poly(ctx, [(-12, -21), (14, -21), (14, -13), (-12, -13)], (0.92, 0.18, 0.22, 1.0), None, 0)
        _fill_stroke_poly(ctx, [(4, -2), (26, -2), (24, 8), (4, 8)], team_pal["glow"], INK, 2.5)

    elif role_tag == "rappel_op":
        # Iconic slanted airborne paratrooper beret + trailing ribbon + wind goggles!
        _fill_stroke_poly(ctx, [(-40, -10), (-22, -40), (30, -32), (34, -12)], div_col, INK, 5.5)
        _fill_stroke_poly(ctx, [(-34, -12), (-62 + sway * 0.6, 2), (-52 + sway * 0.6, 12), (-26, -4)], div_col, INK, 3.5)
        _fill_stroke_poly(ctx, [(2, -8), (32, -8), (30, 8), (2, 8)], FLASH, INK, 3.5)

    elif role_tag == "heavy_shield":
        # Towering Knight-like Riot Juggernaut welded steel visor helmet with glowing horizontal slit!
        _fill_stroke_poly(ctx, [(-34, 22), (-36, -26), (-12, -42), (22, -40), (36, -22), (34, 22)], team_pal["main"], INK, 6.0)
        _fill_stroke_poly(ctx, [(-10, -8), (34, -8), (34, 4), (-10, 4)], FLASH, INK, 3.5)

    elif role_tag in ("enforcer", "breacher"):
        # Heavy EOD blast-visor helmet with armored jaw-guard / blast collar!
        ctx.arc(0, -4, 33, math.radians(170), math.radians(370))
        ctx.close_path()
        ctx.set_source_rgba(*team_pal["main"])
        ctx.fill_preserve()
        ctx.set_source_rgba(*INK)
        ctx.set_line_width(5.5)
        ctx.stroke()
        _fill_stroke_poly(ctx, [(-8, -10), (32, -10), (30, 8), (-6, 8)], div_col, INK, 3.5)
        _fill_stroke_poly(ctx, [(-24, 12), (32, 10), (26, 28), (-20, 28)], STEEL, INK, 4.5)

    elif role_tag == "siphon":
        # Insulated Faraday-cage dome helmet with glowing copper coil crown!
        ctx.arc(0, -4, 32, 0, math.tau)
        ctx.set_source_rgba(*team_pal["coat"])
        ctx.fill_preserve()
        ctx.set_source_rgba(*INK)
        ctx.set_line_width(5.5)
        ctx.stroke()
        _fill_stroke_poly(ctx, [(-20, -34), (20, -34), (16, -48), (-16, -48)], BRASS, INK, 4.0)
        ctx.arc(14, -2, 13, 0, math.tau)
        ctx.set_source_rgba(*div_col)
        ctx.fill_preserve()
        ctx.set_source_rgba(*INK)
        ctx.set_line_width(3.5)
        ctx.stroke()

    elif role_tag == "tracker":
        # Sleek canine/fox-ear twin acoustic DF sensor fins on helmet!
        _fill_stroke_poly(ctx, [(-20, -18), (-34, -52), (-2, -26)], div_col, INK, 4.5)
        _fill_stroke_poly(ctx, [(2, -22), (16, -54), (24, -18)], div_col, INK, 4.5)
        ctx.arc(0, -2, 26, math.radians(180), math.radians(360))
        ctx.close_path()
        ctx.set_source_rgba(*team_pal["main"])
        ctx.fill_preserve()
        ctx.set_source_rgba(*INK)
        ctx.set_line_width(5.0)
        ctx.stroke()
        _fill_stroke_poly(ctx, [(2, -8), (28, -10), (24, 4), (4, 6)], FLASH, INK, 2.5)

    elif role_tag == "df_op":
        # Oversized acoustic-dish ear headphones + side antenna mic!
        ctx.arc(0, -4, 28, math.radians(175), math.radians(365))
        ctx.close_path()
        ctx.set_source_rgba(*team_pal["coat"])
        ctx.fill_preserve()
        ctx.set_source_rgba(*INK)
        ctx.set_line_width(5.0)
        ctx.stroke()
        # Big circular radar ear-cup
        ctx.arc(-8, 2, 18, 0, math.tau)
        ctx.set_source_rgba(*div_col)
        ctx.fill_preserve()
        ctx.set_source_rgba(*INK)
        ctx.set_line_width(4.5)
        ctx.stroke()
        _fill_stroke_poly(ctx, [(6, -6), (28, -6), (26, 6), (6, 6)], team_pal["glow"], INK, 2.5)

    elif role_tag == "engineer":
        # Industrial yellow/brass combat hard-hat with pushed-up glowing welding goggles!
        ctx.arc(0, -6, 31, math.pi, math.tau)
        ctx.close_path()
        ctx.set_source_rgba(*BRASS)
        ctx.fill_preserve()
        ctx.set_source_rgba(*INK)
        ctx.set_line_width(5.0)
        ctx.stroke()
        _fill_stroke_poly(ctx, [(-34, -8), (38, -8), (36, -2), (-34, -2)], BRASS, INK, 3.5)
        for gx in (4, 22):
            ctx.arc(gx, -16, 9, 0, math.tau)
            ctx.set_source_rgba(*team_pal["glow"])
            ctx.fill_preserve()
            ctx.set_source_rgba(*INK)
            ctx.set_line_width(3.0)
            ctx.stroke()

    elif role_tag == "airdrop_op":
        # High-vis striped flight-deck marshal helmet with oversized safety earmuffs!
        ctx.arc(0, -4, 30, math.radians(170), math.radians(370))
        ctx.close_path()
        ctx.set_source_rgba(*PAPER)
        ctx.fill_preserve()
        ctx.set_source_rgba(*INK)
        ctx.set_line_width(5.0)
        ctx.stroke()
        _fill_stroke_poly(ctx, [(-10, -34), (10, -34), (10, -4), (-10, -4)], div_col, INK, 3.0)
        _fill_stroke_poly(ctx, [(2, -6), (30, -6), (28, 8), (2, 8)], INK, INK, 2.5)
        ctx.arc(-10, 4, 14, 0, math.tau)
        ctx.set_source_rgba(*div_col)
        ctx.fill_preserve()
        ctx.set_source_rgba(*INK)
        ctx.set_line_width(4.0)
        ctx.stroke()

    elif role_tag == "drone_op":
        # Sleek wraparound glowing VR / telemetry headset!
        _fill_stroke_poly(ctx, [(-22, -16), (34, -14), (34, 8), (-22, 6)], PAPER, INK, 4.5)
        _fill_stroke_poly(ctx, [(-4, -10), (30, -8), (30, 4), (-4, 2)], team_pal["glow"], INK, 2.5)
        ctx.set_source_rgba(*INK)
        ctx.set_line_width(5.0)
        ctx.move_to(-18, -14)
        ctx.line_to(-26, -54)
        ctx.stroke()

    elif role_tag == "mortar":
        # Wide steel artillery pot-helmet with strapped shell-band + big ear protectors!
        ctx.arc(0, -6, 33, math.radians(168), math.radians(372))
        ctx.close_path()
        ctx.set_source_rgba(*team_pal["main"])
        ctx.fill_preserve()
        ctx.set_source_rgba(*INK)
        ctx.set_line_width(5.5)
        ctx.stroke()
        _fill_stroke_poly(ctx, [(-32, -14), (32, -14), (32, -6), (-32, -6)], div_col, INK, 3.0)
        ctx.arc(-12, 4, 15, 0, math.tau)
        ctx.set_source_rgba(*PAPER)
        ctx.fill_preserve()
        ctx.set_source_rgba(*INK)
        ctx.set_line_width(4.0)
        ctx.stroke()

    elif role_tag == "jammer_troop":
        # Flat Cold War field cap + thick radio headset band!
        _fill_stroke_poly(ctx, [(-30, -14), (40, -14), (30, -30), (-26, -30)], team_pal["main"], INK, 5.0)
        ctx.arc(-8, 2, 13, 0, math.tau)
        ctx.set_source_rgba(*PAPER)
        ctx.fill_preserve()
        ctx.set_source_rgba(*INK)
        ctx.set_line_width(3.5)
        ctx.stroke()
        _fill_stroke_poly(ctx, [(6, -6), (26, -6), (24, 4), (6, 4)], team_pal["glow"], INK, 2.5)

    else:
        # Ballistic Shield / SAR Op distinct tactical visor helmets
        ctx.arc(0, -4, 30, math.radians(175), math.radians(365))
        ctx.close_path()
        ctx.set_source_rgba(*team_pal["main"])
        ctx.fill_preserve()
        ctx.set_source_rgba(*INK)
        ctx.set_line_width(5.5)
        ctx.stroke()
        _fill_stroke_poly(ctx, [(2, -10), (32, -10), (30, 10), (2, 10)], team_pal["glow"], INK, 3.5)


def _draw_human_operator(ctx, role_tag: str, team_pal: dict, div_col, state_idx: int, frame_idx: int):
    prof = ROLE_PROFILES.get(role_tag, ROLE_PROFILES["medic"])
    pose = _compute_human_pose(state_idx, frame_idx, role_tag)
    cx = 256.0 + pose["shift_x"]
    hip_y = prof["hip_y"] + pose["bob_y"]
    lean = pose["lean"]
    torso_h = prof["torso_h"]
    torso_w = prof["torso_w"]
    sh_x = cx + math.sin(lean) * torso_h
    sh_y = hip_y - math.cos(lean) * torso_h
    hd_x = sh_x + math.sin(lean + pose["head_tilt"]) * 40.0
    hd_y = sh_y - math.cos(lean + pose["head_tilt"]) * 40.0

    # 1. Ground shadow & faction chevron arc (smaller shadow if airborne!)
    sh_rx = 74.0 if prof["stance"] == "airborne" else (112.0 if prof["stance"] == "juggernaut" else 96.0)
    _draw_ground_shadow(ctx, cx, 434.0, sh_rx, 26.0, team_pal, div_col, pose["glow_boost"])

    # 2. Rear secondary motion (bespoke capes, Tesla spires, SAR dish, hazmat tanks, ghillie)
    sway = pose["cape_sway"]
    _draw_rear_gear(ctx, role_tag, cx, hip_y, sh_x, sh_y, sway, team_pal, div_col, state_idx, frame_idx)

    # 3. Left (back) leg & boot
    leg_thick = 22 if prof["stance"] in ("juggernaut", "bruiser") else (15 if prof["stance"] == "predator" else 18)
    lk = (cx + pose["l_knee"][0], hip_y + pose["l_knee"][1])
    lf = (cx + pose["l_foot"][0], hip_y + pose["l_foot"][1])
    _draw_capsule(ctx, (cx - 14, hip_y), lk, leg_thick, leg_thick - 3, team_pal["coat_dark"], INK, 4.5)
    _draw_capsule(ctx, lk, lf, leg_thick - 4, leg_thick - 6, team_pal["coat_dark"], INK, 4.5)
    _fill_stroke_poly(ctx, [(lf[0] - 12, lf[1] - 6), (lf[0] + 24, lf[1] - 4), (lf[0] + 28, lf[1] + 10), (lf[0] - 14, lf[1] + 10)], INK, INK, 3.0)

    # 4. Left (back) arm + off-hand props (Commander holo-tablet, Blade off-hand katana, Airdrop left wand!)
    le = (sh_x + pose["l_elbow"][0], sh_y + pose["l_elbow"][1])
    lh = (sh_x + pose["l_hand"][0], sh_y + pose["l_hand"][1])
    _draw_capsule(ctx, (sh_x - torso_w * 0.72, sh_y + 6), le, 14, 12, team_pal["coat_dark"], INK, 4.5)
    _draw_capsule(ctx, le, lh, 11, 10, team_pal["coat"], team_pal["coat_dark"], 4.5)

    if role_tag == "blade":
        # Second reverse-grip vibro-blade in back hand!
        _fill_stroke_poly(ctx, [(lh[0], lh[1] - 5), (lh[0] - 86, lh[1] + 22), (lh[0] - 104, lh[1] + 10), (lh[0] - 68, lh[1] - 4), (lh[0], lh[1] + 6)], PAPER, INK, 4.0)
    elif role_tag == "airdrop_op":
        # Left raised illuminated marshaling wand!
        _fill_stroke_poly(ctx, [(lh[0] - 8, lh[1] + 6), (lh[0] - 44, lh[1] - 58), (lh[0] - 24, lh[1] - 68), (lh[0] + 10, lh[1] - 4)], div_col, INK, 4.5)
        _fill_stroke_poly(ctx, [(lh[0] - 38, lh[1] - 48), (lh[0] - 28, lh[1] - 54), (lh[0] - 12, lh[1] - 22), (lh[0] - 22, lh[1] - 16)], FLASH, None, 0)
    elif role_tag == "commander":
        # Glowing tactical field holo-tablet in left hand!
        _fill_stroke_poly(ctx, [(lh[0] - 26, lh[1] - 22), (lh[0] + 18, lh[1] - 28), (lh[0] + 22, lh[1] + 10), (lh[0] - 22, lh[1] + 14)], INK, INK, 3.0)
        _fill_stroke_poly(ctx, [(lh[0] - 20, lh[1] - 16), (lh[0] + 12, lh[1] - 20), (lh[0] + 16, lh[1] + 4), (lh[0] - 16, lh[1] + 8)], team_pal["glow"], None, 0)

    # 5. Right (front) leg & boot
    rk = (cx + pose["r_knee"][0], hip_y + pose["r_knee"][1])
    rf = (cx + pose["r_foot"][0], hip_y + pose["r_foot"][1])
    _draw_capsule(ctx, (cx + 12, hip_y), rk, leg_thick + 1, leg_thick - 3, team_pal["coat"], team_pal["coat_dark"], 4.5)
    _draw_capsule(ctx, rk, rf, leg_thick - 3, leg_thick - 5, team_pal["coat"], team_pal["coat_dark"], 4.5)
    _fill_stroke_poly(ctx, [(rk[0] - 9, rk[1] - 10), (rk[0] + 14, rk[1] - 8), (rk[0] + 12, rk[1] + 10), (rk[0] - 9, rk[1] + 8)], team_pal["main"], INK, 3.5)
    _fill_stroke_poly(ctx, [(rf[0] - 12, rf[1] - 6), (rf[0] + 26, rf[1] - 4), (rf[0] + 30, rf[1] + 10), (rf[0] - 14, rf[1] + 10)], INK, INK, 3.0)

    # 6. Torso + distinctive silhouette armor / pauldrons / collars
    torso_pts = [
        (sh_x - torso_w, sh_y - 4),
        (sh_x + torso_w, sh_y - 4),
        (cx + torso_w * 0.78, hip_y + 10),
        (cx - torso_w * 0.78, hip_y + 10),
    ]
    base_torso_col = PAPER if role_tag == "medic" else team_pal["coat"]
    _fill_stroke_poly(ctx, torso_pts, base_torso_col, INK, 5.5)
    plate_pts = [
        (sh_x - torso_w * 0.78, sh_y + 4),
        (sh_x + torso_w * 0.82, sh_y + 4),
        (cx + torso_w * 0.65, hip_y - 12),
        (cx - torso_w * 0.62, hip_y - 12),
    ]
    _fill_stroke_poly(ctx, plate_pts, team_pal["main"], INK, 4.5)
    # Mignola deep shadow half
    shadow_pts = [
        (sh_x - torso_w * 0.78, sh_y + 4),
        (sh_x - 4, sh_y + 4),
        (cx - 6, hip_y - 12),
        (cx - torso_w * 0.62, hip_y - 12),
    ]
    _fill_stroke_poly(ctx, shadow_pts, team_pal["dark"], None, 0.0)
    # Rim highlight along front chest edge
    ctx.set_source_rgba(*team_pal["rim"])
    ctx.set_line_width(4.5)
    ctx.move_to(sh_x + torso_w * 0.76, sh_y + 8)
    ctx.line_to(cx + torso_w * 0.60, hip_y - 14)
    ctx.stroke()

    # Role-specific chest/shoulder silhouettes!
    if role_tag in ("heavy_shield", "enforcer", "breacher"):
        # Huge angular armored shoulder pauldrons
        _fill_stroke_poly(ctx, [(sh_x - torso_w - 14, sh_y - 14), (sh_x - torso_w + 18, sh_y - 18), (sh_x - torso_w + 14, sh_y + 20), (sh_x - torso_w - 18, sh_y + 16)], STEEL, INK, 5.0)
        _fill_stroke_poly(ctx, [(sh_x + torso_w - 16, sh_y - 18), (sh_x + torso_w + 16, sh_y - 14), (sh_x + torso_w + 18, sh_y + 18), (sh_x + torso_w - 14, sh_y + 20)], team_pal["main"], INK, 5.0)
    elif role_tag == "commander":
        # Gold shoulder epaulets + sash
        _fill_stroke_poly(ctx, [(sh_x - torso_w - 6, sh_y - 10), (sh_x - torso_w + 22, sh_y - 10), (sh_x - torso_w + 20, sh_y + 4), (sh_x - torso_w - 8, sh_y + 4)], div_col, INK, 3.5)
        _fill_stroke_poly(ctx, [(sh_x + torso_w - 22, sh_y - 10), (sh_x + torso_w + 8, sh_y - 10), (sh_x + torso_w + 10, sh_y + 4), (sh_x + torso_w - 20, sh_y + 4)], div_col, INK, 3.5)
    elif role_tag == "airdrop_op":
        # High-vis X harness stripes across chest
        ctx.set_source_rgba(*div_col)
        ctx.set_line_width(8.0)
        ctx.move_to(sh_x - 24, sh_y + 8)
        ctx.line_to(cx + 20, hip_y - 10)
        ctx.move_to(sh_x + 24, sh_y + 8)
        ctx.line_to(cx - 20, hip_y - 10)
        ctx.stroke()
    else:
        _fill_stroke_poly(ctx, [(sh_x + 4, sh_y + 18), (sh_x + 26, sh_y + 18), (sh_x + 24, sh_y + 30), (sh_x + 4, sh_y + 30)], div_col, INK, 2.5)

    # 7. Head & Bespoke Cold War Helmet / Visor / Hat
    ctx.save()
    ctx.translate(hd_x, hd_y)
    ctx.rotate(pose["head_tilt"])
    _draw_bespoke_head(ctx, role_tag, prof["head_r"], team_pal, div_col, sway)
    ctx.restore()

    # 8. Grounded 81mm Mortar Cannon Assembly for AST-01 (in front of kneeling gunner!)
    if role_tag == "mortar":
        mx, my = cx + 76.0, 424.0
        # Heavy steel baseplate + bipod legs
        _fill_stroke_poly(ctx, [(mx - 38, my - 8), (mx + 22, my - 8), (mx + 28, my + 8), (mx - 44, my + 8)], STEEL, INK, 5.0)
        ctx.set_source_rgba(*INK)
        ctx.set_line_width(8.0)
        ctx.move_to(mx + 26, my - 86)
        ctx.line_to(mx + 62, my + 4)
        ctx.move_to(mx + 26, my - 86)
        ctx.line_to(mx - 6, my + 4)
        ctx.stroke()
        # Huge angled 81mm mortar cannon tube!
        ctx.save()
        ctx.translate(mx - 12, my - 8)
        ctx.rotate(-0.94 + (0.12 if state_idx == 2 and frame_idx == 1 else 0.0))
        _fill_stroke_poly(ctx, [(-16, -22), (134, -18), (138, 18), (-16, 22)], team_pal["coat"], INK, 5.5)
        _fill_stroke_poly(ctx, [(112, -24), (140, -24), (140, 24), (112, 24)], div_col, INK, 4.5)
        if state_idx == 2 and frame_idx == 1:
            _fill_stroke_poly(ctx, [(142, 0), (194, -44), (178, -8), (218, 0), (178, 8), (194, 44)], FLASH, (0.95, 0.35, 0.15, 1.0), 5.0)
        ctx.restore()

    # 9. Right (front) arm + BESPOKE WEAPON / GEAR + ACTION SMEAR VFX
    re = (sh_x + pose["r_elbow"][0], sh_y + pose["r_elbow"][1])
    rh = (sh_x + pose["r_hand"][0], sh_y + pose["r_hand"][1])
    _draw_capsule(ctx, (sh_x + torso_w * 0.65, sh_y + 8), re, 15, 13, team_pal["coat"], team_pal["coat_dark"], 4.5)
    _draw_capsule(ctx, re, rh, 12, 11, team_pal["main"], team_pal["dark"], 4.5)

    ctx.save()
    ctx.translate(rh[0] - pose["weapon_kick"] * 0.4, rh[1])
    ctx.rotate(pose["weapon_ang"])
    st = pose["action_stage"]

    if role_tag == "sniper":
        # Massive 14.5mm Anti-Materiel Rifle + grounded bipod!
        _fill_stroke_poly(ctx, [(-64, -9), (128, -6), (128, 6), (-64, 11)], INK, INK, 3.0)
        _fill_stroke_poly(ctx, [(-26, -12), (42, -12), (42, 9), (-26, 9)], team_pal["coat"], INK, 4.5)
        _fill_stroke_poly(ctx, [(-12, -28), (44, -28), (44, -14), (-12, -14)], PAPER, INK, 4.0)
        _fill_stroke_poly(ctx, [(120, -14), (146, -12), (146, 12), (120, 14)], div_col, INK, 4.0)
        # Bipod legs
        ctx.set_source_rgba(*INK)
        ctx.set_line_width(6.0)
        ctx.move_to(64, 6)
        ctx.line_to(84, 58)
        ctx.move_to(64, 6)
        ctx.line_to(48, 56)
        ctx.stroke()
        if st == 1:
            _fill_stroke_poly(ctx, [(144, 0), (192, -30), (176, -5), (218, 0), (176, 5), (192, 30)], FLASH, div_col, 4.5)

    elif role_tag == "ew_sniper":
        # Copper-Helix Electromagnetic Disruptor Rail-Rifle!
        _fill_stroke_poly(ctx, [(-46, -8), (118, -6), (118, 6), (-46, 10)], INK, INK, 3.0)
        _fill_stroke_poly(ctx, [(-20, -12), (34, -12), (34, 10), (-20, 10)], team_pal["coat"], INK, 4.0)
        for cx_c in (42, 66, 90):
            _fill_stroke_poly(ctx, [(cx_c, -22), (cx_c + 12, -22), (cx_c + 12, 22), (cx_c, 22)], BRASS, INK, 3.5)
            ctx.arc(cx_c + 6, 0, 14, 0, math.tau)
            ctx.set_source_rgba(div_col[0], div_col[1], div_col[2], 0.55)
            ctx.set_line_width(3.0)
            ctx.stroke()
        if st == 1:
            _fill_stroke_poly(ctx, [(118, 0), (168, -28), (154, -4), (196, 0), (154, 4), (168, 28)], FLASH, div_col, 4.5)

    elif role_tag == "mortar":
        # Artillery shell held ready to drop into tube!
        _fill_stroke_poly(ctx, [(-12, -16), (22, -16), (38, 0), (22, 16), (-12, 16)], div_col, INK, 4.5)
        _fill_stroke_poly(ctx, [(-24, -14), (-10, -8), (-10, 8), (-24, 14)], PAPER, INK, 3.5)

    elif role_tag == "blade":
        # Long curved carbon vibro-katana + dramatic Shinkawa slash smear!
        _fill_stroke_poly(ctx, [(-18, -6), (98, -28), (124, -14), (82, 4), (-18, 6)], PAPER, INK, 4.5)
        ctx.set_source_rgba(*div_col)
        ctx.set_line_width(5.0)
        ctx.move_to(0, -4)
        ctx.line_to(108, -20)
        ctx.stroke()
        if st == 1:
            _draw_smear_arc(ctx, -30, 12, 148, 84, math.radians(-82), math.radians(56), div_col, FLASH)
        elif st == 2:
            _draw_smear_arc(ctx, -20, 12, 128, 96, math.radians(-42), math.radians(68), team_pal["glow"], FLASH)

    elif role_tag == "siphon":
        # Oversized circular Magnetic Siphon Cannon on forearm
        _fill_stroke_poly(ctx, [(-22, -22), (34, -26), (48, 0), (34, 26), (-22, 22)], team_pal["main"], INK, 5.0)
        ctx.arc(36, 0, 22 + (10 if st == 1 else 0), 0, math.tau)
        ctx.set_source_rgba(*div_col)
        ctx.fill_preserve()
        ctx.set_source_rgba(*INK)
        ctx.set_line_width(4.5)
        ctx.stroke()
        if st in (1, 2):
            r_wave = 86 if st == 1 else 118
            ctx.arc(16, 0, r_wave, 0, math.tau)
            ctx.set_source_rgba(div_col[0], div_col[1], div_col[2], 0.68 if st == 1 else 0.35)
            ctx.set_line_width(12.0 if st == 1 else 6.0)
            ctx.stroke()

    elif role_tag == "heavy_shield":
        # GIGANTIC Hexagonal Fortress Tower Shield with reactive yellow/white chevron armor!
        _fill_stroke_poly(ctx, [(-14, -108), (38, -94), (50, 0), (38, 94), (-14, 108), (-24, 0)], team_pal["main"], INK, 6.5)
        _fill_stroke_poly(ctx, [(-4, -84), (28, -74), (36, 0), (28, 74), (-4, 84)], team_pal["dark"], INK, 4.0)
        _fill_stroke_poly(ctx, [(0, -56), (26, -50), (26, -24), (0, -24)], team_pal["glow"], INK, 3.5)
        ctx.set_source_rgba(*FLASH)
        ctx.set_line_width(6.0)
        ctx.move_to(6, -12)
        ctx.line_to(30, 14)
        ctx.line_to(6, 40)
        ctx.stroke()
        if st == 1:
            _draw_smear_arc(ctx, 22, 0, 118, 74, math.radians(-68), math.radians(68), team_pal["glow"], FLASH)

    elif role_tag == "ballistic_shield":
        # Compact curved SWAT ballistic riot shield + submachine barrel over top!
        _fill_stroke_poly(ctx, [(-8, -70), (26, -58), (30, 58), (-8, 70)], team_pal["coat"], INK, 6.0)
        _fill_stroke_poly(ctx, [(0, -48), (20, -42), (20, -18), (0, -18)], FLASH, INK, 3.5)
        _fill_stroke_poly(ctx, [(-16, -68), (52, -68), (52, -56), (-16, -56)], INK, INK, 3.0)
        if st == 1:
            _fill_stroke_poly(ctx, [(54, -62), (96, -80), (88, -62), (112, -62), (88, -56), (96, -42)], FLASH, div_col, 3.5)

    elif role_tag == "enforcer":
        # Huge twin-pronged crackling High-Voltage Shock Maul!
        _fill_stroke_poly(ctx, [(-16, -8), (76, -10), (76, 10), (-16, 10)], INK, INK, 4.0)
        _fill_stroke_poly(ctx, [(42, -26), (96, -22), (96, -8), (42, -8)], div_col, INK, 4.0)
        _fill_stroke_poly(ctx, [(42, 8), (96, 8), (96, 22), (42, 26)], div_col, INK, 4.0)
        ctx.set_source_rgba(*FLASH)
        ctx.set_line_width(5.0)
        ctx.move_to(92, -16)
        ctx.line_to(108, 0)
        ctx.line_to(92, 16)
        ctx.stroke()
        if st == 1:
            _draw_smear_arc(ctx, -18, 8, 122, 74, math.radians(-74), math.radians(58), team_pal["glow"], FLASH)

    elif role_tag == "breacher":
        # Massive twin-barrel drum-mag Trench Shotgun / Pneumatic Breacher Ram!
        _fill_stroke_poly(ctx, [(-28, -14), (86, -12), (86, 12), (-28, 14)], STEEL, INK, 5.0)
        ctx.arc(16, 20, 20, 0, math.tau)
        ctx.set_source_rgba(*div_col)
        ctx.fill_preserve()
        ctx.set_source_rgba(*INK)
        ctx.set_line_width(4.5)
        ctx.stroke()
        if st == 1:
            _fill_stroke_poly(ctx, [(88, 0), (144, -44), (128, -8), (168, 0), (128, 8), (144, 44)], FLASH, div_col, 4.5)

    elif role_tag == "sapper":
        # Long sweeping Mine-Detector Pole with glowing circular detector coil near ground!
        ctx.set_source_rgba(*INK)
        ctx.set_line_width(8.0)
        ctx.move_to(-18, -4)
        ctx.line_to(110, 12)
        ctx.stroke()
        ctx.save()
        ctx.translate(114, 14)
        ctx.scale(1.0, 0.48)
        ctx.arc(0, 0, 32, 0, math.tau)
        ctx.set_source_rgba(div_col[0], div_col[1], div_col[2], 0.45)
        ctx.fill_preserve()
        ctx.set_source_rgba(*div_col)
        ctx.set_line_width(8.0)
        ctx.stroke()
        ctx.restore()

    elif role_tag == "rappel_op":
        # Twin-prong Pneumatic Grapple Launcher!
        _fill_stroke_poly(ctx, [(-16, -14), (48, -18), (62, 0), (48, 18), (-16, 14)], team_pal["coat"], INK, 4.5)
        _fill_stroke_poly(ctx, [(46, -24), (82, 0), (46, 24)], div_col, INK, 4.5)
        if st in (1, 2):
            ctx.set_source_rgba(*FLASH)
            ctx.set_line_width(6.0)
            ctx.move_to(68, 0)
            ctx.line_to(156, -54)
            ctx.move_to(68, 0)
            ctx.line_to(156, 44)
            ctx.stroke()

    elif role_tag == "df_op":
        # HUGE 4-Element Yagi-Uda Directional Radar Rake!
        ctx.set_source_rgba(*INK)
        ctx.set_line_width(8.5)
        ctx.move_to(-26, 0)
        ctx.line_to(108, 0)
        ctx.stroke()
        for bx, bh in ((6, 56), (34, 44), (62, 34), (90, 24)):
            ctx.set_source_rgba(*div_col)
            ctx.set_line_width(7.0)
            ctx.move_to(bx, -bh)
            ctx.line_to(bx, bh)
            ctx.stroke()
        if st in (1, 2):
            for rr in (46, 82, 118):
                ctx.arc(108, 0, rr, math.radians(-42), math.radians(42))
                ctx.set_source_rgba(div_col[0], div_col[1], div_col[2], 0.85 if st == 1 else 0.42)
                ctx.set_line_width(6.5)
                ctx.stroke()

    elif role_tag == "purge_op":
        # Heavy wide-nozzle Sterilizer / Chemical Fogger Lance!
        _fill_stroke_poly(ctx, [(-22, -10), (74, -10), (102, -28), (102, 28), (74, 10), (-22, 10)], STEEL, INK, 5.0)
        _fill_stroke_poly(ctx, [(86, -22), (102, -26), (102, 26), (86, 22)], div_col, INK, 3.5)
        if st in (1, 2):
            _fill_stroke_poly(ctx, [(102, 0), (168, -58), (182, 0), (168, 58)], (div_col[0], div_col[1], div_col[2], 0.55), FLASH, 4.0)

    elif role_tag == "medic":
        # Bright White Cryo-Trauma Emitter Staff with glowing red-cross core!
        _fill_stroke_poly(ctx, [(-20, -9), (66, -11), (74, 0), (66, 11), (-20, 9)], PAPER, INK, 4.5)
        ctx.arc(72, 0, 16, 0, math.tau)
        ctx.set_source_rgba(*team_pal["glow"])
        ctx.fill_preserve()
        ctx.set_source_rgba(*INK)
        ctx.set_line_width(4.0)
        ctx.stroke()
        if st in (1, 2):
            ctx.arc(72, 0, 74 if st == 1 else 104, 0, math.tau)
            ctx.set_source_rgba(team_pal["glow"][0], team_pal["glow"][1], team_pal["glow"][2], 0.65 if st == 1 else 0.35)
            ctx.set_line_width(8.0)
            ctx.stroke()

    elif role_tag == "airdrop_op":
        # Right raised glowing illuminated signal marshaling baton!
        _fill_stroke_poly(ctx, [(-8, -10), (78, -14), (78, 14), (-8, 10)], div_col, INK, 4.5)
        _fill_stroke_poly(ctx, [(16, -6), (68, -8), (68, 8), (16, 6)], FLASH, None, 0)
        if st in (1, 2):
            _draw_smear_arc(ctx, 0, 0, 98, 58, math.radians(-80), math.radians(34), div_col, FLASH)

    elif role_tag == "engineer":
        # Giant Industrial Hydraulic Wrench + Claymore Mine case!
        _fill_stroke_poly(ctx, [(-22, -8), (74, -8), (74, 8), (-22, 8)], STEEL, INK, 4.5)
        _fill_stroke_poly(ctx, [(62, -26), (98, -26), (98, -10), (78, -10), (78, 10), (98, 10), (98, 26), (62, 26)], BRASS, INK, 4.5)
        if st == 1:
            _draw_smear_arc(ctx, 10, 0, 110, 68, math.radians(-70), math.radians(52), BRASS, FLASH)

    elif role_tag == "drone_op":
        # Dual-antenna drone flight-deck console
        _fill_stroke_poly(ctx, [(-14, -18), (38, -16), (38, 20), (-14, 18)], team_pal["coat"], INK, 4.5)
        _fill_stroke_poly(ctx, [(-6, -10), (30, -8), (30, 12), (-6, 10)], team_pal["glow"], INK, 2.5)

    elif role_tag == "sar_op":
        # Ruggedized green-glow oscilloscope radar tablet!
        _fill_stroke_poly(ctx, [(-10, -24), (44, -20), (44, 24), (-10, 20)], team_pal["coat"], INK, 4.5)
        _fill_stroke_poly(ctx, [(-2, -16), (36, -12), (36, 16), (-2, 12)], div_col, INK, 2.5)
        ctx.set_source_rgba(*FLASH)
        ctx.set_line_width(3.0)
        ctx.move_to(2, 2)
        ctx.line_to(12, -8)
        ctx.line_to(20, 8)
        ctx.line_to(32, -4)
        ctx.stroke()

    elif role_tag == "jammer_troop":
        # Handheld Signal-Scrambler Cone Emitter!
        _fill_stroke_poly(ctx, [(-12, -14), (36, -18), (58, -30), (58, 30), (36, 18), (-12, 14)], team_pal["main"], INK, 4.5)
        ctx.arc(58, 0, 12, 0, math.tau)
        ctx.set_source_rgba(*FLASH)
        ctx.fill()

    elif role_tag == "commander":
        # Brass-trimmed Command Pistol / Laser Pointer Baton!
        _fill_stroke_poly(ctx, [(-10, -8), (68, -7), (68, 7), (-10, 9)], INK, INK, 3.5)
        _fill_stroke_poly(ctx, [(28, -9), (66, -7), (66, 7), (28, 9)], div_col, INK, 3.0)
        if st == 1:
            _fill_stroke_poly(ctx, [(68, 0), (118, -24), (108, -4), (144, 0), (108, 4), (118, 24)], FLASH, div_col, 4.0)

    else:  # tracker: Silenced EM Tracker-Dart Pistol with bright laser beam!
        _fill_stroke_poly(ctx, [(-14, -7), (76, -6), (76, 6), (-14, 8)], INK, INK, 3.5)
        _fill_stroke_poly(ctx, [(42, -8), (78, -6), (78, 6), (42, 8)], div_col, INK, 3.0)
        ctx.set_source_rgba(div_col[0], div_col[1], div_col[2], 0.85)
        ctx.set_line_width(3.5)
        ctx.move_to(78, 0)
        ctx.line_to(156, 0)
        ctx.stroke()

    ctx.restore()

    # Large Iconic Hovering Twin-Rotor Drone Companion for SUP-02!
    if role_tag == "drone_op":
        dy_bob = math.sin((frame_idx / 4.0) * math.tau) * 14.0
        dx_adv = 42.0 if state_idx == 2 and frame_idx in (1, 2) else 0.0
        dx_c = cx + 82.0 + dx_adv
        dy_c = hd_y - 44.0 + dy_bob
        ctx.set_source_rgba(*FLASH)
        ctx.set_line_width(6.5)
        ctx.move_to(dx_c - 56, dy_c - 18)
        ctx.line_to(dx_c - 8, dy_c - 18)
        ctx.move_to(dx_c + 8, dy_c - 18)
        ctx.line_to(dx_c + 56, dy_c - 18)
        ctx.stroke()
        _fill_stroke_poly(ctx, [(dx_c - 32, dy_c - 10), (dx_c + 32, dy_c - 10), (dx_c + 24, dy_c + 16), (dx_c - 24, dy_c + 16)], PAPER, INK, 5.0)
        ctx.arc(dx_c, dy_c + 3, 10, 0, math.tau)
        ctx.set_source_rgba(*div_col)
        ctx.fill_preserve()
        ctx.set_source_rgba(*INK)
        ctx.set_line_width(3.0)
        ctx.stroke()

    # Hurt impact flash sparks on Row 3
    if pose["hurt_flash"] > 0.35:
        ctx.set_source_rgba(*FLASH)
        ctx.set_line_width(6.5)
        for ang in (-0.6, 0.2, 1.1, 2.5):
            r1, r2 = 34, 78 * pose["hurt_flash"]
            ctx.move_to(sh_x + math.cos(ang) * r1, sh_y + math.sin(ang) * r1)
            ctx.line_to(sh_x + math.cos(ang) * r2, sh_y + math.sin(ang) * r2)
        ctx.stroke()


def _draw_vehicle_unit(ctx, role_tag: str, team_pal: dict, div_col, state_idx: int, frame_idx: int):
    """Articulated Cold War armored vehicles: DEF-02 EW Truck, DEF-04 Ram APC, DEF-05 Chrono APC."""
    t = frame_idx / 4.0
    bob = math.sin(t * math.tau) * (4.0 if state_idx == 0 else 8.0 if state_idx == 1 else 3.0)
    shift_x = 0.0
    if state_idx == 2:
        shift_x = [-22.0, 32.0, 14.0, 2.0][frame_idx]
    elif state_idx == 3:
        shift_x = [-26.0, -14.0, -6.0, 0.0][frame_idx]
    cx = 256.0 + shift_x
    cy = 328.0 + bob

    _draw_ground_shadow(ctx, cx, 424.0, 146.0, 32.0, team_pal, div_col, 0.4)

    hull = [
        (cx - 124, cy + 28),
        (cx - 110, cy - 38),
        (cx + 54, cy - 42),
        (cx + 126, cy - 4),
        (cx + 116, cy + 38),
        (cx - 118, cy + 38),
    ]
    _fill_stroke_poly(ctx, hull, team_pal["main"], INK, 6.5)
    lower = [(cx - 120, cy + 6), (cx + 120, cy + 6), (cx + 116, cy + 38), (cx - 118, cy + 38)]
    _fill_stroke_poly(ctx, lower, team_pal["dark"], INK, 4.5)
    ctx.set_source_rgba(*team_pal["rim"])
    ctx.set_line_width(5.5)
    ctx.move_to(cx - 104, cy - 34)
    ctx.line_to(cx + 52, cy - 38)
    ctx.line_to(cx + 118, cy - 4)
    ctx.stroke()
    _fill_stroke_poly(ctx, [(cx + 42, cy - 26), (cx + 84, cy - 12), (cx + 78, cy - 2), (cx + 38, cy - 12)], team_pal["glow"], INK, 3.5)

    if role_tag == "ew_truck":
        rot = t * math.tau + (0.6 if state_idx == 2 else 0.0)
        dish_w = max(16.0, abs(math.cos(rot)) * 60.0)
        _fill_stroke_poly(ctx, [(cx - 28, cy - 40), (cx + 12, cy - 40), (cx + 8, cy - 82), (cx - 22, cy - 82)], team_pal["coat"], INK, 5.0)
        ctx.save()
        ctx.translate(cx - 8, cy - 104)
        ctx.scale(dish_w / 60.0, 1.0)
        ctx.arc(0, 0, 56, 0, math.tau)
        ctx.set_source_rgba(*PAPER)
        ctx.fill_preserve()
        ctx.set_source_rgba(*INK)
        ctx.set_line_width(6.0)
        ctx.stroke()
        ctx.restore()
        if state_idx == 2 and frame_idx in (1, 2):
            for rr in (78, 118):
                ctx.arc(cx - 8, cy - 104, rr, 0, math.tau)
                ctx.set_source_rgba(div_col[0], div_col[1], div_col[2], 0.68)
                ctx.set_line_width(7.0)
                ctx.stroke()

    elif role_tag == "ram_apc":
        plow_ext = 26.0 if (state_idx == 2 and frame_idx == 1) else 0.0
        plow = [
            (cx + 102 + plow_ext, cy - 34),
            (cx + 168 + plow_ext, cy + 44),
            (cx + 112 + plow_ext, cy + 54),
            (cx + 96 + plow_ext, cy + 16),
        ]
        _fill_stroke_poly(ctx, plow, PAPER, INK, 6.0)
        _fill_stroke_poly(ctx, [(cx + 108 + plow_ext, cy - 10), (cx + 146 + plow_ext, cy + 28), (cx + 116 + plow_ext, cy + 34)], div_col, INK, 3.5)
        if state_idx == 2 and frame_idx in (1, 2):
            _draw_smear_arc(ctx, cx + 120, cy + 12, 122, 72, math.radians(-68), math.radians(68), div_col, FLASH)

    elif role_tag == "chrono_apc":
        gx, gy = cx - 12, cy - 102
        _fill_stroke_poly(ctx, [(cx - 32, cy - 40), (cx + 8, cy - 40), (cx + 2, cy - 72), (cx - 26, cy - 72)], team_pal["coat"], INK, 5.0)
        ang = t * math.tau + (1.2 if state_idx == 2 else 0.0)
        for sc_y, a_off, col in ((0.42, ang, div_col), (0.85, -ang * 0.7, team_pal["glow"]), (0.62, ang * 1.3 + 1.0, BRASS)):
            ctx.save()
            ctx.translate(gx, gy)
            ctx.rotate(a_off)
            ctx.scale(1.0, sc_y)
            ctx.arc(0, 0, 58, 0, math.tau)
            ctx.set_source_rgba(*INK)
            ctx.set_line_width(12.0)
            ctx.stroke_preserve()
            ctx.set_source_rgba(*col)
            ctx.set_line_width(6.0)
            ctx.stroke()
            ctx.restore()
        ctx.arc(gx, gy, 18, 0, math.tau)
        ctx.set_source_rgba(*FLASH)
        ctx.fill_preserve()
        ctx.set_source_rgba(*INK)
        ctx.set_line_width(4.5)
        ctx.stroke()

    wheel_rot = t * math.tau if state_idx == 1 else 0.0
    for wx in (cx - 78, cx - 2, cx + 74):
        wy = cy + 44
        ctx.arc(wx, wy, 28, 0, math.tau)
        ctx.set_source_rgba(*INK)
        ctx.fill()
        ctx.arc(wx, wy, 15, 0, math.tau)
        ctx.set_source_rgba(*team_pal["coat"])
        ctx.fill_preserve()
        ctx.set_source_rgba(*PAPER)
        ctx.set_line_width(3.0)
        ctx.stroke()
        ctx.set_source_rgba(*div_col)
        ctx.set_line_width(4.5)
        ctx.move_to(wx + math.cos(wheel_rot) * 12, wy + math.sin(wheel_rot) * 12)
        ctx.line_to(wx - math.cos(wheel_rot) * 12, wy - math.sin(wheel_rot) * 12)
        ctx.stroke()


def _draw_turret_unit(ctx, team_pal: dict, div_col, state_idx: int, frame_idx: int):
    t = frame_idx / 4.0
    cx = 256.0 + ([-14, 10, 4, 0][frame_idx] if state_idx == 3 else 0)
    cy = 342.0 + (math.sin(t * math.tau) * 6.0 if state_idx == 1 else 0.0)
    _draw_ground_shadow(ctx, cx, 424.0, 118.0, 28.0, team_pal, div_col, 0.5)

    leg_lift = math.sin(t * math.tau) * (16.0 if state_idx == 1 else 0.0)
    _draw_capsule(ctx, (cx - 28, cy + 12), (cx - 92, cy + 72 - max(0, leg_lift)), 18, 14, team_pal["coat_dark"], INK, 5.0)
    _draw_capsule(ctx, (cx + 28, cy + 12), (cx + 92, cy + 72 + min(0, leg_lift)), 18, 14, team_pal["coat"], team_pal["coat_dark"], 5.0)
    _draw_capsule(ctx, (cx, cy + 18), (cx, cy + 78), 20, 16, team_pal["dark"], INK, 5.0)

    recoil = -16.0 if (state_idx == 2 and frame_idx == 1) else 0.0
    aim_ang = -0.35 + (math.sin(t * math.tau) * 0.14 if state_idx == 0 else (-0.25 if state_idx == 2 and frame_idx == 1 else 0.0))
    _fill_stroke_poly(ctx, [(cx - 58, cy + 18), (cx - 48, cy - 42), (cx + 48, cy - 42), (cx + 60, cy + 18)], team_pal["main"], INK, 6.0)
    ctx.arc(cx, cy - 42, 36, math.pi, math.tau)
    ctx.close_path()
    ctx.set_source_rgba(*PAPER)
    ctx.fill_preserve()
    ctx.set_source_rgba(*INK)
    ctx.set_line_width(5.5)
    ctx.stroke()
    ctx.arc(cx + 22, cy - 14, 14, 0, math.tau)
    ctx.set_source_rgba(*team_pal["glow"])
    ctx.fill_preserve()
    ctx.set_source_rgba(*INK)
    ctx.set_line_width(4.0)
    ctx.stroke()

    ctx.save()
    ctx.translate(cx + 24 + recoil, cy - 26)
    ctx.rotate(aim_ang)
    for by in (-14, 4):
        _fill_stroke_poly(ctx, [(0, by), (102, by - 2), (102, by + 12), (0, by + 12)], team_pal["coat"], INK, 4.5)
    if state_idx == 2 and frame_idx in (1, 2):
        _fill_stroke_poly(ctx, [(104, -2), (154, -36), (138, -4), (174, -2), (138, 4), (154, 32)], FLASH, div_col, 4.5)
    ctx.restore()


def _draw_aerostat_unit(ctx, team_pal: dict, div_col, state_idx: int, frame_idx: int):
    t = frame_idx / 4.0
    bob = math.sin(t * math.tau) * 14.0
    tilt = 0.14 if state_idx == 1 else (-0.18 if state_idx == 3 else math.sin(t * math.tau) * 0.05)
    cx = 256.0
    cy = 200.0 + bob

    _draw_ground_shadow(ctx, cx, 424.0, 96.0, 24.0, team_pal, div_col, 0.5)
    ctx.set_source_rgba(*INK)
    ctx.set_line_width(4.5)
    ctx.move_to(cx, cy + 72)
    ctx.curve_to(cx - 20, cy + 130, cx + 16, 370, cx, 416)
    ctx.stroke()
    _fill_stroke_poly(ctx, [(cx - 22, 404), (cx + 22, 404), (cx + 28, 424), (cx - 28, 424)], team_pal["coat"], INK, 4.5)

    ctx.save()
    ctx.translate(cx, cy)
    ctx.rotate(tilt)
    _fill_stroke_poly(ctx, [(-132, -8), (-168, -56), (-92, -32)], div_col, INK, 5.0)
    _fill_stroke_poly(ctx, [(-132, 8), (-168, 56), (-92, 32)], team_pal["dark"], INK, 5.0)
    ctx.save()
    ctx.scale(1.42, 0.72)
    ctx.arc(0, 0, 96, 0, math.tau)
    ctx.restore()
    ctx.set_source_rgba(*PAPER)
    ctx.fill_preserve()
    ctx.set_source_rgba(*INK)
    ctx.set_line_width(6.5)
    ctx.stroke()
    _fill_stroke_poly(ctx, [(-124, -10), (124, -10), (118, 12), (-118, 12)], team_pal["main"], INK, 4.0)
    _fill_stroke_poly(ctx, [(-28, 56), (34, 56), (26, 84), (-22, 84)], team_pal["coat"], INK, 5.0)
    ctx.arc(24, 72, 12, 0, math.tau)
    ctx.set_source_rgba(*team_pal["glow"])
    ctx.fill_preserve()
    ctx.set_source_rgba(*INK)
    ctx.set_line_width(3.5)
    ctx.stroke()
    if state_idx == 2 and frame_idx in (1, 2):
        _fill_stroke_poly(ctx, [(16, 84), (-88, 212), (116, 212)], (div_col[0], div_col[1], div_col[2], 0.45), div_col, 4.5)
    ctx.restore()


def render_unit_frame(slug: str, div_name: str, body_kind: str, role_tag: str, team: str, state_idx: int, frame_idx: int) -> Image.Image:
    surf, ctx = _new_ctx(512, 512)
    team_pal = TEAM_PALETTES[team]
    div_col = DIV_COLORS[div_name]
    if body_kind == "human":
        _draw_human_operator(ctx, role_tag, team_pal, div_col, state_idx, frame_idx)
    elif body_kind == "vehicle":
        _draw_vehicle_unit(ctx, role_tag, team_pal, div_col, state_idx, frame_idx)
    elif body_kind == "turret":
        _draw_turret_unit(ctx, team_pal, div_col, state_idx, frame_idx)
    else:
        _draw_aerostat_unit(ctx, team_pal, div_col, state_idx, frame_idx)
    img = _surface_to_pil(surf)
    return img.resize((256, 256), resample=Image.LANCZOS)


def render_portrait(slug: str, div_name: str, body_kind: str, role_tag: str, code: str) -> Image.Image:
    """Shinkawa ink-wash + Mignola chiaroscuro close-up tactical dossier bust (256x256)."""
    surf, ctx = _new_ctx(512, 512)
    div_col = DIV_COLORS[div_name]
    team_pal = TEAM_PALETTES["p1"]

    pat = cairo.RadialGradient(256, 210, 28, 256, 240, 340)
    pat.add_color_stop_rgba(0.0, div_col[0] * 0.46, div_col[1] * 0.46, div_col[2] * 0.46, 1.0)
    pat.add_color_stop_rgba(0.65, 0.08, 0.115, 0.165, 1.0)
    pat.add_color_stop_rgba(1.0, 0.032, 0.048, 0.072, 1.0)
    ctx.set_source(pat)
    ctx.rectangle(0, 0, 512, 512)
    ctx.fill()

    _fill_stroke_poly(ctx, [(0, 360), (512, 120), (512, 260), (0, 500)], (div_col[0], div_col[1], div_col[2], 0.24), None, 0)
    ctx.arc(256, 236, 182, 0, math.tau)
    ctx.set_source_rgba(div_col[0], div_col[1], div_col[2], 0.34)
    ctx.set_line_width(4.0)
    ctx.stroke()
    ctx.set_source_rgba(0.03, 0.04, 0.06, 0.55)
    for k in range(-2, 5):
        ctx.set_line_width(10.0 if k % 2 == 0 else 4.0)
        ctx.move_to(k * 96 - 60, 512)
        ctx.line_to(k * 96 + 210, 0)
        ctx.stroke()

    ctx.save()
    if body_kind == "human":
        prof = ROLE_PROFILES.get(role_tag, ROLE_PROFILES["medic"])
        y_adj = -54 if prof["stance"] in ("kneel", "predator", "crouch") else (18 if prof["stance"] == "airborne" else -26)
        ctx.translate(-132, y_adj)
        ctx.scale(1.48, 1.48)
        _draw_human_operator(ctx, role_tag, team_pal, div_col, 0, 1)
    elif body_kind == "vehicle":
        ctx.translate(-34, -84)
        ctx.scale(1.16, 1.16)
        _draw_vehicle_unit(ctx, role_tag, team_pal, div_col, 2, 1)
    elif body_kind == "turret":
        ctx.translate(-52, -108)
        ctx.scale(1.24, 1.24)
        _draw_turret_unit(ctx, team_pal, div_col, 2, 1)
    else:
        ctx.translate(-32, 34)
        ctx.scale(1.14, 1.14)
        _draw_aerostat_unit(ctx, team_pal, div_col, 2, 1)
    ctx.restore()

    _fill_stroke_poly(ctx, [(0, 0), (196, 0), (164, 54), (0, 54)], div_col, INK, 6.0)
    ctx.select_font_face("Sans", cairo.FONT_SLANT_NORMAL, cairo.FONT_WEIGHT_BOLD)
    ctx.set_font_size(28)
    ctx.set_source_rgba(*INK)
    ctx.move_to(18, 37)
    ctx.show_text(code)

    ctx.rectangle(7, 7, 498, 498)
    ctx.set_source_rgba(*INK)
    ctx.set_line_width(14.0)
    ctx.stroke()

    return _surface_to_pil(surf).resize((256, 256), resample=Image.LANCZOS)


def build_terrain_and_props():
    os.makedirs(TERRAIN_DIR, exist_ok=True)
    for name, base_c, grid_c in [
        ("tile_dark.png", (0.094, 0.130, 0.180, 1.0), (0.165, 0.222, 0.298, 1.0)),
        ("tile_light.png", (0.122, 0.166, 0.226, 1.0), (0.212, 0.280, 0.368, 1.0)),
    ]:
        surf, ctx = _new_ctx(256, 256)
        ctx.rectangle(0, 0, 256, 256)
        ctx.set_source_rgba(*base_c)
        ctx.fill()
        ctx.set_source_rgba(grid_c[0], grid_c[1], grid_c[2], 0.48)
        ctx.set_line_width(2.2)
        ctx.arc(24, 24, 114, 0, math.pi * 0.5)
        ctx.stroke()
        ctx.arc(232, 232, 92, math.pi, math.pi * 1.5)
        ctx.stroke()
        ctx.set_source_rgba(*grid_c)
        ctx.set_line_width(3.0)
        for cx, cy in ((14, 14), (242, 14), (14, 242), (242, 242)):
            ctx.move_to(cx - 6, cy)
            ctx.line_to(cx + 6, cy)
            ctx.move_to(cx, cy - 6)
            ctx.line_to(cx, cy + 6)
        ctx.stroke()
        ctx.rectangle(2, 2, 252, 252)
        ctx.set_source_rgba(0.04, 0.06, 0.09, 0.88)
        ctx.set_line_width(4.0)
        ctx.stroke()
        _surface_to_pil(surf).resize((128, 128), resample=Image.LANCZOS).save(os.path.join(TERRAIN_DIR, name))

    # Concrete Bunker Wall Monolith
    surf, ctx = _new_ctx(512, 512)
    _fill_stroke_poly(ctx, [(64, 412), (448, 412), (464, 456), (48, 456)], (0.04, 0.05, 0.08, 0.72), None, 0)
    _fill_stroke_poly(ctx, [(68, 118), (444, 118), (456, 424), (56, 424)], (0.21, 0.25, 0.31, 1.0), INK, 10.0)
    _fill_stroke_poly(ctx, [(88, 76), (424, 76), (444, 118), (68, 118)], (0.33, 0.39, 0.47, 1.0), INK, 9.0)
    for sx in range(92, 410, 56):
        _fill_stroke_poly(ctx, [(sx, 368), (sx + 28, 368), (sx + 10, 408), (sx - 18, 408)], (0.94, 0.72, 0.08, 1.0), INK, 3.0)
    _fill_stroke_poly(ctx, [(68, 118), (190, 118), (190, 356), (62, 356)], (0.11, 0.14, 0.19, 0.65), None, 0)
    _surface_to_pil(surf).resize((256, 256), resample=Image.LANCZOS).save(os.path.join(TERRAIN_DIR, "wall_monolith.png"))

    # Signal Relay Tower
    surf, ctx = _new_ctx(512, 512)
    _draw_ground_shadow(ctx, 256, 420, 124, 34, TEAM_PALETTES["p1"], DIV_COLORS["SUPPORT"], 0.6)
    _fill_stroke_poly(ctx, [(168, 412), (228, 138), (284, 138), (344, 412)], (0.22, 0.28, 0.36, 1.0), INK, 8.0)
    ctx.set_source_rgba(*INK)
    ctx.set_line_width(7.0)
    for y0, y1, w0, w1 in ((378, 290, 74, 52), (290, 200, 52, 34), (200, 142, 34, 24)):
        ctx.move_to(256 - w0, y0)
        ctx.line_to(256 + w1, y1)
        ctx.move_to(256 + w0, y0)
        ctx.line_to(256 - w1, y1)
    ctx.stroke()
    ctx.arc(256, 108, 44, 0, math.tau)
    ctx.set_source_rgba(*TEAM_PALETTES["p1"]["glow"])
    ctx.fill_preserve()
    ctx.set_source_rgba(*INK)
    ctx.set_line_width(8.0)
    ctx.stroke()
    ctx.arc(256, 108, 18, 0, math.tau)
    ctx.set_source_rgba(*FLASH)
    ctx.fill()
    _surface_to_pil(surf).resize((256, 256), resample=Image.LANCZOS).save(os.path.join(TERRAIN_DIR, "relay_tower.png"))

    # Props: Claymore Mine, Decoy, Wreckage
    surf, ctx = _new_ctx(256, 256)
    _fill_stroke_poly(ctx, [(48, 108), (208, 92), (218, 178), (38, 192)], (0.24, 0.30, 0.24, 1.0), INK, 8.0)
    ctx.arc(128, 138, 18, 0, math.tau)
    ctx.set_source_rgba(0.95, 0.22, 0.25, 1.0)
    ctx.fill_preserve()
    ctx.set_source_rgba(*INK)
    ctx.set_line_width(4.0)
    ctx.stroke()
    _surface_to_pil(surf).resize((128, 128), resample=Image.LANCZOS).save(os.path.join(TERRAIN_DIR, "prop_mine.png"))

    surf, ctx = _new_ctx(256, 256)
    _fill_stroke_poly(ctx, [(86, 68), (170, 68), (184, 208), (72, 208)], (0.94, 0.64, 0.24, 1.0), INK, 8.0)
    ctx.arc(128, 120, 22, 0, math.tau)
    ctx.set_source_rgba(*FLASH)
    ctx.fill_preserve()
    ctx.set_source_rgba(*INK)
    ctx.set_line_width(4.0)
    ctx.stroke()
    _surface_to_pil(surf).resize((128, 128), resample=Image.LANCZOS).save(os.path.join(TERRAIN_DIR, "prop_decoy.png"))

    surf, ctx = _new_ctx(256, 256)
    _fill_stroke_poly(ctx, [(44, 152), (124, 96), (216, 138), (188, 206), (62, 198)], (0.20, 0.22, 0.26, 1.0), INK, 8.0)
    ctx.set_source_rgba(0.95, 0.42, 0.16, 0.85)
    ctx.set_line_width(7.0)
    ctx.move_to(88, 136)
    ctx.line_to(164, 174)
    ctx.move_to(166, 128)
    ctx.line_to(94, 182)
    ctx.stroke()
    _surface_to_pil(surf).resize((128, 128), resample=Image.LANCZOS).save(os.path.join(TERRAIN_DIR, "prop_wreckage.png"))


def build_all():
    os.makedirs(UNIT_DIR, exist_ok=True)
    os.makedirs(PORTRAIT_DIR, exist_ok=True)
    os.makedirs(TERRAIN_DIR, exist_ok=True)
    total = 0
    for slug, div_name, body_kind, role_tag, code in UNITS_META:
        for team in ("p1", "p2"):
            sheet = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
            idle_f0 = None
            for row in range(4):
                for col in range(4):
                    frame = render_unit_frame(slug, div_name, body_kind, role_tag, team, row, col)
                    sheet.paste(frame, (col * 256, row * 256))
                    if row == 0 and col == 0:
                        idle_f0 = frame
            sheet.save(os.path.join(UNIT_DIR, f"sheet_{slug}_{team}.png"))
            idle_f0.save(os.path.join(UNIT_DIR, f"unit_{slug}_{team}.png"))
            total += 2
        port = render_portrait(slug, div_name, body_kind, role_tag, code)
        port.save(os.path.join(PORTRAIT_DIR, f"portrait_{slug}.png"))
        total += 1
    build_terrain_and_props()
    print(f"[build_2d_sprites] Hand-crafted {total} bespoke animated unit sheets, frames & portraits + terrain in PyCairo.")


if __name__ == "__main__":
    build_all()
