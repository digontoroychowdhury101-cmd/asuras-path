"""Storm Crown kit, pieces 1-2: the serpent ring pillar (kit_01) and its fallen drums (kit_02).

  blender -b --python-exit-code 1 -P tools/blender/landmarks/storm_crown_pillars.py -- [out_dir]
  default out_dir: assets/source/landmarks/storm_crown_kit      env: SCP_MODE=clay|bake  SCP_PIECES=Standing,Snapped,Fallen

Twelve of these ring the Storm Crown, the summit where Skarn is chained (Overworld.crownDressing). Sizes come from
assets/source/landmarks/storm_crown_kit/parts.json, the plate from outputs/boss-integration-2026-12-03/wyrm-apex/inspiration/kit/.
  Standing: 88.8 tall. A stepped basalt plinth whose dado carries a winged serpent disc on each face, four drums with a
            limbless wyrm wound up the front in three S-bends (tail curled on the first drum, head on the fourth turned to the
            side), an astragal, a square block with a keystone corbel and a pair of folded stone wings on each face, and a
            two-course slab. The wyrm's mass is real geometry in LOW; its scales, crest, eye and mouth live in the bake.
  Snapped:  the plinth, two drums, and the third sheared in a climbing break about 58 up; the fourth drum and the broken
            top of the third lie at the foot on +X with spalls.
  Fallen:   no plinth. Drums 1-3 lie end to end along +X; the fourth lies at the end still joined to the capital block,
            whose +Y face keeps its wing bracket.
Hard-surface LOW -> HIGH (subdivided, chipped, pitted, the relief carved, snapped faces roughened) -> vesp_bake per role
on CC0 Poly Haven bases (outputs/vesperhold/THIRD_PARTY.md):
  Stone   rock_04, cold neutral grey (the plate's weathered masonry), frost on top faces, pale ash in the folds
  Basalt  dark_rock, the black plinth steps
Units studs, Z up. Pivot: the plinth foot centre on the court floor (z = 0). The carved front faces +Y.
Lightning, where any is added later, is azure and white. Nothing here is drawn from another game's dragon.
"""
import json
import math
import os
import random
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent))
sys.path.insert(0, str(HERE.parent / "vesperhold"))
import bmesh  # noqa: E402
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Matrix, Vector, kdtree  # noqa: E402

import bellwood_temple_hall as H  # noqa: E402  (objects / src)
import vesperhold_figures as FG  # noqa: E402
import vesperhold_gargoyles as G  # noqa: E402
from lobby_kit_geo import Mesh  # noqa: E402
from vesperhold_figures import log  # noqa: E402

_frame_cam = G.frame_cam


def frame_cam_fit(cam, lo, hi, az, ez, res, fill=0.9):
    """frame_cam reads tan(angle / 2) as the horizontal half-width; with AUTO fit a portrait frame makes the angle the
    vertical one, which cropped the plinth and slab. Fit the sensor to the width so its maths holds."""
    cam.data.sensor_fit = "HORIZONTAL"
    return _frame_cam(cam, lo, hi, az, ez, res, fill)


G.frame_cam = frame_cam_fit

ROOT = HERE.parents[2]
BUILDER = "tools/blender/landmarks/storm_crown_pillars.py (win, drums + carved wyrm relief + wing brackets + Cycles bake)"
PARTS = json.loads((ROOT / "assets/source/landmarks/storm_crown_kit/parts.json").read_text())
P = PARTS["pillar"]
SH, CP, PL = P["shaft"], P["capital"], P["plinth"]

HEIGHT = P["height"]
FOOT, NECK = SH["z0"], SH["z1"]
R0, R1 = SH["r_foot"], SH["r_neck"]
DRUMS = SH["drums"]
DH = (NECK - FOOT) / DRUMS
SEGS = 64
BLOCK = CP["block"]["w"] / 2
BLOCK_Z0, BLOCK_Z1 = CP["block"]["z0"], CP["block"]["z1"]
DADO_W, DADO_Z0, DADO_Z1 = PL["dado"]["w"], PL["dado"]["z0"], PL["dado"]["z1"]

if bpy.app.version[:2] != (5, 3):
    raise SystemExit(f"storm_crown_pillars.py was written for Blender 5.3, not {bpy.app.version_string}")


class Piece:
    def __init__(self, name, roles):
        self.name, self.roles = name, roles
        self.meshes = {}
        self.drums = []  # (M, z0, z1): a drum in pillar coordinates, placed by M
        self.faces = []  # (M, normal angle): a dado face carrying the emblem
        self.breaks = []  # (point, radius) snapped stone, roughened in high()
        self.colliders = []

    def m(self, role):
        if role not in self.meshes:
            self.meshes[role] = Mesh(f"{self.name}__{role}", role, 8.0)
        return self.meshes[role]

    def collider(self, shape, size, M):
        loc, q = M.to_translation(), M.to_quaternion()
        self.colliders.append({"shape": shape, "size": [round(v, 2) for v in size],
                               "position": [round(v, 2) for v in loc], "quat_wxyz": [round(v, 4) for v in q]})


def T(x=0.0, y=0.0, z=0.0):
    return Matrix.Translation((x, y, z))


def rot(rx=0.0, ry=0.0, rz=0.0):
    return Matrix.Rotation(rz, 4, "Z") @ Matrix.Rotation(ry, 4, "Y") @ Matrix.Rotation(rx, 4, "X")


