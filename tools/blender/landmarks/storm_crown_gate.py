"""Storm Crown kit, piece 3: the crown gate (kit_03), as three meshes.

  blender -b --python-exit-code 1 -P tools/blender/landmarks/storm_crown_gate.py -- [out_dir]
  default out_dir: assets/source/landmarks/storm_crown_kit
  env: SCG_MODE=lowgeo|geo|clay|bake  SCG_PIECES=Pier,Lintel,Stair,Assembly

The trilithon at the head of the crown stair, where the storm veil hangs (Overworld.Courts.AzureWyrm.Gate). Sizes come
from assets/source/landmarks/storm_crown_kit/parts.json ("gate"); the plate is
outputs/boss-integration-2026-12-03/wyrm-apex/inspiration/kit/kit_03_crown_gate.jpg (reference and stencil only, never a
texture). Reference Analyses: assets/source/landmarks/storm_crown_kit/REFERENCE_ANALYSIS.md.

Clay round 2 (8 Dec): the carving comes back, cut from three CC-BY-4.0 scans (assets/CREDITS.md) as height maps
(storm_crown_relief_prep.py writes them to assets/source/landmarks/storm_crown_kit/relief/). The LOW carries the relief's
mass on a 0.24-stud grid from a blurred map; the HIGH carries it at 0.07 for the bake. No carving is built from primitives.
  Pier:   one pier, placed twice (the second turned 180 about the vertical): a two-course lower plinth of rough basalt, an
          upper plinth of three courses stepping in, a sloped wash, then a shaft of big rock-faced ashlar in a quoin bond
          (faces set in and out, corners chipped, the outer front corner spalled high up), pilaster strips framing a
          sunk panel on the front and back faces, a capital band and an impost. The panel carries the serpent (nguyengiss
          "Dragon Relief"), mirrored on the front so on both piers the head turns in to the passage.
  Lintel: an architrave of through-stones (the soffit), a frieze of two big courses, a keystone through it to the cap
          carrying a dragon's head (DTA DESIGN STUDIO "DRAGON RELIEF", the head cropped from its frame), and on each face a
          pair of spread wings from the keystone out to the ends (Shahriar Shahrabi "Farvahar Highpoly": its left wing
          only, mirrored for the right; the figure and disc are not used). A cap of long slabs, one end corner broken.
  Stair:  the threshold platform and a flight each way (parts.json "stair": risers, rise, tread), between sloped cheek walls
          ending in newels outside; inside the passage the piers flank the flight.
The banner hooks are a separate forged-iron prop (storm_crown_hook.py); the Assembly places them as the plate does. Clay
renders add pale snow on up-facing faces, and the Assembly also renders from the camera fitted to the plate
(work/storm-crown/solve_plate_camera.py) for work/storm-crown/compare_gate_plate.py. Shared machinery comes from
storm_crown_pillars.py. Units studs, Z up, front +Y. Nothing here is drawn from another game.
"""
import math
import os
import random
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import storm_crown_pillars as SCP  # noqa: E402  (sets up the shared paths and modules)
import bmesh  # noqa: E402
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

from storm_crown_pillars import FG, G, H, Piece, T, log, rot  # noqa: E402

ROOT = SCP.ROOT
BUILDER = "tools/blender/landmarks/storm_crown_gate.py (win, ashlar piers + lintel + stair, CC-BY scan reliefs, Cycles bake)"
GT = SCP.PARTS["gate"]
PR, LT = GT["pier"], GT["lintel"]

PX0, PX1 = PR["x"]  # the pier's footprint along X, above the plinth
PY = PR["y"][1]
PL = PR["plinth"]
SH = PR["shaft"]
SZ0, SZ1 = SH["z0"], SH["z1"]
SX0, SX1, SY = PX0 + SH["inset"], PX1 - SH["inset"], PY - SH["inset"]
PIL = PR["pilasters"]
PIL_ON = PIL.get("enabled", True)  # round 3: off, the serpent stands on the plain coursing as in the plate
PP = PIL["proud"] if PIL_ON else 0.0
CPT = PR["capital"]
IMP = PR["impost"]
RP = PR["relief_panel"]
LX = LT["x"][1]
LZ0, LZ1 = LT["z"]
AR = LT["architrave"]
KS = LT["keystone"]
KX, KZ0, KZ1, KP = KS["x"][1], KS["z"][0], KS["z"][1], KS["proud"]
KY = PY + KP  # the keystone's face
HD = KS["head"]
WG = LT["wings"]
CAP = LT["cap"]

MAX_EDGE = 0.34  # HIGH masonry
COURSE_H = SH.get("course_h", 3.45)
LINTEL_COURSE_H = LT.get("course_h", 5.6)
JIT = (-0.1, 0.16)  # a facing block sits in or out of its neighbours by this much
RELIEF_DIR = ROOT / "assets/source/landmarks/storm_crown_kit/relief"
LOW_STEP, HIGH_STEP = 0.24, 0.07  # relief grid spacing, LOW and HIGH
PLATE_CAM = ROOT / "work/storm-crown/refanalysis/plate_camera_current.json"  # camera fitted with today's block sizes, IoU 0.852
PLATE = ROOT / "outputs/boss-integration-2026-12-03/wyrm-apex/inspiration/kit/kit_03_crown_gate.jpg"
HOOK_BLEND = ROOT / "work/storm-crown/hook/hook_geo.blend"
# Where the plate hangs its two banner hooks, on the front faces (the pilasters' when they are built; hook pivot = the backplate's back face, bar
# along +X, plate normal +Y): the left pier's (world +X) outer pilaster, the right pier's inner one.
HOOKS = (T(35.62, SY + PP, 34.5), T(-18.38, SY + PP, 35.0))


# ------------------------------------------------------------------------------------------------------ masonry
def spans(lo, hi, rng, lmin, lmax):
    """Cut lo..hi into block lengths near (lmin + lmax) / 2, joints jittered so no two courses line up."""
    n = max(1, round((hi - lo) / ((lmin + lmax) / 2)))
    cuts = sorted(lo + (hi - lo) * (k + rng.uniform(-0.22, 0.22)) / n for k in range(1, n))
    return list(zip([lo] + cuts, cuts + [hi]))


