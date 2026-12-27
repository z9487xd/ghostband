"""Procedural GLB 2.0 model generator for GHOSTBAND V2 Cold War assets.

Pure Python implementation using numpy, struct, json, and math.
Exports rich multi-part matte PBR binary glTF 2.0 files (.glb) into
assets/models/ with faction-paintable sub-mesh materials:
  - body_matte
  - accent_faction
  - metal_dark
  - optic_accent
Every unit figurine stands cleanly at y=0.0 on a stepped octagonal plinth
(r=0.38, height=0.09) with a front-facing directional chevron (+Z).
Sandtable map tray top surface sits at exact y=0.12 (ViewContracts.BOARD_SURFACE_Y).
"""

import json
import math
import os
import struct
import numpy as np

OUT_DIR = os.path.join(
    os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
    "assets",
    "models",
)

BOARD_SURFACE_Y = 0.12

# ---------------------------------------------------------------------------
# Color & Material Palette (matte Cold War PBR, zero emission)
# ---------------------------------------------------------------------------
MATERIALS = {
    # Canonical faction-paintable unit sub-mesh materials
    "body_matte": {
        "name": "body_matte",
        "baseColorFactor": [0.345, 0.388, 0.294, 1.0],
        "metallicFactor": 0.08,
        "roughnessFactor": 0.82,
    },
    "accent_faction": {
        "name": "accent_faction",
        "baseColorFactor": [0.635, 0.549, 0.329, 1.0],
        "metallicFactor": 0.42,
        "roughnessFactor": 0.60,
    },
    "metal_dark": {
        "name": "metal_dark",
        "baseColorFactor": [0.212, 0.227, 0.220, 1.0],
        "metallicFactor": 0.46,
        "roughnessFactor": 0.68,
    },
    "optic_accent": {
        "name": "optic_accent",
        "baseColorFactor": [0.345, 0.585, 0.630, 1.0],
        "metallicFactor": 0.15,
        "roughnessFactor": 0.72,
    },
    # Secondary environment & detail materials
    "board_felt": {
        "name": "BoardFelt",
        "baseColorFactor": [0.149, 0.192, 0.165, 1.0],
        "metallicFactor": 0.02,
        "roughnessFactor": 0.90,
    },
    "board_slate": {
        "name": "BoardSlate",
        "baseColorFactor": [0.094, 0.125, 0.110, 1.0],
        "metallicFactor": 0.08,
        "roughnessFactor": 0.84,
    },
    "grid_line": {
        "name": "GridLine",
        "baseColorFactor": [0.243, 0.298, 0.259, 1.0],
        "metallicFactor": 0.05,
        "roughnessFactor": 0.86,
    },
    "oak_frame": {
        "name": "OakFrame",
        "baseColorFactor": [0.278, 0.212, 0.149, 1.0],
        "metallicFactor": 0.0,
        "roughnessFactor": 0.82,
    },
    "steel_mid": {
        "name": "SteelMid",
        "baseColorFactor": [0.340, 0.365, 0.355, 1.0],
        "metallicFactor": 0.42,
        "roughnessFactor": 0.64,
    },
    "concrete": {
        "name": "Concrete",
        "baseColorFactor": [0.361, 0.380, 0.345, 1.0],
        "metallicFactor": 0.0,
        "roughnessFactor": 0.92,
    },
    "concrete_dark": {
        "name": "ConcreteDark",
        "baseColorFactor": [0.245, 0.260, 0.238, 1.0],
        "metallicFactor": 0.02,
        "roughnessFactor": 0.90,
    },
    "brass_accent": {
        "name": "BrassAccent",
        "baseColorFactor": [0.635, 0.549, 0.329, 1.0],
        "metallicFactor": 0.58,
        "roughnessFactor": 0.56,
    },
    "stencil_ink": {
        "name": "StencilInk",
        "baseColorFactor": [0.835, 0.820, 0.773, 1.0],
        "metallicFactor": 0.0,
        "roughnessFactor": 0.85,
    },
    "crimson_matte": {
        "name": "CrimsonMatte",
        "baseColorFactor": [0.580, 0.220, 0.180, 1.0],
        "metallicFactor": 0.05,
        "roughnessFactor": 0.78,
    },
    "amber_matte": {
        "name": "AmberMatte",
        "baseColorFactor": [0.740, 0.510, 0.175, 1.0],
        "metallicFactor": 0.05,
        "roughnessFactor": 0.76,
    },
    "rubber_dark": {
        "name": "RubberDark",
        "baseColorFactor": [0.115, 0.120, 0.118, 1.0],
        "metallicFactor": 0.0,
        "roughnessFactor": 0.92,
    },
    "charred": {
        "name": "Charred",
        "baseColorFactor": [0.140, 0.132, 0.125, 1.0],
        "metallicFactor": 0.10,
        "roughnessFactor": 0.92,
    },
}


# ---------------------------------------------------------------------------
# Transform Helpers
# ---------------------------------------------------------------------------
def rot_x(deg):
    r = math.radians(deg)
    c, s = math.cos(r), math.sin(r)
    return np.array([[1, 0, 0], [0, c, -s], [0, s, c]], dtype=np.float32)


def rot_y(deg):
    r = math.radians(deg)
    c, s = math.cos(r), math.sin(r)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]], dtype=np.float32)


def rot_z(deg):
    r = math.radians(deg)
    c, s = math.cos(r), math.sin(r)
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]], dtype=np.float32)


def normalize_vec(v):
    arr = np.asarray(v, dtype=np.float32)
    n = np.linalg.norm(arr)
    if n < 1e-8:
        return np.array([0.0, 1.0, 0.0], dtype=np.float32)
    return (arr / n).astype(np.float32)


def basis_from_dir(direction):
    d = normalize_vec(direction)
    up = np.array([0.0, 1.0, 0.0], dtype=np.float32)
    if abs(float(np.dot(d, up))) > 0.95:
        up = np.array([1.0, 0.0, 0.0], dtype=np.float32)
    x_axis = normalize_vec(np.cross(up, d))
    z_axis = normalize_vec(np.cross(d, x_axis))
    return np.column_stack((x_axis, d, z_axis)).astype(np.float32)