# A face frame: local X along the face (to a viewer's right), local Y up, local Z out of the face. The +Y face of the
# pillar is phi = 0; the others turn about Z.
FACE = Matrix(((-1, 0, 0, 0), (0, 0, 1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))


def face_frame(phi, dist, M=Matrix.Identity(4)):
    return M @ rot(rz=phi) @ T(0, dist, 0) @ FACE


def shaft_r(z):
    t = max(0.0, min(1.0, (z - FOOT) / (NECK - FOOT)))
    return R0 + (R1 - R0) * t + 0.06 * math.sin(math.pi * t)  # slight entasis


# ------------------------------------------------------------------------------------------------------------ plinth
def plinth(pc, M, rng):
    b, s = pc.m("Basalt"), pc.m("Stone")
    j = lambda a: rng.uniform(-a, a)  # noqa: E731
    for st in PL["steps"]:
        h = st["z1"] - st["z0"]
        b.box((0, 0, st["z0"] + h / 2), (st["w"], st["w"], h), M @ rot(rz=j(0.012)), bevel=0.22)
    zc = [DADO_Z0 + (DADO_Z1 - DADO_Z0) * k / PL["dado"]["courses"] for k in range(PL["dado"]["courses"] + 1)]
    for k in range(len(zc) - 1):  # coursed, each course a little off true
        h = zc[k + 1] - zc[k]
        b.box((j(0.04), j(0.04), zc[k] + h / 2), (DADO_W, DADO_W, h), M @ rot(rz=j(0.008)), bevel=0.16)
    for k in range(4):
        pc.faces.append((M, k * math.pi / 2))
    for cn in PL["cornice"]:
        h = cn["z1"] - cn["z0"]
        s.box((0, 0, cn["z0"] + h / 2), (cn["w"], cn["w"], h), M @ rot(rz=j(0.01)), bevel=0.2)
    bm_ = PL["base_moulding"]
    z0 = bm_["z0"]
    s.lathe([(6.9, z0), (bm_["r_max"], z0 + 0.25), (bm_["r_max"], z0 + 0.8), (6.72, z0 + 1.2), (6.45, z0 + 1.3),
             (6.5, z0 + 1.5), (R0 + 0.1, z0 + 1.9), (R0, FOOT)], SEGS, M)
    st0 = PL["steps"][0]
    pc.collider("Box", (st0["w"], st0["w"], DADO_Z0), M @ T(0, 0, DADO_Z0 / 2))
    pc.collider("Box", (DADO_W, DADO_W, FOOT - DADO_Z0), M @ T(0, 0, (DADO_Z0 + FOOT) / 2))


# ------------------------------------------------------------------------------------------------------------- drums
def drum_profile(z0, z1, rng, n=10):
    """A drum from z0 to z1: each end is pinched in (a sunken bed joint), the face between is dressed."""
    pts = []
    for k in range(n + 1):
        z = z0 + (z1 - z0) * k / n
        r = shaft_r(z) + rng.uniform(-0.03, 0.03)
        if k == 0 or k == n:
            r -= 0.2
        pts.append((r, z))
    pts.insert(1, (shaft_r(z0) - 0.05, z0 + 0.14))
    pts.insert(-1, (shaft_r(z1) - 0.05, z1 - 0.14))
    return pts


def drums(pc, M, rng, upto=DRUMS, first=0):
    s = pc.m("Stone")
    j = lambda a: rng.uniform(-a, a)  # noqa: E731
    for k in range(first, upto):
        z0, z1 = FOOT + k * DH, FOOT + (k + 1) * DH
        D = M @ T(j(0.05), j(0.05), 0) @ rot(rz=j(0.15))
        s.lathe(drum_profile(z0, z1, rng), SEGS, D, phase=rng.random())
        pc.drums.append((D, z0, z1))
    return FOOT + upto * DH


# ----------------------------------------------------------------------------------------------------------- capital
def feather(L, w):
    """A feather blade seen from the front: root at the origin, tip at (L, 0), rounded tip, slim quill end."""
    top, bot = [], []
    n = 9
    for k in range(n + 1):
        t = k / n
        hw = w / 2 * (0.5 + 0.5 * math.sin(math.pi / 2 * min(1.0, t * 1.6)))
        if t > 0.72:
            hw *= math.sqrt(max(0.0, 1 - ((t - 0.72) / 0.28) ** 2))
        top.append((L * t, hw))
        bot.append((L * t, -hw * 0.8))
    return [(x, y) for x, y in bot] + [(x, y) for x, y in reversed(top[1:-1])]


def wing(s, F, side, rng, root=(1.6, 77.6), z_top=84.0, x_max=5.4):
    """A folded stone wing on a face frame F (local X along the face, Y up, Z out): seven feathers fanned from the root
    under the slab, the upper ones standing further out like a corbel, and a covert mass over their roots."""
    rx, ry = root[0] * side, root[1]
    for k in range(7):
        a = math.radians(12 + 50 * k / 6)
        L = 0.96 * min((x_max - root[0]) / math.cos(a), (z_top - ry) / math.sin(a))
        w = 1.05 - 0.04 * k
        depth = 0.6 + 0.25 * k + rng.uniform(-0.05, 0.05)
        ang = a if side > 0 else math.pi - a
        s.prism(feather(L, w), depth=depth, M=F @ T(rx, ry, 0) @ rot(rz=ang))
    for k, (a, L, w, dep) in enumerate(((30, 3.0, 1.5, 2.4), (44, 2.2, 1.2, 2.6))):  # coverts over the quills
        ang = math.radians(a) if side > 0 else math.pi - math.radians(a)
        s.prism(feather(L, w), depth=dep, M=F @ T(rx, ry, 0) @ rot(rz=ang))


def capital(pc, M, rng, faces=(0, 1, 2, 3), slab=True):
    s = pc.m("Stone")
    rt = shaft_r(NECK)
    a0, a1 = CP["astragal"]["z0"], CP["astragal"]["z1"]
    s.lathe([(rt - 0.2, a0), (rt + 0.25, a0 + 0.15), (rt + 0.45, a0 + 0.5), (rt + 0.45, a0 + 1.0), (rt + 0.2, a0 + 1.35),
             (rt, a1), (0.0, a1)], SEGS, M)
    s.box((0, 0, (BLOCK_Z0 + BLOCK_Z1) / 2), (2 * BLOCK, 2 * BLOCK, BLOCK_Z1 - BLOCK_Z0), M @ rot(rz=rng.uniform(-0.01, 0.01)),
          bevel=0.3)
    ks = CP["keystone_corbels"]
    for k in faces:
        F = face_frame(k * math.pi / 2, BLOCK - 0.05, M)
        zs = (ks["z0"], ks["z0"] + 3.0, ks["z0"] + 5.2, ks["z1"])  # a stepped corbel, deeper at each step up
        for i in range(3):
            pr = ks["proj"] * (0.45 + 0.275 * i)
            wd = ks["w"] + 0.3 * i
            s.box((0, (zs[i] + zs[i + 1]) / 2, pr / 2), (wd, zs[i + 1] - zs[i], pr), F, bevel=0.15)
        for side in (-1, 1):
            wing(s, F, side, rng, root=tuple(CP["wing_brackets"]["root"]))
    if not slab:
        return BLOCK_Z1
    for c in CP["slab"]:
        h, w = c["z1"] - c["z0"], c["w"]
        n = c["blocks"]
        yaw = rng.uniform(-0.012, 0.012)
        for i in range(n):  # coursed blocks across X: real joints
            x = -w / 2 + w * (i + 0.5) / n
            s.box((x + rng.uniform(-0.03, 0.03), 0, c["z0"] + h / 2), (w / n - 0.06, w, h), M @ rot(rz=yaw), bevel=0.25)
    top = CP["slab"][-1]["z1"]
    pc.collider("Box", (2 * BLOCK, 2 * BLOCK, BLOCK_Z1 - a0), M @ T(0, 0, (a0 + BLOCK_Z1) / 2))
    w0 = CP["slab"][0]["w"]
    pc.collider("Box", (w0, w0, top - BLOCK_Z1), M @ T(0, 0, (BLOCK_Z1 + top) / 2))
    return top


# ------------------------------------------------------------------------------------------------------------ breaks
def snapped_top(pc, M, rng, top, base=5.0, rise=3.4, ledge=2.2):
    """The drum above `top` sheared across `base` studs up: the break climbs from one side to the other and stands up
    in a ledge where the stone split along its bedding. Faceted, meeting the shaft at a hard arris."""
    s = pc.m("Stone")
    j = lambda a: rng.uniform(-a, a)  # noqa: E731
    segs, a0 = SEGS, rng.uniform(0, 2 * math.pi)
    low = top + base
    lg = a0 + math.pi + j(0.4)
    rhos = (1.0, 0.88, 0.74, 0.58, 0.42, 0.27, 0.14, 0.04)
    ths = [2 * math.pi * k / segs for k in range(segs)]
    jag = {(i, k): rng.uniform(-1, 1) for i in range(len(rhos)) for k in range(segs)}

    def h(i, k):
        rho, th = rhos[i], ths[k]
        z = low + rise * 0.5 * (1 + rho * math.cos(th - a0))
        d = math.cos(th - lg) * rho
        z += ledge / (1 + math.exp(-(d - 0.35) * 18))
        z += 0.45 * abs(math.sin(3.0 * th + 4.0 * rho + a0))
        return z + 0.24 * jag[(i, k)] * (0.4 + rho)

    rim = [h(0, k) for k in range(segs)]
    side = []
    for zf, inset in ((0.0, 0.2), (0.14, 0.05)):
        r = shaft_r(top + zf) - inset
        side.append([M @ Vector((r * math.cos(t), r * math.sin(t), top + zf)) for t in ths])
    for f in (0.25, 0.5, 0.75, 0.92, 1.0):
        side.append([M @ Vector((shaft_r(top) * math.cos(t), shaft_r(top) * math.sin(t), top + 0.14 + (rim[k] - top - 0.14) * f))
                     for k, t in enumerate(ths)])
    s.grid(side, wrap=True)
    face = []
    for i, rho in enumerate(rhos):
        r = shaft_r(top) * rho
        face.append([M @ Vector((r * math.cos(t), r * math.sin(t), h(i, k))) for k, t in enumerate(ths)])
    s.grid(face, wrap=True, expect=M.to_3x3() @ Vector((0, 0, 1)))
    s.poly(face[-1])
    pc.drums.append((M, top, low + rise + ledge + 0.8))  # the relief runs up the stump to the break
    pc.breaks.append((M @ Vector((0, 0, low + rise / 2 + 0.8)), 6.2))
    return low + rise + ledge + 0.6, a0


def rubble(pc, rng, centre, spread, n, size=(0.7, 2.4)):
    s = pc.m("Stone")
    for _ in range(n):
        a, d = rng.uniform(0, 2 * math.pi), rng.uniform(0, spread)
        th = rng.uniform(*size) * 0.6
        R = T(centre[0] + d * math.cos(a), centre[1] + d * math.sin(a), th / 2 - 0.1) @ rot(
            rx=rng.uniform(-0.15, 0.15), ry=rng.uniform(-0.15, 0.15), rz=rng.uniform(0, math.pi))
        s.box((0, 0, 0), (rng.uniform(*size), rng.uniform(*size) * 0.8, th), R, bevel=0.14)


def lying(pc, D_pillar, z0, z1, x, y, yaw, roll):
    """Place a pillar-space segment z0..z1 lying along +X from x, on the floor. Returns its frame."""
    r = shaft_r((z0 + z1) / 2)
    at = T(x + (z1 - z0) / 2, y, r - 0.18) @ rot(rz=yaw)
    return at @ rot(rx=roll) @ rot(ry=math.pi / 2) @ T(0, 0, -(z0 + z1) / 2), at


# ------------------------------------------------------------------------------------------------------------ pieces
def standing(pc, rng):
    M = rot(ry=math.radians(0.4), rz=rng.uniform(-0.03, 0.03))
    plinth(pc, Matrix.Identity(4), rng)
    drums(pc, M, rng)
    top = capital(pc, M, rng)
    pc.collider("Cylinder", (NECK - FOOT + 0.6, 2 * R0, 2 * R0), M @ T(0, 0, (FOOT + NECK) / 2) @ rot(ry=math.pi / 2))
    return top


def snapped(pc, rng):
    s = pc.m("Stone")
    M = rot(ry=math.radians(0.9), rz=rng.uniform(-0.03, 0.03))
    plinth(pc, Matrix.Identity(4), rng)
    top = drums(pc, M, rng, upto=2)
    crest, a0 = snapped_top(pc, M, rng, top)
    pc.collider("Cylinder", (crest - 2.0 - FOOT, 2 * R0, 2 * R0), M @ T(0, 0, (FOOT + crest - 2.0) / 2) @ rot(ry=math.pi / 2))
    # the fourth drum came down on +X and rolled clear of the plinth; the broken crown of the third lies beside it
    z0, z1 = FOOT + 3 * DH, NECK
    D, at = lying(pc, M, z0, z1, 12.5, -4.0, 0.35, rng.uniform(0, 2 * math.pi))
    s.lathe(drum_profile(z0, z1, rng), SEGS, D)
    pc.drums.append((D, z0, z1))
    pc.collider("Cylinder", (z1 - z0, 2 * shaft_r(z0), 2 * shaft_r(z0)), at)
    chunk = [(rng.uniform(3.6, 4.6) * math.cos(q), rng.uniform(3.6, 4.6) * math.sin(q)) for q in
             [2 * math.pi * i / 9 for i in range(9)]]
    C = T(14.0, 8.5, 0.0) @ rot(rx=0.12, ry=-0.08, rz=0.6)
    s.prism(chunk, depth=4.2, M=C)
    pc.breaks.append((C @ Vector((0, 0, 4.2)), 4.8))
    pc.collider("Box", (8.4, 8.4, 4.2), C @ T(0, 0, 2.1))
    rubble(pc, rng, (11.0, 2.0), 6.0, 9)
    return crest


def fallen(pc, rng):
    """Toppled along +X: drums 1-3 end to end, then the fourth still joined to the capital block."""
    s = pc.m("Stone")
    j = lambda a: rng.uniform(-a, a)  # noqa: E731
    x = 0.0
    for k in range(3):
        z0, z1 = FOOT + k * DH, FOOT + (k + 1) * DH
        D, at = lying(pc, None, z0, z1, x, j(0.6), j(0.06), rng.uniform(-0.5, 0.5))
        s.lathe(drum_profile(z0, z1, rng), SEGS, D)
        pc.drums.append((D, z0, z1))
        pc.collider("Cylinder", (z1 - z0, 2 * shaft_r(z0), 2 * shaft_r(z0)), at)
        for end in (z0, z1):  # the joints sheared on impact
            if rng.random() < 0.7:
                pc.breaks.append((D @ Vector((shaft_r(end) * 0.7, 0, end)), 2.6))
        x += (z1 - z0) + rng.uniform(0.9, 1.6)
    # drum 4 + astragal + block, laid down so the block sits on a face and the drum rests on its rim
    z0 = FOOT + 3 * DH
    best = None
    for tilt in np.linspace(-0.06, 0.06, 25):
        L = rot(ry=math.pi / 2 + tilt) @ T(0, 0, -z0)
        dz = min((L @ Vector((shaft_r(z0) * math.cos(q), shaft_r(z0) * math.sin(q), z0))).z for q in np.linspace(0, 2 * math.pi, 33))
        bz = min((L @ Vector((sx * BLOCK, sy * BLOCK, zz))).z for sx in (-1, 1) for sy in (-1, 1) for zz in (BLOCK_Z0, BLOCK_Z1))
        if best is None or abs(dz - bz) < best[0]:
            best = (abs(dz - bz), tilt, min(dz, bz))
    _, tilt, zmin = best
    L = T(x, j(0.5), -zmin) @ rot(rz=j(0.05)) @ rot(ry=math.pi / 2 + tilt) @ T(0, 0, -z0)
    s.lathe(drum_profile(z0, NECK, rng), SEGS, L)
    pc.drums.append((L, z0, NECK))
    capital(pc, L, rng, faces=(0,), slab=False)
    pc.breaks.append((L @ Vector((0, 0, BLOCK_Z1)), 5.5))  # where the slab tore off
    pc.collider("Cylinder", (DH, 2 * R1, 2 * R1), L @ T(0, 0, z0 + DH / 2) @ rot(ry=math.pi / 2))
    pc.collider("Box", (2 * BLOCK, 2 * BLOCK, BLOCK_Z1 - NECK), L @ T(0, 0, (NECK + BLOCK_Z1) / 2))
    rubble(pc, rng, (x * 0.5, 7.5), 4.5, 5)
    rubble(pc, rng, (x * 0.8, -7.0), 4.0, 4)
    return 2 * R0


PIECES = {"Standing": ("StormCrown_PillarStanding", standing, ("Stone", "Basalt")),
          "Snapped": ("StormCrown_PillarSnapped", snapped, ("Stone", "Basalt")),
          "Fallen": ("StormCrown_PillarFallen", fallen, ("Stone",))}


# ---------------------------------------------------------------------------------------------------- wyrm relief
def smooth01(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)


def wyrm_path():
    """Samples (u, z) of the body's centre line on the unrolled shaft, u = arc studs from the front (+Y), tail first;
    the half-width at each; their arc length; and the head frame at the end."""
    Z0, Z1, n = FOOT + 4.5, NECK - 6.8, 700
    main = []
    for i in range(n + 1):
        s = i / n
        z = Z0 + (Z1 - Z0) * s
        th = (0.5 + 0.42 * s) * math.sin(2 * math.pi * 1.55 * s + 0.45)
        main.append((th * shaft_r(z), z, 0.35 + 1.45 * smooth01(s / 0.32) - 0.3 * smooth01((s - 0.86) / 0.14)))
    # the tail curls back on itself under the first bend
    (u0, z0, _), (u1, z1, _) = main[0], main[4]
    tx, tz = u0 - u1, z0 - z1
    tl = math.hypot(tx, tz)
    tx, tz = tx / tl, tz / tl
    px, pz = -tz, tx  # perpendicular
    cx, cz = u0 + px * 1.3, z0 + pz * 1.3
    a0 = math.atan2(z0 - cz, u0 - cx)
    sign = 1 if (-math.sin(a0) * tx + math.cos(a0) * tz) > 0 else -1
    curl = []
    m = 140
    for i in range(1, m + 1):
        f = i / m
        a, r = a0 + sign * f * 2.3 * math.pi, 1.3 * (1 - 0.62 * f)
        curl.append((cx + r * math.cos(a), cz + r * math.sin(a), 0.35 * (1 - 0.65 * f)))
    pts = list(reversed(curl)) + main
    U = np.array([(p[0], p[1]) for p in pts])
    W = np.array([p[2] for p in pts])
    seg = np.linalg.norm(np.diff(U, axis=0), axis=1)
    Lc = np.concatenate([[0.0], np.cumsum(seg)])
    Tg = np.gradient(U, axis=0)
    Tg /= np.maximum(np.linalg.norm(Tg, axis=1, keepdims=True), 1e-9)
    end, te = U[-1], Tg[-1]
    side = -1.0 if end[0] > 0 else 1.0  # the head turns away from the last bend, out over the open shaft
    hd = te + np.array([side * 1.1, 0.25])
    hd /= np.linalg.norm(hd)
    return U, W, Lc, Tg, end, hd


WYRM = None


def wyrm():
    global WYRM
    if WYRM is None:
        U, W, Lc, Tg, end, hd = wyrm_path()
        tree = kdtree.KDTree(len(U))
        for i, (u, z) in enumerate(U):
            tree.insert((u, z, 0.0), i)
        tree.balance()
        WYRM = (U, W, Lc, Tg, end, hd, tree)
    return WYRM


def seg_dist(p, a, b):
    ab = b - a
    t = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1)
    return np.linalg.norm(p - a - t[:, None] * ab, axis=1), t


