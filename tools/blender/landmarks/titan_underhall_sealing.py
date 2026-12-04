"""Titan Underhall kit: the broken sealing pillar (outputs/boss-integration-2026-12-03/titan-underhall/BRIEF.md).

  blender -b --python-exit-code 1 -P tools/blender/landmarks/titan_underhall_sealing.py -- [out_dir]
  default out_dir: assets/source/landmarks/titan_underhall_kit     env: UHS_MODE=clay|bake

The six who held the pillar vows were chained to pillars like this one. Its builders sleeved a jade core in coursed
granite and drove the binding staple into the jade; the core has split along the staple and burst the sleeve open on
the side facing the dais. One chain leaves the staple toward the Titan's back (the run itself is placed in Roblox).
  Footing  an octagonal stepped granite base, radius 7.6, 2 tall.
  Sleeve   coursed granite masonry, outer radius 6, inner 3.9, closed to z 7; above it the courses have fallen out on
           the -Y side in steps, wider as they climb. The broken top stands about 30 at the back and 22 at the front.
  Core     jade, hewn octagonal (radius 3), split down the YZ plane into two halves leaning apart; each ends in a
           stepped fracture (high points about 33.4 and 36.6), clear of the sleeve. The split faces -Y, so the crack
           is seen through the opening.
  Iron     a staple plate and eye on the +X half at z 19, facing -Y, with a stub of four heavy links leaving it.
  Rubble   three sleeve blocks on the floor at the opening, two jade flakes on the footing.
Roles and bake bases (CC0 Poly Haven, outputs/vesperhold/THIRD_PARTY.md):
  Stone  rock_04, Bellwood granite with moss on the top faces; course and block joints carved into the HIGH
  Jade   dark_rock tinted to the brief's jade (88, 160, 128), polished; no moss
  Iron   metal_plate_02, rust                                                   (no collision)
Units studs, Z up. Pivot: the footing's foot centre, z = 0. The opening faces -Y; the layout yaws it toward the dais.
The crack's faint glow is not baked (SurfaceAppearance has no emissive here): a shadowless light and a thin Neon strip
go in at placement (BRIEF: the jade crack casts no shadows, range 18-28).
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
from mathutils import Vector  # noqa: E402

import bellwood_temple_hall as H  # noqa: E402
import titan_underhall_pillars as P  # noqa: E402  (Piece, T, rot, chain_link, high)
import vesperhold_figures as FG  # noqa: E402
import vesperhold_gargoyles as G  # noqa: E402
from vesperhold_figures import log  # noqa: E402

ROOT = HERE.parents[2]
BUILDER = "tools/blender/landmarks/titan_underhall_sealing.py (win, coursed sleeve + split jade core + Cycles bake)"
NAME = "Underhall_SealingPillar"
ROLES = ("Stone", "Jade", "Iron")
T, rot = P.T, P.rot

FOOT_TOP = 2.0
RING_TOP = 7.0  # the sleeve is whole up to here
R_OUT, R_IN, R_CORE = 6.0, 3.9, 3.0
GAP = 0.16  # half the split between the jade halves
COURSE, COURSE0, BLOCKS = 3.4, 2.6, 8
FRONT = -math.pi / 2  # the opening faces -Y
TOP_BACK, TOP_FRONT = 30.5, 22.0


def r_out(z):
    return R_OUT + 0.06 - 0.012 * (z - RING_TOP)  # a slight batter


def footing(pc):
    s = pc.m("Stone")
    s.lathe([(7.6, 0.0), (7.6, 1.05), (7.35, 1.3), (6.95, 1.32), (6.95, 1.85), (6.7, FOOT_TOP)], 8, phase=math.pi / 8)
    s.lathe([(6.4, FOOT_TOP - 0.1), (6.4, 2.45), (6.2, 2.65), (r_out(2.7), 2.7), (r_out(RING_TOP), RING_TOP)], 48)
    pc.collider("Cylinder", (FOOT_TOP, 15.2, 15.2), T(0, 0, FOOT_TOP / 2) @ rot(ry=math.pi / 2))


def sleeve(pc, rng):
    """One wrapped grid round the C-shaped section (outer arc round the back, then the inner arc back again; the two
    break faces are the quads that close the loop), rows climbing from the ring to a broken top. The opening widens in
    steps, a course at a time."""
    s = pc.m("Stone")
    rows = 42
    steps = {}  # per course and side: the opening's half-width (radians)

    def half(z, side):
        k = int((z - COURSE0) // COURSE)
        if (k, side) not in steps:
            t = max(0.0, (z - RING_TOP) / (TOP_FRONT - RING_TOP))
            steps[(k, side)] = 0.32 + 0.95 * min(t, 1.2) ** 0.8 + rng.uniform(-0.08, 0.12)
        return steps[(k, side)]

    jag = {}

    def top(th):
        b = 0.5 * (1 - math.cos(th - FRONT))  # 0 at the front, 1 at the back
        k = round(th * 24 / (2 * math.pi))
        if k not in jag:
            jag[k] = rng.uniform(-0.9, 0.9)
        return TOP_FRONT + (TOP_BACK - TOP_FRONT) * b ** 0.7 + jag[k]

    n_out, n_in = 44, 30
    grid = []
    for i in range(rows):
        f = i / (rows - 1)
        zp = RING_TOP + f * (TOP_FRONT + 3.0 - RING_TOP)
        hr, hl = half(zp, 0), half(zp, 1)
        a0, a1 = FRONT + hr, FRONT + 2 * math.pi - hl
        ring = []
        for c in range(n_out):  # outer arc, round the back
            th = a0 + (a1 - a0) * c / (n_out - 1)
            z = RING_TOP + f * (top(th) - RING_TOP)
            ring.append(Vector((r_out(z) * math.cos(th), r_out(z) * math.sin(th), z)))
        for c in range(n_in):  # inner arc, back again
            th = a1 + (a0 - a1) * c / (n_in - 1)
            z = RING_TOP + f * (top(th) - RING_TOP)
            ring.append(Vector((R_IN * math.cos(th), R_IN * math.sin(th), z)))
        grid.append(ring)
    cols = n_out + n_in
    mid = ((rows - 1) * cols) // 2  # Mesh.grid orients the whole grid by this face; it faces out from the section
    r_, c_ = divmod(mid, cols)
    p_ = (grid[r_][c_] + grid[r_][(c_ + 1) % cols]) / 2
    radial = Vector((p_.x, p_.y, 0)).normalized()
    s.grid(grid, wrap=True, expect=radial if c_ < n_out - 1 else -radial, open_surface=True)
    last = grid[-1]
    inner = list(reversed(last[n_out:]))  # inner arc in the outer arc's direction
    cap = [last[:n_out], [inner[round(c * (n_in - 1) / (n_out - 1))] for c in range(n_out)]]
    s.grid(cap, expect=Vector((0, 0, 1)), open_surface=True)
    for c in range(0, n_out, 3):  # the broken top rim and both break faces get roughened in the HIGH
        pc.breaks.append((last[c], 1.7))
    for i in range(0, rows, 4):
        pc.breaks.append(((grid[i][0] + grid[i][-1]) / 2, 1.5))
        pc.breaks.append(((grid[i][n_out - 1] + grid[i][n_out]) / 2, 1.5))
    pc.top_min = min(v.z for v in last)
    pc.collider("Cylinder", (pc.top_min - FOOT_TOP, R_OUT * 2, R_OUT * 2),
                T(0, 0, FOOT_TOP + (pc.top_min - FOOT_TOP) / 2) @ rot(ry=math.pi / 2))


def core_half(pc, rng, side, peak, fall):
    """Half the jade core on the +X (side 1) or -X (side -1) of the split, leaning away from it. The core was hewn
    octagonal, so the half shows four flat facets. Its top is a fracture, not a point: a plane falling `fall` studs
    across the half toward `side`'s split face, stepped where it broke along a flaw, with a jagged rim."""
    s = pc.m("Jade")
    corners = [(R_CORE * math.cos(-math.pi / 2 + math.pi * k / 4), R_CORE * math.sin(-math.pi / 2 + math.pi * k / 4))
               for k in range(5)]  # half an octagon, -Y to +Y, flat facets between
    loop = []
    for k in range(4):
        (x0, y0), (x1, y1) = corners[k], corners[k + 1]
        for t in (0.0, 1 / 3, 2 / 3):
            loop.append((side * (GAP + x0 + (x1 - x0) * t), y0 + (y1 - y0) * t))
    loop.append((side * (GAP + corners[4][0]), corners[4][1]))
    for k in range(1, 8):  # the split face, back to -Y: rough, not planar
        y = R_CORE - 2 * R_CORE * k / 8
        loop.append((side * (GAP + rng.uniform(0.0, 0.18)), y))
    M = T(side * GAP, 0, FOOT_TOP) @ rot(ry=side * math.radians(1.5)) @ T(-side * GAP, 0, -FOOT_TOP)
    tilt = rng.uniform(-0.5, 0.5)  # the fracture's dip also runs a little along Y

    def ztop(x, y):
        u = abs(x) / (GAP + R_CORE)  # 0 at the split, 1 at the outer facet
        z = peak - fall * (1 - u) + tilt * y / R_CORE
        z -= 1.3 / (1 + math.exp(-(y * side * 0.8 + 0.6 - u) * 9))  # a step where it broke along a flaw
        return z + rng.uniform(-0.3, 0.3)

    tops = [ztop(x, y) for x, y in loop]
    grid = []
    rows = 16
    for i in range(rows):
        f = i / (rows - 1)
        grid.append([M @ Vector((x, y, FOOT_TOP + f * (zt - FOOT_TOP))) for (x, y), zt in zip(loop, tops)])
    cx = sum(x for x, _ in loop) / len(loop)
    cy = sum(y for _, y in loop) / len(loop)
    grid.append([M @ Vector((cx + 0.55 * (x - cx), cy + 0.55 * (y - cy), zt - 0.25 + rng.uniform(-0.2, 0.2)))
                 for (x, y), zt in zip(loop, tops)])  # the fracture face, a ring in from the rim
    s.grid(grid, wrap=True)
    s.poly(grid[-1])
    for p in grid[-1][::4]:
        pc.breaks.append((p, 1.6))
    for z in (pc.top_min - 2.0, (pc.top_min + peak) / 2):
        pc.breaks.append((M @ Vector((side * GAP, 0, z)), 1.8))  # the split face is fractured
    return M


