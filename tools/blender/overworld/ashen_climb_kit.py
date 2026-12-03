"""Ashen Stair climb pilgrimage & chained-rock chasm kit (headless Blender procedural generator).

Run from repo root:
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --factory-startup \
      --python tools/blender/overworld/ashen_climb_kit.py -- \
      work/vesperhold-claude/ashen-climb outputs/claude-open-world-2026-11-14/kit/ashen

Env:
  ASH_CLIMB_STAGE=glb     build 2048 PBR materials, 7 pieces, export GLBs + manifest + .blend
  ASH_CLIMB_STAGE=render  load .blend (or build if missing) and render the 3 verification PNGs
  (unset / all)           run both stages sequentially

Units: 1 BU = 1 stud (0.28 m). Base centre at origin (0, 0, 0), Blender +Z up (glTF +Y up).
Every sub-mesh is strictly < 18,000 triangles and prefixed with <PieceName>__.
"""
import json
import math
import os
import random
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector, noise

HERE = Path(__file__).resolve()
ROOT = HERE.parents[3]
_cli = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
TARGET_OUT = Path(_cli[0] if _cli else ROOT / "work/vesperhold-claude/ashen-climb").resolve()
TARGET_CAP = Path(_cli[1]).resolve() if len(_cli) > 1 else (
    ROOT / "outputs/claude-open-world-2026-11-14/kit/ashen"
).resolve()
STAGE = os.environ.get("ASH_CLIMB_STAGE", "all").strip().lower()

# Load shared helpers from slice_kit.py without executing its main().
_slice_src = (HERE.parent / "slice_kit.py").read_text(encoding="utf-8")
exec(compile(_slice_src.rsplit("\nmain()", 1)[0], "slice_kit.py", "exec"), globals())

# Rebind globals strictly to our owned output paths.
OUT = TARGET_OUT
CAP = TARGET_CAP
TAU = 2.0 * math.pi
RA_YAW = float(os.environ.get('ASH_RA_YAW', '-9'))   # render-only rock yaws, tuned so stubs point at their targets
RB_YAW = float(os.environ.get('ASH_RB_YAW', '-1'))
C150_LIFT = float(os.environ.get('ASH_C150_LIFT', '20'))
C150_AIM = float(os.environ.get('ASH_C150_AIM', '-25'))
TEX_SIZE = 2048
TRI_CAP = 18000
rng = random.Random(907)
PIECES = {}
MATS = {}
ANCHOR_META = {}
manifest = {
    "kit": "ashen_climb_kit",
    "units": "studs (1 BU = 1 stud, 0.28 m)",
    "pivot": "base centre at origin (0, 0, 0), Blender +Z up",
    "tri_cap_per_sub_mesh": TRI_CAP,
    "texture_size": TEX_SIZE,
    "pieces": {},
    "anchors": {},
    "chain_endpoints": {},
}

# Alpine wind sweeps from WNW toward ESE (Blender +X, -Y) across the chasm and shelters.
ASH_WIND = Vector((0.86, -0.51, 0.0)).normalized()

# ------------------------------------------------------------------------------ the one chain link standard
# Every chain in the kit (stubs on the rocks, the standalone Ash_Chain_Segment, the placed runs and the links that
# hook the anchor rings) is built from this exact forged link. Bar 1.0 stud thick keeps it a dark line at 150 studs.
LINK_r = 0.50                    # bar radius
LINK_R = 1.15                    # half width of the centreline
LINK_S = 1.60                    # half length of the straight part
LINK_H = LINK_S + LINK_R         # 2.75, centreline half length
LINK_INNER = LINK_H - LINK_r     # 2.25, inner surface half length
LINK_P = 4.50                    # taut pitch: perpendicular links touch bar to bar
PIN_R = 0.46                     # clevis pin radius (fits the 0.65 inner end radius)


# ------------------------------------------------------------------------------ fast 2048 PBR textures
def field2k(n, beta, seed, stretch=1.0):
    """Fast real-FFT fractional Brownian field (float32) normalized to zero mean, unit std."""
    r = np.random.default_rng(seed)
    white = r.standard_normal((n, n), dtype=np.float32)
    spec = np.fft.rfft2(white)
    fy = np.fft.fftfreq(n).astype(np.float32) * n
    fx = np.fft.rfftfreq(n).astype(np.float32) * n
    freq = np.sqrt(fx[None, :] ** 2 + (fy[:, None] * np.float32(stretch)) ** 2) + np.float32(1.0)
    spec /= freq ** np.float32(beta)
    out = np.fft.irfft2(spec, s=(n, n)).astype(np.float32)
    out -= out.mean()
    std = float(out.std())
    if std > 1e-6:
        out /= std
    return out


def nmap2k(h, k):
    """OpenGL normal map from float32 height field."""
    dx = np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)
    dy = np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)
    nx = -dx * np.float32(k)
    ny = -dy * np.float32(k)
    nz = np.ones_like(dx, dtype=np.float32)
    inv = np.float32(1.0) / np.sqrt(nx * nx + ny * ny + nz * nz)
    nm = np.empty((h.shape[0], h.shape[1], 3), dtype=np.float32)
    nm[..., 0] = nx * inv * 0.5 + 0.5
    nm[..., 1] = ny * inv * 0.5 + 0.5
    nm[..., 2] = nz * inv * 0.5 + 0.5
    return nm


def save2k(name, arr, non_color=False):
    """Write a 2048 PNG into OUT/maps and pack it into bpy.data.images."""
    nv, nu = arr.shape[:2]
    if arr.ndim == 2:
        arr = np.repeat(arr[..., None], 3, axis=2)
    arr = np.clip(arr, 0.0, 1.0).astype(np.float32)
    rgba = np.empty((nv, nu, 4), dtype=np.float32)
    rgba[..., :3] = arr
    rgba[..., 3] = 1.0
    im = bpy.data.images.new(name, nu, nv, alpha=False, is_data=non_color)
    im.pixels.foreach_set(rgba.ravel())
    out_path = OUT / "maps" / f"{name}.png"
    out_path.parent.mkdir(parents=True, exist_ok=True)
    im.filepath_raw = str(out_path)
    im.file_format = "PNG"
    im.save()
    im.pack()
    return im


def _zero_metal_2k():
    """Shared 2048 zero-metallic map so glTF/Roblox never renders non-metals as metallic."""
    key = "Ash_ZeroMetal"
    if key in bpy.data.images:
        return bpy.data.images[key]
    return save2k(key, np.zeros((TEX_SIZE, TEX_SIZE), dtype=np.float32), non_color=True)


def make_pbr_mat(name, col, rough, h, k=4.5, metal=None, double=False):
    im_c = save2k(f"{name}_Color", col, non_color=False)
    im_r = save2k(f"{name}_Roughness", rough, non_color=True)
    im_n = save2k(f"{name}_Normal", nmap2k(h, k), non_color=True)
    im_m = save2k(f"{name}_Metal", metal, non_color=True) if metal is not None else _zero_metal_2k()
    return material(name, im_c, im_r, im_n, im_m, double=double)


def build_materials():
    """Build 5 coherent 2048x2048 PBR materials for the Ashen Stair climb kit."""
    n = TEX_SIZE
    yy, xx = np.mgrid[0:n, 0:n]

    # 1. Ash_Volcanic_Stone: hand-dressed ash-grey volcanic ashlar with mortar joints, soot rain streaks, pale ash dust.
    f1 = field2k(n, 1.35, 101)
    f2 = field2k(n, 0.85, 102)
    rain = np.clip((field2k(n, 1.15, 103, 12.0) - 0.35) * 0.95, 0.0, 1.0)
    ash_dust = np.clip((field2k(n, 1.65, 104) - 0.55) * 1.4, 0.0, 1.0)
    rows, cols = 8, 4
    rh, cw = n // rows, n // cols
    ri = yy // rh
    xs = (xx + (ri % 2) * (cw // 2)) % n
    ci = xs // cw
    dy = np.minimum(yy % rh, rh - 1 - (yy % rh)).astype(np.float32)
    dx = np.minimum(xs % cw, cw - 1 - (xs % cw)).astype(np.float32)
    d_edge = np.minimum(dy, dx)
    joint = np.clip(1.0 - d_edge / 10.0, 0.0, 1.0)
    chip = np.clip((f2 - 1.15) * 0.8, 0.0, 1.0) * np.clip(1.0 - d_edge / 36.0, 0.0, 1.0)
    rng_b = np.random.default_rng(105)
    tone = rng_b.uniform(0.82, 1.16, (rows, cols)).astype(np.float32)[ri, ci]
    base_stone = np.array([0.33, 0.33, 0.34], dtype=np.float32)
    col = base_stone * tone[..., None] * (0.90 + 0.08 * f1[..., None] + 0.04 * f2[..., None])
    col *= (1.0 - 0.52 * joint[..., None]) * (1.0 - 0.25 * chip[..., None])
    # Soot wash & volcanic ash settling
    col = col * (1.0 - 0.38 * rain[..., None]) + np.array([0.08, 0.08, 0.085], dtype=np.float32) * (0.38 * rain[..., None])
    col = col * (1.0 - 0.28 * ash_dust[..., None]) + np.array([0.52, 0.51, 0.49], dtype=np.float32) * (0.28 * ash_dust[..., None])
    h_st = 0.55 + 0.09 * f1 + 0.04 * f2 + 0.05 * np.clip(d_edge / 26.0, 0.0, 1.0) - 0.34 * joint - 0.14 * chip
    r_st = np.clip(0.84 + 0.07 * f2 + 0.08 * joint - 0.06 * rain, 0.62, 0.98)
    make_pbr_mat("Ash_Volcanic_Stone", col, r_st, h_st, k=6.5)

    # 2. Ash_Basalt_Crag: stratified dark volcanic basalt with cleavage fractures & pale ash fissures.
    b1 = field2k(n, 1.45, 201, 2.6)
    b2 = field2k(n, 0.90, 202, 0.5)
    b_fine = field2k(n, 0.55, 203)
    crack = np.exp(-((b1 * 1.15) / 0.14) ** 2).astype(np.float32)
    strata = np.sin(yy.astype(np.float32) * (TAU * 9.0 / n) + b1 * 1.4).astype(np.float32)
    ash_v = np.clip((field2k(n, 1.5, 204) - 0.6) * 1.5, 0.0, 1.0)
    col_b = np.array([0.21, 0.215, 0.225], dtype=np.float32) * (
        0.86 + 0.13 * b1[..., None] + 0.06 * b2[..., None] + 0.05 * strata[..., None]
    )
    col_b *= 1.0 - 0.45 * crack[..., None]
    col_b = col_b * (1.0 - 0.34 * ash_v[..., None]) + np.array([0.46, 0.45, 0.43], dtype=np.float32) * (0.34 * ash_v[..., None])
    h_b = 0.52 + 0.14 * b1 + 0.07 * b2 + 0.06 * strata + 0.03 * b_fine - 0.24 * crack
    r_b = np.clip(0.86 + 0.07 * b_fine - 0.08 * np.clip(strata, 0.0, 1.0), 0.68, 0.98)
    make_pbr_mat("Ash_Basalt_Crag", col_b, r_b, h_b, k=7.5)

    # 3. Ash_Soot_Char: heavy soot-blackened stone, charred cedar grain, and pale ash seams (hearths, beams, scorch).
    s1 = field2k(n, 1.05, 301, 7.5)
    s2 = field2k(n, 1.55, 302, 2.0)
    s_ash = np.clip((field2k(n, 1.25, 303) - 0.45) * 1.4, 0.0, 1.0)
    ember = np.clip((field2k(n, 0.80, 304) - 1.85) * 2.5, 0.0, 1.0)
    h_s = 0.50 + 0.22 * np.tanh(s1 * 1.15) + 0.06 * s2
    col_s = np.array([0.085, 0.080, 0.080], dtype=np.float32) * (0.72 + 0.65 * (h_s[..., None] - 0.35))
    col_s = col_s * (1.0 - 0.42 * s_ash[..., None]) + np.array([0.34, 0.33, 0.31], dtype=np.float32) * (0.42 * s_ash[..., None])
    col_s = col_s * (1.0 - 0.65 * ember[..., None]) + np.array([0.48, 0.14, 0.04], dtype=np.float32) * (0.65 * ember[..., None])
    r_s = np.clip(0.88 - 0.10 * h_s + 0.06 * s_ash, 0.70, 0.98)
    make_pbr_mat("Ash_Soot_Char", col_s, r_s, h_s, k=6.0)

    # 4. Ash_Rusted_Iron: hammer-forged dark iron with oxidized burnt-sienna rust blooms and ash pitting.
    m1 = field2k(n, 1.35, 401)
    m2 = field2k(n, 0.75, 402)
    rust_m = np.clip((field2k(n, 1.25, 403) - 0.05) * 1.25 + 0.25 * m2, 0.0, 1.0)
    deep_rust = np.clip((rust_m - 0.45) * 2.0, 0.0, 1.0)
    iron_c = np.array([0.16, 0.165, 0.175], dtype=np.float32) * (0.86 + 0.16 * m1[..., None])
    # win-134: umber rust, not orange (the hero renders read saturated orange blotches). Shipped as a re-toned ColorMap
    # (tools/assets/ashen_rust_map.py rebuilds this map outside Blender).
    rust_c = np.array([0.29, 0.18, 0.12], dtype=np.float32) * (0.85 + 0.18 * m2[..., None])
    rust_hi = np.array([0.38, 0.24, 0.15], dtype=np.float32)
    col_i = iron_c * (1.0 - rust_m[..., None]) + rust_c * rust_m[..., None]
    col_i = col_i * (1.0 - 0.45 * deep_rust[..., None]) + rust_hi * (0.45 * deep_rust[..., None])
    metal_i = np.clip(0.92 - 0.85 * rust_m, 0.05, 0.95)
    rough_i = np.clip(0.42 + 0.46 * rust_m + 0.06 * m2, 0.28, 0.96)
    h_i = 0.50 + 0.08 * m1 + 0.05 * m2 - 0.10 * rust_m
    make_pbr_mat("Ash_Rusted_Iron", col_i, rough_i, h_i, k=5.5, metal=metal_i)

    # 5. Ash_Prayer_Cloth: sun-bleached faded vermilion linen with woven grain, prayer border band, soot/ash edge wear.
    u = xx.astype(np.float32) / n
    v = yy.astype(np.float32) / n
    weave = (
        0.5 * np.sin(xx.astype(np.float32) * (TAU * 128.0 / n))
        + 0.5 * np.sin(yy.astype(np.float32) * (TAU * 128.0 / n))
    ).astype(np.float32)
    c_var = field2k(n, 1.5, 501)
    c_fade = np.clip((field2k(n, 1.7, 502) + 0.2) * 0.55, 0.0, 1.0)
    soot_hem = np.clip((0.18 - v) / 0.18, 0.0, 1.0) * (0.55 + 0.35 * np.clip(c_var, 0.0, 1.0))
    # Woven monastery border stripe near hem and top
    border = (
        ((v > 0.10) & (v < 0.135))
        | ((v > 0.155) & (v < 0.172))
        | ((v > 0.84) & (v < 0.875))
    ).astype(np.float32)
    motif = ((np.sin(u * TAU * 18.0) > 0.15) & (v > 0.105) & (v < 0.130)).astype(np.float32)
    red_base = np.array([0.48, 0.145, 0.125], dtype=np.float32)
    red_faded = np.array([0.56, 0.27, 0.22], dtype=np.float32)
    ochre_band = np.array([0.58, 0.43, 0.25], dtype=np.float32)
    col_c = red_base * (1.0 - 0.55 * c_fade[..., None]) + red_faded * (0.55 * c_fade[..., None])
    col_c *= 0.92 + 0.07 * c_var[..., None] + 0.03 * weave[..., None]
    col_c = col_c * (1.0 - 0.65 * border[..., None]) + ochre_band * (0.65 * border[..., None])
    col_c = col_c * (1.0 - 0.45 * motif[..., None]) + np.array([0.22, 0.08, 0.07], dtype=np.float32) * (0.45 * motif[..., None])
    col_c = col_c * (1.0 - 0.58 * soot_hem[..., None]) + np.array([0.14, 0.13, 0.13], dtype=np.float32) * (0.58 * soot_hem[..., None])
    h_c = 0.50 + 0.06 * weave + 0.05 * c_var + 0.04 * border
    r_c = np.clip(0.86 + 0.06 * c_var + 0.05 * soot_hem, 0.72, 0.98)
    make_pbr_mat("Ash_Prayer_Cloth", col_c, r_c, h_c, k=3.5, double=True)


# ------------------------------------------------------------------------------ reusable geometry helpers
def _box_uv(bm, faces, uvs=8.0, off=(0.0, 0.0)):
    uvl = _uvl(bm)
    bm.normal_update()
    for f in faces:
        n = f.normal
        ax = max(range(3), key=lambda i: abs(n[i]))
        ua, va = ((1, 2), (0, 2), (0, 1))[ax]
        for l in f.loops:
            c = l.vert.co
            l[uvl].uv = (c[ua] / uvs + off[0], c[va] / uvs + off[1])


def add_prism(bm, x, y, z0, r0, r1, h, seg=8, rz=0.0, uvs=8.0):
    """Tapered polygonal column/collar prism with clean cylindrical/cap UVs."""
    uvl = _uvl(bm)
    before = set(bm.faces)
    res = bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r0, radius2=r1, depth=h)
    verts = res["verts"]
    rot = Matrix.Rotation(rz, 3, "Z")
    for v in verts:
        v.co = rot @ v.co + Vector((x, y, z0 + h * 0.5))
    new = [f for f in bm.faces if f not in before]
    _box_uv(bm, new, uvs=uvs)
    return new


def add_orient_box(bm, center, sx, sy, sz, rot_mat=None, bev=0.10, uvs=8.0):
    """Box centred at `center`, oriented by 3x3 `rot_mat`."""
    before = set(bm.faces)
    vs = bmesh.ops.create_cube(bm, size=1.0)["verts"]
    for v in vs:
        v.co = Vector((v.co.x * sx, v.co.y * sy, v.co.z * sz))
    bm.normal_update()
    b = min(bev, 0.28 * min(sx, sy, sz))
    if b > 0.02:
        edges = list({e for v in vs for e in v.link_edges})
        bmesh.ops.bevel(bm, geom=edges, offset=b, segments=1, affect="EDGES")
    new = [f for f in bm.faces if f not in before]
    verts = list({v for f in new for v in f.verts})
    if rot_mat is not None:
        for v in verts:
            v.co = rot_mat @ v.co
    c = Vector(center)
    for v in verts:
        v.co += c
    _box_uv(bm, new, uvs=uvs, off=(rng.random(), rng.random()))
    return new


def add_torus_ring(bm, center, axis_normal, R, r, seg_u=28, seg_v=10, uvs=4.0, swell_fn=None):
    """Forged iron torus ring centred at `center`, ring plane perpendicular to `axis_normal`."""
    uvl = _uvl(bm)
    ax = Vector(axis_normal).normalized()
    ref = Vector((0, 0, 1)) if abs(ax.z) < 0.85 else Vector((1, 0, 0))
    e1 = ax.cross(ref).normalized()
    e2 = ax.cross(e1).normalized()
    c = Vector(center)
    rings = []
    for i in range(seg_u):
        th = TAU * i / seg_u
        rad_dir = e1 * math.cos(th) + e2 * math.sin(th)
        p0 = c + rad_dir * R
        rr = r * (swell_fn(th) if swell_fn else 1.0)
        ring = []
        for j in range(seg_v):
            ph = TAU * j / seg_v
            pt = p0 + (rad_dir * math.cos(ph) + ax * math.sin(ph)) * rr
            ring.append(bm.verts.new(pt))
        rings.append(ring)
    for i in range(seg_u):
        i2 = (i + 1) % seg_u
        for j in range(seg_v):
            j2 = (j + 1) % seg_v
            f = bm.faces.new((rings[i][j], rings[i2][j], rings[i2][j2], rings[i][j2]))
            for l, (iu, iv) in zip(f.loops, ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))):
                l[uvl].uv = (iu / seg_u * (TAU * R / uvs), iv / seg_v * (TAU * r / uvs))