# ---------------------------------------------------------------------------
# Procedural Mesh Builder (per-material vertex lists)
# ---------------------------------------------------------------------------
class MeshBuilder:
    def __init__(self):
        self.parts = {}

    def _add_raw(self, mat_key, positions, normals, uvs, indices):
        pos = np.asarray(positions, dtype=np.float32)
        nrm = np.asarray(normals, dtype=np.float32)
        uv = np.asarray(uvs, dtype=np.float32)
        idx = np.asarray(indices, dtype=np.uint32)
        self.parts.setdefault(mat_key, []).append((pos, nrm, uv, idx))

    def _transform(self, pos, nrm, center=(0, 0, 0), rot=None):
        p = np.asarray(pos, dtype=np.float32)
        n = np.asarray(nrm, dtype=np.float32)
        if rot is not None:
            p = p @ rot.T
            n = n @ rot.T
        p = p + np.asarray(center, dtype=np.float32)
        norms = np.linalg.norm(n, axis=1, keepdims=True)
        norms = np.where(norms < 1e-8, 1.0, norms)
        return p, n / norms

    def add_box(self, mat_key, size, center=(0, 0, 0), rot=None):
        sx, sy, sz = [s * 0.5 for s in size]
        faces = [
            ((0, 0, 1), [(-sx, -sy, sz), (sx, -sy, sz), (sx, sy, sz), (-sx, sy, sz)]),
            ((0, 0, -1), [(sx, -sy, -sz), (-sx, -sy, -sz), (-sx, sy, -sz), (sx, sy, -sz)]),
            ((1, 0, 0), [(sx, -sy, sz), (sx, -sy, -sz), (sx, sy, -sz), (sx, sy, sz)]),
            ((-1, 0, 0), [(-sx, -sy, -sz), (-sx, -sy, sz), (-sx, sy, sz), (-sx, sy, -sz)]),
            ((0, 1, 0), [(-sx, sy, sz), (sx, sy, sz), (sx, sy, -sz), (-sx, sy, -sz)]),
            ((0, -1, 0), [(-sx, -sy, -sz), (sx, -sy, -sz), (sx, -sy, sz), (-sx, -sy, sz)]),
        ]
        pos, nrm, uv, idx = [], [], [], []
        base = 0
        for normal, corners in faces:
            for c in corners:
                pos.append(c)
                nrm.append(normal)
            uv.extend([(0, 0), (1, 0), (1, 1), (0, 1)])
            idx.extend([base, base + 1, base + 2, base, base + 2, base + 3])
            base += 4
        p, n = self._transform(pos, nrm, center, rot)
        self._add_raw(mat_key, p, n, uv, idx)

    def add_chamfer_box(self, mat_key, size, chamfer=0.025, center=(0, 0, 0), rot=None):
        """Box with beveled silhouette silhouette via 3 stacked cross-sections."""
        sx, sy, sz = size
        c = min(chamfer, sx * 0.25, sy * 0.25, sz * 0.25)
        hx, hy, hz = sx * 0.5, sy * 0.5, sz * 0.5
        # 4 Y rings from bottom to top
        rings = [
            (-hy, hx - c, hz - c),
            (-hy + c, hx, hz),
            (hy - c, hx, hz),
            (hy, hx - c, hz - c),
        ]
        pos, nrm, uv, idx = [], [], [], []

        def emit_quad(p0, p1, p2, p3):
            a = np.asarray(p0, dtype=np.float32)
            b = np.asarray(p1, dtype=np.float32)
            d = np.asarray(p3, dtype=np.float32)
            fn = normalize_vec(np.cross(b - a, d - a))
            base = len(pos)
            pos.extend([p0, p1, p2, p3])
            nrm.extend([tuple(fn)] * 4)
            uv.extend([(0, 0), (1, 0), (1, 1), (0, 1)])
            idx.extend([base, base + 1, base + 2, base, base + 2, base + 3])

        def ring_pts(y, rx, rz):
            cc = min(c, rx * 0.35, rz * 0.35)
            return [
                (-rx + cc, y, rz),
                (rx - cc, y, rz),
                (rx, y, rz - cc),
                (rx, y, -rz + cc),
                (rx - cc, y, -rz),
                (-rx + cc, y, -rz),
                (-rx, y, -rz + cc),
                (-rx, y, rz - cc),
            ]

        pts_rings = [ring_pts(y, rx, rz) for y, rx, rz in rings]
        n_pts = 8
        for r in range(len(pts_rings) - 1):
            r0, r1 = pts_rings[r], pts_rings[r + 1]
            for i in range(n_pts):
                ni = (i + 1) % n_pts
                emit_quad(r0[i], r0[ni], r1[ni], r1[i])

        # Top cap
        top_r = pts_rings[-1]
        tc = len(pos)
        pos.append((0, hy, 0))
        nrm.append((0, 1, 0))
        uv.append((0.5, 0.5))
        for pt in top_r:
            pos.append(pt)
            nrm.append((0, 1, 0))
            uv.append((0.5 + pt[0] / max(sx, 1e-4), 0.5 + pt[2] / max(sz, 1e-4)))
        for i in range(n_pts):
            ni = (i + 1) % n_pts
            idx.extend([tc, tc + 1 + ni, tc + 1 + i])

        # Bottom cap
        bot_r = pts_rings[0]
        bc = len(pos)
        pos.append((0, -hy, 0))
        nrm.append((0, -1, 0))
        uv.append((0.5, 0.5))
        for pt in bot_r:
            pos.append(pt)
            nrm.append((0, -1, 0))
            uv.append((0.5 + pt[0] / max(sx, 1e-4), 0.5 + pt[2] / max(sz, 1e-4)))
        for i in range(n_pts):
            ni = (i + 1) % n_pts
            idx.extend([bc, bc + 1 + i, bc + 1 + ni])

        p, n = self._transform(pos, nrm, center, rot)
        self._add_raw(mat_key, p, n, uv, idx)

    def add_cylinder(self, mat_key, r_bottom, r_top, height, segs=12, center=(0, 0, 0), rot=None):
        hy = height * 0.5
        pos, nrm, uv, idx = [], [], [], []
        slope = (r_bottom - r_top) / max(height, 1e-6)
        side_len = math.sqrt(1.0 + slope * slope)

        for i in range(segs + 1):
            t = i / segs
            ang = t * 2.0 * math.pi
            ca, sa = math.cos(ang), math.sin(ang)
            nx, ny, nz = ca / side_len, slope / side_len, sa / side_len
            pos.append((r_bottom * ca, -hy, r_bottom * sa))
            nrm.append((nx, ny, nz))
            uv.append((t, 0.0))
            pos.append((r_top * ca, hy, r_top * sa))
            nrm.append((nx, ny, nz))
            uv.append((t, 1.0))
        for i in range(segs):
            a = i * 2
            idx.extend([a, a + 1, a + 3, a, a + 3, a + 2])

        if r_top > 1e-5:
            top_c = len(pos)
            pos.append((0.0, hy, 0.0))
            nrm.append((0.0, 1.0, 0.0))
            uv.append((0.5, 0.5))
            rs = len(pos)
            for i in range(segs):
                ang = (i / segs) * 2.0 * math.pi
                ca, sa = math.cos(ang), math.sin(ang)
                pos.append((r_top * ca, hy, r_top * sa))
                nrm.append((0.0, 1.0, 0.0))
                uv.append((0.5 + 0.5 * ca, 0.5 + 0.5 * sa))
            for i in range(segs):
                idx.extend([top_c, rs + (i + 1) % segs, rs + i])

        if r_bottom > 1e-5:
            bot_c = len(pos)
            pos.append((0.0, -hy, 0.0))
            nrm.append((0.0, -1.0, 0.0))
            uv.append((0.5, 0.5))
            rs = len(pos)
            for i in range(segs):
                ang = (i / segs) * 2.0 * math.pi
                ca, sa = math.cos(ang), math.sin(ang)
                pos.append((r_bottom * ca, -hy, r_bottom * sa))
                nrm.append((0.0, -1.0, 0.0))
                uv.append((0.5 + 0.5 * ca, 0.5 + 0.5 * sa))
            for i in range(segs):
                idx.extend([bot_c, rs + i, rs + (i + 1) % segs])

        p, n = self._transform(pos, nrm, center, rot)
        self._add_raw(mat_key, p, n, uv, idx)

    def add_strut(self, mat_key, p0, p1, radius=0.02, segs=8):
        a = np.asarray(p0, dtype=np.float32)
        b = np.asarray(p1, dtype=np.float32)
        diff = b - a
        length = float(np.linalg.norm(diff))
        if length < 1e-5:
            return
        mid = (a + b) * 0.5
        rot = basis_from_dir(diff / length)
        self.add_cylinder(mat_key, radius, radius, length, segs=segs, center=mid, rot=rot)

    def add_sphere(self, mat_key, radius, segs=10, rings=6, center=(0, 0, 0), scale=(1, 1, 1), rot=None, hemi=False):
        pos, nrm, uv, idx = [], [], [], []
        max_phi = math.pi * 0.5 if hemi else math.pi
        for r in range(rings + 1):
            v = r / rings
            phi = v * max_phi
            sp, cp = math.sin(phi), math.cos(phi)
            for s in range(segs + 1):
                u = s / segs
                theta = u * 2.0 * math.pi
                st, ct = math.sin(theta), math.cos(theta)
                nx, ny, nz = sp * ct, cp, sp * st
                pos.append((radius * nx * scale[0], radius * ny * scale[1], radius * nz * scale[2]))
                nn = normalize_vec((nx / max(scale[0], 1e-4), ny / max(scale[1], 1e-4), nz / max(scale[2], 1e-4)))
                nrm.append(tuple(nn))
                uv.append((u, v))
        row = segs + 1
        for r in range(rings):
            for s in range(segs):
                a = r * row + s
                b = a + 1
                c = a + row
                d = c + 1
                idx.extend([a, b, d, a, d, c])
        if hemi:
            bc = len(pos)
            pos.append((0.0, 0.0, 0.0))
            nrm.append((0.0, -1.0, 0.0))
            uv.append((0.5, 0.5))
            rstart = rings * row
            for s in range(segs):
                idx.extend([bc, rstart + s, rstart + s + 1])
        p, n = self._transform(pos, nrm, center, rot)
        self._add_raw(mat_key, p, n, uv, idx)

    def add_curved_plate(self, mat_key, radius, thickness, width_deg, height, segs=10, center=(0, 0, 0), rot=None):
        half_ang = math.radians(width_deg * 0.5)
        hy = height * 0.5
        r_out = radius + thickness * 0.5
        r_in = max(0.02, radius - thickness * 0.5)
        pos, nrm, uv, idx = [], [], [], []

        def emit_quad(p0, p1, p2, p3, normal):
            b = len(pos)
            pos.extend([p0, p1, p2, p3])
            nrm.extend([normal] * 4)
            uv.extend([(0, 0), (1, 0), (1, 1), (0, 1)])
            idx.extend([b, b + 1, b + 2, b, b + 2, b + 3])

        for i in range(segs):
            a0 = -half_ang + (2 * half_ang) * (i / segs)
            a1 = -half_ang + (2 * half_ang) * ((i + 1) / segs)
            s0, c0 = math.sin(a0), math.cos(a0)
            s1, c1 = math.sin(a1), math.cos(a1)
            sm, cm = math.sin((a0 + a1) * 0.5), math.cos((a0 + a1) * 0.5)
            emit_quad((r_out * s0, -hy, r_out * c0), (r_out * s1, -hy, r_out * c1), (r_out * s1, hy, r_out * c1), (r_out * s0, hy, r_out * c0), (sm, 0, cm))
            emit_quad((r_in * s1, -hy, r_in * c1), (r_in * s0, -hy, r_in * c0), (r_in * s0, hy, r_in * c0), (r_in * s1, hy, r_in * c1), (-sm, 0, -cm))
            emit_quad((r_out * s0, hy, r_out * c0), (r_out * s1, hy, r_out * c1), (r_in * s1, hy, r_in * c1), (r_in * s0, hy, r_in * c0), (0, 1, 0))
            emit_quad((r_in * s0, -hy, r_in * c0), (r_in * s1, -hy, r_in * c1), (r_out * s1, -hy, r_out * c1), (r_out * s0, -hy, r_out * c0), (0, -1, 0))
        for ang, sgn in [(-half_ang, -1.0), (half_ang, 1.0)]:
            sa, ca = math.sin(ang), math.cos(ang)
            nx, nz = sgn * ca, -sgn * sa
            if sgn < 0:
                emit_quad((r_in * sa, -hy, r_in * ca), (r_out * sa, -hy, r_out * ca), (r_out * sa, hy, r_out * ca), (r_in * sa, hy, r_in * ca), (nx, 0, nz))
            else:
                emit_quad((r_out * sa, -hy, r_out * ca), (r_in * sa, -hy, r_in * ca), (r_in * sa, hy, r_in * ca), (r_out * sa, hy, r_out * ca), (nx, 0, nz))
        p, n = self._transform(pos, nrm, center, rot)
        self._add_raw(mat_key, p, n, uv, idx)

    def add_dish(self, mat_key, radius=0.14, depth=0.055, segs=12, center=(0, 0, 0), rot=None):
        pos, nrm, uv, idx = [], [], [], []
        rings = 3
        for side in (1, -1):
            offset = -0.008 if side < 0 else 0.0
            for r in range(rings + 1):
                t = r / rings
                rad = t * radius
                z = (t * t) * depth + offset
                slope_z = 2.0 * t * depth / max(radius, 1e-4)
                for s in range(segs):
                    ang = (s / segs) * 2.0 * math.pi
                    ca, sa = math.cos(ang), math.sin(ang)
                    pos.append((rad * ca, rad * sa, z))
                    if side > 0:
                        nn = normalize_vec((-ca * slope_z, -sa * slope_z, 1.0))
                    else:
                        nn = normalize_vec((ca * slope_z, sa * slope_z, -1.0))
                    nrm.append(tuple(nn))
                    uv.append((0.5 + 0.5 * t * ca, 0.5 + 0.5 * t * sa))
            base = 0 if side > 0 else (rings + 1) * segs
            for r in range(rings):
                for s in range(segs):
                    ns = (s + 1) % segs
                    a = base + r * segs + s
                    b = base + r * segs + ns
                    c = base + (r + 1) * segs + s
                    d = base + (r + 1) * segs + ns
                    if side > 0:
                        idx.extend([a, b, d, a, d, c])
                    else:
                        idx.extend([a, d, b, a, c, d])
        p, n = self._transform(pos, nrm, center, rot)
        self._add_raw(mat_key, p, n, uv, idx)

    def add_chevron(self, mat_key, width=0.14, length=0.10, thickness=0.025, center=(0, 0, 0), rot=None):
        """Crisp raised front-facing directional chevron arrow pointing +Z."""
        hw = width * 0.5
        arm = width * 0.24
        self.add_box(mat_key, (arm, thickness, length), center=(-hw * 0.42, 0, -length * 0.08), rot=(rot if rot is not None else np.eye(3)) @ rot_y(-32))
        self.add_box(mat_key, (arm, thickness, length), center=(hw * 0.42, 0, -length * 0.08), rot=(rot if rot is not None else np.eye(3)) @ rot_y(32))
        # Adjust both arms to center offset cleanly if rot provided
        if rot is None:
            pass
        self.parts[mat_key] = self.parts[mat_key][:-2]
        base_rot = rot if rot is not None else np.eye(3, dtype=np.float32)
        c_arr = np.asarray(center, dtype=np.float32)
        for sx, ang in [(-1, -34), (1, 34)]:
            off = base_rot @ np.array([sx * hw * 0.38, 0.0, -length * 0.05], dtype=np.float32)
            self.add_box(mat_key, (arm, thickness, length), center=c_arr + off, rot=base_rot @ rot_y(ang))

    def add_unit_base(self):
        """Stepped octagonal tactical plinth (r=0.38, y in [0.0, 0.09]) + front chevron."""
        # Lower octagonal skirt
        self.add_cylinder("metal_dark", 0.38, 0.36, 0.052, segs=8, center=(0, 0.026, 0), rot=rot_y(22.5))
        # Upper stepped plinth
        self.add_cylinder("body_matte", 0.33, 0.30, 0.038, segs=8, center=(0, 0.071, 0), rot=rot_y(22.5))
        # Subtle recessed tactical bevel collar
        self.add_cylinder("metal_dark", 0.27, 0.27, 0.012, segs=8, center=(0, 0.094, 0), rot=rot_y(22.5))
        # Distinct front-facing directional chevron (+Z)
        self.add_chevron("accent_faction", width=0.16, length=0.10, thickness=0.022, center=(0, 0.088, 0.27))

    def vertex_count(self):
        return sum(pos.shape[0] for chunks in self.parts.values() for pos, _, _, _ in chunks)

    def export_glb(self, filepath):
        os.makedirs(os.path.dirname(filepath), exist_ok=True)
        bin_data = bytearray()
        buffer_views = []
        accessors = []
        materials = []
        mat_index = {}
        primitives = []

        def align4():
            pad = (4 - (len(bin_data) % 4)) % 4
            if pad:
                bin_data.extend(b"\x00" * pad)

        def push_buffer(arr, target=None):
            align4()
            raw = arr.tobytes()
            offset = len(bin_data)
            bin_data.extend(raw)
            bv = {"buffer": 0, "byteOffset": offset, "byteLength": len(raw)}
            if target is not None:
                bv["target"] = target
            buffer_views.append(bv)
            return len(buffer_views) - 1

        for mat_key in sorted(self.parts.keys()):
            chunks = self.parts[mat_key]
            all_pos, all_nrm, all_uv, all_idx = [], [], [], []
            v_off = 0
            for pos, nrm, uv, idx in chunks:
                all_pos.append(pos)
                all_nrm.append(nrm)
                all_uv.append(uv)
                all_idx.append(idx + v_off)
                v_off += pos.shape[0]
            pos_arr = np.concatenate(all_pos, axis=0).astype(np.float32)
            nrm_arr = np.concatenate(all_nrm, axis=0).astype(np.float32)
            uv_arr = np.concatenate(all_uv, axis=0).astype(np.float32)
            idx_arr = np.concatenate(all_idx, axis=0).astype(np.uint32)

            if mat_key not in mat_index:
                m = MATERIALS[mat_key]
                materials.append(
                    {
                        "name": m["name"],
                        "pbrMetallicRoughness": {
                            "baseColorFactor": m["baseColorFactor"],
                            "metallicFactor": m["metallicFactor"],
                            "roughnessFactor": m["roughnessFactor"],
                        },
                        "doubleSided": True,
                    }
                )
                mat_index[mat_key] = len(materials) - 1

            bv_pos = push_buffer(pos_arr, target=34962)
            bv_nrm = push_buffer(nrm_arr, target=34962)
            bv_uv = push_buffer(uv_arr, target=34962)
            bv_idx = push_buffer(idx_arr, target=34963)

            acc_pos = len(accessors)
            accessors.append(
                {
                    "bufferView": bv_pos,
                    "componentType": 5126,
                    "count": int(pos_arr.shape[0]),
                    "type": "VEC3",
                    "min": [float(x) for x in pos_arr.min(axis=0)],
                    "max": [float(x) for x in pos_arr.max(axis=0)],
                }
            )
            acc_nrm = len(accessors)
            accessors.append(
                {
                    "bufferView": bv_nrm,
                    "componentType": 5126,
                    "count": int(nrm_arr.shape[0]),
                    "type": "VEC3",
                }
            )
            acc_uv = len(accessors)
            accessors.append(
                {
                    "bufferView": bv_uv,
                    "componentType": 5126,
                    "count": int(uv_arr.shape[0]),
                    "type": "VEC2",
                }
            )
            acc_idx = len(accessors)
            accessors.append(
                {
                    "bufferView": bv_idx,
                    "componentType": 5125,
                    "count": int(idx_arr.shape[0]),
                    "type": "SCALAR",
                }
            )
            primitives.append(
                {
                    "attributes": {
                        "POSITION": acc_pos,
                        "NORMAL": acc_nrm,
                        "TEXCOORD_0": acc_uv,
                    },
                    "indices": acc_idx,
                    "material": mat_index[mat_key],
                }
            )

        gltf = {
            "asset": {"version": "2.0", "generator": "GHOSTBAND V2 build_models.py"},
            "scene": 0,
            "scenes": [{"nodes": [0]}],
            "nodes": [{"mesh": 0, "name": os.path.splitext(os.path.basename(filepath))[0]}],
            "meshes": [{"primitives": primitives}],
            "materials": materials,
            "bufferViews": buffer_views,
            "accessors": accessors,
            "buffers": [{"byteLength": len(bin_data)}],
        }

        json_bytes = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
        json_pad = (4 - (len(json_bytes) % 4)) % 4
        json_bytes += b" " * json_pad
        bin_pad = (4 - (len(bin_data) % 4)) % 4
        bin_data.extend(b"\x00" * bin_pad)

        total_length = 12 + 8 + len(json_bytes) + 8 + len(bin_data)
        with open(filepath, "wb") as f:
            f.write(struct.pack("<III", 0x46546C67, 2, total_length))
            f.write(struct.pack("<II", len(json_bytes), 0x4E4F534A))
            f.write(json_bytes)
            f.write(struct.pack("<II", len(bin_data), 0x004E4942))
            f.write(bin_data)
        return os.path.getsize(filepath), self.vertex_count()


