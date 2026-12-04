"""Titan Underhall kit: the sinkhole lip with its root mass (outputs/boss-integration-2026-12-03/titan-underhall/BRIEF.md).

  blender -b --python-exit-code 1 -P tools/blender/landmarks/titan_underhall_lip.py -- [out_dir]
  default out_dir: assets/source/landmarks/titan_underhall_kit     env: UHL_MODE=probe|clay|bake

The roof of the Underhall gave way under the Bellwood and left a shaft about 44 across; light and roots come down it,
people do not. One ring of rock, revolved round the shaft's axis:
  underside  the cave roof round the hole, from r 44 at z 63.5 (just under the ceiling slices) rising to the lip
  lip        a thin overhanging slab at z 73-77 where the last beds broke off, undercut on the cave side
  throat     bedded limestone up to the forest floor, ragged in plan (the collapse took whole blocks), ledged
  rim        the forest floor's broken edge at z 92-92.6, out to r 32, scalloped where blocks fell in
  roots      Bellwood roots lying on the forest floor pour over the rim, grip down the throat and hang free into
             the hall; tendrils off them (the Titan's antlers tangle in these over the dais)
Roles and bake bases (CC0 Poly Haven, outputs/vesperhold/THIRD_PARTY.md):
  Rock   dark_rock, wet cave limestone, moss on the rim and the upper ledges
  Roots  bark_willow_02, pale where they hang in the dark                    (no collision)
Units studs, Z up. Pivot: the shaft's axis at hall-floor level (z 0), so the piece goes in at the oculus centre with
no height offset. Placement leaves out any ceiling slice that reaches inside r 24 of the axis and lets the flare
overlap the rest; it also needs an invisible barrier over the opening at the forest floor (manifest "barrier").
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
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import bellwood_temple_hall as H  # noqa: E402
import titan_underhall_pillars as P  # noqa: E402
import titan_underhall_shell as S  # noqa: E402  (sst, beds, strata, refine, rockface)
import vesperhold_figures as FG  # noqa: E402
import vesperhold_gargoyles as G  # noqa: E402
from vesperhold_figures import log  # noqa: E402

ROOT = HERE.parents[2]
BUILDER = "tools/blender/landmarks/titan_underhall_lip.py (win, revolved analytic rock + swept roots + Cycles bake)"
NAME = "Underhall_SinkholeLip"
ROLES = ("Rock", "Roots")
TAU = 2 * math.pi
NTH, DENSE = 56, 4
EDGE = {"Rock": 0.6, "Roots": 0.25}  # the Rock HIGH is already sampled 4x; splitting it more bands the shading
# (r, z) along the ring's section, from the outer underside, in over the lip, up the throat, out over the rim
SECTION = [(44.0, 63.5), (38.0, 65.0), (32.0, 67.0), (27.0, 69.5), (24.0, 71.6), (22.0, 72.6), (20.2, 73.3),
           (19.4, 74.0), (19.6, 74.8), (20.8, 75.5), (21.4, 76.6), (21.0, 78.5), (20.6, 82.0), (20.7, 86.0),
           (21.1, 89.5), (22.2, 91.4), (24.0, 92.2), (28.0, 92.5), (32.0, 92.6)]


class Lip:
    def __init__(self, rng):
        self.bl = S.beds(rng, 62.0, 95.0, 2.2, 4.2)
        self.plan = [(k, a, rng.uniform(0, TAU), rng.uniform(-0.06, 0.06))
                     for k, a in ((2, 2.6), (3, 2.0), (4, 1.4), (5, 1.0), (7, 0.6))]
        self.bays = [(rng.uniform(0, TAU), rng.uniform(0.25, 0.45), rng.uniform(3.0, 5.0)) for _ in range(3)]
        self.rag = [(5, 1.2, rng.uniform(0, TAU)), (11, 0.7, rng.uniform(0, TAU)), (19, 0.35, rng.uniform(0, TAU))]
        self.domes = [(k, a, rng.uniform(0, TAU), rng.uniform(-0.25, 0.25)) for k, a in ((4, 1.3), (7, 0.9), (12, 0.5))]
        self.cluster = rng.uniform(0, TAU)
        self.scal = [(5, rng.uniform(0, TAU)), (8, rng.uniform(0, TAU))]
        self.lumps = [(k, rng.uniform(0.3, 0.7), rng.uniform(0, TAU), rng.uniform(0.08, 0.2)) for k in (3, 5, 9)]
        self.flutes = [(23, 0.4, rng.uniform(0, TAU)), (37, 0.25, rng.uniform(0, TAU))]
        self.root_seed = rng.random()
        sec = []  # dense resample of SECTION by arc length
        for (r0, z0), (r1, z1) in zip(SECTION, SECTION[1:]):
            n = max(2, int(math.hypot(r1 - r0, z1 - z0) * 20))
            for k in range(n):
                t = k / n
                sec.append((r0 + (r1 - r0) * t, z0 + (z1 - z0) * t))
        sec.append(SECTION[-1])
        a = [0.0]
        for i in range(1, len(sec)):
            a.append(a[-1] + math.hypot(sec[i][0] - sec[i - 1][0], sec[i][1] - sec[i - 1][1]))
        self.sec, self.arc = np.array(sec), np.array(a)
        self.L = a[-1]
        k = 25  # void-side normal (-dz, dr), smoothed over about a stud so the section's corners do not crease the relief
        ker = np.ones(k) / k
        dr = np.convolve(np.pad(np.gradient(self.sec[:, 0]), k, mode="edge"), ker, "same")[k:-k]
        dz = np.convolve(np.pad(np.gradient(self.sec[:, 1]), k, mode="edge"), ker, "same")[k:-k]
        ln = np.hypot(dr, dz)
        self.nr, self.nz = -dz / ln, dr / ln

    def at(self, a):
        return tuple(float(np.interp(a, self.arc, c)) for c in (self.sec[:, 0], self.sec[:, 1], self.nr, self.nz))

    def plan_shift(self, th, z):
        return sum(am * math.cos(k * th + ph + w * z) for k, am, ph, w in self.plan)

    def depth(self, th, a, r, z, nr):
        """Relief along the void-side normal (positive = into the void)."""
        x = th * 48.0 / TAU
        steep = abs(nr)
        d = S.strata(self.bl, x, z) * (0.35 + 0.65 * steep)
        d += sum(am * math.cos(k * th + ph + g * r) for k, am, ph, g in self.domes) * (1 - steep)  # roof domes
        for tb, hw, dep in self.bays:  # where whole stacks of blocks fell
            dt = abs((th - tb + math.pi) % TAU - math.pi)
            d -= dep * S.sst(hw, hw * 0.55, dt) * S.sst(75.5, 78.5, z) * (1 - S.sst(90.0, 92.4, z))
        d += sum(am * (abs(math.sin(k * th + ph)) ** 0.5 - 0.6) for k, am, ph in self.rag)             * math.exp(-((z - 74.0) / 1.2) ** 2)  # the broken lip edge
        d -= sum(2.4 / (i + 1) * max(0.0, math.cos(k * th + ph)) ** 4 for i, (k, ph) in enumerate(self.scal)) \
            * S.sst(84.0, 91.0, z) * (1 - S.sst(26.0, 31.0, r))  # blocks fallen out of the rim
        d += sum(am * math.cos(k * th + ph + g * a) for k, am, ph, g in self.lumps)
        d -= sum(am * max(0.0, math.cos(k * th + ph)) ** 8 for k, am, ph in self.flutes) * steep
        return d * (1 - S.sst(40.0, 44.0, r))  # the outer edge stays plain, under the ceiling slices

    def point(self, th, a):
        r, z, nr, nz = self.at(a)
        r += self.plan_shift(th, z) * (1 - S.sst(32.0, 42.0, r))
        d = self.depth(th, a, r, z, nr)
        rr, zz = r + nr * d, z + nz * d
        return Vector((rr * math.cos(th), rr * math.sin(th), zz))

    def rows(self):
        n = int(self.L / 0.9)
        arcs = {round(self.L * k / n, 4) for k in range(n + 1)}
        zs, aa = self.sec[:, 1], self.arc  # z rises all the way along the section
        for b in self.bl:  # a row each side of every bed boundary on the throat, so the ledges are crisp
            for z in (b["b0"] - 0.04, b["b0"] + 0.04):
                if zs.min() < z < zs.max():
                    arcs.add(round(float(np.interp(z, zs, aa)), 4))
        arcs = sorted(arcs)
        keep = [arcs[0]]
        for v in arcs[1:]:
            if v - keep[-1] > 0.03:
                keep.append(v)
        return keep

    def build(self, pc, dens):
        rows = self.rows()
        rows = S.refine(rows, dens) if dens > 1 else rows
        nth = NTH * dens
        ths = [TAU * j / nth for j in range(nth)]
        grid = [[self.point(th, a) for th in ths] for a in rows]
        faces = pc.m("Rock").grid(grid, wrap=True, open_surface=True)
        acc = Vector()
        for f in faces:
            f.normal_update()
            acc += f.normal * f.calc_area()
        if acc.z > 0:  # the broad underside dominates: it must face down
            for f in faces:
                f.normal_flip()
        self.throat = [(float(a), self.at(float(a))) for a in self.arc[::10] if 73.0 <= self.at(float(a))[1] <= 92.0]
        self.roots(pc, random.Random(self.root_seed))
        if dens == 1:
            self.colliders(pc, grid)

    def wall_at(self, th, z):
        """The throat surface at height z and its void-side normal."""
        a = min(self.throat, key=lambda e: abs(e[1][1] - z))[0]
        p = self.point(th, a)
        _, _, nr, nz = self.at(a)
        return p, Vector((nr * math.cos(th), nr * math.sin(th), nz))

    def roots(self, pc, rng):
        s = pc.m("Roots")
        oct_ = [(math.cos(TAU * k / 8), math.sin(TAU * k / 8)) for k in range(8)]
        hexa = [(math.cos(TAU * k / 6), math.sin(TAU * k / 6)) for k in range(6)]
        ths = [self.cluster + rng.uniform(-0.55, 0.55) for _ in range(5)] + [rng.uniform(0, TAU) for _ in range(2)]
        rim = [float(a) for a in self.arc if 22.5 <= self.at(float(a))[0] and self.at(float(a))[1] > 91.0][::20]
        for th in ths:
            tang = Vector((-math.sin(th), math.cos(th), 0))
            r0 = rng.uniform(0.8, 1.35)
            mw, mp = rng.uniform(0.6, 1.4), rng.uniform(0, TAU)
            path = []
            for k, zr in enumerate((90.8, 92.0, 92.6)):  # rising out of the forest floor (Terrain)
                rr = 40.0 - 3.0 * k
                path.append(Vector((rr * math.cos(th), rr * math.sin(th), zr + 0.1 * r0)) + tang * (mw * math.sin(mp + k)))
            for k, a in enumerate(reversed(rim)):  # over the rock rim to its edge
                q = self.point(th, a)
                path.append(q + Vector((0, 0, r0 * 0.6)) + tang * (mw * math.sin(mp + 3 + k)))
            for z in (91.0, 88.0, 84.5, 81.0, 78.0, 75.6):  # gripping down the throat
                p, n = self.wall_at(th, z)
                path.append(p + n * (r0 * 0.85))
            p, n = self.wall_at(th, 74.0)
            top = p + n * (r0 + 0.6) + Vector((0, 0, -1.0))
            L = rng.uniform(14.0, 30.0)
            sw, ph = rng.uniform(0.5, 1.4), rng.uniform(0, TAU)
            for k in range(1, 13):  # hanging free into the hall
                t = k / 12
                path.append(top + n * (1.5 * t) + tang * (sw * math.sin(ph + 2.4 * t) * t) + Vector((0, 0, -L * t ** 1.1)))
            m0 = len(path) - 12
            scales = [1.0 - 0.15 * k / m0 for k in range(m0)] + [0.85 - 0.77 * (k / 12) ** 0.8 for k in range(1, 13)]
            s.sweep([(r0 * c, r0 * q) for c, q in oct_], path, up=tang, scales=scales)
            for _ in range(2):  # tendrils off the hanging part
                k0 = rng.randint(len(path) - 11, len(path) - 5)
                p0 = path[k0]
                ang = rng.uniform(0, TAU)
                ln = rng.uniform(3.0, 7.0)
                sub = [p0 + Vector((math.cos(ang) * ln * (j / 6) ** 0.7, math.sin(ang) * ln * (j / 6) ** 0.7, -ln * j / 6))
                       for j in range(7)]
                rb = r0 * scales[k0] * 0.45
                s.sweep([(rb * c, rb * q) for c, q in hexa], sub, up=tang, scales=[1.0 - 0.85 * j / 6 for j in range(7)])
        for _ in range(6):  # short grippers between the mains, ending on the throat wall
            th = rng.uniform(0, TAU)
            tang = Vector((-math.sin(th), math.cos(th), 0))
            r0 = rng.uniform(0.3, 0.55)
            path = [self.point(th, a) + Vector((0, 0, r0 * 0.6)) for a in reversed(rim[::2])]
            for z in (91.0, 88.5, 85.0, 81.0, 78.0):
                p, n = self.wall_at(th, z)
                path.append(p + n * (r0 * 0.8))
            m = len(path)
            s.sweep([(r0 * c, r0 * q) for c, q in hexa], path, up=tang, scales=[1.0 - 0.8 * k / (m - 1) for k in range(m)])

    def colliders(self, pc, grid):
        """Twelve boxes round the throat (Titan debris, thrown players), front at the 65th percentile."""
        pts = np.array([[v.x, v.y, v.z] for r_ in grid for v in r_ if 74.0 < v.z < 92.0])
        th = np.arctan2(pts[:, 1], pts[:, 0]) % TAU
        for k in range(12):
            t0 = TAU * k / 12
            sel = pts[(th >= t0) & (th < t0 + TAU / 12)]
            c = t0 + TAU / 24
            n = Vector((-math.cos(c), -math.sin(c), 0))
            ex = Vector((-math.sin(c), math.cos(c), 0))
            eh = ex.cross(n)
            front = float(np.percentile(sel @ np.array(n), 65))
            z0, z1 = float(sel[:, 2].min()), float(sel[:, 2].max())
            ctr = n * (front - 3.0) + Vector((0, 0, (z0 + z1) / 2))
            M = Matrix(((ex.x, n.x, eh.x, ctr.x), (ex.y, n.y, eh.y, ctr.y), (ex.z, n.z, eh.z, ctr.z), (0, 0, 0, 1)))
            pc.collider("Box", (TAU * 23.0 / 12 + 1.5, 6.0, z1 - z0), M)


def make(dens):
    lip = Lip(random.Random("underhall-sinkhole-lip"))
    pc = P.Piece(NAME + ("" if dens == 1 else "_D"), ROLES)
    lip.build(pc, dens)
    H.NAME, H.ROLES = pc.name, ROLES
    return lip, pc, H.objects(pc)


def probe(lows):
    me = lows["Rock"].data
    a_in = a_all = 0.0
    for f in me.polygons:
        c = f.center
        if c.z < 72.5:
            e = Vector((0, 0, -1))
        elif c.z > 91.8:
            e = Vector((0, 0, 1))
        else:
            e = -Vector((c.x, c.y, 0)).normalized()
        a_all += f.area
        a_in += f.area if f.normal.dot(e) > 0 else 0.0
    share = a_in / max(a_all, 1e-9)
    log(f"{NAME}: {share:.1%} of Rock area faces the shaft")
    if share < 0.8:
        raise SystemExit(f"{NAME}: Rock faces away from the shaft ({share:.1%})")


def render(name, objs, rdir, tag, rkw, flip):
    """Shown lowered to the review ground; `flip` turns it over to show the hall-side view from a level camera."""
    lo, hi = FG.bbox(objs)
    dz = float(hi[2]) + 1.5 if flip else 1.5 - float(lo[2])
    for o in objs:
        if flip:
            o.rotation_euler.x += math.pi
        o.location.z += dz
    bpy.context.view_layer.update()
    try:
        return G.render_set(name, objs, rdir, tag, **rkw)
    finally:
        for o in objs:
            if flip:
                o.rotation_euler.x -= math.pi
            o.location.z -= dz
        bpy.context.view_layer.update()


RKW_TOP = {"views": (("side", 0.0), ("q34", -40.0)), "ez": 14.0, "res": (1400, 1100),
           "close": (-30.0, (-10.0, -32.0, 24.0), (14.0, -12.0, 52.0), 34.0)}
RKW_UNDER = {"views": (("under", 0.0), ("under_q34", 50.0)), "ez": 4.0, "res": (1400, 1100)}


def run(out, mode):
    rdir = out / "renders"
    bpy.ops.wm.read_factory_settings(use_empty=True)
    t = time.time()
    _, pc, lows = make(1)
    tris = {r: sum(len(p.vertices) - 2 for p in o.data.polygons) for r, o in lows.items()}
    log(f"{NAME} LOW " + " ".join(f"{r}={v}" for r, v in tris.items()) + f" total={sum(tris.values())}"
        + f"  colliders={len(pc.colliders)}  {time.time() - t:.1f}s")
    probe(lows)
    if mode == "probe":
        return []
    _, _, dense = make(DENSE)
    highs = {}
    for i, role in enumerate(ROLES):
        P.MAX_EDGE = EDGE[role]
        highs[role] = P.high(dense[role], 81 + 7 * i, (), (), stone=role == "Rock")
        if role == "Rock":
            S.rockface(highs[role], 11)
        bpy.data.meshes.remove(dense[role].data)
        log(f"HIGH {role} {sum(len(p.vertices) - 2 for p in highs[role].data.polygons)} tris  {time.time() - t:.1f}s")
    if mode == "clay":
        cm = G.clay_mat()
        for o in lows.values():
            o.hide_render = True
        for h in highs.values():
            h.data.materials.append(cm)
        objs = list(highs.values())
        return render(NAME, objs, rdir, "clay", RKW_TOP, False) + render(NAME, objs, rdir, "clayflip", RKW_UNDER, True)
    import vesp_bake as VB
    srcs = {"Rock": (H.src("dark_rock", "cave limestone"), 9.0), "Roots": (H.src("bark_willow_02", "roots"), 3.0)}
    for role in ROLES:
        srcmap, tl = srcs[role]
        highs[role].data.materials.append(VB.hi_material(f"Hi_UHL{role}", srcmap, tile=tl))
        VB.unwrap(lows[role])
    moss = (0.25, 0.32, 0.12)
    looks = {
        "Rock": VB.Look(base=0.2, grime=0.5, edge=0.25, sat=0.15, stone_tint=(0.84, 0.92, 1.0), moss=0.8, moss_open=0.55,
                        moss_col=moss, lichen=0.15, cavity=0.9, rough_base=0.82, wet_gloss=0.4, streak_dark=0.3),
        "Roots": VB.Look(base=0.32, grime=0.35, edge=0.15, sat=0.4, stone_tint=(0.78, 0.66, 0.52), moss=0.35,
                         moss_open=0.6, moss_col=moss, cavity=0.6, rough_base=0.88),
    }
    orig = G.render_set

    def both(n, objs, rd, tag, **kw):
        G.render_set = orig
        return render(n, objs, rd, tag, RKW_TOP, False) + render(n, objs, rd, tag + "flip", RKW_UNDER, True)

    G.render_set = both
    try:
        files, entry = G.finish(NAME, "TitanUnderhall", lows, highs, out, looks, {"Rock": (0.5, 1.0), "Roots": (0.3, 0.6)},
                                "Poly Haven dark_rock, bark_willow_02 (CC0)",
                                extra={"collision": {"Rock": "Primitives"}, "colliders": pc.colliders,
                                       "barrier": {"shape": "Cylinder", "radius": 26.0, "z": [92.0, 99.0],
                                                   "note": "invisible, CanCollide; players must not drop into the hall"},
                                       "pivot": "shaft axis at hall-floor level (z 0); place at the oculus centre"},
                                builder=BUILDER, render_kw={})
    finally:
        G.render_set = orig
    G.merge_manifest(out, {NAME: entry}, "Titan Underhall kit")
    return files


def main():
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = Path(a[0] if a else ROOT / "assets/source/landmarks/titan_underhall_kit").resolve()
    (out / "renders").mkdir(parents=True, exist_ok=True)
    mode = os.environ.get("UHL_MODE", "clay")
    files = run(out, mode)
    if mode == "probe":
        return
    dst = out / "renders" / f"{NAME}_{mode}_sheet.jpg"
    FG.sheet([files], dst)
    log("sheet", dst)


if __name__ == "__main__":
    main()