def add_chain_link(bm, center, axis_x, axis_y, S, R, r, seg_arc=7, seg_str=3, seg_v=10, uvs=4.0):
    """Single stadium-shaped forged chain link lying in the (axis_x, axis_y) plane.

    Centreline spans along axis_x from -(S+R) to +(S+R); outer tips reach +-(S+R+r).
    """
    uvl = _uvl(bm)
    ex = Vector(axis_x).normalized()
    ey = Vector(axis_y).normalized()
    ez = ex.cross(ey).normalized()
    c = Vector(center)

    # Build closed centreline path (pt, tangent, outward_in_plane, swell)
    samples = []
    # Top straight (+ey): x from -S to +S
    for k in range(seg_str):
        t = k / seg_str
        x = -S + 2.0 * S * t
        swell = 1.0 + 0.14 * math.exp(-((t - 0.5) / 0.18) ** 2)  # forged side weld collar
        samples.append((c + ex * x + ey * R, ex, ey, swell))
    # Right semicircle (+ex): angle from pi/2 down to -pi/2
    for k in range(seg_arc):
        a = math.pi * 0.5 - math.pi * k / seg_arc
        out = ex * math.cos(a) + ey * math.sin(a)
        tan = ex * math.sin(a) - ey * math.cos(a)
        samples.append((c + ex * S + out * R, tan, out, 1.0))
    # Bottom straight (-ey): x from +S to -S
    for k in range(seg_str):
        t = k / seg_str
        x = S - 2.0 * S * t
        swell = 1.0 + 0.12 * math.exp(-((t - 0.5) / 0.22) ** 2)
        samples.append((c + ex * x - ey * R, -ex, -ey, swell))
    # Left semicircle (-ex): angle from -pi/2 down to -3*pi/2
    for k in range(seg_arc):
        a = -math.pi * 0.5 - math.pi * k / seg_arc
        out = ex * math.cos(a) + ey * math.sin(a)
        tan = ex * math.sin(a) - ey * math.cos(a)
        samples.append((c + ex * (-S) + out * R, tan, out, 1.0))

    rings = []
    arc_len = [0.0]
    for idx, (pt, tan, out, swell) in enumerate(samples):
        if idx > 0:
            arc_len.append(arc_len[-1] + (pt - samples[idx - 1][0]).length)
        rr = r * swell
        ring = []
        for j in range(seg_v):
            ph = TAU * j / seg_v
            # Subtle hammered facets that never exceed radius r at ph=0 (keeps exact link endpoints)
            flat = 1.0 - 0.03 * (1.0 - math.cos(4.0 * ph))
            v_pos = pt + (out * math.cos(ph) + ez * math.sin(ph)) * (rr * flat)
            ring.append(bm.verts.new(v_pos))
        rings.append(ring)
    n_s = len(samples)
    total_len = arc_len[-1] + (samples[0][0] - samples[-1][0]).length
    for i in range(n_s):
        i2 = (i + 1) % n_s
        l0 = arc_len[i]
        l1 = arc_len[i2] if i2 > 0 else total_len
        for j in range(seg_v):
            j2 = (j + 1) % seg_v
            f = bm.faces.new((rings[i][j], rings[i2][j], rings[i2][j2], rings[i][j2]))
            for l, (ll, iv) in zip(f.loops, ((l0, j), (l1, j), (l1, j + 1), (l0, j + 1))):
                l[uvl].uv = (ll / uvs, iv / seg_v * (TAU * r / uvs))


def add_cloth_sheet(bm, top_p0, top_p1, height, wind_dir, wind_amp=1.4, sag=0.45,
                    nx=10, nz=8, fray=0.7, thickness=0.08):
    """Wind-whipped prayer cloth hanging between top_p0 and top_p1, with real back faces and frayed hem."""
    uvl = _uvl(bm)
    p0, p1 = Vector(top_p0), Vector(top_p1)
    w_dir = Vector(wind_dir).normalized()
    span = p1 - p0
    # Sheet normal roughly toward wind_dir
    n_off = w_dir * thickness
    grid_f = []
    grid_b = []
    phase = rng.uniform(0.0, TAU)
    for iz in range(nz + 1):
        v = iz / nz  # 0 at top, 1 at bottom hem
        row_f, row_b = [], []
        for ix in range(nx + 1):
            u = ix / nx
            # Frayed/notched hem along the bottom
            fray_dz = fray * (0.5 + 0.5 * math.sin(u * TAU * 3.5 + phase)) * (v ** 2.2)
            base_z = -(height - fray_dz) * v - sag * math.sin(u * math.pi) * (1.0 - 0.5 * v)
            billow = (
                wind_amp * (v ** 1.35)
                + 0.42 * math.sin(u * TAU * 1.5 + v * 3.0 + phase) * (v ** 1.1)
            )
            pt = p0.lerp(p1, u) + Vector((0, 0, base_z)) + w_dir * billow
            row_f.append(bm.verts.new(pt))
            row_b.append(bm.verts.new(pt - n_off))
        grid_f.append(row_f)
        grid_b.append(row_b)

    for iz in range(nz):
        for ix in range(nx):
            u0, u1 = ix / nx, (ix + 1) / nx
            v0, v1 = 1.0 - iz / nz, 1.0 - (iz + 1) / nz
            ff = bm.faces.new((grid_f[iz][ix], grid_f[iz][ix + 1], grid_f[iz + 1][ix + 1], grid_f[iz + 1][ix]))
            for l, uv in zip(ff.loops, ((u0, v0), (u1, v0), (u1, v1), (u0, v1))):
                l[uvl].uv = uv
            fb = bm.faces.new((grid_b[iz][ix], grid_b[iz + 1][ix], grid_b[iz + 1][ix + 1], grid_b[iz][ix + 1]))
            for l, uv in zip(fb.loops, ((u0, v0), (u0, v1), (u1, v1), (u1, v0))):
                l[uvl].uv = uv


def add_basalt_chunk(bm, center, radii, seed, sub=3, planes=6, flat_top=None, bottom=None,
                     lump=0.22, rough=0.08, rz=0.0, strata_amp=0.06, uvs=14.0):
    """Angular volcanic basalt crag with cleavage facets and stratified horizontal ledges."""
    rr = random.Random(seed)
    c = Vector(center)
    ox = Vector((rr.uniform(0, 90), rr.uniform(0, 90), rr.uniform(0, 90)))
    rot = Matrix.Rotation(rz, 3, "Z")
    cuts = []
    for _ in range(planes):
        n = Vector((rr.uniform(-1, 1), rr.uniform(-1, 1), rr.uniform(-0.4, 0.9))).normalized()
        d = math.sqrt((n.x * radii[0]) ** 2 + (n.y * radii[1]) ** 2 + (n.z * radii[2]) ** 2) * rr.uniform(0.64, 0.88)
        cuts.append((n, d))
    before = set(bm.faces)
    vs = bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)["verts"]
    for v in vs:
        u = v.co.copy()
        k = 1.0 + lump * fbm(u * 1.6 + ox, 2) + rough * fbm(u * 4.5 + ox, 3)
        p = Vector((u.x * radii[0] * k, u.y * radii[1] * k, u.z * radii[2] * k))
        # Stratified horizontal volcanic cleavage steps
        if strata_amp > 0.0:
            st = math.sin(p.z * 0.75 + 0.5 * fbm(u * 2.2 + ox, 2))
            p.x *= 1.0 + strata_amp * st
            p.y *= 1.0 + strata_amp * st
        for n, d in cuts:
            e = p.dot(n)
            if e > d:
                p -= n * (e - d)
        if flat_top is not None:
            p.z = min(p.z, flat_top - c.z)
        v.co = rot @ p + c
        if bottom is not None:
            v.co.z = max(v.co.z, bottom)
    new = [f for f in bm.faces if f not in before]
    _box_uv(bm, new, uvs=uvs, off=(rr.random(), rr.random()))
    return new