# ---------------------------------------------------------------------------
# Environment & Prop Builders (sandtable top deck at exact y = 0.12)
# ---------------------------------------------------------------------------
def build_sandtable_base():
    mb = MeshBuilder()
    # Recessed 8x8 map tray with top flush at exact y = BOARD_SURFACE_Y (0.12)
    mb.add_box("board_felt", (8.04, 0.24, 8.04), center=(0, BOARD_SURFACE_Y - 0.12, 0))
    # Heavy slate sub-plate underneath
    mb.add_chamfer_box("board_slate", (9.40, 0.34, 9.40), chamfer=0.06, center=(0, BOARD_SURFACE_Y - 0.41, 0))
    # Subtle matte relief grid lines just barely proud of y=0.12
    for i in range(9):
        coord = -4.0 + i
        mb.add_box("grid_line", (8.0, 0.004, 0.018), center=(0, BOARD_SURFACE_Y + 0.002, coord))
        mb.add_box("grid_line", (0.018, 0.004, 8.0), center=(coord, BOARD_SURFACE_Y + 0.002, 0))
    # Chamfered oak perimeter frame rails rising around tray
    mb.add_chamfer_box("oak_frame", (9.52, 0.48, 0.72), chamfer=0.04, center=(0, BOARD_SURFACE_Y - 0.04, -4.40))
    mb.add_chamfer_box("oak_frame", (9.52, 0.48, 0.86), chamfer=0.04, center=(0, BOARD_SURFACE_Y - 0.04, 4.46))
    mb.add_chamfer_box("oak_frame", (0.72, 0.48, 8.08), chamfer=0.04, center=(-4.40, BOARD_SURFACE_Y - 0.04, 0))
    mb.add_chamfer_box("oak_frame", (0.72, 0.48, 8.08), chamfer=0.04, center=(4.40, BOARD_SURFACE_Y - 0.04, 0))
    # Inner gunmetal coordinate bezel lip
    mb.add_box("metal_dark", (8.28, 0.06, 0.14), center=(0, BOARD_SURFACE_Y + 0.03, -4.07))
    mb.add_box("metal_dark", (8.28, 0.06, 0.14), center=(0, BOARD_SURFACE_Y + 0.03, 4.07))
    mb.add_box("metal_dark", (0.14, 0.06, 8.08), center=(-4.07, BOARD_SURFACE_Y + 0.03, 0))
    mb.add_box("metal_dark", (0.14, 0.06, 8.08), center=(4.07, BOARD_SURFACE_Y + 0.03, 0))
    # Corner brass brackets, bolts, and heavy table legs
    for sx in (-1, 1):
        for sz in (-1, 1):
            cx, cz = sx * 4.42, sz * 4.42
            mb.add_chamfer_box("metal_dark", (0.76, 0.52, 0.76), chamfer=0.03, center=(cx, BOARD_SURFACE_Y - 0.04, cz))
            mb.add_box("brass_accent", (0.52, 0.04, 0.52), center=(cx, BOARD_SURFACE_Y + 0.22, cz))
            mb.add_cylinder("brass_accent", 0.055, 0.055, 0.05, segs=8, center=(cx, BOARD_SURFACE_Y + 0.25, cz))
            mb.add_chamfer_box("metal_dark", (0.44, 2.2, 0.44), chamfer=0.04, center=(sx * 4.02, -1.48, sz * 4.02))
    # Analog Cold War control bezel along south rim (+Z)
    mb.add_chamfer_box("metal_dark", (3.6, 0.14, 0.42), chamfer=0.02, center=(0, BOARD_SURFACE_Y + 0.22, 4.54))
    for i in range(5):
        kx = -1.2 + i * 0.6
        mb.add_cylinder("steel_mid", 0.06, 0.05, 0.07, segs=10, center=(kx, BOARD_SURFACE_Y + 0.30, 4.54))
        mb.add_box("amber_matte" if i in (1, 3) else "optic_accent", (0.08, 0.03, 0.05), center=(kx, BOARD_SURFACE_Y + 0.295, 4.38))
    # Coordinate tick markers along north/south/east/west bezels
    for i in range(8):
        pos = -3.5 + i
        mb.add_box("stencil_ink", (0.20, 0.008, 0.06), center=(pos, BOARD_SURFACE_Y + 0.205, -4.24))
        mb.add_box("stencil_ink", (0.20, 0.008, 0.06), center=(pos, BOARD_SURFACE_Y + 0.205, 4.24))
        mb.add_box("stencil_ink", (0.06, 0.008, 0.20), center=(-4.24, BOARD_SURFACE_Y + 0.205, pos))
        mb.add_box("stencil_ink", (0.06, 0.008, 0.20), center=(4.24, BOARD_SURFACE_Y + 0.205, pos))
    return mb