def staple(pc, M):
    """The binding staple on the +X half, facing -Y through the opening, with four heavy links leaving it."""
    s = pc.m("Iron")
    z, x = 19.0, GAP + 1.25
    y = -math.sqrt(R_CORE ** 2 - 1.25 ** 2)
    s.box((0, 0, 0), (2.4, 0.5, 2.8), M @ T(x, y - 0.1, z), bevel=0.08)  # the plate, leaded into the jade
    for dx in (-0.8, 0.8):
        for dz in (-1.0, 1.0):
            s.box((0, 0, 0), (0.5, 0.5, 0.5), M @ T(x + dx, y - 0.38, z + dz), bevel=0.1)  # rivet heads
    eye = M @ T(x, y - 0.75, z)
    s.box((0, 0, 0), (0.7, 1.1, 0.7), eye, bevel=0.12)
    d = Vector((0, -math.cos(math.radians(22)), -math.sin(math.radians(22))))  # toward his back, falling
    q = Vector((0, 0, 1)).rotation_difference(d).to_matrix().to_4x4()
    p = eye.to_translation() + d * 1.0
    for k in range(4):
        P.chain_link(s, T(*p) @ q @ rot(rz=(math.pi / 2) * (k % 2)), length=2.4, width=1.3, thick=0.3)
        p = p + d * 1.95


