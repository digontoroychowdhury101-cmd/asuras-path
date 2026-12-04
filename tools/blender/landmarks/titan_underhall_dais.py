"""Titan Underhall kit, hero piece 2: the dais the Elder sleeps on (outputs/boss-integration-2026-12-03/titan-underhall/BRIEF.md).

  blender -b --python-exit-code 1 -P tools/blender/landmarks/titan_underhall_dais.py -- [out_dir]
  default out_dir: assets/source/landmarks/titan_underhall_kit     env: UHD_MODE=clay|bake

44 wide (X) x 28 deep (Y) x 4 tall, three steps of 1.33 all round, front to -Y (the hall). Each step is a ring of coursed
granite: a riser course set back under long tread slabs that oversail it, over a rubble core; the top is laid in
flags. The back and sides have heaved: slabs lifted and canted, risers shoved out, one tread cracked in two and dropped.
  Seat:    one chamfered monolith behind centre, 3.2 high, worn hollow where the hunched Elder sits.
  Riser:   the top step's front riser carries seven shallow bowls in a row, the same table of seven as the pillar band.
           The carving is cut into the surface, so it lives in the bake.
  Treads:  dished on the centre line, where a thousand years of pilgrims climbed to set the bowl.
  Iron:    two staples leaded into the top step's front edge, each with a stub of chain on the tread. His ankle shackles
           were pinned here.
LOW -> HIGH (subdivided, chipped, pitted, dished, carved) -> vesp_bake on CC0 Poly Haven bases (outputs/vesperhold/THIRD_PARTY.md):
  Stone   rock_04 (the footings' quarry; the blocks are modelled, so no texture coursing)     (collision: primitives in the manifest)
  Iron    metal_plate_02, rust   (no collision)
Units studs, Z up. Pivot: the dais floor centre (z = 0 on the hall floor); the seat top centre is about (0, 5.2, 7.2).
"""
import math
import os
import random
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import titan_underhall_pillars as P  # noqa: E402  (Piece, T, rot, chain_link, the shared bake path and its imports)

bmesh, bpy, np, Vector = P.bmesh, P.bpy, P.np, P.Vector
FG, G, H, log = P.FG, P.G, P.H, P.log

ROOT = HERE.parents[2]
BUILDER = "tools/blender/landmarks/titan_underhall_dais.py (win, coursed blocks + carved riser + Cycles bake)"
NAME = "Underhall_Dais"

W, D, STEP, INSET = 44.0, 28.0, 4.0 / 3.0, 2.6  # footprint, step height, tread depth
RING = 2.9  # perimeter block depth: runs 0.3 under the riser above
TREAD, NOSE = 0.38, 0.3  # tread slab thickness, how far it oversails the riser
JOINT = 0.08
EDGE = 0.42  # HIGH subdivision: the dais is 44 x 28, so the pillars' 0.3 gave 561k tris and crashed the GPU bake
BOWLS, BOWL_STEP = 7, 3.0  # carved bowls along the top riser, centre to centre


def level(k):
    hx, hy = W / 2 - INSET * k, D / 2 - INSET * k
    return hx, hy, STEP * k, STEP * (k + 1)