def build_wall_pillar():
    mb = MeshBuilder()
    # Rubble base skirt
    mb.add_chamfer_box("concrete_dark", (0.94, 0.12, 0.94), chamfer=0.04, center=(0, 0.06, 0))
    # Brutalist concrete column
    mb.add_chamfer_box("concrete", (0.78, 0.58, 0.78), chamfer=0.04, center=(0, 0.41, 0))
    # Beveled bunker cap
    mb.add_chamfer_box("concrete_dark", (0.70, 0.10, 0.70), chamfer=0.03, center=(0, 0.75, 0))
    # Chamfered steel I-beam corner ribs + rebar stubs
    for sx in (-1, 1):
        for sz in (-1, 1):
            mb.add_chamfer_box("metal_dark", (0.10, 0.64, 0.10), chamfer=0.015, center=(sx * 0.37, 0.42, sz * 0.37))
            mb.add_cylinder("steel_mid", 0.022, 0.022, 0.10, segs=6, center=(sx * 0.23, 0.83, sz * 0.23))
    # Rubble chunks around skirt
    for rx, rz, rs in [(-0.36, 0.28, 0.14), (0.34, -0.32, 0.12), (-0.28, -0.36, 0.10)]:
        mb.add_chamfer_box("concrete", (rs, 0.08, rs * 0.85), chamfer=0.018, center=(rx, 0.04, rz), rot=rot_y(28))
    # Matte tactical hazard band
    mb.add_box("amber_matte", (0.50, 0.045, 0.80), center=(0, 0.61, 0))
    mb.add_box("amber_matte", (0.80, 0.045, 0.50), center=(0, 0.61, 0))
    return mb


