"""Titan Underhall kit: the cave shell, three modular rock slices (outputs/boss-integration-2026-12-03/titan-underhall/BRIEF.md).

  blender -b --python-exit-code 1 -P tools/blender/landmarks/titan_underhall_shell.py -- [out_dir]
  default out_dir: assets/source/landmarks/titan_underhall_kit
  env: UHSH_MODE=probe|clay|bake   UHSH_PIECE=wall,haunch,ceiling (any subset; default all three)

The Underhall is a natural cavern in bedded limestone under the deep Bellwood; the temple was built inside it. Water
stood in it once and cut a notch at the old waterline; the Bellwood's roots come down through the joints in the roof.
  ShellWall     48 wide, z -3 to 40, the face toward -Y. Dipping beds: hard beds stand out as ledges with undercut
                bases, soft beds recede; broad lobes, drip flutes, the waterline notch at z 1.6. The top 5 studs lean
                back so the haunch can overlap them.
  ShellHaunch   48 wide, a quarter-ellipse from the wall (y 0, z 0) up and over to the roof (y -22, z 27), placed at
                z 38 on the wall line. Ledges below, bedding-plane steps and roof pockets above; the last 3 studs tuck up
                into the rock above the ceiling slices.
  ShellCeiling  48 x 48, nominal plane z 0 (placed about z 65), hanging down. Domed and stepped bedding planes, a
                wandering joint along Y with roots coming down it, short stalactites on its lips.
Tiling: every relief term is periodic over the 48-stud width (the ceiling over both axes), so slices meet without a
seam. Walls and haunches may be plain or mirrored in X in any order along a run. Ceiling slices may be mirrored in X
per column and in Y per row (all tiles in one column share their X mirror, all in one row share their Y mirror);
do not yaw them 90 degrees.
Roles and bake bases (CC0 Poly Haven, outputs/vesperhold/THIRD_PARTY.md):
  Rock   dark_rock, wet cave limestone, faint moss on ledge tops only
  Roots  bark_willow_02, pale roots grown in the dark (no collision)
Units studs, Z up. Pivots: wall and haunch at their base line's centre (x 0, y 0, z 0); ceiling at its nominal centre.
LOW is sampled from the same analytic surface as the HIGH (4x denser plus erosion detail), rows aligned to the beds
so every ledge is a crisp step in both. Colliders are boxes set behind each face (Terrain backs the shell anyway).
"""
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
from mathutils import Matrix, Quaternion, Vector  # noqa: E402

import bellwood_temple_hall as H  # noqa: E402
import titan_underhall_pillars as P  # noqa: E402  (Piece, T, rot, high)
import vesperhold_figures as FG  # noqa: E402
import vesperhold_gargoyles as G  # noqa: E402
from vesperhold_figures import log  # noqa: E402

ROOT = HERE.parents[2]
BUILDER = "tools/blender/landmarks/titan_underhall_shell.py (win, periodic analytic rock + Cycles bake)"
W = 48.0
TAU = 2 * math.pi
T = P.T
DENSE = 4  # HIGH sampling per LOW interval
EDGE = {"Rock": 0.6, "Roots": 0.25}  # the Rock HIGH is already sampled 4x; splitting it more bands the shading