def course(s, rng, x0, x1, fixed, along_x, z0, z1, depth, outward, lens=(3.0, 4.6), setback=0.0, bevel=0.1, wreck=0.0,
           lift=0.0, broken=None):
    """One run of blocks from x0 to x1 (along X or Y), the outer face `setback` in from `fixed`, `depth` deep.
    wreck: chance a block is shoved out of the run; lift: chance a slab is heaved up and tilted on its long axis;
    broken: index of the block that cracked in two and dropped."""
    j = lambda a: rng.uniform(-a, a)  # noqa: E731
    a, i = x0, 0
    while a < x1 - 0.5:
        b = min(x1, a + rng.uniform(*lens))
        if x1 - b < lens[0] * 0.5:
            b = x1
        mid, ln = (a + b) / 2, b - a - JOINT
        c = fixed - outward * (setback + depth / 2)
        h = z1 - z0 - JOINT / 2 + j(0.03)
        out, zl, tilt, yaw = 0.0, 0.0, 0.0, j(0.006)
        if rng.random() < wreck:
            out, yaw = rng.uniform(0.25, 0.5), j(0.06)
        elif rng.random() < lift:
            zl, tilt = rng.uniform(0.06, 0.16), rng.choice((-1, 1)) * rng.uniform(0.03, 0.07)
        c += outward * out
        if i == broken:  # two halves, dropped into the gap and canted toward each other
            for half in (-1, 1):
                hm = mid + half * ln / 4
                at = Vector((hm, c, z0 + h / 2 - 0.22)) if along_x else Vector((c, hm, z0 + h / 2 - 0.22))
                size = (ln / 2 - 0.12, depth - JOINT, h) if along_x else (depth - JOINT, ln / 2 - 0.12, h)
                lean = -half * rng.uniform(0.1, 0.16)
                R = P.T(*at) @ (P.rot(ry=lean) if along_x else P.rot(rx=-lean)) @ P.rot(rz=j(0.05))
                s.box((0, 0, 0), size, R, bevel=bevel)
        else:
            at = Vector((mid, c, z0 + h / 2 + zl)) if along_x else Vector((c, mid, z0 + h / 2 + zl))
            size = (ln, depth - JOINT, h) if along_x else (depth - JOINT, ln, h)
            roll = (P.rot(rx=tilt) if along_x else P.rot(ry=tilt))
            R = P.T(*at) @ roll @ P.rot(rx=j(0.006), ry=j(0.006), rz=yaw)
            s.box((0, 0, 0), size, R, bevel=bevel)
        a, i = b, i + 1


def step(pc, rng, k):
    """A riser course set back under tread slabs that oversail it, so every step throws a shadow line. The back and
    sides have heaved and shifted over the centuries; the front flight, where the pilgrims climbed, has held."""
    s = pc.m("Stone")
    hx, hy, z0, z1 = level(k)
    zr = z1 - TREAD
    rd = RING  # riser depth; its face is NOSE back from the tread edge
    course(s, rng, -hx + NOSE, hx - NOSE, -hy, True, z0, zr, rd, -1, (2.4, 3.8), NOSE)  # front risers
    course(s, rng, -hx + NOSE, hx - NOSE, hy, True, z0, zr, rd, 1, (2.4, 3.8), NOSE, wreck=0.06)  # back
    for side in (-1, 1):
        course(s, rng, -hy + NOSE + rd, hy - NOSE - rd, side * hx, False, z0, zr, rd, side, (2.4, 3.8), NOSE, wreck=0.06)
    td = RING + NOSE  # treads run to the edge
    course(s, rng, -hx, hx, -hy, True, zr, z1, td, -1, (4.2, 7.0), 0.0, 0.07, lift=0.04 if k == 0 else 0.0)
    course(s, rng, -hx, hx, hy, True, zr, z1, td, 1, (4.2, 7.0), 0.0, 0.07, lift=0.14, broken=1 if k == 0 else None)
    for side in (-1, 1):
        course(s, rng, -hy + td, hy - td, side * hx, False, zr, z1, td, side, (4.2, 7.0), 0.0, 0.07, lift=0.12)
    s.box((0, 0, (z0 + z1) / 2 - 0.05), (2 * (hx - RING) + 0.1, 2 * (hy - RING) + 0.1, z1 - z0 - 0.1))  # rubble core
    pc.collider("Box", (2 * hx, 2 * hy, z1 - z0), P.T(0, 0, (z0 + z1) / 2))