def add_clevis_and_stub(bm_iron, base_pt, pull_dir, band_tangent, scale=1.0, n_stub_links=2, terminal_ring=False):
    """Heavy bolted anchor clevis + twin cheek plates + pin + taut chain stub along `pull_dir`.

    Chain links are always the kit standard (LINK_*); `scale` only sizes the saddle hardware.
    Returns a dict: tip (outer tip of the last stub link), last_center / last_plane (the link a run interlocks
    with), dir, pin. With terminal_ring=True there is no chain, the pin carries a forged eye ring instead.
    """
    d = Vector(pull_dir).normalized()
    t = Vector(band_tangent)
    t = (t - d * t.dot(d))
    if t.length < 1e-4:
        ref = Vector((0, 0, 1)) if abs(d.z) < 0.85 else Vector((1, 0, 0))
        t = d.cross(ref)
    t.normalize()
    b = d.cross(t).normalized()
    rot = Matrix((t, b, d)).transposed()  # local Z = pull_dir

    # Heavy bolted base saddle pad seated on the girth band
    add_orient_box(bm_iron, base_pt + d * (0.45 * scale), 3.6 * scale, 2.8 * scale, 0.9 * scale,
                   rot_mat=rot, bev=0.14 * scale, uvs=6.0)
    # Four corner anchor bolts on saddle
    for sx in (-1.25, 1.25):
        for sy in (-0.95, 0.95):
            bolt_c = base_pt + t * (sx * scale) + b * (sy * scale) + d * (1.05 * scale)
            add_orient_box(bm_iron, bolt_c, 0.55 * scale, 0.55 * scale, 0.50 * scale,
                           rot_mat=rot, bev=0.08 * scale, uvs=4.0)
    # Twin clevis cheek plates, 1.18 clear between them so the 1.0 thick link bar runs free
    for sy in (-0.85, 0.85):
        cheek_c = base_pt + b * (sy * scale) + d * (1.85 * scale)
        add_orient_box(bm_iron, cheek_c, 2.1 * scale, 0.52 * scale, 2.2 * scale,
                       rot_mat=rot, bev=0.10 * scale, uvs=6.0)
    # Forged clevis pin crossing the cheeks along `b` (standard pin radius at every fitting)
    pin_c = base_pt + d * (2.35 * scale)
    pin_pts = [pin_c - b * (1.45 * scale), pin_c + b * (1.45 * scale)]
    tube(bm_iron, pin_pts, [PIN_R, PIN_R], sides=10, uvs=4.0)

    res = {"dir": d, "pin": pin_c}
    if terminal_ring:
        # Unused tie point: a forged eye ring threaded on the pin, no loose chain end.
        eye_R, eye_r = 2.0, LINK_r
        ring_c = pin_c + d * ((eye_R - eye_r) - PIN_R)
        add_torus_ring(bm_iron, ring_c, b, eye_R, eye_r, seg_u=28, seg_v=10, uvs=4.0)
        res["tip"] = ring_c + d * (eye_R + eye_r)
        res["eye_center"] = ring_c
        return res

    # Standard link hooked over the pin: the pin sits inside the opening, touching the near-end inner surface,
    # so the near bar lies behind the pin between the cheeks and the pull holds the link against it.
    first_c = pin_c + d * (LINK_INNER - PIN_R)
    last_c, last_plane = first_c, t
    for k in range(n_stub_links):
        lc = first_c + d * (k * LINK_P)
        plane_y = t if (k % 2 == 0) else b
        add_chain_link(bm_iron, lc, d, plane_y, LINK_S, LINK_R, LINK_r, seg_arc=7, seg_str=3, seg_v=10)
        last_c, last_plane = lc, plane_y
    res["tip"] = last_c + d * (LINK_H + LINK_r)
    res["last_center"] = last_c
    res["last_plane"] = last_plane
    return res


def _record_stub(piece, key, res):
    """Store a fitting for the placement helpers: tip, and for chain stubs the last link a run interlocks with."""
    r3 = lambda v: [round(v.x, 3), round(v.y, 3), round(v.z, 3)]
    m = ANCHOR_META[piece]
    m[key] = r3(res["tip"])
    if "last_center" in res:
        m[key + "_LastLink"] = {"center": r3(res["last_center"]), "plane_axis": r3(res["last_plane"]),
                                "dir": r3(res["dir"])}
    else:
        m[key + "_EyeRing"] = {"center": r3(res["eye_center"]), "note": "terminal eye ring, no chain attaches"}


# ------------------------------------------------------------------------------ Piece 1: Ash_Guard_Post
def build_guard_post():
    """Stone watch post with open brazier niche, smoke hood, iron fire cage, and deep slope skirt (-3.8)."""
    stone = bmesh.new()
    soot = bmesh.new()
    iron = bmesh.new()
    cloth = bmesh.new()

    # Deep battered foundation skirt (-3.8 to +1.8) for steep mountain slopes
    bx(stone, 0, 0, -3.8, 14.0, 14.0, 3.8, bev=0.22, uvs=8.0)
    bx(stone, 0, 0, 0.0, 13.4, 13.4, 1.6, bev=0.20, uvs=8.0)
    bx(stone, 0, 0, 1.6, 12.0, 12.0, 0.8, bev=0.16, uvs=8.0)
    # Entry apron steps on front (-Y) side
    bx(stone, 0, -6.9, -2.4, 6.2, 2.2, 3.2, bev=0.14, uvs=8.0)
    bx(stone, 0, -6.3, 0.8, 5.4, 1.4, 0.8, bev=0.12, uvs=8.0)

    # Tapered coursed watch-tower shaft (Z = 2.4 to 10.6) with corner buttress quoins
    tiers = [(2.4, 10.6, 2.6), (5.0, 9.9, 2.8), (7.8, 9.3, 2.8)]
    for z0, w, h in tiers:
        bx(stone, 0, 0, z0, w, w, h, bev=0.18, uvs=8.0)
        q_off = w * 0.5 - 0.55
        for sx in (-1, 1):
            for sy in (-1, 1):
                bx(stone, sx * q_off, sy * q_off, z0, 2.1, 2.1, h - 0.08, bev=0.14, uvs=8.0)
    # Recessed dark watch-niche shadow frame on front (-Y) lower shaft
    bx(soot, 0, -4.85, 2.6, 3.2, 0.7, 5.2, bev=0.06, uvs=6.0)
    bx(stone, 0, -5.05, 7.6, 4.4, 1.1, 0.85, bev=0.12, uvs=8.0)  # lintel over watch alcove

    # Corbeled brazier deck cornice (Z = 10.6 to 12.0)
    bx(stone, 0, 0, 10.6, 10.6, 10.6, 0.7, bev=0.14, uvs=8.0)
    bx(stone, 0, 0, 11.3, 11.8, 11.8, 0.8, bev=0.14, uvs=8.0)
    # Carved corbel brackets under corners and mid-sides
    for sx in (-1, 0, 1):
        for sy in (-1, 0, 1):
            if sx == 0 and sy == 0:
                continue
            bx(stone, sx * 5.0, sy * 5.0, 9.7, 1.3, 1.3, 1.6, bev=0.12, uvs=6.0)

    # Open brazier lantern chamber (Z = 12.1 to 17.6): 4 heavy corner piers + uphill (+Y) windbreak wall
    for sx in (-1, 1):
        for sy in (-1, 1):
            bx(stone, sx * 4.4, sy * 4.4, 12.1, 2.2, 2.2, 5.5, bev=0.16, uvs=8.0)
            bx(stone, sx * 4.4, sy * 4.4, 16.9, 2.6, 2.6, 0.7, bev=0.12, uvs=8.0)
    # Solid uphill wind-baffle back wall (+Y) and low parapet sills on sides
    bx(stone, 0, 4.6, 12.1, 7.0, 1.6, 5.5, bev=0.16, uvs=8.0)
    bx(soot, 0, 3.65, 12.3, 6.2, 0.55, 5.0, bev=0.08, uvs=6.0)  # soot-blackened reflector backplate
    for sx in (-1, 1):
        bx(stone, sx * 4.6, 0, 12.1, 1.4, 6.8, 1.35, bev=0.12, uvs=8.0)
    bx(stone, 0, -4.6, 12.1, 6.8, 1.4, 1.05, bev=0.12, uvs=8.0)

    # Forged iron brazier pedestal, ribbed fire-basket, and charred ember mound
    cyl(iron, 0, -0.2, 12.1, 2.1, 1.6, 0.7, seg=10, uvs=5.0)
    # Four curved tripod legs holding the bowl
    for k in range(4):
        ang = math.pi * 0.25 + k * math.pi * 0.5
        c_d = Vector((math.cos(ang), math.sin(ang), 0))
        pts = [
            Vector((0, -0.2, 12.5)) + c_d * 1.9,
            Vector((0, -0.2, 13.4)) + c_d * 1.5,
            Vector((0, -0.2, 14.3)) + c_d * 2.4,
        ]
        tube(iron, pts, [0.28, 0.24, 0.24], sides=8, uvs=4.0)
    # Flared iron bowl + upper containment rings + vertical fire-cage ribs
    lathe(iron, [
        (0.4, 13.1), (1.8, 13.25), (2.55, 14.0), (2.75, 14.55),
        (2.45, 14.65), (2.15, 14.05), (1.4, 13.55), (0.3, 13.45),
    ], x=0, y=-0.2, z0=0.0, seg=16, turns=4, uvs=4.0)
    add_torus_ring(iron, (0, -0.2, 15.15), (0, 0, 1), 2.75, 0.16, seg_u=20, seg_v=8)
    for k in range(10):
        ang = TAU * k / 10
        p0 = Vector((math.cos(ang) * 2.55, -0.2 + math.sin(ang) * 2.55, 14.35))
        p1 = Vector((math.cos(ang) * 2.85, -0.2 + math.sin(ang) * 2.85, 15.45))
        tube(iron, [p0, p1], [0.13, 0.10], sides=6, uvs=3.0)
    # Charred wood/ember fuel mound inside the brazier
    add_basalt_chunk(soot, (0, -0.2, 14.15), (2.25, 2.25, 1.05), seed=701, sub=3, planes=4,
                     flat_top=15.0, bottom=13.4, lump=0.20, rough=0.14, uvs=5.0)

    # Soot-stained stone eaves, stepped alpine pagoda smoke hood, and finial (Z = 17.6 to 22.0)
    bx(soot, 0, 0, 17.55, 10.4, 10.4, 0.45, bev=0.08, uvs=6.0)  # soot underside
    bx(stone, 0, 0, 17.9, 13.4, 13.4, 0.85, bev=0.18, uvs=8.0)  # wide snow-shedding eave
    bx(stone, 0, 0, 18.75, 11.4, 11.4, 0.90, bev=0.18, uvs=8.0)
    bx(stone, 0, 0, 19.65, 8.8, 8.8, 0.90, bev=0.16, uvs=8.0)
    bx(stone, 0, 0, 20.55, 6.0, 6.0, 0.75, bev=0.14, uvs=8.0)
    # Smoke vent cap raised on 4 stub corner blocks
    for sx in (-1, 1):
        for sy in (-1, 1):
            bx(soot, sx * 1.8, sy * 1.8, 21.25, 0.85, 0.85, 0.75, bev=0.08, uvs=4.0)
    bx(stone, 0, 0, 21.95, 4.6, 4.6, 0.55, bev=0.12, uvs=6.0)
    # Iron lightning-rod finial & side pennant bracket
    cyl(iron, 0, 0, 22.4, 0.34, 0.08, 1.8, seg=8, uvs=3.0)
    add_torus_ring(iron, (0, 0, 23.1), (0, 1, 0), 0.55, 0.11, seg_u=14, seg_v=6)
    # Iron watch-banner arm on -X eave + faded red watch pennant
    arm_p0 = Vector((-5.4, -3.6, 17.2))
    arm_p1 = Vector((-8.2, -3.6, 17.5))
    tube(iron, [arm_p0, arm_p1], [0.16, 0.12], sides=6, uvs=3.0)
    add_cloth_sheet(cloth, Vector((-5.8, -3.6, 17.25)), Vector((-8.0, -3.6, 17.45)),
                    height=5.2, wind_dir=ASH_WIND, wind_amp=1.55, sag=0.25, nx=8, nz=8, fray=0.85)
    # Iron corner reinforcement straps on the lower shaft
    for z_band in (4.85, 7.65):
        bx(iron, 0, 0, z_band, 10.85, 10.85, 0.32, bev=0.04, uvs=5.0)

    obj("Ash_Guard_Post", "Masonry", stone, MATS["Ash_Volcanic_Stone"])
    obj("Ash_Guard_Post", "Soot_Hearth", soot, MATS["Ash_Soot_Char"])
    obj("Ash_Guard_Post", "Iron_Brazier", iron, MATS["Ash_Rusted_Iron"])
    obj("Ash_Guard_Post", "Pennant_Cloth", cloth, MATS["Ash_Prayer_Cloth"], smooth=True)