def rubble(pc, rng):
    s, j = pc.m("Stone"), pc.m("Jade")
    for _ in range(3):
        a = FRONT + rng.uniform(-0.6, 0.6)
        d = rng.uniform(8.6, 10.8)
        h = rng.uniform(1.3, 1.7)
        R = T(d * math.cos(a), d * math.sin(a), h / 2 - 0.1) @ rot(rx=rng.uniform(-0.1, 0.1), ry=rng.uniform(-0.1, 0.1),
                                                                    rz=a + rng.uniform(-0.8, 0.8))
        s.box((0, 0, 0), (rng.uniform(2.6, 3.2), rng.uniform(1.8, 2.2), h), R, bevel=0.2)
    for _ in range(2):
        a = FRONT + rng.uniform(-0.5, 0.5)
        d = rng.uniform(4.2, 5.6)
        R = T(d * math.cos(a), d * math.sin(a), FOOT_TOP) @ rot(rx=rng.uniform(-0.2, 0.2), rz=rng.uniform(0, 6.3))
        j.prism([(0, 0), (1.5, 0.3), (1.1, 0.9), (0.2, 1.1)], depth=0.45, M=R)


def build(pc, rng):
    pc.top_min = TOP_FRONT
    footing(pc)
    sleeve(pc, rng)
    MA = core_half(pc, rng, 1, 36.6, 3.4)
    core_half(pc, rng, -1, 33.4, 2.6)
    staple(pc, MA)
    rubble(pc, rng)
    pc.collider("Cylinder", (37.0 - pc.top_min, R_CORE * 2 + 0.6, R_CORE * 2 + 0.6),
                T(0, 0, pc.top_min + (37.0 - pc.top_min) / 2) @ rot(ry=math.pi / 2))
    return 37.0


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def ashlar(obj, seed=0):
    """Course and block joints cut into the sleeve's outer face; each block sits a little proud or sunk."""
    co, nr = G._co_nr(obj)
    rho = np.hypot(co[:, 0], co[:, 1])
    radial = (nr[:, 0] * co[:, 0] + nr[:, 1] * co[:, 1]) / np.maximum(rho, 1e-6)
    out = np.stack([co[:, 0] / np.maximum(rho, 1e-6), co[:, 1] / np.maximum(rho, 1e-6), np.zeros(len(co))], 1)
    z = co[:, 2]
    rz = R_OUT + 0.06 - 0.012 * (z - RING_TOP)
    on = (rho > rz - 0.45) & (radial > 0.55) & (z > 2.75)
    u = z - COURSE0
    k = np.floor(u / COURSE)
    fz = u / COURSE - k
    dz = np.minimum(fz, 1 - fz) * COURSE
    th = np.arctan2(co[:, 1], co[:, 0])
    ub = (th / (2 * np.pi) + 0.5) * BLOCKS + 0.5 * np.mod(k, 2) + 0.13 * k
    b = np.floor(ub)
    fu = ub - b
    du = np.minimum(fu, 1 - fu) * (2 * np.pi * rho / BLOCKS)
    joint = 1.0 - smooth(0.1, 0.34, np.minimum(dz, du))
    h = np.mod(np.sin(k * 12.9898 + b * 78.233 + seed) * 43758.5453, 1.0)
    off = (h - 0.5) * 0.16
    worn = smooth(-0.3, 0.3, G.fbm(co * 0.25, 3, seed + 9))
    cut = 0.3 * joint * (0.6 + 0.4 * worn) - off * (1 - joint)
    cut = np.where(on, cut, 0.0)
    obj.data.vertices.foreach_set("co", (co - out * cut[:, None]).astype(np.float32).ravel())
    obj.data.update()