def build_relay_beacon():
    mb = MeshBuilder()
    mb.add_cylinder("metal_dark", 0.36, 0.31, 0.055, segs=8, center=(0, 0.0275, 0), rot=rot_y(22.5))
    # Junction box & battery rack
    mb.add_chamfer_box("body_matte", (0.26, 0.16, 0.26), chamfer=0.02, center=(0, 0.135, 0))
    mb.add_box("accent_faction", (0.14, 0.05, 0.28), center=(0, 0.15, 0))
    # Braced tripod tower
    for i in range(3):
        ang = math.radians(i * 120 + 30)
        foot = (math.cos(ang) * 0.30, 0.04, math.sin(ang) * 0.30)
        mid = (math.cos(ang) * 0.16, 0.26, math.sin(ang) * 0.16)
        top = (math.cos(ang) * 0.055, 0.48, math.sin(ang) * 0.055)
        mb.add_strut("metal_dark", foot, top, radius=0.024, segs=8)
        ang2 = math.radians(((i + 1) % 3) * 120 + 30)
        mid2 = (math.cos(ang2) * 0.16, 0.26, math.sin(ang2) * 0.16)
        mb.add_strut("steel_mid", mid, mid2, radius=0.012, segs=6)
    mb.add_cylinder("steel_mid", 0.040, 0.030, 0.68, segs=10, center=(0, 0.46, 0))
    # Parabolic dish + feed horn + status beacon cap
    mb.add_dish("optic_accent", radius=0.23, depth=0.08, segs=16, center=(0, 0.76, 0.06), rot=rot_x(-28))
    mb.add_strut("accent_faction", (0, 0.73, 0.05), (0, 0.83, 0.23), radius=0.015, segs=6)
    mb.add_cylinder("accent_faction", 0.028, 0.022, 0.045, segs=8, center=(0, 0.83, 0.23), rot=rot_x(62))
    mb.add_strut("steel_mid", (-0.10, 0.54, -0.06), (-0.10, 1.00, -0.06), radius=0.010, segs=6)
    mb.add_sphere("amber_matte", 0.032, segs=8, rings=5, center=(-0.10, 1.02, -0.06))
    return mb


def build_prop_mine():
    mb = MeshBuilder()
    mb.add_curved_plate("body_matte", radius=0.21, thickness=0.065, width_deg=80, height=0.20, segs=10, center=(0, 0.17, -0.10))
    mb.add_curved_plate("accent_faction", radius=0.245, thickness=0.016, width_deg=56, height=0.034, segs=8, center=(0, 0.21, -0.10))
    for sx in (-0.12, 0.12):
        mb.add_strut("metal_dark", (sx, 0.09, 0.06), (sx - 0.045, 0.0, 0.13), radius=0.013, segs=6)
        mb.add_strut("metal_dark", (sx, 0.09, 0.06), (sx + 0.045, 0.0, -0.02), radius=0.013, segs=6)
    mb.add_cylinder("brass_accent", 0.020, 0.020, 0.055, segs=8, center=(-0.065, 0.29, 0.09))
    mb.add_cylinder("brass_accent", 0.020, 0.020, 0.055, segs=8, center=(0.065, 0.29, 0.09))
    return mb


def build_prop_decoy():
    mb = MeshBuilder()
    mb.add_cylinder("metal_dark", 0.20, 0.18, 0.045, segs=8, center=(0, 0.0225, 0), rot=rot_y(22.5))
    mb.add_cylinder("body_matte", 0.135, 0.135, 0.24, segs=14, center=(0, 0.16, 0))
    for y in (0.11, 0.18, 0.25):
        mb.add_cylinder("steel_mid", 0.148, 0.148, 0.025, segs=14, center=(0, y, 0))
    mb.add_cylinder("accent_faction", 0.085, 0.065, 0.045, segs=10, center=(0, 0.30, 0))
    mb.add_strut("steel_mid", (0.04, 0.28, 0.0), (0.04, 0.56, 0.0), radius=0.010, segs=6)
    return mb


def build_prop_wreckage():
    mb = MeshBuilder()
    mb.add_chamfer_box("charred", (0.44, 0.15, 0.32), chamfer=0.02, center=(-0.03, 0.08, 0.02), rot=rot_z(11) @ rot_y(24))
    mb.add_chamfer_box("metal_dark", (0.30, 0.05, 0.24), chamfer=0.01, center=(0.15, 0.04, -0.10), rot=rot_y(-32) @ rot_x(8))
    mb.add_box("crimson_matte", (0.14, 0.035, 0.10), center=(-0.10, 0.16, 0.05), rot=rot_z(11) @ rot_y(24))
    mb.add_strut("steel_mid", (-0.12, 0.13, 0.04), (0.06, 0.36, 0.12), radius=0.012, segs=6)
    mb.add_strut("steel_mid", (0.06, 0.36, 0.12), (0.26, 0.31, 0.17), radius=0.010, segs=6)
    return mb


# ---------------------------------------------------------------------------
# 17 Distinct Unit Figurines (stepped octagonal plinth, 200-650+ verts each)
# ---------------------------------------------------------------------------
def build_unit_cmd_01():
    """CMD-01: Armored command cupola + twin bent whips + map table visor + chevron bar."""
    mb = MeshBuilder()
    mb.add_unit_base()
    # Armored lower hull & side skirts
    mb.add_chamfer_box("body_matte", (0.50, 0.20, 0.44), chamfer=0.03, center=(0, 0.19, 0))
    mb.add_chamfer_box("metal_dark", (0.07, 0.16, 0.46), chamfer=0.015, center=(-0.27, 0.17, 0))
    mb.add_chamfer_box("metal_dark", (0.07, 0.16, 0.46), chamfer=0.015, center=(0.27, 0.17, 0))
    # Sloped command cupola
    mb.add_chamfer_box("body_matte", (0.38, 0.16, 0.34), chamfer=0.03, center=(0, 0.37, -0.02))
    mb.add_cylinder("metal_dark", 0.14, 0.12, 0.08, segs=8, center=(0, 0.47, -0.04), rot=rot_y(22.5))
    # Front map table visor & optics
    mb.add_box("optic_accent", (0.26, 0.06, 0.05), center=(0, 0.37, 0.15))
    mb.add_box("metal_dark", (0.30, 0.03, 0.08), center=(0, 0.41, 0.16))
    # Commander chevron bar
    mb.add_chevron("accent_faction", width=0.28, length=0.15, thickness=0.038, center=(0, 0.525, 0.02))
    # Twin bent whip antennas with coil bases
    for sx in (-1, 1):
        mb.add_cylinder("metal_dark", 0.034, 0.026, 0.08, segs=8, center=(sx * 0.15, 0.47, -0.15))
        mb.add_strut("steel_mid", (sx * 0.15, 0.51, -0.15), (sx * 0.17, 0.72, -0.17), radius=0.014, segs=6)
        mb.add_strut("steel_mid", (sx * 0.17, 0.72, -0.17), (sx * 0.22, 0.90, -0.22), radius=0.010, segs=6)
        mb.add_sphere("accent_faction", 0.024, segs=8, rings=4, center=(sx * 0.22, 0.90, -0.22))
    return mb