# ------------------------------------------------------------------------------ Piece 2: Ash_Pilgrim_Shelter
def build_pilgrim_shelter():
    """Open alpine lean-to tucked under a cantilevered basalt overhang, prayer stones, faded red cloth (~24x16x18)."""
    crag = bmesh.new()
    stone = bmesh.new()
    timber = bmesh.new()
    iron = bmesh.new()
    cloth = bmesh.new()

    # 1. Cantilevered volcanic basalt overhang rising from +Y (back) and projecting forward over the terrace
    add_basalt_chunk(crag, (0.0, 5.4, 5.2), (11.6, 4.8, 9.2), seed=811, sub=4, planes=8,
                     bottom=-3.6, lump=0.20, rough=0.07, rz=0.08, strata_amp=0.08, uvs=14.0)
    # Projecting upper overhang shelf thrusting forward to Y = -4.2 at Z = 10.5..16.0
    add_basalt_chunk(crag, (-1.2, 0.6, 12.6), (11.8, 6.2, 3.6), seed=812, sub=4, planes=9,
                     flat_top=16.0, bottom=9.2, lump=0.18, rough=0.08, rz=-0.12, strata_amp=0.09, uvs=14.0)
    # Flanking western boulder shoulder (-X) shielding against crosswind
    add_basalt_chunk(crag, (-9.8, 1.4, 3.6), (3.8, 5.8, 6.8), seed=813, sub=3, planes=7,
                     bottom=-3.6, lump=0.22, rough=0.08, rz=0.24, uvs=12.0)
    # Lower eastern crag toe (+X)
    add_basalt_chunk(crag, (9.6, 3.6, 1.8), (3.4, 4.4, 4.6), seed=814, sub=3, planes=6,
                     bottom=-3.6, lump=0.22, rough=0.07, rz=-0.35, uvs=12.0)

    # 2. Deep masonry foundation terrace (-3.6 to +0.55) + sheltered flagstones + windbreak wall + pilgrim bench
    bx(stone, 0.0, -1.6, -3.6, 21.0, 12.8, 4.0, bev=0.22, uvs=8.0)
    # Stepped front entry slab (-Y)
    bx(stone, 0.6, -8.3, -3.2, 11.4, 2.2, 3.45, bev=0.16, uvs=8.0)
    # Irregular flagstones on the floor
    for fx in (-6.8, -3.4, 0.0, 3.4, 6.8):
        for fy in (-5.6, -2.4, 0.6):
            bx(stone, fx + rng.uniform(-0.2, 0.2), fy + rng.uniform(-0.15, 0.15), 0.35,
               3.15, 2.85, 0.35, rz=rng.uniform(-0.04, 0.04), bev=0.08, uvs=8.0)
    # Low curved dry-stone windbreak wall along the -X front-left side
    for i, (wx, wy, ww, wh) in enumerate((
        (-8.6, -5.8, 3.0, 4.4), (-6.2, -7.2, 3.2, 3.8), (-3.8, -7.5, 2.2, 2.8),
    )):
        bx(stone, wx, wy, 0.4, ww, 1.6, wh, rz=0.22 * i, bev=0.14, jag=0.4, uvs=8.0)
    # Stone pilgrim bench tucked along the back rock face
    bx(stone, -0.5, 1.8, 0.5, 9.6, 2.0, 1.65, bev=0.14, uvs=8.0)
    bx(stone, -0.5, 1.75, 2.15, 10.0, 2.2, 0.38, bev=0.08, uvs=8.0)

    # 3. Charred alpine cedar lean-to structure wedged beneath the basalt overhang
    post_xs = (-6.8, 0.2, 7.6)
    post_y = -6.4
    for px in post_xs:
        bx(stone, px, post_y, 0.2, 1.8, 1.8, 0.8, bev=0.14, uvs=6.0)
        cyl(iron, px, post_y, 0.95, 0.64, 0.62, 0.55, seg=10, uvs=4.0)  # iron base collar
        cyl(timber, px, post_y, 1.0, 0.56, 0.46, 7.2, seg=10, uvs=6.0)
        cyl(iron, px, post_y, 7.4, 0.55, 0.55, 0.42, seg=10, uvs=4.0)  # top strap
        # Diagonal knee-brace struts
        for sdir in (-1, 1):
            if (px < -5 and sdir < 0) or (px > 5 and sdir > 0):
                continue
            p_a = Vector((px, post_y, 6.2))
            p_b = Vector((px + sdir * 2.0, post_y, 8.1))
            tube(timber, [p_a, p_b], [0.24, 0.22], sides=6, uvs=4.0)
    # Main front eave beam + rear purlin wedged into the overhang
    loft_beam(timber, 17.6, 0.85, 0.95, lambda x: 0.35 * max(0.0, (abs(x) - 6.8) / 2.2) ** 2,
              z0=7.95, x0=0.4, y0=post_y, m=14, uvs=8.0)
    loft_beam(timber, 16.4, 0.75, 0.80, lambda x: 0.0, z0=10.65, x0=0.4, y0=1.2, m=10, uvs=8.0)
    # Pitched lean-to rafters (9 rafters sloping from Z=11.0 at Y=+1.4 down to Z=8.45 at Y=-7.2)
    for k in range(9):
        rx = -7.6 + k * 2.0
        p_back = Vector((rx, 1.8, 11.15))
        p_front = Vector((rx, -7.5, 8.25))
        tube(timber, [p_back, p_front], [0.28, 0.25], sides=6, uvs=5.0)
    # Weighted overlapping slate roof slabs resting on rafters (stone slabs held by cobbles)
    pitch_ang = math.atan2(11.15 - 8.25, 1.8 - (-7.5))
    rot_roof = Matrix.Rotation(pitch_ang, 3, "X")
    for row in range(4):
        t = (row + 0.5) / 4.0
        ry = -7.2 + t * 8.6
        rz_h = 8.55 + t * (11.25 - 8.55) + 0.14 * (row % 2)
        for col_i in range(5):
            rx = -6.8 + col_i * 3.4 + (row % 2) * 0.45
            if abs(rx) > 8.2:
                continue
            add_orient_box(stone, (rx, ry, rz_h), 3.25, 2.55, 0.32, rot_mat=rot_roof, bev=0.06, uvs=8.0)
            if (row + col_i) % 2 == 0:
                add_basalt_chunk(crag, (rx + 0.4, ry - 0.2, rz_h + 0.32), (0.55, 0.48, 0.32),
                                 seed=830 + row * 7 + col_i, sub=2, planes=3, lump=0.16, rough=0.06, uvs=6.0)

    # 4. Pilgrim prayer-stone cairns (6 stacked flat-stone towers) + offering stele + soot incense bowl
    cairn_sites = [
        (-8.2, -7.8, 0.4, 5, 1.35),
        (-5.8, -8.3, 0.2, 4, 1.05),
        (5.6, -7.6, 0.3, 6, 1.45),
        (8.4, -6.2, 0.4, 5, 1.25),
        (6.8, -3.2, 0.65, 4, 1.10),
        (9.2, -3.8, 0.4, 4, 0.95),
    ]
    for ci, (cx, cy, cz, layers, r_base) in enumerate(cairn_sites):
        z_cur = cz
        for li in range(layers):
            frac = 1.0 - 0.15 * li
            rw = r_base * frac * rng.uniform(0.92, 1.08)
            rd = r_base * frac * rng.uniform(0.84, 1.04)
            rh = 0.52 * (0.95 - 0.08 * li)
            bx(stone, cx + rng.uniform(-0.12, 0.12), cy + rng.uniform(-0.12, 0.12), z_cur,
               rw * 1.8, rd * 1.8, rh, rz=rng.uniform(0.0, TAU), bev=min(0.18, rh * 0.42), uvs=6.0)
            z_cur += rh * 0.92
    # Carved shrine stele & soot-blackened incense offering hearth inside the right shelter alcove
    bx(stone, 5.2, -0.4, 0.65, 2.4, 1.4, 5.6, rz=-0.18, bev=0.16, uvs=8.0)
    bx(stone, 5.2, -0.4, 6.2, 2.9, 1.8, 0.55, rz=-0.18, bev=0.10, uvs=6.0)
    cyl(stone, 3.6, -2.6, 0.65, 1.25, 1.05, 1.15, seg=8, uvs=6.0)
    cyl(timber, 3.6, -2.6, 1.65, 0.95, 0.85, 0.35, seg=8, uvs=4.0)  # soot incense ash bed

    # 5. Faded red prayer cloth: front eave wind-banners, diagonal prayer-flag cord, shrine stele sash
    add_cloth_sheet(cloth, Vector((-6.4, -6.65, 8.15)), Vector((-0.6, -6.65, 8.15)),
                    height=3.1, wind_dir=ASH_WIND, wind_amp=1.35, sag=0.38, nx=12, nz=7, fray=0.55)
    add_cloth_sheet(cloth, Vector((1.0, -6.65, 8.15)), Vector((7.2, -6.65, 8.15)),
                    height=2.6, wind_dir=ASH_WIND, wind_amp=1.45, sag=0.32, nx=12, nz=7, fray=0.65)
    # Prayer flag cord draped from overhang boulder (-9.2, -3.2, 10.6) to eastern post (7.8, -6.4, 7.9)
    cord_p0 = Vector((-9.0, -3.8, 10.4))
    cord_p1 = Vector((7.8, -6.5, 8.0))
    cord_pts = [cord_p0.lerp(cord_p1, t / 12.0) - Vector((0, 0, 1.15 * math.sin(math.pi * t / 12.0)))
                for t in range(13)]
    tube(iron, cord_pts, [0.06] * len(cord_pts), sides=5, uvs=3.0)
    for fi in range(7):
        u0 = 0.08 + fi * 0.12
        u1 = u0 + 0.085
        f0 = cord_p0.lerp(cord_p1, u0) - Vector((0, 0, 1.15 * math.sin(math.pi * u0)))
        f1 = cord_p0.lerp(cord_p1, u1) - Vector((0, 0, 1.15 * math.sin(math.pi * u1)))
        add_cloth_sheet(cloth, f0, f1, height=1.65 + 0.25 * (fi % 2), wind_dir=ASH_WIND,
                        wind_amp=0.95, sag=0.10, nx=4, nz=5, fray=0.25)
    # Draped faded red sash around the shrine stele
    add_cloth_sheet(cloth, Vector((4.1, -1.15, 5.55)), Vector((6.3, -0.75, 5.55)),
                    height=3.4, wind_dir=ASH_WIND, wind_amp=0.75, sag=0.18, nx=6, nz=6, fray=0.45)

    obj("Ash_Pilgrim_Shelter", "Rock_Overhang", crag, MATS["Ash_Basalt_Crag"])
    obj("Ash_Pilgrim_Shelter", "Masonry_Cairns", stone, MATS["Ash_Volcanic_Stone"])
    obj("Ash_Pilgrim_Shelter", "Timber_Hearth", timber, MATS["Ash_Soot_Char"])
    obj("Ash_Pilgrim_Shelter", "Iron_Hardware", iron, MATS["Ash_Rusted_Iron"])
    obj("Ash_Pilgrim_Shelter", "Prayer_Cloth", cloth, MATS["Ash_Prayer_Cloth"], smooth=True)