HEAD_S = 1.45  # head layout scale; 1.3 still read as a snake's head against the 3.6-stud body


def capsule(p, a, b, w0, w1, h0, h1):
    """A rounded limb from a to b in the unrolled plane, tapering w0 -> w1 wide and h0 -> h1 proud."""
    d, t = seg_dist(p, np.asarray(a), np.asarray(b))
    w = w0 + (w1 - w0) * t
    return (h0 + (h1 - h0) * t) * np.sqrt(np.clip(1 - (d / w) ** 2, 0, 1))


def in_poly(p, poly):
    x, y = p[:, 0], p[:, 1]
    inside = np.zeros(len(p), bool)
    for (x1, y1), (x2, y2) in zip(poly, poly[1:] + poly[:1]):
        inside ^= ((y1 > y) != (y2 > y)) & (x < (x2 - x1) * (y - y1) / (y2 - y1 + 1e-12) + x1)
    return inside


PARTS_ = None


def wyrm_anatomy():
    """What makes the coil a wyrm and not a snake: dorsal spines raked to the tail, a fore and a hind leg with talons on
    the belly side, and a folded wing on the back over the shoulders. Returns capsules (a, b, w0, w1, h0, h1) and the
    wing membrane polygon, all in the unrolled (u, z) plane."""
    global PARTS_
    if PARTS_ is not None:
        return PARTS_
    U, W, Lc, Tg, end, hd, _ = wyrm()
    te = Tg[-1]
    side = -1.0 if end[0] > 0 else 1.0  # as in wyrm_path: the head turns toward `side`
    # B = back * (-T.y, T.x) is the back side; at the neck it faces away from the head's turn, so B . (-side, 0) > 0
    back = 1.0 if side * te[1] > 0 else -1.0
    caps = []

    def at(L):
        i = int(np.clip(np.searchsorted(Lc, L), 0, len(U) - 1))
        T = Tg[i]
        return U[i], T, back * np.array([-T[1], T[0]]), W[i]

    main0, Lend = Lc[140], Lc[-1]
    L = main0 + 1.6
    while L < Lend - 1.4:  # spines: base on the back edge, tip raked toward the tail
        p, T, B, w = at(L)
        k = 0.45 + 0.55 * min(1.0, w / 1.8)
        base = p + B * w * 0.7
        caps.append((base, base + B * 1.1 * k - T * 0.7 * k, 0.45 * k, 0.05, 0.5 * k + 0.12, 0.22))
        L += 1.15 + 0.25 * k
    for Lleg, k in ((Lend - 6.0, 1.75), (main0 + 0.27 * (Lend - main0), 1.95)):
        p, T, B, w = at(Lleg)
        Bl = -B
        s0 = p + Bl * 0.45 * w
        el = s0 + Bl * 1.45 * k - T * 0.95 * k  # the elbow (knee) folds back toward the tail
        wr = el + T * 1.3 * k + Bl * 0.45 * k  # the forearm reaches forward
        caps += [(s0, el, 0.55 * k, 0.36 * k, 0.9, 0.74), (el, wr, 0.34 * k, 0.24 * k, 0.74, 0.6),
                 (wr, wr + T * 0.01, 0.33 * k, 0.33 * k, 0.62, 0.62)]
        for ang in (15.0, 42.0, 70.0):  # three talons fanned forward and down
            r = math.radians(ang)
            dvec = T * math.cos(r) + Bl * math.sin(r)
            caps.append((wr + dvec * 0.2 * k, wr + dvec * 0.9 * k, 0.12 * k, 0.03, 0.5, 0.22))
    p, T, B, w = at(Lend - 10.5)  # the half-open wing, behind the foreleg, spread down over the open shaft
    root = p + B * 0.55 * w
    # Kept within about 60 degrees of the carved front (clay round 4: at 78 degrees it was edge-on), and wholly on the
    # third drum (clay round 5: it straddled the 59.9 bed joint, whose pinch and fade cut the membrane into shards)
    # clay round 5's preview: at 3 studs across, half the head's length, it read as a scrap. Now about 8 across and hung
    # from the shoulder like a resting dragon's: the arm out to the wrist, three long fingers fanned down, a thumb claw
    # up, and the membrane trailing back to the body toward the tail. Offsets are in shaft (u, z), not along the body.
    wj = root + np.array([-4.1, -0.6])
    tips = [wj + np.array([-3.5, -1.5]), wj + np.array([-2.2, -4.2]), wj + np.array([0.1, -5.5])]
    caps += [(root, wj, 0.62, 0.42, 1.0, 0.88), (wj, wj + np.array([-0.45, 0.65]), 0.2, 0.05, 0.7, 0.35)]
    caps += [(wj, f, 0.34, 0.12, 0.85, 0.5) for f in tips]
    p2, _, B2, w2 = at(Lend - 16.5)
    rest = p2 + B2 * 0.55 * w2  # the membrane's trailing root, down on the back
    poly = [root, wj, tips[0]]
    for f0, f1 in zip(tips, tips[1:] + [rest]):
        poly += [(f0 + f1) / 2 * 0.75 + wj * 0.25, f1]  # scalloped trailing edge between the fingers
    PARTS_ = (caps, [tuple(v) for v in poly])
    return PARTS_