def build_unit_reg_01():
    """REG-01 Jammer: hunched EW backpack + twin helical coils + side Yagi boom."""
    mb = MeshBuilder()
    mb.add_unit_base()
    mb.add_cylinder("body_matte", 0.16, 0.14, 0.28, segs=10, center=(0, 0.23, 0.04))
    mb.add_sphere("body_matte", 0.105, segs=10, rings=6, center=(0, 0.44, 0.05))
    mb.add_box("optic_accent", (0.14, 0.045, 0.05), center=(0, 0.44, 0.14))
    # Hunched EW backpack
    mb.add_chamfer_box("metal_dark", (0.28, 0.28, 0.16), chamfer=0.025, center=(0, 0.30, -0.14))
    # Twin vertical helical jamming coils
    for sx in (-0.09, 0.09):
        mb.add_strut("steel_mid", (sx, 0.44, -0.16), (sx, 0.78, -0.16), radius=0.014, segs=6)
        for y in (0.50, 0.58, 0.66, 0.74):
            mb.add_cylinder("optic_accent", 0.036, 0.036, 0.020, segs=8, center=(sx, y, -0.16))
    # Side Yagi boom
    mb.add_strut("metal_dark", (0.14, 0.36, -0.06), (0.24, 0.54, 0.18), radius=0.014, segs=6)
    for t in (0.35, 0.65, 0.92):
        bx = 0.14 + 0.10 * t
        by = 0.36 + 0.18 * t
        bz = -0.06 + 0.24 * t
        mb.add_box("accent_faction", (0.12 * (1.15 - 0.3 * t), 0.018, 0.018), center=(bx, by, bz))
    return mb


def build_unit_reg_02():
    """REG-02 Medic: crouched field medic + beveled med-pack + proud embossed cross plate."""
    mb = MeshBuilder()
    mb.add_unit_base()
    mb.add_cylinder("body_matte", 0.16, 0.14, 0.26, segs=10, center=(0, 0.22, 0.04))
    mb.add_sphere("body_matte", 0.105, segs=10, rings=6, center=(0, 0.43, 0.04))
    mb.add_box("optic_accent", (0.13, 0.04, 0.05), center=(0, 0.43, 0.13))
    # Oversized beveled hardcase med-pack
    mb.add_chamfer_box("stencil_ink", (0.30, 0.26, 0.18), chamfer=0.025, center=(0, 0.28, -0.14))
    mb.add_box("metal_dark", (0.32, 0.03, 0.06), center=(0, 0.28, -0.14))
    # Raised embossed tactical cross plate on top disc
    mb.add_cylinder("stencil_ink", 0.14, 0.14, 0.04, segs=12, center=(0, 0.56, -0.02))
    mb.add_box("crimson_matte", (0.19, 0.032, 0.06), center=(0, 0.59, -0.02))
    mb.add_box("crimson_matte", (0.06, 0.032, 0.19), center=(0, 0.59, -0.02))
    # Shoulder radio pouch
    mb.add_box("accent_faction", (0.08, 0.12, 0.08), center=(0.17, 0.30, 0.02))
    return mb


def build_unit_reg_03():
    """REG-03 Ballistic Shield: full-height angled riot shield + visor slit + rivet ribs + pistol arm."""
    mb = MeshBuilder()
    mb.add_unit_base()
    mb.add_cylinder("body_matte", 0.15, 0.135, 0.28, segs=10, center=(-0.03, 0.23, -0.07))
    mb.add_sphere("body_matte", 0.10, segs=10, rings=6, center=(-0.03, 0.44, -0.07))
    # Full-height angled riot shield
    mb.add_chamfer_box("metal_dark", (0.48, 0.56, 0.09), chamfer=0.02, center=(0, 0.36, 0.17), rot=rot_x(-9))
    mb.add_box("body_matte", (0.42, 0.46, 0.035), center=(0, 0.35, 0.22), rot=rot_x(-9))
    # Armored visor slit
    mb.add_box("optic_accent", (0.26, 0.065, 0.04), center=(0, 0.50, 0.21), rot=rot_x(-9))
    # Horizontal rivet ribs
    for y in (0.18, 0.34):
        mb.add_box("accent_faction", (0.40, 0.028, 0.025), center=(0, y, 0.24 - (y - 0.18) * 0.16), rot=rot_x(-9))
    # Braced pistol arm peeking around right side
    mb.add_box("metal_dark", (0.09, 0.08, 0.22), center=(0.24, 0.34, 0.08))
    mb.add_cylinder("steel_mid", 0.022, 0.020, 0.18, segs=8, center=(0.24, 0.34, 0.25), rot=rot_x(90))
    return mb


def build_unit_reg_04():
    """REG-04 Recon Sapper: forward-leaning scout + compact angled radar dish + swept wand."""
    mb = MeshBuilder()
    mb.add_unit_base()
    mb.add_chamfer_box("body_matte", (0.30, 0.18, 0.24), chamfer=0.025, center=(-0.03, 0.18, -0.08))
    mb.add_sphere("body_matte", 0.10, segs=10, rings=6, center=(-0.03, 0.36, -0.07))
    # Tripod + angled radar dish
    for fx, fz in [(-0.15, 0.18), (0.09, 0.18), (-0.03, 0.02)]:
        mb.add_strut("metal_dark", (fx, 0.09, fz), (-0.03, 0.34, 0.12), radius=0.014, segs=6)
    mb.add_cylinder("metal_dark", 0.12, 0.12, 0.10, segs=10, center=(-0.03, 0.40, 0.12))
    mb.add_dish("optic_accent", radius=0.14, depth=0.045, segs=12, center=(-0.03, 0.50, 0.16), rot=rot_x(-22))
    # Swept minesweeper wand
    mb.add_strut("steel_mid", (0.12, 0.24, -0.02), (0.24, 0.13, 0.28), radius=0.014, segs=6)
    mb.add_cylinder("accent_faction", 0.075, 0.075, 0.024, segs=10, center=(0.24, 0.13, 0.29))
    return mb


def build_unit_ast_01():
    """AST-01 Siege Mortar: tilted fluted tube + recoil cylinder + ribbed baseplate + bipod + ammo crate."""
    mb = MeshBuilder()
    mb.add_unit_base()
    # Ribbed circular baseplate
    mb.add_cylinder("metal_dark", 0.25, 0.23, 0.06, segs=12, center=(-0.05, 0.12, -0.05))
    for i in range(4):
        mb.add_box("steel_mid", (0.44, 0.022, 0.03), center=(-0.05, 0.152, -0.05), rot=rot_y(i * 45))
    # Tilted fluted mortar tube + collar + recoil cylinder
    mb.add_cylinder("body_matte", 0.090, 0.075, 0.58, segs=12, center=(-0.04, 0.36, 0.06), rot=rot_x(30))
    mb.add_cylinder("metal_dark", 0.096, 0.096, 0.055, segs=12, center=(-0.04, 0.58, 0.19), rot=rot_x(30))
    mb.add_cylinder("accent_faction", 0.094, 0.094, 0.04, segs=12, center=(-0.04, 0.44, 0.11), rot=rot_x(30))
    mb.add_cylinder("steel_mid", 0.036, 0.036, 0.26, segs=8, center=(-0.04, 0.32, 0.14), rot=rot_x(30))
    # Bipod
    mb.add_strut("metal_dark", (-0.21, 0.09, 0.18), (-0.04, 0.41, 0.09), radius=0.018, segs=6)
    mb.add_strut("metal_dark", (0.13, 0.09, 0.18), (-0.04, 0.41, 0.09), radius=0.018, segs=6)
    # Asymmetric ammo crate
    mb.add_chamfer_box("amber_matte", (0.18, 0.16, 0.24), chamfer=0.02, center=(0.19, 0.17, -0.10))
    mb.add_box("metal_dark", (0.19, 0.025, 0.06), center=(0.19, 0.22, -0.10))
    return mb


