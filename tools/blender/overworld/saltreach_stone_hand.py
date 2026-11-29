"""Saltreach Giant Stone Hand hero landmark (headless Blender procedural generator, pass 3).

Run from repo root:
  "/c/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --factory-startup --python tools/blender/overworld/saltreach_stone_hand.py -- work/win-122/stone_hand

Units: 1 BU = 1 stud. Pivot at ground centre (X=0, Y=0, Z=0 at the salt crust; the buried forearm
continues below Z=0). The palm faces Blender -Y (glTF +Z). Blender +Z is up (glTF +Y after export).
Right hand: thumb on +X, pinky on -X, ring finger snapped at the middle knuckle, its fallen piece on the sand.

The statue is built in design units around a wrist pivot, posed (hand tipped back, slight ulnar lean)
and scaled by SCALE. Every stone sub-mesh shares one 2048 atlas baked from world position, so sandstone
strata stay level on every face, and desert varnish, salt efflorescence and crease occlusion sit where
they would on the real block.

Sub-meshes (each < 18000 tris):
  Saltreach_Stone_Hand__Hand_Palm     palm, knuckle ridge, thenar/hypothenar, creases   (Hand_Sandstone)
  Saltreach_Stone_Hand__Hand_Fingers  index, middle, ring stump, pinky                    (Hand_Sandstone)
  Saltreach_Stone_Hand__Hand_Thumb    thumb                                               (Hand_Sandstone)
  Saltreach_Stone_Hand__Hand_Wrist    forearm and wheel-emblem bracelet                   (Hand_Sandstone)
  Saltreach_Stone_Hand__Finger_Rubble fallen ring-finger piece and spalls                 (Hand_Sandstone)
  Saltreach_Stone_Hand__Hand_Salt     wind-drifted salt bank and crevice crusts           (Hand_SaltCrust)
"""
import json
import math
import struct
import sys
import traceback
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector, noise
from mathutils.bvhtree import BVHTree

HERE = Path(__file__).resolve()
ROOT = HERE.parents[3]
_cli = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
TARGET_OUT = Path(_cli[0] if _cli else ROOT / "work/win-122/stone_hand").resolve()

# Exec slice_kit.py helpers without running its main(); immediately override OUT and CAP.
_slice_src = (HERE.parent / "slice_kit.py").read_text(encoding="utf-8")
exec(compile(_slice_src.rsplit("\nmain()", 1)[0], "slice_kit.py", "exec"), globals())

OUT = TARGET_OUT
CAP = TARGET_OUT
TAU = 2.0 * math.pi
TEX_SIZE = 2048
GLB_BYTE_CAP = 20_000_000
PIECE = "Saltreach_Stone_Hand"

# ------------------------------------------------------------------------------------------ pose & scale
SCALE = 1.04                       # design units -> studs
Z_W = 9.5                          # wrist pivot height (design units)
HAND_TILT = math.radians(11.0)     # hand tips back so the palm faces forward and a little skyward
HAND_LEAN = math.radians(-4.0)     # slight lean toward the pinky side
WIND_FROM = Vector((-0.87, 0.50, 0.0)).normalized()  # prevailing wind arrives from the ulnar, rear quarter


def _smoothstep(e0, e1, x):
    t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
    return t * t * (3.0 - 2.0 * t)


def _np_smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def _gauss(x, mu, sig):
    d = (x - mu) / sig
    return math.exp(-0.5 * d * d)


def _g2(x, z, cx, cz, sx, sz):
    dx = (x - cx) / sx
    dz = (z - cz) / sz
    return math.exp(-0.5 * (dx * dx + dz * dz))


def _wrap_angle(a):
    return (a + math.pi) % TAU - math.pi


def _spow(v, e):
    return math.copysign(abs(v) ** e, v)


def _pose_raw(p):
    w = _smoothstep(Z_W - 0.5, Z_W + 3.5, p.z)
    if w <= 0.0:
        return p.copy()
    piv = Vector((0.0, 0.0, Z_W))
    rot = Matrix.Rotation(-HAND_TILT * w, 3, "X") @ Matrix.Rotation(HAND_LEAN * w, 3, "Y")
    return piv + rot @ (p - piv)


def pose(p):
    return _pose_raw(p) * SCALE


def pose_dir(p, v):
    return (_pose_raw(p + v * 0.01) - _pose_raw(p)).normalized()


def _chip(p, o, n, k):
    """Conchoidal spall: push points above a shallow paraboloid (axis n through o) onto it.
    Bounded by construction, so it leaves a clean dished fracture facet and never a tear."""
    rel = p - o
    h = rel.dot(n)
    if h <= 0.0:
        return p, 0.0
    t2 = rel.length_squared - h * h
    excess = h - k * t2
    if excess <= 0.0:
        return p, 0.0
    return p - n * excess, excess


def _poly_prep(pts):
    segs = []
    tot = 0.0
    for (x0, z0), (x1, z1) in zip(pts[:-1], pts[1:]):
        ln = math.hypot(x1 - x0, z1 - z0)
        segs.append((x0, z0, x1, z1, ln, tot))
        tot += ln
    return segs, tot


def _poly_dist(x, z, prep):
    segs, tot = prep
    best = 1e9
    best_u = 0.0
    for x0, z0, x1, z1, ln, acc in segs:
        dx, dz = x1 - x0, z1 - z0
        t = max(0.0, min(1.0, ((x - x0) * dx + (z - z0) * dz) / max(ln * ln, 1e-9)))
        d = math.hypot(x - (x0 + dx * t), z - (z0 + dz * t))
        if d < best:
            best = d
            best_u = (acc + t * ln) / tot
    return best, best_u


# ------------------------------------------------------------------------------------------ texture saving & PBR materials
def _save_image_encoded(name, arr, fmt="JPEG", quality=90, non_color=False, keep_on_disk=True):
    """Save float array [0..1] to OUT/maps/ in PNG or JPEG and return a packed Blender image
    whose packed bytes match the exact on-disk encoding (so glTF AUTO embeds JPEG/PNG faithfully)."""
    nv, nu = arr.shape[:2]
    if arr.ndim == 2:
        arr = np.repeat(arr[..., None], 3, 2)
    ext = "png" if fmt == "PNG" else "jpg"
    out_path = OUT / "maps" / f"{name}.{ext}"
    alt_path = OUT / "maps" / f"{name}.{'jpg' if ext == 'png' else 'png'}"
    if alt_path.exists():
        alt_path.unlink()

    tmp_im = bpy.data.images.new(f"__tmp_{name}", nu, nv, alpha=False, is_data=non_color)
    rgba = np.concatenate([np.clip(arr, 0.0, 1.0), np.ones((nv, nu, 1), dtype=np.float32)], axis=2)
    tmp_im.pixels.foreach_set(rgba.astype(np.float32).ravel())

    sc = bpy.context.scene
    prev = (sc.render.image_settings.file_format, sc.render.image_settings.quality, sc.render.image_settings.color_mode)
    sc.render.image_settings.file_format = fmt
    sc.render.image_settings.color_mode = "RGB"
    if fmt == "JPEG":
        sc.render.image_settings.quality = int(quality)
    tmp_im.filepath_raw = str(out_path)
    tmp_im.file_format = fmt
    tmp_im.save(quality=int(quality)) if fmt == "JPEG" else tmp_im.save()
    bpy.data.images.remove(tmp_im)
    sc.render.image_settings.file_format, sc.render.image_settings.quality, sc.render.image_settings.color_mode = prev

    loaded = bpy.data.images.load(str(out_path), check_existing=False)
    loaded.name = name
    loaded.colorspace_settings.name = "Non-Color" if non_color else "sRGB"
    loaded.pack()
    if not keep_on_disk and out_path.exists():
        out_path.unlink()
    return loaded


def _build_pbr_mat(name, col_im, orm_im, norm_im, normal_strength=1.0):
    """glTF-clean Principled material: Color, packed ORM (G=Roughness, B=Metallic=0), Normal."""
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    try:
        m.use_nodes = True
    except Exception:
        pass
    m.use_backface_culling = True
    nt = m.node_tree
    for n in list(nt.nodes):
        if n.type not in ("BSDF_PRINCIPLED", "OUTPUT_MATERIAL"):
            nt.nodes.remove(n)
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")

    t_col = nt.nodes.new("ShaderNodeTexImage")
    t_col.image = col_im
    nt.links.new(t_col.outputs["Color"], bsdf.inputs["Base Color"])

    t_orm = nt.nodes.new("ShaderNodeTexImage")
    t_orm.image = orm_im
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(t_orm.outputs["Color"], sep.inputs["Color"])
    nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
    nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])

    t_nrm = nt.nodes.new("ShaderNodeTexImage")
    t_nrm.image = norm_im
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nm.inputs["Strength"].default_value = normal_strength
    nt.links.new(t_nrm.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])

    MATS[name] = m
    return m, t_nrm


def build_saltcrust_mat():
    """Hand_SaltCrust: wind-drifted evaporite crust with soft aeolian ripples and fine crystal glints.
    Tiled; the salt bank carries planar top-down UVs."""
    n = TEX_SIZE
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    u = xx / n
    v = yy / n

    drift_broad = field(n, 1.85, 621).astype(np.float32)
    ripple_a = field(n, 1.35, 622, stretch=8.5).astype(np.float32)
    ripple_b = field(n, 1.10, 623, stretch=15.0).astype(np.float32)
    cryst_fine = field(n, 0.16, 624).astype(np.float32)
    cryst_micro = field(n, 0.05, 625).astype(np.float32)
    dust_n = field(n, 1.65, 626, stretch=4.0).astype(np.float32)

    w_phase = v * 7.0 + 0.08 * drift_broad + 0.03 * np.sin(TAU * u * 2.0)
    soft_ridge = (
        0.48 * np.sin(TAU * w_phase)
        + 0.24 * np.sin(TAU * (v * 17.0 - 0.06 * drift_broad + 0.25))
        + 0.34 * np.tanh(ripple_a * 0.70)
        + 0.18 * np.tanh(ripple_b * 0.65)
    )
    ridge_t = np.clip(0.5 + 0.30 * soft_ridge, 0.0, 1.0)
    sparkle_hi = np.clip((cryst_micro - 1.45) * 1.4, 0.0, 1.0)
    sparkle_lo = np.clip((-cryst_micro - 1.55) * 1.2, 0.0, 1.0)

    salt_bright = np.array([0.94, 0.93, 0.90], dtype=np.float32)
    salt_mid = np.array([0.85, 0.85, 0.83], dtype=np.float32)
    salt_cool = np.array([0.74, 0.78, 0.83], dtype=np.float32)
    sand_dust = np.array([0.80, 0.73, 0.62], dtype=np.float32)

    col = salt_mid * (1.0 - ridge_t[..., None]) + salt_bright * ridge_t[..., None]
    hollow_m = np.clip((0.46 - ridge_t) * 1.15 + 0.12 * np.tanh(drift_broad * 0.6), 0.0, 0.38)[..., None]
    col = col * (1.0 - hollow_m) + salt_cool * hollow_m
    dust_m = np.clip((dust_n - 1.05) * 0.55, 0.0, 0.24)[..., None]
    col = col * (1.0 - dust_m) + sand_dust * dust_m
    col = np.clip(col + 0.055 * sparkle_hi[..., None] - 0.045 * sparkle_lo[..., None] + 0.020 * cryst_fine[..., None], 0.0, 1.0)

    h = (0.52 + 0.095 * soft_ridge + 0.045 * drift_broad + 0.036 * cryst_fine + 0.028 * sparkle_hi - 0.020 * sparkle_lo).astype(np.float32)
    rough = 0.54 - 0.09 * sparkle_hi + 0.05 * hollow_m[..., 0] + 0.03 * dust_m[..., 0] - 0.025 * np.clip(cryst_fine, -1.0, 1.0)
    rough = np.clip(rough, 0.42, 0.64).astype(np.float32)
    norm_arr = nmap(h, 4.6).astype(np.float32)

    col_im = _save_image_encoded("Hand_SaltCrust_Color", col, fmt="JPEG", quality=90)
    _save_image_encoded("Hand_SaltCrust_Roughness", rough, fmt="JPEG", quality=90, non_color=True)
    orm_arr = np.dstack([np.zeros_like(rough), rough, np.zeros_like(rough)])
    orm_im = _save_image_encoded("Hand_SaltCrust_ORM", orm_arr, fmt="JPEG", quality=90, non_color=True, keep_on_disk=False)
    nrm_im = _save_image_encoded("Hand_SaltCrust_Normal", norm_arr, fmt="JPEG", quality=95, non_color=True)
    mat, nrm_node = _build_pbr_mat("Hand_SaltCrust", col_im, orm_im, nrm_im, normal_strength=0.95)
    return mat, nrm_node, norm_arr