def wyrm_parts(uz):
    caps, poly = wyrm_anatomy()
    # the membrane, low behind the bones; its edge rolls up over 0.45 studs instead of standing as a sheer step, which the
    # weathering pass chipped into what read as broken stone (clay round 3)
    h = np.zeros(len(uz))
    inside = in_poly(uz, poly)
    if inside.any():
        q = uz[inside]
        edge = np.full(len(q), np.inf)
        for a, b in zip(poly, poly[1:] + poly[:1]):
            edge = np.minimum(edge, seg_dist(q, np.asarray(a), np.asarray(b))[0])
        k = np.clip(edge / 0.45, 0, 1)
        h[inside] = 0.62 * k * k * (3 - 2 * k)
    for a, b, w0, w1, h0, h1 in caps:
        lo, hi = np.minimum(a, b) - max(w0, w1), np.maximum(a, b) + max(w0, w1)
        near = np.all((uz >= lo) & (uz <= hi), axis=1)
        if near.any():
            h[near] = np.maximum(h[near], capsule(uz[near], a, b, w0, w1, h0, h1))
    return h


def wyrm_height(uz, wpos, full, seed=0):
    """Height (studs, out of the shaft) of the carving at unrolled points uz (n, 2). full=False gives only the masses
    (body, head, horns) for the LOW; full=True adds the field cut, scales, crest, eye, mouth and wear for the HIGH."""
    U, W, Lc, Tg, end, hd, tree = wyrm()
    n = len(uz)
    idx = np.empty(n, int)
    for i in range(n):
        idx[i] = tree.find((uz[i, 0], uz[i, 1], 0.0))[1]
    off = uz - U[idx]
    d = np.linalg.norm(off, axis=1)
    tg = Tg[idx]
    w = W[idx]
    along = Lc[idx] + np.sum(off * tg, axis=1)
    across = tg[:, 0] * off[:, 1] - tg[:, 1] * off[:, 0]
    b = np.clip(1 - (d / w) ** 2, 0, 1)
    body = 1.0 * np.sqrt(w / 1.8) * b ** 0.6
    # head, in profile: crown up (+b side), jaw down; a along the head from the back of the skull to the snout
    hn = np.array([-hd[1], hd[0]])
    if hn[1] < 0:
        hn = -hn
    o = uz - end
    a, bb = (o @ hd) / HEAD_S, (o @ hn) / HEAD_S  # the head is drawn larger than its unit layout, well wider than the neck
    on = (a > -1.0) & (a < 4.1)
    top = np.interp(a, [-1.0, 0.3, 1.3, 2.4, 3.6, 4.1], [1.15, 1.5, 1.4, 1.0, 0.75, 0.0])
    bot = np.interp(a, [-1.0, 0.3, 1.3, 2.4, 3.6, 4.1], [1.1, 1.25, 1.1, 0.75, 0.5, 0.0])
    hw = np.where(bb > 0, top, bot)
    hh = np.interp(a, [-1.0, 0.5, 1.3, 2.4, 3.7, 4.1], [0.8, 1.0, 1.05, 0.85, 0.65, 0.2])
    head = np.where(on, hh * np.sqrt(np.clip(1 - (bb / np.maximum(hw, 1e-3)) ** 2, 0, 1)), 0.0)
    horns = np.zeros(n)
    for (h0, h1, wid, ht) in (((0.9, 1.0), (-2.9, 2.2), 0.36, 0.5), ((0.4, 0.8), (-2.3, 1.55), 0.3, 0.42)):
        p0, p1 = np.array(h0), np.array(h1)
        dh, t = seg_dist(np.stack([a, bb], 1), p0, p1)
        ww = wid * (1 - 0.75 * t)
        horns = np.maximum(horns, ht * (1 - 0.5 * t) * np.sqrt(np.clip(1 - (dh / ww) ** 2, 0, 1)))
    parts = wyrm_parts(uz)
    h = np.maximum(np.maximum(np.maximum(body, head), horns), parts)
    if not full:
        return h
    G_ = G
    worn = G_.sst(-0.35, 0.35, G_.fbm(wpos * 0.22, 3, seed))  # 0 = worn smooth, 1 = crisp
    field = np.where((d > w) & (d < w + 0.45) & (head < 0.01) & (parts < 0.01), -0.09 * (1 - (d - w) / 0.45), 0.0)
    # scales: staggered rows along the body, each scale a rounded plate whose free edge faces the tail
    p = 0.44
    k = np.floor(along / p)
    q = across / 0.42 + 0.5 * (np.mod(k, 2))
    fx = np.mod(along / p, 1.0)
    fq = np.mod(q, 1.0) - 0.5
    scale = 0.075 * (fx ** 0.7) * np.clip(1 - (2 * fq) ** 2, 0, 1) - 0.035
    belly = G_.sst(0.25, 0.6, b) * (head < 0.05)
    crest = 0.14 * np.exp(-(across / 0.17) ** 2) * (0.55 + 0.45 * np.abs(np.sin(along * math.pi / 0.9))) * belly
    h = h + (scale * belly + crest) * (0.3 + 0.7 * worn)
    # face: eye pit and brow, nostril, mouth line, a row of teeth
    def pit(ca, cb, r, dep):
        dd = np.hypot(a - ca, bb - cb)
        return dep * np.clip(1 - (dd / r) ** 2, 0, 1) * on

    h -= pit(1.45, 0.42, 0.24, 0.18) + pit(3.55, 0.28, 0.12, 0.1)
    brow = 0.16 * np.exp(-((np.hypot(a - 1.35, bb - 0.45) - 0.38) / 0.08) ** 2) * (bb > 0.45) * on
    mouth = np.where((a > 1.7) & (a < 4.0), np.exp(-((bb + 0.12 + 0.07 * (a - 1.7)) / 0.06) ** 2) * 0.16, 0.0) * on
    teeth = np.where((a > 2.0) & (a < 3.8), 0.06 * np.clip(np.sin(a * math.pi / 0.32), 0, 1) *
                     np.exp(-((bb + 0.28 + 0.07 * (a - 1.7)) / 0.07) ** 2), 0.0) * on
    h += (brow - mouth + teeth) * (0.4 + 0.6 * worn) + field
    return h