def block(pc, m, x0, x1, y0, y1, z0, z1, rng, rough=0.32, bevel=0.2, chip=None):
    """One dressed block, its gaps cut 0.03 each side. rough = the rock-faced pillow (HIGH) in studs. chip = (depth, sx,
    sy): the block's (sx, sy) corner (each +1 or -1) has spalled away down its whole height, cut as a stepped concave
    prism."""
    g = 0.03
    x0, x1, y0, y1, z0, z1 = x0 + g, x1 - g, y0 + g, y1 - g, z0 + g, z1 - g
    if chip:
        d, sx, sy = chip
        cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
        dx, dy = min(0.45 * (x1 - x0), 0.7 * d), min(0.8 * (y1 - y0), d)
        pts = [(x0, y0), (x1, y0), (x1, y1 - dy)]  # drawn for the +X+Y corner, then mirrored to (sx, sy)
        for f in (0.25, 0.5, 0.75):
            inn = rng.uniform(0.2, 0.7)
            pts.append((x1 - dx * f - inn * 0.6, y1 - dy * (1 - f) - inn * 0.6))
        pts += [(x1 - dx, y1), (x0, y1)]
        pts = [(cx + sx * (x - cx), cy + sy * (y - cy)) for x, y in pts]
        m.prism(pts, depth=z1 - z0, M=T(0, 0, z0))
        pc.breaks.append((Vector((cx + sx * (x1 - dx * 0.55 - cx), cy + sy * (y1 - dy * 0.55 - cy), (z0 + z1) / 2)), d + 1.0))
    else:
        m.box(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (x1 - x0, y1 - y0, z1 - z0), rot(rz=rng.uniform(-0.003, 0.003)), bevel=bevel)
    pc.blocks.append((np.array([(x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2]), np.array([(x1 - x0) / 2, (y1 - y0) / 2, (z1 - z0) / 2]), rough))


def spall(chip, zm, rng):
    """The depth of the big spall at height zm (parts.json pier.chip), or None outside its band."""
    if not chip or not chip["z"][0] < zm < chip["z"][1]:
        return None
    t = (zm - chip["z"][0]) / (chip["z"][1] - chip["z"][0])
    return chip["depth"][0] + (chip["depth"][1] - chip["depth"][0]) * math.sin(math.pi * t) + rng.uniform(-0.4, 0.4)


def ring(pc, m, x0, x1, y0, y1, z0, z1, rng, c, depth=3.0, lmin=4.5, lmax=7.5, rough=0.32, solid=False, chip=None,
         chips=0.0, jitter=JIT, bevel=0.2, ztop=None):
    """One course of facing blocks round a rectangle. The corner stones alternate between the X and the Y faces course by
    course (a quoin bond), so every joint is staggered. Each facing block sits a little in or out of its neighbours
    (jitter, along its face's normal). chips = the chance that a corner stone has lost its arris (0.5 to 1.3 deep).
    solid=True: through-stones spanning the whole depth (a soffit or impost course, whose underside shows). chip = the big
    spall (parts.json pier.chip) on the +X+Y corner. bevel = each block's chamfer; ztop = (lo, hi): each block's top is set
    up or down by a random amount in that range (an irregular, weathered course rather than a brick line)."""
    zm = (z0 + z1) / 2

    def zt():
        return z1 + rng.uniform(*ztop) if ztop else z1

    def corner(sx, sy):
        if sx > 0 and sy > 0 and chip:
            d = spall(chip, zm, rng)
            if d:
                return (d, 1, 1)
        if rng.random() < chips:
            return (rng.uniform(0.5, 1.3), sx, sy)
        return None

    def jit():
        return rng.uniform(*jitter) if jitter else 0.0

    if solid:
        sp = spans(x0, x1, rng, lmin, lmax)
        for i, (a, b) in enumerate(sp):
            ck = corner(1, rng.choice((1, -1))) if i == len(sp) - 1 else (corner(-1, rng.choice((1, -1))) if i == 0 else None)
            block(pc, m, a, b, y0, y1, z0, zt(), rng, rough, bevel=bevel, chip=ck)
        return
    dx = min(depth, (x1 - x0) / 2 - 0.05)
    dy = min(depth, (y1 - y0) / 2 - 0.05)
    xfull = c % 2 == 0
    xa, xb = (x0, x1) if xfull else (x0 + dx, x1 - dx)
    ya, yb = (y0 + dy, y1 - dy) if xfull else (y0, y1)
    sp = spans(xa, xb, rng, lmin, lmax)
    for i, (a, b) in enumerate(sp):  # the +Y and -Y faces
        for sy in (1, -1):
            e = sy * jit()
            ck = None
            if xfull and i == len(sp) - 1:
                ck = corner(1, sy)
            elif xfull and i == 0:
                ck = corner(-1, sy)
            yy = (y1 - dy, y1) if sy > 0 else (y0, y0 + dy)
            block(pc, m, a, b, yy[0] + e, yy[1] + e, z0, zt(), rng, rough, bevel=bevel, chip=ck)
    sp = spans(ya, yb, rng, lmin, lmax)
    for i, (a, b) in enumerate(sp):  # the +X and -X faces
        for sx in (1, -1):
            e = sx * jit() if sx > 0 or not jitter else rng.uniform(0.0, 0.1)  # the passage face only ever sets back
            ck = None
            if not xfull and i == len(sp) - 1:
                ck = corner(sx, 1)
            elif not xfull and i == 0:
                ck = corner(sx, -1)
            xx = (x1 - dx, x1) if sx > 0 else (x0, x0 + dx)
            block(pc, m, xx[0] + e, xx[1] + e, a, b, z0, zt(), rng, rough, bevel=bevel, chip=ck)


def fbox(m, x0, x1, y0, y1, z0, z1, g0, g1, gi0=None, gi1=None, bevel=0.15):
    """A battered box: grown by g0 at z0 and by g1 at z1 (a sloped wash where g1 < g0). The -X side (the passage) grows
    by gi0 / gi1 instead when given, so a wash never reaches into the opening."""
    gi0 = g0 if gi0 is None else gi0
    gi1 = g1 if gi1 is None else gi1
    tmp = bmesh.new()
    bmesh.ops.create_cube(tmp, size=1.0)
    for v in tmp.verts:
        top = v.co.z > 0
        g, gi = (g1, gi1) if top else (g0, gi0)
        x = (x0 - gi) if v.co.x < 0 else (x1 + g)
        y = (y0 - g) if v.co.y < 0 else (y1 + g)
        v.co = Vector((x, y, z1 if top else z0))
    if bevel > 0:
        bmesh.ops.bevel(tmp, geom=list(tmp.edges) + list(tmp.verts), offset=bevel, segments=1, affect="EDGES", profile=0.5)
    m.merge(tmp)
    tmp.free()


def pillow(ob, pc, seed):
    """Rock-faced blocks: every dressed face bulges out from its sunk joints, the crown broken by noise, so the courses
    read as split stone at gate distance (the plate) instead of sawn slabs. Under a carving the face stays dressed flat,
    as a carver would leave it."""
    if not getattr(pc, "blocks", None):
        return
    co, nr = G._co_nr(ob)
    amt = np.zeros(len(co))
    for c, h, rough in pc.blocks:
        d = co - c
        inside = np.all(np.abs(d) <= h + 0.12, axis=1)
        if not inside.any():
            continue
        ad = np.abs(d[inside])
        slack = h[None, :] - ad  # distance to each pair of faces
        face_axis = np.argmin(slack, axis=1)
        e = np.where(np.arange(3)[None, :] == face_axis[:, None], np.inf, slack).min(axis=1)  # distance to the face's edge
        r = min(1.4, 0.35 * float(np.sort(h)[1]) * 2)
        t = np.clip(e / r, 0, 1)
        amt[inside] = np.maximum(amt[inside], rough * t * t * (3 - 2 * t))
    for R in getattr(pc, "reliefs", []):
        a, b, n = R.local(co)
        amt[(np.abs(a) < R.w / 2 + R.sway + 0.4) & (np.abs(b) < R.ht / 2 + 0.4 + abs(R.rise)) & (n > -1.8) & (n < 0.6)] = 0.0
    n = 0.62 + 0.55 * G.fbm(co * 0.55, 3, seed) + 0.25 * G.fbm(co * 1.9, 2, seed + 1)
    ob.data.vertices.foreach_set("co", (co + nr * (amt * np.clip(n, 0.2, 1.4))[:, None]).astype(np.float32).ravel())
    ob.data.update()


def ebox(m, x0, x1, y0, y1, z0, z1, bevel=0.2, M=Matrix.Identity(4)):
    m.box(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (x1 - x0, y1 - y0, z1 - z0), M, bevel=bevel)


def ecollider(pc, x0, x1, y0, y1, z0, z1):
    pc.collider("Box", (x1 - x0, y1 - y0, z1 - z0), T((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2))


# ------------------------------------------------------------------------------------------------------ reliefs
_MAPS = {}


def hmap(name):
    if name not in _MAPS:
        f = RELIEF_DIR / f"{name}.npy"
        if not f.exists():
            raise FileNotFoundError(f"{f} missing: run tools/blender/landmarks/storm_crown_relief_prep.py first")
        _MAPS[name] = np.load(f, allow_pickle=False).astype(np.float64)
    return _MAPS[name]


def resample(h, rows, cols):
    r = np.linspace(0, h.shape[0] - 1, rows)
    c = np.linspace(0, h.shape[1] - 1, cols)
    r0 = np.clip(np.floor(r).astype(int), 0, h.shape[0] - 2)
    c0 = np.clip(np.floor(c).astype(int), 0, h.shape[1] - 2)
    fr, fc = (r - r0)[:, None], (c - c0)[None, :]
    a, b = h[r0][:, c0], h[r0][:, c0 + 1]
    d, e = h[r0 + 1][:, c0], h[r0 + 1][:, c0 + 1]
    return (a * (1 - fc) + b * fc) * (1 - fr) + (d * (1 - fc) + e * fc) * fr


class Relief:
    """A carving cut from a height map (relief/<name>.npy, row 0 = top, column 0 = the viewer's left) on a face: the
    map's w x ht rectangle centred at o on the face plane, a = along the face to a viewer's right, n = out of the face,
    up = world Z. A point stands base + h * proud out of the plane. cull=True: only the carved figure is built and its
    edge sinks `sink` into the wall (wings, head); cull=False: a whole panel whose rim sinks into the wall (the serpent's
    sunk panel). mirror flips the map left to right; rise lifts the tip end (the far end from the root) that much."""

    def __init__(self, name, o, a, n, w, ht, proud, base=0.0, mirror=False, cull=True, rise=0.0, sink=0.15, s_curve=None):
        self.name, self.o, self.a, self.n = name, np.array(o, float), np.array(a, float), np.array(n, float)
        self.w, self.ht, self.proud, self.base = w, ht, proud, base
        self.mirror, self.cull, self.rise, self.sink = mirror, cull, rise, sink
        self.s, self.sway, self.strain = s_curve, 0.0, None
        if s_curve:  # the bend's amplitude, capped so the carving's edge is never squeezed or stretched past max_strain
            k = 2 * math.pi * s_curve["periods"] / ht
            self.sway = min(s_curve["amp"], s_curve.get("max_strain", 0.6) / (k * k * w / 2))

    def bend(self, A, B):
        """The S: a curve deform of the face-plane grid. The centreline runs x = c(z); each row (constant B) is laid
        across the curve along its normal, so a row keeps its width and the carving's detail is bent, never sheared.
        phase is in turns; the sign follows a (the viewer's right), so a mirrored face bends the mirrored way."""
        sc = self.s
        k = 2 * math.pi * sc["periods"] / self.ht
        th = k * B + 2 * math.pi * sc["phase"]
        sgn = -1.0 if self.mirror else 1.0
        c, dc = sgn * self.sway * np.sin(th), sgn * self.sway * k * np.cos(th)
        nl = np.sqrt(1 + dc * dc)
        return c + A / nl, B - A * dc / nl

    def local(self, co):
        d = co - self.o
        return d @ self.a, d[:, 2], d @ self.n

    def grid(self, step, low):
        h = hmap(self.name + ("_low" if low else ""))
        cols, rows = max(2, round(self.w / step) + 1), max(2, round(self.ht / step) + 1)
        h = np.clip(resample(h, rows, cols), 0, 1)
        if self.mirror:
            h = h[:, ::-1]
        A = np.broadcast_to(np.linspace(-self.w / 2, self.w / 2, cols)[None, :], (rows, cols))
        B = np.broadcast_to(np.linspace(self.ht / 2, -self.ht / 2, rows)[:, None], (rows, cols)).copy()
        if self.rise:  # the map's tip is at its left end (column 0) unless mirrored
            t = (A + self.w / 2) / self.w if self.mirror else (self.w / 2 - A) / self.w
            B += self.rise * t * t
        if self.s:
            A, B = self.bend(A, B)
        thr = 0.02
        on = h > thr
        d = self.base + h * self.proud
        if self.cull:
            d = np.where(on, d, -self.sink)
            keep = on[:-1, :-1] | on[1:, :-1] | on[:-1, 1:] | on[1:, 1:]
        else:
            d[0, :] = d[-1, :] = d[:, 0] = d[:, -1] = -self.sink
            keep = np.ones((rows - 1, cols - 1), bool)
        P = (self.o[None, None, :] + A[..., None] * self.a + B[..., None] * np.array([0.0, 0.0, 1.0])
             + d[..., None] * self.n)
        if self.s:  # strain = how much a cell's height along the curve changed, over the carved cells only
            dv = np.hypot(np.diff(A, axis=0), np.diff(B, axis=0))[:, :-1] / (self.ht / (rows - 1))
            k_on = keep if self.cull else np.ones_like(keep)
            self.strain = (float(dv[k_on].min()), float(dv[k_on].max()))
        idx = np.arange(rows * cols).reshape(rows, cols)
        # winding (i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1) faces along n, since n = a x up
        Q = np.stack([idx[:-1, :-1], idx[1:, :-1], idx[1:, 1:], idx[:-1, 1:]], -1)[keep]
        used = np.unique(Q)
        remap = np.full(rows * cols, -1)
        remap[used] = np.arange(len(used))
        return P.reshape(-1, 3)[used], remap[Q]


def relief_object(R, step, low, tag):
    V, Q = R.grid(step, low)
    me = bpy.data.meshes.new(f"Relief_{R.name}_{tag}")
    me.from_pydata(V.tolist(), [], Q.tolist())
    me.validate(clean_customdata=False)
    me.shade_smooth()
    ob = bpy.data.objects.new(me.name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def join_into(target, obs):
    if not obs:
        return
    with bpy.context.temp_override(active_object=target, selected_editable_objects=[target] + obs,
                                   selected_objects=[target] + obs):
        bpy.ops.object.join()


def add_reliefs(pc, lows, highs, seed):
    """The LOW relief (from the blurred map) into the LOW Stone, the HIGH (detailed lightly, never pillowed) into the
    HIGH Stone, after the masonry has been subdivided and weathered."""
    reliefs = getattr(pc, "reliefs", [])
    if not reliefs:
        return 0, 0
    lo = [relief_object(R, LOW_STEP, True, f"LOW{i}") for i, R in enumerate(reliefs)]
    nlo = sum(len(o.data.polygons) for o in lo)
    for R in reliefs:
        if R.s:
            log(f"  {R.name} S bend: sway {R.sway:.2f}, length kept {R.strain[0]:.2f} .. {R.strain[1]:.2f} along the curve")
    join_into(lows["Stone"], lo)
    nhi = 0
    if "Stone" in highs:
        hi = [relief_object(R, HIGH_STEP, False, f"HIGH{i}") for i, R in enumerate(reliefs)]
        for i, o in enumerate(hi):
            G.detail(o, bump=0.008, pit=0.01, freq=1.6, seed=seed + 11 * i)
        nhi = sum(len(o.data.polygons) for o in hi)
        join_into(highs["Stone"], hi)
    return nlo, nhi


# ------------------------------------------------------------------------------------------------------------ pier
def pier(pc, rng):
    s, k = pc.m("Stone"), pc.m("Basalt")
    pc.blocks, pc.reliefs = [], []
    lo, up, wa = PL["lower"], PL["upper"], PL["wash"]
    sk = PR["skirt"]
    g = max(sk["grow"], lo["grow_out"] + 0.4)
    ebox(k, PX0 - lo["grow_in"], PX1 + g, -PY - g, PY + g, sk["z0"], sk["z1"], bevel=0.1)  # buried, so an uneven pad never gaps
    # the lower plinth: two courses of huge rough basalt, wide (the plate's broad base)
    # grow_y is less than grow_out: the arena face must stop at the fight box face (layout test 2a), and the piers are
    # mirrored by a 180 degree turn, so front and back grow alike; the plate's front view reads only the x width
    go, gi, gy = lo["grow_out"], lo["grow_in"], lo.get("grow_y", lo["grow_out"])
    zz = np.linspace(lo["z"][0], lo["z"][1], lo["courses"] + 1)
    lmin, lmax = lo.get("block", (6.0, 9.5))
    for c in range(lo["courses"]):
        ring(pc, k, PX0 - gi, PX1 + go, -PY - gy, PY + gy, zz[c], zz[c + 1], rng, c, depth=3.6, lmin=lmin, lmax=lmax,
             rough=lo["rough"], chips=lo.get("chips", 0.4), bevel=lo.get("bevel", 0.2),
             ztop=lo.get("ztop") if c == lo["courses"] - 1 else None)
    ecollider(pc, PX0 - gi, PX1 + go, -PY - gy, PY + gy, lo["z"][0], lo["z"][1])
    # the upper plinth: three courses, each stepped in from the one below
    n = len(up["grow_out"])
    if up.get("course_h"):  # uneven course heights, scaled to fill the tier
        ch = np.array(up["course_h"], float)
        zz = up["z"][0] + np.concatenate([[0.0], np.cumsum(ch)]) * (up["z"][1] - up["z"][0]) / ch.sum()
    else:
        zz = np.linspace(up["z"][0], up["z"][1], n + 1)
    lmin, lmax = up.get("block", (6.0, 10.0))
    for c in range(n):
        go, gi = up["grow_out"][c], up["grow_in"][c]
        ring(pc, s, PX0 - gi, PX1 + go, -PY - go, PY + go, zz[c], zz[c + 1], rng, c + 1, depth=3.4, lmin=lmin, lmax=lmax,
             rough=up["rough"], chips=up.get("chips", 0.35), bevel=up.get("bevel", 0.2), ztop=up.get("ztop"))
        ecollider(pc, PX0 - gi, PX1 + go, -PY - go, PY + go, zz[c], zz[c + 1])
    # the wash: a drip lip, then a slope back to the shaft face, where the snow lies (never grown into the passage)
    go, gi = up["grow_out"][-1], up["grow_in"][-1]
    lip = wa.get("lip", 0.6) * 0.5
    zl = wa["z"][0] + 0.35
    ebox(s, PX0 - gi, PX1 + go + lip, -PY - go - lip, PY + go + lip, wa["z"][0], zl, bevel=0.12)
    fbox(s, PX0, PX1, -PY, PY, zl, wa["z"][1], go, -SH["inset"] + 0.06, gi0=gi, gi1=-SH["inset"] + 0.06)
    ecollider(pc, PX0 - gi, PX1 + go, -PY - go, PY + go, wa["z"][0], wa["z"][1])
    # the shaft: big rock-faced ashlar in a quoin bond, pilaster strips coursed with it on the front and back faces
    n = max(1, round((SZ1 - SZ0) / COURSE_H))
    dz = (SZ1 - SZ0) / n
    for c in range(n):
        za, zb = SZ0 + c * dz, SZ0 + (c + 1) * dz
        ring(pc, s, SX0, SX1, -SY, SY, za, zb, rng, c, depth=SH["depth"], lmin=SH["block"][0], lmax=SH["block"][1],
             rough=SH["rough"], chip=PR["chip"], chips=0.3)
        for side in ((1, -1) if PIL_ON else ()):
            for xa, xb in (PIL["inner"], PIL["outer"]):
                y0, y1 = (SY - 0.4, SY + PP) if side > 0 else (-SY - PP, -SY + 0.4)
                ck = None
                if side > 0 and xb >= SX1 - 1e-6:  # the outer front pilaster shares the shaft's big spall
                    d = spall(PR["chip"], (za + zb) / 2, rng)
                    ck = (d + PP, 1, 1) if d else None
                elif rng.random() < 0.3:
                    ck = (rng.uniform(0.4, 0.9), rng.choice((1, -1)), side)
                block(pc, s, xa, xb, y0, y1, za, zb, rng, rough=0.3, bevel=0.18, chip=ck)
    pc.shaft_courses = n
    ecollider(pc, SX0, SX1, -SY - PP, SY + PP, SZ0, CPT["z"][0])
    # the serpent, carved on the coursing (round 3: no sunk panel) and bent into an S; front mirrored, so its head turns
    # in to the passage
    (rx0, rx1), (rz0, rz1) = RP["x"], RP["z"]
    w, ht, xc, zc = rx1 - rx0, rz1 - rz0, (rx0 + rx1) / 2, (rz0 + rz1) / 2
    kw = dict(base=RP.get("base", 0.3), cull=RP.get("cull", False), s_curve=RP.get("s_curve"))
    pc.reliefs += [Relief("serpent", (xc, SY, zc), (-1, 0, 0), (0, 1, 0), w, ht, RP["proud"], mirror=True, **kw),
                   Relief("serpent", (xc, -SY, zc), (1, 0, 0), (0, -1, 0), w, ht, RP["proud"], mirror=False, **kw)]
    # the capital band, grown over the pilasters, and the impost of through-stones under the lintel
    gx, gy = CPT["grow"], max(CPT["grow"], PP + 0.3)
    ring(pc, s, SX0 - gx, SX1 + gx, -SY - gy, SY + gy, CPT["z"][0], CPT["z"][1], rng, 1, lmin=7.0, lmax=10.0, rough=0.18,
         solid=True, chips=0.3)
    g = IMP["grow"]
    ring(pc, s, SX0 - g, SX1 + g, -SY - g, SY + g, IMP["z0"], IMP["z1"], rng, 0, lmin=7.0, lmax=11.0, rough=0.2, solid=True)
    ecollider(pc, SX0 - gx, SX1 + gx, -SY - gy, SY + gy, CPT["z"][0], IMP["z1"])
    # spalls from the broken corner, lying on the lower plinth's front ledge
    lg, ug = lo.get("grow_y", lo["grow_out"]), up["grow_out"][0]
    for _ in range(3):
        rx, ry = rng.uniform(PX1 - 4.0, PX1 + ug), rng.uniform(PY + ug + 0.15, max(PY + ug + 0.2, PY + lg - 0.15))
        th_ = rng.uniform(0.5, 0.9)
        R = T(rx, ry, lo["z"][1] + th_ / 2 - 0.1) @ rot(rx=rng.uniform(-0.2, 0.2), ry=rng.uniform(-0.2, 0.2), rz=rng.uniform(0, math.pi))
        s.box((0, 0, 0), (rng.uniform(0.8, 1.5), rng.uniform(0.6, 1.0), th_), R, bevel=0.14)
    return IMP["z1"]


# ---------------------------------------------------------------------------------------------------------- lintel
def lintel(pc, rng):
    s = pc.m("Stone")
    pc.blocks, pc.reliefs = [], []
    j = lambda v: rng.uniform(-v, v)  # noqa: E731
    # the architrave: through-stones, standing a little proud, so the soffit is real stone
    az0, az1 = AR["z"]
    ring(pc, s, -LX, LX, -PY - 0.3, PY + 0.3, az0, az1, rng, 0, lmin=7.0, lmax=11.0, rough=0.2, solid=True, chips=0.4)
    # the frieze: two big courses, dressed flat under the wings (pillow() leaves carved faces alone)
    n = max(1, round((LZ1 - az1) / LINTEL_COURSE_H))
    dz = (LZ1 - az1) / n
    for c in range(n):
        ring(pc, s, -LX, LX, -PY, PY, az1 + c * dz, az1 + (c + 1) * dz, rng, c + 1, depth=3.4, lmin=8.0, lmax=12.0,
             rough=0.3, chips=0.35, jitter=None)
    # the keystone: one stone through the frieze up to the cap's top, proud of both faces, carrying the head
    block(pc, s, -KX, KX, -KY, KY, KZ0, KZ1, rng, rough=0.15, bevel=0.3)
    hx, hz = HD["x"], HD["z"]
    hw, hh, hzc = hx[1] - hx[0], hz[1] - hz[0], (hz[0] + hz[1]) / 2
    pc.reliefs += [Relief("head", (0, KY, hzc), (-1, 0, 0), (0, 1, 0), hw, hh, HD["proud"]),
                   Relief("head", (0, -KY, hzc), (1, 0, 0), (0, -1, 0), hw, hh, HD["proud"])]
    # the wings: the Farvahar's left wing on the viewer's left of each face, mirrored on the right, roots at the keystone
    ww, wz = WG["tip_x"] - WG["root_x"], WG["z"]
    wh, wzc, ac = wz[1] - wz[0], (wz[0] + wz[1]) / 2, (WG["tip_x"] + WG["root_x"]) / 2
    for a, n_, y in (((-1, 0, 0), (0, 1, 0), PY), ((1, 0, 0), (0, -1, 0), -PY)):
        for side in (-1, 1):  # -1: the viewer's left half (tip at the left, as scanned)
            o = np.array([0.0, y, wzc]) + side * ac * np.array(a, float)
            pc.reliefs.append(Relief("wing", o, a, n_, ww, wh, WG["proud"], mirror=side > 0, rise=WG["rise_at_tip"]))
    # the cap: long slabs, the east end's front corner broken away
    cx, cy = CAP["x"][1], CAP["y"][1]
    edges = [e for e, _ in spans(-cx, cx, rng, 11.0, 17.0)] + [cx]
    for i in range(len(edges) - 1):
        x0, x1 = edges[i] + 0.03, edges[i + 1] - 0.03
        if i == len(edges) - 2:
            d = 2.6
            pts = [(x0, -cy), (x1, -cy), (x1, cy - d), (x1 - 0.7, cy - d * 0.55), (x1 - d * 0.5, cy - 0.5), (x1 - d, cy), (x0, cy)]
            s.prism(pts, depth=CAP["z1"] - CAP["z0"] - 0.03, M=T(0, 0, CAP["z0"] + 0.03))
            pc.breaks.append((Vector((x1 - d * 0.5, cy - d * 0.5, CAP["z1"] - 0.6)), 3.4))
        else:
            ebox(s, x0, x1, -cy, cy, CAP["z0"] + 0.03, CAP["z1"], bevel=0.3, M=rot(rz=j(0.003)))
            pc.blocks.append((np.array([(x0 + x1) / 2, 0.0, (CAP["z0"] + CAP["z1"]) / 2]), np.array([(x1 - x0) / 2, cy, (CAP["z1"] - CAP["z0"]) / 2]), 0.3))
    ecollider(pc, -LX, LX, -PY - 0.3, PY + 0.3, LZ0, LZ1)
    ecollider(pc, -cx, cx, -cy, cy, CAP["z0"], CAP["z1"])
    ecollider(pc, -KX, KX, -KY, KY, KZ0, KZ1)
    return KZ1


# ----------------------------------------------------------------------------------------------------------- stair
ST = GT["stair"]


def stair(pc, rng):
    """The threshold platform and a flight each way (parts.json "stair": risers, rise, tread), between sloped cheek walls
    ending in newels outside; inside the passage the piers flank the flight."""
    s, k = pc.m("Stone"), pc.m("Basalt")
    pc.blocks = []
    pf = ST["platform"]
    px0, px1 = pf["x"]
    ztop = pf["z"][1]
    ebox(k, px0, px1, pf["y"][0], pf["y"][1], pf["z"][0], 0.0, bevel=0.08)  # buried skirt
    yin = pf["y"][0] + (ST["risers"] - 1) * ST["tread"]  # the inner flight takes the passage's inner stretch
    ymid = (yin + pf["y"][1]) / 2 + rng.uniform(-0.6, 0.6)
    for (y0, y1) in ((yin, ymid), (ymid, pf["y"][1])):  # two rows of through-slabs
        for a, b in spans(px0, px1, rng, 4.6, 7.2):
            block(pc, s, a, b, y0, y1, 0.0, ztop, rng, rough=0.16, bevel=0.22)
    sx0, sx1 = ST["x"]
    n, rise, tr = ST["risers"], ST["rise"], ST["tread"]
    ch = ST["cheek"]
    run = (n - 1) * tr  # n risers: n - 1 treads, then the floor
    for side in (1, -1):
        # outside the flight starts at the gate face; inside it starts back in the passage, so it ends at the inner face
        yb = side * pf["y"][1] if side > 0 else pf["y"][0] + run
        for i in range(n - 1):  # tread i: solid to the ground, its top one rise below the last
            zt = ztop - rise * (i + 1)
            ya, yc = sorted((yb + side * tr * i, yb + side * tr * (i + 1)))
            for a, b in spans(sx0 if side > 0 else px0, sx1 if side > 0 else px1, rng, 4.0, 6.8):
                block(pc, s, a, b, ya, yc, 0.0, zt, rng, rough=0.2, bevel=0.2,
                      chip=(rng.uniform(0.35, 0.7), rng.choice((1, -1)), side) if rng.random() < 0.2 else None)
            ecollider(pc, sx0 if side > 0 else px0, sx1 if side > 0 else px1, ya, yc, 0.0, zt)
        if side < 0:
            continue  # inside the passage the piers flank the flight; no cheek walls
        cx0, cx1 = ch["x"]
        for sx in (1, -1):
            xa, xc = sorted((sx * cx0, sx * cx1))
            yf = yb + side * (run - ch["newel"]["len"] * 0.5)
            # the cheek wall: a sloped coping over long blocks, from the gate face down to the newel
            m_len = abs(yf - yb)
            segs = max(2, round(m_len / 7.0))
            for kk in range(segs):
                t0, t1 = kk / segs, (kk + 1) / segs
                ya, yc = sorted((yb + side * m_len * t0, yb + side * m_len * t1))
                h0 = ch["top_at_platform"] + (ch["top_at_foot"] - ch["top_at_platform"]) * t0
                tmp = bmesh.new()
                bmesh.ops.create_cube(tmp, size=1.0)
                for v in tmp.verts:  # a wedge: its top slopes along the flight
                    yy = ya if v.co.y < 0 else yc
                    tt = abs(yy - yb) / m_len
                    hz = ch["top_at_platform"] + (ch["top_at_foot"] - ch["top_at_platform"]) * tt
                    v.co = Vector(((xa + 0.03) if v.co.x < 0 else (xc - 0.03), yy + (0.03 if v.co.y < 0 else -0.03), 0.0 if v.co.z < 0 else hz - 0.03))
                bmesh.ops.bevel(tmp, geom=list(tmp.edges) + list(tmp.verts), offset=0.2, segments=1, affect="EDGES", profile=0.5)
                s.merge(tmp)
                tmp.free()
                pc.blocks.append((np.array([(xa + xc) / 2, (ya + yc) / 2, h0 / 2]), np.array([(xc - xa) / 2, (yc - ya) / 2, h0 / 2]), 0.3))
            ecollider(pc, xa, xc, *sorted((yb, yf)), 0.0, ch["top_at_platform"])
            ny0, ny1 = sorted((yf, yf + side * ch["newel"]["len"]))
            block(pc, s, xa - 0.2, xc + 0.2, ny0, ny1, 0.0, ch["newel"]["z1"], rng, rough=0.4, bevel=0.25)
            ecollider(pc, xa - 0.2, xc + 0.2, ny0, ny1, 0.0, ch["newel"]["z1"])
    ecollider(pc, px0, px1, yin, pf["y"][1], 0.0, ztop)
    for _ in range(5):  # spalls and grit at the newels' feet
        sx = rng.choice((1, -1))
        rx, ry = sx * rng.uniform(ch["x"][1] + 0.3, ch["x"][1] + 2.2), rng.uniform(pf["y"][1] + 2.0, pf["y"][1] + run + 1.5)
        th_ = rng.uniform(0.4, 0.8)
        R = T(rx, ry, th_ / 2 - 0.1) @ rot(rx=rng.uniform(-0.2, 0.2), ry=rng.uniform(-0.2, 0.2), rz=rng.uniform(0, math.pi))
        s.box((0, 0, 0), (rng.uniform(0.7, 1.5), rng.uniform(0.6, 1.2), th_), R, bevel=0.12)
    return ztop


PIECES = {"Pier": ("StormCrown_GatePier", pier, ("Stone", "Basalt")),
          "Lintel": ("StormCrown_GateLintel", lintel, ("Stone",)),
          "Stair": ("StormCrown_GateStair", stair, ("Stone", "Basalt"))}


# ------------------------------------------------------------------------------------------------------------ HIGH
def high(lo, pc, seed, stone=True):
    me = lo.data.copy()
    me.name = "HI_" + lo.data.name
    ob = bpy.data.objects.new("HI_" + lo.name, me)
    bpy.context.scene.collection.objects.link(ob)
    bm = bmesh.new()
    bm.from_mesh(me)
    for _ in range(10):
        long = [e for e in bm.edges if e.calc_length() > MAX_EDGE]
        if not long:
            break
        bmesh.ops.subdivide_edges(bm, edges=long, cuts=1, use_grid_fill=True)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    me.shade_smooth()
    pillow(ob, pc, seed + 7)
    FG.weather(ob, chip=0.22, erode=0.006, freq=0.45, seed=seed, edge_pct=(88, 99.6))
    G.detail(ob, bump=0.02, pit=0.024, freq=1.4, seed=seed + 1)
    if pc.breaks and stone:
        co, nr = G._co_nr(ob)
        amp = np.zeros(len(co))
        for p, rad in pc.breaks:
            amp = np.maximum(amp, G.sst(rad, 0.4 * rad, np.linalg.norm(co - np.array(p), axis=1)))
        d = amp * (0.2 * G.fbm(co * 0.8, 3, seed + 3) + 0.14 * G.fbm(co * 2.6, 2, seed + 4))
        ob.data.vertices.foreach_set("co", (co + nr * d[:, None]).astype(np.float32).ravel())
        ob.data.update()
    return ob


def tri_count(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)


# -------------------------------------------------------------------------------------------------------------- run
def build(key):
    name, fn, roles = PIECES[key]
    rng = random.Random(f"stormcrown-gate-{key}")
    pc = Piece(name, roles)
    top = fn(pc, rng)
    H.NAME, H.ROLES = name, roles
    lows = H.objects(pc)
    highs = {}
    low_only = os.environ.get("SCG_MODE") == "lowgeo"  # a light check: LOW meshes and numbers only (no HIGH, no lock)
    for i, role in enumerate(roles if not low_only else ()):
        highs[role] = high(lows[role], pc, 61 + 7 * i + (0 if key == "Pier" else 100), stone=role == "Stone")
    nlo, nhi = add_reliefs(pc, lows, highs, 300 + (0 if key == "Pier" else 50))
    lo_b, hi_b = FG.bbox(list(lows.values()))
    log(f"{name}: reliefs LOW {nlo} faces, HIGH {nhi}  LOW " + " ".join(f"{r}={tri_count(o)}" for r, o in lows.items())
        + "  HIGH " + " ".join(f"{r}={tri_count(o)}" for r, o in highs.items())
        + f"  top={top:.1f}  bbox {np.round(lo_b, 2).tolist()} .. {np.round(hi_b, 2).tolist()}")
    return name, roles, pc, lows, highs, lo_b, hi_b


def render_kw(key):
    if key == "Stair":
        return {"views": (("q34", 215.0), ("front", 180.0)), "ez": 12.0, "res": (1500, 900)}
    if key == "Pier":
        (rx0, rx1), (rz0, rz1) = RP["x"], RP["z"]
        return {"views": (("q34", 215.0), ("front", 180.0), ("outer", 90.0)), "ez": 22.0, "res": (1100, 1500),
                "close": (180.0, Vector((rx0 - 2.4, SY - 1, rz0 - 0.6)), Vector((rx1 + 2.4, SY + 2.5, rz1 + 0.6)), 27.0)}
    return {"views": (("q34", 205.0), ("front", 180.0)), "ez": 49.0, "res": (1700, 800),
            "close": (180.0, Vector((-14.0, KY - 1, LZ0 - 0.5)), Vector((14.0, KY + 3.0, KZ1 + 0.8)), 48.0)}


def run(key, out, mode):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    t = time.time()
    name, roles, pc, lows, highs, lo_b, hi_b = build(key)
    rkw = render_kw(key)
    if mode in ("geo", "lowgeo"):  # numbers only: no render, no bake
        return []
    if mode == "clay":
        cm = G.clay_mat()
        for role in roles:
            highs[role].data.materials.append(cm)
            lows[role].hide_render = True
        snow_clay(list(highs.values()))
        files = G.render_set(name, list(highs.values()), out / "renders", "clay", **rkw)
        log(f"{name} clay {time.time() - t:.0f}s")
        return files
    import vesp_bake as VB
    srcs = {"Stone": (H.src("rock_04", "cold grey stone"), 6.0), "Basalt": (H.src("dark_rock", "basalt"), 5.0)}
    for role in roles:
        srcmap, tl = srcs[role]
        highs[role].data.materials.append(VB.hi_material(f"Hi_SC{role}", srcmap, tile=tl, metal=0.0))
        VB.unwrap(lows[role])
        log(f"HIGH {role} {VB.tris(highs[role])} tris")
    frost = dict(frost=0.75, frost_col=(0.84, 0.87, 0.91), frost_nz=(0.5, 0.85), frost_break=(0.44, 0.6))
    looks = {
        "Stone": VB.Look(base=0.36, grime=0.5, edge=0.32, sat=0.12, stone_tint=(0.96, 0.99, 1.04), lichen=0.12,
                         lichen_col=(0.7, 0.71, 0.72), cavity=0.9, rough_base=0.8, wet_gloss=0.2, streak_dark=0.24, **frost),
        "Basalt": VB.Look(base=0.13, grime=0.35, edge=0.55, sat=0.1, stone_tint=(0.95, 0.98, 1.04), cavity=0.7,
                          rough_base=0.72, wet_gloss=0.3, streak_dark=0.16, **frost),
    }
    pivot = "the passage centre on the court floor (x = 0, y = 0, z = 0); front +Y to the crown stair"
    if key == "Pier":
        pivot += "; place twice at the same CFrame, the second turned 180 about the vertical"
    files, entry = G.finish(name, "StormCrown", lows, highs, out, looks, {r: (0.4, 0.9) for r in roles},
                            "Poly Haven rock_04, dark_rock (CC0); reliefs from CC-BY-4.0 scans (assets/CREDITS.md)",
                            extra={"collision": {r: "Primitives" for r in roles}, "colliders": pc.colliders, "pivot": pivot},
                            builder=BUILDER, render_kw=rkw)
    G.merge_manifest(out, {name: entry}, "Storm Crown kit")
    log(f"{name} bake {time.time() - t:.0f}s")
    return files


def snow_clay(objs, seed=5):
    """Clay review only: a second, pale material on up-facing faces, broken by noise, standing in for the bake's frost so
    the side-by-side reads the plate's snow on ledges, washes and treads."""
    sm = bpy.data.materials.new("ClaySnow")
    sm.use_nodes = True
    p = next(n for n in sm.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    p.inputs["Base Color"].default_value = (0.62, 0.64, 0.68, 1)
    p.inputs["Roughness"].default_value = 0.9
    for o in objs:
        me = o.data
        if len(me.materials) < 2:
            me.materials.append(sm)
        n = len(me.polygons)
        nz = np.zeros(n * 3)
        me.polygons.foreach_get("normal", nz)
        ce = np.zeros(n * 3)
        me.polygons.foreach_get("center", ce)
        ce = ce.reshape(-1, 3) @ np.array(o.matrix_world)[:3, :3].T + np.array(o.matrix_world)[:3, 3]
        up = (nz.reshape(-1, 3) @ np.array(o.matrix_world)[:3, :3].T)[:, 2]
        keep = (up > 0.72) & (G.fbm(ce * 0.9, 3, seed) > -0.15)
        me.polygons.foreach_set("material_index", keep.astype(np.int32))
        me.update()


def plate_view(objs, out, tag="clay"):
    """Render the assembly from the camera fitted to the plate (PLATE_CAM), at the plate's 1536 x 1024, film transparent
    so compare_gate_plate.py can score the silhouette against the plate's mask and lay the two side by side. Every mesh
    but the gate's own is hidden, so nothing else (the ground, the mannequin) reaches the alpha."""
    import json as _json
    cj = _json.loads(PLATE_CAM.read_text())["blender"]
    sc, cam, man = FG.setup_scene(int(os.environ.get("VESP_RENDER_SAMPLES", 64)))
    keep = {o.name for o in objs}
    for o in bpy.data.objects:
        if o.type in ("MESH", "CURVE", "SURFACE", "META", "FONT") and o.name not in keep:
            o.hide_render = True
    sc.render.film_transparent = True
    sc.render.resolution_x, sc.render.resolution_y = cj["resolution"]
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    cam.data.sensor_fit = "HORIZONTAL"
    cam.data.sensor_width = 36.0
    cam.data.lens = cj["lens_mm_on_36mm_sensor"]
    cam.data.shift_x = cam.data.shift_y = 0.0
    cam.data.clip_end = 8000.0
    cam.location = Vector(cj["location"])
    cam.rotation_euler = Vector(cj["forward"]).to_track_quat("-Z", "Y").to_euler()
    f = Path(out) / "renders" / f"StormCrown_Gate_{tag}_plate.png"
    sc.render.filepath = str(f)
    bpy.ops.render.render(write_still=True)
    log(f"render {f.name} (plate camera, lens {cam.data.lens:.1f} mm)")
    return f


def hooks(cm):
    """The forged banner hooks (storm_crown_hook.py's hook_geo.blend: its HI_ meshes if it has them, else all), placed as
    the plate hangs them. Clay review only; in game the layout places the hook prop."""
    if not HOOK_BLEND.exists():
        log(f"no hooks: {HOOK_BLEND} missing")
        return []
    with bpy.data.libraries.load(str(HOOK_BLEND), link=False) as (src, dst):
        dst.objects = list(src.objects)
    obs = [o for o in dst.objects if o is not None and o.type == "MESH"]
    use = [o for o in obs if o.name.startswith("HI_")] or obs
    placed = []
    for M in HOOKS:
        for o in use:
            c = o.copy()
            c.data = o.data
            c.matrix_world = M @ o.matrix_world
            bpy.context.scene.collection.objects.link(c)
            placed.append(c)
    for o in use:
        o.data.materials.clear()
        o.data.materials.append(cm)
    log(f"hooks: {len(use)} meshes x {len(HOOKS)} ({', '.join(o.name for o in use)})")
    return placed


def assembly(out):
    """Both piers, the lintel, the stair and the hooks together, as placed, in clay: the check against the plate."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    objs = []
    for key in ("Pier", "Lintel", "Stair"):
        name, roles, pc, lows, highs, lo_b, hi_b = build(key)
        for role in roles:
            bpy.data.objects.remove(lows[role])
            objs.append(highs[role])
            if key == "Pier":
                twin = highs[role].copy()
                twin.matrix_world = Matrix.Rotation(math.pi, 4, "Z")
                bpy.context.scene.collection.objects.link(twin)
                objs.append(twin)
    cm = G.clay_mat()
    for o in objs:
        if not o.data.materials:
            o.data.materials.append(cm)
    objs += hooks(cm)
    snow_clay(objs)
    rkw = {"views": (("q34", 215.0), ("front", 180.0), ("court", 0.0)), "ez": 18.0, "res": (1500, 1000),
           "man_xy": (-PX1 - 4.0, PY + 3.0)}
    files = G.render_set("StormCrown_Gate", objs, out / "renders", "clay", **rkw)
    return files + [plate_view(objs, out)]


def main():
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = Path(a[0] if a else ROOT / "assets/source/landmarks/storm_crown_kit").resolve()
    (out / "renders").mkdir(parents=True, exist_ok=True)
    mode = os.environ.get("SCG_MODE", "clay")
    keys = os.environ.get("SCG_PIECES", "Pier,Lintel,Stair,Assembly").split(",")
    log(f"Blender {bpy.app.version_string}  mode={mode}  pieces={keys}")
    rows = [assembly(out) if k == "Assembly" else run(k, out, mode) for k in keys]
    if mode in ("geo", "lowgeo"):
        return
    dst = out / "renders" / f"StormCrown_Gate_{mode}_sheet.jpg"
    FG.sheet(rows, dst)
    log("sheet", dst)


if __name__ == "__main__":
    main()