# ------------------------------------------------------------------------------------------ palm & forearm anatomy
PK_Z = [-3.0, 0.0, 3.0, 5.5, 7.5, 8.5, 9.5, 11.0, 13.0, 16.0, 19.0, 22.0, 24.5, 26.2, 28.0]
PK_A = [6.9, 6.7, 6.4, 6.15, 6.0, 6.0, 6.25, 7.1, 8.3, 9.0, 9.2, 9.2, 9.05, 8.85, 8.6]
PK_BD = [5.0, 4.8, 4.55, 4.3, 4.1, 4.0, 3.85, 3.55, 3.3, 3.1, 2.95, 2.8, 2.7, 2.6, 2.6]
PK_BP = [5.0, 4.8, 4.55, 4.3, 4.1, 4.0, 3.8, 3.45, 3.25, 3.1, 2.9, 2.6, 2.35, 2.2, 2.2]
PK_N = [2.0, 2.0, 2.0, 2.0, 2.0, 2.0, 2.12, 2.4, 2.65, 2.8, 2.85, 2.85, 2.85, 2.85, 2.85]

KN_X = [-9.5, -5.6, -1.95, 1.95, 5.8, 9.5]          # knuckle arc: middle highest, pinky lowest
KN_Z = [22.6, 25.0, 26.7, 27.2, 26.4, 24.4]
Z_TOP_MID = 27.2
CLOSE0, CLOSE1 = 26.2, 28.0
FINGER_X = {"index": 6.25, "middle": 2.1, "ring": -2.15, "pinky": -6.35}
WEB_X = tuple((a + b) * 0.5 for a, b in zip(list(FINGER_X.values())[:-1], list(FINGER_X.values())[1:]))


def palm_keys(zl):
    return (float(np.interp(zl, PK_Z, PK_A)), float(np.interp(zl, PK_Z, PK_BD)),
            float(np.interp(zl, PK_Z, PK_BP)), float(np.interp(zl, PK_Z, PK_N)))


def ztop(x):
    return float(np.interp(x, KN_X, KN_Z))


def ztop_web(x):
    return ztop(x) - sum(0.6 * math.exp(-((x - xw) / 0.85) ** 2) for xw in WEB_X)


# Carved palm lines in (x, z): life line around the thenar, head line, heart line, wrist bracelets, fate line
_CREASES = [
    (_poly_prep([(7.6, 19.2), (5.2, 18.0), (3.3, 16.0), (2.3, 13.6), (1.9, 11.6), (1.6, 10.3)]), 0.36),
    (_poly_prep([(7.4, 19.4), (4.5, 18.9), (1.0, 18.3), (-2.5, 17.5), (-5.5, 16.6)]), 0.30),
    (_poly_prep([(-8.6, 21.0), (-5.5, 21.4), (-2.5, 22.0), (0.5, 22.6), (2.8, 23.6), (3.7, 24.4)]), 0.32),
    (_poly_prep([(-4.2, 10.3), (0.0, 10.05), (4.2, 10.4)]), 0.22),
    (_poly_prep([(-3.8, 9.45), (0.0, 9.25), (3.8, 9.55)]), 0.14),
    (_poly_prep([(0.3, 11.6), (0.05, 15.5), (-0.4, 19.6)]), 0.13),
]
_TENDONS = [_poly_prep([(0.35 * xf, 11.5), (0.95 * xf, ztop(xf) - 1.9)]) for xf in FINGER_X.values()]


def palm_point_raw(zl, phi):
    a, bd, bp, n = palm_keys(zl)
    c, s = math.cos(phi), math.sin(phi)
    ex = 2.0 / n
    xb = a * _spow(c, ex)
    yb = (bd if s >= 0.0 else bp) * _spow(s, ex)
    if zl > CLOSE0:  # round the top over into a ridge that the finger roots rise out of
        u = (zl - CLOSE0) / (CLOSE1 - CLOSE0)
        yb *= max(math.sqrt(max(0.0, 1.0 - u * u)), 0.05)
        xb *= 1.0 - 0.16 * u * u
    z = zl + _smoothstep(19.5, Z_TOP_MID, zl) * (ztop_web(xb) - Z_TOP_MID)
    x = xb

    wp = _smoothstep(0.30, -0.45, s)
    wd = _smoothstep(-0.30, 0.45, s)
    wpr = _smoothstep(0.55, -0.20, s)  # palmar plus wrap round the borders
    d = 0.0
    # palmar mounds
    d += 2.1 * _g2(x, z, 5.4, 13.8, 2.5, 3.4) * wpr                # thenar
    d += 1.3 * _g2(x, z, -6.3, 15.0, 2.2, 4.4) * wpr               # hypothenar
    for xf in FINGER_X.values():
        d += 0.5 * _g2(x, z, xf, ztop(xf) - 2.3, 1.3, 1.1) * wp    # pads under each finger
    d -= 0.55 * _g2(x, z, -0.3, 17.5, 3.0, 3.2) * wp               # cupped centre
    if wp > 0.0:
        for prep, depth in _CREASES:
            dist, u = _poly_dist(x, z, prep)
            if dist < 1.5:
                d -= 1.45 * depth * math.exp(-((dist / 0.42) ** 2)) * math.sin(math.pi * u) ** 0.5 * wp
    # dorsal: knuckle heads, extensor tendons, first dorsal interosseous, ulnar styloid
    if wd > 0.0:
        for xf in FINGER_X.values():
            d += 0.80 * _g2(x, z, xf, ztop(xf) - 1.0, 1.2, 1.3) * wd
        for prep in _TENDONS:
            dist, u = _poly_dist(x, z, prep)
            if dist < 1.4:
                d += 0.32 * math.exp(-((dist / 0.48) ** 2)) * math.sin(math.pi * u) ** 0.7 * wd
        d += 0.45 * _g2(x, z, -5.8, 9.6, 1.0, 1.0) * _smoothstep(0.2, -0.6, c) * wd
    d += 0.45 * _g2(x, z, 8.4, 19.5, 1.6, 2.6) * _smoothstep(-0.2, 0.5, c) * _smoothstep(-0.4, 0.3, s)
    # wind-scoured flutes on the windward faces below the knuckles
    face = c * WIND_FROM.x + s * WIND_FROM.y
    wf = _smoothstep(0.25, 0.75, face) * (1.0 - _smoothstep(16.0, 22.0, z))
    if wf > 0.0:
        ph = ((z + 0.12 * x) / 1.7) % 1.0
        d -= 0.12 * wf * math.exp(-(((ph - 0.5) / 0.16) ** 2)) * (0.6 + 0.4 * noise.noise(Vector((x * 0.2, z * 0.05, 3.1))))
    return Vector((xb + c * d, yb + s * d, z))


def _palm_chip_specs():
    raw = [  # (zl, phi, normal, depth, k): a few clean spall facets, not tears
        (18.5, math.pi, (-0.9, -0.2, 0.38), 0.62, 0.06),     # ulnar border, mid palm
        (23.2, 0.42, (0.75, 0.55, 0.35), 0.45, 0.08),        # dorsal shoulder above the index knuckle
        (10.6, -2.25, (-0.5, -0.8, -0.3), 0.42, 0.09),       # palmar-ulnar wrist edge
        (2.2, 2.6, (-0.7, 0.7, 0.1), 0.50, 0.05),            # forearm, windward
    ]
    out = []
    for zl, phi, n, depth, k in raw:
        p0 = palm_point_raw(zl, phi)
        nn = Vector(n).normalized()
        out.append((p0 - nn * depth, nn, k))
    return out


PALM_CHIPS = []


def palm_point(zl, phi):
    p = palm_point_raw(zl, phi)
    fresh = 0.0
    for o, n, k in PALM_CHIPS:
        p, ex = _chip(p, o, n, k)
        fresh = max(fresh, 0.35 * _smoothstep(0.02, 0.14, ex))
    return p, fresh


def _fresh_layer(bm):
    return bm.verts.layers.float.get("fresh") or bm.verts.layers.float.new("fresh")


def _loft(bm, rings):
    n = len(rings[0])
    for r0, r1 in zip(rings[:-1], rings[1:]):
        for k in range(n):
            k2 = (k + 1) % n
            bm.faces.new((r0[k], r0[k2], r1[k2], r1[k]))


def _fan(bm, ring, apex, flip=False):
    n = len(ring)
    for k in range(n):
        k2 = (k + 1) % n
        bm.faces.new((ring[k2], ring[k], apex) if flip else (ring[k], ring[k2], apex))