def emblem_height(xy):
    """The dado emblem in a face frame (x along the face, y up from the dado centre): spread wings either side of a
    coiled serpent disc, 0.3 proud."""
    x, y = xy[:, 0], xy[:, 1]
    h = np.zeros(len(x))
    # the coil: a spiral tube winding in to the centre, inside a ring
    rr, th = np.hypot(x, y - 0.2), np.arctan2(y - 0.2, x)
    for n in range(3):
        rad = 0.35 + 0.33 * (np.mod(th, 2 * math.pi) / (2 * math.pi) + n)
        dd = np.abs(rr - rad)
        h = np.maximum(h, 0.3 * np.sqrt(np.clip(1 - (dd / 0.13) ** 2, 0, 1)) * (rad < 1.3))
    h = np.maximum(h, 0.24 * np.sqrt(np.clip(1 - ((rr - 1.55) / 0.12) ** 2, 0, 1)))
    hd = np.hypot(x - 0.0, y - 1.25)  # the head at the outer end of the coil, rising over the ring
    h = np.maximum(h, 0.32 * np.sqrt(np.clip(1 - (hd / 0.36) ** 2, 0, 1)))
    for side in (-1, 1):
        for k in range(8):
            a = math.radians(-14 + 70 * k / 7)
            L = 4.8 - 0.32 * k
            cx, cy = side * (1.75 + L / 2 * math.cos(a)), 0.25 + L / 2 * math.sin(a)
            ca, sa = math.cos(a), math.sin(a) * side
            lx = (x - cx) * ca * side + (y - cy) * sa
            ly = -(x - cx) * sa + (y - cy) * ca * side
            qq = (lx / (L / 2)) ** 2 + (ly / 0.34) ** 2
            h = np.maximum(h, (0.2 + 0.015 * k) * np.sqrt(np.clip(1 - qq, 0, 1)))
        sx = np.hypot((x - side * 2.0) / 1.05, (y - 0.55) / 0.8)
        h = np.maximum(h, 0.3 * np.sqrt(np.clip(1 - sx ** 2, 0, 1)))
    return h * (np.abs(x) < DADO_W / 2 - 0.5) * (np.abs(y) < (DADO_Z1 - DADO_Z0) / 2 - 0.45)