def flags(pc, rng):
    """The top laid in flags inside the last ring, each settled a little."""
    s = pc.m("Stone")
    j = lambda a: rng.uniform(-a, a)  # noqa: E731
    hx, hy, _, z1 = level(2)
    ix, iy = hx - RING - NOSE, hy - RING - NOSE  # inside the tread slabs
    nx, ny = 8, 4
    xs = [-ix] + sorted(-ix + 2 * ix * (i + j(0.18)) / nx for i in range(1, nx)) + [ix]
    for r in range(ny):
        y0, y1 = -iy + 2 * iy * r / ny, -iy + 2 * iy * (r + 1) / ny
        off = (r % 2) * 0.5  # broken joints, course to course
        cuts = [-ix] + [min(ix - 0.8, max(-ix + 0.8, x + off * 2 * ix / nx)) for x in xs[1:-1]] + [ix]
        for a, b in zip(cuts, cuts[1:]):
            if b - a < 0.8:
                continue
            t = 0.5 + j(0.03)
            R = P.T((a + b) / 2, (y0 + y1) / 2, z1 - t / 2 + j(0.025)) @ P.rot(rx=j(0.006), ry=j(0.006), rz=j(0.004))
            s.box((0, 0, 0), (b - a - JOINT, y1 - y0 - JOINT, t), R, bevel=0.07)


def seat(pc, rng):
    """One monolith with chamfered arrises, worn hollow on top where he has sat since the sealing."""
    s = pc.m("Stone")
    z1 = level(2)[3]
    R = P.T(0, 5.2, z1 + 1.6) @ P.rot(rx=0.006, ry=-0.01, rz=rng.uniform(-0.02, 0.02))
    s.box((0, 0, 0), (16.6, 7.0, 3.2), R, bevel=0.45)
    pc.collider("Box", (16.6, 7.0, 3.2), P.T(0, 5.2, z1 + 1.6))


def staples(pc, rng):
    """Two iron staples leaded into the top step's front edge, a stub of chain from each lying back over the tread."""
    s = pc.m("Iron")
    hx, hy, _, z1 = level(2)
    for x in (-4.2, 4.2):
        y = -hy + 1.0
        s.box((x, y, z1 + 0.02), (1.3, 0.9, 0.08), bevel=0.02)  # the lead plate
        path = [Vector((x + 0.45 * math.cos(math.pi * t / 8), y, z1 + 0.55 * math.sin(math.pi * t / 8))) for t in range(9)]
        ring = [(0.12 * math.cos(2 * math.pi * k / 6), 0.12 * math.sin(2 * math.pi * k / 6)) for k in range(6)]
        s.sweep(ring, path, up=Vector((0, 1, 0)), caps=True)
        link = P.T(x, y + 0.9, z1 + 0.16) @ P.rot(rx=math.pi / 2)  # lying flat, running back up the tread
        for k in range(3):
            P.chain_link(s, link @ P.rot(rz=(math.pi / 2) * (k % 2)) @ P.rot(ry=rng.uniform(-0.15, 0.15)),
                         length=1.3, width=0.75, thick=0.16)
            link = link @ P.T(0, 0, -1.05)


def build(pc, rng):
    for k in range(3):
        step(pc, rng, k)
    flags(pc, rng)
    seat(pc, rng)
    staples(pc, rng)
    return level(2)[3] + 3.2


def riser_mask(co):
    """True near the top step's front riser, where the bowls are cut."""
    hx, hy, z0, z1 = level(2)
    return ((np.abs(co[:, 1] + hy - NOSE) < 0.25) & (np.abs(co[:, 0]) < BOWL_STEP * BOWLS / 2 + 1.0) & (co[:, 2] > z0 - 0.2)
            & (co[:, 2] < z1 - TREAD + 0.1))