def build_palm(bm, n_circ=128):
    fl = _fresh_layer(bm)
    zs = (list(np.arange(6.5, 9.0, 0.5)) + list(np.arange(9.0, 24.6, 0.33))
          + list(np.arange(24.6, 26.2, 0.3)) + [26.2, 26.75, 27.2, 27.55, 27.8, 27.95])
    rings = []
    for zl in zs:
        ring = []
        for k in range(n_circ):
            p, fr = palm_point(float(zl), TAU * k / n_circ)
            v = bm.verts.new(p)
            v[fl] = fr
            ring.append(v)
        rings.append(ring)
    _loft(bm, rings)
    # Close the flattened top ring as a ridge strip (dorsal edge stitched to its palmar mirror).
    # A central fan here folds over the web saddles and its culled backfaces read as slits.
    r = rings[-1]
    n = len(r)
    for k in range(n // 2):
        a0, a1, b1, b0 = r[k], r[k + 1], r[n - k - 1], r[(n - k) % n]
        if k == 0:
            bm.faces.new((a0, a1, b1))
        elif k == n // 2 - 1:
            bm.faces.new((a0, a1, b0))
        else:
            bm.faces.new((a0, a1, b1, b0))


def build_forearm(bm, n_circ=96):
    fl = _fresh_layer(bm)
    zs = [-3.0, -2.0, -1.0, 0.0, 0.7, 1.4, 2.1, 2.8, 3.5, 4.2, 4.9, 5.6, 6.5]
    rings = []
    for zl in zs:
        ring = []
        for k in range(n_circ):
            p, fr = palm_point(zl, TAU * k / n_circ)
            v = bm.verts.new(p)
            v[fl] = fr
            ring.append(v)
        rings.append(ring)
    _loft(bm, rings)
    _fan(bm, rings[0], bm.verts.new(Vector((0.0, 0.0, -3.0))), flip=True)


# ------------------------------------------------------------------------------------------ wheel-emblem wrist bracelet
BR_PROFILE = [(4.6, -0.15), (4.8, 0.58), (5.27, 0.62), (5.47, 0.24), (6.5, 0.24),
              (7.53, 0.24), (7.73, 0.62), (8.2, 0.58), (8.4, -0.15)]
BR_ERODE = math.atan2(WIND_FROM.y, WIND_FROM.x)


def _bracelet_xy(z, a_ang, off):
    a, bd, bp, _n = palm_keys(z)
    c, s = math.cos(a_ang), math.sin(a_ang)
    return c * (a + off), s * ((bd if s >= 0 else bp) + off)


def _add_prism_box(bm, center, ax_t, ax_z, ax_n, wt, wz, dn, bev_front=0.06):
    ht, hz = wt * 0.5, wz * 0.5
    ht_f, hz_f = max(0.02, ht - bev_front), max(0.02, hz - bev_front)
    b = [bm.verts.new(center + ax_t * sx * ht + ax_z * sz * hz - ax_n * 0.18) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    f = [bm.verts.new(center + ax_t * sx * ht_f + ax_z * sz * hz_f + ax_n * dn) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    bm.faces.new((f[0], f[1], f[2], f[3]))
    bm.faces.new((b[0], b[1], f[1], f[0]))
    bm.faces.new((b[1], b[2], f[2], f[1]))
    bm.faces.new((b[2], b[3], f[3], f[2]))
    bm.faces.new((b[3], b[0], f[0], f[3]))


def _add_wheel_medallion(bm, center, ax_t, ax_z, ax_n, r_outer, depth, eroded=0.0):
    """Carved 12-sided wheel: bevelled rim, recessed six-spoke field, axle boss. Spalled when eroded."""
    n_seg = 12
    r_inner, r_hub = r_outer * 0.62, r_outer * 0.27
    d_rim = depth * (1.0 - 0.55 * eroded)
    d_back = -0.16
    ob, of, inf, ib = [], [], [], []
    for k in range(n_seg):
        ang = TAU * k / n_seg
        ca, sa = math.cos(ang), math.sin(ang)
        loc_d = max(0.06, d_rim * (1.0 - 0.85 * eroded)) if (eroded > 0.35 and 0.3 < ang < 2.2) else d_rim
        ob.append(bm.verts.new(center + ax_t * (ca * r_outer) + ax_z * (sa * r_outer) + ax_n * d_back))
        of.append(bm.verts.new(center + ax_t * (ca * r_outer * 0.95) + ax_z * (sa * r_outer * 0.95) + ax_n * loc_d))
        inf.append(bm.verts.new(center + ax_t * (ca * r_inner * 1.05) + ax_z * (sa * r_inner * 1.05) + ax_n * loc_d))
        ib.append(bm.verts.new(center + ax_t * (ca * r_inner) + ax_z * (sa * r_inner) + ax_n * (d_back + 0.14)))
    for k in range(n_seg):
        k2 = (k + 1) % n_seg
        bm.faces.new((ob[k], ob[k2], of[k2], of[k]))
        bm.faces.new((of[k], of[k2], inf[k2], inf[k]))
        bm.faces.new((inf[k], inf[k2], ib[k2], ib[k]))
    hb_b, hb_f = [], []
    for k in range(8):
        ang = TAU * k / 8
        ca, sa = math.cos(ang), math.sin(ang)
        hb_b.append(bm.verts.new(center + ax_t * (ca * r_hub) + ax_z * (sa * r_hub) + ax_n * (d_back + 0.12)))
        hb_f.append(bm.verts.new(center + ax_t * (ca * r_hub * 0.86) + ax_z * (sa * r_hub * 0.86) + ax_n * d_rim * 0.92))
    for k in range(8):
        k2 = (k + 1) % 8
        bm.faces.new((hb_b[k], hb_b[k2], hb_f[k2], hb_f[k]))
    _fan(bm, hb_f, bm.verts.new(center + ax_n * (d_rim * 0.92 + 0.04)))
    for si in range(6):
        if eroded > 0.55 and si in (1, 2):
            continue
        ang = TAU * si / 6.0 + math.pi / 6.0
        dir_r = (ax_t * math.cos(ang) + ax_z * math.sin(ang)).normalized()
        dir_p = (-ax_t * math.sin(ang) + ax_z * math.cos(ang)).normalized()
        spoke_c = center + dir_r * ((r_hub * 0.85 + r_inner * 1.05) * 0.5)
        _add_prism_box(bm, spoke_c, dir_r, dir_p, ax_n, r_inner * 1.05 - r_hub * 0.85, r_outer * 0.15, d_rim * 0.62, bev_front=0.02)


def build_wrist_bracelet(bm, n_circ=96):
    """Carved stone cuff over the wrist: bevelled cornices, recessed frieze, ten wheel medallions with
    stepped pilasters. Worn and chipped on the windward quarter, crisp on the sheltered side."""
    fl = _fresh_layer(bm)

    def erosion_at(a, z):
        da = abs(_wrap_angle(a - BR_ERODE))
        ang_w = _smoothstep(math.radians(82.0), math.radians(18.0), da)
        n1 = _smoothstep(0.32, 0.08, abs(_wrap_angle(a - BR_ERODE + 0.38))) * _smoothstep(6.4, 8.0, z)
        n2 = _smoothstep(0.28, 0.07, abs(_wrap_angle(a - BR_ERODE - 0.55))) * _smoothstep(6.6, 4.8, z)
        return min(1.0, 0.78 * ang_w + 0.55 * n1 + 0.50 * n2)

    rings = []
    for z_p, r_off in BR_PROFILE:
        ring = []
        for k in range(n_circ):
            a = TAU * k / n_circ
            er = erosion_at(a, z_p)
            off = r_off * (1.0 - 0.88 * er) if r_off > 0.0 else r_off
            if er > 0.30 and r_off > 0.35:
                off -= 0.14 * math.sin(a * 11.0 + z_p * 2.5) * er
            x, y = _bracelet_xy(z_p, a, off)
            wz = z_p
            if er > 0.45 and abs(z_p - 8.2) < 0.25:
                wz -= 0.38 * er  # broken upper cornice on the worn side
            v = bm.verts.new(Vector((x, y, wz)))
            v[fl] = 0.6 * er if r_off > 0.35 else 0.0
            ring.append(v)
        rings.append(ring)
    _loft(bm, rings)

    z_mid = 6.5
    n_bays = 10
    a_m, bd_m, bp_m, _ = palm_keys(z_mid)
    for bi in range(n_bays):
        for a_w, is_wheel in ((TAU * (bi + 0.5) / n_bays - math.pi * 0.5, True), (TAU * bi / n_bays - math.pi * 0.5, False)):
            er = erosion_at(a_w, z_mid)
            if er >= (0.82 if is_wheel else 0.72):
                continue
            ca, sa = math.cos(a_w), math.sin(a_w)
            b_m = bd_m if sa >= 0 else bp_m
            off = 0.24 * (1.0 - 0.80 * er)
            p_w = Vector((ca * (a_m + off), sa * (b_m + off), z_mid))
            ax_n = Vector((ca / a_m, sa / b_m, 0.0)).normalized()
            ax_z = Vector((0.0, 0.0, 1.0))
            ax_t = ax_z.cross(ax_n).normalized()
            if is_wheel:
                _add_wheel_medallion(bm, p_w, ax_t, ax_z, ax_n, r_outer=0.92, depth=0.38, eroded=er)
            else:
                d_pil = 0.34 * (1.0 - 0.65 * er)
                _add_prism_box(bm, p_w + ax_z * 0.52, ax_t, ax_z, ax_n, 0.42, 0.86, d_pil, bev_front=0.05)
                _add_prism_box(bm, p_w - ax_z * 0.52, ax_t, ax_z, ax_n, 0.42, 0.86, d_pil, bev_front=0.05)


# ------------------------------------------------------------------------------------------ carved digits
def _fracture_height(u_s, u_d, rx, ry):
    """Mated fracture heightfield for the snapped ring finger: a tilted cleavage plane with one
    angular step and a slightly recessed core."""
    nx = u_s / max(rx, 0.1)
    ny = u_d / max(ry, 0.1)
    rn = math.hypot(nx, ny)
    tilt = 0.30 * nx - 0.18 * ny
    step = 0.11 * math.tanh(4.2 * (nx * 0.70 - ny * 0.55 - 0.08))
    grain = 0.05 * math.sin(u_s * 4.6 + 0.7) * math.cos(u_d * 5.2 - 0.4)
    core = -0.05 * (1.0 - _smoothstep(0.46, 0.60, rn))
    return tilt + step + grain + core


class Digit:
    """Finger/thumb as a lofted carved shaft: rounded-square section, continuous taper, smooth joint bends,
    dorsal knuckles, palmar pads and joint creases, carved nail, rounded (never knobbed) tip."""

    def __init__(self, name, base, dir0, dorsal0, lens, flex, rx0, ry0, embed, tipfac=0.78, roll=0.0,
                 n_sup=2.5, thumb=False, chips=(), n_circ=32, nail_half=0.80):
        self.name = name
        self.lens = list(lens)
        self.L = float(sum(lens))
        self.J = [0.0, lens[0], lens[0] + lens[1]]
        self.rx0, self.ry0, self.embed = rx0, ry0, embed
        self.tipfac, self.n_sup, self.thumb, self.n_circ = tipfac, n_sup, thumb, n_circ
        self.nail_half = nail_half
        d0 = Vector(dir0).normalized()
        dor = Vector(dorsal0)
        dor = (dor - d0 * dor.dot(d0)).normalized()
        if roll:
            dor = Matrix.Rotation(roll, 3, d0) @ dor
        self.side = dor.cross(d0).normalized()
        ss = np.linspace(-embed, self.L, int((self.L + embed) / 0.02) + 2)
        rads = [0.6 * rx0, 0.42 * rx0, 0.38 * rx0]
        th = np.zeros_like(ss)
        for jz, f, r in zip(self.J, flex, rads):
            th += f * _np_smooth(jz - r, jz + r, ss)
        bones = np.array([tuple(Matrix.Rotation(float(t), 3, self.side) @ d0) for t in th])
        dors = np.array([tuple(Matrix.Rotation(float(t), 3, self.side) @ dor) for t in th])
        cen = np.zeros_like(bones)
        cen[1:] = np.cumsum(0.5 * (bones[1:] + bones[:-1]) * np.diff(ss)[:, None], axis=0)
        i0 = int(np.argmin(np.abs(ss)))
        cen += np.array(tuple(base)) - cen[i0]
        self.ss, self.cen, self.bones, self.dors = ss, cen, bones, dors
        self.tip_len = 1.0 * rx0 * tipfac
        self.s_tip0 = self.L - self.tip_len
        self.chips = []
        for s, phi, nl, depth, k in chips:
            p0 = self.point(s, phi, use_chips=False)[0]
            _c, b, dd = self.frame(s)
            nn = (self.side * nl[0] + dd * nl[1] + b * nl[2]).normalized()
            self.chips.append((p0 - nn * depth, nn, k))

    def frame(self, s):
        c = Vector([float(np.interp(s, self.ss, self.cen[:, i])) for i in range(3)])
        b = Vector([float(np.interp(s, self.ss, self.bones[:, i])) for i in range(3)]).normalized()
        d = Vector([float(np.interp(s, self.ss, self.dors[:, i])) for i in range(3)]).normalized()
        return c, b, d

    def radii(self, s):
        u = max(0.0, min(1.0, s / self.L))
        w = 1.0 - (1.0 - self.tipfac) * u
        flare = 1.0 + 0.20 * _smoothstep(0.0, -self.embed, s) if s < 0.0 else 1.0
        bulge = sum(0.06 * math.exp(-(((s - jz) / (0.42 * self.rx0)) ** 2)) for jz in self.J[1:])
        waist = 0.0
        for i, ln in enumerate(self.lens):
            a = self.J[i]
            if a <= s <= a + ln and s >= 0.0:
                waist = -0.03 * math.sin(math.pi * (s - a) / ln)
        return self.rx0 * w * flare * (1.0 + bulge + waist), self.ry0 * w * flare * (1.0 + 0.6 * bulge + 0.6 * waist)

    def point(self, s, phi, use_chips=True):
        cen, b, dvec = self.frame(s)
        rx, ry = self.radii(s)
        c, sn = math.cos(phi), math.sin(phi)
        j3, l3 = self.J[2], self.lens[2]
        n_eff = self.n_sup + (0.5 * _smoothstep(j3, j3 + 0.4 * l3, s) if sn > 0.0 else 0.0)
        ex = 2.0 / n_eff
        x = rx * _spow(c, ex)
        y = ry * _spow(sn, ex)
        wd = max(0.0, sn) ** 1.5
        wp = max(0.0, -sn) ** 1.3
        # dorsal knuckles over the PIP/DIP (and MCP head on fingers)
        kn = sum(0.12 * math.exp(-(((s - (jz - 0.1 * self.rx0)) / (0.5 * self.rx0)) ** 2)) for jz in self.J[1:])
        if not self.thumb:
            kn += 0.14 * math.exp(-(((s + 0.25) / (0.7 * self.rx0)) ** 2))
        y += self.ry0 * kn * wd
        # palmar pads and joint creases
        pad = 0.0
        for i, ln in enumerate(self.lens):
            a = self.J[i]
            if a <= s <= a + ln:
                pad = (0.17 if i == 2 else 0.10) * math.sin(math.pi * (s - a) / ln) ** 0.9
        if self.thumb:
            crease = sum(0.17 * math.exp(-(((s - jz) / 0.17) ** 2)) for jz in self.J[1:])
        else:
            j1, j2 = self.J[1], self.J[2]
            crease = (0.20 * math.exp(-(((s - 0.45 * self.rx0) / 0.17) ** 2))
                      + 0.17 * math.exp(-(((s - (j1 - 0.17)) / 0.15) ** 2))
                      + 0.17 * math.exp(-(((s - (j1 + 0.17)) / 0.15) ** 2))
                      + 0.17 * math.exp(-(((s - j2) / 0.16) ** 2)))
        y -= ry * (pad - crease) * wp
        # carved nail on the distal phalanx: raised plate, cuticle groove, lateral folds
        sn0 = j3 + 0.30 * l3
        sn1 = self.s_tip0 + 0.55 * self.tip_len
        if sn > 0.0 and sn0 - 0.4 < s < sn1 + 0.3:
            ua = abs(_wrap_angle(phi - math.pi * 0.5)) / self.nail_half
            us = (s - sn0) / (sn1 - sn0)
            dsg = min(us - 0.12 * ua * ua, 1.0 - ua, (1.0 - us) * 1.5)
            plate = _smoothstep(-0.03, 0.07, dsg)
            groove = math.exp(-(((dsg + 0.07) / 0.09) ** 2)) * (1.0 - _smoothstep(0.85, 1.05, us))
            y += ry * (0.09 * plate - 0.085 * groove)
        off = 0.0
        if s > self.s_tip0:  # rounded tip, pad fuller than the nail side
            u = (s - self.s_tip0) / self.tip_len
            f = math.sqrt(max(0.0, 1.0 - u * u))
            x *= f ** 0.85
            y *= f if y > 0.0 else f ** 0.7
            off = -0.14 * self.ry0 * self.tipfac * u * u
        p = cen + self.side * x + dvec * (y + off)
        fresh = 0.0
        if use_chips:
            for o, n, k in self.chips:
                p, exc = _chip(p, o, n, k)
                fresh = max(fresh, 0.35 * _smoothstep(0.02, 0.12, exc))
        return p, fresh, (x, y), (cen, b, dvec)

    def s_samples(self, s0, s1, tip):
        pts = set(float(v) for v in np.arange(s0, s1, 0.55))
        for jz in self.J:
            for dd in (-0.36, -0.17, -0.05, 0.07, 0.19, 0.36):
                pts.add(jz + dd)
        pts.update(float(v) for v in np.arange(self.J[2], self.s_tip0, 0.24))
        if tip:
            for u in (0.15, 0.3, 0.45, 0.58, 0.7, 0.8, 0.88, 0.94, 0.98):
                pts.add(self.s_tip0 + u * self.tip_len)
        pts.add(s0)
        if not tip:
            pts.add(s1)
        out = []
        for v in sorted(p for p in pts if s0 - 1e-6 <= p <= s1 + 1e-6):
            if not out or v - out[-1] > 0.05:
                out.append(v)
        if not tip and abs(out[-1] - s1) > 1e-6:
            out[-1] = s1
        return out

    def phis(self):
        n = self.n_circ
        return [t - 0.18 * math.sin(2.0 * (t - math.pi * 0.5)) for t in (TAU * k / n for k in range(n))]

    def build(self, bm, s0=None, s1=None, fracture_end=False, fracture_start=False):
        """Loft the shaft between s0 and s1. Root stays open (buried in the palm). The tip is a fan;
        fracture ends get a mated cleavage cap."""
        fl = _fresh_layer(bm)
        s0 = -self.embed if s0 is None else s0
        tip = s1 is None
        s1 = self.L if s1 is None else s1
        phis = self.phis()
        rings = []
        for s in self.s_samples(s0, s1, tip):
            ring = []
            frac_ring = (fracture_end and abs(s - s1) < 1e-6) or (fracture_start and abs(s - s0) < 1e-6)
            for phi in phis:
                p, fr, (lx, ly), (_c, b, _d) = self.point(s, phi)
                if frac_ring:
                    rx, ry = self.radii(s)
                    p = p + b * _fracture_height(lx, ly, rx, ry)
                    fr = 1.0
                v = bm.verts.new(p)
                v[fl] = fr
                ring.append(v)
            rings.append(ring)
        _loft(bm, rings)
        if not fracture_start:
            c0, b0, _d0 = self.frame(s0)
            _fan(bm, rings[0], bm.verts.new(c0 - b0 * 0.05), flip=True)
        if tip:
            c, b, d = self.frame(self.L)
            apex = bm.verts.new(c + d * (-0.14 * self.ry0 * self.tipfac) + b * 0.02)
            _fan(bm, rings[-1], apex)
        if fracture_end:
            self._fracture_cap(bm, rings[-1], s1, outward=True)
        if fracture_start:
            self._fracture_cap(bm, rings[0], s0, outward=False)
        return rings

    def _fracture_cap(self, bm, ring, s, outward):
        fl = _fresh_layer(bm)
        cen, b, d = self.frame(s)
        rx, ry = self.radii(s)
        prev = ring
        for fr in (0.74, 0.50, 0.28, 0.10):
            cur = []
            for v in ring:
                rel = v.co - cen
                us, ud = rel.dot(self.side) * fr, rel.dot(d) * fr
                nv = bm.verts.new(cen + self.side * us + d * ud + b * _fracture_height(us, ud, rx, ry))
                nv[fl] = 1.0
                cur.append(nv)
            n = len(ring)
            for k in range(n):
                k2 = (k + 1) % n
                q = (prev[k], prev[k2], cur[k2], cur[k])
                bm.faces.new(q if outward else q[::-1])
            prev = cur
        apex = bm.verts.new(cen + b * _fracture_height(0.0, 0.0, rx, ry))
        apex[fl] = 1.0
        _fan(bm, prev, apex, flip=not outward)


def make_digits():
    def finger(name, splay_deg, flex_deg, lens, rx, ry, roll_deg=0.0, chips=()):
        xf = FINGER_X[name]
        sp = math.radians(splay_deg)
        base = Vector((xf, 0.12, ztop(xf) - 0.5))
        return Digit(name, base, (math.sin(sp), 0.0, math.cos(sp)), (0.0, 1.0, 0.0), lens,
                     [math.radians(f) for f in flex_deg], rx, ry, embed=3.2, tipfac=0.72,
                     roll=math.radians(roll_deg), n_sup=2.5, chips=chips, n_circ=32)

    digits = {
        "index": finger("index", 13.0, (6, 10, 8), (6.6, 4.4, 3.5), 2.05, 1.85, -5.0,
                        chips=[(13.0, 0.15, (0.85, 0.30, 0.45), 0.32, 0.12)]),
        "middle": finger("middle", 3.0, (10, 15, 10), (7.3, 5.0, 3.8), 2.12, 1.90, 0.0,
                         chips=[(3.4, 2.35, (-0.6, 0.75, 0.2), 0.30, 0.10)]),
        "ring": finger("ring", -9.0, (15, 20, 14), (6.8, 4.7, 3.6), 2.0, 1.80, 3.0),
        "pinky": finger("pinky", -23.0, (22, 28, 18), (5.7, 3.8, 3.1), 1.75, 1.60, 8.0),
    }
    digits["thumb"] = Digit(
        "thumb", Vector((4.8, -1.0, 11.4)), (0.80, -0.36, 0.48), (0.45, 0.85, 0.10), (6.2, 5.3, 4.4),
        [0.0, math.radians(8.0), math.radians(14.0)], 2.45, 2.05, embed=2.6, tipfac=0.74,
        n_sup=2.35, thumb=True, n_circ=40, nail_half=0.88,
        chips=[(14.3, 1.45, (0.1, 0.8, 0.6), 0.28, 0.15)],
    )
    return digits


RING_BREAK_DS = 0.45  # fracture sits just past the ring finger's middle knuckle
SALT_RIBBONS = False  # thin crevice ribbons read as white slits at distance; efflorescence is baked instead


# ------------------------------------------------------------------------------------------ salt drifts & crevice crusts
def _build_wind_drift_bank(bm, center_xy, inner_rx, inner_ry, outer_rx, outer_ry, peak_h, wind_dir, n_ang=56, n_rad=15, seed=1, uvs=9.0):
    """Wind-drifted salt bank hugging the stone and feathering below Z=0 at its skirt."""
    uvl = _uvl(bm)
    cx, cy = center_xy
    wx, wy = wind_dir[0], wind_dir[1]
    ox = Vector((seed * 2.7, seed * 1.3, 0.0))
    rings = []
    for ri in range(n_rad):
        u = ri / (n_rad - 1)
        u_pow = u ** 1.15
        ring = []
        for k in range(n_ang):
            a = TAU * k / n_ang
            ca, sa = math.cos(a), math.sin(a)
            w_dot = ca * wx + sa * wy
            lee_tail = 1.0 + 0.16 * max(0.0, w_dot) ** 1.4 + 0.05 * math.sin(a * 3.0 + seed)
            r_in = math.hypot(ca * inner_rx, sa * inner_ry)
            r_out = math.hypot(ca * outer_rx, sa * outer_ry) * lee_tail
            r = r_in + (r_out - r_in) * u_pow
            px, py = cx + ca * r, cy + sa * r
            bank_env = (1.0 - _smoothstep(0.0, 1.0, u)) ** 1.55
            collar = 0.22 * _gauss(u, 0.22, 0.14)
            n_soft = 0.18 * noise.noise(Vector((px * 0.24, py * 0.24, 0.5)) + ox)
            n_rip = 0.05 * math.sin((px * wx + py * wy) * 1.25 + 1.2 * n_soft) * (1.0 - u)
            wind_h = 1.0 + 0.28 * max(0.0, -w_dot) + 0.16 * max(0.0, w_dot)
            pz = peak_h * bank_env * wind_h + collar * peak_h + n_soft * peak_h * (1.0 - u) + n_rip
            pz = pz * (1.0 - _smoothstep(0.76, 1.0, u)) - 0.15 * _smoothstep(0.84, 1.0, u)
            if ri == 0:
                pz = max(pz, peak_h * 0.45)
            ring.append(bm.verts.new(Vector((px, py, pz))))
        rings.append(ring)
    for r0, r1 in zip(rings[:-1], rings[1:]):
        for k in range(n_ang):
            k2 = (k + 1) % n_ang
            f = bm.faces.new((r0[k], r0[k2], r1[k2], r1[k]))
            for l in f.loops:
                l[uvl].uv = (l.vert.co.x / uvs, l.vert.co.y / uvs)
    c = bm.verts.new(Vector((cx, cy, -0.6)))
    for k in range(n_ang):
        k2 = (k + 1) % n_ang
        f = bm.faces.new((c, rings[0][k2], rings[0][k]))
        for l in f.loops:
            l[uvl].uv = (l.vert.co.x / uvs, l.vert.co.y / uvs)


def _add_crevice_fillet(bm, pts, outs, half_w, thick, seed=1, uvs=6.0):
    """Thin meniscus of crusted salt lying in an upward-facing crevice; tapers to a knife edge."""
    uvl = _uvl(bm)
    n_sec = 8
    ox = Vector((seed * 1.9, seed * 2.7, seed * 0.8))
    rings = []
    n_pts = len(pts)
    for i, p in enumerate(pts):
        t = i / max(n_pts - 1, 1)
        tang = (pts[min(i + 1, n_pts - 1)] - pts[max(i - 1, 0)]).normalized()
        ax_o = (outs[i] - tang * outs[i].dot(tang)).normalized()
        ax_l = tang.cross(ax_o).normalized()
        end_tap = math.sin(max(0.04, min(0.96, t)) * math.pi) ** 0.55
        hw, th = half_w * end_tap, thick * end_tap
        ring = []
        for k in range(n_sec):
            a = TAU * k / n_sec
            ca, sa = math.cos(a), math.sin(a)
            out_d = sa * th * (0.55 if sa > 0.0 else 1.25)
            n_j = 1.0 + 0.14 * noise.noise(p * 1.6 + Vector((ca, sa, t * 3.0)) + ox)
            ring.append(bm.verts.new(p + ax_l * (ca * hw * n_j) + ax_o * (out_d * n_j)))
        rings.append(ring)
    faces = []
    for r0, r1 in zip(rings[:-1], rings[1:]):
        for k in range(n_sec):
            k2 = (k + 1) % n_sec
            faces.append(bm.faces.new((r0[k], r0[k2], r1[k2], r1[k])))
    for f in faces:
        for l in f.loops:
            l[uvl].uv = ((l.vert.co.x + l.vert.co.y) / uvs, l.vert.co.z / uvs)


def _bvh_from_objects(objs):
    verts, polys, off = [], [], 0
    for o in objs:
        me = o.data
        co = np.empty(len(me.vertices) * 3, np.float32)
        me.vertices.foreach_get("co", co)
        mw = o.matrix_world
        verts.extend(tuple(mw @ Vector(c)) for c in co.reshape(-1, 3))
        polys.extend([off + i for i in p.vertices] for p in me.polygons)
        off += len(me.vertices)
    return BVHTree.FromPolygons(verts, polys, all_triangles=False)


def build_salt(bm, palm_obj, digits, rubble_center):
    lee = (-WIND_FROM.x, -WIND_FROM.y)
    a0, bd0, _bp0, _n0 = palm_keys(0.6)
    irx, iry = 0.9 * a0 * SCALE, 0.9 * bd0 * SCALE
    _build_wind_drift_bank(bm, (0.0, 0.0), irx, iry, irx + 6.0, iry + 4.8, peak_h=1.95, wind_dir=lee,
                           n_ang=72, n_rad=16, seed=101, uvs=9.5)
    _build_wind_drift_bank(bm, (rubble_center.x, rubble_center.y), 1.4, 1.0, 4.6, 3.3, peak_h=0.55,
                           wind_dir=lee, n_ang=36, n_rad=9, seed=202, uvs=7.5)

    if not SALT_RIBBONS:
        return
    bvh = _bvh_from_objects([palm_obj])
    down = Vector((0.0, 0.0, -1.0))

    def ray_strip(mid_design, across_design, half_len, n=7):
        pts, outs = [], []
        for t in np.linspace(-half_len, half_len, n):
            q = pose(mid_design + across_design * float(t))
            hit = bvh.ray_cast(q + Vector((0.0, 0.0, 30.0)), down, 80.0)
            if hit[0] is None or abs(hit[0].z - q.z) > 4.0 * SCALE:
                return None
            pts.append(hit[0] + hit[1] * 0.02)
            outs.append(hit[1])
        return pts, outs

    order = ["index", "middle", "ring", "pinky"]
    for i, (fa, fb) in enumerate(zip(order[:-1], order[1:])):
        mid = (digits[fa].frame(0.0)[0] + digits[fb].frame(0.0)[0]) * 0.5
        strip = ray_strip(mid, Vector((0.0, 1.0, 0.0)), 1.9)
        if strip:
            _add_crevice_fillet(bm, strip[0], strip[1], 0.55 * SCALE, 0.28 * SCALE, seed=301 + i)
    th = digits["thumb"]
    web = th.frame(th.J[1])[0].lerp(digits["index"].frame(0.0)[0], 0.5) - Vector((0.0, 0.0, 2.0))
    strip = ray_strip(web, Vector((0.0, 1.0, 0.0)), 1.5)
    if strip:
        _add_crevice_fillet(bm, strip[0], strip[1], 0.55 * SCALE, 0.28 * SCALE, seed=304)

    # salt lying on the sheltered top ledge of the bracelet's upper cornice
    for bi, (a0_deg, a1_deg) in enumerate(((-120, -58), (-22, 50))):
        pts, outs = [], []
        for a_deg in np.linspace(a0_deg, a1_deg, 9):
            a = math.radians(float(a_deg))
            x, y = _bracelet_xy(8.32, a, 0.30)
            pts.append(Vector((x, y, 8.32)) * SCALE)
            outs.append(Vector((math.cos(a) * 0.35, math.sin(a) * 0.35, 0.94)).normalized())
        _add_crevice_fillet(bm, pts, outs, 0.22 * SCALE, 0.14 * SCALE, seed=320 + bi)


# ------------------------------------------------------------------------------------------ fallen finger & spalls
def _add_faceted_rock_shard(bm, center, radii, rot_euler, seed=1):
    """Angular sandstone spall: low icosphere, jittered, two cleavage planes."""
    fl = _fresh_layer(bm)
    rot = Euler(rot_euler, "XYZ").to_matrix()
    ox = Vector((seed * 2.1, seed * 3.3, seed * 1.7))
    planes = [Vector((0.8, 0.3, 0.5)).normalized(), Vector((-0.4, 0.7, 0.6)).normalized(),
              Vector((0.1, -0.9, 0.35)).normalized(), Vector((-0.7, -0.3, -0.2)).normalized()]
    tmp = bmesh.new()
    src = [v.co.copy() for v in bmesh.ops.create_icosphere(tmp, subdivisions=2, radius=1.0)["verts"]]
    tmp.free()
    vs = []
    for u in src:
        k = 1.0 + 0.10 * noise.noise(u * 1.3 + ox)
        p = Vector((u.x * k, u.y * k, u.z * k))
        fr = 0.0
        for pn in planes:
            h = p.dot(pn) - 0.55
            if h > 0.0:
                p -= pn * h
                fr = 0.7
        p = Vector((p.x * radii[0], p.y * radii[1], p.z * radii[2]))
        wp = rot @ p + Vector(center)
        wp.z = max(wp.z, -0.25)
        v = bm.verts.new(wp)
        v[fl] = fr
        vs.append(v)
    # Hull the cleaved points: projecting a sphere onto planes folds faces inside-out, and those
    # culled backfaces rendered as a hollow crescent. A hull is always a closed, outward solid.
    hull = bmesh.ops.convex_hull(bm, input=vs, use_existing_faces=False)
    drop = list({g for g in hull["geom_interior"] + hull["geom_unused"] if isinstance(g, bmesh.types.BMVert)})
    if drop:
        bmesh.ops.delete(bm, geom=drop, context="VERTS")
    faces = [g for g in hull["geom"] if isinstance(g, bmesh.types.BMFace) and g.is_valid]
    bmesh.ops.recalc_face_normals(bm, faces=faces)


def build_rubble(bm, ring_digit, place, yaw_deg=-152.0, roll_deg=-38.0):
    """Middle + distal phalanges of the ring finger, lying on the sand with its fracture face mated to
    the stump, plus spalls knocked off in the fall."""
    tmp = bmesh.new()
    s_f = ring_digit.J[1] + RING_BREAK_DS
    ring_digit.build(tmp, s0=s_f, fracture_start=True)
    cen, b, d = ring_digit.frame(s_f)
    side = ring_digit.side
    yaw = math.radians(yaw_deg)
    B = Vector((math.cos(yaw), math.sin(yaw), 0.0))
    up = Vector((0.0, 0.0, 1.0))
    D = (Matrix.Rotation(math.radians(roll_deg), 3, B) @ up).normalized()
    S = D.cross(B).normalized()
    for v in tmp.verts:
        rel = v.co - cen
        q = Vector((rel.dot(side), rel.dot(d), rel.dot(b))) * SCALE
        v.co = S * q.x + D * q.y + B * q.z
    zmin = min(v.co.z for v in tmp.verts)
    for v in tmp.verts:
        v.co += Vector((place.x, place.y, -zmin - 0.35))
    fl_src = tmp.verts.layers.float.get("fresh")
    fl_dst = _fresh_layer(bm)
    vmap = {}
    for v in tmp.verts:
        nv = bm.verts.new(v.co)
        nv[fl_dst] = v[fl_src]
        vmap[v] = nv
    for f in tmp.faces:
        bm.faces.new([vmap[v] for v in f.verts])
    mid = sum((v.co for v in tmp.verts), Vector()) / len(tmp.verts)
    tmp.free()
    shards = [
        (Vector((2.3, -1.4, 0.32)), (1.15, 0.80, 0.58), (0.3, -0.4, 0.8), 701),
        (Vector((1.1, 1.9, 0.26)), (0.88, 0.66, 0.44), (-0.2, 0.5, 1.9), 702),
        (Vector((3.2, 0.7, 0.20)), (0.70, 0.52, 0.36), (0.4, 0.2, 2.7), 703),
        (Vector((-1.6, -2.8, 0.22)), (0.82, 0.58, 0.40), (0.15, -0.35, 1.2), 704),
        (Vector((-3.4, 0.9, 0.16)), (0.55, 0.40, 0.30), (0.6, 0.1, 0.4), 705),
    ]
    for off, rad, rot, sd in shards:
        c = Vector((place.x + off.x, place.y + off.y, 0.55 * max(rad)))
        _add_faceted_rock_shard(bm, c, rad, rot, seed=sd)
    return Vector((mid.x, mid.y, 0.0))


# ------------------------------------------------------------------------------------------ assembly
def _finish_stone(bm, crisp_deg=44.0):
    """Pose + scale the design-space mesh, then split only genuinely sharp edges (fracture facets,
    nail and bracelet relief) so organic forms stay smooth-shaded."""
    for v in bm.verts:
        v.co = pose(v.co)
    _split_sharp(bm, crisp_deg)


def _split_sharp(bm, crisp_deg):
    bm.normal_update()
    thresh = math.radians(crisp_deg)
    sharp = [e for e in bm.edges if len(e.link_faces) == 2
             and e.link_faces[0].normal.length > 1e-6 and e.link_faces[1].normal.length > 1e-6
             and e.link_faces[0].normal.angle(e.link_faces[1].normal, 0.0) >= thresh]
    if sharp:
        bmesh.ops.split_edges(bm, edges=sharp)


def build_stone_hand(stone_mat, salt_mat):
    PALM_CHIPS[:] = _palm_chip_specs()
    digits = make_digits()

    bm_palm = bmesh.new()
    build_palm(bm_palm)
    _finish_stone(bm_palm)

    bm_wrist = bmesh.new()
    build_forearm(bm_wrist)
    build_wrist_bracelet(bm_wrist)
    _finish_stone(bm_wrist, crisp_deg=40.0)

    bm_fing = bmesh.new()
    for name in ("index", "middle", "pinky"):
        digits[name].build(bm_fing)
    ring = digits["ring"]
    ring.build(bm_fing, s1=ring.J[1] + RING_BREAK_DS, fracture_end=True)
    _finish_stone(bm_fing)

    bm_thumb = bmesh.new()
    digits["thumb"].build(bm_thumb)
    _finish_stone(bm_thumb)

    bm_rub = bmesh.new()
    rubble_center = build_rubble(bm_rub, ring, Vector((-13.8, -11.2, 0.0)))
    _split_sharp(bm_rub, 40.0)

    objs = {
        "Hand_Palm": obj(PIECE, "Hand_Palm", bm_palm, stone_mat, smooth=True, recalc=False),
        "Hand_Fingers": obj(PIECE, "Hand_Fingers", bm_fing, stone_mat, smooth=True, recalc=False),
        "Hand_Thumb": obj(PIECE, "Hand_Thumb", bm_thumb, stone_mat, smooth=True, recalc=False),
        "Hand_Wrist": obj(PIECE, "Hand_Wrist", bm_wrist, stone_mat, smooth=True, recalc=False),
        "Finger_Rubble": obj(PIECE, "Finger_Rubble", bm_rub, stone_mat, smooth=True, recalc=True),
    }
    bm_salt = bmesh.new()
    build_salt(bm_salt, objs["Hand_Palm"], digits, rubble_center)
    bmesh.ops.recalc_face_normals(bm_salt, faces=bm_salt.faces[:])
    objs["Hand_Salt"] = obj(PIECE, "Hand_Salt", bm_salt, salt_mat, smooth=True, recalc=False)
    return objs, digits, rubble_center


# ------------------------------------------------------------------------------------------ baked sandstone atlas
def _vnoise(p, seed):
    pf = np.floor(p)
    f = (p - pf).astype(np.float32)
    i = pf.astype(np.int64)
    u = f * f * (3.0 - 2.0 * f)
    out = np.zeros(len(p), np.float32)
    sd = np.int64((seed * 2654435761) & 0xFFFFFFFF)
    for dx in (0, 1):
        wx = u[:, 0] if dx else 1.0 - u[:, 0]
        hx = (i[:, 0] + dx) * np.int64(73856093)
        for dy in (0, 1):
            wy = u[:, 1] if dy else 1.0 - u[:, 1]
            hxy = hx ^ ((i[:, 1] + dy) * np.int64(19349663))
            for dz in (0, 1):
                wz = u[:, 2] if dz else 1.0 - u[:, 2]
                h = (hxy ^ ((i[:, 2] + dz) * np.int64(83492791)) ^ sd) & 0xFFFFFFFF
                h = ((h ^ (h >> 13)) * 0x5BD1E995) & 0xFFFFFFFF
                h = h ^ (h >> 15)
                out += wx * wy * wz * ((h & 0xFFFFFF).astype(np.float32) / 8388607.5 - 1.0)
    return out


def _fbm(p, scale, octaves, seed):
    q = p * np.asarray(scale, np.float64)
    tot = np.zeros(len(p), np.float32)
    amp = 1.0
    for o in range(octaves):
        tot += amp * _vnoise(q * (2.0 ** o) + o * 17.31, seed + o * 101)
        amp *= 0.5
    return (tot - tot.mean()) / (tot.std() + 1e-6)


def _mesh_arrays(o):
    me = o.data
    nv = len(me.vertices)
    co = np.empty(nv * 3, np.float32)
    me.vertices.foreach_get("co", co)
    vn = np.empty(nv * 3, np.float32)
    me.vertex_normals.foreach_get("vector", vn)
    return co.reshape(-1, 3), vn.reshape(-1, 3)


def _vertex_ao(targets, occluders, n_rays=24, maxd=6.0):
    bvh = _bvh_from_objects(occluders)
    ga = math.pi * (3.0 - math.sqrt(5.0))
    dirs = []
    for i in range(n_rays):
        u = (i + 0.5) / n_rays
        r = math.sqrt(u)
        dirs.append((r * math.cos(i * ga), r * math.sin(i * ga), math.sqrt(1.0 - u)))
    out = {}
    for o in targets:
        co, vn = _mesh_arrays(o)
        ao = np.ones(len(co), np.float32)
        for i in range(len(co)):
            n = Vector(vn[i])
            if n.length < 1e-6:
                continue
            p = Vector(co[i]) + n * 0.04
            t = n.orthogonal().normalized()
            rot = (i * 0.6180339) % 1.0 * TAU
            t2 = t * math.cos(rot) + n.cross(t) * math.sin(rot)
            b2 = n.cross(t2)
            occ = 0.0
            for lx, ly, lz in dirs:
                d = t2 * lx + b2 * ly + n * lz
                hit = bvh.ray_cast(p, d, maxd)
                dist = hit[3] if hit[0] is not None else None
                if d.z < -1e-4 and p.z > 0.0:
                    tg = -p.z / d.z
                    if tg < maxd:
                        dist = tg if dist is None else min(dist, tg)
                if dist is not None:
                    occ += 1.0 - 0.5 * (dist / maxd)
            ao[i] = 1.0 - occ / n_rays
        out[o.name] = ao
    return out


def _vertex_cavity(o):
    me = o.data
    co, vn = _mesh_arrays(o)
    e = np.empty(len(me.edges) * 2, np.int64)
    me.edges.foreach_get("vertices", e)
    e = e.reshape(-1, 2)
    d = co[e[:, 1]] - co[e[:, 0]]
    ln = np.linalg.norm(d, axis=1)
    s = np.zeros(len(co))
    lsum = np.zeros(len(co))
    np.add.at(s, e[:, 0], (d * vn[e[:, 0]]).sum(1))
    np.add.at(s, e[:, 1], (-d * vn[e[:, 1]]).sum(1))
    np.add.at(lsum, e[:, 0], ln)
    np.add.at(lsum, e[:, 1], ln)
    cav = s / np.maximum(lsum, 1e-6)
    acc = cav.copy()
    cnt = np.ones(len(co))
    np.add.at(acc, e[:, 0], cav[e[:, 1]])
    np.add.at(acc, e[:, 1], cav[e[:, 0]])
    np.add.at(cnt, e[:, 0], 1.0)
    np.add.at(cnt, e[:, 1], 1.0)
    return (acc / cnt).astype(np.float32)


def _unwrap_atlas(objs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(62.0), island_margin=0.0, area_weight=0.0,
                             correct_aspect=True, scale_to_bounds=False)
    try:
        bpy.ops.uv.pack_islands(rotate=True, margin=0.0028)
    except TypeError:
        bpy.ops.uv.pack_islands(margin=0.0028)
    bpy.ops.object.mode_set(mode="OBJECT")


def _raster(objs, attrs, res):
    """Rasterise every stone triangle into the shared atlas: world position, normal, (ao, cavity, fresh)."""
    P = np.zeros((res, res, 3), np.float32)
    N = np.zeros((res, res, 3), np.float32)
    A = np.zeros((res, res, 4), np.float32)
    M = np.zeros((res, res), bool)
    area3d = 0.0
    for o in objs:
        me = o.data
        me.calc_loop_triangles()
        nt = len(me.loop_triangles)
        tl = np.empty(nt * 3, np.int64)
        tv = np.empty(nt * 3, np.int64)
        me.loop_triangles.foreach_get("loops", tl)
        me.loop_triangles.foreach_get("vertices", tv)
        tl, tv = tl.reshape(-1, 3), tv.reshape(-1, 3)
        uv = np.empty(len(me.loops) * 2, np.float32)
        me.uv_layers.active.data.foreach_get("uv", uv)
        uv = uv.reshape(-1, 2) * res - 0.5
        cn = np.empty(len(me.loops) * 3, np.float32)
        me.corner_normals.foreach_get("vector", cn)
        cn = cn.reshape(-1, 3)
        co, _vn = _mesh_arrays(o)
        at = attrs[o.name]
        e1 = co[tv[:, 1]] - co[tv[:, 0]]
        e2 = co[tv[:, 2]] - co[tv[:, 0]]
        area3d += 0.5 * float(np.linalg.norm(np.cross(e1, e2), axis=1).sum())
        for t in range(nt):
            q = uv[tl[t]]
            x0 = max(0, int(math.floor(q[:, 0].min())))
            x1 = min(res - 1, int(math.ceil(q[:, 0].max())))
            y0 = max(0, int(math.floor(q[:, 1].min())))
            y1 = min(res - 1, int(math.ceil(q[:, 1].max())))
            if x1 < x0 or y1 < y0:
                continue
            (ax, ay), (bx_, by), (cx, cy) = q
            den = (by - cy) * (ax - cx) + (cx - bx_) * (ay - cy)
            if abs(den) < 1e-12:
                continue
            gy, gx = np.mgrid[y0:y1 + 1, x0:x1 + 1]
            w0 = ((by - cy) * (gx - cx) + (cx - bx_) * (gy - cy)) / den
            w1 = ((cy - ay) * (gx - cx) + (ax - cx) * (gy - cy)) / den
            w2 = 1.0 - w0 - w1
            ins = (w0 >= -1e-4) & (w1 >= -1e-4) & (w2 >= -1e-4)
            if not ins.any():
                continue
            ys, xs = gy[ins], gx[ins]
            W = np.stack([w0[ins], w1[ins], w2[ins]], 1).astype(np.float32)
            P[ys, xs] = W @ co[tv[t]]
            N[ys, xs] = W @ cn[tl[t]]
            A[ys, xs] = W @ at[tv[t]]
            M[ys, xs] = True
    return P, N, A, M, area3d


def _dilate(S, M, iters):
    S = S.copy()
    M = M.copy()
    for _ in range(iters):
        Mf = M.astype(np.float32)
        SM = S * Mf[..., None]
        acc = np.zeros_like(S)
        cnt = np.zeros(M.shape, np.float32)
        for ax, sh in ((0, 1), (0, -1), (1, 1), (1, -1)):
            acc += np.roll(SM, sh, ax)
            cnt += np.roll(Mf, sh, ax)
        new = (~M) & (cnt > 0)
        S[new] = acc[new] / cnt[new][:, None]
        M |= new
    return S, M


def bake_sandstone(stone_objs, occluders):
    res = TEX_SIZE
    print("BAKE | vertex AO + cavity", flush=True)
    ao = _vertex_ao(stone_objs, occluders)
    attrs = {}
    for o in stone_objs:
        nv = len(o.data.vertices)
        fr = np.zeros(nv, np.float32)
        if "fresh" in o.data.attributes:
            o.data.attributes["fresh"].data.foreach_get("value", fr)
        band_top = np.full(nv, 0.55 if o.name.endswith("Finger_Rubble") else 3.2, np.float32)
        attrs[o.name] = np.stack([ao[o.name], _vertex_cavity(o), fr, band_top], 1).astype(np.float32)
    print("BAKE | unwrap atlas", flush=True)
    _unwrap_atlas(stone_objs)
    print("BAKE | rasterise", flush=True)
    P, N, A, M, area3d = _raster(stone_objs, attrs, res)
    covered = int(M.sum())
    texel_m = math.sqrt(area3d / max(covered, 1))
    print(f"TEXEL | area3d={area3d:.0f} covered={covered} ({covered / res / res:.2%}) texel={texel_m * 100:.2f}cm "
          f"({1.0 / texel_m:.1f} px/stud)", flush=True)
    S, M2 = _dilate(np.concatenate([P, N, A], 2), M, 10)
    idx = np.nonzero(M2)
    v = S[idx]
    p = v[:, 0:3].astype(np.float64)
    nrm = v[:, 3:6]
    nrm /= np.maximum(np.linalg.norm(nrm, axis=1, keepdims=True), 1e-6)
    aov, cav, fresh, btop = v[:, 6], v[:, 7], v[:, 8], v[:, 9]
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    nz = nrm[:, 2]
    rng = np.random.default_rng(907)
    sm = _np_smooth

    # bedding strata, level in world space on every face
    warp = 0.45 * _fbm(p, 0.06, 2, 1) + 0.15 * _fbm(p, 0.22, 2, 2)
    vb = z + 0.06 * x - 0.04 * y + warp
    wave = (0.52 * np.sin(TAU * vb / 1.9) + 0.30 * np.sin(TAU * (vb / 0.74 + 0.19))
            + 0.16 * np.sin(TAU * (vb / 0.31 + 0.41)) + 0.30 * np.tanh(0.8 * _fbm(p, (0.35, 0.35, 1.6), 3, 3)))
    st = np.clip(0.5 + 0.36 * wave, 0.0, 1.0)
    dv1 = np.abs(((vb / 2.35 + 0.5) % 1.0) - 0.5) * 2.35
    dv2 = np.abs(((vb / 0.83 + 0.13) % 1.0) - 0.5) * 0.83
    cont = np.clip(0.6 + 0.4 * _fbm(p, 0.5, 2, 4), 0.2, 1.0)
    grooves = (np.exp(-((dv1 / 0.045) ** 2)) + 0.18 * np.exp(-((dv2 / 0.03) ** 2))) * cont

    base_sand = np.array([0.75, 0.63, 0.47], np.float32)
    ochre = np.array([0.58, 0.45, 0.31], np.float32)
    pale = np.array([0.84, 0.76, 0.61], np.float32)
    groove_c = np.array([0.36, 0.28, 0.20], np.float32)
    col = base_sand * (1.0 - 0.56 * st[:, None]) + ochre * (0.56 * st[:, None])
    bleach = np.clip(0.16 + 0.12 * np.tanh(0.75 * _fbm(p, 0.12, 2, 5)) + 0.22 * np.clip(-wave, 0, 1), 0, 0.48)[:, None]
    col = col * (1.0 - bleach) + pale * bleach
    col *= (0.95 + 0.04 * _fbm(p, 0.03, 2, 6))[:, None]
    gmix = np.clip(0.38 * grooves, 0, 0.45)[:, None]
    col = col * (1.0 - gmix) + groove_c * gmix
    pits = np.clip((_fbm(p, 2.2, 2, 7) - 2.1) * 1.4, 0, 1) * (0.35 + 0.65 * st)
    col *= (1.0 - 0.18 * pits)[:, None]
    fine = _fbm(p, 7.0, 2, 8)
    col *= (1.0 + 0.035 * rng.standard_normal(len(p)).astype(np.float32) + 0.03 * fine)[:, None]

    # fresh fracture faces: paler, pinker inner stone without patina
    fr = sm(0.15, 0.6, fresh)
    fresh_c = np.array([0.76, 0.61, 0.46], np.float32) * (0.97 + 0.06 * fine)[:, None]
    col = col * (1.0 - 0.65 * fr[:, None]) + fresh_c * (0.65 * fr[:, None])

    # desert varnish: dark streaks running down steep faces from the exposed upper stone
    # warp the lookup first: thresholded value noise on its raw lattice prints square-edged blocks
    pw = p + np.stack([0.9 * _fbm(p, 0.22, 2, 31), 0.9 * _fbm(p, 0.22, 2, 32), 3.0 * _fbm(p, 0.12, 2, 33)], 1)
    streak = sm(0.2, 1.9, _fbm(pw, (1.1, 1.1, 0.03), 3, 9))
    brk = sm(-0.3, 0.9, _fbm(pw, (0.45, 0.45, 0.11), 2, 10))
    steep = sm(0.25, 0.75, 1.0 - np.abs(nz))
    hfac = 0.30 + 0.70 * sm(2.0, 28.0, z)
    low = sm(1.5, 4.5, z)
    varn = streak * brk * steep * hfac * low * (1.0 - fr)
    film = 0.18 * steep * hfac * low * (1.0 - fr) * (0.5 + 0.5 * sm(-1.0, 1.0, _fbm(p, 0.08, 2, 11)))
    vmix = np.clip(0.36 * varn + 0.30 * film, 0, 0.42)[:, None]
    col = col * (1.0 - vmix) + np.array([0.33, 0.22, 0.14], np.float32) * vmix

    # occlusion in creases, light wear on proud edges
    cav_d = sm(0.02, 0.22, cav)
    edge_l = sm(0.03, 0.25, -cav)
    col *= ((0.58 + 0.42 * np.clip(aov, 0, 1) ** 1.3) * (1.0 - 0.32 * cav_d) * (1.0 + 0.07 * edge_l))[:, None]

    # salt efflorescence wicking up from the sand line, plus dusting in upward-facing crevices
    top = np.maximum(btop * (1.0 + 0.4 * _fbm(p, (0.25, 0.25, 0.1), 2, 12)), 0.45 * btop + 0.3)
    band = 1.0 - np.clip((z - 0.25 * btop) / (top - 0.25 * btop), 0.0, 1.0) ** 1.5
    crust = _fbm(p, (1.6, 1.6, 2.8), 3, 13)
    salt = np.clip(band * (0.55 + 0.45 * sm(-0.8, 0.6, crust + 1.2 * band - 0.6)), 0, 1)
    dust = (0.35 * sm(0.55, 0.9, nz) * sm(0.05, 0.25, cav) * (1.0 - sm(0.6, 0.9, aov)) * (1.0 - fr)
            * sm(-0.2, 0.8, _fbm(p, 1.2, 2, 14)))
    salt = np.maximum(salt, dust)
    salt_c = np.array([0.91, 0.90, 0.86], np.float32) * (0.96 + 0.05 * fine)[:, None]
    col = col * (1.0 - 0.88 * salt[:, None]) + salt_c * (0.88 * salt[:, None])

    # sand-blasted lighter skirt on the windward side near the ground
    wdot = nrm[:, 0] * WIND_FROM.x + nrm[:, 1] * WIND_FROM.y
    abr = (1.0 - sm(1.0, 6.0, z)) * sm(0.1, 0.7, wdot)
    col *= (1.0 + 0.08 * abr)[:, None]
    col = np.clip(col, 0.0, 1.0)

    rough = np.clip(0.86 - 0.12 * varn + 0.04 * fr - 0.16 * salt + 0.03 * pits, 0.55, 0.95)
    crystal = _fbm(p, 9.0, 1, 15)
    scour = np.exp(-(((((z + 0.1 * x) / 0.23) % 1.0) - 0.5) / 0.12) ** 2) * sm(0.2, 0.7, wdot)
    h = (0.012 * wave - 0.025 * np.minimum(grooves, 1.2) + 0.0025 * fine - 0.012 * pits
         + 0.012 * salt * crystal - 0.008 * scour)

    def to_img(vals, fill):
        img = np.empty((res, res) + vals.shape[1:], np.float32)
        img[...] = fill
        img[idx] = vals
        return img

    col_img = to_img(col.astype(np.float32), col.mean(0))
    rough_img = to_img(rough.astype(np.float32), float(rough.mean()))
    h_img = to_img(h.astype(np.float32), float(h.mean()))
    nrm_img = nmap(h_img, 1.2 / (2.0 * texel_m)).astype(np.float32)

    col_im = _save_image_encoded("Hand_Sandstone_Color", col_img, fmt="JPEG", quality=92)
    _save_image_encoded("Hand_Sandstone_Roughness", rough_img, fmt="JPEG", quality=90, non_color=True)
    orm = np.dstack([np.ones_like(rough_img), rough_img, np.zeros_like(rough_img)])
    orm_im = _save_image_encoded("Hand_Sandstone_ORM", orm, fmt="JPEG", quality=90, non_color=True, keep_on_disk=False)
    nrm_im = _save_image_encoded("Hand_Sandstone_Normal", nrm_img, fmt="PNG", non_color=True)
    mat, nrm_node = _build_pbr_mat("Hand_Sandstone", col_im, orm_im, nrm_im, normal_strength=1.0)
    return mat, nrm_node, nrm_img


# ------------------------------------------------------------------------------------------ scale figure & GLB verification
def make_figure():
    """5.5-stud reference figure (excluded from the GLB)."""
    bm = bmesh.new()
    for sx in (-0.55, 0.55):
        bx(bm, sx, 0, 0, 0.95, 0.95, 2.0, bev=0.05)
    bx(bm, 0, 0, 2.0, 2.2, 1.1, 2.1, bev=0.08)
    for sx in (-1.6, 1.6):
        bx(bm, sx, 0, 2.1, 0.8, 0.8, 2.0, bev=0.05)
    bx(bm, 0, 0, 4.1, 1.3, 1.3, 1.4, bev=0.2)
    me = bpy.data.meshes.new("Ref_Figure")
    bm.to_mesh(me)
    bm.free()
    m = bpy.data.materials.new("RefFig")
    next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (0.85, 0.32, 0.12, 1.0)
    me.materials.append(m)
    o = bpy.data.objects.new("Ref_Figure_5.5studs", me)
    bpy.context.scene.collection.objects.link(o)
    return o


def _image_info_from_bytes(buf):
    if buf[:8] == b"\x89PNG\r\n\x1a\n":
        w, h = struct.unpack(">II", buf[16:24])
        return "PNG", [int(w), int(h)]
    if buf[:2] == b"\xff\xd8":
        i, n = 2, len(buf)
        while i + 4 < n:
            if buf[i] != 0xFF:
                i += 1
                continue
            while i < n and buf[i] == 0xFF:
                i += 1
            if i >= n:
                break
            marker = buf[i]
            i += 1
            if marker in (0xD8, 0xD9, 0x01) or (0xD0 <= marker <= 0xD7):
                continue
            seg_len = struct.unpack(">H", buf[i:i + 2])[0]
            if marker in (0xC0, 0xC1, 0xC2, 0xC3, 0xC5, 0xC6, 0xC7, 0xC9, 0xCA, 0xCB, 0xCD, 0xCE, 0xCF):
                h, w = struct.unpack(">HH", buf[i + 3:i + 7])
                return "JPEG", [int(w), int(h)]
            i += seg_len
        raise RuntimeError("Could not parse JPEG SOF dimensions")
    raise RuntimeError(f"Unsupported image header: {buf[:8]!r}")


def verify_glb(path):
    """Check every sub-mesh < TRI_CAP, every texture is TEX_SIZE square, GLB < 20 MB; report Y-up bboxes."""
    data = path.read_bytes()
    magic, _version, _total = struct.unpack_from("<4sII", data, 0)
    assert magic == b"glTF", f"Bad GLB magic: {magic!r}"
    json_len, json_type = struct.unpack_from("<II", data, 12)
    assert json_type == 0x4E4F534A
    g = json.loads(data[20:20 + json_len].decode("utf-8"))
    bin_off = 20 + json_len
    bin_len, bin_type = struct.unpack_from("<II", data, bin_off)
    assert bin_type == 0x004E4942
    bin_data = data[bin_off + 8:bin_off + 8 + bin_len]

    img_info = {}
    for idx, img in enumerate(g.get("images", [])):
        bv = g["bufferViews"][img["bufferView"]]
        off = bv.get("byteOffset", 0)
        fmt, sz = _image_info_from_bytes(bin_data[off:off + bv["byteLength"]])
        img_info[idx] = {"name": img.get("name", f"image_{idx}"), "format": fmt, "size_px": sz, "bytes": int(bv["byteLength"])}
        if sz != [TEX_SIZE, TEX_SIZE]:
            raise RuntimeError(f"Embedded image {img.get('name', idx)} is {sz}")

    subs = {}
    all_lo, all_hi = [1e9] * 3, [-1e9] * 3
    st_lo, st_hi = [1e9] * 3, [-1e9] * 3
    for node in g.get("nodes", []):
        if "mesh" not in node:
            continue
        t = node.get("translation", [0.0, 0.0, 0.0])
        s = node.get("scale", [1.0, 1.0, 1.0])
        mesh = g["meshes"][node["mesh"]]
        name = node.get("name") or mesh["name"]
        tris = 0
        mat_name = ""
        n_lo, n_hi = [1e9] * 3, [-1e9] * 3
        for prim in mesh["primitives"]:
            tris += g["accessors"][prim["indices"]]["count"] // 3
            acc = g["accessors"][prim["attributes"]["POSITION"]]
            for i in range(3):
                v0, v1 = acc["min"][i] * s[i] + t[i], acc["max"][i] * s[i] + t[i]
                n_lo[i], n_hi[i] = min(n_lo[i], v0, v1), max(n_hi[i], v0, v1)
            mat_name = g["materials"][prim["material"]]["name"]
        if tris >= TRI_CAP:
            raise RuntimeError(f"Sub-mesh {name} has {tris} tris >= {TRI_CAP}")
        for i in range(3):
            all_lo[i], all_hi[i] = min(all_lo[i], n_lo[i]), max(all_hi[i], n_hi[i])
            if name.split("__")[-1].startswith("Hand_") and not name.endswith("Hand_Salt"):
                st_lo[i], st_hi[i] = min(st_lo[i], n_lo[i]), max(st_hi[i], n_hi[i])
        subs[name] = {"tris": tris, "material": mat_name,
                      "size_yup": [round(n_hi[i] - n_lo[i], 2) for i in range(3)]}
    total_bytes = len(data)
    if total_bytes >= GLB_BYTE_CAP:
        raise RuntimeError(f"GLB size {total_bytes} >= {GLB_BYTE_CAP}")
    return {
        "glb_path": str(path), "glb_bytes": total_bytes, "sub_meshes": subs,
        "tris_total": sum(v["tris"] for v in subs.values()),
        "glb_bbox_min_yup": [round(x, 2) for x in all_lo], "glb_bbox_max_yup": [round(x, 2) for x in all_hi],
        "statue_bbox_min_yup": [round(x, 2) for x in st_lo], "statue_bbox_max_yup": [round(x, 2) for x in st_hi],
        "statue_size_yup": [round(st_hi[i] - st_lo[i], 2) for i in range(3)],
        "embedded_images": img_info,
    }


# ------------------------------------------------------------------------------------------ lighting & renders
def render_views(sc, cam, ground, fig, digits, rubble_center):
    g_bsdf = next(n for n in ground.data.materials[0].node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    g_bsdf.inputs["Base Color"].default_value = (0.78, 0.76, 0.70, 1.0)
    g_bsdf.inputs["Roughness"].default_value = 0.74
    ground.scale = (600, 600, 1)
    bg = next(n for n in sc.world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (0.50, 0.58, 0.68, 1.0)
    bg.inputs["Strength"].default_value = 0.44
    sun = bpy.data.objects["sun"]
    sun.data.energy = 4.2
    sun.data.color = (1.0, 0.88, 0.70)
    sun.data.angle = math.radians(0.85)
    sun.rotation_euler = (math.radians(62.0), math.radians(8.0), math.radians(-40.0))
    try:
        sc.view_settings.view_transform = "AgX"
    except Exception:
        pass
    sc.view_settings.exposure = -0.30
    fig.location = Vector((22.0, -12.0, 0.0))
    fig.rotation_euler = (0.0, 0.0, math.radians(-24.0))
    res = (1280, 960)
    shoot(sc, cam, Vector((-36.0, -76.0, 24.0)), Vector((0.5, -2.0, 20.0)), 35.0, CAP / "hand_3q_hero.png", res=res)
    shoot(sc, cam, Vector((-10.0, -46.0, 2.6)), Vector((1.0, -2.0, 22.0)), 22.0, CAP / "hand_worms_eye.png", res=res)
    shoot(sc, cam, Vector((0.0, -14.0, 100.0)), Vector((0.5, -2.5, 10.0)), 38.0, CAP / "hand_top.png", res=res)
    shoot(sc, cam, Vector((1.0, -86.0, 22.0)), Vector((1.0, -1.5, 21.0)), 38.0, CAP / "hand_front.png", res=res)
    shoot(sc, cam, Vector((6.0, 84.0, 24.0)), Vector((0.0, 0.0, 21.0)), 38.0, CAP / "hand_back.png", res=res)
    shoot(sc, cam, Vector((-28.0, -101.0, 22.0)), Vector((0.0, 0.0, 20.0)), 50.0, CAP / "hand_far_100.png", res=res)
    fig.hide_render = True
    knuck = pose(Vector((0.0, 2.5, 25.5)))
    shoot(sc, cam, Vector((-26.0, 28.0, 44.0)), knuck, 40.0, CAP / "hand_closeup_knuckles.png", res=res)
    palm_c = pose(Vector((2.0, -3.0, 17.0)))
    shoot(sc, cam, Vector((14.0, -34.0, 16.0)), palm_c, 35.0, CAP / "hand_closeup_palm.png", res=res)
    tip = pose(digits["middle"].frame(digits["middle"].L - 1.5)[0])
    shoot(sc, cam, tip + Vector((9.0, 15.0, 5.0)), tip + Vector((-1.5, 0.0, -2.0)), 35.0, CAP / "hand_closeup_nails.png", res=res)
    shoot(sc, cam, Vector((rubble_center.x + 9.0, rubble_center.y - 13.0, 7.0)), rubble_center + Vector((0, 0, 1.0)),
          35.0, CAP / "hand_closeup_rubble.png", res=res)
    fig.hide_render = False


# ------------------------------------------------------------------------------------------ main
def _export_glb(objs, glb_path):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.gltf(filepath=str(glb_path), export_format="GLB", use_selection=True,
                              export_apply=False, export_image_format="AUTO")


def main():
    (OUT / "maps").mkdir(parents=True, exist_ok=True)
    CAP.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    MATS.clear()
    PIECES.clear()

    salt_mat, salt_nrm_node, salt_nrm_arr = build_saltcrust_mat()
    stone_tmp = bpy.data.materials.new("Hand_Sandstone")
    objs, digits, rubble_center = build_stone_hand(stone_tmp, salt_mat)
    stone_objs = [objs[k] for k in ("Hand_Palm", "Hand_Fingers", "Hand_Thumb", "Hand_Wrist", "Finger_Rubble")]

    sc, cam, ground = setup_render()  # sun/world/ground exist before export but are never selected
    sand_mat, sand_nrm_node, sand_nrm_arr = bake_sandstone(stone_objs, stone_objs + [objs["Hand_Salt"]])
    for o in stone_objs:
        o.data.materials[0] = sand_mat

    lo = Vector((min(v.co.x for o in stone_objs[:4] for v in o.data.vertices),
                 min(v.co.y for o in stone_objs[:4] for v in o.data.vertices), 0.0))
    hi = Vector((max(v.co.x for o in stone_objs[:4] for v in o.data.vertices),
                 max(v.co.y for o in stone_objs[:4] for v in o.data.vertices),
                 max(v.co.z for o in stone_objs[:4] for v in o.data.vertices)))
    print(f"BBOX | statue above ground x[{lo.x:.2f},{hi.x:.2f}] y[{lo.y:.2f},{hi.y:.2f}] top z={hi.z:.2f} "
          f"-> {hi.x - lo.x:.2f} wide x {hi.y - lo.y:.2f} deep x {hi.z:.2f} tall", flush=True)

    export_objs = stone_objs + [objs["Hand_Salt"]]
    glb_path = OUT / f"{PIECE}.glb"
    _export_glb(export_objs, glb_path)
    if glb_path.stat().st_size >= GLB_BYTE_CAP:
        print(f"GLB {glb_path.stat().st_size} B with PNG normals; re-encoding normals as JPEG q95", flush=True)
        sand_nrm_node.image = _save_image_encoded("Hand_Sandstone_Normal", sand_nrm_arr, fmt="JPEG", quality=95, non_color=True)
        salt_nrm_node.image = _save_image_encoded("Hand_SaltCrust_Normal", salt_nrm_arr, fmt="JPEG", quality=95, non_color=True)
        _export_glb(export_objs, glb_path)
    report = verify_glb(glb_path)

    fig = make_figure()
    render_views(sc, cam, ground, fig, digits, rubble_center)

    for name, info in report["sub_meshes"].items():
        print(f"SUBMESH | {name} | tris={info['tris']} | material={info['material']} | size_yup={info['size_yup']}", flush=True)
    print(f"GLB_SIZE_BYTES | {report['glb_bytes']}", flush=True)
    print("GLB_REPORT_JSON " + json.dumps(report), flush=True)
    print("STONE_HAND_OK", flush=True)


if __name__ == "__main__":
    try:
        main()
    except Exception:
        traceback.print_exc()
        sys.exit(1)