def relief(obj, pc, full, seed=0):
    """Push the carving out of the stone: the wyrm on every drum (radially, in its drum's own frame) and the emblem on
    the dado faces (along the face normal)."""
    co, nr = G._co_nr(obj)
    out = np.zeros_like(co)
    for D, z0, z1 in pc.drums:
        inv = np.array(D.inverted())
        loc = co @ inv[:3, :3].T + inv[:3, 3]
        rho = np.hypot(loc[:, 0], loc[:, 1])
        th = np.arctan2(loc[:, 0], loc[:, 1])  # 0 at +Y (the front), positive toward +X
        rz = np.array([shaft_r(z) for z in np.clip(loc[:, 2], FOOT, NECK)])
        sel = (np.abs(rho - rz) < 0.45) & (loc[:, 2] >= z0 - 0.05) & (loc[:, 2] <= z1 + 0.05) & (np.abs(th) < 2.2)
        if not sel.any():
            continue
        uz = np.stack([th[sel] * rz[sel], loc[sel, 2]], 1)
        zl = loc[sel, 2]
        joint = G.sst(0.03, 0.14, np.minimum(zl - z0, z1 - zl))  # a crisp arris where the joint cuts the carving
        h = wyrm_height(uz, co[sel], full, seed) * joint
        radial = np.zeros((sel.sum(), 3))
        radial[:, 0], radial[:, 1] = loc[sel, 0] / rho[sel], loc[sel, 1] / rho[sel]
        world = radial @ np.array(D)[:3, :3].T
        out[sel] += world * h[:, None]
    if full:
        for M, phi in pc.faces:
            F = face_frame(phi, DADO_W / 2, M)
            inv = np.array(F.inverted())
            loc = co @ inv[:3, :3].T + inv[:3, 3]
            sel = (np.abs(loc[:, 2]) < 0.35) & (np.abs(loc[:, 0]) < DADO_W / 2) & (loc[:, 1] > DADO_Z0) & (loc[:, 1] < DADO_Z1)
            if not sel.any():
                continue
            xy = np.stack([loc[sel, 0], loc[sel, 1] - (DADO_Z0 + DADO_Z1) / 2], 1)
            h = emblem_height(xy)
            out[sel] += np.array(F)[:3, 2][None, :] * h[:, None]
    obj.data.vertices.foreach_set("co", (co + out).astype(np.float32).ravel())
    obj.data.update()
    return float(np.abs(out).max())


