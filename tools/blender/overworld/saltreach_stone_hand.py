"""Saltreach Giant Stone Hand hero landmark (headless Blender procedural generator, v2).

Run from repo root:
  "/c/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --factory-startup --python tools/blender/overworld/saltreach_stone_hand.py -- work/vesperhold-claude/saltreach-hand-v2 outputs/claude-open-world-2026-11-14/kit/saltreach

Units: 1 BU = 1 stud (0.28 m). Pivot at ground centre (X=0, Y=0, Z=0 at the desert salt surface; the buried
forearm and lower ulnar palm continue below Z=0). Palm faces Blender -Y (glTF +Z); Blender +Z is up (glTF +Y).
Right hand tilted diagonally ~34 deg in salt and sand, no plinth or slab base, with snapped ring and pinky
fingers whose mated conchoidal pieces lie half-buried nearby as separate Spalls sub-meshes.

Sub-meshes (each < 18000 tris, roots limited to Hand, Finger, Spalls):
  Saltreach_Stone_Hand__Hand_Palm          palm, knuckle ridge, creases, tendons, wind-scoured grooves
  Saltreach_Stone_Hand__Hand_Wrist         diagonally buried forearm and lower carpal transition (no plinth)
  Saltreach_Stone_Hand__Hand_Fingers       intact index and middle fingers
  Saltreach_Stone_Hand__Finger_Stumps      snapped ring and pinky stumps with conchoidal break faces
  Saltreach_Stone_Hand__Hand_Thumb         cantilevered thumb
  Saltreach_Stone_Hand__Spalls_Ring_Finger fallen middle+distal ring finger with mated break face
  Saltreach_Stone_Hand__Spalls_Pinky_Tip   fallen distal pinky segment with mated break face
  Saltreach_Stone_Hand__Spalls_Shards      angular conchoidal stone spalls around the impact zones
  Saltreach_Stone_Hand__Hand_Salt          asymmetric wind-drifted salt banks and hollow crusts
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
TARGET_CAP = Path(_cli[1]).resolve() if len(_cli) > 1 else TARGET_OUT

# Load shared helpers from slice_kit.py without executing its main().
_slice_src = (HERE.parent / "slice_kit.py").read_text(encoding="utf-8")
exec(compile(_slice_src.rsplit("\nmain()", 1)[0], "slice_kit.py", "exec"), globals())

OUT = TARGET_OUT
CAP = TARGET_CAP
TAU = 2.0 * math.pi
TEX_SIZE = 2048
GLB_BYTE_CAP = 20_000_000
PIECE = "Saltreach_Stone_Hand"

# Pose and scale: ~34 deg diagonal burial tilt, scaled for 54-57 stud peak above Z=0.
SCALE = 1.68
Z_W = 11.5
BURY_ROLL = math.radians(-26.0)     # tilts hand toward pinky (-X), sinking ulnar palm
BURY_PITCH = math.radians(18.5)     # tips palm skyward toward -Y viewer
BURY_YAW = math.radians(-11.0)      # breaks strict axis alignment
WRIST_EXT = math.radians(5.0)       # subtle natural extension above the buried wrist
BURY_Z_OFFSET = -15.8               # sinks wrist and lower-ulnar palm into the desert floor

# Single canyon wind direction: arrives from front-left (-X, -Y) and sweeps toward (+X, +Y).
WIND_FROM = Vector((-0.88, -0.47, 0.0)).normalized()
WIND_DIR = -WIND_FROM
_BURY_ROT = (
    Matrix.Rotation(BURY_YAW, 3, "Z")
    @ Matrix.Rotation(-BURY_PITCH, 3, "X")
    @ Matrix.Rotation(BURY_ROLL, 3, "Y")
)
_PIV = Vector((0.0, 0.0, Z_W))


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
    w = _smoothstep(Z_W - 1.5, Z_W + 4.5, p.z)
    q = p.copy()
    if w > 0.0:
        q = _PIV + Matrix.Rotation(-WRIST_EXT * w, 3, "X") @ (q - _PIV)
    return _PIV + _BURY_ROT @ (q - _PIV)


def pose(p):
    v = _pose_raw(p) * SCALE
    v.z += BURY_Z_OFFSET
    return v


def pose_dir(p, v):
    return (_pose_raw(p + v * 0.01) - _pose_raw(p)).normalized()


def _wind_scour_depth(pw, nw):
    """Unidirectional wind-scoured yardang flute depth (in design units) along WIND_DIR."""
    if pw.z < -2.0:
        return 0.0
    wdot = nw.x * WIND_FROM.x + nw.y * WIND_FROM.y
    # Deepest on windward faces and glancing palm/flank planes, minimal on sheltered leeward backs.
    exp_w = _smoothstep(-0.42, 0.15, wdot) * (0.48 + 0.52 * _smoothstep(0.05, 0.72, wdot))
    if exp_w <= 0.001:
        return 0.0
    # Saltation zone peaks between 2 and 32 studs above the desert floor, tapers near fingertips.
    h_env = _smoothstep(-1.5, 2.5, pw.z) * (1.0 - 0.48 * _smoothstep(26.0, 56.0, pw.z))
    if h_env <= 0.001:
        return 0.0
    along = pw.x * WIND_DIR.x + pw.y * WIND_DIR.y
    across = -pw.x * WIND_DIR.y + pw.y * WIND_DIR.x
    # Parallel flutes lift slightly (~6 deg) along the wind streamline.
    s_g = pw.z - 0.11 * along + 0.34 * noise.noise(Vector((along * 0.028, across * 0.07, pw.z * 0.055)))
    n_len = 0.58 + 0.42 * noise.noise(Vector((along * 0.032, across * 0.14, pw.z * 0.20)) + Vector((4.1, 1.7, 2.3)))
    ph1 = (s_g / 3.4) % 1.0
    ph2 = ((s_g + 0.85) / 1.55) % 1.0
    g1 = math.exp(-(((ph1 - 0.5) / 0.16) ** 2))
    g2 = 0.46 * math.exp(-(((ph2 - 0.5) / 0.18) ** 2))
    return (0.58 * g1 + 0.24 * g2) * exp_w * h_env * max(0.30, n_len)


def _chip(p, o, n, k):
    """Conchoidal spall scar: shallow paraboloid facet with subtle radial arrest ripple."""
    rel = p - o
    h = rel.dot(n)
    if h <= 0.0:
        return p, 0.0
    t2 = max(0.0, rel.length_squared - h * h)
    r = math.sqrt(t2)
    ripple = 0.018 * math.sin(r * 5.2) * _smoothstep(0.15, 1.1, r)
    excess = h - (k * t2 + ripple)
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


# Texture saving and glTF-clean PBR material builder.
def _save_image_encoded(name, arr, fmt="JPEG", quality=90, non_color=False, keep_on_disk=True):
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
    """Hand_SaltCrust: wind-rippled salt and bleached desert sand crust with crystal sparkle."""
    n = TEX_SIZE
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    u = xx / n
    v = yy / n

    drift_broad = field(n, 1.85, 621).astype(np.float32)
    ripple_a = field(n, 1.35, 622, stretch=9.0).astype(np.float32)
    ripple_b = field(n, 1.10, 623, stretch=16.0).astype(np.float32)
    cryst_fine = field(n, 0.16, 624).astype(np.float32)
    cryst_micro = field(n, 0.05, 625).astype(np.float32)
    dust_n = field(n, 1.65, 626, stretch=4.2).astype(np.float32)

    w_phase = v * 8.0 + 0.08 * drift_broad + 0.03 * np.sin(TAU * u * 2.0)
    soft_ridge = (
        0.50 * np.sin(TAU * w_phase)
        + 0.24 * np.sin(TAU * (v * 18.0 - 0.06 * drift_broad + 0.25))
        + 0.34 * np.tanh(ripple_a * 0.72)
        + 0.18 * np.tanh(ripple_b * 0.65)
    )
    ridge_t = np.clip(0.5 + 0.30 * soft_ridge, 0.0, 1.0)
    sparkle_hi = np.clip((cryst_micro - 1.40) * 1.4, 0.0, 1.0)
    sparkle_lo = np.clip((-cryst_micro - 1.55) * 1.2, 0.0, 1.0)

    salt_bright = np.array([0.94, 0.92, 0.87], dtype=np.float32)
    salt_mid = np.array([0.86, 0.83, 0.77], dtype=np.float32)
    salt_cool = np.array([0.77, 0.79, 0.80], dtype=np.float32)
    sand_dust = np.array([0.81, 0.72, 0.58], dtype=np.float32)

    col = salt_mid * (1.0 - ridge_t[..., None]) + salt_bright * ridge_t[..., None]
    hollow_m = np.clip((0.46 - ridge_t) * 1.05 + 0.12 * np.tanh(drift_broad * 0.6), 0.0, 0.34)[..., None]
    col = col * (1.0 - hollow_m) + salt_cool * hollow_m
    dust_m = np.clip((dust_n - 0.75) * 0.55, 0.0, 0.38)[..., None]
    col = col * (1.0 - dust_m) + sand_dust * dust_m
    col = np.clip(col + 0.055 * sparkle_hi[..., None] - 0.045 * sparkle_lo[..., None] + 0.020 * cryst_fine[..., None], 0.0, 1.0)

    h = (0.52 + 0.105 * soft_ridge + 0.045 * drift_broad + 0.038 * cryst_fine + 0.028 * sparkle_hi - 0.020 * sparkle_lo).astype(np.float32)
    rough = 0.58 - 0.10 * sparkle_hi + 0.05 * hollow_m[..., 0] + 0.08 * dust_m[..., 0] - 0.025 * np.clip(cryst_fine, -1.0, 1.0)
    rough = np.clip(rough, 0.44, 0.72).astype(np.float32)
    norm_arr = nmap(h, 4.8).astype(np.float32)

    col_im = _save_image_encoded("Hand_SaltCrust_Color", col, fmt="JPEG", quality=90)
    _save_image_encoded("Hand_SaltCrust_Roughness", rough, fmt="JPEG", quality=90, non_color=True)
    orm_arr = np.dstack([np.zeros_like(rough), rough, np.zeros_like(rough)])
    orm_im = _save_image_encoded("Hand_SaltCrust_ORM", orm_arr, fmt="JPEG", quality=90, non_color=True, keep_on_disk=False)
    nrm_im = _save_image_encoded("Hand_SaltCrust_Normal", norm_arr, fmt="JPEG", quality=95, non_color=True)
    mat, nrm_node = _build_pbr_mat("Hand_SaltCrust", col_im, orm_im, nrm_im, normal_strength=0.95)
    return mat, nrm_node, norm_arr


# Palm and buried forearm anatomy.
PK_Z = [-5.0, -2.0, 1.0, 4.0, 7.0, 9.5, 11.5, 13.5, 16.5, 19.5, 22.5, 24.8, 26.4, 28.0]
PK_A = [7.6, 7.3, 6.9, 6.5, 6.3, 6.45, 7.15, 8.35, 9.15, 9.45, 9.45, 9.25, 9.0, 8.7]
PK_BD = [5.4, 5.2, 4.9, 4.6, 4.35, 4.1, 3.75, 3.45, 3.2, 3.05, 2.9, 2.8, 2.7, 2.65]
PK_BP = [5.4, 5.2, 4.9, 4.6, 4.3, 4.05, 3.65, 3.4, 3.2, 3.0, 2.7, 2.45, 2.25, 2.2]
PK_N = [2.05, 2.05, 2.05, 2.05, 2.05, 2.15, 2.38, 2.62, 2.78, 2.85, 2.85, 2.85, 2.85, 2.85]

KN_X = [-9.6, -5.8, -1.95, 2.0, 6.0, 9.6]
KN_Z = [22.2, 24.8, 26.8, 27.5, 26.6, 24.4]
Z_TOP_MID = 27.5
CLOSE0, CLOSE1 = 26.4, 28.0
FINGER_X = {"index": 6.45, "middle": 2.15, "ring": -2.20, "pinky": -6.55}
WEB_X = tuple((a + b) * 0.5 for a, b in zip(list(FINGER_X.values())[:-1], list(FINGER_X.values())[1:]))


def palm_keys(zl):
    return (float(np.interp(zl, PK_Z, PK_A)), float(np.interp(zl, PK_Z, PK_BD)),
            float(np.interp(zl, PK_Z, PK_BP)), float(np.interp(zl, PK_Z, PK_N)))


def ztop(x):
    return float(np.interp(x, KN_X, KN_Z))


def ztop_web(x):
    return ztop(x) - sum(0.68 * math.exp(-((x - xw) / 0.88) ** 2) for xw in WEB_X)


# Carved palm lines in (x, z): life line, head line, heart line, wrist folds, fate line.
_CREASES = [
    (_poly_prep([(7.8, 19.4), (5.3, 18.1), (3.4, 16.0), (2.3, 13.6), (1.9, 11.5), (1.5, 10.1)]), 0.42),
    (_poly_prep([(7.6, 19.6), (4.6, 19.0), (1.0, 18.3), (-2.6, 17.5), (-5.8, 16.5)]), 0.34),
    (_poly_prep([(-8.8, 21.0), (-5.6, 21.5), (-2.5, 22.1), (0.6, 22.8), (2.9, 23.8), (3.9, 24.6)]), 0.36),
    (_poly_prep([(-4.4, 10.4), (0.0, 10.1), (4.4, 10.5)]), 0.22),
    (_poly_prep([(0.3, 11.6), (0.05, 15.6), (-0.45, 19.8)]), 0.16),
]
_TENDONS = [_poly_prep([(0.35 * xf, 11.2), (0.95 * xf, ztop(xf) - 1.8)]) for xf in FINGER_X.values()]


def palm_point_raw(zl, phi):
    a, bd, bp, n = palm_keys(zl)
    c, s = math.cos(phi), math.sin(phi)
    # Round off the windward (-X) flank to reflect millennia of sand abrasion.
    wind_side = _smoothstep(0.15, -0.75, c)
    n_eff = n - 0.55 * wind_side * (1.0 - 0.45 * _smoothstep(23.0, 27.5, zl))
    ex = 2.0 / max(1.9, n_eff)
    xb = a * _spow(c, ex)
    yb = (bd if s >= 0.0 else bp) * _spow(s, ex)
    # Abrade windward outer border slightly inward so the ulnar flank feels wind-worn.
    xb += 0.35 * wind_side * _smoothstep(8.0, 22.0, zl) * (1.0 - _smoothstep(24.0, 27.8, zl))
    if zl > CLOSE0:
        u = (zl - CLOSE0) / (CLOSE1 - CLOSE0)
        yb *= max(math.sqrt(max(0.0, 1.0 - u * u)), 0.05)
        xb *= 1.0 - 0.16 * u * u
    z = zl + _smoothstep(19.5, Z_TOP_MID, zl) * (ztop_web(xb) - Z_TOP_MID)
    x = xb

    wp = _smoothstep(0.30, -0.45, s)
    wd = _smoothstep(-0.30, 0.45, s)
    wpr = _smoothstep(0.55, -0.20, s)
    crisp_fac = 1.0 - 0.42 * wind_side
    d = 0.0
    # Palmar mounds and deep cupped centre.
    d += 2.3 * _g2(x, z, 5.5, 13.8, 2.6, 3.5) * wpr
    d += 1.35 * _g2(x, z, -6.3, 15.0, 2.3, 4.4) * wpr * (0.78 + 0.22 * crisp_fac)
    for xf in FINGER_X.values():
        d += 0.56 * _g2(x, z, xf, ztop(xf) - 2.3, 1.35, 1.15) * wp
    d -= 0.72 * _g2(x, z, -0.2, 17.6, 3.2, 3.4) * wp
    if wp > 0.0:
        for prep, depth in _CREASES:
            dist, u = _poly_dist(x, z, prep)
            if dist < 1.6:
                d -= 1.55 * depth * crisp_fac * math.exp(-((dist / 0.44) ** 2)) * math.sin(math.pi * u) ** 0.5 * wp
    # Dorsal knuckles, extensor tendons, and wrist bones.
    if wd > 0.0:
        for xf in FINGER_X.values():
            d += 0.88 * _g2(x, z, xf, ztop(xf) - 1.0, 1.25, 1.35) * wd
        for prep in _TENDONS:
            dist, u = _poly_dist(x, z, prep)
            if dist < 1.4:
                d += 0.36 * crisp_fac * math.exp(-((dist / 0.48) ** 2)) * math.sin(math.pi * u) ** 0.7 * wd
        d += 0.48 * _g2(x, z, -5.8, 9.6, 1.1, 1.1) * _smoothstep(0.2, -0.6, c) * wd
    # Carpal flexor ridges on the upper forearm emerging near the radial side.
    if zl < 11.5:
        fw = _smoothstep(-1.0, 4.5, zl) * (1.0 - _smoothstep(9.0, 12.0, zl))
        d += 0.28 * fw * wp * (math.exp(-(((x - 1.5) / 1.1) ** 2)) + math.exp(-(((x + 1.4) / 1.1) ** 2)))
    d += 0.50 * _g2(x, z, 8.6, 19.6, 1.65, 2.7) * _smoothstep(-0.2, 0.5, c) * _smoothstep(-0.4, 0.3, s)

    p = Vector((xb + c * d, yb + s * d, z))
    # Unidirectional geometric wind scouring evaluated in posed world coordinates.
    pw = pose(p)
    nw = pose_dir(p, Vector((c, s, 0.0)))
    scour = _wind_scour_depth(pw, nw)
    if scour > 0.0:
        p = Vector((p.x - c * scour, p.y - s * scour, p.z))
    return p


def _palm_chip_specs():
    raw = [
        (19.2, math.pi, (-0.90, -0.22, 0.36), 0.72, 0.055),    # ulnar border spall scar
        (23.8, 0.45, (0.75, 0.55, 0.35), 0.52, 0.075),        # dorsal shoulder above index knuckle
        (14.5, -2.10, (-0.55, -0.78, -0.25), 0.55, 0.070),    # palmar-ulnar flank scar
        (21.5, -0.35, (0.85, -0.45, 0.25), 0.42, 0.080),      # radial border impact chip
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
        fresh = max(fresh, 0.42 * _smoothstep(0.02, 0.14, ex))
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


def build_palm(bm, n_circ=112):
    fl = _fresh_layer(bm)
    zs = (list(np.arange(8.0, 10.5, 0.55)) + list(np.arange(10.5, 24.8, 0.34))
          + list(np.arange(24.8, 26.4, 0.32)) + [26.4, 26.9, 27.3, 27.6, 27.85, 27.98])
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
    # Close the flattened top ring as a ridge strip so web saddles never fold backfaces.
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


def build_forearm(bm, n_circ=80):
    """Weathered buried forearm continuing diagonally underground (no plinth or slab base)."""
    fl = _fresh_layer(bm)
    zs = [-5.0, -3.5, -2.0, -0.5, 0.8, 1.8, 2.8, 3.8, 4.8, 5.8, 6.8, 7.6, 8.2]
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
    _fan(bm, rings[0], bm.verts.new(Vector((0.0, 0.0, -5.0))), flip=True)


# Mated conchoidal fracture heightfield for snapped fingers.
def _conchoidal_height(u_s, u_d, rx, ry, seed=0):
    """True conchoidal stone cleavage: tilted shell dish, radial arrest ribs, and one crisp step."""
    nx = u_s / max(rx, 0.1)
    ny = u_d / max(ry, 0.1)
    r2 = min(1.25, nx * nx + ny * ny)
    # Tilt down toward palmar (-d) so the dished break face opens toward the viewer and sun.
    ox, oy = (-0.62, 0.35) if seed == 0 else (-0.48, 0.40)
    d_imp = math.hypot(nx - ox, ny - oy)
    if seed == 0:
        tilt = 0.36 * nx + 0.56 * ny
        step = 0.18 * math.tanh(5.4 * (nx * 0.65 - ny * 0.58 - 0.06))
    else:
        tilt = -0.32 * nx + 0.52 * ny
        step = 0.15 * math.tanh(5.0 * (nx * 0.52 + ny * 0.68 + 0.04))
    dish = -0.26 * (1.0 - min(1.0, r2))
    ribs = 0.055 * math.sin(d_imp * 13.0 + seed * 1.4) * _smoothstep(0.16, 0.88, d_imp)
    grain = 0.025 * math.sin(u_s * 4.8 + 0.7 + seed) * math.cos(u_d * 5.4 - 0.4)
    return tilt + dish + step + ribs + grain


class Digit:
    """Lofted carved digit with windward edge rounding, unidirectional scour, and mated fracture caps."""

    def __init__(self, name, base, dir0, dorsal0, lens, flex, rx0, ry0, embed, tipfac=0.76, roll=0.0,
                 n_sup=2.55, thumb=False, chips=(), n_circ=36, nail_half=0.80, frac_seed=0):
        self.name = name
        self.lens = list(lens)
        self.L = float(sum(lens))
        self.J = [0.0, lens[0], lens[0] + lens[1]]
        self.rx0, self.ry0, self.embed = rx0, ry0, embed
        self.tipfac, self.n_sup, self.thumb, self.n_circ = tipfac, n_sup, thumb, n_circ
        self.nail_half = nail_half
        self.frac_seed = frac_seed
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
        flare = 1.0 + 0.22 * _smoothstep(0.0, -self.embed, s) if s < 0.0 else 1.0
        bulge = sum(0.07 * math.exp(-(((s - jz) / (0.42 * self.rx0)) ** 2)) for jz in self.J[1:])
        waist = 0.0
        for i, ln in enumerate(self.lens):
            a = self.J[i]
            if a <= s <= a + ln and s >= 0.0:
                waist = -0.035 * math.sin(math.pi * (s - a) / ln)
        return self.rx0 * w * flare * (1.0 + bulge + waist), self.ry0 * w * flare * (1.0 + 0.65 * bulge + 0.6 * waist)

    def point(self, s, phi, use_chips=True, apply_scour=True):
        cen, b, dvec = self.frame(s)
        rx, ry = self.radii(s)
        c, sn = math.cos(phi), math.sin(phi)
        # Soften superellipse corners on the windward side of the shaft.
        rad_dir = (self.side * c + dvec * sn).normalized()
        nw_approx = pose_dir(cen, rad_dir)
        wind_exp = _smoothstep(0.05, 0.75, nw_approx.dot(WIND_FROM))
        j3, l3 = self.J[2], self.lens[2]
        n_eff = self.n_sup + (0.5 * _smoothstep(j3, j3 + 0.4 * l3, s) if sn > 0.0 else 0.0) - 0.50 * wind_exp
        ex = 2.0 / max(1.9, n_eff)
        x = rx * _spow(c, ex)
        y = ry * _spow(sn, ex)
        wd = max(0.0, sn) ** 1.5
        wp = max(0.0, -sn) ** 1.3
        crisp = 1.0 - 0.35 * wind_exp

        kn = sum(0.13 * math.exp(-(((s - (jz - 0.1 * self.rx0)) / (0.5 * self.rx0)) ** 2)) for jz in self.J[1:])
        if not self.thumb:
            kn += 0.15 * math.exp(-(((s + 0.25) / (0.7 * self.rx0)) ** 2))
        y += self.ry0 * kn * crisp * wd

        pad = 0.0
        for i, ln in enumerate(self.lens):
            a = self.J[i]
            if a <= s <= a + ln:
                pad = (0.18 if i == 2 else 0.11) * math.sin(math.pi * (s - a) / ln) ** 0.9
        if self.thumb:
            crease = sum(0.18 * math.exp(-(((s - jz) / 0.17) ** 2)) for jz in self.J[1:])
        else:
            j1, j2 = self.J[1], self.J[2]
            crease = (0.21 * math.exp(-(((s - 0.45 * self.rx0) / 0.17) ** 2))
                      + 0.18 * math.exp(-(((s - (j1 - 0.17)) / 0.15) ** 2))
                      + 0.18 * math.exp(-(((s - (j1 + 0.17)) / 0.15) ** 2))
                      + 0.18 * math.exp(-(((s - j2) / 0.16) ** 2)))
        y -= ry * (pad - crease * crisp) * wp

        sn0 = j3 + 0.30 * l3
        sn1 = self.s_tip0 + 0.55 * self.tip_len
        if sn > 0.0 and sn0 - 0.4 < s < sn1 + 0.3:
            ua = abs(_wrap_angle(phi - math.pi * 0.5)) / self.nail_half
            us = (s - sn0) / (sn1 - sn0)
            dsg = min(us - 0.12 * ua * ua, 1.0 - ua, (1.0 - us) * 1.5)
            plate = _smoothstep(-0.03, 0.07, dsg)
            groove = math.exp(-(((dsg + 0.07) / 0.09) ** 2)) * (1.0 - _smoothstep(0.85, 1.05, us))
            y += ry * (0.09 * plate - 0.085 * groove) * (0.7 + 0.3 * crisp)

        off = 0.0
        if s > self.s_tip0:
            u = (s - self.s_tip0) / self.tip_len
            f = math.sqrt(max(0.0, 1.0 - u * u))
            x *= f ** 0.85
            y *= f if y > 0.0 else f ** 0.7
            off = -0.14 * self.ry0 * self.tipfac * u * u

        p = cen + self.side * x + dvec * (y + off)
        if apply_scour and s > -0.5:
            pw = pose(p)
            scour = _wind_scour_depth(pw, nw_approx) * 0.72
            if scour > 0.0:
                p = p - rad_dir * scour

        fresh = 0.0
        if use_chips:
            for o, n, k in self.chips:
                p, exc = _chip(p, o, n, k)
                fresh = max(fresh, 0.42 * _smoothstep(0.02, 0.12, exc))
        return p, fresh, (x, y), (cen, b, dvec)

    def s_samples(self, s0, s1, tip, fracture_start=False, fracture_end=False):
        pts = set(float(v) for v in np.arange(s0, s1, 0.50))
        for jz in self.J:
            for dd in (-0.36, -0.17, -0.05, 0.07, 0.19, 0.36):
                pts.add(jz + dd)
        pts.update(float(v) for v in np.arange(self.J[2], self.s_tip0, 0.24))
        if tip:
            for u in (0.15, 0.3, 0.45, 0.58, 0.7, 0.8, 0.88, 0.94, 0.98):
                pts.add(self.s_tip0 + u * self.tip_len)
        # Keep adjacent shaft rings clear of the tilted conchoidal fracture rim so quads never fold back.
        lo_cut = s0 + 0.95 if fracture_start else s0 - 1e-6
        hi_cut = s1 - 0.95 if fracture_end else s1 + 1e-6
        kept = [p for p in pts if lo_cut <= p <= hi_cut]
        kept.append(s0)
        if not tip:
            kept.append(s1)
        out = []
        for v in sorted(kept):
            if not out or v - out[-1] > 0.05:
                out.append(v)
        if not tip and abs(out[-1] - s1) > 1e-6:
            out[-1] = s1
        return out

    def phis(self):
        n = self.n_circ
        return [t - 0.18 * math.sin(2.0 * (t - math.pi * 0.5)) for t in (TAU * k / n for k in range(n))]

    def build(self, bm, s0=None, s1=None, fracture_end=False, fracture_start=False, apply_scour=True):
        fl = _fresh_layer(bm)
        s0 = -self.embed if s0 is None else s0
        tip = s1 is None
        s1 = self.L if s1 is None else s1
        phis = self.phis()
        rings = []
        for s in self.s_samples(s0, s1, tip, fracture_start=fracture_start, fracture_end=fracture_end):
            ring = []
            frac_ring = (fracture_end and abs(s - s1) < 1e-6) or (fracture_start and abs(s - s0) < 1e-6)
            cen_s, b_s, d_s = self.frame(s)
            rx_s, ry_s = self.radii(s)
            for phi in phis:
                p, fr, (_lx, _ly), _frm = self.point(s, phi, apply_scour=apply_scour and not frac_ring)
                if frac_ring:
                    rel = p - cen_s
                    us, ud = rel.dot(self.side), rel.dot(d_s)
                    # Project cleanly onto the cross-section plane first so rim and cap share exact coordinates.
                    p = cen_s + self.side * us + d_s * ud + b_s * _conchoidal_height(us, ud, rx_s, ry_s, seed=self.frac_seed)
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
        rim_uv = [((v.co - cen).dot(self.side), (v.co - cen).dot(d)) for v in ring]
        prev = ring
        for fr in (0.84, 0.66, 0.48, 0.30, 0.16, 0.06):
            cur = []
            for us0, ud0 in rim_uv:
                us, ud = us0 * fr, ud0 * fr
                h = _conchoidal_height(us, ud, rx, ry, seed=self.frac_seed)
                nv = bm.verts.new(cen + self.side * us + d * ud + b * h)
                nv[fl] = 1.0
                cur.append(nv)
            n = len(ring)
            for k in range(n):
                k2 = (k + 1) % n
                q = (prev[k], prev[k2], cur[k2], cur[k])
                bm.faces.new(q if outward else q[::-1])
            prev = cur
        apex = bm.verts.new(cen + b * _conchoidal_height(0.0, 0.0, rx, ry, seed=self.frac_seed))
        apex[fl] = 1.0
        _fan(bm, prev, apex, flip=not outward)


def make_digits():
    def finger(name, splay_deg, flex_deg, lens, rx, ry, roll_deg=0.0, chips=(), n_circ=36, frac_seed=0):
        xf = FINGER_X[name]
        sp = math.radians(splay_deg)
        base = Vector((xf, 0.12, ztop(xf) - 0.5))
        return Digit(name, base, (math.sin(sp), 0.0, math.cos(sp)), (0.0, 1.0, 0.0), lens,
                     [math.radians(f) for f in flex_deg], rx, ry, embed=3.4, tipfac=0.73,
                     roll=math.radians(roll_deg), n_sup=2.55, chips=chips, n_circ=n_circ, frac_seed=frac_seed)

    # Staggered curl and lengths so all five digits break the horizon at distinct heights.
    digits = {
        "index": finger("index", 17.5, (14, 22, 16), (6.4, 4.2, 3.4), 2.08, 1.88, -6.0,
                        chips=[(12.0, 0.18, (0.85, 0.30, 0.45), 0.38, 0.11)], n_circ=36),
        "middle": finger("middle", 3.5, (7, 13, 9), (8.3, 5.7, 4.3), 2.20, 1.96, 0.0,
                         chips=[(4.2, 2.40, (-0.65, 0.72, 0.22), 0.40, 0.095),
                                (14.2, 2.95, (-0.88, 0.30, 0.35), 0.32, 0.12)], n_circ=36),
        "ring": finger("ring", -11.0, (14, 22, 16), (7.1, 4.8, 3.7), 2.04, 1.84, 4.0, n_circ=36, frac_seed=0),
        "pinky": finger("pinky", -27.0, (20, 28, 18), (5.9, 4.0, 3.3), 1.80, 1.64, 9.0, n_circ=32, frac_seed=1),
    }
    digits["thumb"] = Digit(
        "thumb", Vector((5.3, -0.65, 11.8)), (0.86, -0.34, 0.38), (0.42, 0.86, 0.12), (6.5, 5.5, 4.5),
        [0.0, math.radians(13.0), math.radians(19.0)], 2.52, 2.12, embed=2.5, tipfac=0.74,
        n_sup=2.38, thumb=True, n_circ=40, nail_half=0.88,
        chips=[(14.4, 1.45, (0.12, 0.82, 0.56), 0.36, 0.14)],
    )
    return digits


RING_BREAK_DS = 0.35      # ring finger snaps just past the proximal knuckle
PINKY_BREAK_DS = -0.35    # pinky snaps near the middle-to-distal joint, leaving a clear low stub


# Asymmetric wind-drifted salt banks and hollow crusts.
def _build_wind_drift_bank(bm, center_xy, inner_rx, inner_ry, outer_rx, outer_ry, peak_h, wind_dir,
                           n_ang=64, n_rad=16, seed=1, uvs=9.5, windward_boost=0.42, lee_ext=0.38):
    """Wind-drifted salt and sand bank hugging the buried stone and feathering below Z=0."""
    uvl = _uvl(bm)
    cx, cy = center_xy
    wx, wy = wind_dir[0], wind_dir[1]
    ox = Vector((seed * 2.7, seed * 1.3, 0.0))
    rings = []
    for ri in range(n_rad):
        u = ri / (n_rad - 1)
        u_pow = u ** 1.18
        ring = []
        for k in range(n_ang):
            a = TAU * k / n_ang
            ca, sa = math.cos(a), math.sin(a)
            w_dot = ca * wx + sa * wy
            # Long tapered tail downwind; steeper, taller piled ramp on the windward flank.
            lee_tail = 1.0 + lee_ext * max(0.0, w_dot) ** 1.35 + 0.08 * max(0.0, -w_dot) + 0.06 * math.sin(a * 3.0 + seed)
            r_in = math.hypot(ca * inner_rx, sa * inner_ry)
            r_out = math.hypot(ca * outer_rx, sa * outer_ry) * lee_tail
            r = r_in + (r_out - r_in) * u_pow
            px, py = cx + ca * r, cy + sa * r
            bank_env = (1.0 - _smoothstep(0.0, 1.0, u)) ** 1.45
            collar = 0.24 * _gauss(u, 0.20, 0.14)
            n_soft = 0.20 * noise.noise(Vector((px * 0.18, py * 0.18, 0.5)) + ox)
            n_rip = 0.09 * math.sin((px * wx + py * wy) * 1.15 + 1.4 * n_soft) * (1.0 - u)
            wind_h = 1.0 + windward_boost * max(0.0, -w_dot) + 0.14 * max(0.0, w_dot)
            pz = peak_h * bank_env * wind_h + collar * peak_h + n_soft * peak_h * (1.0 - u) + n_rip
            pz = pz * (1.0 - _smoothstep(0.74, 1.0, u)) - 0.45 * _smoothstep(0.82, 1.0, u)
            if ri == 0:
                pz = max(pz, peak_h * 0.55)
            ring.append(bm.verts.new(Vector((px, py, pz))))
        rings.append(ring)
    for r0, r1 in zip(rings[:-1], rings[1:]):
        for k in range(n_ang):
            k2 = (k + 1) % n_ang
            f = bm.faces.new((r0[k], r0[k2], r1[k2], r1[k]))
            for l in f.loops:
                l[uvl].uv = (l.vert.co.x / uvs, l.vert.co.y / uvs)
    c = bm.verts.new(Vector((cx, cy, -1.2)))
    for k in range(n_ang):
        k2 = (k + 1) % n_ang
        f = bm.faces.new((c, rings[0][k2], rings[0][k]))
        for l in f.loops:
            l[uvl].uv = (l.vert.co.x / uvs, l.vert.co.y / uvs)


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


def build_salt(bm, palm_obj, ring_center, pinky_center):
    lee = (WIND_DIR.x, WIND_DIR.y)
    # Find the X/Y footprint of the hand where it breaches Z=0 so the salt bank hugs the buried stone.
    co = np.empty(len(palm_obj.data.vertices) * 3, np.float32)
    palm_obj.data.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    band = co[(co[:, 2] >= -3.0) & (co[:, 2] <= 5.5)]
    if len(band) > 0:
        cx = float(0.5 * (band[:, 0].min() + band[:, 0].max()))
        cy = float(0.5 * (band[:, 1].min() + band[:, 1].max()))
        rx = max(7.0, 0.50 * float(band[:, 0].max() - band[:, 0].min()))
        ry = max(5.2, 0.54 * float(band[:, 1].max() - band[:, 1].min()))
    else:
        cx, cy, rx, ry = 0.0, 0.0, 11.0, 7.0

    # Single sweeping asymmetric salt and sand drift piled higher on the windward (-X/-Y) flank.
    _build_wind_drift_bank(bm, (cx - 2.4, cy - 1.2), rx * 0.72, ry * 0.70, rx + 13.5, ry + 9.5,
                           peak_h=3.8, wind_dir=lee, n_ang=88, n_rad=20, seed=101, uvs=13.5,
                           windward_boost=0.68, lee_ext=0.52)
    # Drifted aprons seating the separated fallen ring and pinky pieces naturally into the salt flat.
    _build_wind_drift_bank(bm, (ring_center.x, ring_center.y), 2.4, 1.6, 8.2, 5.8,
                           peak_h=1.05, wind_dir=lee, n_ang=40, n_rad=10, seed=202, uvs=9.5,
                           windward_boost=0.40, lee_ext=0.45)
    _build_wind_drift_bank(bm, (pinky_center.x, pinky_center.y), 1.6, 1.2, 5.6, 4.2,
                           peak_h=0.78, wind_dir=lee, n_ang=36, n_rad=9, seed=209, uvs=8.5,
                           windward_boost=0.38, lee_ext=0.40)


# Fallen snapped finger sub-meshes and angular conchoidal stone shards.
def _add_conchoidal_shard(bm, center, radii, rot_euler, seed=1):
    """Angular fractured sandstone spall with flat/dished cleavage facets and outward manifold hull."""
    fl = _fresh_layer(bm)
    rot = Euler(rot_euler, "XYZ").to_matrix()
    ox = Vector((seed * 2.1, seed * 3.3, seed * 1.7))
    planes = [
        Vector((0.82, 0.28, 0.50)).normalized(),
        Vector((-0.44, 0.72, 0.54)).normalized(),
        Vector((0.12, -0.88, 0.45)).normalized(),
        Vector((-0.74, -0.32, -0.25)).normalized(),
        Vector((0.20, 0.15, -0.96)).normalized(),
    ]
    tmp = bmesh.new()
    src = [v.co.copy() for v in bmesh.ops.create_icosphere(tmp, subdivisions=3, radius=1.0)["verts"]]
    tmp.free()
    vs = []
    for u in src:
        k = 1.0 + 0.16 * noise.noise(u * 1.6 + ox)
        p = Vector((u.x * k, u.y * k, u.z * k))
        fr = 0.0
        for pi, pn in enumerate(planes):
            cut = 0.46 if pi < 3 else 0.58
            h = p.dot(pn) - cut
            if h > 0.0:
                p -= pn * h
                fr = 0.88 if pi < 3 else 0.45
        p = Vector((p.x * radii[0], p.y * radii[1], p.z * radii[2]))
        wp = rot @ p + Vector(center)
        wp.z = max(wp.z, -0.40)
        v = bm.verts.new(wp)
        v[fl] = fr
        vs.append(v)
    hull = bmesh.ops.convex_hull(bm, input=vs, use_existing_faces=False)
    drop = list({g for g in hull["geom_interior"] + hull["geom_unused"] if isinstance(g, bmesh.types.BMVert)})
    if drop:
        bmesh.ops.delete(bm, geom=drop, context="VERTS")
    faces = [g for g in hull["geom"] if isinstance(g, bmesh.types.BMFace) and g.is_valid]
    bmesh.ops.recalc_face_normals(bm, faces=faces)


def build_fallen_finger(bm, digit, s_break, place, yaw_deg, roll_deg, pitch_deg=6.0, sink=0.55):
    """Build a snapped finger piece half-buried in the desert sand with its mated conchoidal break face."""
    tmp = bmesh.new()
    digit.build(tmp, s0=s_break, fracture_start=True, apply_scour=False)
    cen, b, d = digit.frame(s_break)
    side = digit.side
    yaw = math.radians(yaw_deg)
    pitch = math.radians(pitch_deg)
    B = Vector((math.cos(yaw) * math.cos(pitch), math.sin(yaw) * math.cos(pitch), math.sin(pitch))).normalized()
    up = Vector((0.0, 0.0, 1.0))
    S0 = (up.cross(B)).normalized()
    D0 = B.cross(S0).normalized()
    D = (Matrix.Rotation(math.radians(roll_deg), 3, B) @ D0).normalized()
    S = D.cross(B).normalized()
    for v in tmp.verts:
        rel = v.co - cen
        q = Vector((rel.dot(side), rel.dot(d), rel.dot(b))) * SCALE
        v.co = S * q.x + D * q.y + B * q.z
    zmin = min(v.co.z for v in tmp.verts)
    for v in tmp.verts:
        v.co += Vector((place.x, place.y, -zmin - sink))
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
    return Vector((mid.x, mid.y, 0.0))


def build_spall_shards(bm, ring_center, pinky_center):
    """Scatter angular conchoidal spall shards near the fallen finger impacts and windward base."""
    shards = [
        (ring_center + Vector((5.8, -3.2, 0.0)), (2.20, 1.45, 0.95), (0.28, -0.35, 0.75), 701),
        (ring_center + Vector((2.6, 4.2, 0.0)), (1.65, 1.15, 0.78), (-0.22, 0.45, 1.90), 702),
        (ring_center + Vector((8.2, 1.4, 0.0)), (1.40, 0.96, 0.64), (0.42, 0.18, 2.65), 703),
        (ring_center + Vector((-4.2, -4.6, 0.0)), (1.55, 1.05, 0.72), (0.15, -0.38, 1.20), 704),
        (pinky_center + Vector((4.0, -2.6, 0.0)), (1.50, 1.02, 0.68), (0.50, 0.12, 0.40), 705),
        (pinky_center + Vector((-3.6, 2.2, 0.0)), (1.28, 0.90, 0.58), (-0.30, -0.25, 2.15), 706),
        (pinky_center + Vector((1.6, 3.8, 0.0)), (1.75, 1.18, 0.78), (0.18, 0.32, 1.55), 707),
        (ring_center.lerp(pinky_center, 0.5) + Vector((2.2, -4.4, 0.0)), (1.90, 1.28, 0.86), (-0.25, 0.40, 0.95), 708),
        (ring_center + Vector((10.8, -5.5, 0.0)), (1.45, 0.98, 0.66), (0.20, 0.30, 1.85), 709),
        (pinky_center + Vector((5.8, 2.4, 0.0)), (1.32, 0.92, 0.62), (-0.18, -0.42, 2.40), 710),
    ]
    for base_c, rad, rot, sd in shards:
        c = Vector((base_c.x, base_c.y, 0.38 * max(rad)))
        _add_conchoidal_shard(bm, c, rad, rot, seed=sd)


# Assembly and X/Y ground-footprint recentring.
def _split_sharp(bm, crisp_deg):
    bm.normal_update()
    thresh = math.radians(crisp_deg)
    sharp = [e for e in bm.edges if len(e.link_faces) == 2
             and e.link_faces[0].normal.length > 1e-6 and e.link_faces[1].normal.length > 1e-6
             and e.link_faces[0].normal.angle(e.link_faces[1].normal, 0.0) >= thresh]
    if sharp:
        bmesh.ops.split_edges(bm, edges=sharp)


def _finish_stone(bm, crisp_deg=40.0):
    for v in bm.verts:
        v.co = pose(v.co)
    _split_sharp(bm, crisp_deg)


def _recenter_xy(objs, ref_objs):
    """Recentre the whole assembly in X/Y around the above-ground hand centre while preserving Z=0."""
    xs, ys = [], []
    for o in ref_objs:
        for v in o.data.vertices:
            if v.co.z >= -1.0:
                xs.append(v.co.x)
                ys.append(v.co.y)
    cx = 0.5 * (min(xs) + max(xs))
    cy = 0.5 * (min(ys) + max(ys))
    shift = Vector((-cx, -cy, 0.0))
    for o in objs:
        me = o.data
        co = np.empty(len(me.vertices) * 3, np.float32)
        me.vertices.foreach_get("co", co)
        co = co.reshape(-1, 3)
        co[:, 0] += shift.x
        co[:, 1] += shift.y
        me.vertices.foreach_set("co", co.ravel())
        me.update()
    return shift


def build_stone_hand(stone_mat, salt_mat):
    PALM_CHIPS[:] = _palm_chip_specs()
    digits = make_digits()
    ring = digits["ring"]
    pinky = digits["pinky"]
    s_ring = ring.J[1] + RING_BREAK_DS
    s_pinky = pinky.J[2] + PINKY_BREAK_DS

    bm_palm = bmesh.new()
    build_palm(bm_palm)
    _finish_stone(bm_palm, crisp_deg=58.0)

    bm_wrist = bmesh.new()
    build_forearm(bm_wrist)
    _finish_stone(bm_wrist, crisp_deg=58.0)

    bm_fing = bmesh.new()
    for name in ("index", "middle"):
        digits[name].build(bm_fing)
    _finish_stone(bm_fing, crisp_deg=52.0)

    bm_stumps = bmesh.new()
    ring.build(bm_stumps, s1=s_ring, fracture_end=True)
    pinky.build(bm_stumps, s1=s_pinky, fracture_end=True)
    _finish_stone(bm_stumps, crisp_deg=44.0)

    bm_thumb = bmesh.new()
    digits["thumb"].build(bm_thumb)
    _finish_stone(bm_thumb, crisp_deg=52.0)

    # Separate the two fallen pieces cleanly on the salt flat so both conchoidal break faces read clearly.
    ring_stump_pos = pose(ring.frame(s_ring)[0])
    pinky_stump_pos = pose(pinky.frame(s_pinky)[0])
    ring_place = Vector((ring_stump_pos.x - 4.5, ring_stump_pos.y - 25.0, 0.0))
    pinky_place = Vector((pinky_stump_pos.x - 16.5, pinky_stump_pos.y - 9.5, 0.0))

    bm_spall_ring = bmesh.new()
    ring_center = build_fallen_finger(bm_spall_ring, ring, s_ring, ring_place, yaw_deg=-136.0, roll_deg=-24.0, pitch_deg=5.0, sink=0.72)
    _split_sharp(bm_spall_ring, 42.0)

    bm_spall_pinky = bmesh.new()
    pinky_center = build_fallen_finger(bm_spall_pinky, pinky, s_pinky, pinky_place, yaw_deg=18.0, roll_deg=16.0, pitch_deg=6.0, sink=0.52)
    _split_sharp(bm_spall_pinky, 42.0)

    bm_spall_shards = bmesh.new()
    build_spall_shards(bm_spall_shards, ring_center, pinky_center)
    _split_sharp(bm_spall_shards, 38.0)

    objs = {
        "Hand_Palm": obj(PIECE, "Hand_Palm", bm_palm, stone_mat, smooth=True, recalc=False),
        "Hand_Wrist": obj(PIECE, "Hand_Wrist", bm_wrist, stone_mat, smooth=True, recalc=False),
        "Hand_Fingers": obj(PIECE, "Hand_Fingers", bm_fing, stone_mat, smooth=True, recalc=False),
        "Finger_Stumps": obj(PIECE, "Finger_Stumps", bm_stumps, stone_mat, smooth=True, recalc=False),
        "Hand_Thumb": obj(PIECE, "Hand_Thumb", bm_thumb, stone_mat, smooth=True, recalc=False),
        "Spalls_Ring_Finger": obj(PIECE, "Spalls_Ring_Finger", bm_spall_ring, stone_mat, smooth=True, recalc=True),
        "Spalls_Pinky_Tip": obj(PIECE, "Spalls_Pinky_Tip", bm_spall_pinky, stone_mat, smooth=True, recalc=True),
        "Spalls_Shards": obj(PIECE, "Spalls_Shards", bm_spall_shards, stone_mat, smooth=True, recalc=True),
    }

    bm_salt = bmesh.new()
    build_salt(bm_salt, objs["Hand_Palm"], ring_center, pinky_center)
    bmesh.ops.recalc_face_normals(bm_salt, faces=bm_salt.faces[:])
    objs["Hand_Salt"] = obj(PIECE, "Hand_Salt", bm_salt, salt_mat, smooth=True, recalc=False)

    statue_core = [objs[k] for k in ("Hand_Palm", "Hand_Wrist", "Hand_Fingers", "Finger_Stumps", "Hand_Thumb")]
    shift = _recenter_xy(list(objs.values()), statue_core)
    ring_center = ring_center + shift
    pinky_center = pinky_center + shift
    return objs, digits, ring_center, pinky_center, shift


# Baked 2048 world-space sandstone/limestone atlas.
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


def _vertex_ao(targets, occluders, n_rays=24, maxd=8.5):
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
            p = Vector(co[i]) + n * 0.05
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
        is_spall = "__Spalls_" in o.name
        band_top = np.full(nv, 1.85 if is_spall else 10.5, np.float32)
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

    # Sun-bleached sandstone and limestone strata dipped ~16 deg to echo the tilted monument block.
    warp = 0.65 * _fbm(p, 0.045, 2, 1) + 0.22 * _fbm(p, 0.16, 2, 2)
    vb = z + 0.28 * x - 0.10 * y + warp
    wave = (0.50 * np.sin(TAU * vb / 3.4) + 0.30 * np.sin(TAU * (vb / 1.35 + 0.19))
            + 0.16 * np.sin(TAU * (vb / 0.52 + 0.41)) + 0.28 * np.tanh(0.8 * _fbm(p, (0.28, 0.28, 1.2), 3, 3)))
    st = np.clip(0.5 + 0.36 * wave, 0.0, 1.0)
    dv1 = np.abs(((vb / 3.8 + 0.5) % 1.0) - 0.5) * 3.8
    dv2 = np.abs(((vb / 1.25 + 0.13) % 1.0) - 0.5) * 1.25
    cont = np.clip(0.6 + 0.4 * _fbm(p, 0.35, 2, 4), 0.2, 1.0)
    bed_grooves = (np.exp(-((dv1 / 0.075) ** 2)) + 0.22 * np.exp(-((dv2 / 0.045) ** 2))) * cont

    # Pale sun-bleached limestone and warm sandstone base palette.
    limestone_pale = np.array([0.86, 0.80, 0.68], np.float32)
    bleached_sand = np.array([0.78, 0.69, 0.54], np.float32)
    warm_buff = np.array([0.68, 0.57, 0.42], np.float32)
    groove_c = np.array([0.40, 0.30, 0.21], np.float32)

    col = bleached_sand * (1.0 - 0.52 * st[:, None]) + warm_buff * (0.52 * st[:, None])
    sun_bleach = np.clip(0.20 + 0.24 * sm(0.20, 0.85, nz) + 0.16 * np.tanh(0.7 * _fbm(p, 0.09, 2, 5))
                         + 0.15 * np.clip(-wave, 0.0, 1.0), 0.0, 0.56)[:, None]
    col = col * (1.0 - sun_bleach) + limestone_pale * sun_bleach
    col *= (0.96 + 0.04 * _fbm(p, 0.025, 2, 6))[:, None]

    # Distinct iron-oxide stained bands (hematite/ochre strata) cutting cleanly through the pale stone.
    iron_noise = 0.70 * _fbm(p, (0.11, 0.11, 0.24), 2, 41)
    iron_centers = (7.5, 18.5, 31.0, 44.5)
    iron_band = np.zeros(len(p), np.float32)
    for ci, cz in enumerate(iron_centers):
        w_b = 1.85 if ci % 2 == 0 else 1.35
        iron_band += np.exp(-(((vb - cz + iron_noise) / w_b) ** 2))
    iron_thin = np.exp(-((((((vb + 0.4 * iron_noise) / 5.6) % 1.0) - 0.5) / 0.068) ** 2)) * 0.58
    iron_mask = np.clip((iron_band + iron_thin) * (0.68 + 0.32 * _fbm(p, 0.22, 2, 42)), 0.0, 1.0)
    iron_ochre = np.array([0.64, 0.39, 0.22], np.float32)
    iron_rust = np.array([0.50, 0.27, 0.16], np.float32)
    iron_col = iron_ochre * (1.0 - 0.48 * st[:, None]) + iron_rust * (0.48 * st[:, None])
    col = col * (1.0 - 0.70 * iron_mask[:, None]) + iron_col * (0.70 * iron_mask[:, None])

    gmix = np.clip(0.32 * bed_grooves, 0.0, 0.40)[:, None]
    col = col * (1.0 - gmix) + groove_c * gmix
    pits = np.clip((_fbm(p, 1.6, 2, 7) - 2.0) * 1.4, 0.0, 1.0) * (0.35 + 0.65 * st)
    col *= (1.0 - 0.16 * pits)[:, None]
    fine = _fbm(p, 5.5, 2, 8)
    col *= (1.0 + 0.032 * rng.standard_normal(len(p)).astype(np.float32) + 0.028 * fine)[:, None]

    # Unidirectional wind-scoured grooves aligned strictly with WIND_DIR across palm and fingers.
    wdot = nrm[:, 0] * WIND_FROM.x + nrm[:, 1] * WIND_FROM.y
    along = x * WIND_DIR.x + y * WIND_DIR.y
    across = -x * WIND_DIR.y + y * WIND_DIR.x
    p_wind = np.stack([along * 0.045, across * 0.22, z * 0.26], 1)
    s_g = z - 0.11 * along + 0.32 * _fbm(p_wind, 0.55, 2, 51)
    w_expose = sm(-0.40, 0.35, wdot) * (1.0 - 0.42 * sm(26.0, 56.0, z))
    scour_a = np.exp(-((((s_g / 1.15) % 1.0) - 0.5) / 0.14) ** 2)
    scour_b = np.exp(-((((s_g / 0.46 + 0.3) % 1.0) - 0.5) / 0.16) ** 2)
    scour_len = np.clip(0.58 + 0.42 * _fbm(p_wind, (0.28, 1.0, 1.2), 2, 52), 0.20, 1.0)
    scour = (0.78 * scour_a + 0.38 * scour_b) * w_expose * scour_len

    # Fresh conchoidal fracture faces: cleaner, paler interior sandstone without patina or crust.
    fr = sm(0.15, 0.60, fresh)
    fresh_c = np.array([0.85, 0.77, 0.64], np.float32) * (0.97 + 0.05 * fine)[:, None]
    col = col * (1.0 - 0.78 * fr[:, None]) + fresh_c * (0.78 * fr[:, None])
    scour *= (1.0 - 0.88 * fr)
    # Darken recessed wind-scoured troughs slightly so directional grooves read clearly at all angles.
    col *= (1.0 - 0.20 * scour)[:, None]

    # Restrained desert varnish weeping down sheltered steep faces.
    pw = p + np.stack([0.9 * _fbm(p, 0.16, 2, 31), 0.9 * _fbm(p, 0.16, 2, 32), 3.0 * _fbm(p, 0.09, 2, 33)], 1)
    streak = sm(0.35, 1.95, _fbm(pw, (0.85, 0.85, 0.025), 3, 9))
    brk = sm(-0.2, 0.9, _fbm(pw, (0.38, 0.38, 0.09), 2, 10))
    steep = sm(0.28, 0.78, 1.0 - np.abs(nz))
    sheltered = 1.0 - 0.70 * sm(0.10, 0.65, wdot)
    hfac = 0.25 + 0.75 * sm(6.0, 34.0, z)
    varn = streak * brk * steep * sheltered * hfac * (1.0 - fr)
    vmix = np.clip(0.24 * varn, 0.0, 0.28)[:, None]
    col = col * (1.0 - vmix) + np.array([0.36, 0.24, 0.16], np.float32) * vmix

    # Crease occlusion and wind-abraded lighter highlights on proud edges.
    cav_d = sm(0.02, 0.22, cav)
    edge_l = sm(0.03, 0.25, -cav)
    col *= ((0.64 + 0.36 * np.clip(aov, 0.0, 1.0) ** 1.25) * (1.0 - 0.28 * cav_d) * (1.0 + 0.09 * edge_l))[:, None]

    # Salt crust: basal wicking (climbing higher on windward flank), windward salt rime, and pooled crusts in hollows.
    wind_lift = 1.0 + 0.75 * sm(0.0, 0.72, wdot)
    top = np.maximum(btop * wind_lift * (1.0 + 0.32 * _fbm(p, (0.16, 0.16, 0.08), 2, 12)), 0.50 * btop + 0.5)
    band = 1.0 - np.clip((z - 0.18 * btop) / np.maximum(top - 0.18 * btop, 0.5), 0.0, 1.0) ** 1.35
    crust_n = _fbm(p, (1.0, 1.0, 1.8), 3, 13)
    salt_base = np.clip(band * (0.62 + 0.38 * sm(-0.75, 0.50, crust_n + 1.15 * band - 0.50)), 0.0, 1.0)
    salt_hollow = (0.92 * sm(0.020, 0.14, cav) * (0.45 + 0.55 * sm(-0.10, 0.70, nz))
                   * (1.0 - 0.35 * sm(0.75, 0.96, aov)) * sm(-0.55, 0.55, _fbm(p, 0.65, 2, 14)))
    salt_windward = (0.78 * sm(0.18, 0.72, wdot) * (1.0 - 0.55 * sm(16.0, 46.0, z))
                     * (0.35 + 0.65 * scour) * sm(-0.45, 0.60, crust_n))
    salt = np.clip(np.maximum(salt_base, np.maximum(salt_hollow, salt_windward)) * (1.0 - 0.94 * fr), 0.0, 1.0)
    salt_c = np.array([0.96, 0.95, 0.92], np.float32) * (0.97 + 0.03 * fine)[:, None]
    col = col * (1.0 - 0.90 * salt[:, None]) + salt_c * (0.90 * salt[:, None])

    # Sand-blasted brighter band on the windward skirt.
    abr = (1.0 - sm(2.0, 14.0, z)) * sm(0.10, 0.75, wdot) * (1.0 - fr)
    col *= (1.0 + 0.07 * abr)[:, None]
    col = np.clip(col, 0.0, 1.0)

    rough = np.clip(0.88 - 0.10 * varn + 0.04 * fr - 0.24 * salt + 0.03 * pits, 0.52, 0.96)
    crystal = _fbm(p, 7.5, 1, 15)
    h = (0.014 * wave - 0.028 * np.minimum(bed_grooves, 1.2) + 0.0028 * fine - 0.012 * pits
         + 0.024 * salt * crystal - 0.056 * scour)

    def to_img(vals, fill):
        img = np.empty((res, res) + vals.shape[1:], np.float32)
        img[...] = fill
        img[idx] = vals
        return img

    col_img = to_img(col.astype(np.float32), col.mean(0))
    rough_img = to_img(rough.astype(np.float32), float(rough.mean()))
    h_img = to_img(h.astype(np.float32), float(h.mean()))
    nrm_img = nmap(h_img, 1.35 / (2.0 * texel_m)).astype(np.float32)

    col_im = _save_image_encoded("Hand_Sandstone_Color", col_img, fmt="JPEG", quality=92)
    _save_image_encoded("Hand_Sandstone_Roughness", rough_img, fmt="JPEG", quality=90, non_color=True)
    orm = np.dstack([np.ones_like(rough_img), rough_img, np.zeros_like(rough_img)])
    orm_im = _save_image_encoded("Hand_Sandstone_ORM", orm, fmt="JPEG", quality=90, non_color=True, keep_on_disk=False)
    nrm_im = _save_image_encoded("Hand_Sandstone_Normal", nrm_img, fmt="PNG", non_color=True)
    mat, nrm_node = _build_pbr_mat("Hand_Sandstone", col_im, orm_im, nrm_im, normal_strength=1.0)
    return mat, nrm_node, nrm_img


# 1.75 m human-scale neutral capsule proxy (6.25 studs at 0.28 m/stud; render only, never exported).
def make_human_proxy():
    """Simple neutral 1.75 m (6.25 stud) human-scale capsule proxy for hero shot scale read."""
    bm = bmesh.new()
    # Body capsule from Z=0 to Z=5.15, head sphere from Z=5.20 to Z=6.25 (exact 6.25 studs = 1.75 m).
    r_body = 0.72
    n_seg = 24
    # Lower hemisphere (Z=0..r_body), torso cylinder (r_body..4.43), upper hemisphere (4.43..5.15).
    rings = []
    for k in range(1, 6):
        a = -math.pi * 0.5 + (math.pi * 0.5) * (k / 5.0)
        rr = r_body * math.cos(a)
        zz = r_body + r_body * math.sin(a)
        rings.append([bm.verts.new(Vector((rr * math.cos(TAU * i / n_seg), rr * math.sin(TAU * i / n_seg), zz))) for i in range(n_seg)])
    for zz in (1.8, 3.2, 4.43):
        rings.append([bm.verts.new(Vector((r_body * math.cos(TAU * i / n_seg), r_body * math.sin(TAU * i / n_seg), zz))) for i in range(n_seg)])
    for k in range(1, 5):
        a = (math.pi * 0.5) * (k / 5.0)
        rr = r_body * math.cos(a)
        zz = 4.43 + r_body * math.sin(a)
        rings.append([bm.verts.new(Vector((rr * math.cos(TAU * i / n_seg), rr * math.sin(TAU * i / n_seg), zz))) for i in range(n_seg)])
    _loft(bm, rings)
    _fan(bm, rings[0], bm.verts.new(Vector((0.0, 0.0, 0.0))), flip=True)
    _fan(bm, rings[-1], bm.verts.new(Vector((0.0, 0.0, 5.15))))
    # Head sphere (radius 0.525 centred at Z=5.725 -> top at exact Z=6.25 studs = 1.75 m).
    bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=12, radius=0.525,
                              matrix=Matrix.Translation((0.0, 0.0, 5.725)))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new("Ref_Human_1p75m")
    bm.to_mesh(me)
    bm.free()
    me.shade_smooth()
    m = bpy.data.materials.new("RefHumanProxy")
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (0.32, 0.30, 0.28, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.72
    me.materials.append(m)
    o = bpy.data.objects.new("Ref_Human_1p75m", me)
    bpy.context.scene.collection.objects.link(o)
    return o


# GLB validation helpers.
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
    """Verify every sub-mesh < TRI_CAP, embedded textures are 2048 px, GLB < 20 MB; return Y-up bboxes."""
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
        sub_part = name.split("__")[-1]
        root = sub_part.split("_")[0]
        if root not in ("Hand", "Finger", "Spalls"):
            raise RuntimeError(f"Disallowed sub-mesh root {root!r} in {name}")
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
            if (sub_part.startswith("Hand_") and sub_part != "Hand_Salt") or sub_part.startswith("Finger_"):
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
        "glb_size_yup": [round(all_hi[i] - all_lo[i], 2) for i in range(3)],
        "statue_bbox_min_yup": [round(x, 2) for x in st_lo], "statue_bbox_max_yup": [round(x, 2) for x in st_hi],
        "statue_size_yup": [round(st_hi[i] - st_lo[i], 2) for i in range(3)],
        "embedded_images": img_info,
    }


# Desert backdrop shader and three v2 renders.
def _setup_desert_ground_and_sky(sc, ground):
    """Procedural alkali salt-flat ground and desert sky gradient for evaluation renders only."""
    gm = ground.data.materials[0]
    nt = gm.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    tex_c = nt.nodes.new("ShaderNodeTexCoord")
    n_broad = nt.nodes.new("ShaderNodeTexNoise")
    n_broad.inputs["Scale"].default_value = 0.018
    n_broad.inputs["Detail"].default_value = 6.0
    n_broad.inputs["Roughness"].default_value = 0.62
    n_fine = nt.nodes.new("ShaderNodeTexNoise")
    n_fine.inputs["Scale"].default_value = 0.22
    n_fine.inputs["Detail"].default_value = 4.0
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.34
    ramp.color_ramp.elements[0].color = (0.76, 0.68, 0.54, 1.0)  # windblown sand patch
    ramp.color_ramp.elements[1].position = 0.68
    ramp.color_ramp.elements[1].color = (0.87, 0.85, 0.80, 1.0)  # pale salt flat crust
    mix_r = nt.nodes.new("ShaderNodeMix")
    mix_r.data_type = "FLOAT"
    mix_r.inputs["Factor"].default_value = 0.35
    nt.links.new(tex_c.outputs["Object"], n_broad.inputs["Vector"])
    nt.links.new(tex_c.outputs["Object"], n_fine.inputs["Vector"])
    nt.links.new(n_broad.outputs["Fac"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(n_broad.outputs["Fac"], mix_r.inputs["A"])
    nt.links.new(n_fine.outputs["Fac"], mix_r.inputs["B"])
    map_r = nt.nodes.new("ShaderNodeMapRange")
    map_r.inputs["From Min"].default_value = 0.25
    map_r.inputs["From Max"].default_value = 0.75
    map_r.inputs["To Min"].default_value = 0.64
    map_r.inputs["To Max"].default_value = 0.86
    nt.links.new(mix_r.outputs["Result"], map_r.inputs["Value"])
    nt.links.new(map_r.outputs["Result"], bsdf.inputs["Roughness"])
    ground.scale = (2500, 2500, 1)

    wnt = sc.world.node_tree
    bg = next(n for n in wnt.nodes if n.type == "BACKGROUND")
    w_tc = wnt.nodes.new("ShaderNodeTexCoord")
    w_sep = wnt.nodes.new("ShaderNodeSeparateXYZ")
    w_ramp = wnt.nodes.new("ShaderNodeValToRGB")
    w_ramp.color_ramp.elements[0].position = 0.00
    w_ramp.color_ramp.elements[0].color = (0.80, 0.74, 0.64, 1.0)  # warm sunlit desert dust horizon
    e_mid = w_ramp.color_ramp.elements.new(0.14)
    e_mid.color = (0.52, 0.64, 0.76, 1.0)
    w_ramp.color_ramp.elements[-1].position = 0.55
    w_ramp.color_ramp.elements[-1].color = (0.28, 0.45, 0.66, 1.0)  # dry arid desert zenith
    wnt.links.new(w_tc.outputs["Generated"], w_sep.inputs["Vector"])
    wnt.links.new(w_sep.outputs["Z"], w_ramp.inputs["Fac"])
    wnt.links.new(w_ramp.outputs["Color"], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = 0.58


def render_views(sc, cam, ground, fig, ring_center, pinky_center, peak_z):
    _setup_desert_ground_and_sky(sc, ground)
    sun = bpy.data.objects["sun"]
    sun.data.energy = 4.6
    sun.data.color = (1.0, 0.90, 0.74)
    sun.data.angle = math.radians(0.85)
    try:
        sc.view_settings.view_transform = "AgX"
    except Exception:
        pass
    sc.view_settings.exposure = -0.35

    res = (1600, 1000)
    mid_z = peak_z * 0.44

    # 1. Eye-level hero shot with 1.75 m (6.25 stud) human-scale proxy on the salt flat.
    sun.rotation_euler = (math.radians(66.0), math.radians(6.0), math.radians(-46.0))
    fig.location = Vector((26.5, -24.5, 0.0))
    fig.hide_render = False
    shoot(sc, cam, Vector((-16.0, -108.0, 5.8)), Vector((-2.0, -2.0, mid_z + 1.5)), 31.0,
          CAP / "hand_v2_hero_eye_level.png", res=res)

    # 2. Low grazing-angle shot from windward flank with raking sun to reveal grooves, salt crust, and breaks.
    fig.hide_render = True
    sun.rotation_euler = (math.radians(77.0), math.radians(4.0), math.radians(-105.0))
    shoot(sc, cam, Vector((-76.0, -42.0, 2.8)), Vector((-4.0, -4.0, mid_z - 3.0)), 30.0,
          CAP / "hand_v2_grazing_low.png", res=res)

    # 3. Distance silhouette test from 325 studs away at canyon-approach elevation.
    sun.rotation_euler = (math.radians(64.0), math.radians(6.0), math.radians(-46.0))
    cam_dist = Vector((-55.0, -322.0, 14.0))
    shoot(sc, cam, cam_dist, Vector((0.0, 0.0, mid_z + 1.0)), 44.0,
          CAP / "hand_v2_distance_300studs.png", res=res)
    fig.hide_render = False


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
    objs, digits, ring_center, pinky_center, shift = build_stone_hand(stone_tmp, salt_mat)
    stone_keys = (
        "Hand_Palm", "Hand_Wrist", "Hand_Fingers", "Finger_Stumps", "Hand_Thumb",
        "Spalls_Ring_Finger", "Spalls_Pinky_Tip", "Spalls_Shards",
    )
    stone_objs = [objs[k] for k in stone_keys]

    sc, cam, ground = setup_render()
    sand_mat, sand_nrm_node, sand_nrm_arr = bake_sandstone(stone_objs, stone_objs + [objs["Hand_Salt"]])
    for o in stone_objs:
        o.data.materials[0] = sand_mat

    statue_core = [objs[k] for k in ("Hand_Palm", "Hand_Wrist", "Hand_Fingers", "Finger_Stumps", "Hand_Thumb")]
    lo = Vector((min(v.co.x for o in statue_core for v in o.data.vertices),
                 min(v.co.y for o in statue_core for v in o.data.vertices), 0.0))
    hi = Vector((max(v.co.x for o in statue_core for v in o.data.vertices),
                 max(v.co.y for o in statue_core for v in o.data.vertices),
                 max(v.co.z for o in statue_core for v in o.data.vertices)))
    print(f"BBOX | statue above ground x[{lo.x:.2f},{hi.x:.2f}] y[{lo.y:.2f},{hi.y:.2f}] top z={hi.z:.2f} "
          f"-> {hi.x - lo.x:.2f} wide x {hi.y - lo.y:.2f} deep x {hi.z:.2f} tall", flush=True)

    # Report per-digit peak heights above Z=0 to confirm staggered surface emergence.
    for dname, dig in digits.items():
        s_end = dig.L
        if dname == "ring":
            s_end = dig.J[1] + RING_BREAK_DS
        elif dname == "pinky":
            s_end = dig.J[2] + PINKY_BREAK_DS
        tip_w = pose(dig.frame(s_end)[0]) + shift
        print(f"DIGIT_PEAK | {dname} | z={tip_w.z:.2f} | pos=({tip_w.x:.2f}, {tip_w.y:.2f}, {tip_w.z:.2f})", flush=True)

    export_objs = stone_objs + [objs["Hand_Salt"]]
    glb_path = OUT / f"{PIECE}.glb"
    _export_glb(export_objs, glb_path)
    if glb_path.stat().st_size >= GLB_BYTE_CAP:
        print(f"GLB {glb_path.stat().st_size} B with PNG normals; re-encoding normals as JPEG q95", flush=True)
        sand_nrm_node.image = _save_image_encoded("Hand_Sandstone_Normal", sand_nrm_arr, fmt="JPEG", quality=95, non_color=True)
        salt_nrm_node.image = _save_image_encoded("Hand_SaltCrust_Normal", salt_nrm_arr, fmt="JPEG", quality=95, non_color=True)
        _export_glb(export_objs, glb_path)
    report = verify_glb(glb_path)

    fig = make_human_proxy()
    render_views(sc, cam, ground, fig, ring_center, pinky_center, hi.z)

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