# ------------------------------------------------------------------------------ Piece 3: Ash_Broken_Landing
def build_broken_landing():
    """Monumental stair landing with violently sheared chasm edge, exposed cramps, and fallen treads (~30x12x24)."""
    stone = bmesh.new()
    rubble = bmesh.new()
    iron = bmesh.new()

    # Intact stair flight ascending along +Y on the west side (X = -14.2 to +2.2), deep foundation to Z = -3.8
    n_steps = 6
    tread_d = 2.2
    rise = 1.15
    for i in range(n_steps):
        top_z = (i + 1) * rise
        cy = -11.4 + (i + 0.5) * tread_d
        # Each step gets progressively sheared shorter toward the east (+X) fracture line
        east_x = 3.2 - 0.65 * i + rng.uniform(-0.35, 0.35)
        west_x = -13.4
        w = east_x - west_x
        bx(stone, (west_x + east_x) * 0.5, cy, -3.8, w, tread_d - 0.06, top_z + 3.8, bev=0.14, uvs=8.0)
        # Worn lip nosing
        bx(stone, (west_x + east_x) * 0.5 - 0.2, cy - tread_d * 0.42, top_z - 0.38, w - 0.5, 0.42, 0.42, bev=0.07, uvs=8.0)

    # Upper terraced landing deck (Y = +1.8 to +11.6, top at Z = 7.1, sheared diagonally along +X)
    land_z = n_steps * rise + 0.2
    deck_slices = [
        (-13.4, 2.4, 3.0, 2.6, 0.0),
        (-13.4, 1.1, 5.6, 2.6, 0.0),
        (-13.4, -0.8, 8.2, 2.6, 0.0),
        (-13.4, -2.9, 10.6, 2.4, 0.0),
    ]
    for wx, ex, cy, dy, _ in deck_slices:
        bx(stone, (wx + ex) * 0.5, cy, -3.8, ex - wx, dy - 0.08, land_z + 3.8, bev=0.16, uvs=8.0)

    # Overhanging fractured paving slabs jutting slightly past the sheared edge
    overhangs = [
        (2.4, 3.2, land_z - 0.55, 3.2, 2.4, 0.65, -0.08),
        (1.0, 6.0, land_z - 0.60, 2.8, 2.2, 0.62, -0.14),
        (-1.1, 8.8, land_z - 0.55, 2.6, 2.4, 0.60, -0.11),
    ]
    for ox, oy, oz, sx, sy, sz, pitch_y in overhangs:
        rot_o = Matrix.Rotation(pitch_y, 3, "Y") @ Matrix.Rotation(rng.uniform(-0.08, 0.08), 3, "Z")
        add_orient_box(stone, (ox, oy, oz), sx, sy, sz, rot_mat=rot_o, bev=0.10, uvs=8.0)

    # Surviving west parapet wall & stepped corner newel piers (rising to Z = 11.8)
    for i in range(n_steps):
        cy = -11.4 + (i + 0.5) * tread_d
        top_z = (i + 1) * rise + 2.9
        bx(stone, -14.1, cy, -3.8, 1.85, tread_d - 0.06, top_z + 3.8, bev=0.14, uvs=8.0)
        bx(stone, -14.1, cy, top_z, 2.2, tread_d + 0.05, 0.45, bev=0.08, uvs=8.0)
    # Upper west & north surviving balustrade + broken end pier
    bx(stone, -14.1, 6.7, -3.8, 1.9, 9.8, land_z + 3.2 + 3.8, bev=0.16, uvs=8.0)
    bx(stone, -14.1, 6.7, land_z + 3.2, 2.3, 10.1, 0.5, bev=0.08, uvs=8.0)
    # Corner watch-pier at (-14.1, +10.8) reaching Z = 11.8
    bx(stone, -14.1, 10.8, -3.8, 2.8, 2.8, 15.1, bev=0.18, uvs=8.0)
    bx(stone, -14.1, 10.8, 11.3, 3.3, 3.3, 0.55, bev=0.10, uvs=8.0)
    # Broken north parapet stub stopping raggedly at X = -3.8
    bx(stone, -8.8, 11.1, -3.8, 8.2, 1.8, land_z + 2.8 + 3.8, bev=0.16, jag=1.1, uvs=8.0)
    # Lower east parapet stub sheared off halfway up the steps
    bx(stone, 3.4, -9.2, -3.8, 1.8, 4.4, 7.6, bev=0.16, jag=1.4, uvs=8.0)

    # Exposed bent iron masonry cramp bars protruding from the sheared face (+X)
    cramp_locs = [
        (3.1, 2.4, land_z - 1.2, 0.18),
        (1.6, 5.2, land_z - 1.6, -0.25),
        (-0.2, 7.8, land_z - 0.9, 0.30),
        (-3.6, 11.0, land_z + 1.4, -0.15),
        (3.6, -7.2, 2.6, 0.22),
    ]
    for cx, cy, cz, bend in cramp_locs:
        pts = [
            Vector((cx - 0.8, cy, cz)),
            Vector((cx + 0.9, cy, cz - 0.1)),
            Vector((cx + 1.9, cy + bend, cz - 0.65)),
        ]
        tube(iron, pts, [0.18, 0.16, 0.13], sides=6, uvs=3.0)
    # Weathered iron tie-ring bolted into the surviving corner pier
    add_torus_ring(iron, (-12.5, 10.8, land_z + 1.8), (1, 0, 0), 0.72, 0.15, seg_u=16, seg_v=7)

    # Fallen stair treads & sheared masonry slabs tumbling down the +X fracture zone (X = +3 to +14.6)
    fallen_blocks = [
        (5.4, 1.4, 2.1, 5.6, 2.4, 1.45, (0.28, 0.52, -0.35)),
        (8.6, 4.2, 0.4, 6.2, 2.5, 1.35, (-0.18, 0.62, 0.22)),
        (5.2, 6.8, 1.6, 4.8, 2.3, 1.30, (0.35, 0.45, -0.52)),
        (11.6, 1.8, -0.6, 5.2, 2.4, 1.25, (-0.22, 0.34, 0.44)),
        (9.2, -3.2, 0.2, 5.8, 2.2, 1.35, (0.16, 0.48, -0.18)),
        (12.8, 6.4, -1.2, 4.4, 2.1, 1.20, (0.25, 0.28, 0.68)),
        (4.8, -5.2, 0.8, 4.6, 2.1, 1.40, (-0.24, 0.36, 0.15)),
        (13.2, -1.6, -1.4, 3.8, 2.4, 1.15, (0.12, 0.40, -0.62)),
        (7.4, 9.4, -0.4, 4.2, 2.0, 1.30, (0.32, 0.55, 0.35)),
    ]
    for fx, fy, fz, sx, sy, sz, (rx, ry, rz) in fallen_blocks:
        rm = Euler((rx, ry, rz), "XYZ").to_matrix()
        add_orient_box(stone, (fx, fy, fz), sx, sy, sz, rot_mat=rm, bev=0.14, uvs=8.0)

    # Fractured basalt talus & broken masonry core scree anchoring the collapse slope
    scree = [
        (4.6, 3.2, 0.8, (3.6, 4.2, 3.2), 901),
        (8.2, 0.6, -0.4, (4.2, 4.6, 2.6), 902),
        (6.4, 8.2, -0.6, (3.4, 3.2, 2.4), 903),
        (11.8, 3.8, -1.2, (3.2, 3.6, 2.1), 904),
        (6.6, -5.6, -0.8, (3.2, 3.4, 2.2), 905),
    ]
    for sx, sy, sz, rad, sd in scree:
        add_basalt_chunk(rubble, (sx, sy, sz), rad, seed=sd, sub=3, planes=7,
                         bottom=-3.8, lump=0.22, rough=0.09, rz=rng.uniform(0, TAU), uvs=10.0)

    obj("Ash_Broken_Landing", "Stair_Masonry", stone, MATS["Ash_Volcanic_Stone"])
    obj("Ash_Broken_Landing", "Sheared_Rubble", rubble, MATS["Ash_Basalt_Crag"])
    obj("Ash_Broken_Landing", "Iron_Cramps", iron, MATS["Ash_Rusted_Iron"])


# ------------------------------------------------------------------------------ Piece 4: Ash_Chain_Anchor
def build_chain_anchor():
    """Massive forged iron mooring ring in a carved octagonal rock collar (~10x12x10, skirt -4.0).

    Ring centre is placed at exact local coordinate (0.0, -0.6, 9.2).
    """
    crag = bmesh.new()
    collar = bmesh.new()
    iron = bmesh.new()

    # Deep bedrock crag boss seating into cliff rims (-4.0 to +2.8)
    add_basalt_chunk(crag, (0.0, 0.2, -0.4), (5.2, 5.1, 3.6), seed=611, sub=3, planes=7,
                     flat_top=2.4, bottom=-4.0, lump=0.18, rough=0.07, rz=0.3, uvs=10.0)
    add_basalt_chunk(crag, (-2.8, 2.2, -1.2), (2.4, 2.2, 2.8), seed=612, sub=3, planes=5,
                     bottom=-4.0, lump=0.20, rough=0.08, uvs=10.0)
    add_basalt_chunk(crag, (2.6, -2.4, -1.4), (2.2, 2.0, 2.6), seed=613, sub=3, planes=5,
                     bottom=-4.0, lump=0.20, rough=0.08, uvs=10.0)

    # Stepped carved octagonal stone collar (Z = -3.6 to +6.4)
    add_prism(collar, 0, 0, -3.6, 4.9, 4.6, 4.2, seg=8, rz=math.pi / 8, uvs=8.0)
    add_prism(collar, 0, 0, 0.6, 4.5, 3.9, 3.0, seg=8, rz=math.pi / 8, uvs=8.0)
    add_prism(collar, 0, 0, 3.6, 3.7, 3.2, 2.0, seg=8, rz=math.pi / 8, uvs=8.0)
    add_prism(collar, 0, 0, 5.6, 3.45, 3.15, 0.85, seg=8, rz=math.pi / 8, uvs=8.0)  # projecting cap molding
    # Four radial buttress keystones resisting horizontal chain pull
    for k in range(4):
        ang = k * math.pi * 0.5
        rot_k = Matrix.Rotation(ang, 3, "Z")
        p = rot_k @ Vector((0.0, 3.55, 2.5))
        add_orient_box(collar, p, 1.85, 1.9, 4.2, rot_mat=rot_k, bev=0.16, uvs=8.0)

    # Heavy forged iron girth straps, tie bolts, and saddle housing wrapping the carved collar
    for z_ring, r_ring in ((1.6, 4.28), (4.4, 3.56), (6.0, 3.36)):
        add_torus_ring(iron, (0, 0, z_ring), (0, 0, 1), r_ring, 0.24, seg_u=24, seg_v=8, uvs=4.0)
    for k in range(4):
        ang = math.pi * 0.25 + k * math.pi * 0.5
        c_d = Vector((math.cos(ang), math.sin(ang), 0))
        pts = [
            c_d * 4.55 + Vector((0, 0, 0.2)),
            c_d * 3.85 + Vector((0, 0, 3.6)),
            c_d * 3.30 + Vector((0, 0, 6.45)),
            c_d * 1.40 + Vector((0, 0, 6.75)),
        ]
        tube(iron, pts, [0.34, 0.30, 0.28, 0.32], sides=8, uvs=4.0)
        # Anchor pin boss at base of strap
        add_orient_box(iron, c_d * 4.65 + Vector((0, 0, 0.45)), 0.95, 0.95, 0.95,
                       rot_mat=Matrix.Rotation(ang, 3, "Z"), bev=0.12, uvs=4.0)

    # Cast iron crown plate & heavy forged clevis cheeks (Z = 6.4 to 8.4)
    add_prism(iron, 0, 0, 6.4, 2.65, 2.35, 0.65, seg=8, rz=math.pi / 8, uvs=4.0)
    for sx in (-0.92, 0.92):
        bx(iron, sx, -0.15, 6.9, 0.62, 2.4, 2.15, bev=0.10, uvs=4.0)
    # Massive forged clevis axle pin
    tube(iron, [Vector((-1.55, -0.15, 8.25)), Vector((1.55, -0.15, 8.25))], [0.46, 0.46], sides=10, uvs=4.0)

    # Massive forged iron mooring ring: exact local centre at (0.0, -0.6, 9.2)
    ring_center = Vector((0.0, -0.6, 9.2))
    # Ring axis tilted slightly toward -Y (pulling out over chasm) while pivoting cleanly through clevis pin
    ring_axis = Vector((0.0, -0.34, 0.94)).normalized()
    #Wait: vertical ring in XZ plane (axis ~Y) looks most iconic from front & side! Let's orient ring plane nearly vertical (normal = X or Y).
    # Actually, ring lying in YZ plane (normal = X) lets you see the giant hole from side AND front-3/4, AND wraps around the X-axis clevis pin at (0, -0.15, 8.25)!
    # Check distance from ring_center (0, -0.6, 9.2) to clevis pin (0, -0.15, 8.25): dy=0.45, dz=-0.95, dist=1.05; wait: for ring of radius R=2.15 to hook around clevis pin, pin should sit near inner rim:
    # Let pin be at (0, -0.15, 7.65) -> dist from (0, -0.6, 9.2) = hypot(0.45, 1.55) = 1.61 ~ R - r (2.15 - 0.52 = 1.63)! EXACT MECHANICAL CONTACT!
    ring_center = Vector((0.0, -0.6, 9.2))
    # Re-seat clevis cheeks & pin to match R=2.15, r=0.52 mechanically (no floating ring!)
    # Clear and rebuild clevis cleanly with exact contact:
    iron.free()
    iron = bmesh.new()
    for z_ring, r_ring in ((1.6, 4.28), (4.4, 3.56), (6.0, 3.36)):
        add_torus_ring(iron, (0, 0, z_ring), (0, 0, 1), r_ring, 0.24, seg_u=24, seg_v=8, uvs=4.0)
    for k in range(4):
        ang = math.pi * 0.25 + k * math.pi * 0.5
        c_d = Vector((math.cos(ang), math.sin(ang), 0))
        pts = [
            c_d * 4.55 + Vector((0, 0, 0.2)),
            c_d * 3.85 + Vector((0, 0, 3.6)),
            c_d * 3.30 + Vector((0, 0, 6.45)),
            c_d * 1.40 + Vector((0, 0, 6.75)),
        ]
        tube(iron, pts, [0.34, 0.30, 0.28, 0.32], sides=8, uvs=4.0)
        add_orient_box(iron, c_d * 4.65 + Vector((0, 0, 0.45)), 0.95, 0.95, 0.95,
                       rot_mat=Matrix.Rotation(ang, 3, "Z"), bev=0.12, uvs=4.0)
    add_prism(iron, 0, 0, 6.4, 2.75, 2.40, 0.65, seg=8, rz=math.pi / 8, uvs=4.0)
    for sx in (-1.05, 1.05):
        bx(iron, sx, -0.25, 6.9, 0.68, 2.5, 2.05, bev=0.11, uvs=4.0)
    # Clevis pin sits at (0, -0.25, 7.65): distance to ring_center (0, -0.6, 9.2) = 1.59, inner ring radius = 2.15 - 0.52 = 1.63
    tube(iron, [Vector((-1.75, -0.25, 7.65)), Vector((1.75, -0.25, 7.65))], [0.46, 0.46], sides=10, uvs=4.0)
    # Massive forged ring in YZ plane (axis = X) with thickened wear-collar at top pull point
    add_torus_ring(
        iron, ring_center, Vector((1.0, 0.0, 0.0)), R=2.15, r=0.52, seg_u=32, seg_v=12, uvs=4.0,
        swell_fn=lambda th: 1.0 + 0.12 * math.cos(2.0 * th),
    )

    ANCHOR_META["Ash_Chain_Anchor"] = {
        "Ring_Center": [round(ring_center.x, 3), round(ring_center.y, 3), round(ring_center.z, 3)],
        "Ring_Axis": [1.0, 0.0, 0.0],
        "Ring_R": 2.15,
        "Ring_r_max": round(0.52 * 1.12, 3),
    }

    obj("Ash_Chain_Anchor", "Bedrock_Base", crag, MATS["Ash_Basalt_Crag"])
    obj("Ash_Chain_Anchor", "Rock_Collar", collar, MATS["Ash_Volcanic_Stone"])
    obj("Ash_Chain_Anchor", "Iron_Ring", iron, MATS["Ash_Rusted_Iron"])