EDGE = {"Stone": 0.2, "Jade": 0.22, "Iron": 0.3}  # HIGH subdivision per role (studs)


def highs_for(pc, lows):
    out = {}
    for i, role in enumerate(ROLES):
        P.MAX_EDGE = EDGE[role]
        out[role] = P.high(lows[role], 41 + 7 * i, (), pc.breaks if role != "Iron" else (), stone=role == "Stone")
        if role == "Stone":
            ashlar(out[role], seed=3)
    return out


def run(out, mode):
    rdir = out / "renders"
    bpy.ops.wm.read_factory_settings(use_empty=True)
    t = time.time()
    rng = random.Random("underhall-sealing")
    pc = P.Piece(NAME, ROLES)
    top = build(pc, rng)
    H.NAME, H.ROLES = NAME, ROLES
    lows = H.objects(pc)
    log("LOW " + " ".join(f"{r}={sum(len(p.vertices) - 2 for p in o.data.polygons)}" for r, o in lows.items())
        + f"  top={top:.1f}  sleeve top min={pc.top_min:.1f}  {time.time() - t:.1f}s")
    lo_b, hi_b = FG.bbox(list(lows.values()))
    rkw = {"views": (("front", 90.0), ("q34", 50.0), ("side", 0.0)), "ez": 4.0, "res": (1200, 1400),
           "close": (75.0, lo_b, hi_b, 9.0)}
    highs = highs_for(pc, lows)
    if mode == "clay":
        cm = G.clay_mat()
        for o in lows.values():
            o.hide_render = True
        for h in highs.values():
            h.data.materials.append(cm)
            log(f"HIGH {h.name} {sum(len(p.vertices) - 2 for p in h.data.polygons)} tris")
        return G.render_set(NAME, list(highs.values()), rdir, "clay", **rkw)
    import vesp_bake as VB
    srcs = {"Stone": (H.src("rock_04", "granite"), 5.0), "Jade": (H.src("dark_rock", "jade"), 7.0),
            "Iron": (H.src("metal_plate_02", "iron"), 2.0)}
    for role in ROLES:
        srcmap, tl = srcs[role]
        highs[role].data.materials.append(VB.hi_material(f"Hi_UHS{role}", srcmap, tile=tl,
                                                         metal=0.6 if role == "Iron" else 0.0))
        VB.unwrap(lows[role])
        log(f"HIGH {role} {VB.tris(highs[role])} tris")
    moss = (0.29, 0.38, 0.2)
    looks = {
        "Stone": VB.Look(base=0.34, grime=0.55, edge=0.3, sat=0.2, stone_tint=(0.93, 1.02, 0.95), moss=1.0, moss_open=0.75,
                         moss_col=moss, lichen=0.15, cavity=0.85, rough_base=0.74, wet_gloss=0.45, streak_dark=0.26),
        "Jade": VB.Look(base=0.5, grime=0.25, edge=0.15, sat=1.0, stone_tint=(0.59, 1.25, 1.1), cavity=0.6,
                        rough_base=0.45, wet_gloss=0.15, streak_dark=0.1),  # first bake measured (92,146,98); brief (88,160,128)
        "Iron": VB.Look(base=0.2, grime=0.5, edge=0.4, sat=0.9, stone_tint=(0.55, 0.3, 0.18), cavity=0.6, rough_base=0.82),
    }
    files, entry = G.finish(NAME, "TitanUnderhall", lows, highs, out, looks, {r: (0.35, 0.7) for r in ROLES},
                            "Poly Haven rock_04, dark_rock, metal_plate_02 (CC0)",
                            extra={"collision": {"Stone": "Primitives"}, "colliders": pc.colliders,
                                   "pivot": "footing foot centre, z = 0; the opening and the chain face -Y"},
                            builder=BUILDER, render_kw=rkw)
    G.merge_manifest(out, {NAME: entry}, "Titan Underhall kit")
    return files


def main():
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = Path(a[0] if a else ROOT / "assets/source/landmarks/titan_underhall_kit").resolve()
    (out / "renders").mkdir(parents=True, exist_ok=True)
    mode = os.environ.get("UHS_MODE", "clay")
    row = run(out, mode)
    dst = out / "renders" / f"Underhall_SealingPillar_{mode}_sheet.jpg"
    FG.sheet([row], dst)
    log("sheet", dst)


if __name__ == "__main__":
    main()