def tooling(obj, pc, seed=0):
    """Dressed drum faces: shallow vertical tooling every 0.85 studs, broken by wear, off the carving."""
    co, nr = G._co_nr(obj)
    cut = np.zeros(len(co))
    for D, z0, z1 in pc.drums:
        inv = np.array(D.inverted())
        loc = co @ inv[:3, :3].T + inv[:3, 3]
        rho = np.hypot(loc[:, 0], loc[:, 1])
        rz = np.array([shaft_r(z) for z in np.clip(loc[:, 2], FOOT, NECK)])
        sel = (np.abs(rho - rz) < 0.12) & (loc[:, 2] > z0 + 0.3) & (loc[:, 2] < z1 - 0.3)
        u = np.arctan2(loc[:, 0], loc[:, 1]) * rz
        g = np.exp(-((np.mod(u + 0.2 * G.fbm(co * 0.3, 2, seed), 0.85) - 0.42) / 0.09) ** 2)
        live = G.sst(-0.2, 0.3, G.fbm(co * 0.15, 2, seed + 1))
        cut = np.where(sel, np.maximum(cut, 0.035 * g * live), cut)
    obj.data.vertices.foreach_set("co", (co - nr * cut[:, None]).astype(np.float32).ravel())
    obj.data.update()


# ---------------------------------------------------------------------------------------------------- LOW / HIGH
LOW_EDGE = 0.45  # the LOW is subdivided this fine where the wyrm runs, so its mass is real geometry
MAX_EDGE = 0.32  # HIGH subdivision (studs)
FINE = 0.1  # HIGH on the carving: a scale is 0.44 long


