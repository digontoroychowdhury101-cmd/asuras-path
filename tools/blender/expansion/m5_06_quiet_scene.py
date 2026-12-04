"""Expansion M5-06: the quiet scene at the Warden's graves (M5-01) as real figures. A monk kneels on his heels towards the
graves, head bowed, palms together, a mala hanging from his hands, his ringed staff laid beside him and his alms bowl at
his knee. A porter sits on the ground with his legs out, leaning back on his roped bundle and its carrying frame, his
straw hat off on the grass and his walking stick against the frame. The censer is a bronze tripod on a rough granite
block, three sticks of incense in its ash, two mandarins and a cup of tea beside it.

  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --factory-startup --python-exit-code 1 \
      -P tools/blender/expansion/m5_06_quiet_scene.py -- <clay|full> [out_dir]
  default out_dir: work/expansion/m5_06 (give any other out_dir as an absolute path)   env: M506_BAKE=2048 (bake size)  M506_NORENDER=1
  M506_ONLY=Monk,Porter,Censer  M506_RENDERS=<stills dir> (default outputs/expansion/m5_06)

Reuse: built on the opening cast's code, not its meshes (NOTES.md says why the meshes do not fit). Geometry helpers
are tools/blender/zhao_v2/lib.py; both heads come from the opening cast's head sculptor (tools/blender/opening_cast/
heads.py) with new faces; materials use the Zhao v2 node builder and the opening cast recipes (kasaya patchwork, straw,
woven hat, rope, linen wraps, beads, iron, eye, hair). Everything is project-authored; there are no third-party sources.

Method (the opening cast's): every surface is built twice from the same landmarks, a MASTER (dense, with creases, fingers,
weave and chips) and a GAME mesh (the shipped sub-meshes). The masters' procedural materials and normals are baked onto
one 2048 atlas per group (Color, Normal, Roughness, Metal). Nothing is decimated; a sub-mesh over the cap fails the run.

Frames. Built in "cast space" (figure faces +Y, his right is +X, Z up, studs) and turned 180 degrees about Z at the end,
so the exported figure faces Blender -Y, which glb_split.py's Roblox axes read as -Z, the scene's front. Each group's
origin is its ClearedGround group frame: the floor point (Floor, Z = 0) at the group's At. Roblox row (x, y, z) in a group
is Blender (-x, z, y) here.
Outputs (out_dir): <Group>.glb (no images), maps/Vesp_QuietScene_<Group>__<Atlas>_{Color,Normal,Roughness,Metal}.png,
quiet_scene.blend, manifest.json; renders go to outputs/expansion/m5_06/.
"""
import json
import math
import os
import re
import sys
import time
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector, noise as mnoise

HERE = Path(__file__).resolve().parent
BL = HERE.parent
for p in (BL / "zhao_v2", BL / "opening_cast"):
    if str(p) not in sys.path:
        sys.path.insert(0, str(p))
import cast_mats as cm  # noqa: E402
import heads  # noqa: E402
import mats as zm  # noqa: E402
from lib import Piece, curve_pts, frames, gauss, lathe, rot, slab, tr, tube  # noqa: E402

V = Vector
G = gauss
ROOT = HERE.parents[2]
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
MODE = ARGS[0] if ARGS else "clay"
OUT = Path(ARGS[1]) if len(ARGS) > 1 else ROOT / "work/expansion/m5_06"
RENDERS = Path(os.environ.get("M506_RENDERS", ROOT / "outputs/expansion/m5_06"))
BAKE = int(os.environ.get("M506_BAKE", "2048"))
ONLY = set(filter(None, os.environ.get("M506_ONLY", "Monk,Porter,Censer").split(",")))
TRI_CAP = 17500
PREFIX = "QuietScene_"
TAU = 2 * math.pi
T0 = time.time()


def log(*a):
    print(f"[{time.time() - T0:7.1f}s]", *a, flush=True)


def smooth(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)


def lerp(a, b, t):
    return a + (b - a) * t


def sgp(v, p):
    return math.copysign(abs(v) ** (2.0 / p), v)


def fbm(p, octaves=4, seed=0.0):
    """Signed fractal noise (-1..1) at point p."""
    q = V(p) + V((seed * 17.3, seed * 5.1, seed * 9.7))
    return mnoise.fractal(q, 0.5, 2.0, octaves) * 0.9


# ============================================================================================ geometry
def cr(table, x, col):
    """Catmull-Rom through table rows (sorted by row[0]) for column col, clamped at the ends."""
    xs = [r[0] for r in table]
    if x <= xs[0]:
        return table[0][col]
    if x >= xs[-1]:
        return table[-1][col]
    i = max(k for k in range(len(xs) - 1) if xs[k] <= x)
    t = (x - xs[i]) / (xs[i + 1] - xs[i])
    p1, p2 = table[i][col], table[i + 1][col]
    p0 = table[i - 1][col] if i > 0 else p1
    p3 = table[i + 2][col] if i + 2 < len(table) else p2
    # tangents scaled for uneven spacing, then clamped so a flat row stays flat (no overshoot past the neighbours)
    m1 = (p2 - p0) * 0.5 if i > 0 else 0.0
    m2 = (p3 - p1) * 0.5 if i + 2 < len(table) else 0.0
    if (p1 - p0) * (p2 - p1) <= 0:
        m1 = 0.0
    if (p2 - p1) * (p3 - p2) <= 0:
        m2 = 0.0
    t2, t3 = t * t, t * t * t
    return (2 * t3 - 3 * t2 + 1) * p1 + (t3 - 2 * t2 + t) * m1 + (-2 * t3 + 3 * t2) * p2 + (t3 - t2) * m2


class Stack:
    """Superellipse rings stacked up Z. rows: (z, cy, rx, ryf, ryb, p); front is +Y (a = 0), his right +X (a = +pi/2)."""

    def __init__(self, rows, lean=None):
        self.rows, self.lean = rows, lean or (lambda z: 0.0)

    def at(self, z):
        return (cr(self.rows, z, 1) + self.lean(z),) + tuple(cr(self.rows, z, c) for c in (2, 3, 4, 5))

    def pt(self, a, z, off=0.0):
        cy, rx, ryf, ryb, p = self.at(z)
        s, c = math.sin(a), math.cos(a)
        return V((sgp(s, p) * (rx + off), cy + sgp(c, p) * ((ryf if c >= 0 else ryb) + off), z))

    def normal(self, a, z):
        e = 1e-3
        n = (self.pt(a + e, z) - self.pt(a - e, z)).cross(self.pt(a, z + e) - self.pt(a, z - e))
        if n.dot(self.pt(a, z) - V((0, self.at(z)[0], z))) < 0:
            n = -n
        return n.normalized()

    def build(self, pc, zs, na, mat, disp=None, cap0=True, cap1=True, matfn=None):
        rows = []
        for z in zs:
            rows.append([self.pt(TAU * k / na, z, disp(TAU * k / na, z) if disp else 0.0) for k in range(na)])
        vs, faces = pc.grid(rows, mat, closed_u=True, cap0=cap0, cap1=cap1)
        if matfn:
            for idx, f in enumerate(faces[:(len(zs) - 1) * na]):
                i = idx // na
                f.material_index = pc.mi(matfn((zs[i] + zs[i + 1]) / 2))
        return vs, faces

    def zs(self, z0, z1, step):
        n = max(2, int(round((z1 - z0) / step)))
        return sorted(set([z0 + (z1 - z0) * k / n for k in range(n + 1)] + [r[0] for r in self.rows if z0 < r[0] < z1]))


def surface_band(pc, stack, path_az, width, thick, off, mat, n, disp=None):
    """A flat cloth band lying on a Stack along a path of (a, z) control points, `off` outside the surface."""
    ctrl = [V((a, z, 0)) for a, z in path_az]
    pts = curve_pts(ctrl, n)
    P = [[], [], []]
    for i, q in enumerate(pts):
        a, z = q.x, q.y
        d = disp(a, z) if disp else 0.0
        c = stack.pt(a, z, off + d)
        nrm = stack.normal(a, z)
        j = min(len(pts) - 1, i + 1)
        k = max(0, i - 1)
        tang = stack.pt(pts[j].x, pts[j].y, off) - stack.pt(pts[k].x, pts[k].y, off)
        across = nrm.cross(tang).normalized()
        for r, w in enumerate((-0.5, 0.0, 0.5)):
            P[r].append(c + across * (w * width))
    return slab(pc, P, thick, mat)


def ring_tube(pc, stack, z, off, ru, rw, na, mat, disp=None):
    """A closed tube round a Stack at height z (a sash, a hem roll, a rope)."""
    path = [stack.pt(TAU * k / na, z, off + (disp(TAU * k / na, z) if disp else 0.0)) for k in range(na)]
    path.append(path[0])
    path.append(path[1])
    return tube(pc, path, (ru, rw), 8 if na < 80 else 12, mat, cap0=False, cap1=False)


def sleeve(pc, path, r_fn, sag_fn, na, mat, inner_mat, depth=4):
    """A cloth sleeve along path, its section an ellipse that hangs (sags) under the arm; the far end is an open mouth
    with a short inner wall, so the opening reads as cloth with depth around the wrist."""
    L = len(path)
    rows = []
    for i, c in enumerate(path):
        t = i / (L - 1)
        a, b = path[max(0, i - 1)], path[min(L - 1, i + 1)]
        T = (b - a).normalized()
        D = V((0, 0, -1)) - T * (-T.z)
        D = D.normalized() if D.length > 1e-4 else V((1, 0, 0))
        R = T.cross(D)
        r, sg = r_fn(t), sag_fn(t)
        rows.append([c + D * (sg * 0.5) + R * (r * math.cos(TAU * k / na)) + D * ((r + sg * 0.5) * math.sin(TAU * k / na))
                     for k in range(na)])
    centre = [sum(row, V()) / na for row in rows]
    inner = []
    for k in range(depth):
        src = rows[-1 - k]
        cc = centre[-1 - k]
        sc = 0.86 - 0.04 * k
        inner.append([cc + (p - cc) * sc for p in src])
    allrows = rows + inner
    vs, faces = pc.grid(allrows, mat, closed_u=True, cap0=True, cap1=True)
    m_in = pc.mi(inner_mat)
    for idx, f in enumerate(faces[:(len(allrows) - 1) * na]):
        if idx // na >= len(rows) - 1:
            f.material_index = m_in
    for f in faces[(len(allrows) - 1) * na:]:
        if (f.calc_center_median() - centre[-1]).length < (f.calc_center_median() - centre[0]).length:
            f.material_index = m_in
    return vs, faces


def frame_basis(fdir, pnorm):
    ez = fdir.normalized()
    ey = (pnorm - ez * pnorm.dot(ez)).normalized()
    ex = ey.cross(ez)
    return ex, ey, ez


def hand(pc, wrist, fdir, pnorm, thumb_side, hi, curl=0.0, mat="SKIN"):
    """A hand from the wrist along fdir, palm facing pnorm. MASTER: palm plus four fingers and a thumb; GAME: a mitten
    with the same outline and the thumb (the bake carries the finger gaps)."""
    ex, ey, ez = frame_basis(fdir, pnorm)       # ex across the hand, ey out of the palm, ez to the fingertips
    na = 20 if hi else 10
    thumb = ex * thumb_side

    def axis(s):   # (point, along, out-of-palm) on the hand's centre line, curling towards the palm past the knuckles
        if curl < 1e-3 or s <= 0.3:
            return wrist + ez * s, ez, ey
        R = 0.25 / curl
        th = (s - 0.3) / R
        p = wrist + ez * 0.3 + ez * (R * math.sin(th)) + ey * (R * (1 - math.cos(th)))
        return p, ez * math.cos(th) + ey * math.sin(th), ey * math.cos(th) - ez * math.sin(th)

    def ring(s, w, h, p=3.0, shift=0.0):
        c, _, n = axis(s)
        c = c + ex * shift
        return [c + ex * sgp(math.cos(TAU * k / na), p) * w + n * sgp(math.sin(TAU * k / na), p) * h for k in range(na)]

    palm = [(0.0, 0.075, 0.055), (0.08, 0.095, 0.058), (0.18, 0.108, 0.055), (0.28, 0.112, 0.05)]
    if hi:
        rows = [ring(s, w, h) for s, w, h in palm] + [ring(0.305, 0.1, 0.04), ring(0.315, 0.07, 0.022)]
        pc.grid(rows, mat, closed_u=True, cap0=True, cap1=True)
        for xo, L in ((-0.078, 0.2), (-0.027, 0.25), (0.027, 0.26), (0.078, 0.23)):
            xo = xo * thumb_side * -1
            n = 10
            pts = []
            for k in range(n):
                s = 0.27 + L * k / (n - 1)
                pts.append(axis(s)[0] + ex * xo * (1 - 0.1 * k / (n - 1)))
            tube(pc, pts, lambda t: 0.028 * (1 - 0.22 * t) + 0.0035 * G((t - 0.45) ** 2, 0.01), 10, mat)
    else:
        rows = [ring(s, w, h) for s, w, h in palm]
        rows += [ring(0.36, 0.108, 0.04), ring(0.45, 0.1, 0.035), ring(0.51, 0.085, 0.03), ring(0.535, 0.055, 0.02)]
        pc.grid(rows, mat, closed_u=True, cap0=True, cap1=True)
    tb = wrist + ez * 0.07 + thumb * 0.07 + ey * 0.02
    td = (ez * 0.75 + thumb * 0.55 + ey * 0.25).normalized()
    pts = [tb, tb + td * 0.11, tb + td * 0.19 + ez * 0.03, tb + td * 0.24 + ez * 0.07]
    tube(pc, curve_pts(pts, 10 if hi else 5), lambda t: 0.04 * (1 - 0.25 * t), 10 if hi else 6, mat)