# ------------------------------------------------------------------------------ Pieces 5 & 6: Chained Rocks A & B
def _make_monolith_field(radii, seed, planes_cfg, taper_keel=0.45, flat_top_z=None, strata_freq=0.35):
    """Return a deterministic surface evaluator `eval_pt(unit_dir) -> Vector` for a fractured volcanic monolith.

    Because both the rock mesh AND the iron girth bands evaluate this exact function, the iron bands
    hug the irregular basalt contours tightly with zero floating gaps.
    """
    rr = random.Random(seed)
    ox = Vector((rr.uniform(0, 80), rr.uniform(0, 80), rr.uniform(0, 80)))
    rx, ry, rz_r = radii
    cuts = []
    for n_vec, frac in planes_cfg:
        n = Vector(n_vec).normalized()
        d = math.sqrt((n.x * rx) ** 2 + (n.y * ry) ** 2 + (n.z * rz_r) ** 2) * frac
        cuts.append((n, d))

    def eval_pt(u_in):
        u = Vector(u_in).normalized()
        # Broad volcanic facets + finer jagged cleavage
        k = 1.0 + 0.17 * fbm(u * 1.55 + ox, 2) + 0.065 * fbm(u * 4.2 + ox, 3)
        # Taper downward into a violent torn keel below the equator
        keel = 1.0 - taper_keel * max(0.0, -u.z) ** 1.35
        # Slight upward mesa flare near the shoulder
        shoulder = 1.0 + 0.12 * math.exp(-((u.z - 0.35) / 0.28) ** 2)
        p = Vector((u.x * rx * k * keel * shoulder, u.y * ry * k * keel * shoulder, u.z * rz_r * k))
        # Stratified columnar ribs & horizontal basalt cleavage ledges
        st = math.sin(p.z * strata_freq + 0.6 * fbm(u * 2.0 + ox, 2))
        col_rib = math.cos(math.atan2(u.y, u.x) * 7.0 + 0.5 * fbm(u * 2.5 + ox, 2))
        p.x *= 1.0 + 0.045 * st + 0.035 * col_rib
        p.y *= 1.0 + 0.045 * st + 0.035 * col_rib
        for n, d in cuts:
            e = p.dot(n)
            if e > d:
                p -= n * (e - d)
        if flat_top_z is not None and p.z > flat_top_z:
            # Slightly uneven broken mesa top
            p.z = flat_top_z + 0.18 * (p.z - flat_top_z)
        return p

    return eval_pt


def _build_monolith_mesh(bm, eval_pt, sub=4, uvs=18.0):
    before = set(bm.faces)
    vs = bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)["verts"]
    for v in vs:
        v.co = eval_pt(v.co)
    new = [f for f in bm.faces if f not in before]
    _box_uv(bm, new, uvs=uvs)
    return new