def build_unit_ast_02():
    """AST-02 AP Sniper: kneeling/prone marksman + extra-long fluted barrel + muzzle brake + thermal hood."""
    mb = MeshBuilder()
    mb.add_unit_base()
    mb.add_chamfer_box("body_matte", (0.30, 0.18, 0.36), chamfer=0.03, center=(0, 0.18, -0.12))
    mb.add_sphere("body_matte", 0.095, segs=10, rings=5, center=(-0.05, 0.33, -0.18))
    # Receiver block
    mb.add_chamfer_box("metal_dark", (0.14, 0.11, 0.32), chamfer=0.018, center=(0, 0.29, -0.02))
    # Extra-long cantilevered fluted barrel (~0.88 total length = 1.15x base width)
    mb.add_cylinder("metal_dark", 0.038, 0.026, 0.80, segs=10, center=(0, 0.29, 0.38), rot=rot_x(90))
    mb.add_cylinder("steel_mid", 0.044, 0.044, 0.06, segs=8, center=(0, 0.29, 0.26), rot=rot_x(90))
    # Rectangular muzzle brake
    mb.add_chamfer_box("accent_faction", (0.10, 0.062, 0.11), chamfer=0.01, center=(0, 0.29, 0.80))
    # Large thermal optic hood
    mb.add_cylinder("optic_accent", 0.044, 0.040, 0.24, segs=10, center=(0, 0.40, -0.01), rot=rot_x(90))
    mb.add_box("metal_dark", (0.095, 0.03, 0.10), center=(0, 0.44, 0.09))
    # Bipod
    mb.add_strut("steel_mid", (0, 0.28, 0.28), (-0.15, 0.09, 0.30), radius=0.014, segs=6)
    mb.add_strut("steel_mid", (0, 0.28, 0.28), (0.15, 0.09, 0.30), radius=0.014, segs=6)
    return mb


def build_unit_ast_03():
    """AST-03 Breacher: heavy armored torso + hydraulic breaching ram + thick pauldrons + bandolier."""
    mb = MeshBuilder()
    mb.add_unit_base()
    mb.add_chamfer_box("body_matte", (0.36, 0.30, 0.28), chamfer=0.03, center=(0, 0.24, -0.02))
    # Thick shoulder pauldrons
    mb.add_chamfer_box("metal_dark", (0.16, 0.20, 0.24), chamfer=0.025, center=(-0.24, 0.34, -0.02))
    mb.add_chamfer_box("metal_dark", (0.16, 0.20, 0.24), chamfer=0.025, center=(0.24, 0.34, -0.02))
    mb.add_sphere("body_matte", 0.11, segs=10, rings=6, center=(0, 0.46, -0.02))
    mb.add_box("optic_accent", (0.14, 0.045, 0.05), center=(0, 0.46, 0.08))
    # Hydraulic breaching ram
    mb.add_cylinder("steel_mid", 0.072, 0.072, 0.44, segs=10, center=(0.12, 0.25, 0.22), rot=rot_x(90))
    mb.add_chamfer_box("crimson_matte", (0.15, 0.15, 0.06), chamfer=0.012, center=(0.12, 0.25, 0.44))
    # Bandolier flashbang canisters across chest
    for i in range(3):
        mb.add_cylinder("accent_faction", 0.026, 0.026, 0.09, segs=8, center=(-0.10 + i * 0.07, 0.34, 0.13), rot=rot_z(25))
    return mb


def build_unit_def_01():
    """DEF-01 Heavy Riot Shield: twin-layered curved fortress shield + twin capacitor arcs."""
    mb = MeshBuilder()
    mb.add_unit_base()
    mb.add_chamfer_box("body_matte", (0.30, 0.28, 0.24), chamfer=0.025, center=(0, 0.23, -0.09))
    mb.add_sphere("body_matte", 0.10, segs=10, rings=6, center=(0, 0.44, -0.09))
    # Twin-layered curved fortress shield
    mb.add_curved_plate("metal_dark", radius=0.28, thickness=0.08, width_deg=114, height=0.56, segs=12, center=(0, 0.37, -0.02))
    mb.add_curved_plate("body_matte", radius=0.335, thickness=0.032, width_deg=90, height=0.38, segs=10, center=(0, 0.34, -0.02))
    # Protruding twin copper/brass capacitor arcs
    for sx in (-0.24, 0.24):
        mb.add_cylinder("accent_faction", 0.052, 0.052, 0.32, segs=10, center=(sx, 0.36, 0.10))
        mb.add_cylinder("optic_accent", 0.060, 0.060, 0.045, segs=10, center=(sx, 0.46, 0.10))
        mb.add_cylinder("optic_accent", 0.060, 0.060, 0.045, segs=10, center=(sx, 0.28, 0.10))
    return mb


def build_unit_def_02():
    """DEF-02 EW Jammer Vehicle: 6-wheel armored recon van + roof phased-array radome + vents."""
    mb = MeshBuilder()
    mb.add_unit_base()
    # Boxy APC hull + sloped glacis
    mb.add_chamfer_box("body_matte", (0.46, 0.22, 0.58), chamfer=0.03, center=(0, 0.23, 0))
    mb.add_box("metal_dark", (0.42, 0.10, 0.16), center=(0, 0.24, 0.26), rot=rot_x(28))
    mb.add_box("optic_accent", (0.28, 0.055, 0.04), center=(0, 0.30, 0.27))
    # 6 wheels
    for sx in (-0.25, 0.25):
        for sz in (-0.19, 0.0, 0.19):
            mb.add_cylinder("rubber_dark", 0.078, 0.078, 0.065, segs=10, center=(sx, 0.15, sz), rot=rot_z(90))
            mb.add_cylinder("steel_mid", 0.036, 0.036, 0.072, segs=6, center=(sx, 0.15, sz), rot=rot_z(90))
    # Roof phased-array radome + rear louvered vents
    mb.add_cylinder("metal_dark", 0.055, 0.055, 0.11, segs=8, center=(0, 0.40, 0.02))
    mb.add_chamfer_box("optic_accent", (0.46, 0.19, 0.075), chamfer=0.015, center=(0, 0.52, 0.02), rot=rot_y(24))
    mb.add_box("accent_faction", (0.34, 0.04, 0.14), center=(0, 0.36, -0.20))
    return mb


def build_unit_def_03():
    """DEF-03 APS Turret: splayed 3-leg tripod + faceted radar turret + twin APS pods."""
    mb = MeshBuilder()
    mb.add_unit_base()
    for i in range(3):
        ang = math.radians(i * 120)
        foot = (math.cos(ang) * 0.29, 0.09, math.sin(ang) * 0.29)
        top = (math.cos(ang) * 0.09, 0.36, math.sin(ang) * 0.09)
        mb.add_strut("metal_dark", foot, top, radius=0.034, segs=8)
    mb.add_cylinder("body_matte", 0.19, 0.17, 0.15, segs=8, center=(0, 0.40, 0), rot=rot_y(22.5))
    # Faceted radar dome head
    mb.add_sphere("optic_accent", 0.15, segs=8, rings=5, center=(0, 0.47, 0), scale=(1.0, 1.15, 1.0), hemi=True)
    # Twin side APS cylindrical interceptor pods
    for sx in (-0.24, 0.24):
        mb.add_chamfer_box("metal_dark", (0.12, 0.15, 0.24), chamfer=0.015, center=(sx, 0.44, 0.02))
        mb.add_cylinder("accent_faction", 0.038, 0.038, 0.26, segs=8, center=(sx, 0.44, 0.04), rot=rot_x(90))
    mb.add_box("stencil_ink", (0.10, 0.06, 0.08), center=(0, 0.44, 0.18))
    return mb


def build_unit_sup_01():
    """SUP-01 Field Engineer: armored sapper + rear Claymore rack + outstretched detector wand."""
    mb = MeshBuilder()
    mb.add_unit_base()
    mb.add_cylinder("body_matte", 0.16, 0.14, 0.28, segs=10, center=(-0.03, 0.23, -0.02))
    mb.add_sphere("body_matte", 0.105, segs=10, rings=6, center=(-0.03, 0.44, -0.02))
    # Rear Claymore satchel rack
    mb.add_chamfer_box("amber_matte", (0.30, 0.24, 0.15), chamfer=0.02, center=(-0.03, 0.29, -0.17))
    mb.add_cylinder("metal_dark", 0.08, 0.08, 0.055, segs=10, center=(-0.03, 0.43, -0.17))
    mb.add_box("accent_faction", (0.20, 0.04, 0.05), center=(-0.03, 0.30, -0.25))
    # Outstretched detector wand
    mb.add_strut("steel_mid", (0.10, 0.25, 0.04), (0.20, 0.13, 0.35), radius=0.015, segs=6)
    mb.add_cylinder("accent_faction", 0.09, 0.09, 0.026, segs=12, center=(0.20, 0.13, 0.36))
    return mb