def high(lo, seed, stone=True):
    """HIGH = LOW subdivided to MAX_EDGE (FINE on the carved riser), chipped arrises and pitting, treads dished."""
    me = lo.data.copy()
    me.name = "HI_" + lo.data.name
    ob = bpy.data.objects.new("HI_" + lo.name, me)
    bpy.context.scene.collection.objects.link(ob)
    bm = bmesh.new()
    bm.from_mesh(me)
    for _ in range(10):
        long = [e for e in bm.edges if e.calc_length() > EDGE]
        if not long:
            break
        bmesh.ops.subdivide_edges(bm, edges=long, cuts=1, use_grid_fill=True)
    for _ in range(3 if stone else 0):
        bm.verts.index_update()
        hit = riser_mask(np.array([v.co for v in bm.verts]))
        long = [e for e in bm.edges if e.calc_length() > P.FINE and (hit[e.verts[0].index] or hit[e.verts[1].index])]
        if not long:
            break
        bmesh.ops.subdivide_edges(bm, edges=long, cuts=1, use_grid_fill=True)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    me.shade_smooth()
    if not stone:
        G.detail(ob, bump=0.01, pit=0.012, freq=3.0, seed=seed + 1)
        return ob
    FG.weather(ob, chip=0.1, erode=0.006, freq=0.55, seed=seed, edge_pct=(90, 99.6))
    G.detail(ob, bump=0.018, pit=0.022, freq=1.6, seed=seed + 1)
    co, nr = G._co_nr(ob)
    dish = np.zeros(len(co))
    up = nr[:, 2] > 0.8
    for k in range(3):  # each tread worn hollow on the centre line, deepest mid-tread
        hx, hy, z0, z1 = level(k)
        yc = -hy + (INSET / 2 if k < 2 else 2.4)
        on = up & (np.abs(co[:, 2] - z1) < 0.3)
        dish = np.maximum(dish, on * 0.14 * np.exp(-(co[:, 0] / 4.5) ** 2) * np.exp(-((co[:, 1] - yc) / 1.0) ** 2))
    zs = level(2)[3] + 3.2  # the seat top, worn hollow under him
    on = up & (np.abs(co[:, 2] - zs) < 0.3)
    dish = np.maximum(dish, on * 0.24 * np.exp(-(co[:, 0] / 4.2) ** 2) * np.exp(-((co[:, 1] - 5.0) / 2.0) ** 2))
    co[:, 2] -= dish
    ob.data.vertices.foreach_set("co", co.astype(np.float32).ravel())
    ob.data.update()
    return ob


def bowl_riser(obj, depth=0.16, seed=0):
    """Seven bowls in profile, left proud of a cut-back field on the top riser, between a fillet above and below; the
    middle of the run is scuffed where feet struck it. Cut inward along the normal (+Y on the front riser)."""
    co, nr = G._co_nr(obj)
    hx, hy, z0, z1 = level(2)
    sst = G.sst
    on = riser_mask(co) & (nr[:, 1] < -0.7)
    zc = (z0 + z1 - TREAD) / 2  # the riser is 0.95 tall under the tread
    z = co[:, 2] - zc
    u = co[:, 0] / BOWL_STEP + BOWLS / 2
    inside = (u > 0) & (u < BOWLS)
    fu = (np.mod(u, 1.0) - 0.5) * BOWL_STEP
    field = sst(0.36, 0.3, np.abs(z)) * inside
    fillet = sst(0.05, 0.025, np.abs(np.abs(z) - 0.4)) * inside
    bw, bh = 0.8, 0.3
    belly = ((fu / bw) ** 2 + ((z - 0.14) / bh) ** 2 < 1.0) & (z < 0.14)
    rim = (np.abs(z - 0.14) < 0.04) & (np.abs(fu) < bw + 0.08)
    foot = (np.abs(fu) < 0.26) & (z < -0.17) & (z > -0.26)
    bowl = np.where(belly | rim | foot, 1.0, 0.0)
    worn = sst(-0.4, 0.2, G.fbm(co * 0.35, 3, seed)) * (1.0 - 0.6 * np.exp(-(co[:, 0] / 3.0) ** 2))
    cut = np.where(on, depth * field * (1.0 - bowl) * (0.2 + 0.8 * worn) - 0.04 * fillet * worn, 0.0)
    obj.data.vertices.foreach_set("co", (co - nr * cut[:, None]).astype(np.float32).ravel())
    obj.data.update()