def _add_girth_band(bm_iron, bm_soot, eval_pt, plane_normal, band_width=2.3, band_thick=0.95,
                    offset=0.25, z_shift=0.0, seg=64, uvs=6.0):
    """Wrap a taut forged iron girth band tightly around the monolith along a tilted plane.

    Also adds riveted cinch plates, iron rock-wedges, and a recessed soot/scorch shadow ring underneath.
    Returns a helper `sample_at(theta) -> (pos, outward_normal, tangent)` for mounting anchor clevises.
    """
    uvl_i = _uvl(bm_iron)
    n_pl = Vector(plane_normal).normalized()
    ref = Vector((0, 0, 1)) if abs(n_pl.z) < 0.85 else Vector((1, 0, 0))
    e1 = n_pl.cross(ref).normalized()
    e2 = n_pl.cross(e1).normalized()

    # Sample surface contour around the band plane
    pts = []
    outs = []
    for k in range(seg):
        th = TAU * k / seg
        radial = e1 * math.cos(th) + e2 * math.sin(th)
        # Shift target ray slightly along n_pl if z_shift != 0
        ray = (radial + n_pl * z_shift).normalized()
        surf = eval_pt(ray)
        out = radial.normalized()
        pts.append(surf + out * offset)
        outs.append(out)

    # Light smoothing on band points (3 passes) so heavy forged iron bridges tiny micro-cracks under tension
    for _ in range(3):
        sm = []
        for k in range(seg):
            p_prev = pts[(k - 1) % seg]
            p_curr = pts[k]
            p_next = pts[(k + 1) % seg]
            # Keep band strictly outside the rock: take max radial projection
            avg = 0.22 * p_prev + 0.56 * p_curr + 0.22 * p_next
            if (avg - p_curr).dot(outs[k]) > 0:
                sm.append(avg)
            else:
                sm.append(p_curr)
        pts = sm

    # Sweep heavy chamfered rectangular band cross-section (6 profile points)
    hw = band_width * 0.5
    ht = band_thick
    prof = [
        (-0.25, -hw),
        (ht * 0.85, -hw),
        (ht, -hw * 0.72),
        (ht, hw * 0.72),
        (ht * 0.85, hw),
        (-0.25, hw),
    ]
    rings = []
    arc = [0.0]
    for k in range(seg):
        if k > 0:
            arc.append(arc[-1] + (pts[k] - pts[k - 1]).length)
        tan = (pts[(k + 1) % seg] - pts[(k - 1) % seg]).normalized()
        bn = tan.cross(outs[k]).normalized()
        out = bn.cross(tan).normalized()
        ring = [bm_iron.verts.new(pts[k] + out * ro + bn * bw) for ro, bw in prof]
        rings.append(ring)

    np_ = len(prof)
    tot = arc[-1] + (pts[0] - pts[-1]).length
    for k in range(seg):
        k2 = (k + 1) % seg
        l0 = arc[k]
        l1 = arc[k2] if k2 > 0 else tot
        for j in range(np_):
            j2 = (j + 1) % np_
            f = bm_iron.faces.new((rings[k][j], rings[k2][j], rings[k2][j2], rings[k][j2]))
            for l, (ll, jj) in zip(f.loops, ((l0, j), (l1, j), (l1, j + 1), (l0, j + 1))):
                l[uvl_i].uv = (ll / uvs, jj / np_)

    # Add riveted splice clamps & rock-pin wedges every 90 deg around the band so it reads as forged & bolted
    for k in range(0, seg, seg // 4):
        tan = (pts[(k + 1) % seg] - pts[(k - 1) % seg]).normalized()
        bn = tan.cross(outs[k]).normalized()
        out = bn.cross(tan).normalized()
        rm = Matrix((tan, bn, out)).transposed()
        add_orient_box(bm_iron, pts[k] + out * (ht * 0.62), 2.8, band_width * 1.28, ht * 1.25,
                       rot_mat=rm, bev=0.14, uvs=5.0)
        # Soot/crush collar cushion embedded right against the rock face
        add_orient_box(bm_soot, pts[k] - out * 0.15, 3.6, band_width * 1.55, 0.9,
                       rot_mat=rm, bev=0.12, uvs=6.0)

    def sample_dir(target_dir):
        td = Vector(target_dir).normalized()
        idx = max(range(seg), key=lambda i: pts[i].normalized().dot(td))
        tan = (pts[(idx + 1) % seg] - pts[(idx - 1) % seg]).normalized()
        bn = tan.cross(outs[idx]).normalized()
        out = bn.cross(tan).normalized()
        return pts[idx] + out * ht, out, tan

    return sample_dir


def build_chained_rock_a():
    """Hero floating monolith A (~60 x 48 x 52 studs, Z in [-24, +28]) locked in 3 iron girth bands + 4 anchors."""
    rock_bm = bmesh.new()
    bands_bm = bmesh.new()
    stubs_bm = bmesh.new()
    soot_bm = bmesh.new()

    eval_a = _make_monolith_field(
        radii=(29.0, 23.0, 27.0),
        seed=501,
        planes_cfg=[
            ((0.72, 0.35, 0.60), 0.78),
            ((-0.80, -0.25, 0.45), 0.76),
            ((0.20, -0.88, 0.35), 0.80),
            ((-0.30, 0.85, -0.25), 0.78),
            ((0.55, -0.45, -0.70), 0.72),
            ((-0.55, 0.25, -0.78), 0.74),
        ],
        taper_keel=0.52,
        flat_top_z=23.5,
        strata_freq=0.32,
    )
    _build_monolith_mesh(rock_bm, eval_a, sub=5, uvs=18.0)

    # Secondary jutting basalt flank spire & sheared underside spur for dramatic silhouette
    add_basalt_chunk(rock_bm, (-16.5, 8.5, 9.5), (12.0, 9.5, 13.5), seed=505, sub=4, planes=6,
                     flat_top=22.0, lump=0.22, rough=0.07, rz=0.42, strata_amp=0.08, uvs=16.0)
    add_basalt_chunk(rock_bm, (13.0, -7.5, -9.5), (10.5, 9.0, 12.5), seed=506, sub=4, planes=6,
                     lump=0.24, rough=0.08, rz=-0.65, strata_amp=0.07, uvs=16.0)

    # Scorched broken shrine foundation stone carried aloft on the upper mesa shelf (storytelling!)
    bx(soot_bm, -4.0, 2.0, 22.0, 11.0, 8.5, 2.4, rz=0.22, bev=0.22, jag=0.6, uvs=8.0)
    bx(soot_bm, -6.5, 3.2, 24.1, 4.2, 3.8, 3.2, rz=0.22, bev=0.18, jag=0.9, uvs=8.0)

    # 3 taut forged iron girth bands hugging the monolith contours
    b_upper = _add_girth_band(bands_bm, soot_bm, eval_a, plane_normal=(0.14, -0.18, 0.97),
                              band_width=2.5, band_thick=1.05, offset=0.28, z_shift=0.28, seg=64)
    b_diag = _add_girth_band(bands_bm, soot_bm, eval_a, plane_normal=(-0.38, 0.24, 0.89),
                             band_width=2.3, band_thick=1.00, offset=0.28, z_shift=-0.12, seg=64)
    b_keel = _add_girth_band(bands_bm, soot_bm, eval_a, plane_normal=(0.82, 0.25, 0.51),
                             band_width=2.2, band_thick=0.95, offset=0.30, z_shift=-0.05, seg=56)

    # 4 heavy anchor clevises + taut 2-link chain stubs seated at the band point facing each pull vector
    # 1. NW Upper hold (toward Chasm_Anchor_West)
    pull_nw = Vector((-0.42, 0.82, 0.38)).normalized()
    p1, o1, t1 = b_upper(pull_nw)
    a_nw = add_clevis_and_stub(stubs_bm, p1, pull_nw, t1, scale=1.12)

    # 2. East Cross-tie (toward Chasm_Rock_B)
    pull_e = Vector((0.92, -0.18, -0.34)).normalized()
    p2, o2, t2 = b_diag(pull_e)
    a_e = add_clevis_and_stub(stubs_bm, p2, pull_e, t2, scale=1.10, n_stub_links=1)

    # 3. South Keel downward mooring tie (toward Chasm_Anchor_SouthLow)
    pull_s = Vector((0.06, -0.58, -0.81)).normalized()
    p3, o3, t3 = b_keel(pull_s)
    a_s = add_clevis_and_stub(stubs_bm, p3, pull_s, t3, scale=1.12)

    # 4. North-East upper brace / secondary anchor
    pull_ne = Vector((0.55, 0.72, 0.42)).normalized()
    p4, o4, t4 = b_upper(pull_ne)
    a_ne = add_clevis_and_stub(stubs_bm, p4, pull_ne, t4, scale=1.05, terminal_ring=True)

    ANCHOR_META["Ash_Chained_Rock_A"] = {}
    _record_stub("Ash_Chained_Rock_A", "Anchor_NW_Upper", a_nw)
    _record_stub("Ash_Chained_Rock_A", "Anchor_E_Cross", a_e)
    _record_stub("Ash_Chained_Rock_A", "Anchor_S_Keel", a_s)
    _record_stub("Ash_Chained_Rock_A", "Eye_NE_Brace", a_ne)

    obj("Ash_Chained_Rock_A", "Rock_Mass", rock_bm, MATS["Ash_Basalt_Crag"])
    obj("Ash_Chained_Rock_A", "Iron_Bands", bands_bm, MATS["Ash_Rusted_Iron"])
    obj("Ash_Chained_Rock_A", "Anchor_Stubs", stubs_bm, MATS["Ash_Rusted_Iron"])
    obj("Ash_Chained_Rock_A", "Soot_Clefts", soot_bm, MATS["Ash_Soot_Char"])


def build_chained_rock_b():
    """Secondary floating monolith B (~46 x 38 x 43 studs, Z in [-19, +23]) with 2 iron bands + keel sling + 3 anchors."""
    rock_bm = bmesh.new()
    bands_bm = bmesh.new()
    stubs_bm = bmesh.new()
    soot_bm = bmesh.new()

    eval_b = _make_monolith_field(
        radii=(22.5, 18.5, 22.0),
        seed=601,
        planes_cfg=[
            ((-0.75, 0.40, 0.52), 0.76),
            ((0.78, -0.30, 0.55), 0.75),
            ((0.15, 0.88, 0.42), 0.78),
            ((-0.25, -0.82, -0.45), 0.74),
            ((0.60, 0.35, -0.72), 0.70),
        ],
        taper_keel=0.58,
        flat_top_z=19.2,
        strata_freq=0.38,
    )
    _build_monolith_mesh(rock_bm, eval_b, sub=5, uvs=16.0)

    # Distinct asymmetric basalt tooth jutting upward-east
    add_basalt_chunk(rock_bm, (10.5, 4.5, 11.0), (8.5, 7.2, 11.5), seed=607, sub=4, planes=6,
                     lump=0.22, rough=0.07, rz=-0.32, strata_amp=0.08, uvs=14.0)
    # Torn charred masonry pier fragment wedged into the top fracture
    bx(soot_bm, 3.0, -2.5, 17.8, 6.2, 5.4, 2.6, rz=-0.38, bev=0.18, jag=0.7, uvs=8.0)

    # 2 crossing forged iron girth bands + keel tension sling
    b_main = _add_girth_band(bands_bm, soot_bm, eval_b, plane_normal=(-0.22, -0.15, 0.96),
                             band_width=2.2, band_thick=0.95, offset=0.28, z_shift=0.18, seg=60)
    b_sling = _add_girth_band(bands_bm, soot_bm, eval_b, plane_normal=(0.24, 0.92, 0.30),
                              band_width=2.0, band_thick=0.90, offset=0.30, z_shift=-0.05, seg=56)

    # 3 anchor points + taut chain stubs aligned to exact pull directions
    # 1. West Cross-tie (pulling West & UP toward Chasm_Rock_A)
    pull_w = Vector((-0.90, 0.16, 0.40)).normalized()
    p1, o1, t1 = b_main(pull_w)
    a_w = add_clevis_and_stub(stubs_bm, p1, pull_w, t1, scale=1.08, n_stub_links=1)

    # 2. NE Upper hold (pulling NE toward Chasm_Anchor_East)
    pull_ne = Vector((0.36, 0.90, -0.22)).normalized()
    p2, o2, t2 = b_main(pull_ne)
    a_ne = add_clevis_and_stub(stubs_bm, p2, pull_ne, t2, scale=1.08)

    # 3. Lower South-East keel tension tie (stabilizing mooring)
    pull_se = Vector((0.18, -0.52, -0.83)).normalized()
    p3, o3, t3 = b_sling(pull_se)
    a_se = add_clevis_and_stub(stubs_bm, p3, pull_se, t3, scale=1.02, terminal_ring=True)

    ANCHOR_META["Ash_Chained_Rock_B"] = {}
    _record_stub("Ash_Chained_Rock_B", "Anchor_W_Cross", a_w)
    _record_stub("Ash_Chained_Rock_B", "Anchor_NE_Upper", a_ne)
    _record_stub("Ash_Chained_Rock_B", "Eye_SE_Keel", a_se)

    obj("Ash_Chained_Rock_B", "Rock_Mass", rock_bm, MATS["Ash_Basalt_Crag"])
    obj("Ash_Chained_Rock_B", "Iron_Bands", bands_bm, MATS["Ash_Rusted_Iron"])
    obj("Ash_Chained_Rock_B", "Anchor_Stubs", stubs_bm, MATS["Ash_Rusted_Iron"])
    obj("Ash_Chained_Rock_B", "Soot_Clefts", soot_bm, MATS["Ash_Soot_Char"])


# ------------------------------------------------------------------------------ Piece 7: Ash_Chain_Segment
def build_chain_segment():
    """Straight 20.0-stud forged iron chain run. Exact local end points at (0, 0, 0) and (20, 0, 0).

    4 massive interlocking forged links (pitch = 4.50, bar radius = 0.50, outer length = 6.50,
    outer width = 3.30, open daylight hole = 2.50 x 1.30 studs). Alternating 0/90 deg around X so
    repeated 20-stud segments tile seamlessly end-to-end.
    """
    iron = bmesh.new()
    r, R, S, P = LINK_r, LINK_R, LINK_S, LINK_P
    H = S + R  # 2.75
    # 4 links span 20.000 outer tip to outer tip (3*P + 2*H + 2*r). Tile segments at 18.0 (= 4*P) so the end links
    # of neighbours interlock (their outer tips overlap by 2.0); tiling at 20.0 would leave a gap.
    x_start = H + r  # 3.25 -> Link 0 outer left tip is exactly x = 0.000
    for k in range(4):
        cx = x_start + k * P
        axis_y = Vector((0, 1, 0)) if (k % 2 == 0) else Vector((0, 0, 1))
        add_chain_link(iron, Vector((cx, 0.0, 0.0)), Vector((1, 0, 0)), axis_y,
                       S=S, R=R, r=r, seg_arc=9, seg_str=4, seg_v=12, uvs=4.0)

    manifest["chain_endpoints"]["Ash_Chain_Segment"] = {
        "start": [0.0, 0.0, 0.0],
        "end": [20.0, 0.0, 0.0],
        "link_count": 4,
        "tile_step_studs": 4 * LINK_P,
        "link_params": {"bar_radius": LINK_r, "half_width": LINK_R, "half_straight": LINK_S, "pitch": LINK_P},
        "link_outer_size_studs": [round(2.0 * (H + r), 3), round(2.0 * (R + r), 3), round(2.0 * r, 3)],
    }
    obj("Ash_Chain_Segment", "Iron_Links", iron, MATS["Ash_Rusted_Iron"], smooth=True)


# ------------------------------------------------------------------------------ build + GLB export stage
def run_glb_stage():
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "maps").mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    build_materials()

    builders = (
        build_guard_post,
        build_pilgrim_shelter,
        build_broken_landing,
        build_chain_anchor,
        build_chained_rock_a,
        build_chained_rock_b,
        build_chain_segment,
    )
    for fn in builders:
        fn()

    for name, objs in PIECES.items():
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        glb_path = OUT / f"{name}.glb"
        bpy.ops.export_scene.gltf(
            filepath=str(glb_path),
            export_format="GLB",
            use_selection=True,
            export_apply=False,
        )
        lo, hi = bbox(objs)
        info = manifest["pieces"][name]
        info["file"] = glb_path.name
        info["bbox_min"] = [round(lo.x, 3), round(lo.y, 3), round(lo.z, 3)]
        info["bbox_max"] = [round(hi.x, 3), round(hi.y, 3), round(hi.z, 3)]
        info["size_studs_xyz"] = [round(hi.x - lo.x, 2), round(hi.y - lo.y, 2), round(hi.z - lo.z, 2)]
        info["materials"] = sorted({m.name for o in objs for m in o.data.materials})
        info["tris_total"] = sum(info["sub_meshes"].values())
        info["max_submesh_tris"] = max(info["sub_meshes"].values())
        assert info["max_submesh_tris"] < TRI_CAP, (name, info["sub_meshes"])

    manifest["anchors"] = ANCHOR_META
    manifest["textures"] = {
        im.name: list(im.size) for im in bpy.data.images if im.name.startswith("Ash_")
    }
    (OUT / "manifest.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT / "ashen_climb_kit.blend"), compress=True)
    print("ASH_CLIMB_GLB_OK", json.dumps(manifest, indent=2), flush=True)


# ------------------------------------------------------------------------------ render stage helpers
def _setup_alpine_scene():
    sc = bpy.context.scene
    ids = {e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items}
    sc.render.engine = next(e for e in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT") if e in ids)
    try:
        sc.eevee.taa_render_samples = 32
    except Exception:
        pass
    try:
        sc.view_settings.view_transform = "AgX"
        sc.view_settings.look = "AgX - Punchy"
    except Exception:
        pass

    w = bpy.data.worlds.new("AshWorld")
    try:
        w.use_nodes = True
    except Exception:
        pass
    nt = w.node_tree
    bg = next(n for n in nt.nodes if n.type == "BACKGROUND")
    # Crisp cold high-altitude alpine haze sky so dark volcanic basalt silhouettes pop sharply
    bg.inputs["Color"].default_value = (0.52, 0.57, 0.64, 1.0)
    bg.inputs["Strength"].default_value = 0.95
    sc.world = w

    # Raking warm-gold alpine sun + cool skylight fill
    sun_d = bpy.data.lights.new("AshSun", "SUN")
    sun_d.energy = 3.2
    sun_d.color = (1.0, 0.93, 0.84)
    try:
        sun_d.angle = math.radians(1.2)
    except Exception:
        pass
    sun = bpy.data.objects.new("AshSun", sun_d)
    sun.rotation_euler = (math.radians(58), math.radians(14), math.radians(-128))
    sc.collection.objects.link(sun)

    fill_d = bpy.data.lights.new("AshFill", "SUN")
    fill_d.energy = 0.75
    fill_d.color = (0.68, 0.78, 0.94)
    fill = bpy.data.objects.new("AshFill", fill_d)
    fill.rotation_euler = (math.radians(42), 0.0, math.radians(52))
    sc.collection.objects.link(fill)

    cam_d = bpy.data.cameras.new("AshCam")
    cam_d.clip_start, cam_d.clip_end = 0.5, 4000.0
    cam = bpy.data.objects.new("AshCam", cam_d)
    sc.collection.objects.link(cam)
    sc.camera = cam
    return sc, cam


def _simple_mat(name, rgba, rough=0.88):
    m = bpy.data.materials.new(name)
    try:
        m.use_nodes = True
    except Exception:
        pass
    p = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    p.inputs["Base Color"].default_value = rgba
    p.inputs["Roughness"].default_value = rough
    return m


def _put_piece(name, pos, rot_euler=(0.0, 0.0, 0.0), scale=1.0, container=None):
    sc = bpy.context.scene
    mat = (
        Matrix.Translation(Vector(pos))
        @ Euler(rot_euler, "XYZ").to_matrix().to_4x4()
        @ Matrix.Scale(scale, 4)
    )
    made = []
    for o in PIECES[name]:
        c = bpy.data.objects.new("R_" + o.name, o.data)
        c.matrix_world = mat
        sc.collection.objects.link(c)
        made.append(c)
        if container is not None:
            container.append(c)
    return mat, made


_LINK_MESH = {}


def _link_mesh():
    """One standard link mesh (long axis +X, plane XY), shared by every placed chain link in the renders."""
    if "m" not in _LINK_MESH:
        bm = bmesh.new()
        add_chain_link(bm, Vector((0, 0, 0)), Vector((1, 0, 0)), Vector((0, 1, 0)),
                       S=LINK_S, R=LINK_R, r=LINK_r, seg_arc=9, seg_str=4, seg_v=12, uvs=4.0)
        me = bpy.data.meshes.new("R_ChainLink")
        bm.to_mesh(me)
        bm.free()
        me.materials.append(MATS["Ash_Rusted_Iron"])
        me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
        _LINK_MESH["m"] = me
    return _LINK_MESH["m"]


def _place_link(center, long_axis, plane_axis, container):
    dx = Vector(long_axis).normalized()
    pl = Vector(plane_axis)
    pl = (pl - dx * pl.dot(dx)).normalized()
    dz = dx.cross(pl)
    m = Matrix((dx, pl, dz)).transposed().to_4x4()
    m.translation = Vector(center)
    o = bpy.data.objects.new("R_ChainLink", _link_mesh())
    o.matrix_world = m
    bpy.context.scene.collection.objects.link(o)
    container.append(o)


def _anchor_hook(m_anchor, toward):
    """Link that hooks the anchor ring and pulls toward `toward`: returns (centre, long axis u, plane axis w).

    The ring tube sits inside the link opening against the near-end inner surface; the link plane is
    perpendicular to the ring tangent at the contact point, so the link genuinely threads the ring.
    """
    meta = ANCHOR_META["Ash_Chain_Anchor"]
    rot = m_anchor.to_3x3()
    rc = m_anchor @ Vector(meta["Ring_Center"])
    n = (rot @ Vector(meta["Ring_Axis"])).normalized()
    u = (Vector(toward) - rc).normalized()
    dp = (u - n * u.dot(n)).normalized()
    p_r = rc + dp * meta["Ring_R"]
    centre = p_r + u * (LINK_INNER - meta["Ring_r_max"])
    tau = n.cross(dp).normalized()
    w = tau.cross(u).normalized()
    return centre, u, w


def _chain_between(s_c, a0, e_c, w_end, container, tag, d_s=None, place_end=None):
    """Interlocked links from the link at s_c (plane axis a0) to the link at e_c (plane axis w_end).

    Pitch is dist / ceil(dist / 4.5), so it never exceeds the taut 4.5 (no bar overlap), only slack.
    Each link is rolled a little more than 90 deg from the last so the end plane lines up, spread evenly.
    """
    vec = e_c - s_c
    dist = vec.length
    d = vec.normalized()
    n_int = math.ceil(dist / LINK_P)
    pitch = dist / n_int
    a0p = (a0 - d * a0.dot(d)).normalized()
    b0p = d.cross(a0p)
    wp = (w_end - d * w_end.dot(d)).normalized()
    phi = math.atan2(wp.dot(b0p), wp.dot(a0p)) % math.pi
    delta = ((phi - n_int * math.pi * 0.5 + math.pi * 0.5) % math.pi) - math.pi * 0.5
    psi = math.pi * 0.5 + delta / n_int
    for i in range(1, n_int):
        ang = i * psi
        plane = a0p * math.cos(ang) + b0p * math.sin(ang)
        _place_link(s_c + d * (i * pitch), d, plane, container)
    if place_end is not None:
        _place_link(*place_end, container)
    bend = math.degrees(math.acos(max(-1.0, min(1.0, d.dot(d_s))))) if d_s is not None else 0.0
    print(f"CHAIN_RUN {tag}: length {dist:.1f}, intervals {n_int}, pitch {pitch:.3f} (taut {LINK_P}), "
          f"twist/link {math.degrees(delta / n_int):.2f} deg, bend at stub {bend:.1f} deg", flush=True)
    return {"tag": tag, "intervals": n_int, "pitch": pitch, "bend_deg": bend}


def _stub_link(rock_matrix, stub):
    st = ANCHOR_META[stub[0]][stub[1] + "_LastLink"]
    rot = rock_matrix.to_3x3()
    return (rock_matrix @ Vector(st["center"]), (rot @ Vector(st["plane_axis"])).normalized(),
            (rot @ Vector(st["dir"])).normalized())


def _run_chain(rock_matrix, stub, m_anchor, container, tag):
    """Run from a rock stub's last link to the link hooked through an anchor ring."""
    s_c, a0, d_s = _stub_link(rock_matrix, stub)
    for _ in range(4):
        h_c, u, w = _anchor_hook(m_anchor, s_c)
    return _chain_between(s_c, a0, h_c, w, container, tag, d_s=d_s, place_end=(h_c, u, w))


def _run_stub_to_stub(m1, stub1, m2, stub2, container, tag):
    """Cross-tie between two rock stubs: the last links of both stubs are in the mesh, interlock with them."""
    s_c, a0, d1 = _stub_link(m1, stub1)
    e_c, a1, d2 = _stub_link(m2, stub2)
    out = _chain_between(s_c, a0, e_c, a1, container, tag, d_s=d1)
    vd = (e_c - s_c).normalized()
    out["bend_b_deg"] = math.degrees(math.acos(max(-1.0, min(1.0, (-vd).dot(d2)))))
    print(f"CHAIN_RUN {tag}: bend at far stub {out['bend_b_deg']:.1f} deg", flush=True)
    return out


def _yaw_toward(frm, to):
    """Yaw (about Z) that points an anchor's local -Y (out over the drop) from `frm` toward `to`."""
    return math.atan2(to.x - frm.x, -(to.y - frm.y))


def _mean_luma(path):
    im = bpy.data.images.load(str(path), check_existing=False)
    px = np.empty(len(im.pixels), dtype=np.float32)
    im.pixels.foreach_get(px)
    px = px.reshape(-1, im.channels)[:, :3]
    lum = float((0.2126 * px[:, 0] + 0.7152 * px[:, 1] + 0.0722 * px[:, 2]).mean() * 255.0)
    bpy.data.images.remove(im)
    return round(lum, 1)


def _add_scale_figure(pos, container):
    """5.5-stud hooded pilgrim silhouette + 6-stud striped scale pole (render-only, never exported)."""
    sc = bpy.context.scene
    bm = bmesh.new()
    # Cloak/legs (0..3.6), torso (3.6..4.55), head (4.55..5.50), walking staff (0..6.2)
    cyl(bm, 0, 0, 0.0, 0.72, 0.52, 3.6, seg=10)
    cyl(bm, 0, 0, 3.6, 0.62, 0.42, 0.95, seg=10)
    vs = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=0.46)["verts"]
    for v in vs:
        v.co += Vector((0.0, 0.0, 5.04))
    cyl(bm, 0.95, -0.2, 0.0, 0.08, 0.06, 6.2, seg=6)
    me = bpy.data.meshes.new("ScaleFigure")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(_simple_mat("ScaleFigureMat", (0.14, 0.16, 0.22, 1.0), 0.75))
    o = bpy.data.objects.new("ScaleFigure", me)
    o.location = Vector(pos)
    sc.collection.objects.link(o)
    container.append(o)

    # Alternating 1-stud black/ivory scale pole (0 to 6 studs) standing beside the figure
    mat_w = _simple_mat("ScaleWhite", (0.88, 0.86, 0.80, 1.0), 0.7)
    mat_k = _simple_mat("ScaleDark", (0.12, 0.12, 0.14, 1.0), 0.7)
    for z in range(6):
        bm_s = bmesh.new()
        bx(bm_s, 0, 0, z, 0.24, 0.24, 1.0, bev=0.02)
        ms = bpy.data.meshes.new(f"ScaleBar_{z}")
        bm_s.to_mesh(ms)
        bm_s.free()
        ms.materials.append(mat_w if z % 2 == 0 else mat_k)
        os_ = bpy.data.objects.new(f"ScaleBar_{z}", ms)
        os_.location = Vector(pos) + Vector((1.75, 0.0, 0.0))
        sc.collection.objects.link(os_)
        container.append(os_)


def _add_render_crag(name, pos, radii, seed, mat, container, flat_top=None, bottom=None):
    bm = bmesh.new()
    add_basalt_chunk(bm, pos, radii, seed=seed, sub=3, planes=7, flat_top=flat_top, bottom=bottom, uvs=24.0)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat)
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    container.append(o)