def build_unit_sup_02():
    """SUP-02 Drone Op: kneeling operator + rugged tablet + hovering quad-ducted mini-drone."""
    mb = MeshBuilder()
    mb.add_unit_base()
    mb.add_chamfer_box("body_matte", (0.30, 0.20, 0.26), chamfer=0.025, center=(0, 0.19, -0.04))
    mb.add_sphere("body_matte", 0.095, segs=10, rings=5, center=(-0.06, 0.35, -0.06))
    # Rugged control tablet
    mb.add_box("optic_accent", (0.16, 0.03, 0.12), center=(0.06, 0.32, 0.10), rot=rot_x(-30))
    # Sleek matte telemetry strut
    mb.add_strut("steel_mid", (0, 0.28, -0.02), (0, 0.66, 0), radius=0.012, segs=6)
    # Hovering X-frame quad-ducted mini-drone
    mb.add_chamfer_box("metal_dark", (0.16, 0.06, 0.16), chamfer=0.015, center=(0, 0.68, 0))
    mb.add_sphere("optic_accent", 0.045, segs=8, rings=4, center=(0, 0.63, 0.05))
    for sx in (-1, 1):
        for sz in (-1, 1):
            mb.add_strut("metal_dark", (0, 0.68, 0), (sx * 0.24, 0.68, sz * 0.24), radius=0.015, segs=6)
            mb.add_cylinder("accent_faction", 0.09, 0.09, 0.035, segs=10, center=(sx * 0.24, 0.68, sz * 0.24))
            mb.add_cylinder("metal_dark", 0.032, 0.032, 0.052, segs=8, center=(sx * 0.24, 0.68, sz * 0.24))
    return mb


def build_unit_sup_03():
    """SUP-03 Rappel Coord: agile rig + oversized hip winch reel + coiled rope + twin-flare mast."""
    mb = MeshBuilder()
    mb.add_unit_base()
    mb.add_cylinder("body_matte", 0.15, 0.135, 0.28, segs=10, center=(-0.05, 0.23, 0))
    mb.add_sphere("body_matte", 0.105, segs=10, rings=6, center=(-0.05, 0.44, 0))
    # Oversized hip winch reel + coiled rope
    mb.add_cylinder("metal_dark", 0.145, 0.145, 0.11, segs=12, center=(0.16, 0.25, 0), rot=rot_z(90))
    mb.add_cylinder("accent_faction", 0.105, 0.105, 0.13, segs=12, center=(0.16, 0.25, 0), rot=rot_z(90))
    # Tall twin-flare mast
    mb.add_strut("steel_mid", (-0.13, 0.26, -0.14), (-0.13, 0.78, -0.14), radius=0.014, segs=6)
    mb.add_box("metal_dark", (0.14, 0.03, 0.04), center=(-0.13, 0.74, -0.14))
    mb.add_cylinder("crimson_matte", 0.034, 0.034, 0.11, segs=8, center=(-0.19, 0.78, -0.14))
    mb.add_cylinder("amber_matte", 0.034, 0.034, 0.11, segs=8, center=(-0.07, 0.78, -0.14))
    return mb


def build_unit_rcn_01():
    """RCN-01 DF Operator: wide 4-element H-Adcock cross-dipole antenna tower."""
    mb = MeshBuilder()
    mb.add_unit_base()
    mb.add_chamfer_box("body_matte", (0.30, 0.22, 0.30), chamfer=0.03, center=(0, 0.20, 0))
    mb.add_cylinder("metal_dark", 0.045, 0.034, 0.38, segs=8, center=(0, 0.48, 0))
    # Wide signature H-Adcock cross-dipole array
    mb.add_strut("steel_mid", (-0.31, 0.67, 0), (0.31, 0.67, 0), radius=0.016, segs=8)
    mb.add_strut("steel_mid", (0, 0.67, -0.31), (0, 0.67, 0.31), radius=0.016, segs=8)
    for x, z in [(-0.31, 0), (0.31, 0), (0, -0.31), (0, 0.31)]:
        mb.add_strut("optic_accent", (x, 0.50, z), (x, 0.84, z), radius=0.020, segs=8)
        mb.add_sphere("accent_faction", 0.026, segs=8, rings=4, center=(x, 0.84, z))
    return mb


def build_unit_rcn_02():
    """RCN-02 SAR Operator: wide slotted-waveguide synthetic aperture radar T-bar."""
    mb = MeshBuilder()
    mb.add_unit_base()
    for i in range(3):
        ang = math.radians(i * 120)
        foot = (math.cos(ang) * 0.26, 0.09, math.sin(ang) * 0.26)
        top = (0, 0.44, 0)
        mb.add_strut("metal_dark", foot, top, radius=0.022, segs=6)
    mb.add_chamfer_box("body_matte", (0.28, 0.20, 0.26), chamfer=0.025, center=(0, 0.22, 0))
    mb.add_cylinder("metal_dark", 0.055, 0.055, 0.22, segs=8, center=(0, 0.46, 0))
    # Wide horizontal T-bar SAR array
    mb.add_chamfer_box("metal_dark", (0.72, 0.20, 0.11), chamfer=0.02, center=(0, 0.60, 0))
    mb.add_box("optic_accent", (0.64, 0.12, 0.13), center=(0, 0.60, 0))
    mb.add_box("accent_faction", (0.12, 0.22, 0.14), center=(0, 0.60, 0))
    return mb


def build_unit_rcn_03():
    """RCN-03 Signal Tracker: flared microwave horn-emitter + offset parabolic receiver dish."""
    mb = MeshBuilder()
    mb.add_unit_base()
    mb.add_chamfer_box("body_matte", (0.28, 0.22, 0.28), chamfer=0.03, center=(0, 0.20, -0.04))
    mb.add_cylinder("metal_dark", 0.048, 0.048, 0.20, segs=8, center=(0, 0.40, -0.04))
    # Flared microwave horn pointing forward
    mb.add_cylinder("steel_mid", 0.048, 0.16, 0.40, segs=12, center=(0, 0.50, 0.18), rot=rot_x(90))
    mb.add_cylinder("accent_faction", 0.165, 0.165, 0.034, segs=12, center=(0, 0.50, 0.38), rot=rot_x(90))
    # Offset parabolic receiver dish
    mb.add_dish("optic_accent", radius=0.13, depth=0.048, segs=12, center=(-0.18, 0.62, -0.02))
    mb.add_strut("metal_dark", (-0.18, 0.44, -0.04), (-0.18, 0.62, -0.04), radius=0.016, segs=6)
    return mb


MODEL_BUILDERS = {
    "sandtable_base": build_sandtable_base,
    "wall_pillar": build_wall_pillar,
    "relay_beacon": build_relay_beacon,
    "prop_mine": build_prop_mine,
    "prop_decoy": build_prop_decoy,
    "prop_wreckage": build_prop_wreckage,
    "unit_cmd_01": build_unit_cmd_01,
    "unit_reg_01": build_unit_reg_01,
    "unit_reg_02": build_unit_reg_02,
    "unit_reg_03": build_unit_reg_03,
    "unit_reg_04": build_unit_reg_04,
    "unit_ast_01": build_unit_ast_01,
    "unit_ast_02": build_unit_ast_02,
    "unit_ast_03": build_unit_ast_03,
    "unit_def_01": build_unit_def_01,
    "unit_def_02": build_unit_def_02,
    "unit_def_03": build_unit_def_03,
    "unit_sup_01": build_unit_sup_01,
    "unit_sup_02": build_unit_sup_02,
    "unit_sup_03": build_unit_sup_03,
    "unit_rcn_01": build_unit_rcn_01,
    "unit_rcn_02": build_unit_rcn_02,
    "unit_rcn_03": build_unit_rcn_03,
}


def build_all():
    os.makedirs(OUT_DIR, exist_ok=True)
    summary = {}
    for name, fn in MODEL_BUILDERS.items():
        mb = fn()
        out_path = os.path.join(OUT_DIR, f"{name}.glb")
        size, verts = mb.export_glb(out_path)
        summary[name] = {"bytes": size, "verts": verts}
    return summary


if __name__ == "__main__":
    res = build_all()
    print(f"[build_models] Generated {len(res)} V2 GLB files in {OUT_DIR}")
    for k, v in res.items():
        print(f"  {k}.glb: {v['verts']} verts, {v['bytes']:,} bytes")