def run(out, mode):
    rdir = out / "renders"
    bpy.ops.wm.read_factory_settings(use_empty=True)
    t = time.time()
    rng = random.Random("underhall-dais")
    roles = ("Stone", "Iron")
    pc = P.Piece(NAME, roles)
    top = build(pc, rng)
    H.NAME, H.ROLES = NAME, roles
    lows = H.objects(pc)
    log("LOW " + " ".join(f"{r}={sum(len(p.vertices) - 2 for p in o.data.polygons)}" for r, o in lows.items())
        + f"  top={top:.1f}  {time.time() - t:.1f}s")
    lo_b, hi_b = FG.bbox(list(lows.values()))
    rkw = {"views": (("q34", 35.0), ("front", 90.0), ("side", 10.0)), "ez": 3.0, "res": (1600, 1000),
           "close": (75.0, lo_b, hi_b, 5.0)}
    if mode == "clay":
        cm = G.clay_mat()
        shown = []
        for role, o in lows.items():
            stone = role == "Stone"
            hi = high(o, 41, stone=stone)
            if stone:
                bowl_riser(hi, seed=9)
            hi.data.materials.append(cm)
            o.hide_render = True
            shown.append(hi)
        return G.render_set(NAME, shown, rdir, "clay", **rkw)
    import vesp_bake as VB
    srcs = {"Stone": (H.src("rock_04", "granite"), 5.0), "Iron": (H.src("metal_plate_02", "iron"), 2.0)}
    highs = {}
    for i, role in enumerate(roles):
        stone = role == "Stone"
        highs[role] = high(lows[role], 41 + 7 * i, stone=stone)
        if stone:
            bowl_riser(highs[role], seed=9)
        srcmap, tl = srcs[role]
        highs[role].data.materials.append(VB.hi_material(f"Hi_UHD{role}", srcmap, tile=tl, metal=0.0 if stone else 0.6))
        VB.unwrap(lows[role])
        log(f"HIGH {role} {VB.tris(highs[role])} tris")
    moss = (0.29, 0.38, 0.2)
    looks = {
        "Stone": VB.Look(base=0.34, grime=0.55, edge=0.3, sat=0.2, stone_tint=(0.93, 1.02, 0.95), moss=0.8, moss_open=0.6,
                         moss_col=moss, lichen=0.12, cavity=0.9, rough_base=0.74, wet_gloss=0.4, streak_dark=0.2),
        "Iron": VB.Look(base=0.2, grime=0.5, edge=0.4, sat=0.9, stone_tint=(0.55, 0.3, 0.18), cavity=0.6, rough_base=0.82),
    }
    files, entry = G.finish(NAME, "TitanUnderhall", lows, highs, out, looks, {r: (0.35, 0.7) for r in roles},
                            "Poly Haven rock_04, metal_plate_02 (CC0)",
                            extra={"collision": {"Stone": "Primitives"}, "colliders": pc.colliders,
                                   "pivot": "dais floor centre, z = 0 on the hall floor; seat top centre about (0, 5.2, 7.2)"},
                            builder=BUILDER, render_kw=rkw)
    G.merge_manifest(out, {NAME: entry}, "Titan Underhall kit")
    return files


def main():
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = Path(a[0] if a else ROOT / "assets/source/landmarks/titan_underhall_kit").resolve()
    (out / "renders").mkdir(parents=True, exist_ok=True)
    mode = os.environ.get("UHD_MODE", "clay")
    rows = [run(out, mode)]
    dst = out / "renders" / f"Underhall_Dais_{mode}_sheet.jpg"
    FG.sheet(rows, dst)
    log("sheet", dst)


if __name__ == "__main__":
    main()