def bead_loop(pc, ctrl, spacing, r, hi, mat="BEAD"):
    pts = curve_pts([V(p) for p in ctrl], 400)
    acc, out = 0.0, [pts[0]]
    for a, b in zip(pts, pts[1:]):
        acc += (b - a).length
        if acc >= spacing:
            out.append(b)
            acc = 0.0
    seg = 12 if hi else 6
    for c in out:
        prof = [(math.sin(math.pi * k / (seg // 2)) * r, -math.cos(math.pi * k / (seg // 2)) * r * 0.9) for k in range(seg // 2 + 1)]
        lathe(pc, prof, seg, mat, tr(c))
    cord = curve_pts([V(p) for p in ctrl], 60 if hi else 24)
    tube(pc, cord, 0.009, 5, "CORD")


def knotty_pole(pc, a, b, r0, r1, hi, mat, seed, knots=5, bow=0.0, side=None):
    """A worn wooden pole from a to b: slight bow, swelling knots, a rougher section where hands do not hold it."""
    n = 80 if hi else 22
    d = b - a
    up = side or (V((0, 0, 1)) if abs(d.normalized().z) < 0.9 else V((1, 0, 0)))
    perp = (up - d.normalized() * up.dot(d.normalized())).normalized()
    pts = [a + d * (k / (n - 1)) + perp * (bow * math.sin(math.pi * k / (n - 1))) for k in range(n)]
    ks = [((k + 0.5) / knots + 0.07 * math.sin(seed * 3.1 + k * 2.3)) for k in range(knots)]

    def rad(t):
        r = lerp(r0, r1, t)
        for kk in ks:
            r += 0.018 * G((t - kk) ** 2, 0.00025)
        if hi:
            r += 0.003 * math.sin(t * 90 + seed)
        return r
    return tube(pc, pts, rad, 14 if hi else 8, mat)


# ============================================================================================ heads
def squash(z):
    return -0.14 + (z + 0.14) * 0.79 if z < -0.14 else (0.22 + (z - 0.22) * 0.9 if z > 0.22 else z)


def unsquash(z):
    return -0.14 + (z + 0.14) / 0.79 if z < -0.14 else (0.22 + (z - 0.22) / 0.9 if z > 0.22 else z)


def face_disp(kind):
    """Forward offset of the face in design units (x, z). Monk: an older man at prayer, straight nose, quiet mouth.
    Porter: a broad, weathered face, flatter nose, full cheeks, the mouth a little open in rest."""
    monk = kind == "monk"

    def disp(x, z):
        ax = abs(x)
        d = (0.024 if monk else 0.03) * G((z - 0.075) ** 2, 0.022) * G(x * x, 0.11)          # brow ridge
        d -= 0.042 * G((ax - 0.088) ** 2, 0.042) * G((z - 0.012) ** 2, 0.032)                 # eye sockets
        if -0.16 < z < 0.075:
            t = smooth((0.06 - z) / 0.17)
            nw = 1.0 if monk else 1.35
            d += ((0.016 + 0.052 * t ** 1.3) if monk else (0.012 + 0.042 * t ** 1.3)) * G(x * x, (0.014 + 0.012 * t) * nw) \
                * smooth((z + 0.14) / 0.025)
        d += 0.014 * G(x * x, 0.02 if monk else 0.03) * G((z + 0.1) ** 2, 0.016)              # tip
        d += 0.022 * G(x * x, 0.075) * G((z + 0.2) ** 2, 0.06)                                 # muzzle over the teeth
        d += (0.034 if monk else 0.044) * G((ax - (0.034 if monk else 0.042)) ** 2, 0.014) * G((z + 0.118) ** 2, 0.016)
        d -= 0.012 * G(x * x, 0.03) * G((z + 0.142) ** 2, 0.008)
        d += (0.024 if monk else 0.03) * G((ax - 0.15) ** 2, 0.035) * G((z + 0.025) ** 2, 0.03)     # cheekbones
        d -= (0.022 if monk else 0.008) * G((ax - 0.14) ** 2, 0.035) * G((z + 0.175) ** 2, 0.045)  # cheeks
        d -= 0.012 * G((ax - (0.045 + 0.35 * max(0.0, -0.12 - z))) ** 2, 0.008) * G((z + 0.17) ** 2, 0.045)
        d -= 0.004 * G(x * x, 0.008) * G((z + 0.16) ** 2, 0.012)                               # philtrum
        d += 0.018 * G(x * x, 0.045) * G((z + 0.178) ** 2, 0.011)                              # upper lip
        mouth = 0.016 if monk else 0.022
        d -= mouth * G(x * x, 0.05) * G((z + 0.195 + 0.15 * x * x) ** 2, 0.0045 if monk else 0.006)
        d += 0.016 * G(x * x, 0.04) * G((z + 0.215) ** 2, 0.011)                               # lower lip
        d -= 0.010 * G(x * x, 0.05) * G((z + 0.245) ** 2, 0.012)
        d += (0.036 if monk else 0.044) * G(x * x, 0.06) * G((z + 0.33) ** 2, 0.03)          # chin
        d += 0.010 * G((ax - 0.15) ** 2, 0.012) * G((z + 0.33) ** 2, 0.02)                    # jaw corners
        d -= 0.010 * G((ax - 0.21) ** 2, 0.03) * G((z - 0.08) ** 2, 0.05)                     # temples
        d += 0.007 * G((ax - 0.09) ** 2, 0.03) * G((z + 0.03) ** 2, 0.01)                     # under the eyes
        for k in range(3):                                                                    # crow's feet, forehead lines
            d -= 0.003 * G((ax - 0.165) ** 2, 0.012) * G((z - (0.012 - 0.022 * k) - 0.25 * (ax - 0.165)) ** 2, 0.0035)
            d -= (0.0028 if monk else 0.002) * G(x * x, 0.09) * G((z - (0.15 + 0.035 * k)) ** 2, 0.0025)
        return d
    return disp


def head_weights(kind):
    monk = kind == "monk"

    def stubble(x, y, z):
        hairline = -0.2 + 0.39 * smooth((y + 0.1) / 0.32) - 0.03 * G((abs(x) - 0.2) ** 2, 0.03) * smooth(y / 0.15)
        scalp = smooth((z - hairline) / 0.025) * (0.5 if monk else 1.6)
        ax = abs(x)
        if monk:
            beard = 0.0
        else:
            # Porter fix pass (4 Dec): a few days' growth, kept low (the material reads weights under 0.5 as stubble,
            # not hair). It follows the jaw from the sideburns, fills the chin and the upper lip, spares the lips,
            # and fades over several centimetres at every edge: up the cheeks, down the neck and round the jaw.
            cheek = -0.205 + 0.3 * max(0.0, ax - 0.06) + 0.75 * max(0.0, ax - 0.19)   # mouth corner up to the sideburn
            jaw = smooth((cheek - z) / 0.1) * smooth((z + 0.5) / 0.1) * smooth((y + 0.06) / 0.14)
            lip_up = smooth((0.08 - ax) / 0.04) * G((z + 0.165) ** 2, 0.013)
            lips = G(x * x, 0.06) * G((z + 0.2) ** 2, 0.016)
            beard = 0.34 * max(jaw, 0.75 * lip_up) * (1 - 0.92 * lips)
        bz = 0.066 + 0.30 * (ax - 0.03) - 1.1 * (ax - 0.03) ** 2
        brow = (1.1 if monk else 1.6) * smooth((ax - 0.022) / 0.012) * smooth((0.19 - ax) / 0.03) \
            * G((z - bz) ** 2, 0.008 + 0.005 * smooth((0.1 - ax) / 0.07)) * smooth(y / 0.12)
        return max(scalp, beard, brow)

    def soot(x, y, z):
        mouth = 0.4 * G(x * x, 0.05) * G((z + 0.195) ** 2, 0.005) * smooth(y / 0.1)
        return min(1.0, 0.45 * G((abs(x) - 0.088) ** 2, 0.05) * G(z * z, 0.04) * smooth(y / 0.1) + mouth)
    return stubble, soot


PROFILE = {
    "monk": [
        (-0.42, 0.07, 0.06, 0.05, 0.19, 2.2), (-0.38, 0.12, 0.10, 0.12, 0.14, 2.3), (-0.31, 0.17, 0.16, 0.19, 0.08, 2.4),
        (-0.23, 0.198, 0.23, 0.23, 0.03, 2.4), (-0.14, 0.21, 0.255, 0.28, 0.0, 2.3), (-0.04, 0.23, 0.27, 0.315, 0.0, 2.2),
        (0.04, 0.24, 0.27, 0.335, 0.0, 2.1), (0.12, 0.245, 0.265, 0.345, 0.0, 2.05), (0.22, 0.245, 0.25, 0.34, -0.005, 2.0),
        (0.30, 0.225, 0.235, 0.30, -0.01, 2.0), (0.36, 0.182, 0.185, 0.235, -0.015, 2.0), (0.40, 0.113, 0.105, 0.14, -0.02, 2.0),
        (0.425, 0.03, 0.02, 0.035, -0.02, 2.0)],
    "porter": [
        (-0.42, 0.08, 0.06, 0.05, 0.19, 2.3), (-0.38, 0.14, 0.10, 0.12, 0.14, 2.5), (-0.31, 0.19, 0.16, 0.19, 0.08, 2.6),
        (-0.23, 0.215, 0.23, 0.23, 0.03, 2.6), (-0.14, 0.225, 0.255, 0.28, 0.0, 2.4), (-0.04, 0.24, 0.27, 0.315, 0.0, 2.2),
        (0.04, 0.248, 0.27, 0.335, 0.0, 2.1), (0.12, 0.25, 0.262, 0.345, 0.0, 2.05), (0.22, 0.248, 0.248, 0.34, -0.005, 2.0),
        (0.30, 0.228, 0.232, 0.30, -0.01, 2.0), (0.36, 0.185, 0.182, 0.235, -0.015, 2.0), (0.40, 0.115, 0.103, 0.14, -0.02, 2.0),
        (0.425, 0.03, 0.02, 0.035, -0.02, 2.0)],
}
NECK_BASE = V((0, -0.035, -0.50))   # head-local point that sits on the neck base


def head_piece(name, kind, hi, lid, extras=None):
    """A head in head-local space (Hc at the origin, facing +Y). Returns the Piece and skull(a, z, off)."""
    pc = Piece(name, "Head")
    prof = [(squash(z), *row) for z, *row in PROFILE[kind]]
    disp = face_disp(kind)
    stub, soot = head_weights(kind)
    heads.sculpt(pc, hi, V(), prof, lambda x, z: disp(x, unsquash(z)),
                 (lambda x, y, z: stub(x, y, unsquash(z))) if hi else None,
                 (lambda x, y, z: soot(x, y, unsquash(z))) if hi else None,
                 eye=(0.088, 0.012, 0.037), lid=lid, neck=(0.19, -0.58))

    def skull(a, z, off=0.0):
        rx, ryf, ryb, cy, p = heads.interp(prof, z)
        s, c = math.sin(a), math.cos(a)
        x = sgp(s, p) * (rx + off)
        y = cy + sgp(c, p) * ((ryf if c >= 0 else ryb) + off)
        if c > 0:
            y += disp(x, unsquash(z)) * smooth(c / 0.45)
        return V((x, y, z))
    if extras:
        extras(pc, hi, skull)
    return pc


def place_head(neck_world, pitch, roll, scale):
    """Matrix taking head-local space onto the figure: the neck base onto neck_world, bowed by pitch (+ = face down)."""
    return tr(neck_world) @ Matrix.Rotation(math.radians(roll), 4, "Y") @ Matrix.Rotation(math.radians(-pitch), 4, "X") \
        @ Matrix.Scale(scale, 4) @ tr(-NECK_BASE)


# ============================================================================================ the monk
MONK_ROWS = [  # z, cy, rx, ryf, ryb, p   (seiza: knees in front at +Y, heels under him at the back)
    (-0.30, -0.20, 0.88, 1.00, 1.00, 3.0), (0.00, -0.20, 0.88, 1.00, 1.00, 3.0), (0.10, -0.20, 0.84, 0.96, 0.96, 2.9),
    (0.30, -0.20, 0.79, 0.92, 0.92, 2.8), (0.52, -0.19, 0.77, 0.91, 0.89, 2.7), (0.66, -0.18, 0.75, 0.88, 0.86, 2.6),
    (0.74, -0.22, 0.72, 0.80, 0.80, 2.5), (0.80, -0.30, 0.69, 0.62, 0.72, 2.4), (0.88, -0.34, 0.65, 0.46, 0.62, 2.3),
    (0.98, -0.36, 0.61, 0.40, 0.52, 2.3), (1.10, -0.36, 0.60, 0.39, 0.44, 2.2), (1.40, -0.36, 0.62, 0.41, 0.42, 2.2),
    (1.75, -0.36, 0.69, 0.44, 0.42, 2.25), (2.05, -0.36, 0.73, 0.42, 0.42, 2.4), (2.22, -0.36, 0.74, 0.37, 0.39, 2.7),
    (2.34, -0.36, 0.64, 0.30, 0.33, 2.5), (2.43, -0.36, 0.42, 0.23, 0.26, 2.2), (2.49, -0.36, 0.22, 0.17, 0.19, 2.0),
    (2.51, -0.36, 0.10, 0.08, 0.09, 2.0)]
MONK_LEAN = math.tan(math.radians(12))


def monk_lean(z):
    # leaning forward from the hips, the upper back rounding over the joined hands
    return MONK_LEAN * max(0.0, z - 0.98) + 0.12 * smooth((z - 1.85) / 0.6)


def monk_robe_disp(hi):
    def d(a, z):
        ca = math.cos(a)
        k = smooth((0.72 - z) / 0.62) ** 1.3                             # cloth pooled on the ground, fading by the lap
        out = 0.0
        for ai, amp in ((0.35, 0.05), (0.95, 0.04), (1.7, 0.045), (2.35, 0.035), (2.95, 0.05), (-0.45, 0.045), (-1.1, 0.04),
                        (-1.85, 0.05), (-2.55, 0.04)):
            dd = math.atan2(math.sin(a - ai), math.cos(a - ai))
            out += k * amp * (G(dd * dd, 0.0035 + 0.01 * (0.72 - z)) - 0.3)     # ridges that widen towards the hem
        out += k * 0.012 * math.sin(4 * a + 2.0)
        out -= 0.055 * G(a * a, 0.05) * G((z - 0.7) ** 2, 0.02)         # the valley between the knees
        out += 0.03 * G((abs(a) - 0.55) ** 2, 0.04) * G((z - 0.62) ** 2, 0.02)   # knees under the cloth
        out += 0.04 * G((abs(a) - math.pi) ** 2, 0.3) * G((z - 0.45) ** 2, 0.04)  # heels under the seat
        out -= 0.02 * G((z - 1.07) ** 2, 0.002)                          # cinched under the sash
        t = smooth((z - 1.15) / 0.3) * smooth((2.3 - z) / 0.2)            # torso: soft vertical folds at the back
        out += t * 0.012 * math.sin(6 * a + 0.4) * smooth(-ca + 0.3)
        if hi:
            p = V((math.cos(a) * 3.0, math.sin(a) * 3.0, z * 4.0))
            out += 0.006 * fbm(p, 4, 1.0) + k * 0.009 * math.sin(23 * a + 9 * z) * (0.5 + 0.5 * fbm(p * 0.5, 2, 2.0))
            out += 0.004 * math.sin(41 * a + 3.1) * k
        return out
    return d


def kasaya_top(a):
    return 2.02 - 0.42 * math.sin(a)


def kasaya_fold(a, z, hi):
    f = 0.012 * math.sin(9 * (0.6 * a + 1.4 * (z - 2.0))) * smooth((z - 1.2) / 0.3)
    if hi:
        f += 0.004 * fbm(V((math.cos(a) * 4, math.sin(a) * 4, z * 5)), 3, 3.0)
    return f


def build_monk(hi, mats, coll):
    st = Stack(MONK_ROWS, monk_lean)
    tag = "Master" if hi else "Game"
    body = Piece(f"Monk_Body_{tag}", "Robe")
    d = monk_robe_disp(hi)
    st.build(body, st.zs(-0.30, 2.51, 0.012 if hi else 0.055), 192 if hi else 56, "ROBE", d)
    # hem roll where the robe meets the ground
    ring_tube(body, st, 0.035, 0.012, 0.035, 0.03, 160 if hi else 48, "ROBE", d)
    # kasaya: patched outer robe over the left shoulder, under the right arm, tucked under the sash
    na, nz = (160, 34) if hi else (48, 10)
    rows = []
    for i in range(nz + 1):
        v = i / nz
        row = []
        for k in range(na):
            a = TAU * k / na - math.pi
            z = lerp(1.03, kasaya_top(a), v)
            row.append(st.pt(a, z, 0.045 + d(a, z) + kasaya_fold(a, z, hi)))
        rows.append(row)
    body.grid(rows, "KASAYA", closed_u=True)
    edge = []
    for k in range(na):
        a = TAU * k / na - math.pi
        z = kasaya_top(a)
        edge.append(st.pt(a, z, 0.045 + d(a, z) + kasaya_fold(a, z, hi) + 0.004))
    tube(body, edge + edge[:2], (0.022, 0.016), 8 if hi else 5, "KASAYA_HEM", cap0=False, cap1=False)
    # the inner robe's crossed collar, seen above the kasaya at the right of the neck and the back
    for s in (1, -1):
        path = [(math.pi * s, 2.47), (2.4 * s, 2.46), (1.6 * s, 2.43), (1.0 * s, 2.37), (0.5 * s, 2.26), (0.15 * s, 2.08),
                (-0.15 * s, 1.85), (-0.45 * s, 1.5), (-0.6 * s, 1.12)]
        surface_band(body, st, path, 0.13, 0.022, 0.026 + (0.004 if s < 0 else 0.0), "COLLAR", 60 if hi else 18)
    # sash, knotted at his left front, one tail hanging over the lap
    ring_tube(body, st, 1.075, 0.04, 0.065, 0.03, 160 if hi else 48, "SASH")
    kc = st.pt(-0.55, 1.06, 0.1)
    lathe(body, [(0.0, -0.06), (0.06, -0.05), (0.075, 0.0), (0.06, 0.05), (0.0, 0.06)], 12 if hi else 7, "SASH",
          tr(kc) @ rot("X", 90) @ rot("Y", -30))
    tail = [kc + V((0.0, 0.03, -0.04)), st.pt(-0.5, 0.92, 0.07), st.pt(-0.45, 0.83, 0.18) + V((0, 0.05, 0)),
            st.pt(-0.42, 0.79, 0.12) + V((0, 0.12, -0.03))]
    P = []
    for w in (-0.045, 0.0, 0.045):
        P.append([p + V((w, 0, 0)) for p in curve_pts(tail, 14 if hi else 6)])
    slab(body, P, 0.018, "SASH")
    # sleeves: wide, hanging under forearms raised to the joined palms
    for s in (1, -1):
        S, E, W = V((0.62 * s, -0.02, 2.2)), V((0.69 * s, 0.12, 1.42)), V((0.08 * s, 0.55, 1.79))
        path = curve_pts([S, E + V((0.03 * s, 0, -0.04)), W], 40 if hi else 14)
        sleeve(body, path, lambda t: lerp(0.19, 0.215, t) + 0.02 * G((t - 0.45) ** 2, 0.02),
               lambda t: 0.15 * smooth((t - 0.45) / 0.55) ** 1.2, 40 if hi else 16, "ROBE", "ROBE_IN", depth=4 if hi else 3)
    ob_body = body.finish(coll, mats)

    skin = Piece(f"Monk_Skin_{tag}", "Head")
    for s in (1, -1):
        W = V((0.08 * s, 0.55, 1.79))
        fd = V((-0.02 * s, 0.32, 0.95)).normalized()
        tube(skin, [W - fd * 0.32 + V((0.02 * s, 0, 0)), W - fd * 0.12, W + fd * 0.02], lambda t: lerp(0.085, 0.07, t), 16 if hi else 8,
             "SKIN", cap0=True, cap1=False)
        hand(skin, V((0.05 * s, 0.56, 1.80)), fd, V((-s, 0, 0)), -s, hi, curl=0.0)
    bead_loop(skin, [(-0.09, 0.56, 1.86), (-0.15, 0.64, 1.70), (-0.11, 0.69, 1.52), (0.0, 0.71, 1.45), (0.11, 0.69, 1.52),
                     (0.15, 0.64, 1.70), (0.09, 0.56, 1.86), (0.0, 0.50, 1.93), (-0.09, 0.56, 1.86)], 0.078, 0.036, hi)
    ob_skin = skin.finish(coll, mats)

    hp = head_piece(f"Monk_Head_{tag}", "monk", hi, lid=(-4, -6))
    ob_head = hp.finish(coll, mats)
    ob_head.data.transform(place_head(V((0, 0.1, 2.34)), 38, 0, 0.95))

    gear = Piece(f"Monk_Gear_{tag}", "Gear")
    # ringed staff laid on the grass at his right, head end towards the graves
    a, b = V((1.45 + 0.27, -2.45, 0.075)), V((1.45 - 0.27, 2.45, 0.075))
    knotty_pole(gear, a, b, 0.07, 0.062, hi, "WOOD", 3.0, knots=6, bow=0.04, side=V((1, 0, 0)))
    grip = [a + (b - a) * t for t in (0.56, 0.6, 0.64, 0.68)]
    tube(gear, grip, 0.075, 12 if hi else 7, "CORD")
    top = b + (b - a).normalized() * 0.02
    ax = (b - a).normalized()
    sd = V((0, 0, 1)).cross(ax).normalized()
    loop = [top + ax * (0.02 + 0.42 * (1 - math.cos(t)) * 0.5) + sd * (0.2 * math.sin(t)) + V((0, 0, 0.004 * math.sin(2 * t)))
            for t in [TAU * k / 40 for k in range(41)]]
    tube(gear, loop, 0.025, 10 if hi else 6, "IRON", cap0=False, cap1=False)
    tube(gear, [top + ax * 0.42, top + ax * 0.52, top + ax * 0.58], lambda t: 0.04 * (1 - 0.6 * t), 10 if hi else 6, "IRON")
    for k, (u, w) in enumerate(((0.18, 0.19), (0.3, 0.2), (0.18, -0.19), (0.3, -0.2))):
        c = top + ax * u + sd * w * 1.12 + V((0, 0, -0.035))
        tor = [c + (ax * math.cos(t) + sd * math.sin(t) * 1.0) * 0.065 for t in [TAU * j / 18 for j in range(19)]]
        tube(gear, tor, 0.012, 6 if hi else 4, "IRON", cap0=False, cap1=False)
    tube(gear, [a - ax * 0.01, a + ax * 0.14], 0.074, 10 if hi else 6, "IRON")    # iron ferrule
    # black lacquer alms bowl at his left knee
    prof = [(0.0, 0.0), (0.18, 0.0), (0.29, 0.035), (0.37, 0.13), (0.40, 0.25), (0.395, 0.33), (0.405, 0.355),
            (0.385, 0.37), (0.36, 0.345), (0.345, 0.25), (0.27, 0.11), (0.0, 0.075)]
    lathe(gear, prof, 48 if hi else 24, "LACQUER_BOWL", tr((-1.25, 0.42, -0.01)))
    ob_gear = gear.finish(coll, mats)
    return {"Robe": [ob_body], "Head": [ob_head, ob_skin], "Gear": [ob_gear]}


# ============================================================================================ the porter
PORTER_ROWS = [
    (-0.30, -0.30, 0.60, 0.46, 0.50, 2.6), (0.00, -0.30, 0.62, 0.48, 0.52, 2.6), (0.22, -0.30, 0.62, 0.48, 0.52, 2.5),
    (0.45, -0.30, 0.60, 0.42, 0.47, 2.4), (0.65, -0.30, 0.58, 0.37, 0.41, 2.3), (0.90, -0.30, 0.56, 0.35, 0.37, 2.2),
    (1.15, -0.30, 0.59, 0.37, 0.36, 2.2), (1.42, -0.30, 0.65, 0.39, 0.36, 2.3), (1.62, -0.30, 0.70, 0.36, 0.35, 2.5),
    (1.75, -0.30, 0.70, 0.31, 0.33, 2.7), (1.85, -0.30, 0.58, 0.25, 0.28, 2.5), (1.93, -0.30, 0.36, 0.20, 0.22, 2.2),
    (1.98, -0.30, 0.18, 0.15, 0.16, 2.0), (2.00, -0.30, 0.08, 0.07, 0.07, 2.0)]
PORTER_LEAN = math.tan(math.radians(18))


def porter_lean(z):
    return -PORTER_LEAN * max(0.0, z - 0.3)


def porter_disp(hi):
    def d(a, z):
        out = -0.025 * G((z - 0.95) ** 2, 0.003)                                         # cinched by the obi
        out += smooth((z - 1.05) / 0.2) * smooth((1.8 - z) / 0.2) * 0.012 * math.sin(5 * a + 1.1)
        out += 0.02 * G((abs(a) - math.pi) ** 2, 0.3) * G((z - 0.15) ** 2, 0.03)      # seat
        if hi:
            p = V((math.cos(a) * 3, math.sin(a) * 3, z * 4))
            out += 0.006 * fbm(p, 4, 5.0) + 0.004 * math.sin(19 * a + 7 * z) * smooth((z - 1.0) / 0.3)
        return out
    return d


SOLE_TOP = 0.02      # foot-local y of the sandal's upper face (the plantar plane); the sole grows towards +y from it
SOLE_THICK = 0.058   # about 1.7 cm at the cast's scale (a 0.8-stud foot is about 24 cm)


def foot(pc, ankle, legdir, hi, side):
    """An upright bare foot on its heel in a straw waraji; the sole faces +Y (his front). Foot-local frame: x across
    (+x = world +X, so the big toe is on -side*x), y out of the sole, z heel to toe. Porter fix pass (4 Dec): the
    plantar side is flattened onto the sole so the toes and ball rest on the straw, the sole is a thin rounded woven
    mat (not a board), and the cords run through side and heel loops, cross the instep and wrap the ankle."""
    fa = V((0.16 * side, 0.36, 0.92)).normalized()
    ex, ey, ez = frame_basis(fa, V((0, 1, 0)))
    # the foot to the ball; the toes are separate below, so they read as toes lying on the straw, not one lump
    rows = [(0.0, -0.10, 0.06, 0.02, 0.05, 2.2), (0.05, -0.10, 0.105, 0.07, 0.09, 2.2), (0.15, -0.09, 0.125, 0.09, 0.15, 2.3),
            (0.30, -0.06, 0.135, 0.08, 0.13, 2.4), (0.50, -0.03, 0.15, 0.07, 0.09, 2.6), (0.62, -0.02, 0.148, 0.062, 0.07, 2.8),
            (0.68, -0.02, 0.13, 0.05, 0.05, 2.6), (0.71, -0.02, 0.07, 0.03, 0.03, 2.2)]
    st = Stack(rows)
    O = ankle - (ey * -0.12 + ez * 0.2)
    M = Matrix((ex, ey, ez)).transposed()

    def W(p):
        return O + M @ p
    med = -side   # sign of x on the big-toe side

    def foot_pt(a, z):
        p = st.pt(a, z)
        c = math.cos(a)
        if c > 0:     # the plantar side pressed flat onto the straw (just into it, so no light shows between)
            cy, rx, ryf, ryb, pp = st.at(z)
            p.y += (SOLE_TOP - (cy + ryf)) * smooth(c / 0.55)
            p.y = min(p.y, SOLE_TOP + 0.004)
        if hi and z > 0.5 and c < 0:   # the long tendons running to the toes
            ph = (med * p.x / 0.135 + 1) / 2 * 4.2
            p.y -= 0.004 * (0.5 + 0.5 * math.cos(TAU * ph)) * smooth((z - 0.5) / 0.1) * -c
        return p
    na = 32 if hi else 18
    zs = st.zs(0.0, 0.71, 0.02 if hi else 0.07)
    grid = [[W(foot_pt(TAU * k / na, z)) for k in range(na)] for z in zs]
    pc.grid(grid, "SKIN", closed_u=True, cap0=True, cap1=True)
    # toes: big toe on the medial side, each resting on the sole and rounding off at the tip
    for xo, r0, L in ((0.083, 0.041, 0.80), (0.026, 0.03, 0.787), (-0.026, 0.028, 0.762), (-0.071, 0.026, 0.736), (-0.108, 0.023, 0.706)):
        x = med * xo
        yc = SOLE_TOP + 0.004 - r0
        n = 10 if hi else 6
        pts = [V((x * (1 + 0.04 * k / (n - 1)), yc - 0.014 * (1 - k / (n - 1)) ** 2, lerp(0.6, L - r0 * 0.25, k / (n - 1)))) for k in range(n)]

        def tr_(t, r0=r0):
            r = r0 * (1.0 - 0.12 * t)
            if t > 0.7:
                r *= math.sqrt(max(0.06, 1 - ((t - 0.7) / 0.3) ** 2))
            if hi:
                r += 0.003 * G((t - 0.45) ** 2, 0.01)
            return r
        tube(pc, [W(q) for q in pts], tr_, 10 if hi else 6, "SKIN")

    # sole: a rounded-rectangle woven mat, rounded edges, slightly shorter at the heel than the foot
    v0, v1 = -0.012, 0.795
    vc, hl = (v0 + v1) / 2, (v1 - v0) / 2

    def half_w(v):
        prof = cr(((0.0, 0.10), (0.12, 0.128), (0.3, 0.148), (0.5, 0.162), (0.64, 0.162), (0.74, 0.15), (0.8, 0.135)), v, 1)
        e = min(1.0, abs(v - vc) / hl)
        return prof * (1 - e ** 3.2) ** (1 / 3.2)
    nv, nu = (42, 23) if hi else (13, 9)
    vs = [vc - hl * math.cos(math.pi * (0.012 + 0.976 * i / (nv - 1))) for i in range(nv)]
    P, TH = [], []
    for v in vs:
        w = half_w(v)
        row, th = [], []
        for j in range(nu):
            u = -1 + 2 * j / (nu - 1)
            x = w * u
            edge = min(w - abs(x), hl - abs(v - vc))
            e = min(1.0, max(0.0, edge / 0.022))
            sag = 0.003 * (1 - u * u) * (1 - ((v - vc) / hl) ** 2)          # worn hollow where the foot presses
            row.append(W(V((x, SOLE_TOP + SOLE_THICK / 2 + sag * 0.5, v))))
            th.append(SOLE_THICK * (0.3 + 0.7 * math.sqrt(max(0.0, 1 - (1 - e) ** 2))) - sag)
        P.append(row)
        TH.append(th)
    slab(pc, P, lambda i, j: TH[i][j], "WARAJI")

    def edge_pt(v, sgn, out=0.004):
        return V((sgn * (half_w(v) + out), SOLE_TOP + SOLE_THICK * 0.5, v))
    r_cd = 0.013
    seg = 7 if hi else 5
    # loops (chichi) at the sole edge: two each side and one each side at the heel
    for sgn in (1, -1):
        for v in (0.40, 0.11):
            c = edge_pt(v, sgn, 0.012)
            ring = [c + V((sgn * 0.012 * math.cos(t), 0.024 * math.sin(t), 0.0)) for t in [TAU * k / 10 for k in range(11)]]
            tube(pc, [W(p) for p in ring], 0.007, 5 if hi else 4, "ROPE", cap0=False, cap1=False)

    def surf(a, z, off=r_cd * 0.75):
        p = foot_pt(a, z)
        n = (foot_pt(a + 0.01, z) - foot_pt(a - 0.01, z)).cross(foot_pt(a, z + 0.01) - foot_pt(a, z - 0.01))
        if n.length < 1e-9:
            return p
        n.normalize()
        if n.dot(p - V((0, st.at(z)[0], z))) < 0:
            n = -n
        return p + n * off

    def path_on(ctrl, n):
        return [surf(q.x, q.y) for q in curve_pts([V((a, z, 0)) for a, z in ctrl], n)]
    ns = 3 if hi else 1   # sample density factor
    # the leg just above the ankle, in foot space: the cords end in a turn and a half round it
    ld = (M.transposed() @ legdir).normalized()
    ac = V((0.0, -0.12, 0.2)) + ld * 0.085
    u1 = ld.cross(V((1, 0, 0))).normalized()
    u2 = ld.cross(u1).normalized()

    def ankle_pt(t, turn=0.0, R=0.158):
        return ac + ld * (0.03 * turn) + (u1 * math.cos(t) + u2 * math.sin(t)) * R
    helix = [ankle_pt(TAU * 1.5 * k / 48 + 0.3, 1.5 * k / 48) for k in range(49)]
    tube(pc, [W(p) for p in helix[::1 if hi else 2]], r_cd, seg, "ROPE")

    def helix_near(target):
        return min(helix, key=lambda q: (q - target).length)
    # front thong: up between the big and second toe, over the toe roots to the instep
    top = surf(math.pi - med * 0.1, 0.5)
    thong = [V((med * 0.054, SOLE_TOP - 0.004, 0.672)), V((med * 0.054, SOLE_TOP - 0.05, 0.655))] + \
        path_on([(math.pi - med * 0.3, 0.6), (math.pi - med * 0.1, 0.5)], 4 * ns)
    tube(pc, [W(p) for p in curve_pts(thong, 8 * ns)], r_cd, seg, "ROPE")
    for sgn in (1, -1):
        out = math.pi - sgn * (math.pi / 2 + 0.25)     # just past the widest point of the foot, on the sole side
        # instep V from the thong head out to the front loops
        tube(pc, [W(p) for p in path_on([(math.pi - med * 0.1, 0.5), (math.pi - sgn * 0.8, 0.465), (out, 0.42)], 6 * ns)]
             + [W(edge_pt(0.40, sgn, 0.012))], r_cd, seg, "ROPE")
        # from the front loop back across the instep (the two cross) and on round the ankle turns
        path = [edge_pt(0.40, sgn, 0.012)] + path_on([(out, 0.37), (math.pi - sgn * 0.9, 0.33), (math.pi, 0.295),
                                                    (math.pi + sgn * 0.9, 0.265), (math.pi + sgn * (math.pi / 2 - 0.1), 0.24)], 8 * ns)
        path.append(helix_near(path[-1]))
        tube(pc, [W(p) for p in path], r_cd, seg, "ROPE")
        # heel loop up the side of the heel to the ankle turns
        path = [edge_pt(0.11, sgn, 0.012)] + path_on([(math.pi - sgn * (math.pi / 2 + 0.2), 0.12), (math.pi - sgn * (math.pi / 2 - 0.25), 0.17)],
                                                    4 * ns)
        path.append(helix_near(path[-1]))
        tube(pc, [W(p) for p in path], r_cd, seg, "ROPE")
    # the knot on the outer ankle and its two short ends
    kp = helix_near(V((-med * 0.2, -0.2, 0.34)))
    kn = kp + (kp - ac).normalized() * 0.012
    lathe(pc, [(0.0, -0.028), (0.022, -0.018), (0.028, 0.0), (0.022, 0.018), (0.0, 0.028)], 8 if hi else 6, "ROPE", tr(W(kn)))
    for k, dz in enumerate((-0.07, -0.1)):
        tail = [kn, kn + V((-med * 0.025, 0.02 + 0.01 * k, dz * 0.5)), kn + V((-med * 0.03, 0.035, dz))]
        tube(pc, [W(p) for p in curve_pts(tail, 6 if hi else 4)], lambda t: r_cd * (1 - 0.3 * t), seg, "ROPE")
    return O


def arm_hand(body, skin, s, S, E, Wr, fd, pnorm, hi, curl=0.55):
    """Porter fix pass (4 Dec). One continuous skin surface from inside the sleeve down the forearm, through a tapered
    wrist that bends into the back of the hand, with real fingers on both master and game; and a sleeve whose end is
    rolled into a soft cuff that turns in and hugs the forearm, so no gap or step shows at the cuff or the wrist."""
    ax = (Wr - E).normalized()
    ex_h, ey_h, ez_h = frame_basis(fd, pnorm)                       # the hand: across, out of the palm, to the fingers
    ezf = ax
    eyf = (pnorm - ezf * pnorm.dot(ezf)).normalized()
    exf = eyf.cross(ezf)
    qf = Matrix((exf, eyf, ezf)).transposed().to_quaternion()
    qh = Matrix((ex_h, ey_h, ez_h)).transposed().to_quaternion()
    if qf.dot(qh) < 0:
        qh.negate()
    na = 24 if hi else 14
    Lf = (Wr - E).length
    # forearm section (axial x from the elbow: half-width across, half-depth): full under the cuff, the muscle belly
    # in the upper third, then a long taper to a flat wrist
    FORE = [(0.0, 0.128, 0.122, 2.0), (0.22, 0.130, 0.117, 2.0), (0.36, 0.122, 0.104, 2.1), (0.55, 0.104, 0.084, 2.2),
            (0.74, 0.090, 0.066, 2.3), (Lf - 0.035, 0.083, 0.057, 2.4)]

    def fsec(x):
        return cr(FORE, x, 1), cr(FORE, x, 2), cr(FORE, x, 3)

    def ring(c, q, w, h, p, shift=0.0, disp=None):
        Mq = q.to_matrix()
        X, Y = Mq.col[0], Mq.col[1]
        out = []
        for k in range(na):
            t = TAU * k / na
            r = 1.0 + (disp(t) if disp else 0.0)
            out.append(c + X * (shift + sgp(math.cos(t), p) * w * r) + Y * (sgp(math.sin(t), p) * h * r))
        return out
    rows = []
    x0 = 0.06
    for i in range(10 if hi else 5):                               # forearm, straight along ax
        x = lerp(x0, Lf - 0.07, i / ((10 if hi else 5) - 1))
        w, h, p = fsec(x)
        disp = None
        if hi:   # the long muscles of the forearm and a hint of the radius near the wrist
            disp = (lambda t, x=x: 0.035 * math.cos(2 * t - 0.6 * s) * smooth((0.5 - x) / 0.3)
                    + 0.02 * G((math.cos(t) - 0.95 * s) ** 2, 0.08) * smooth((x - 0.55) / 0.2))
        rows.append(ring(E + ax * x, qf, w, h, p, disp=disp))
    # wrist bend: quadratic Bezier from the forearm line into the hand axis, frames slerped
    B0, B1, B2 = Wr - ax * 0.07, Wr, Wr + fd * 0.07
    nb = 6 if hi else 3
    for i in range(1, nb + 1):
        t = i / (nb + 1)
        c = B0 * (1 - t) ** 2 + B1 * 2 * t * (1 - t) + B2 * t * t
        w = lerp(0.083, 0.093, smooth(t))
        h = lerp(0.057, 0.058, t) - 0.004 * math.sin(math.pi * t)  # the wrist crease thins it a touch
        rows.append(ring(c, qf.slerp(qh, smooth(t)), w, h, lerp(2.4, 2.8, t)))

    def axis(sv):   # hand centre line from Wr, curling towards the palm past the knuckles
        if curl < 1e-3 or sv <= 0.3:
            return Wr + ez_h * sv, ez_h, ey_h
        R = 0.25 / curl
        th = (sv - 0.3) / R
        p = Wr + ez_h * 0.3 + ez_h * (R * math.sin(th)) + ey_h * (R * (1 - math.cos(th)))
        return p, ez_h * math.cos(th) + ey_h * math.sin(th), ey_h * math.cos(th) - ez_h * math.sin(th)
    thumb = ex_h * -s
    # palm (sv, half-width, half-depth, shift towards the thumb for the thenar pad)
    PALM = [(0.07, 0.096, 0.058, 0.006), (0.12, 0.104, 0.057, 0.01), (0.19, 0.111, 0.054, 0.006), (0.26, 0.114, 0.05, 0.0),
            (0.30, 0.112, 0.046, 0.0), (0.318, 0.096, 0.036, 0.0), (0.328, 0.06, 0.02, 0.0)]
    for sv, w, h, sh in (PALM if hi else PALM[0:1] + PALM[2:]):
        c = axis(sv)[0]
        rows.append(ring(c, qh, w, h, 3.0, shift=sh * -s))   # +shift moves towards the thumb (thumb = ex_h * -s)
    skin.grid(rows, "SKIN", closed_u=True, cap0=True, cap1=True)
    # fingers: four on master and game (the game keeps them, so the hand never reads as a mitten). Each is three
    # phalanges bent a little more at every joint, as a resting hand lies; side by side, tapering, round-tipped.
    def digit(base, d0, bendax, segs, bends, r0, nseg):
        pts, d, q = [base - d0 * 0.03, base], d0, base
        for ln, bend in zip(segs, bends):
            d = (Matrix.Rotation(bend, 3, bendax) @ d).normalized()
            q = q + d * ln
            pts.append(q)
        path = curve_pts(pts, nseg)

        def rad(t):
            r = r0 * (1.0 - 0.22 * t)
            if t > 0.8:
                r *= math.sqrt(max(0.08, 1 - ((t - 0.8) / 0.2) ** 2))
            if hi:   # the joints a touch fuller
                r += 0.0035 * G((t - 0.38) ** 2, 0.006) + 0.0025 * G((t - 0.68) ** 2, 0.005)
            return r
        tube(skin, path, rad, 10 if hi else 7, "SKIN")
    bend_ax = ex_h * s   # rotating about this turns a finger towards the palm (ey_h)
    if (Matrix.Rotation(0.3, 3, bend_ax) @ ez_h).dot(ey_h) < 0:
        bend_ax = -bend_ax
    for i, (xo, L, r0, extra) in enumerate(((0.081, 0.215, 0.0275, 0.0), (0.027, 0.235, 0.0285, 0.03), (-0.027, 0.222, 0.0275, 0.06),
                                            (-0.079, 0.178, 0.0245, 0.12))):
        x = xo * -s                                    # index on the thumb side (thumb = ex_h * -s)
        base = axis(0.29)[0] + ex_h * x + ey_h * 0.012 - ez_h * (0.012 * i)
        d0 = (ez_h + ex_h * (x * 0.25)).normalized()   # a slight fan from the knuckles
        segs = (L * 0.46, L * 0.3, L * 0.24)
        bends = (0.22 + extra, 0.38 + extra, 0.26)
        digit(base, d0, bend_ax, segs, bends, r0, 14 if hi else 7)
    tb = Wr + ez_h * 0.05 + thumb * 0.05 + ey_h * 0.014
    td = (ez_h * 0.85 + thumb * 0.36 + ey_h * 0.3).normalized()   # lying along the index finger
    tax = td.cross(ey_h).normalized()
    if (Matrix.Rotation(0.3, 3, tax) @ td).dot(ez_h - thumb * 0.6) < td.dot(ez_h - thumb * 0.6):
        tax = -tax
    digit(tb, td, tax, (0.11, 0.08, 0.062), (0.12, 0.22, 0.18), 0.042, 12 if hi else 7)

    # sleeve: shoulder to the cuff, a rounded elbow, then the rolled cuff that turns in onto the forearm
    dSE = (S - E).normalized()
    path = curve_pts([S, (S + E) / 2 + V((0.05 * s, 0, 0)), E + dSE * 0.11, E + ax * 0.05, E + ax * 0.13], 34 if hi else 12)
    T, N, Bn = frames(path)
    nas = 28 if hi else 14
    srows = []
    elbow_t = 0.68
    for i, c in enumerate(path):
        t = i / (len(path) - 1)
        R = lerp(0.212, 0.182, t)
        row = []
        for k in range(nas):
            th = TAU * k / nas
            d = N[i] * math.cos(th) + Bn[i] * math.sin(th)
            rr = R
            if hi:   # bunched folds in the crook of the elbow, a soft drape below
                inner = max(0.0, d.dot((ax + dSE).normalized()))
                rr += 0.014 * inner * math.sin(t * 70) * G((t - elbow_t) ** 2, 0.006) + 0.005 * math.sin(t * 40 + th * 2)
            row.append(c + d * rr)
        srows.append(row)
    Ne, Be = N[-1], Bn[-1]
    Ce = path[-1]

    def r_fore(d, x):
        w, h, _ = fsec(x)
        dx, dy = d.dot(exf), d.dot(eyf)
        return 1.0 / math.sqrt((dx / w) ** 2 + (dy / h) ** 2)
    # cuff profile: (axial distance past the sleeve's end, offset outside the forearm)
    prof = [(0.005, 0.052), (0.03, 0.058), (0.065, 0.06), (0.095, 0.055), (0.112, 0.043), (0.121, 0.026), (0.122, 0.013),
            (0.114, 0.005), (0.085, 0.002), (0.02, -0.004)]
    if hi:
        prof = [tuple(p) for p in curve_pts([V((a, b, 0)) for a, b in prof], 30)]
        prof = [(p[0], p[1]) for p in prof]
    xe = (Ce - E).dot(ax)
    for j, (dax, off) in enumerate(prof):
        row = []
        for k in range(nas):
            th = TAU * k / nas
            d = Ne * math.cos(th) + Be * math.sin(th)
            o = off
            if hi and j < len(prof) * 0.6:   # the rolled turns show as two soft ridges
                o += 0.006 * math.cos((dax / 0.11) * TAU * 1.5) + 0.003 * math.sin(th * 3 + dax * 40)
            row.append(Ce + ax * dax + d * (r_fore(d, xe + dax) + o))
        srows.append(row)
    body.grid(srows, "HEMP", closed_u=True, cap0=True, cap1=True)


def build_porter(hi, mats, coll):
    st = Stack(PORTER_ROWS, porter_lean)
    tag = "Master" if hi else "Game"
    body = Piece(f"Porter_Body_{tag}", "Body")
    d = porter_disp(hi)
    st.build(body, st.zs(-0.30, 2.00, 0.012 if hi else 0.06), 176 if hi else 52, "HEMP", d,
             matfn=lambda z: "TROUSER" if z < 0.5 else "HEMP")
    # jacket skirt flaring over the hips, with a rolled hem
    na = 160 if hi else 48
    rows = []
    for z in [lerp(0.80, 0.36, k / (16 if hi else 5)) for k in range((16 if hi else 5) + 1)]:
        flare = lerp(0.02, 0.07, smooth((0.8 - z) / 0.44))
        rows.append([st.pt(TAU * k / na, z, flare + d(TAU * k / na, z) + 0.01 * math.sin(6 * TAU * k / na) * (0.8 - z)) for k in range(na)])
    body.grid(rows, "HEMP", closed_u=True)
    hem = [rows[-1][k] + V((0, 0, 0.0)) for k in range(na)]
    tube(body, hem + hem[:2], (0.03, 0.026), 8 if hi else 5, "HEMP", cap0=False, cap1=False)
    for s in (1, -1):   # crossed collar trim, left panel over right: the under (right) panel's edge ends where it tucks
        path = [(math.pi * s, 1.96), (2.4 * s, 1.95), (1.6 * s, 1.92), (1.0 * s, 1.86), (0.5 * s, 1.74), (0.15 * s, 1.5)]
        path += [(-0.15 * s, 1.25), (-0.35 * s, 1.02)] if s < 0 else [(-0.03, 1.37)]
        surface_band(body, st, path, 0.12, 0.024, 0.026 + (0.005 if s < 0 else 0.0), "TRIM", 60 if hi else 16)
    # obi: a flat cloth sash (soft square section, not a round tube) tied at his right front, two ends hanging
    nob = 160 if hi else 48
    path = [st.pt(TAU * k / nob, 0.95, 0.034 + d(TAU * k / nob, 0.95)) for k in range(nob)]
    tube(body, path + path[:2], (0.088, 0.024), 12 if hi else 8, "OBI", cap0=False, cap1=False, p=3.4)
    kc = st.pt(0.22, 0.955, 0.075)
    kn = (st.pt(0.22, 0.955, 1.0) - st.pt(0.22, 0.955, 0.0)).normalized()
    km = tr(kc) @ Matrix((kn.cross(V((0, 0, 1))).normalized(), V((0, 0, 1)), kn)).transposed().to_4x4()
    lathe(body, [(0.0, -0.035), (0.05, -0.03), (0.068, -0.005), (0.06, 0.025), (0.035, 0.042), (0.0, 0.046)], 16 if hi else 8,
          "OBI", km, sx=1.15, sy=0.85)
    for a0, z1, w in ((0.16, 0.63, 0.075), (0.3, 0.68, 0.065)):   # the two ends, over the jacket's skirt
        surface_band(body, st, [(0.22, 0.92), (lerp(0.22, a0, 0.5), 0.8), (a0, z1)], w, 0.016, 0.072, "OBI", 14 if hi else 5)
    # legs: indigo trousers to mid-shin, linen wraps to the ankle
    feet = []
    for s, K, A in ((-1, V((-0.40, 0.80, 0.48)), V((-0.50, 1.98, 0.26))), (1, V((0.44, 0.78, 0.53)), V((0.58, 1.93, 0.26)))):
        H = V((0.33 * s, -0.15, 0.30))
        leg = curve_pts([H, K, A], 60 if hi else 18)
        cut = int(len(leg) * 0.72)

        def rad(t, s=s):
            return lerp(0.29, 0.2, smooth(t / 0.9)) + 0.02 * G((t - 0.45) ** 2, 0.01)
        n = len(leg)
        if hi:
            def rad_hi(t, rad=rad, s=s):
                return rad(t * cut / n) + 0.006 * math.sin(t * 60 + s)
            tube(body, leg[:cut], rad_hi, 28, "TROUSER")
        else:
            tube(body, leg[:cut], lambda t: rad(t * cut / n), 16, "TROUSER")
        wrap = leg[cut - 4:]
        tube(body, wrap, lambda t: lerp(0.19, 0.145, t) + (0.006 * (0.5 + 0.5 * math.sin(t * 70)) if hi else 0.0), 24 if hi else 14, "LINEN")
        feet.append((A, s, (K - A).normalized()))
    skin = Piece(f"Porter_Skin_{tag}", "Head")
    for A, s, ld in feet:
        foot(skin, A, ld, hi, s)
    # arms: hemp sleeves to past the elbow, rolled into a cuff that hugs the bare forearm; hands resting on the thighs
    for s in (1, -1):
        S, E, Wr = V((0.60 * s, -0.74, 1.70)), V((0.82 * s, -0.42, 0.80)), V((0.55 * s, 0.42, 0.80))
        fd = V((-0.12 * s, 0.62, 0.02)).normalized()     # the hand lies along the top of the thigh, palm down and in
        arm_hand(body, skin, s, S, E, Wr, fd, V((-0.2 * s, -0.1, -1)), hi, curl=0.18)
    ob_body = body.finish(coll, mats)
    ob_skin = skin.finish(coll, mats)

    def extras(pc, hi_, skull):
        nb = 96 if hi_ else 32
        band = [[skull(TAU * k / nb, z, 0.016) for k in range(nb)] + [skull(0, z, 0.016)] for z in (0.135, 0.175, 0.215)]
        slab(pc, band, 0.026, "TRIM")
        kb = skull(math.pi, 0.17, 0.05)
        for dx in (-0.045, 0.045):
            lathe(pc, [(0.0, -0.035), (0.035, -0.025), (0.042, 0.0), (0.035, 0.025), (0.0, 0.035)], 10 if hi_ else 6, "TRIM",
                  tr(kb + V((dx, 0, 0))) @ rot("Y", 90))
        for dx, dz in ((-0.03, -0.25), (0.035, -0.2)):
            tl = [kb + V((dx * 0.5, -0.01, -0.02)), kb + V((dx, -0.06, dz * 0.5)), kb + V((dx * 1.4, -0.05, dz))]
            P = [[p + V((w, 0, 0)) for p in curve_pts(tl, 8 if hi_ else 4)] for w in (-0.025, 0.0, 0.025)]
            slab(pc, P, 0.012, "TRIM")
        bun = V((0, -0.13, 0.385))
        lathe(pc, [(0.0, -0.02), (0.06, 0.0), (0.075, 0.05), (0.06, 0.1), (0.0, 0.12)], 16 if hi_ else 8, "HAIR",
              tr(bun) @ rot("X", -35))
        lathe(pc, [(0.05, 0.0), (0.056, 0.012), (0.05, 0.024)], 16 if hi_ else 8, "TRIM", tr(bun) @ rot("X", -35) @ tr((0, 0, -0.004)))
    hp = head_piece(f"Porter_Head_{tag}", "porter", hi, lid=(0, -13), extras=extras)
    ob_head = hp.finish(coll, mats)
    ob_head.data.transform(place_head(V((0, -0.79, 1.84)), -8, 6, 0.96))

    gear = Piece(f"Porter_Gear_{tag}", "Gear")
    bundle = Stack([(-0.30, -1.55, 1.12, 0.68, 0.70, 3.0), (0.00, -1.55, 1.18, 0.72, 0.74, 3.0), (0.80, -1.55, 1.22, 0.75, 0.76, 3.2),
                    (1.40, -1.55, 1.16, 0.71, 0.73, 3.0), (1.60, -1.55, 1.04, 0.62, 0.64, 2.8), (1.72, -1.55, 0.82, 0.47, 0.5, 2.6),
                    (1.78, -1.55, 0.45, 0.25, 0.27, 2.4), (1.80, -1.55, 0.05, 0.03, 0.03, 2.0)])

    def bd(a, z):
        out = -0.045 * (G((z - 0.30) ** 2, 0.002) + G((z - 1.25) ** 2, 0.002))
        out += 0.035 * math.sin(5 * a + 0.7) * smooth((z - 1.3) / 0.35) + 0.02 * math.sin(3 * a + z * 4)
        out += 0.025 * math.sin(7 * a + 1.3 + 2 * z) * smooth((0.4 - abs(z - 0.75)) / 0.3)
        if hi:
            out += 0.008 * fbm(V((math.cos(a) * 2.5, math.sin(a) * 2.5, z * 3)), 4, 8.0)
        return out
    bundle.build(gear, bundle.zs(-0.30, 1.80, 0.015 if hi else 0.08), 160 if hi else 48, "BUNDLE", bd)
    for zr in (0.30, 1.25):
        ring_tube(gear, bundle, zr, 0.02, 0.042, 0.042, 140 if hi else 44, "ROPE", bd)
    vert = [bundle.pt(0.0, z, 0.03) for z in [lerp(-0.3, 1.74, k / 14) for k in range(15)]] + \
           [bundle.pt(math.pi, z, 0.03) for z in [lerp(1.74, -0.3, k / 14) for k in range(15)]]
    tube(gear, curve_pts(vert, 80 if hi else 30), 0.04, 8 if hi else 5, "ROPE")
    for dx in (-0.16, 0.16):
        lathe(gear, [(0.0, -0.1), (0.1, -0.06), (0.13, 0.04), (0.08, 0.14), (0.0, 0.17)], 16 if hi else 8, "BUNDLE",
              tr((dx, -1.42, 1.74)) @ rot("Y", dx * 120) @ rot("X", 20))
    # carrying frame behind the bundle, leaning back 10 degrees; walking stick against its right rail
    def rail(z):
        return -2.12 - (z + 0.35) * math.tan(math.radians(10))
    for s in (1, -1):
        knotty_pole(gear, V((1.0 * s, rail(-0.35), -0.35)), V((1.0 * s, rail(3.42), 3.42)), 0.105, 0.085, hi, "WOOD", 5 + s,
                    knots=4, bow=0.03, side=V((s, 0, 0)))
    for zc in (0.55, 1.75, 2.95):
        knotty_pole(gear, V((-1.08, rail(zc), zc)), V((1.08, rail(zc), zc)), 0.075, 0.07, hi, "WOOD", zc * 7, knots=2, bow=0.0)
        for s in (1, -1):
            c = V((1.0 * s, rail(zc), zc))
            ring = [c + V((0.0, math.cos(t), math.sin(t))) * 0.11 + V((0.03 * math.sin(3 * t) * s, 0, 0))
                    for t in [TAU * k / 16 for k in range(17)]]
            tube(gear, ring, 0.022, 6 if hi else 4, "CORD", cap0=False, cap1=False)
    for s in (1, -1):   # shoulder straps of plaited straw on the far side
        top, low = V((0.55 * s, rail(2.95) - 0.08, 2.95)), V((0.62 * s, rail(0.55) - 0.08, 0.55))
        strap = curve_pts([top, V((0.6 * s, rail(2.2) - 0.42, 2.2)), V((0.64 * s, rail(1.3) - 0.38, 1.3)), low], 40 if hi else 14)
        tube(gear, strap, (0.07, 0.035), 10 if hi else 6, "ROPE")
    knotty_pole(gear, V((1.98, -2.35, -0.25)), V((0.96, -2.66, 4.02)), 0.06, 0.05, hi, "WOOD", 11.0, knots=4, bow=0.05,
                side=V((0, 1, 0)))
    gp = [V((1.98, -2.35, -0.25)) + (V((0.96, -2.66, 4.02)) - V((1.98, -2.35, -0.25))) * t for t in (0.78, 0.81, 0.84, 0.87)]
    tube(gear, gp, 0.068, 10 if hi else 6, "LINEN")
    # the straw hat, off and lying crown up on the grass at his right
    hm = tr((1.7, 0.6, 0.02)) @ rot("Y", 6) @ rot("X", -4)
    na = 64 if hi else 28
    top = [(0.0, 0.47), (0.12, 0.43), (0.3, 0.33), (0.5, 0.22), (0.7, 0.12), (0.86, 0.05), (0.95, 0.015)]
    lathe(gear, top, na, "DOULI", hm)
    under = [(0.94, -0.005), (0.85, 0.03), (0.68, 0.10), (0.48, 0.2), (0.28, 0.3), (0.1, 0.38), (0.0, 0.41)]
    lathe(gear, under, na, "DOULI_IN", hm)
    rim = [hm @ V((math.cos(t) * 0.95, math.sin(t) * 0.95, 0.005)) for t in [TAU * k / na for k in range(na + 1)]]
    tube(gear, rim + rim[1:2], 0.022, 6 if hi else 4, "DOULI", cap0=False, cap1=False)
    cord = [hm @ V(p) for p in ((-0.2, 0.0, 0.25), (-0.45, -0.3, 0.02), (-0.2, -0.75, 0.01), (0.25, -0.82, 0.01), (0.45, -0.35, 0.02),
                                (0.2, 0.0, 0.25))]
    tube(gear, curve_pts(cord, 40 if hi else 14), 0.014, 5 if hi else 4, "CORD")
    ob_gear = gear.finish(coll, mats)
    return {"Body": [ob_body], "Head": [ob_head, ob_skin], "Gear": [ob_gear]}


# ============================================================================================ the censer
def build_censer(hi, mats, coll):
    tag = "Master" if hi else "Game"
    stone = Piece(f"Censer_Stone_{tag}", "Stone")
    na = 176 if hi else 64
    rows = []
    side = [lerp(-0.30, 0.98, k / (64 if hi else 12)) for k in range((64 if hi else 12) + 1)]
    spec = [(z, 1.0) for z in side] + [(1.04, 0.985), (1.085, 0.955), (1.10, 0.9)] + \
        [(1.10 + 0.004 * math.sin(k), lerp(0.9, 0.04, k / (24 if hi else 6))) for k in range(1, (24 if hi else 6) + 1)]
    for z, k in spec:
        row = []
        for j in range(na):
            a = TAU * j / na
            s, c = math.sin(a), math.cos(a)
            taper = 1.0 - 0.03 * smooth((z + 0.3) / 1.4)
            p = V((sgp(s, 10.0) * 1.2 * k * taper, sgp(c, 10.0) * 1.0 * k * taper, z))
            q = V((p.x * 1.3, p.y * 1.3, p.z * 1.3))
            off = 0.018 * fbm(q * 0.8, 3, 21.0) + 0.012 * math.sin(p.z * 2.1 + a)
            if hi:
                chips = max(0.0, fbm(q * 3.2, 4, 33.0) - 0.25) * 0.09
                off += 0.007 * fbm(q * 9.0, 3, 41.0) - chips * (0.4 + 0.6 * smooth((z - 0.85) / 0.25) + 0.6 * (1 - k))
            if k < 0.999:   # top face: displace vertically, the rim chips run onto it
                row.append(p + V((0, 0, off * 0.6)))
            else:
                n = V((s / max(abs(s), 1e-3) * abs(s) ** 0.3, c / max(abs(c), 1e-3) * abs(c) ** 0.3, 0)).normalized()
                row.append(p + n * off)
        rows.append(row)
    stone.grid(rows, "GRANITE", closed_u=True, cap0=True, cap1=True)
    ob_stone = stone.finish(coll, mats)

    br = Piece(f"Censer_Bronze_{tag}", "Censer")
    z0 = 1.10
    prof = [(0.0, 0.18), (0.34, 0.18), (0.46, 0.22), (0.56, 0.32), (0.61, 0.45), (0.60, 0.56), (0.565, 0.63), (0.56, 0.665),
            (0.66, 0.68), (0.70, 0.705), (0.70, 0.725), (0.62, 0.735), (0.55, 0.715), (0.54, 0.64), (0.53, 0.59)]
    nb = 96 if hi else 40
    vs, faces = lathe(br, [(r, z + z0) for r, z in prof], nb, "BRONZE", cap0=False, cap1=False)
    if hi:   # a raised meander band round the belly
        for v in vs:
            if 1.47 < v.co.z < 1.62:
                a = math.atan2(v.co.y, v.co.x)
                band = smooth((v.co.z - 1.47) / 0.015) * smooth((1.62 - v.co.z) / 0.015)
                pat = 1.0 if (math.sin(16 * a) * math.sin((v.co.z - 1.47) * 60) > 0.15) else 0.0
                r = V((v.co.x, v.co.y, 0)).normalized()
                v.co += r * (0.006 * band + 0.006 * band * pat)
    ash = [(0.535, 0.0), (0.4, 0.012), (0.2, 0.02), (0.0, 0.025)]
    lathe(br, [(r, z + z0 + 0.585) for r, z in ash], nb, "ASH", cap0=False, cap1=True)
    for k in range(3):
        a = TAU * k / 3 + math.pi / 2
        c0 = V((math.cos(a) * 0.4, math.sin(a) * 0.4, z0 + 0.27))
        c1 = V((math.cos(a) * 0.5, math.sin(a) * 0.5, z0 + 0.1))
        c2 = V((math.cos(a) * 0.52, math.sin(a) * 0.52, z0 - 0.005))
        tube(br, curve_pts([c0, c1, c2], 12 if hi else 5), lambda t: lerp(0.075, 0.06, t) + 0.02 * G((t - 1) ** 2, 0.01), 14 if hi else 7, "BRONZE")
    for s in (1, -1):
        x = 0.62 * s
        ear = [V((x, -0.15, z0 + 0.72)), V((x * 1.02, -0.17, z0 + 0.9)), V((x * 1.04, -0.12, z0 + 0.96)), V((x * 1.04, 0.12, z0 + 0.96)),
               V((x * 1.02, 0.17, z0 + 0.9)), V((x, 0.15, z0 + 0.72))]
        tube(br, curve_pts(ear, 24 if hi else 10), (0.03, 0.022), 10 if hi else 6, "BRONZE", up=V((s, 0, 0)))
    # three sticks of incense in the ash (Roblox rows IncenseA/B/C); B ends where the Ember part glows
    for (x, y, h, lean) in ((-0.18, -0.05, 1.10, 6), (0.02, 0.10, 1.20, 0), (0.20, -0.10, 1.00, -7)):
        base = V((x, y, z0 + 0.585 + 0.02))
        top_z = (2.3 if x < 0 else (2.35 if x < 0.1 else 2.25)) + h / 2
        top = V((x - math.sin(math.radians(lean)) * (top_z - base.z) * 0.6, y, top_z))
        if abs(x - 0.02) < 1e-3:
            top = V((0.02, 0.10, 2.95))
        ln = top - base
        tube(br, [base - V((0, 0, 0.06)), base + ln * 0.28], 0.016, 8 if hi else 5, "INC_RED")
        tube(br, [base + ln * 0.28, base + ln * 0.96], 0.022, 8 if hi else 5, "INCENSE", cap0=False)
        tube(br, [base + ln * 0.96, top], lambda t: 0.022 * (1 - 0.5 * t), 8 if hi else 5, "EMBER_TIP")
    ob_br = br.finish(coll, mats)

    off = Piece(f"Censer_Offerings_{tag}", "Offerings")
    for c in ((0.86, 0.45, 1.10), (0.84, 0.02, 1.10), (0.62, 0.62, 1.10)):
        c = V(c)
        n = 24 if hi else 12
        prof = [(math.sin(math.pi * k / 12) * 0.19 * (1 + 0.04 * math.sin(math.pi * k / 6)), -math.cos(math.pi * k / 12) * 0.16 + 0.16)
                for k in range(13)]
        vs, _ = lathe(off, prof, n, "FRUIT", tr(c))
        if hi:
            for v in vs:
                q = v.co - c
                v.co += q.normalized() * (0.0025 * fbm(q * 60, 2, 51.0))
        tube(off, [c + V((0, 0, 0.31)), c + V((0.01, 0.0, 0.35))], 0.012, 6, "WOOD")
        lp = [[c + V((0.015 + u * 0.12, w * 0.035 * math.sin(math.pi * u), 0.345 + 0.04 * u * u)) for u in (0, 0.33, 0.66, 1.0)]
              for w in (-1, 0, 1)]
        slab(off, lp, 0.006, "LEAF")
    cup = [(0.0, 0.0), (0.1, 0.0), (0.12, 0.02), (0.15, 0.12), (0.175, 0.27), (0.18, 0.29), (0.165, 0.29), (0.15, 0.17), (0.0, 0.16)]
    lathe(off, [(r, z + 1.10) for r, z in cup], 36 if hi else 18, "CLAY", tr((-0.82, 0.42, 0)))
    lathe(off, [(0.152, 1.10 + 0.24), (0.0, 1.10 + 0.245)], 36 if hi else 18, "TEA", tr((-0.82, 0.42, 0)), cap1=True)
    ob_off = off.finish(coll, mats)
    return {"Stone": [ob_stone], "Censer": [ob_br], "Offerings": [ob_off]}


# ============================================================================================ materials
def cloth(g, a, b, fade, weave=320, mud=(0.35, 0.02), mud_amt=0.85, rough=(0.82, 0.95), sheen=0.4, stripes=None):
    big = g.noise(4, 5, 0.55, dist=0.4)
    col = g.mix(a, b, g.rng(big, 0.3, 0.72))
    col = g.mix(col, fade, g.math("MULTIPLY", g.facing_up(), g.rng(g.noise(9, 4), 0.4, 0.65, 0.15, 0.6), True))
    if stripes:
        s = g.sep(g.uv())
        band = g.math("SINE", g.math("MULTIPLY", s[0], 6.2832 * stripes[0]))
        col = g.mix(col, stripes[1], g.rng(band, 0.75, 0.9, 0, 0.8))
    if mud:
        low = g.height_z(mud[0], mud[1])
        mm = g.math("MULTIPLY", low, g.rng(g.noise(14, 8, 0.7), 0.35, 0.6, 0.3, 1.0), True)
        col = g.mix(col, (0.03, 0.025, 0.018), g.math("MULTIPLY", mm, mud_amt))
    w1 = g.wave(weave, None, 0.5, "BANDS", "X")
    w2 = g.wave(weave, None, 0.5, "BANDS", "Z")
    wh = g.math("MULTIPLY", g.math("ADD", w1, w2), 0.5)
    col = g.mix(col, g.rng(wh, 0, 1, 0.85, 1.05), 1.0, blend="MULTIPLY")
    col = g.mix(col, g.rng(g.cavity(0.06), 0.1, 1.0, 0.45, 1.0), 1.0, blend="MULTIPLY")
    h = g.math("ADD", g.math("MULTIPLY", wh, 0.25), g.math("MULTIPLY", g.noise(30, 6, 0.6), 0.5))
    g.finish(col, g.rng(big, 0.3, 0.7, rough[0], rough[1]), 0.0, h, bump=0.25, dist=0.003, sheen=sheen)


def skin_live(g, a, b, ruddy, hair_col, shadow=None):
    """shadow: None keeps one stubble ramp (the monk). A colour splits the weight: up to 0.5 is a soft, grainy beard
    shadow of that colour (porter fix pass, 4 Dec); 0.5 and over is hair (scalp, brows)."""
    base = g.mix(a, b, g.rng(g.noise(18, 6), 0.3, 0.7))
    base = g.mix(base, ruddy, g.math("MULTIPLY", g.rng(g.noise(3, 3), 0.4, 0.7), 0.35))
    stub = g.n("ShaderNodeAttribute", attribute_name="stubble", attribute_type="GEOMETRY").outputs["Fac"]
    soot = g.n("ShaderNodeAttribute", attribute_name="soot", attribute_type="GEOMETRY").outputs["Fac"]
    if shadow is None:
        dots = g.rng(g.noise(900, 2, 0.5), 0.42, 0.62, 0.45, 1.0)
        base = g.mix(base, hair_col, g.math("MULTIPLY", g.math("MULTIPLY", stub, dots), 0.9, True))
    else:
        grain = g.rng(g.noise(260, 3, 0.6), 0.35, 0.65, 0.72, 1.0)
        beard = g.math("MULTIPLY", g.rng(stub, 0.0, 0.5, 0.0, 0.5), grain, True)
        base = g.mix(base, shadow, beard)
        hair = g.math("MULTIPLY", g.rng(stub, 0.5, 1.0), g.rng(g.noise(900, 2, 0.5), 0.42, 0.62, 0.6, 1.0), True)
        base = g.mix(base, hair_col, hair)
    base = g.mix(base, (0.06, 0.035, 0.03), g.math("MULTIPLY", soot, 0.6, True))
    pores = g.voronoi(900, "F1")
    wr = g.noise(60, 3, 0.5, g.scale(g.coord(), (1, 1, 6)))
    col = g.mix(base, g.rng(g.cavity(0.02), 0.2, 1.0, 0.5, 1.0), 1.0, blend="MULTIPLY")
    h = g.math("ADD", g.math("MULTIPLY", pores, 0.25), g.math("MULTIPLY", wr, 0.6))
    g.finish(col, g.rng(g.noise(20, 4), 0.3, 0.7, 0.5, 0.7), 0.0, h, bump=0.3, dist=0.002, sss=0.15, spec=0.35)


def waraji(g):
    """Waraji sole on the slab's detail UV (u across the sole, v heel to toe): rope warps along the length with tight
    rice-straw weft packed across them, pale and sun-dried, grimed where the ground and the heel wear it."""
    s = g.sep(g.uv())
    warp = g.math("ABSOLUTE", g.math("SINE", g.math("MULTIPLY", s[0], 6.2832 * 2.5)))
    weft = g.math("SINE", g.math("MULTIPLY", g.math("ADD", s[1], g.math("MULTIPLY", g.noise(7, 3), 0.004)), 6.2832 * 64))
    weft = g.math("MULTIPLY", g.math("ADD", weft, 1.0), 0.5)
    ridge = g.rng(warp, 0.0, 0.25, 1.0, 0.0)                     # warp cords show as seams across the weft
    h = g.math("ADD", g.math("MULTIPLY", weft, 0.6), g.math("MULTIPLY", ridge, 0.5))
    h = g.math("ADD", h, g.math("MULTIPLY", g.noise(90, 3, 0.6), 0.25))
    strand = g.rng(g.noise(40, 4, 0.6, g.scale(g.uv(), (30, 1.5, 1))), 0.3, 0.7)
    col = g.mix((0.30, 0.235, 0.12), (0.19, 0.14, 0.07), strand)
    col = g.mix(col, (0.12, 0.095, 0.06), g.math("MULTIPLY", ridge, 0.45))
    col = g.mix(col, (0.06, 0.045, 0.03), g.math("MULTIPLY", g.rng(g.noise(6, 5, 0.6), 0.45, 0.7), 0.55, True))
    col = g.mix(col, (0.05, 0.04, 0.03), g.math("MULTIPLY", g.rng(s[1], 0.25, 0.0), 0.5))    # trodden dark at the heel
    col = g.mix(col, g.rng(weft, 0.0, 1.0, 0.72, 1.04), 1.0, blend="MULTIPLY")
    col = g.mix(col, g.rng(g.cavity(0.02), 0.1, 1.0, 0.5, 1.0), 1.0, blend="MULTIPLY")
    g.finish(col, g.rng(weft, 0, 1, 0.92, 0.8), 0.0, h, bump=0.6, dist=0.003, sheen=0.25)


def oldwood(g, a=(0.07, 0.05, 0.034), b=(0.03, 0.022, 0.016), grey=(0.10, 0.095, 0.085)):
    s = g.uv()
    streak = g.noise(3, 8, 0.6, g.scale(s, (40, 1.5, 1)))
    col = g.mix(a, b, g.rng(streak, 0.35, 0.7))
    col = g.mix(col, grey, g.rng(g.noise(5, 5, 0.6), 0.5, 0.75, 0.0, 0.7))
    col = g.mix(col, (0.12, 0.085, 0.055), g.math("MULTIPLY", g.edges(0.51, 0.56), 0.6))
    col = g.mix(col, g.rng(g.cavity(0.05), 0.1, 1.0, 0.4, 1.0), 1.0, blend="MULTIPLY")
    g.finish(col, g.rng(streak, 0.3, 0.7, 0.65, 0.85), 0.0, streak, bump=0.35, dist=0.003)


def granite(g):
    col = g.mix((0.16, 0.155, 0.145), (0.08, 0.077, 0.072), g.rng(g.noise(6, 6), 0.3, 0.7))
    col = g.mix(col, (0.03, 0.03, 0.03), g.rng(g.noise(120, 2), 0.56, 0.63))                    # dark mica
    col = g.mix(col, (0.30, 0.29, 0.27), g.math("MULTIPLY", g.rng(g.noise(150, 2), 0.6, 0.66), 0.6))   # feldspar
    lichen = g.math("MULTIPLY", g.rng(g.noise(4, 6, 0.6), 0.6, 0.68), g.rng(g.noise(40, 3), 0.3, 0.6), True)
    col = g.mix(col, (0.32, 0.33, 0.27), g.math("MULTIPLY", lichen, 0.7))
    moss = g.math("ADD", g.math("MULTIPLY", g.facing_up(), g.rng(g.noise(3, 5, 0.6), 0.5, 0.62)),
                  g.math("MULTIPLY", g.height_z(0.3, -0.15), g.rng(g.noise(5, 6, 0.6), 0.4, 0.6)), True)
    col = g.mix(col, (0.03, 0.045, 0.016), g.math("MULTIPLY", moss, 0.85))
    soot = g.math("MULTIPLY", g.height_z(1.0, 1.12), g.rng(g.noise(9, 4), 0.4, 0.7), True)
    col = g.mix(col, (0.03, 0.028, 0.026), g.math("MULTIPLY", soot, 0.35))
    col = g.mix(col, (0.24, 0.235, 0.22), g.math("MULTIPLY", g.edges(0.51, 0.56), 0.5))
    col = g.mix(col, g.rng(g.cavity(0.08), 0.1, 1.0, 0.35, 1.0), 1.0, blend="MULTIPLY")
    h = g.math("ADD", g.noise(40, 6, 0.6), g.math("MULTIPLY", g.noise(150, 2), 0.3))
    g.finish(col, g.mix(0.88, 0.95, moss, color=False), 0.0, h, bump=0.35, dist=0.004)


def censer_bronze(g):
    big = g.noise(12, 6)
    col = g.mix((0.17, 0.10, 0.035), (0.07, 0.05, 0.028), g.rng(big, 0.3, 0.7))
    pat = g.rng(g.cavity(0.04), 0.95, 0.25)
    green = g.mix((0.08, 0.15, 0.11), (0.035, 0.075, 0.06), g.noise(22, 4))
    patch = g.rng(g.noise(4, 4), 0.48, 0.66)
    cover = g.math("ADD", g.math("MULTIPLY", pat, 0.8), g.math("MULTIPLY", patch, 0.5), True)
    col = g.mix(col, green, cover)
    soot = g.math("MULTIPLY", g.height_z(1.6, 1.84), g.rng(g.noise(10, 5), 0.35, 0.65), True)
    col = g.mix(col, (0.02, 0.016, 0.012), g.math("MULTIPLY", soot, 0.55))
    # rubbed bright only on the sharpest edges: on the smooth lathe belly Cycles' pointiness reads high everywhere
    edge = g.math("MULTIPLY", g.edges(0.56, 0.64), 0.55)
    col = g.mix(col, (0.42, 0.29, 0.13), edge)
    g.finish(col, g.mix(0.6, 0.3, edge, color=False), g.mix(0.9, 0.15, cover, color=False), big, bump=0.2)


def lacquer_black(g):
    big = g.noise(5, 4)
    col = g.mix((0.024, 0.016, 0.013), (0.012, 0.009, 0.008), g.rng(big, 0.35, 0.7))
    edge = g.math("MULTIPLY", g.edges(0.51, 0.57), g.rng(g.noise(16, 8, 0.7), 0.4, 0.62), True)
    col = g.mix(col, (0.11, 0.035, 0.02), edge)        # worn through to the red undercoat on the rim
    col = g.mix(col, g.rng(g.cavity(0.04), 0.15, 1.0, 0.4, 1.0), 1.0, blend="MULTIPLY")
    g.finish(col, g.mix(0.25, 0.5, edge, color=False), 0.0, big, bump=0.1, coat=0.6, coat_rough=0.2)


def flat(g, c, rough=0.8, h=None, metal=0.0, bump=0.2):
    g.finish(c, rough, metal, h, bump=bump)


def fruit(g):
    dimple = g.voronoi(160, "F1")
    col = g.mix((0.55, 0.17, 0.02), (0.36, 0.09, 0.012), g.rng(g.noise(6, 4), 0.3, 0.7))
    col = g.mix(col, g.rng(g.cavity(0.03), 0.2, 1.0, 0.6, 1.0), 1.0, blend="MULTIPLY")
    g.finish(col, 0.42, 0.0, dimple, bump=0.25, dist=0.002, coat=0.2)


def material_set():
    B = {
        "ROBE": lambda g: cloth(g, (0.20, 0.105, 0.035), (0.11, 0.058, 0.022), (0.27, 0.18, 0.09), weave=380),
        "ROBE_IN": lambda g: flat(g, (0.022, 0.012, 0.006), 0.95),
        "COLLAR": lambda g: cloth(g, (0.13, 0.07, 0.025), (0.075, 0.04, 0.016), (0.17, 0.11, 0.06), weave=420),
        "KASAYA": lambda g: cm.patchwork(g, (0.085, 0.034, 0.018), (0.05, 0.024, 0.014), (0.13, 0.09, 0.06), cells=(10, 3)),
        "KASAYA_HEM": lambda g: cloth(g, (0.04, 0.02, 0.012), (0.025, 0.014, 0.009), (0.07, 0.05, 0.04), weave=420),
        "SASH": lambda g: cloth(g, (0.045, 0.028, 0.018), (0.025, 0.016, 0.011), (0.08, 0.06, 0.045), weave=420),
        "SKIN": lambda g: skin_live(g, (0.30, 0.18, 0.12), (0.22, 0.125, 0.085), (0.32, 0.13, 0.08), (0.05, 0.045, 0.04)),
        "SKIN_PORTER": lambda g: skin_live(g, (0.25, 0.135, 0.08), (0.16, 0.085, 0.05), (0.30, 0.11, 0.06), (0.018, 0.016, 0.015),
                                           shadow=(0.095, 0.072, 0.064)),
        "WARAJI": waraji,
        "EYE": zm.eye, "BEAD": cm.bead, "CORD": zm.cord, "IRON": zm.iron, "HAIR": lambda g: zm.hair(g, True),
        "WOOD": oldwood, "LACQUER_BOWL": lacquer_black,
        "HEMP": lambda g: cloth(g, (0.20, 0.165, 0.11), (0.12, 0.10, 0.068), (0.28, 0.25, 0.19), weave=220),
        "TROUSER": lambda g: cloth(g, (0.042, 0.052, 0.085), (0.02, 0.025, 0.042), (0.10, 0.11, 0.13), weave=300),
        "TRIM": lambda g: cloth(g, (0.028, 0.034, 0.058), (0.014, 0.017, 0.03), (0.07, 0.075, 0.09), weave=420, mud=None),
        "OBI": lambda g: cloth(g, (0.03, 0.036, 0.06), (0.015, 0.018, 0.032), (0.07, 0.075, 0.09), weave=420, mud=None),
        "LINEN": lambda g: cm.wrap_linen(g, (0.21, 0.18, 0.14), (0.15, 0.125, 0.095), (0.05, 0.038, 0.028)),
        "STRAW": cm.straw, "ROPE": cm.rope, "DOULI": cm.douli, "DOULI_IN": lambda g: cm.douli(g, True),
        "BUNDLE": lambda g: cloth(g, (0.13, 0.10, 0.07), (0.07, 0.055, 0.04), (0.2, 0.17, 0.13), weave=260,
                                  stripes=(9, (0.03, 0.04, 0.065))),
        "GRANITE": granite, "BRONZE": censer_bronze,
        "ASH": lambda g: flat(g, g.mix((0.30, 0.29, 0.27), (0.12, 0.115, 0.11), g.rng(g.noise(30, 5), 0.3, 0.7)), 0.95,
                              g.noise(60, 4), bump=0.3),
        "INCENSE": lambda g: flat(g, (0.12, 0.06, 0.035), 0.85, g.noise(200, 2)),
        "INC_RED": lambda g: flat(g, (0.30, 0.025, 0.02), 0.6),
        "EMBER_TIP": lambda g: flat(g, g.mix((0.22, 0.21, 0.2), (0.9, 0.32, 0.05), g.height_z(2.6, 2.95)), 0.9),
        "FRUIT": fruit, "LEAF": lambda g: flat(g, (0.03, 0.06, 0.02), 0.5),
        "CLAY": lambda g: flat(g, g.mix((0.22, 0.19, 0.16), (0.12, 0.10, 0.085), g.rng(g.noise(14, 5), 0.3, 0.7)), 0.35,
                               g.noise(40, 4), bump=0.1),
        "TEA": lambda g: flat(g, (0.05, 0.025, 0.008), 0.08),
    }
    out = {}
    for k, fn in B.items():
        m = bpy.data.materials.new("Src_" + k)
        m.use_nodes = True
        fn(zm.G(m))
        # The cavity AO must see only its own master: during the bake the game shells overlap the masters, and AO
        # against them printed their intersection outlines (ghost knees on the robe, rings on the altar stone).
        for n in m.node_tree.nodes:
            if n.type == "AMBIENT_OCCLUSION":
                n.only_local = True
        out[k] = m
    return out


# ============================================================================================ assembly
GROUPS = {   # group -> builder, atlas sub-mesh roles, scene placement (site-local Blender x, y; yaw; floor offset)
    "Monk": (build_monk, (0.0, 0.6), 0, 0.0),
    "Porter": (build_porter, (6.0, 1.8), -30, -0.26),
    "Censer": (build_censer, (0.0, -2.4), 0, 0.11),
}
SUBS = {"Monk": ("Robe", "Head", "Gear"), "Porter": ("Body", "Head", "Gear"), "Censer": ("Stone", "Censer", "Offerings")}
ATLAS = {"Monk": {"Robe": "Figure", "Head": "Figure", "Gear": "Gear"},
         "Porter": {"Body": "Figure", "Head": "Figure", "Gear": "Gear"},
         "Censer": {"Stone": "Censer", "Censer": "Censer", "Offerings": "Censer"}}
R180 = Matrix.Rotation(math.pi, 4, "Z")


def coll(name):
    c = bpy.data.collections.get(name) or bpy.data.collections.new(name)
    if c.name not in bpy.context.scene.collection.children:
        bpy.context.scene.collection.children.link(c)
    return c


def select(objs, active=None):
    bpy.context.view_layer.update()
    for o in bpy.context.view_layer.objects:
        if o is not None:
            o.select_set(False)
    for o in objs:
        o.hide_set(False)
        o.select_set(True)
    bpy.context.view_layer.objects.active = active or objs[0]


def join(objs, name):
    select(objs, objs[0])
    if len(objs) > 1:
        bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    o.name = o.data.name = name
    return o


def tris(o):
    o.data.calc_loop_triangles()
    return len(o.data.loop_triangles)


def build_all(mats):
    out = {}
    for gname, (fn, *_rest) in GROUPS.items():
        if gname not in ONLY:
            continue
        m = dict(mats)
        if gname == "Porter":
            m["SKIN"] = mats["SKIN_PORTER"]
        log("build", gname)
        hi = fn(True, m, coll(f"COL_Master_{gname}"))
        lo = fn(False, m, coll(f"COL_Game_{gname}"))
        subs = {}
        for role in SUBS[gname]:
            for o in hi[role] + lo[role]:
                o.data.transform(R180)
            game = join(lo[role], f"{PREFIX}{gname}__{role}")
            for k, h in enumerate(hi[role]):
                h.name = f"{game.name}__master{k}"
            subs[role] = (game, hi[role])
            log(f"  {game.name}: game {tris(game)} tris, master {sum(tris(h) for h in hi[role])}")
        out[gname] = subs
    return out


# ============================================================================================ bake
CH = ("Color", "Roughness", "Metal", "Normal")
# Cage (extrusion, max ray) per sub-mesh role. The coarse game shells of the robe, jacket and altar stone can sit inside
# their masters where the masters fold or chip deeper, so their rays start further out. Skin and gear sit close to
# other surfaces, so they keep a tighter cage.
CAGE = {"Robe": (0.15, 0.35), "Body": (0.15, 0.35), "Stone": (0.15, 0.35), "Censer": (0.08, 0.2), "Offerings": (0.06, 0.16),
        "Head": (0.08, 0.2), "Gear": (0.1, 0.25)}


def emission_mode(mats, key):
    for m in mats:
        nt = m.node_tree
        out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
        bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
        em = nt.nodes.get("BAKE_EMIT") or nt.nodes.new("ShaderNodeEmission")
        em.name = "BAKE_EMIT"
        for l in list(out.inputs["Surface"].links):
            nt.links.remove(l)
        if key is None:
            nt.links.new(bsdf.outputs[0], out.inputs["Surface"])
            continue
        for l in list(em.inputs["Color"].links):
            nt.links.remove(l)
        nt.links.new(nt.nodes["OUT_" + key].outputs[0], em.inputs["Color"])
        nt.links.new(em.outputs[0], out.inputs["Surface"])


def unwrap(objs, boost):
    for o in objs:
        while o.data.uv_layers:
            o.data.uv_layers.remove(o.data.uv_layers[0])
        o.data.uv_layers.new(name="UVMap")
    select(objs)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.003, area_weight=0.0, scale_to_bounds=False)
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    bpy.ops.object.mode_set(mode="OBJECT")
    for o in objs:
        k = boost.get(o.name, 1.0)
        if k != 1.0:
            for dd in o.data.uv_layers["UVMap"].data:
                dd.uv = dd.uv * k
    select(objs)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    try:
        bpy.ops.uv.pack_islands(rotate=True, margin=0.003, scale=True, shape_method="CONCAVE")
    except TypeError:
        bpy.ops.uv.pack_islands(rotate=True, margin=0.003, scale=True)
    bpy.ops.object.mode_set(mode="OBJECT")


def target_material(name, images):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs[0], out.inputs["Surface"])
    nodes = {}
    for ch in CH:
        n = nt.nodes.new("ShaderNodeTexImage")
        n.name = n.label = ch
        n.image = images[ch]
        nodes[ch] = n
    nt.links.new(nodes["Color"].outputs[0], bsdf.inputs["Base Color"])
    nt.links.new(nodes["Roughness"].outputs[0], bsdf.inputs["Roughness"])
    nt.links.new(nodes["Metal"].outputs[0], bsdf.inputs["Metallic"])
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(nodes["Normal"].outputs[0], nm.inputs["Color"])
    nt.links.new(nm.outputs[0], bsdf.inputs["Normal"])
    return m, nodes


def bake_atlas(mname, pairs, maps_dir, boost):
    games = [g for g, _ in pairs]
    unwrap(games, boost)
    images = {}
    for ch in CH:
        img = bpy.data.images.new(f"{mname}_{ch}", BAKE, BAKE, alpha=False, float_buffer=(ch == "Normal"))
        img.colorspace_settings.name = "sRGB" if ch == "Color" else "Non-Color"
        img.generated_color = (0.5, 0.5, 1.0, 1.0) if ch == "Normal" else (0, 0, 0, 1)
        images[ch] = img
    mat, nodes = target_material(mname, images)
    for g in games:
        g.data.materials.clear()
        g.data.materials.append(mat)
    src = {m for _, hs in pairs for h in hs for m in h.data.materials}
    sc = bpy.context.scene
    bk = sc.render.bake
    bk.use_selected_to_active, bk.use_cage, bk.cage_extrusion, bk.max_ray_distance = True, False, 0.05, 0.14
    bk.margin, bk.use_clear = 8, False
    for ch in CH:
        for n in mat.node_tree.nodes:
            n.select = False
        mat.node_tree.nodes.active = nodes[ch]
        nodes[ch].select = True
        if ch == "Normal":
            emission_mode(src, None)
            sc.cycles.samples = 4
        else:
            emission_mode(src, {"Color": "COLOR", "Roughness": "ROUGH", "Metal": "METAL"}[ch])
            sc.cycles.samples = 16 if ch == "Color" else 2
        for g, hs in pairs:
            bk.cage_extrusion, bk.max_ray_distance = CAGE[g.name.rsplit("__", 1)[1]]
            select(hs + [g], active=g)
            t0 = time.time()
            res = bpy.ops.object.bake(type="NORMAL", normal_space="TANGENT") if ch == "Normal" else bpy.ops.object.bake(type="EMIT")
            if res != {"FINISHED"}:
                raise RuntimeError(f"bake {ch} {g.name}: {res}")
            log(f"  baked {ch:9s} {g.name:34s} {time.time() - t0:5.1f}s")
    emission_mode(src, None)
    files = {}
    maps_dir.mkdir(parents=True, exist_ok=True)
    for ch, img in images.items():
        p = maps_dir / f"{mname}_{ch}.png"
        img.filepath_raw, img.file_format = str(p), "PNG"
        img.save()
        files[ch] = p.relative_to(ROOT).as_posix()
    return files


def cycles_setup():
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.use_denoising = False
    return sc


# ============================================================================================ renders
def engine(sc, want="EEVEE"):
    ids = {e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items}
    if want == "CYCLES":
        sc.render.engine = "CYCLES"
        sc.cycles.samples = 64
        sc.cycles.use_denoising = True
        return
    sc.render.engine = next(e for e in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT") if e in ids)
    for attr, val in (("use_raytracing", True), ("taa_render_samples", 64), ("use_shadows", True)):
        try:
            setattr(sc.eevee, attr, val)
        except (AttributeError, TypeError):
            pass


def lights(kind):
    sc = bpy.context.scene
    for o in [o for o in bpy.data.objects if o.name.startswith("LGT_")]:
        bpy.data.objects.remove(o)
    w = bpy.data.worlds.get("W_" + kind) or bpy.data.worlds.new("W_" + kind)
    w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    sun = bpy.data.objects.new("LGT_Sun", bpy.data.lights.new("LGT_Sun", "SUN"))
    if kind == "day":
        bg.inputs["Color"].default_value = (0.42, 0.50, 0.58, 1)
        bg.inputs["Strength"].default_value = 0.9
        sun.data.energy, sun.data.color, sun.data.angle = 3.6, (1.0, 0.95, 0.86), math.radians(3)
        sun.rotation_euler = (math.radians(38), 0, math.radians(150))
    else:
        bg.inputs["Color"].default_value = (0.11, 0.10, 0.16, 1)
        bg.inputs["Strength"].default_value = 0.55
        sun.data.energy, sun.data.color, sun.data.angle = 1.6, (1.0, 0.52, 0.26), math.radians(2)
        sun.rotation_euler = (math.radians(84), 0, math.radians(110))
    sc.world = w
    sc.collection.objects.link(sun)
    # the scene's one steady light on the censer's ember (Kit.Light: 255,150,80, Range 10, Brightness 1.2)
    pl = bpy.data.objects.new("LGT_Ember", bpy.data.lights.new("LGT_Ember", "POINT"))
    pl.data.color, pl.data.energy, pl.data.shadow_soft_size = (1.0, 0.59, 0.31), 60 if kind == "dusk" else 25, 0.05
    try:
        pl.data.use_custom_distance, pl.data.cutoff_distance = True, 10
    except AttributeError:
        pass
    pl.location = GROUP_ORIGIN["Censer"] + V((-0.02, -0.1, 2.98))
    sc.collection.objects.link(pl)


GROUP_ORIGIN = {}


def ground():
    m = bpy.data.materials.new("Preview_Ground")
    m.use_nodes = True
    g = zm.G(m)
    col = g.mix((0.035, 0.045, 0.02), (0.05, 0.04, 0.028), g.rng(g.noise(0.6, 4), 0.35, 0.65))
    col = g.mix(col, (0.02, 0.028, 0.012), g.rng(g.noise(6, 6, 0.6), 0.45, 0.7))
    g.finish(col, 0.95, 0.0, g.noise(8, 6), bump=0.3, dist=0.05)
    me = bpy.data.meshes.new("Preview_Ground")
    me.from_pydata([(-200, -200, 0), (200, -200, 0), (200, 200, 0), (-200, 200, 0)], [], [(0, 1, 2, 3)])
    me.materials.append(m)
    o = bpy.data.objects.new("Preview_Ground", me)
    bpy.context.scene.collection.objects.link(o)
    sm = bpy.data.materials.new("Preview_Grave")
    sm.use_nodes = True
    next(n for n in sm.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (0.07, 0.068, 0.064, 1)
    graves = []
    for k, (x, y, h, yaw) in enumerate(((-4, -9, 2.2, 8), (0.5, -11, 2.6, -4), (5, -9.5, 1.9, 12), (-8, -13, 2.4, 3), (9, -14, 2.0, -9))):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(x, y, h / 2 - 0.2))
        gv = bpy.context.active_object
        gv.name = f"Preview_Grave{k}"
        gv.scale = (1.0, 0.35, h)
        gv.rotation_euler = (0, 0, math.radians(yaw))
        gv.data.materials.append(sm)
        graves.append(gv)
    return [o] + graves


def block_scene():
    """The M5-01 block figures from src/shared/ClearedGround.luau, placed as the client builds them (the "before")."""
    src = (ROOT / "src/shared/ClearedGround.luau").read_text()
    colors = {k: tuple(int(v) for v in vals.split(",")) for k, vals in re.findall(r"(\w+) = \{ ([\d, ]+) \}", src.split("Kit.Colors")[1].split("})")[0])}
    out = []
    for gname, block in (("Censer", "CENSER"), ("Monk", "MONK"), ("Porter", "PORTER")):
        body = src.split(f"local {block}: {{ Row }} = {{")[1].split("\n}\n")[0]
        for line in body.splitlines():
            if "Name =" not in line:
                continue
            nm = re.search(r'Name = "(\w+)"', line).group(1)
            size = [float(x) for x in re.search(r"Size = \{ ([^}]+) \}", line).group(1).split(",")]
            at = [float(x) for x in re.search(r"At = \{ ([^}]+) \}", line).group(1).split(",")]
            tm = re.search(r"Turn = \{ ([^}]+) \}", line)
            turn = [math.radians(float(x)) for x in tm.group(1).split(",")] if tm else [0, 0, 0]
            shape = (re.search(r'Shape = "(\w+)"', line) or [None, None])[1]
            cname = re.search(r'Color = "(\w+)"', line).group(1)
            rr = Matrix.Rotation(turn[0], 3, "X") @ Matrix.Rotation(turn[1], 3, "Y") @ Matrix.Rotation(turn[2], 3, "Z")
            Mrb = Matrix(((-1, 0, 0), (0, 0, 1), (0, 1, 0)))
            Rb = Mrb @ rr @ Mrb.inverted()
            if shape == "Ball":
                bpy.ops.mesh.primitive_uv_sphere_add(radius=min(size) / 2, segments=24, ring_count=12)
                sc_ = (1, 1, 1)
            elif shape == "Cylinder":
                bpy.ops.mesh.primitive_cylinder_add(radius=0.5, depth=1, vertices=32, rotation=(0, math.pi / 2, 0))
                bpy.ops.object.transform_apply(rotation=True)
                sc_ = (size[0], min(size[1], size[2]), min(size[1], size[2]))
            else:
                bpy.ops.mesh.primitive_cube_add(size=1)
                sc_ = (size[0], size[2], size[1])
            o = bpy.context.active_object
            o.name = "Block_" + nm
            m = bpy.data.materials.new("Block_" + nm)
            m.use_nodes = True
            c = colors[cname]
            p = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
            p.inputs["Base Color"].default_value = tuple(((v / 255) ** 2.2) for v in c) + (1,)
            p.inputs["Roughness"].default_value = 0.4 if cname in ("Skin", "Fruit", "Lacquer", "Clay", "Ember") else 0.85
            if cname in ("Bronze",):
                p.inputs["Metallic"].default_value = 0.8
            o.data.materials.append(m)
            local = Matrix.Translation(V((-at[0], at[2], at[1]))) @ Rb.to_4x4() @ Matrix.Diagonal((*sc_, 1))
            o.matrix_world = group_matrix(gname) @ local
            out.append(o)
    return out


def group_matrix(gname):
    _, (x, y), yaw, fl = GROUPS[gname]
    return Matrix.Translation(V((x, y, fl))) @ Matrix.Rotation(math.radians(yaw), 4, "Z")


def shoot(cam, eye, target, path, lens=None, fov=None, res=(1600, 1000)):
    sc = bpy.context.scene
    sc.render.resolution_x, sc.render.resolution_y = res
    if fov:
        cam.data.sensor_fit = "VERTICAL"
        cam.data.angle = math.radians(fov)
    else:
        cam.data.sensor_fit = "AUTO"
        cam.data.lens = lens
    cam.location = V(eye)
    cam.rotation_euler = (V(target) - V(eye)).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)
    log("render", Path(path).name)


def clay_material():
    m = bpy.data.materials.new("Clay")
    m.use_nodes = True
    p = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    p.inputs["Base Color"].default_value = (0.5, 0.48, 0.45, 1)
    p.inputs["Roughness"].default_value = 0.7
    return m


def renders(groups, kind):
    """kind: clay (game meshes in grey) or final (baked game meshes). Per-figure 3/4 views, and the scene before/after
    from the probe's spot (14 studs out on the site's +Z, away from the Warden) by day and at dusk."""
    RENDERS.mkdir(parents=True, exist_ok=True)
    sc = bpy.context.scene
    sc.view_settings.view_transform = "Standard"
    sc.render.image_settings.file_format = "PNG"
    engine(sc)
    cam = bpy.data.objects.get("CAM_Main") or bpy.data.objects.new("CAM_Main", bpy.data.cameras.new("CAM_Main"))
    if cam.name not in sc.collection.objects:
        sc.collection.objects.link(cam)
    cam.data.clip_start, cam.data.clip_end = 0.05, 1000
    sc.camera = cam
    for o in bpy.data.objects:
        if o.type == "MESH" and "master" in o.name:
            o.hide_render = True
    gnd = ground()
    games = {gname: [g for g, _ in subs.values()] for gname, subs in groups.items()}
    clay = clay_material() if kind == "clay" else None
    for gname, objs in games.items():
        for o in objs:
            o.matrix_world = group_matrix(gname)
            if clay:
                o.data.materials.clear()
                o.data.materials.append(clay)
        _, (x, y), yaw, fl = GROUPS[gname]
        GROUP_ORIGIN[gname] = V((x, y, fl))
    GROUP_ORIGIN.setdefault("Censer", V((0, -2.4, 0.11)))
    blocks = block_scene() if kind == "final" else []
    for b in blocks:
        b.hide_render = True
    sfx = "clay" if kind == "clay" else "game"
    fig_views = {"Monk": ((-4.2, -5.2, 3.4), (0, 0.2, 1.5)), "Porter": ((-4.5, -6.8, 3.2), (0, 0.2, 1.1)),
                 "Censer": ((-3.0, -4.0, 2.9), (0, 0, 1.3))}
    for light in ("day", "dusk"):
        lights(light)
        for gname in games:
            if gname not in fig_views:
                continue
            for o in bpy.data.objects:
                if o.type == "MESH" and o not in gnd and "master" not in o.name and not o.name.startswith("Block_"):
                    o.hide_render = o not in games[gname]
            Mg = group_matrix(gname)
            eye, tgt = fig_views[gname]
            # front 3/4: the figure's front is Blender -Y in its group frame
            shoot(cam, Mg @ V(eye), Mg @ V(tgt), RENDERS / f"{gname}_front34_{light}_{sfx}.png", lens=50)
            if kind == "clay" and light == "day":
                shoot(cam, Mg @ V((5.0, 3.5, 3.0)), Mg @ V(tgt), RENDERS / f"{gname}_back34_{light}_{sfx}.png", lens=50)
                shoot(cam, Mg @ V((-6.5, 0.0, 1.6)), Mg @ V(tgt), RENDERS / f"{gname}_side_{light}_{sfx}.png", lens=50)
        for o in bpy.data.objects:
            if o.type == "MESH" and "master" not in o.name and not o.name.startswith("Block_"):
                o.hide_render = False
        probe_eye, probe_tgt = V((0, 14, 5.2)), V((0, 0, 1.6))
        front_eye, front_tgt = V((3.5, -9.5, 4.2)), V((-1.5, 0.5, 1.2))
        if kind == "final":
            for state, show_blocks in (("before", True), ("after", False)):
                for b in blocks:
                    b.hide_render = not show_blocks
                for objs in games.values():
                    for o in objs:
                        o.hide_render = show_blocks
                shoot(cam, probe_eye, probe_tgt, RENDERS / f"Scene_probe_{light}_{state}.png", fov=70)
                shoot(cam, front_eye, front_tgt, RENDERS / f"Scene_front34_{light}_{state}.png", lens=35)
        else:
            shoot(cam, probe_eye, probe_tgt, RENDERS / f"Scene_probe_{light}_clay.png", fov=70)


# ============================================================================================ export
def export_group(gname, subs, out_dir):
    objs = [g for g, _ in subs.values()]
    for o in objs:
        o.matrix_world = Matrix()
    select(objs)
    path = out_dir / f"{PREFIX}{gname}.glb"
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", use_selection=True, export_apply=False, export_yup=True,
                              export_image_format="NONE", export_materials="EXPORT")
    log("export", path.name)
    return path


def bounds(objs):
    pts = [o.matrix_world @ v.co for o in objs for v in o.data.vertices]
    lo = V((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = V((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return lo, hi


def roblox(v):
    return [round(-v.x, 3), round(v.z, 3), round(v.y, 3)]


def main():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    bpy.context.view_layer.update()
    OUT.mkdir(parents=True, exist_ok=True)
    mats = material_set()
    groups = build_all(mats)
    over = []
    report = {}
    for gname, subs in groups.items():
        for role, (g, hs) in subs.items():
            n = tris(g)
            report[g.name] = {"game_triangles": n, "master_triangles": sum(tris(h) for h in hs)}
            if n >= TRI_CAP:
                over.append((g.name, n))
    log("triangles", json.dumps(report, indent=1))
    if over:
        raise RuntimeError(f"sub-meshes over {TRI_CAP}: {over}")
    if MODE == "clay":
        if not os.environ.get("M506_NORENDER"):
            renders(groups, "clay")
        (OUT / "clay_report.json").write_text(json.dumps(report, indent=1))
        return
    sc = cycles_setup()
    maps = OUT / "maps"
    files = {}
    for gname, subs in groups.items():
        by_atlas = {}
        for role, pair in subs.items():
            by_atlas.setdefault(ATLAS[gname][role], []).append(pair)
        for atlas, pairs in by_atlas.items():
            mname = f"Vesp_{PREFIX}{gname}__{atlas}"
            log("bake", mname, BAKE)
            boost = {g.name: 2.2 for g, _ in pairs if g.name.endswith("__Head")}
            files[mname] = bake_atlas(mname, pairs, maps, boost)
    manifest = {"card": "M5-06", "builder": "tools/blender/expansion/m5_06_quiet_scene.py",
                "provenance": "Original project-authored constructed forms on the opening cast's helpers (lib.py, heads.py, "
                              "cast_mats.py, Zhao v2 mats.py); procedural PBR baked from the masters; no third-party sources",
                "units": "studs; origin = the ClearedGround group frame (floor point at the group's At); Blender Z up",
                "axes": "front = Blender -Y; Roblox (glb_split axes) = (-x, z, y) of Blender, so front = Roblox -Z",
                "bake_size": BAKE, "triangle_cap": TRI_CAP, "groups": {}}
    for gname, subs in groups.items():
        path = export_group(gname, subs, OUT)
        objs = [g for g, _ in subs.values()]
        lo, hi = bounds(objs)
        foot = V(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))
        manifest["groups"][gname] = {
            "glb": path.relative_to(ROOT).as_posix(),
            "group_origin_to_foot_roblox": roblox(foot),
            "size_roblox": [round(hi.x - lo.x, 3), round(hi.z - lo.z, 3), round(hi.y - lo.y, 3)],
            "subs": {g.name: {"material": g.data.materials[0].name, "game_triangles": tris(g),
                              "master_triangles": sum(tris(h) for h in hs),
                              "bbox_centre_roblox": roblox((bounds([g])[0] + bounds([g])[1]) / 2)}
                     for role, (g, hs) in subs.items()},
            "maps": {m: f for m, f in files.items() if m.startswith(f"Vesp_{PREFIX}{gname}__")},
        }
    (OUT / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT / "quiet_scene.blend"), compress=True)
    if not os.environ.get("M506_NORENDER"):
        renders(groups, "final")
    log("done")


if __name__ == "__main__":
    main()