def in_carving(co, pc, pad=0.6):
    hit = np.zeros(len(co), bool)
    for D, z0, z1 in pc.drums:
        inv = np.array(D.inverted())
        loc = co @ inv[:3, :3].T + inv[:3, 3]
        rho = np.hypot(loc[:, 0], loc[:, 1])
        th = np.arctan2(loc[:, 0], loc[:, 1])
        hit |= (rho > R1 - pad) & (rho < R0 + pad) & (np.abs(th) < 2.25) & (loc[:, 2] > z0 - 0.2) & (loc[:, 2] < z1 + 0.2)
    return hit


def in_emblem(co, pc):
    hit = np.zeros(len(co), bool)
    for M, phi in pc.faces:
        F = face_frame(phi, DADO_W / 2, M)
        inv = np.array(F.inverted())
        loc = co @ inv[:3, :3].T + inv[:3, 3]
        hit |= (np.abs(loc[:, 2]) < 0.5) & (np.abs(loc[:, 0]) < DADO_W / 2) & (loc[:, 1] > DADO_Z0 + 0.3) & (loc[:, 1] < DADO_Z1 - 0.3)
    return hit


def refine(bm, limit, zone, rounds=6):
    for _ in range(rounds):
        bm.verts.index_update()
        hit = zone(np.array([v.co for v in bm.verts]))
        long = [e for e in bm.edges if e.calc_length() > limit and (hit[e.verts[0].index] or hit[e.verts[1].index])]
        if not long:
            return
        bmesh.ops.subdivide_edges(bm, edges=long, cuts=1, use_grid_fill=True)


def low_relief(lo, pc):
    bm = bmesh.new()
    bm.from_mesh(lo.data)
    refine(bm, LOW_EDGE, lambda co: in_carving(co, pc, pad=0.3))
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    bm.to_mesh(lo.data)
    bm.free()
    lo.data.update()
    return relief(lo, pc, full=False)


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
    if stone:
        refine(bm, FINE, lambda co: in_carving(co, pc, pad=0.4) | in_emblem(co, pc), rounds=3)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    me.shade_smooth()
    if stone:
        tooling(ob, pc, seed=seed + 2)
        relief(ob, pc, full=True, seed=seed + 3)
    FG.weather(ob, chip=0.12, erode=0.006, freq=0.45, seed=seed, edge_pct=(90, 99.6))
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


# ------------------------------------------------------------------------------------------------------------- run
def run(key, out, mode):
    name, build, roles = PIECES[key]
    rdir = out / "renders"
    bpy.ops.wm.read_factory_settings(use_empty=True)
    t = time.time()
    rng = random.Random(f"stormcrown-{key}")
    pc = Piece(name, roles)
    top = build(pc, rng)
    H.NAME, H.ROLES = name, roles
    lows = H.objects(pc)
    highs = {}
    for i, role in enumerate(roles):  # HIGH from the plain LOW first, then the LOW takes the carving's mass
        highs[role] = high(lows[role], pc, 41 + 7 * i, stone=role == "Stone")
    if "Stone" in lows:
        lift = low_relief(lows["Stone"], pc)
        log(f"LOW relief: max lift {lift:.2f}")
    lo_b, hi_b = FG.bbox(list(lows.values()))
    log("LOW " + " ".join(f"{r}={sum(len(p.vertices) - 2 for p in o.data.polygons)}" for r, o in lows.items())
        + "  HIGH " + " ".join(f"{r}={sum(len(p.vertices) - 2 for p in o.data.polygons)}" for r, o in highs.items())
        + f"  top={top:.1f}  bbox {np.round(lo_b, 2).tolist()} .. {np.round(hi_b, 2).tolist()}  {time.time() - t:.1f}s")
    # frame_cam's az 0 looks from -Y; the carved front is +Y, so the views turn 180. Eye at mid-height for the tall pieces.
    ez = (hi_b[2] + lo_b[2]) / 2 if key != "Fallen" else 6.0
    rkw = {"views": (("q34", 215.0), ("front", 180.0), ("side", 90.0)), "ez": ez, "res": (1100, 1500),
           "close": (195.0, Vector((lo_b[0], lo_b[1], 15.0)) if key != "Fallen" else lo_b,
                     Vector((hi_b[0], hi_b[1], 62.0)) if key != "Fallen" else hi_b, 38.0 if key != "Fallen" else 6.0)}
    if key == "Fallen":
        rkw["res"] = (1600, 900)
    if mode == "clay":
        cm = G.clay_mat()
        for role in roles:
            highs[role].data.materials.append(cm)
            lows[role].hide_render = True
        return G.render_set(name, list(highs.values()), rdir, "clay", **rkw)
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
    files, entry = G.finish(name, "StormCrown", lows, highs, out, looks, {r: (0.4, 0.9) for r in roles},
                            "Poly Haven rock_04, dark_rock (CC0)",
                            extra={"collision": {r: "Primitives" for r in roles}, "colliders": pc.colliders,
                                   "pivot": "plinth foot centre, z = 0 on the court floor; carved front +Y"},
                            builder=BUILDER, render_kw=rkw)
    G.merge_manifest(out, {name: entry}, "Storm Crown kit")
    return files


def main():
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = Path(a[0] if a else ROOT / "assets/source/landmarks/storm_crown_kit").resolve()
    (out / "renders").mkdir(parents=True, exist_ok=True)
    mode = os.environ.get("SCP_MODE", "clay")
    keys = os.environ.get("SCP_PIECES", "Standing,Snapped,Fallen").split(",")
    log(f"Blender {bpy.app.version_string}  mode={mode}  pieces={keys}")
    rows = [run(k, out, mode) for k in keys]
    dst = out / "renders" / f"StormCrown_Pillars_{mode}_sheet.jpg"
    FG.sheet(rows, dst)
    log("sheet", dst)


if __name__ == "__main__":
    main()