def sst(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def per(x, terms):
    """Periodic over W: sum of a * cos(TAU * k * x / W + phase)."""
    return sum(a * math.cos(TAU * k * x / W + ph) for k, a, ph in terms)


def per2(x, y, terms):
    return sum(a * math.cos(TAU * (kx * x + ky * y) / W + ph) for kx, ky, a, ph in terms)


def beds(rng, s0, s1, thin=2.4, thick=4.8):
    """Bedding: boundaries from s0 up past s1. Hard limestone beds stand out and are cut by vertical joints into
    blocks, each block set back or forward on its own; thin shaly partings between them weather back."""
    out, s = [], s0
    while s < s1:
        if out and out[-1]["hard"] and rng.random() < 0.45:  # a shaly parting
            t, hard = rng.uniform(0.5, 1.1), False
            p, u = rng.uniform(-0.6, 0.0), 0.1
        else:
            hard = rng.random() < 0.55
            t = rng.uniform(thin, thick * 1.15) if hard else rng.uniform(thin * 0.7, thick * 0.8)
            p = rng.uniform(1.8, 2.8) if hard else rng.uniform(0.3, 1.1)
            u = rng.uniform(0.5, 0.85) if hard else rng.uniform(0.15, 0.35)
        n = rng.randint(3, 7)
        joints = sorted(rng.uniform(0, 48.0) for _ in range(n))
        off = [rng.uniform(-0.8, 0.8) * (1.0 if hard else 0.4) for _ in range(n)]
        slope = [rng.uniform(-0.09, 0.09) * (1.0 if hard else 0.3) for _ in range(n)]
        out.append({"b0": s, "b1": s + t, "p": p, "u": u, "hard": hard, "joints": joints, "off": off, "slope": slope,
                    "wav": [(rng.choice((2, 3, 4, 5)), rng.uniform(0.08, 0.3), rng.uniform(0, TAU)) for _ in range(2)]})
        s += t
    return out


def blocks(b, x):
    """A bed's block set-back at x (periodic over 48) and the groove of the joint nearest x."""
    u = (x + 24.0) % 48.0
    J, O = b["joints"], b["off"]
    n = len(J)
    if u < J[0]:
        i, lo, hi = n - 1, J[-1] - 48.0, J[0]
    else:
        i = max(k for k in range(n) if J[k] <= u)
        lo, hi = J[i], (J[i + 1] if i < n - 1 else J[0] + 48.0)
    d_lo, d_hi = u - lo, hi - u
    Sl = b["slope"]

    def face(k, du):  # block k's face: a plane turned a little off the wall line, du from its centre
        return O[k % n] + Sl[k % n] * du

    w = hi - lo
    v = face(i, u - (lo + w / 2))
    if d_lo < 0.4:  # worn arris: grows out of the block before, so the face is continuous at the joint
        j = (i - 1) % n
        lo_j = lo - ((J[i] - J[j]) % 48.0)
        v_prev = face(j, u - (lo_j + lo) / 2)
        v = v_prev + (v - v_prev) * sst(0.0, 0.4, d_lo)
    groove = max(0.0, 1.0 - min(d_lo, d_hi) / 0.28)  # a V-cut joint
    return v, groove


def bed_at(bl, s):
    for b in bl:
        if s < b["b1"]:
            return b, max(0.0, (s - b["b0"]) / (b["b1"] - b["b0"]))
    b = bl[-1]
    return b, 1.0


def strata(bl, x, s):
    b, f = bed_at(bl, s)
    shape = (1 - b["u"] * (1 - f) ** 5) * (1 - 0.18 * sst(0.9, 1.0, f))
    v, groove = blocks(b, x)
    return (b["p"] + v + per(x, b["wav"])) * shape - (0.7 if b["hard"] else 0.2) * groove


def bed_rows(bl, s0, s1, fr=(0.0, 0.07, 0.25, 0.5, 0.75, 0.9, 0.975)):
    rows = [b["b0"] + f * (b["b1"] - b["b0"]) for b in bl for f in fr]
    return sorted({round(s, 4) for s in rows if s0 <= s < s1} | {s0, s1})


def refine(vals, n):
    out = []
    for a, b in zip(vals, vals[1:]):
        out += [a + (b - a) * k / n for k in range(n)]
    return out + [vals[-1]]


def ogrid(mesh, grid, expect):
    """Open-surface grid, flipped as a whole if its area-weighted normal points away from `expect`."""
    faces = mesh.grid(grid, open_surface=True)
    acc = Vector()
    for f in faces:
        f.normal_update()
        acc += f.normal * f.calc_area()
    if acc.dot(expect) < 0:
        for f in faces:
            f.normal_flip()
    return faces


def plane_box(pc, pts, n, pct, depth=6.0, width=W, x0=0.0):
    """A box behind the surface points `pts` (k x 3), its front on the plane normal to n (into the hall) that leaves
    (100 - pct)% of the points in front of it."""
    n = Vector(n).normalized()
    ex = Vector((1, 0, 0))
    eh = ex.cross(n).normalized()
    a = np.asarray(pts)
    t = a @ np.array(n)
    hgt = a @ np.array(eh)
    front = float(np.percentile(t, pct))
    h0, h1 = float(hgt.min()), float(hgt.max())
    c = ex * x0 + n * (front - depth / 2) + eh * ((h0 + h1) / 2)
    M = Matrix(((ex.x, n.x, eh.x, c.x), (ex.y, n.y, eh.y, c.y), (ex.z, n.z, eh.z, c.z), (0, 0, 0, 1)))
    pc.collider("Box", (width, depth, h1 - h0), M)


# -- the wall ------------------------------------------------------------------------------------------------------
class Wall:
    NAME, ROLES, TOP, BASE = "Underhall_ShellWall", ("Rock",), 40.0, -3.0

    def __init__(self, rng):
        self.bl = beds(rng, self.BASE, self.TOP + 0.5)
        self.lobes = [(k, a, rng.uniform(0, TAU), rng.uniform(-0.1, 0.1)) for k, a in ((1, 0.45), (2, 0.3), (3, 0.2))]
        self.lmod = [(rng.uniform(0.1, 0.18), rng.uniform(0, TAU)) for _ in self.lobes]
        self.dip = [(1, 0.9, rng.uniform(0, TAU)), (2, 0.4, rng.uniform(0, TAU))]
        self.flutes = [(11, 0.3, rng.uniform(0, TAU)), (17, 0.2, rng.uniform(0, TAU))]

    def w(self, s):
        return sst(-1.0, 3.0, s) * (1 - sst(34.0, 39.0, s))

    def z_of(self, x, s):
        return s - per(x, self.dip) * self.w(s)

    def depth(self, x, s):
        z = self.z_of(x, s)
        lobe = sum(a * math.cos(TAU * k * x / W + ph + g * z) * (0.7 + 0.3 * math.sin(z * m + q))
                   for (k, a, ph, g), (m, q) in zip(self.lobes, self.lmod))
        flute = -sum(a * max(0.0, math.cos(TAU * k * x / W + ph)) ** 8 for k, a, ph in self.flutes)
        flute *= 0.5 + 0.5 * sst(3.0, 10.0, z)
        notch = -1.2 * math.exp(-((z - 1.6) / 0.8) ** 2)
        d = 2.8 + lobe + strata(self.bl, x, s) + flute + notch + 0.025 * z
        d = max(0.15, d)
        t = sst(35.0, 40.0, z)
        return d * (1 - t) + 0.6 * t

    def build(self, pc, dens):
        rows = bed_rows(self.bl, self.BASE, self.TOP)
        rows = refine(rows, dens) if dens > 1 else rows
        nx = 56 * dens
        xs = [-W / 2 + W * j / nx for j in range(nx + 1)]
        grid = [[Vector((x, -self.depth(x, s), self.z_of(x, s))) for x in xs] for s in rows]
        grid.append([Vector((x, 1.0, self.TOP + 0.3)) for x in xs])  # the top leans back into the rock
        ogrid(pc.m("Rock"), grid, Vector((0, -1, 0)))
        if dens == 1:
            pts = np.array([[v.x, v.y, v.z] for r in grid[:-1] for v in r])
            low = [b for b in self.bl if b["b0"] < 14.0]
            for b in low:
                sel = pts[(pts[:, 2] >= max(b["b0"], self.BASE)) & (pts[:, 2] < b["b1"])]
                if len(sel) > 20:
                    plane_box(pc, sel, (0, -1, 0), 65)
            sel = pts[pts[:, 2] >= low[-1]["b1"]]
            plane_box(pc, sel, (0, -1, 0), 50)

    def views(self, lo, hi):
        return {"views": (("front", 0.0), ("q34", -40.0), ("raking", 62.0)), "ez": 5.0, "res": (1400, 1200),
                "close": (-20.0, (-9.0, -9.0, -3.0), (9.0, 1.0, 11.0), 4.0)}


# -- the haunch ----------------------------------------------------------------------------------------------------
class Haunch:
    NAME, ROLES = "Underhall_ShellHaunch", ("Rock",)
    A, B, BASE, EXT = 22.0, 27.0, -2.5, 3.0

    def __init__(self, rng):
        self.bl = beds(rng, self.BASE - 0.5, self.B + 1.0, 2.2, 4.4)
        self.lobes = [(k, a, rng.uniform(0, TAU), rng.uniform(-0.08, 0.08)) for k, a in ((1, 1.2), (2, 0.8), (3, 0.45))]
        self.pockets = [(2, rng.uniform(0, TAU)), (5, rng.uniform(0, TAU))]
        self.flutes = [(13, 0.45, rng.uniform(0, TAU))]
        # the base profile: vertical from BASE to 0, the quarter ellipse, then EXT studs level under the roof
        prof = [(0.0, self.BASE + (0 - self.BASE) * k / 40, 0.0, -1.0, 0.0) for k in range(40)]
        for k in range(1201):
            th = (math.pi / 2) * k / 1200
            y, z = -self.A + self.A * math.cos(th), self.B * math.sin(th)
            ny, nz = -math.cos(th) / self.A, -math.sin(th) / self.B
            ln = math.hypot(ny, nz)
            prof.append((y, z, 0.0, ny / ln, nz / ln))
        for k in range(1, 41):
            prof.append((-self.A - self.EXT * k / 40, self.B, 0.0, 0.0, -1.0))
        L = 0.0
        for i in range(1, len(prof)):
            L += math.hypot(prof[i][0] - prof[i - 1][0], prof[i][1] - prof[i - 1][1])
            prof[i] = (prof[i][0], prof[i][1], L) + prof[i][3:]
        self.prof = np.array(prof)
        self.L = L

    def at(self, a):
        p = self.prof
        y = np.interp(a, p[:, 2], p[:, 0])
        z = np.interp(a, p[:, 2], p[:, 1])
        ny = np.interp(a, p[:, 2], p[:, 3])
        nz = np.interp(a, p[:, 2], p[:, 4])
        ln = math.hypot(ny, nz)
        return float(y), float(z), float(ny / ln), float(nz / ln)

    def arc_of_z(self, z):
        p = self.prof
        k = int(np.searchsorted(p[:, 1][:1281], z))  # z rises monotonically until the level run
        k = min(max(k, 1), 1279)
        z0, z1 = p[k - 1, 1], p[k, 1]
        t = 0.0 if z1 == z0 else (z - z0) / (z1 - z0)
        return float(p[k - 1, 2] + t * (p[k, 2] - p[k - 1, 2]))

    def depth(self, x, a):
        y, z, ny, nz = self.at(a)
        steep = abs(ny)
        lobe = sum(am * math.cos(TAU * k * x / W + ph + g * a) for k, am, ph, g in self.lobes)
        pocket = -sum(1.4 / (i + 1) * max(0.0, math.cos(TAU * k * x / W + ph + 0.08 * a)) ** 3
                      for i, (k, ph) in enumerate(self.pockets))
        flute = -sum(am * max(0.0, math.cos(TAU * k * x / W + ph)) ** 8 for k, am, ph in self.flutes)
        d = 1.8 + lobe + strata(self.bl, x, z) * (0.4 + 0.6 * steep) + pocket * (1 - steep) + flute * steep
        d = max(d, 1.2 * (1 - sst(3.0, 6.0, z)))  # stand proud of the wall's leaning top
        e = sst(self.L - 4.0, self.L, a)
        return d * (1 - e) - 0.5 * e

    def build(self, pc, dens):
        n = int(self.L / 0.55)
        arcs = {round(self.L * k / n, 4) for k in range(n + 1)}
        for b in self.bl:
            for z in (b["b0"] - 0.04, b["b0"] + 0.04):
                if self.BASE < z < self.B - 0.05:
                    arcs.add(round(self.arc_of_z(z), 4))
        arcs = sorted(arcs)
        keep = [arcs[0]]
        for a in arcs[1:]:
            if a - keep[-1] > 0.03:
                keep.append(a)
        rows = refine(keep, dens) if dens > 1 else keep
        nx = 56 * dens
        xs = [-W / 2 + W * j / nx for j in range(nx + 1)]
        grid = [[Vector((0.0, 0.6, self.BASE - 0.1)) + Vector((x, 0, 0)) for x in xs]]  # the underside lip
        for a in rows:
            y, z, ny, nz = self.at(a)
            row = []
            for x in xs:
                d = self.depth(x, a)
                row.append(Vector((x, y + ny * d, z + nz * d)))
            grid.append(row)
        ogrid(pc.m("Rock"), grid, Vector((0, -1, -1)))
        if dens == 1:
            for a0, a1 in ((0.0, 13.0), (13.0, 30.0), (30.0, self.L)):
                sel = [v for r, a in zip(grid[1:], rows) if a0 <= a <= a1 for v in r]
                pts = np.array([[v.x, v.y, v.z] for v in sel])
                am = (a0 + a1) / 2
                _, _, ny, nz = self.at(am)
                plane_box(pc, pts, (0, ny, nz), 65)

    def views(self, lo, hi):
        return {"views": (("front", 0.0), ("q34", -40.0), ("side", 88.0)), "ez": 5.0, "res": (1400, 1200),
                "close": (-25.0, (-10.0, -24.0, -3.0), (10.0, 1.0, 12.0), 3.0)}


# -- the ceiling ---------------------------------------------------------------------------------------------------
class Ceiling:
    NAME, ROLES = "Underhall_ShellCeiling", ("Rock", "Roots")

    def __init__(self, rng):
        self.rng_seed = rng.random()
        self.domes = [(kx, ky, a, rng.uniform(0, TAU)) for kx, ky, a in
                      ((1, 0, 0.9), (0, 1, 0.8), (1, 1, 0.6), (1, -1, 0.5), (2, 1, 0.35), (1, 2, 0.35), (2, -1, 0.3),
                       (3, 2, 0.15))]
        self.lumps = [(kx, ky, rng.uniform(0.08, 0.16), rng.uniform(0, TAU)) for kx, ky in
                      ((4, 1), (1, 4), (3, -3), (5, 2), (2, -5))]
        self.xf_t = [(1, 2.2, rng.uniform(0, TAU)), (2, 0.8, rng.uniform(0, TAU))]
        self.wf_t = [(3, 0.35, rng.uniform(0, TAU))]

    def xf(self, y):
        return 6.0 + per(y, self.xf_t)

    def wf(self, y):
        return 1.15 + per(y, self.wf_t)

    def hang(self, x, y):
        D = per2(x, y, self.domes)
        v = (D + 3.0) / 1.4
        stair = 1.2 * (math.floor(v) + sst(0.85, 1.0, v - math.floor(v)))
        h = 0.5 + stair + 0.5 * D + 3.0 * per2(x, y, self.lumps)
        h = 0.5 * (h + 0.4 + math.sqrt((h - 0.4) ** 2 + 0.09))  # a smooth floor at 0.4: the haunch tucks in above
        u = (x - self.xf(y)) / self.wf(y)
        h -= 3.0 * math.exp(-u * u)  # the joint opens up into the rock
        h += 0.5 * math.exp(-((abs(u) - 1.6) / 0.7) ** 2)  # its lips, pushed down by the roots
        return h

    def columns(self, y, n):
        """X samples for row y, denser across the joint; periodic in y, so opposite edges match."""
        xs = np.linspace(-W / 2, W / 2, 2001)
        rho = 1.0 + 2.0 * np.exp(-((xs - self.xf(y)) / 2.2) ** 2)
        cdf = np.concatenate([[0.0], np.cumsum((rho[1:] + rho[:-1]) / 2 * np.diff(xs))])
        cdf /= cdf[-1]
        return np.interp(np.linspace(0, 1, n + 1), cdf, xs).tolist()

    def build(self, pc, dens):
        n = 56 * dens
        ys = [-W / 2 + W * i / n for i in range(n + 1)]
        grid = [[Vector((x, y, -self.hang(x, y))) for x in self.columns(y, n)] for y in ys]
        ogrid(pc.m("Rock"), grid, Vector((0, 0, -1)))
        rng = random.Random(self.rng_seed)
        self.stalactites(pc, rng)
        self.roots(pc, rng)
        if dens == 1:
            pts = np.array([[v.x, v.y, v.z] for r in grid for v in r])
            plane_box(pc, pts, (0, 0, -1), 40)

    def stalactites(self, pc, rng):
        s = pc.m("Rock")
        spots = []
        for _ in range(9):
            y = rng.uniform(-18, 18)
            spots.append((self.xf(y) + rng.choice((-1, 1)) * 1.6 * self.wf(y), y))
        for _ in range(6):
            spots.append((rng.uniform(-19, 19), rng.uniform(-19, 19)))
        for x, y in spots:
            L, r0 = rng.uniform(1.2, 4.0), rng.uniform(0.25, 0.55)
            prof = [(r0 * 1.5, 0.5), (r0, 0.0), (r0 * 0.7, -0.3 * L), (r0 * 0.4, -0.65 * L), (r0 * 0.15, -0.92 * L),
                    (0.03, -L)]
            s.lathe(prof, 7, T(x, y, -self.hang(x, y) + 0.4), phase=rng.uniform(0, 1))

    def roots(self, pc, rng):
        s = pc.m("Roots")
        oct_ = [(math.cos(TAU * k / 8), math.sin(TAU * k / 8)) for k in range(8)]
        up = Vector((1, 0, 0))
        for i in range(6):
            y0 = -16.0 + 32.0 * (i + rng.uniform(0.1, 0.9)) / 6
            dirn = rng.choice((-1, 1))
            path = []
            for k in range(4):  # it crawls along the joint before it drops
                y = y0 + dirn * 1.2 * k
                path.append(Vector((self.xf(y) + rng.uniform(-0.2, 0.2), y, -self.hang(self.xf(y), y) + 0.9 - 0.25 * k)))
            L = rng.uniform(6.0, 19.0)
            top = path[-1]
            sw, ph = rng.uniform(1.2, 2.6), rng.uniform(0, TAU)
            for k in range(1, 15):
                t = k / 14
                path.append(top + Vector((sw * math.sin(ph + 2.6 * t) * t, 0.5 * dirn * t + 0.3 * math.sin(ph * 2 + 4 * t),
                                          -L * t ** 1.08)))
            r0 = rng.uniform(0.4, 0.75)
            scales = [1.0] * 4 + [1.0 - 0.9 * (k / 14) ** 0.8 for k in range(1, 15)]
            s.sweep([(r0 * c, r0 * q) for c, q in oct_], path, up=up, scales=scales)
            for _ in range(rng.choice((1, 2, 2, 3))):  # tendrils
                k0 = rng.randint(6, 11)
                p0 = path[k0]
                ang = rng.uniform(0, TAU)
                ln = rng.uniform(2.0, 5.5)
                sub = [p0 + Vector((math.cos(ang) * ln * (j / 7) ** 0.7, math.sin(ang) * ln * (j / 7) ** 0.7, -ln * j / 7))
                       for j in range(8)]
                rb = r0 * scales[k0] * 0.45
                s.sweep([(rb * c, rb * q) for c, q in oct_], sub, up=up, scales=[1.0 - 0.85 * j / 7 for j in range(8)])

    def views(self, lo, hi):
        return {"views": (("under", 0.0), ("q34", -40.0), ("along", 90.0)), "ez": 3.0, "res": (1400, 1200),
                "close": (-30.0, (-2.0, -12.0, 0.0), (14.0, 12.0, 20.0), 3.0)}


PIECES = {"wall": Wall, "haunch": Haunch, "ceiling": Ceiling}
# Roblox cannot mirror a MeshPart, so each mirror state ships as its own mesh on the same maps (tools/assets/
# underhall_shell_layout.py picks them). MXY is a half turn, kept as a variant so the layout's grid rule stays simple.
MIRRORS = {"Underhall_ShellWall": (("M", -1, 1),), "Underhall_ShellHaunch": (("M", -1, 1),),
           "Underhall_ShellCeiling": (("MX", -1, 1), ("MY", 1, -1), ("MXY", -1, -1))}


def export_mirrors(name, entry, out):
    """Mirrored copies of the exported LOW subs about the pivot's local X and/or Y, same UVs and maps; winding is
    reversed when the mirror flips handedness. Returns manifest entries keyed by variant name."""
    import vesp_bake as VB
    subs = [bpy.data.objects[n] for n in entry["sub_meshes"]]
    found = {}
    for tag, sx, sy in MIRRORS.get(name, ()):
        vname = f"{name}_{tag}"
        objs = []
        for o in subs:
            me = o.data.copy()
            me.name = o.data.name.replace(name, vname)
            bm = bmesh.new()
            bm.from_mesh(me)
            for v in bm.verts:
                v.co.x *= sx
                v.co.y *= sy
            if sx * sy < 0:
                bmesh.ops.reverse_faces(bm, faces=list(bm.faces))
            bm.to_mesh(me)
            bm.free()
            ob = bpy.data.objects.new(o.name.replace(name, vname), me)
            bpy.context.scene.collection.objects.link(ob)
            objs.append(ob)
        glb = out / f"{vname}.glb"
        G.export_glb(objs, glb)
        Mm = Matrix.Diagonal((sx, sy, 1.0))
        cols = []
        for c in entry.get("colliders", []):
            q = Quaternion(c["quat_wxyz"]).to_matrix()
            q2 = (Mm @ q @ Mm).to_quaternion()
            x, y, z = c["position"]
            cols.append({"shape": c["shape"], "size": c["size"], "position": [round(sx * x, 2), round(sy * y, 2), z],
                         "quat_wxyz": [round(v, 4) for v in q2]})
        lo, hi = FG.bbox(objs)
        e = dict(entry)
        e.update({"file": glb.name, "sub_meshes": {ob.name: VB.tris(ob) for ob in objs}, "colliders": cols,
                  "bbox_min": [round(float(v), 2) for v in lo], "bbox_max": [round(float(v), 2) for v in hi],
                  "mirror_of": name, "mirror": tag})
        log(f"{vname}: exported {glb.name} {glb.stat().st_size / 1e6:.1f} MB")
        found[vname] = e
    return found


def rockface(obj, seed):
    """Fine bedding laminae on the steep faces, cut along the normals."""
    co, nr = G._co_nr(obj)
    steep = 1.0 - np.abs(nr[:, 2])
    lam = -0.045 * np.abs(np.sin(np.pi * (co[:, 2] + 0.3 * FG.fbm(co * 0.2, 2, seed)) / 0.42)) ** 3
    d = lam * steep
    obj.data.vertices.foreach_set("co", (co + nr * d[:, None]).astype(np.float32).ravel())
    obj.data.update()


def make(cls, dens):
    rng = random.Random("underhall-shell-" + cls.NAME)
    piece = cls(rng)
    pc = P.Piece(cls.NAME + ("" if dens == 1 else "_D"), cls.ROLES)
    piece.build(pc, dens)
    H.NAME, H.ROLES = pc.name, cls.ROLES
    return piece, pc, H.objects(pc)


def probe(name, lows):
    """Facing check: share of LOW face area facing into the hall."""
    expect = {"Underhall_ShellWall": Vector((0, -1, 0)), "Underhall_ShellHaunch": Vector((0, -1, -1)).normalized(),
              "Underhall_ShellCeiling": Vector((0, 0, -1))}[name]
    me = lows["Rock"].data
    a_in = a_all = 0.0
    for f in me.polygons:
        a_all += f.area
        if f.normal.dot(expect) > 0:
            a_in += f.area
    share = a_in / max(a_all, 1e-9)
    log(f"{name}: {share:.1%} of Rock area faces into the hall")
    if share < 0.75:
        raise SystemExit(f"{name}: Rock faces away from the hall ({share:.1%})")


def render(name, objs, rdir, tag, rkw, flip):
    """Ceilings are shown turned over (underside up): the review cameras are level."""
    if flip:
        for o in objs:
            o.rotation_euler.x += math.pi
            o.location.z += 3.0
        bpy.context.view_layer.update()
    try:
        return G.render_set(name, objs, rdir, tag, **rkw)
    finally:
        if flip:
            for o in objs:
                o.rotation_euler.x -= math.pi
                o.location.z -= 3.0
            bpy.context.view_layer.update()


def run(key, out, mode):
    cls = PIECES[key]
    rdir = out / "renders"
    bpy.ops.wm.read_factory_settings(use_empty=True)
    t = time.time()
    piece, pc, lows = make(cls, 1)
    log(f"{cls.NAME} LOW " + " ".join(f"{r}={sum(len(p.vertices) - 2 for p in o.data.polygons)}" for r, o in lows.items())
        + f"  colliders={len(pc.colliders)}  {time.time() - t:.1f}s")
    probe(cls.NAME, lows)
    if mode == "probe":
        return []
    _, _, dense = make(cls, DENSE)
    highs = {}
    for i, role in enumerate(cls.ROLES):
        P.MAX_EDGE = EDGE[role]
        highs[role] = P.high(dense[role], 61 + 7 * i, (), (), stone=role == "Rock")
        if role == "Rock":
            rockface(highs[role], 5 + i)
        bpy.data.meshes.remove(dense[role].data)
        log(f"HIGH {role} {sum(len(p.vertices) - 2 for p in highs[role].data.polygons)} tris  {time.time() - t:.1f}s")
    lo_b, hi_b = FG.bbox(list(lows.values()))
    rkw = piece.views(lo_b, hi_b)
    flip = cls is Ceiling
    if mode == "clay":
        cm = G.clay_mat()
        for o in lows.values():
            o.hide_render = True
        for h in highs.values():
            h.data.materials.append(cm)
        return render(cls.NAME, list(highs.values()), rdir, "clay", rkw, flip)
    import vesp_bake as VB
    srcs = {"Rock": (H.src("dark_rock", "cave limestone"), 9.0), "Roots": (H.src("bark_willow_02", "roots"), 3.0)}
    for role in cls.ROLES:
        srcmap, tl = srcs[role]
        highs[role].data.materials.append(VB.hi_material(f"Hi_UHSh{role}", srcmap, tile=tl))
        VB.unwrap(lows[role])
    moss = (0.25, 0.32, 0.12)
    looks = {
        "Rock": VB.Look(base=0.2, grime=0.5, edge=0.25, sat=0.15, stone_tint=(0.84, 0.92, 1.0), moss=0.35, moss_open=0.5,
                        moss_col=moss, lichen=0.1, cavity=0.9, rough_base=0.82, wet_gloss=0.4, streak_dark=0.3),
        "Roots": VB.Look(base=0.32, grime=0.35, edge=0.15, sat=0.4, stone_tint=(0.78, 0.66, 0.52), moss=0.2,
                         moss_open=0.6, moss_col=moss, cavity=0.6, rough_base=0.88),
    }
    looks = {r: looks[r] for r in cls.ROLES}
    rays = {"Rock": (0.5, 1.0), "Roots": (0.3, 0.6)}
    looks_rays = {r: rays[r] for r in cls.ROLES}
    orig = G.render_set
    if flip:
        G.render_set = lambda n, objs, rd, tag, **kw: (setattr(G, "render_set", orig), render(n, objs, rd, tag, kw, True))[1]
    try:
        files, entry = G.finish(cls.NAME, "TitanUnderhall", lows, highs, out, looks, looks_rays,
                                "Poly Haven dark_rock" + (", bark_willow_02" if "Roots" in cls.ROLES else "") + " (CC0)",
                                extra={"collision": {"Rock": "Primitives"}, "colliders": pc.colliders,
                                       "pivot": {"Underhall_ShellWall": "base line centre, z 0 = hall floor; face -Y",
                                                 "Underhall_ShellHaunch": "base line centre; place at z 38 on the wall line",
                                                 "Underhall_ShellCeiling": "nominal plane centre; place at about z 65"}[cls.NAME],
                                       "tiling": "periodic over 48 studs; see the script's docstring for the mirror rules"},
                                builder=BUILDER, render_kw=rkw)
    finally:
        G.render_set = orig
    entries = {cls.NAME: entry}
    entries.update(export_mirrors(cls.NAME, entry, out))
    G.merge_manifest(out, entries, "Titan Underhall kit")
    return files


def main():
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = Path(a[0] if a else ROOT / "assets/source/landmarks/titan_underhall_kit").resolve()
    (out / "renders").mkdir(parents=True, exist_ok=True)
    mode = os.environ.get("UHSH_MODE", "clay")
    keys = [k.strip() for k in os.environ.get("UHSH_PIECE", "wall,haunch,ceiling").split(",") if k.strip()]
    rows = [run(k, out, mode) for k in keys]
    if mode == "probe":
        return
    dst = out / "renders" / f"Underhall_Shell_{'_'.join(keys)}_{mode}_sheet.jpg"
    FG.sheet(rows, dst)
    log("sheet", dst)


if __name__ == "__main__":
    main()