def run_render_stage():
    CAP.mkdir(parents=True, exist_ok=True)
    blend_path = OUT / "ashen_climb_kit.blend"
    manifest_path = OUT / "manifest.json"
    if blend_path.exists() and manifest_path.exists():
        bpy.ops.wm.open_mainfile(filepath=str(blend_path))
        loaded_m = json.loads(manifest_path.read_text(encoding="utf-8"))
        ANCHOR_META.clear()
        ANCHOR_META.update(loaded_m.get("anchors", {}))
        PIECES.clear()
        for pname in loaded_m["pieces"]:
            PIECES[pname] = [o for o in bpy.data.objects if o.name.startswith(pname + "__")]
        MATS.clear()
        for m in bpy.data.materials:
            MATS[m.name] = m
    else:
        run_glb_stage()

    # Hide canonical origin pieces during staged renders
    all_orig = [o for objs in PIECES.values() for o in objs]
    for o in all_orig:
        o.hide_render = True
        o.hide_viewport = True

    sc, cam = _setup_alpine_scene()
    slate_mat = _simple_mat("AlpineSlate", (0.20, 0.21, 0.23, 1.0), 0.90)
    snow_mat = _simple_mat("AlpineSnowSlate", (0.44, 0.46, 0.49, 1.0), 0.84)

    # ------------------------------------------------------------------ Render 1: ashen_climb_shelter_guard.png
    scene1 = []
    # Sloped alpine terrace ground plane (slight 10 deg tilt to prove foundation skirts seat cleanly!)
    bm_g = bmesh.new()
    bmesh.ops.create_grid(bm_g, x_segments=24, y_segments=24, size=140.0)
    for v in bm_g.verts:
        v.co.z = 0.08 * v.co.y + 0.65 * noise.noise(v.co * 0.06)
        if abs(v.co.x) < 28 and abs(v.co.y) < 16:
            v.co.z *= 0.35
    me_g = bpy.data.meshes.new("SlopeGround")
    bm_g.to_mesh(me_g)
    bm_g.free()
    me_g.materials.append(slate_mat)
    og = bpy.data.objects.new("SlopeGround", me_g)
    sc.collection.objects.link(og)
    scene1.append(og)

    # Background alpine cliff silhouette behind the shelter & guard post
    _add_render_crag("BgCliff1", (-48, 52, 16), (34, 22, 34), 951, slate_mat, scene1, bottom=-12)
    _add_render_crag("BgCliff2", (42, 62, 22), (38, 24, 40), 952, snow_mat, scene1, bottom=-12)

    _put_piece("Ash_Pilgrim_Shelter", (-14.5, 2.0, 0.1), (0, 0, math.radians(14)), container=scene1)
    _put_piece("Ash_Guard_Post", (15.5, 3.5, 0.1), (0, 0, math.radians(-18)), container=scene1)
    _put_piece("Ash_Broken_Landing", (2.0, 26.0, 1.5), (0, 0, math.radians(-24)), container=scene1)
    _add_scale_figure((0.5, -8.5, -0.2), scene1)

    shoot(
        sc, cam,
        eye=Vector((0.0, -34.0, 5.5)),
        target=Vector((0.5, 2.0, 8.8)),
        lens=26.0,
        path=CAP / "ashen_climb_shelter_guard.png",
        res=(1440, 960),
    )
    for o in scene1:
        bpy.data.objects.remove(o)

    # ------------------------------------------------------------------ Render 2 & 3: Chasm Hero + 300-stud Distance
    scene2 = []
    # Build East Thousand Steps Chasm terrain ledges matching plan drop heights (West rim z=0, East spur z=-88, SouthLow z=-234)
    # West Rim overlook shelf around (0, 0, 0)
    _add_render_crag("Chasm_WestRim", (-26, 26, -38), (54, 48, 42), 961, slate_mat, scene2, flat_top=0.4, bottom=-260)
    _add_render_crag("Chasm_WestShoulder", (-64, 4, -56), (44, 44, 44), 962, snow_mat, scene2, flat_top=-14.0, bottom=-260)
    # Opposing East Spur around (+137, -56, -88)
    _add_render_crag("Chasm_EastSpur", (156, -54, -124), (48, 44, 52), 963, slate_mat, scene2, flat_top=-68.0, bottom=-260)
    _add_render_crag("Chasm_EastWall", (188, -110, -142), (56, 62, 74), 964, snow_mat, scene2, bottom=-260)
    # Lower South Buttress around (+47, -273, -233.6) & deep chasm floor
    _add_render_crag("Chasm_SouthButtress", (48, -280, -252), (44, 40, 36), 965, slate_mat, scene2, flat_top=-226.0, bottom=-320)
    _add_render_crag("Chasm_Floor", (45, -185, -285), (190, 190, 28), 966, slate_mat, scene2, bottom=-340)

    # Place exact East Thousand Steps Chasm hero composition (local origin = West Rim Anchor at (-7092, 1530.9, -7868))
    # Anchors turn their ring axis across the pull (local -Y faces the rock) so each chain threads its ring cleanly.
    pos_aw = Vector((0.0, 0.0, 0.0))
    pos_ae = Vector((134.0, -56.0, -70.0))
    pos_as = Vector((47.0, -252.0, -228.0))
    pos_ra = Vector((40.0, -126.0, -34.0))
    pos_rb = Vector((102.0, -138.0, -58.0))
    m_aw, _ = _put_piece("Ash_Chain_Anchor", pos_aw, (0, 0, _yaw_toward(pos_aw, pos_ra)), container=scene2)
    m_ae, _ = _put_piece("Ash_Chain_Anchor", pos_ae, (0, 0, _yaw_toward(pos_ae, pos_rb)), container=scene2)
    m_as, _ = _put_piece("Ash_Chain_Anchor", pos_as, (0, 0, _yaw_toward(pos_as, pos_ra)), container=scene2)
    m_ra, _ = _put_piece("Ash_Chained_Rock_A", pos_ra, (0, 0, math.radians(RA_YAW)), container=scene2)
    m_rb, _ = _put_piece("Ash_Chained_Rock_B", pos_rb, (0, 0, math.radians(RB_YAW)), container=scene2)

    # Context pilgrimage pieces on the chasm overlook rim
    _put_piece("Ash_Broken_Landing", (-30.0, -26.0, -14.0), (0, 0, math.radians(-24)), container=scene2)
    _put_piece("Ash_Pilgrim_Shelter", (-44.0, 16.0, 0.2), (0, 0, math.radians(-52)), container=scene2)
    _put_piece("Ash_Guard_Post", (-24.0, 34.0, 0.2), (0, 0, math.radians(-28)), container=scene2)
    _add_scale_figure((-10.5, 11.5, 0.2), scene2)

    # Four interlocked runs, every link the kit standard: rock stub last link -> link hooked through the ring.
    runs = [
        _run_chain(m_ra, ("Ash_Chained_Rock_A", "Anchor_NW_Upper"), m_aw, scene2, "West anchor - Rock A"),
        _run_chain(m_rb, ("Ash_Chained_Rock_B", "Anchor_NE_Upper"), m_ae, scene2, "Rock B - East anchor"),
        _run_chain(m_ra, ("Ash_Chained_Rock_A", "Anchor_S_Keel"), m_as, scene2, "Rock A - South anchor"),
        _run_stub_to_stub(m_ra, ("Ash_Chained_Rock_A", "Anchor_E_Cross"), m_rb, ("Ash_Chained_Rock_B", "Anchor_W_Cross"),
                          scene2, "Rock A - Rock B cross-tie"),
    ]

    lums = {}

    bg_node = next(n for n in sc.world.node_tree.nodes if n.type == "BACKGROUND")

    def _shot(name, sky=0.95, **kw):
        # close-ups of dark rusted iron get a brighter sky so the frame mean stays in the 90-150 day range
        bg_node.inputs["Strength"].default_value = sky
        path = CAP / name
        shoot(sc, cam, path=path, **kw)
        lums[name] = _mean_luma(path)
        bg_node.inputs["Strength"].default_value = 0.95

    # Render 2: Hero chained-rock set at player eye height (camera ~5.5 studs above West Rim ledge looking across chasm)
    _shot("ashen_climb_hero_chain.png", eye=Vector((-22.0, 22.0, 5.5)), target=Vector((58.0, -108.0, -44.0)),
          lens=26.0, res=(1600, 1000))

    # Render 3: 300-stud distance read of the full set (Roblox 70 deg vertical FOV on 1920x1080)
    set_target = Vector((36.0, -86.0, -42.0))
    dist_dir = Vector((0.86, -0.30, 0.10)).normalized()  # from the east spur side, set seen against the west rim
    _shot("ashen_climb_distance_300.png", eye=set_target + dist_dir * 300.0, target=set_target,
          lens=12.0 / math.tan(math.radians(35.0)), res=(1920, 1080), vert=True)

    # Render 4: 150-stud read, Rock A and the West anchor together over the drop (same 70 deg vertical FOV)
    mid = (pos_aw + pos_ra) * 0.5
    side = Vector((pos_ra.y - pos_aw.y, -(pos_ra.x - pos_aw.x), 0.0)).normalized()  # perpendicular to the chain
    side = side if side.dot(Vector((-1, 0, 0))) > 0 else -side
    _shot("ashen_climb_chain_150.png", eye=mid + side * 150.0 + Vector((0, 0, C150_LIFT)),
          target=mid + Vector((0, 0, C150_AIM)), lens=12.0 / math.tan(math.radians(35.0)),
          res=(1920, 1080), vert=True)

    # Renders 5 and 6: close views of the two kinds of chain end
    st = ANCHOR_META["Ash_Chained_Rock_A"]["Anchor_NW_Upper_LastLink"]
    s_c = m_ra @ Vector(st["center"])
    away = (m_ra.to_3x3() @ Vector(st["dir"])).normalized()
    pin_w = s_c - away * (LINK_INNER - PIN_R + LINK_P)      # clevis pin of this 2-link stub
    side_v = away.cross(Vector((0, 0, 1))).normalized()
    _shot("ashen_climb_chain_end_rock.png", sky=2.1, eye=pin_w + away * 9.0 + side_v * 15.0 + Vector((0, 0, 7)),
          target=pin_w + away * 3.5, lens=40.0, res=(1400, 900))
    h_c, u_h, w_h = _anchor_hook(m_aw, s_c)
    rc_w = m_aw @ Vector(ANCHOR_META["Ash_Chain_Anchor"]["Ring_Center"])
    _shot("ashen_climb_chain_end_anchor.png", sky=2.1, eye=rc_w + m_aw.to_3x3() @ Vector((13.0, -9.0, 5.0)),
          target=rc_w + m_aw.to_3x3() @ Vector((0.0, -4.0, 0.0)), lens=40.0, res=(1400, 900))
    c1, _a, _d = _stub_link(m_ra, ("Ash_Chained_Rock_A", "Anchor_E_Cross"))
    c2, _a, _d = _stub_link(m_rb, ("Ash_Chained_Rock_B", "Anchor_W_Cross"))
    mid_t = (c1 + c2) * 0.5
    _shot("ashen_climb_chain_crosstie.png", sky=2.1, eye=mid_t + Vector((-4.0, -34.0, 8.0)), target=mid_t, lens=40.0,
          res=(1400, 900))
    for o in scene2:
        bpy.data.objects.remove(o)

    print("ASH_CLIMB_LUMA", json.dumps(lums), flush=True)
    print("ASH_CLIMB_RENDER_OK", json.dumps([str(CAP / n) for n in lums]), flush=True)


def main():
    if STAGE == "glb":
        run_glb_stage()
    elif STAGE == "render":
        run_render_stage()
    else:
        run_glb_stage()
        run_render_stage()


main()
