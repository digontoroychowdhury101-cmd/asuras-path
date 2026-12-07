"""Gate Terrace arch: the unbarred gothic gate at the head of Frostmere's processional way (headless, procedural).

ROUTE_STUDY.md 7.1: "an unbarred arch at the head of the way frames the axis". The 44-stud way bed passes
under a two-centred pointed arch; the bell tower stands in the opening the whole way down, and the terrace
lantern stands in it the whole climb back. Nothing bars the opening; a small still bell hangs from the keystone
30 studs up, well clear of the axis.

Run from the repo root (takes work/vesperhold-claude/heavy.lock first; see work/STUDIO_QUEUE.md):
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --python-exit-code 1 -P tools/blender/overworld/gate_terrace_arch.py

Units: 1 Blender unit = 1 stud, Z up, Z=0 is grade, pivot at the base centre. X runs across the way (the span),
Y runs along it (through the opening). The export lands Blender (x, y, z) on Roblox local (-x, z, y), so the
opening faces local Roblox +-Z; BiomeDressing turns it to face down the way.

Reuses the region seal pillar's pipeline (atlas, Part, Solid, lofts, UV scheme, export, render helpers) by import.
The lichen cell of that atlas is repainted as snow here; every other cell is unchanged.

Output: work/vesperhold-claude/gate-arch/ (GLB, parts list, manifest, 2048 maps) and review renders in
outputs/claude-open-world-2026-11-14/captures/kit/gate-arch/. The parts list is written before any geometry.

Environment switches: GATE_NO_RENDER=1  SEAL_ENGINE=BLENDER_EEVEE  SEAL_SAMPLES=32
"""
import json
import os
import random
import sys
from math import acos, cos, pi, radians, sin, sqrt
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
import region_seal_pillar as seal  # noqa: E402

ROOT = seal.ROOT
NAME = "Frost_Gate_Arch"
WORK = ROOT / "work/vesperhold-claude/gate-arch"
RENDERS = ROOT / "outputs/claude-open-world-2026-11-14/captures/kit/gate-arch"
seal.NAME, seal.WORK, seal.RENDERS = NAME, WORK, RENDERS
LIMIT = seal.LIMIT
T = seal.T_STONE
STEP = 1.2                    # face split grid: keeps each face's UV inside its atlas cell's padding
TOL = .45

# --------------------------------------------------------------------------- dimensions (studs)
E, ZS = 3.0, 9.0              # arc centres at (+-E, ZS); springing line
RI, RX, RV = 26.0, 29.0, 29.25  # intrados, wall cut (extrados), voussoir back (0.25 into the wall)
RIK, RK = 25.65, 30.7         # keystone: hangs 0.35 below the intrados, stands 1.45 above the extrados
JX = RI - E                   # 23.0: jamb face, half the clear span (46 clear over a 44 bed)
WX, WY, Z0 = 32.0, 4.0, 1.6   # wall half-width, half-depth, bed on the plinth
ZP, ZG = 36.0, 48.0           # pier tops; gable apex
KG = (ZG - ZP) / JX           # gable slope (27.5 degrees)
PX = (JX + WX) / 2            # 27.5: pier centre line
RY = 4.5                      # ring and jamb half-depth (0.5 proud of the wall)
APEX_I = ZS + sqrt(RI ** 2 - E ** 2)    # 34.83
APEX_X = ZS + sqrt(RX ** 2 - E ** 2)    # 37.84
BUT_POLY = [(3.8, Z0), (6.4, Z0), (6.4, 14.0), (5.2, 15.6), (5.2, 26.0), (3.8, 27.9)]   # (|y|, z)
BUT_X = (25.5, 29.5)
PLINTH = [(11.0, 15.2, -2.0, .6), (10.4, 14.6, .55, 1.15), (9.8, 14.0, 1.1, 1.65)]   # (w, d, z0, z1) per tier
IMP = (10.1, 10.0, 8.1, 9.25)  # impost ring: w, d, z0, z1
EMB_Z, EMB_R = 42.4, 2.4
BELL_TOP = 32.5


def zg(x):
    return ZP + (JX - abs(x)) * KG


def top(x):
    return ZP if abs(x) >= JX else zg(x)


def kx(z):
    """Half-width of the extrados lens at height z (0 above its apex)."""
    d = RX ** 2 - (z - ZS) ** 2
    return max(0.0, -E + sqrt(d)) if d > 0 and z >= ZS else 0.0


# Parts list in studs, written to parts.json before geometry. Boxes are the intended extents; erosion may move
# a surface by up to TOL.
PARTS = {
    "Plinths": {"material": "stone", "parent": None, "min": (-PX - 5.5, -7.6, -2.0), "max": (PX + 5.5, 7.6, 1.65),
                "note": "three stepped tiers under each pier; the lowest runs 2 studs below grade, inner edge at |x| 22"},
    "WallLeft": {"material": "stone", "parent": "Plinths", "min": (-WX, -WY - .1, Z0), "max": (.0, WY + .1, ZG),
                 "note": "coursed ashlar, -X half: pier, spandrel and gable, cut by the extrados lens"},
    "WallRight": {"material": "stone", "parent": "Plinths", "min": (-4.6, -WY - .1, Z0), "max": (WX, WY + .1, ZG),
                  "note": "coursed ashlar, +X half; the courses above the arch apex run across and belong here"},
    "Ring": {"material": "stone", "parent": ("WallLeft", "WallRight"), "min": (-26.25, -4.85, Z0), "max": (26.25, 4.85, 39.55),
             "note": "jamb stones, 9 voussoirs a side and a pendant keystone; 0.5 proud of the wall"},
    "Imposts": {"material": "stone", "parent": "Ring", "min": (-PX - 5.05, -5.0, 8.1), "max": (PX + 5.05, 5.0, 9.25),
                "note": "moulded impost bands at the springing, wrapped round each pier"},
    "Buttresses": {"material": "stone", "parent": ("WallLeft", "WallRight"), "min": (-29.5, -6.4, Z0), "max": (29.5, 6.4, 27.9),
                   "note": "four stepped buttresses with weathered offsets"},
    "Coping": {"material": "stone", "parent": ("WallLeft", "WallRight"), "min": (-32.6, -4.7, 35.59), "max": (32.6, 4.7, 48.9),
               "note": "pier caps and the gable coping, 27.5 degree slope"},
    "Pinnacles": {"material": "stone", "parent": "Coping", "min": (-PX - 2.7, -2.7, 36.8), "max": (PX + 2.7, 2.7, 51.0),
                  "note": "two pier pinnacles with spires and the gable apex finial"},
    "Snow": {"material": "stone", "parent": "Coping", "min": (-32.7, -4.88, 36.6), "max": (32.7, 4.88, 48.9),
             "note": "drifts on the pier caps and a crust along the gable coping"},
    "Emblem": {"material": "bronze", "parent": ("WallLeft", "WallRight"), "min": (-2.6, -4.52, EMB_Z - 2.6), "max": (2.6, 4.52, EMB_Z + 2.6),
               "note": "bronze wheel on each face of the tympanum"},
    "Bell": {"material": "bronze", "parent": "Ring", "min": (-1.32, -1.32, 29.86), "max": (1.32, 1.32, 34.75),
             "note": "still bell on a hanger and two links from the keystone; clapper at rest"},
}


# --------------------------------------------------------------------------- snow cell
_zone_tex = seal.zone_tex


def zone_tex(zone, seed):
    """The pillar's lichen cell becomes wind-packed snow; the other cells are the pillar's own."""
    if zone != "lichen":
        return _zone_tex(zone, seed)
    n = seal.CONTENT
    rng = np.random.default_rng(seed)
    big, mid, fine = seal.pn(rng, n, 1.6, 1, 8), seal.pn(rng, n, 1.2, 4, 40), seal.pn(rng, n, .6, 20, 160)
    grit = rng.normal(size=(n, n))
    col = np.array((.80, .83, .88)) * (1 + .05 * big + .04 * mid + .025 * fine)[..., None]
    m = seal.ns(.3, 1.4, -big - .4 * mid)
    col = col * (1 - .3 * m[..., None]) + np.array((.60, .67, .78)) * (.3 * m[..., None])
    col = np.where((grit > 2.7)[..., None], np.array((.95, .97, 1.0)), col)
    h = .5 * big + .3 * mid + .15 * fine
    cav = np.clip(.9 + .1 * (h - h.min()) / max(np.ptp(h), 1e-6), 0, 1.05)
    col = np.clip(col * cav[..., None], 0, 1)
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * .5
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * .5
    nx, ny = -dx * .8, -dy * .8
    ln = np.sqrt(nx * nx + ny * ny + 1)
    nrm = np.stack((.5 + .5 * nx / ln, .5 + .5 * ny / ln, .5 + .5 / ln), -1)
    return col, nrm, np.clip(.62 + .06 * fine, .2, 1), 0.0


seal.zone_tex = zone_tex


def make_materials():
    base = np.ones((seal.SIZE, seal.SIZE, 4), dtype=np.float32)
    normal, rough, metal = np.ones_like(base), np.ones_like(base), np.ones_like(base)
    metal[..., :3] = 0
    C, P = seal.CELL, seal.PAD
    for idx, zone in enumerate(seal.CELLS):
        col, nrm, rgh, mtl = zone_tex(zone, 7300 + idx * 37)
        x0, y0 = (idx % 4) * C, (idx // 4) * C
        for dest, px in ((base, col), (normal, nrm), (rough, np.repeat(np.broadcast_to(rgh, col.shape[:2])[..., None], 3, -1))):
            dest[y0:y0 + C, x0:x0 + C, :3] = np.pad(px, ((P, P), (P, P), (0, 0)), mode="wrap")
        metal[y0:y0 + C, x0:x0 + C, :3] = mtl
    images = {}
    for name, data in (("Albedo", base), ("Normal", normal), ("Roughness", rough), ("Metalness", metal)):
        im = bpy.data.images.new(f"GateArch_{name}_2048", width=seal.SIZE, height=seal.SIZE, alpha=False)
        im.colorspace_settings.name = "sRGB" if name == "Albedo" else "Non-Color"
        im.pixels.foreach_set(data.ravel())
        im.filepath_raw = str(WORK / f"GateArch_{name}_2048.png")
        im.file_format = "PNG"
        im.save()
        im.pack()
        images[name] = im
    mats = {}
    for kind in ("Stone", "Bronze"):
        mat = bpy.data.materials.new(f"MAT_GateArch_{kind}")
        mat.use_nodes = True
        tree = mat.node_tree
        sh = next(nd for nd in tree.nodes if nd.type == "BSDF_PRINCIPLED")
        nm = tree.nodes.new("ShaderNodeNormalMap")
        nm.inputs["Strength"].default_value = .8
        for name, im in images.items():
            node = tree.nodes.new("ShaderNodeTexImage")
            node.label, node.image = name, im
            sock = {"Albedo": sh.inputs["Base Color"], "Roughness": sh.inputs["Roughness"],
                    "Metalness": sh.inputs["Metallic"], "Normal": nm.inputs["Color"]}[name]
            tree.links.new(node.outputs["Color"], sock)
        tree.links.new(nm.outputs["Normal"], sh.inputs["Normal"])
        mats[kind.lower()] = mat
    return mats


# --------------------------------------------------------------------------- 2D polygon helpers
def area2(P):
    return sum(P[i][0] * P[(i + 1) % len(P)][1] - P[(i + 1) % len(P)][0] * P[i][1] for i in range(len(P))) / 2


def dedupe(P, eps=1e-4):
    out = []
    for p in P:
        if not out or abs(p[0] - out[-1][0]) + abs(p[1] - out[-1][1]) > eps:
            out.append(p)
    if len(out) > 1 and abs(out[0][0] - out[-1][0]) + abs(out[0][1] - out[-1][1]) <= eps:
        out.pop()
    return out


def inset(P, b):
    """Offset a simple polygon inward by b (mitred)."""
    s = 1.0 if area2(P) > 0 else -1.0
    n = len(P)
    out = []
    for i in range(n):
        a, c, d = P[i - 1], P[i], P[(i + 1) % n]
        e1 = (c[0] - a[0], c[1] - a[1])
        e2 = (d[0] - c[0], d[1] - c[1])
        l1, l2 = max(1e-9, sqrt(e1[0] ** 2 + e1[1] ** 2)), max(1e-9, sqrt(e2[0] ** 2 + e2[1] ** 2))
        n1 = (-e1[1] / l1 * s, e1[0] / l1 * s)
        n2 = (-e2[1] / l2 * s, e2[0] / l2 * s)
        k = max(.35, 1 + n1[0] * n2[0] + n1[1] * n2[1])
        out.append((c[0] + (n1[0] + n2[0]) * b / k, c[1] + (n1[1] + n2[1]) * b / k))
    return out


def clip(P, a, b, c):
    """Keep the part of polygon P where a*x + b*z <= c (Sutherland-Hodgman)."""
    out = []
    n = len(P)
    for i in range(n):
        p, q = P[i], P[(i + 1) % n]
        fp, fq = a * p[0] + b * p[1] - c, a * q[0] + b * q[1] - c
        if fp <= 0:
            out.append(p)
        if (fp < 0 < fq) or (fq < 0 < fp):
            t = fp / (fp - fq)
            out.append((p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t))
    return dedupe(out)


def pip(pt, P):
    x, y = pt
    inside = False
    for i in range(len(P)):
        (x1, y1), (x2, y2) = P[i - 1], P[i]
        if (y1 > y) != (y2 > y) and x < x1 + (y - y1) * (x2 - x1) / (y2 - y1):
            inside = not inside
    return inside


def prism(s, P, axis, a0, a1, b):
    """Closed prism over 2D polygon P between a0 and a1 along axis ('y': P is (x, z); 'x': P is (y, z)),
    with a chamfer of b round both end faces."""
    P = dedupe(P)
    Q = inset(P, b)

    def v(u, w, a):
        return Vector((u, a, w)) if axis == "y" else Vector((a, u, w))
    s.loft([[v(u, w, a0) for u, w in Q], [v(u, w, a0 + b) for u, w in P],
            [v(u, w, a1 - b) for u, w in P], [v(u, w, a1) for u, w in Q]])


def shift(part, dx=0.0, dy=0.0, i0=0):
    for i in range(i0, len(part.V)):
        part.V[i] = part.V[i] + Vector((dx, dy, 0))


def tagged(name, solids):
    """part_from_solid per tagged Solid, joined into one Part; each face keeps its Solid's tag."""
    out = seal.Part(name, T)
    for tag, s in solids.items():
        if not s.F:
            continue
        p = seal.part_from_solid(name + "_" + tag, s, T, STEP)
        p.ft = [tag] * len(p.F)
        out.absorb(p)
    return out


# --------------------------------------------------------------------------- occupancy and culling
def lens(x, z, r):
    return z >= ZS and (x + E) ** 2 + (z - ZS) ** 2 < r * r and (x - E) ** 2 + (z - ZS) ** 2 < r * r


def occupied(p):
    """True where any stone part fills space (a slightly shrunk model), so faces buried there can go."""
    x, y, z = p
    ax, ay = abs(x), abs(y)
    if ay < WY - .04 and Z0 + .02 < z < top(x) - .02 and ax < WX - .02:
        if not ((ax < 26.0 and z < ZS) or lens(x, z, RX)):
            return True
    if ay < RY - .04:
        if 23.02 < ax < 26.18 and Z0 + .02 < z < ZS:
            return True
        if lens(x, z, RV - .03) and not lens(x, z, RI + .03):
            return True
    if BUT_X[0] + .02 < ax < BUT_X[1] - .02 and pip((ay, z), BUT_POLY) and ay > 3.82:
        return True
    w, d, z0, z1 = IMP
    if abs(ax - PX) < w / 2 - .03 and ay < d / 2 - .03 and z0 + .02 < z < z1 - .02:
        return True
    if 22.62 < ax < 32.58 and ay < 4.58 and 35.92 < z < 36.88:
        return True
    if ax < 23.58 and ay < 4.68 and zg(x) - .08 < z < zg(x) + .88:
        return True
    for w, d, z0, z1 in PLINTH:
        if abs(ax - PX) < w / 2 - .25 and ay < d / 2 - .25 and z0 + .02 < z < z1 - .02:
            return True
    return False


def cull(part, depth=.22):
    """Drop faces that are buried on every corner: interior joints, beds and faces under other stones."""
    part.calc_normals()
    keep = []
    for fi, f in enumerate(part.F):
        ps = [part.V[i] for i in f]
        n = Vector()
        for k in range(len(ps)):
            n += ps[k].cross(ps[(k + 1) % len(ps)])
        if n.length < 1e-9:
            continue
        n.normalize()
        c = sum(ps, Vector()) / len(ps)
        probes = [c] + [q + (c - q) * .06 for q in ps]
        if all(occupied(q + n * depth) for q in probes):
            continue
        keep.append(fi)
    part.F = [part.F[i] for i in keep]
    part.UV = [part.UV[i] for i in keep]
    part.fz = [part.fz[i] for i in keep]
    part.ft = [part.ft[i] for i in keep]
    part.N = None


# --------------------------------------------------------------------------- zones
def zone_wall(part, fi, n, c):
    if n.z > .6:
        return "lichen"                              # the snow cell: every ledge and course top carries frost
    if n.z < -.6:
        return "soot"
    if .3 < abs(n.y) < .93:
        return "soot"
    if c.z < 3.2:
        return "grime"
    return part.ft[fi]


def zone_ring(part, fi, n, c):
    if n.z > .6:
        return "lichen"
    if n.z < -.55 or .3 < abs(n.y) < .93:
        return "soot"
    if c.z < 3.2:
        return "grime"
    return part.ft[fi]


def zone_buttress(part, fi, n, c):
    if n.z > .45:
        return "lichen"                              # the weathered set-offs hold snow, read white from the ground
    if n.z < -.6 or .3 < abs(n.y) < .93 and abs(n.z) < .3:
        return "soot"
    if c.z < 3.2:
        return "grime"
    return "streak" if abs(n.y) > .9 else "seal_b"


def zone_impost(part, fi, n, c):
    if part.fract(fi):
        return "fracture"
    if n.z > .6:
        return "lichen"
    return "soot" if n.z < -.2 else "plinth_b"


def zone_coping(part, fi, n, c):
    if n.z < -.3:
        return "soot"
    return "lichen" if n.z > .8 else "roof"


def zone_pinnacle(part, fi, n, c):
    if n.z > .6:
        return "lichen"
    if n.z < -.3:
        return "soot"
    if c.z > 44.05:
        return "roof_b" if n.z > .8 else "roof"
    return "plinth" if 43.2 < c.z < 44.1 or c.z < 37.95 else "seal_b"


def zone_plinth(part, fi, n, c):
    if n.z > .6 and c.z > 0 and not part.fract(fi):
        return "lichen"                              # snow lies on the step treads above grade
    return seal.zone_plinth(part, fi, n, c)


def zone_snow(part, fi, n, c):
    return "lichen"


# --------------------------------------------------------------------------- pieces
def build_plinths(mat, coll):
    rng = random.Random(4101)
    p = seal.Part(f"{NAME}__Plinths", T)
    for sgn in (-1, 1):
        i0 = len(p.V)
        for w, d, z0, z1 in PLINTH:
            seal.block(p, w, d, z0, z1, e=18, sp=.8, bevel=.12)
        shift(p, sgn * PX, 0, i0)
    seal.erode(p, .05, .5, .025, 2.4, 4102, mask=lambda q, n: seal.sstep(-2.0, -1.7, q.z))
    seal.chips(p, rng, 14, (.08, .22), (.35, .8), ok=lambda q, n: q.z > -.2)
    cull(p)
    return [p.to_object(mat, coll, zone_plinth, drop=lambda c, n, t: c.z < -1.95 and n.z < -.9)]


def course_heights(rng, z0, z1, lo, hi):
    n = max(1, round((z1 - z0) / ((lo + hi) / 2)))
    hs = [rng.uniform(lo, hi) for _ in range(n)]
    k = (z1 - z0) / sum(hs)
    zs = [z0]
    for h in hs:
        zs.append(zs[-1] + h * k)
    zs[-1] = z1
    return zs


def joints(rng, xa, xb, first_min):
    """Joint positions from xa to xb; the first block is at least first_min long."""
    xs = [xa]
    x = xa
    while True:
        L = rng.uniform(3.1, 5.4)
        if not xs[1:]:
            L = max(L, first_min)
        if xb - (x + L) < 1.9:
            break
        x += L
        xs.append(x)
    xs.append(xb)
    return xs


def inner_edge(z0, z1):
    """Points up the inner end of the innermost right-hand block: the extrados arc, then x = 0 above its apex."""
    zs = list(np.linspace(z0, z1, 7))
    if z0 < APEX_X < z1:
        zs = sorted(set([z for z in zs if z < APEX_X] + [APEX_X, z1]))
    return [(kx(z), z) for z in zs]


def wall_blocks(seed):
    """Polygons (x, z) of every ashlar block, with a variant tag and a face jitter."""
    rng = random.Random(seed)
    zs = [Z0, 4.1, 6.6, ZS] + course_heights(rng, ZS, ZP, 2.1, 2.5)[1:] + [38.4, 40.8, 43.2, 45.6, ZG]
    blocks = []

    def add(poly):
        poly = dedupe(poly)
        if len(poly) >= 3 and abs(area2(poly)) > .08:
            r = rng.random()
            blocks.append((poly, "streak" if r < .14 else "seal_b" if r < .55 else "seal",
                           rng.uniform(-.04, .06), rng.uniform(-.04, .06), rng.uniform(.12, .17)))
    for z0, z1 in zip(zs, zs[1:]):
        if z0 >= APEX_X - 1e-6:                      # across the gable, above the arch
            xo = JX - (z0 - ZP) / KG
            xs = joints(rng, -xo, xo, 2.0)
            for xa, xb in zip(xs, xs[1:]):
                poly = [(xa, z0), (xb, z0), (xb, z1), (xa, z1)]
                poly = clip(clip(poly, KG, 1, ZP + JX * KG), -KG, 1, ZP + JX * KG)
                add(poly)
            continue
        for sgn in (-1, 1):
            if z1 <= ZS + 1e-6:
                xin, xo, edge = 26.0, WX, None
            else:
                edge = inner_edge(z0, z1)
                xin, xo = edge[0][0], (WX if z1 <= ZP + 1e-6 else JX)
            xs = joints(rng, xin, xo, 2.2)
            for k, (xa, xb) in enumerate(zip(xs, xs[1:])):
                if k == 0 and edge:
                    poly = [(edge[0][0], z0), (xb, z0), (xb, z1)] + [(x, z) for x, z in reversed(edge)]
                else:
                    poly = [(xa, z0), (xb, z0), (xb, z1), (xa, z1)]
                if z1 > ZP + 1e-6:
                    poly = clip(poly, KG, 1, ZP + JX * KG)
                add([(sgn * x, z) for x, z in poly])
    return blocks


WALL_SEED = 4201


def wall_side(poly):
    """Blocks whose centroid is left of the axis go to WallLeft; the rest (centre included) to WallRight."""
    return -1 if sum(x for x, _ in poly) / len(poly) < 0 else 1


def plan_walls():
    """Set the two wall halves' parts-list x extents from the block layout, before any geometry."""
    blocks = wall_blocks(WALL_SEED)
    for side, key in ((-1, "WallLeft"), (1, "WallRight")):
        xs = [x for poly, *_ in blocks if wall_side(poly) == side for x, _ in poly]
        lo, hi = list(PARTS[key]["min"]), list(PARTS[key]["max"])
        lo[0], hi[0] = round(min(xs), 3), round(max(xs), 3)
        PARTS[key]["min"], PARTS[key]["max"] = tuple(lo), tuple(hi)


def build_walls(mat, coll):
    out = []
    blocks = wall_blocks(WALL_SEED)
    for side, name in ((-1, "WallLeft"), (1, "WallRight")):
        solids = {"seal": seal.Solid(), "seal_b": seal.Solid(), "streak": seal.Solid()}
        for poly, tag, j0, j1, b in blocks:
            if wall_side(poly) != side:
                continue
            prism(solids[tag], poly, "y", -WY - j0, WY + j1, b)
        p = tagged(f"{NAME}__{name}", solids)
        cull(p)
        seal.erode(p, .035, .45, .02, 2.2, 4202 + side, mask=lambda q, n: 1.0 if abs(n.y) > .7 else .35)
        out.append(p.to_object(mat, coll, zone_wall))
    return out


def arc_pt(r, phi, sgn=1):
    return (sgn * (-E + r * cos(phi)), ZS + r * sin(phi))


def build_ring(mat, coll):
    solids = {"plinth": seal.Solid(), "plinth_b": seal.Solid()}
    phi_k = acos(E / RI) - radians(4.5)
    tags = ("plinth", "plinth_b")
    for sgn in (-1, 1):
        for k, (z0, z1) in enumerate(((Z0, 4.1), (4.1, 6.6), (6.6, ZS))):
            poly = [(sgn * JX, z0), (sgn * 26.2, z0), (sgn * 26.2, z1), (sgn * JX, z1)]
            prism(solids[tags[k % 2]], poly, "y", -RY, RY, .13)
        for i in range(9):
            a0, a1 = phi_k * i / 9, phi_k * (i + 1) / 9
            inner = [arc_pt(RI, a, sgn) for a in np.linspace(a0, a1, 3)]
            outer = [arc_pt(RV, a, sgn) for a in np.linspace(a1, a0, 3)]
            prism(solids[tags[(i + 1) % 2]], inner + outer, "y", -RY, RY, .14)
    r_in = [arc_pt(RIK, a) for a in np.linspace(phi_k, acos(E / RIK), 3)]
    r_out = [arc_pt(RK, a) for a in np.linspace(phi_k, acos(E / RK), 3)]
    mir = lambda q: (-q[0], q[1])  # noqa: E731
    key = r_in + [mir(q) for q in reversed(r_in[:-1])] + [mir(q) for q in r_out[:-1]] + list(reversed(r_out))
    prism(solids["plinth"], key, "y", -4.85, 4.85, .16)
    p = tagged(f"{NAME}__Ring", solids)
    cull(p)
    seal.erode(p, .03, .5, .015, 2.4, 4301, mask=lambda q, n: 1.0 if abs(n.y) > .7 else .4)
    return [p.to_object(mat, coll, zone_ring)]


def dense(spec, step=.85):
    """Insert rings so no lofted face is taller than step (keeps loft UVs inside the cell padding)."""
    out = [spec[0]]
    for a, b in zip(spec, spec[1:]):
        k = max(1, int(np.ceil(abs(b[2] - a[2]) / step)))
        for j in range(1, k + 1):
            t = j / k
            out.append(tuple(a[q] + (b[q] - a[q]) * t for q in range(3)))
    return out


def build_imposts(mat, coll):
    p = seal.Part(f"{NAME}__Imposts", T)
    w, d, z0, z1 = IMP
    spec = [(w - 1.3, d - 1.3, z0), (w - 1.2, d - 1.2, z0 + .2), (w - .8, d - .8, z0 + .45), (w - .3, d - .3, z0 + .7),
            (w, d, z0 + .85), (w, d, z1)]
    for sgn in (-1, 1):
        i0 = len(p.V)
        seal.profile_loft(p, dense(spec, .3), 20, 120, sp=.6)
        shift(p, sgn * PX, 0, i0)
    # Whole bands: no chips and no buried-face cull, which opened the band where it runs into the jamb stones.
    return [p.to_object(mat, coll, zone_impost)]


def build_buttresses(mat, coll):
    s = seal.Solid()
    for sx in (-1, 1):
        for sy in (-1, 1):
            poly = [(sy * y, z) for y, z in BUT_POLY]
            x0, x1 = (BUT_X if sx > 0 else (-BUT_X[1], -BUT_X[0]))
            prism(s, poly, "x", x0, x1, .13)
    p = seal.part_from_solid(f"{NAME}__Buttresses", s, T, STEP)
    cull(p)
    seal.erode(p, .03, .5, .015, 2.4, 4501)
    return [p.to_object(mat, coll, zone_buttress)]


def build_coping(mat, coll):
    s = seal.Solid()
    for sgn in (-1, 1):
        cap = [(sgn * 22.6, 35.9), (sgn * 32.6, 35.9), (sgn * 32.6, 36.9), (sgn * 22.6, 36.9)]
        prism(s, cap, "y", -4.6, 4.6, .15)
        x1 = 23.6
        slab = [(0, zg(0) - .1), (sgn * x1, zg(x1) - .1), (sgn * x1, zg(x1) + .9), (0, zg(0) + .9)]
        prism(s, slab, "y", -4.7, 4.7, .14)
    p = seal.part_from_solid(f"{NAME}__Coping", s, T, STEP)
    cull(p)
    seal.erode(p, .025, .5, .012, 2.4, 4601)
    return [p.to_object(mat, coll, zone_coping)]


def sphere(p, c, r, N=24):
    prof = [(r * sin(pi * k / 10), -r * cos(pi * k / 10)) for k in range(11)]
    prof[0], prof[-1] = (0, -r), (0, r)
    seal.lathe(p, prof, c, Vector((0, 0, 1)), N)


def build_pinnacles(mat, coll):
    p = seal.Part(f"{NAME}__Pinnacles", T)
    spec = [(5.4, 5.4, 36.8), (5.4, 5.4, 37.55), (5.1, 5.1, 37.75), (4.4, 4.4, 37.95), (4.4, 4.4, 43.2),
            (4.9, 4.9, 43.45), (5.0, 5.0, 43.8), (4.6, 4.6, 44.05), (4.3, 4.3, 44.1), (3.4, 3.4, 45.6),
            (2.4, 2.4, 47.1), (1.4, 1.4, 48.6), (.6, .6, 49.8), (.3, .3, 50.2)]
    for sgn in (-1, 1):
        i0 = len(p.V)
        seal.profile_loft(p, dense(spec), 14, 96, sp=.5)
        sphere(p, Vector((0, 0, 50.55)), .45)
        shift(p, sgn * PX, 0, i0)
    fin = [(1.6, 2.2, 48.3), (1.6, 2.2, 49.4), (1.9, 2.5, 49.55), (1.9, 2.5, 49.75), (1.3, 1.3, 49.85)]
    seal.profile_loft(p, dense(fin), 14, 48, sp=.4)
    sphere(p, Vector((0, 0, 50.4)), .62)
    # A gablet on each face of each pinnacle's shaft, its apex tucked under the cornice: the gothic break in the shaft.
    g = seal.Solid()
    for sgn in (-1, 1):
        cx = sgn * PX
        for side in (-1, 1):
            prism(g, [(cx - 1.2, 40.9), (cx + 1.2, 40.9), (cx + 1.2, 42.45), (cx, 43.7), (cx - 1.2, 42.45)], "y",
                  *sorted((side * 2.0, side * 2.55)), .08)
            prism(g, [(-1.2, 40.9), (1.2, 40.9), (1.2, 42.45), (0, 43.7), (-1.2, 42.45)], "x",
                  *sorted((cx + side * 2.0, cx + side * 2.55)), .08)
    p.absorb(seal.part_from_solid("gablets", g, T, STEP))
    cull(p)
    return [p.to_object(mat, coll, zone_pinnacle)]


def build_snow(mat, coll):
    p = seal.Part(f"{NAME}__Snow", T)
    F = seal.fractions(112)
    for sgn in (-1, 1):
        i0 = len(p.V)
        # The cap overhangs the pier's coping by about 0.2 and its lip hangs below the coping's top: white from below.
        rings = [seal.ring_pts(F, 10.2, 9.4, 18, 36.6), seal.ring_pts(F, 10.42, 9.62, 18, 36.8),
                 seal.ring_pts(F, 10.38, 9.58, 18, 37.0), seal.ring_pts(F, 9.9, 9.1, 14, 37.2),
                 seal.ring_pts(F, 8.8, 8.1, 10, 37.34), seal.ring_pts(F, 7.4, 6.9, 8, 37.44),
                 seal.ring_pts(F, 6.1, 6.1, 8, 37.56), seal.ring_pts(F, 5.5, 5.5, 10, 37.62), seal.ring_pts(F, 4.9, 4.9, 12, 37.4)]
        p.loft(rings)
        shift(p, sgn * PX, 0, i0)
    s = seal.Solid()
    for sgn in (-1, 1):
        a, b = 1.0, 22.4
        band = [(sgn * a, zg(a) + .7), (sgn * b, zg(b) + .7), (sgn * b, zg(b) + 1.16), (sgn * a, zg(a) + 1.3)]
        prism(s, band, "y", -4.88, 4.88, .26)            # overhangs the coping's 4.7 so its edge shows from the way
    p.absorb(seal.part_from_solid("snow_band", s, T, STEP))
    seal.erode(p, .07, .7, .03, 2.6, 4701, mask=lambda q, n: 1.0 if n.z > .2 else .4)
    return [p.to_object(mat, coll, zone_snow, drop=lambda c, n, t: n.z < -.6)]


def build_emblem(mat, coll):
    p = seal.Part(f"{NAME}__Emblem", seal.T_BRONZE)
    for sy in (-1, 1):
        yc = sy * (WY + .15)
        c = Vector((0, yc, EMB_Z))
        seal.torus(p, c, Vector((1, 0, 0)), Vector((0, 0, 1)), EMB_R, .2, 72, 10)
        seal.torus(p, c, Vector((1, 0, 0)), Vector((0, 0, 1)), EMB_R - .55, .09, 56, 8)
        seal.lathe(p, [(.62, -.05), (.64, .25), (.52, .38), (.26, .46), (0, .48)], Vector((0, sy * (WY - .02), EMB_Z)),
                   Vector((0, sy, 0)), 32)
        for k in range(8):
            a = 2 * pi * k / 8 + pi / 8
            d = Vector((cos(a), 0, sin(a)))
            seal.lathe(p, [(.1, 0), (.1, 1.78), (.06, 1.86), (0, 1.88)], c + d * .45, d, 10)
    return [p.to_object(mat, coll, seal.zone_bronze)]


def build_bell(mat, coll):
    p = seal.Part(f"{NAME}__Bell", seal.T_BRONZE)
    up, down = Vector((0, 0, 1)), Vector((0, 0, -1))
    seal.lathe(p, [(.16, 0), (.16, .9), (.22, .95), (.22, 1.05), (.16, 1.1), (.14, 1.2), (0, 1.21)],
               Vector((0, 0, 34.75)), down, 16)
    seal.torus(p, Vector((0, 0, 33.2)), Vector((1, 0, 0)), Vector((0, 0, 1)), .36, .075, 28, 8)
    seal.torus(p, Vector((0, 0, 32.82)), Vector((0, 1, 0)), Vector((0, 0, 1)), .28, .075, 24, 8)
    bell = [(0, 32.3), (.45, 32.25), (.68, 31.9), (.8, 31.3), (.9, 30.6), (1.05, 30.1), (1.14, 29.86), (1.31, 29.86),
            (1.32, 29.92), (1.24, 30.08), (1.08, 30.5), (.96, 31.0), (.9, 31.6), (.84, 32.1), (.72, 32.38),
            (.5, 32.5), (0, 32.52)]
    seal.lathe(p, bell, Vector((0, 0, 0)), up, 48)
    seal.lathe(p, [(.06, 32.35), (.06, 30.62), (0, 30.6)][::-1], Vector((0, 0, 0)), up, 8)
    sphere(p, Vector((0, 0, 30.42)), .2, 12)
    return [p.to_object(mat, coll, seal.zone_bronze)]


BUILDERS = [("Plinths", build_plinths, "stone"), (("WallLeft", "WallRight"), build_walls, "stone"),
            ("Ring", build_ring, "stone"), ("Imposts", build_imposts, "stone"), ("Buttresses", build_buttresses, "stone"),
            ("Coping", build_coping, "stone"), ("Pinnacles", build_pinnacles, "stone"), ("Snow", build_snow, "stone"),
            ("Emblem", build_emblem, "bronze"), ("Bell", build_bell, "bronze")]


# --------------------------------------------------------------------------- checks
def run_checks(objs):
    dg = bpy.context.evaluated_depsgraph_get()
    trees = {k: BVHTree.FromObject(o, dg) for k, o in objs.items()}
    hard, notes = [], {}
    allco = np.vstack([np.array([tuple(v.co) for v in o.data.vertices]) for o in objs.values()])
    lo, hi = allco.min(0), allco.max(0)
    notes["height_above_grade"] = round(float(hi[2]), 3)
    notes["depth_below_grade"] = round(float(-lo[2]), 3)
    notes["footprint"] = [round(float(hi[0] - lo[0]), 3), round(float(hi[1] - lo[1]), 3)]
    if not 50.5 <= hi[2] <= 51.6:
        hard.append(f"height {hi[2]:.2f} outside 50.5-51.6")
    if lo[2] < -2.0 - 1e-3:
        hard.append(f"base reaches {lo[2]:.2f}, below -2")
    if notes["footprint"][0] > 66.2 or notes["footprint"][1] > 15.4:
        hard.append("footprint wider than 66.2 x 15.4")

    def hit(o, d, dist):
        for t in trees.values():
            if t.ray_cast(o, d, dist)[0] is not None:
                return True
        return False
    # The way passes: rays along +Y through the opening, from grade to 0.6 under the intrados.
    blocked, rays = [], 0
    for x in np.arange(-21.9, 21.95, 1.0):
        zt = ZS + sqrt(max(0.0, RI ** 2 - (abs(x) + E) ** 2)) if abs(x) < JX else ZS
        for z in np.arange(.3, zt - .6, 1.0):
            if abs(x) < 1.6 and z > 29.4:
                continue                           # the bell hangs on the axis, 26 studs over the way
            rays += 1
            if hit(Vector((x, -30, z)), Vector((0, 1, 0)), 60):
                blocked.append((round(float(x), 1), round(float(z), 1)))
    notes["passage_rays"] = {"cast": rays, "blocked": len(blocked), "first": blocked[:6]}
    if blocked:
        hard.append(f"{len(blocked)} of {rays} rays through the opening are blocked")
    # The bell stays above head and eye height and clear of the intrados.
    bell = objs["Bell"]
    bz = min((bell.matrix_world @ v.co).z for v in bell.data.vertices)
    notes["bell_lowest_z"] = round(bz, 3)
    if bz < 25:
        hard.append("the bell hangs below 25 studs")
    gaps = {}
    for k, spec in PARTS.items():
        par = spec["parent"]
        if par:
            pars = par if isinstance(par, tuple) else (par,)
            ov = sum(len(trees[k].overlap(trees[q])) for q in pars)
            gaps[f"{k}->{'|'.join(pars)}"] = "touching" if ov else "GAP"
            if not ov:
                hard.append(f"{k} does not touch {' or '.join(pars)}")
    notes["parent_contact"] = gaps
    zf = {}
    keys = list(objs)
    for i, a in enumerate(keys):
        me = objs[a].data
        for b in keys[i + 1:]:
            cnt = 0
            for poly in me.polygons:
                loc, nrm, idx, dd = trees[b].find_nearest(poly.center, .003)
                if loc is not None and abs(nrm.dot(poly.normal)) > .999:
                    cnt += 1
            if cnt:
                zf[f"{a}/{b}"] = cnt
    notes["coplanar_face_pairs"] = zf
    if zf:
        hard.append(f"coplanar faces between parts: {zf}")
    return hard, notes


# --------------------------------------------------------------------------- renders
def render_all(objs):
    scene = bpy.context.scene
    seal.setup_scene(scene)
    helpers = seal.collection("COL_Render_Helpers")
    bpy.ops.mesh.primitive_plane_add(size=1, location=(0, 0, 0))
    g = bpy.context.active_object
    g.name, g.scale = "Ground", (1800, 1800, 1)
    for c in g.users_collection:
        c.objects.unlink(g)
    helpers.objects.link(g)
    g.data.materials.append(seal.flat_mat("MAT_Ground_Snow", (.55, .57, .60), rough=.9))
    bpy.ops.mesh.primitive_plane_add(size=1, location=(0, 0, .02))
    w = bpy.context.active_object
    w.name, w.scale = "Way", (44, 1600, 1)
    for c in w.users_collection:
        c.objects.unlink(w)
    helpers.objects.link(w)
    w.data.materials.append(seal.flat_mat("MAT_Way", (.20, .19, .18), rough=.95))
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 820, 140))
    tw = bpy.context.active_object
    tw.name, tw.scale = "Tower_Standin", (40, 40, 370)
    for c in tw.users_collection:
        c.objects.unlink(tw)
    helpers.objects.link(tw)
    tw.data.materials.append(seal.flat_mat("MAT_Tower", (.16, .16, .17), rough=.9))
    fig = seal.scale_figure(helpers)
    cam = bpy.data.objects.new("CAM_Gate", bpy.data.cameras.new("CAM_Gate"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    lums = {}
    seal.move(fig, (8.0, -3.0, 0))
    lums["front"] = seal.shoot(scene, cam, f"{NAME}_front.png", Vector((0, -78, 8)), (0, 0, 24), 35, (1600, 1100))
    lums["three_quarter"] = seal.shoot(scene, cam, f"{NAME}_three_quarter.png", Vector((52, -62, 12)), (0, 0, 22), 35,
                                       (1600, 1100))
    seal.move(fig, (-6.0, -14.0, 0))
    lums["axis"] = seal.shoot(scene, cam, f"{NAME}_axis_view.png", Vector((2, -46, 5.5)), (0, 400, 60), 22, (1600, 1000))
    for o in fig:
        o.hide_render = True
    lums["springing"] = seal.shoot(scene, cam, f"{NAME}_springing_detail.png", Vector((13, -17, 7)), (25, -4, 9), 40,
                                   (1280, 960))
    lums["keystone"] = seal.shoot(scene, cam, f"{NAME}_keystone_bell.png", Vector((7, -19, 25)), (0, 0, 35), 40,
                                  (1280, 960))
    return lums


# --------------------------------------------------------------------------- main
def main():
    ver = bpy.app.version_string
    if not ver.startswith(seal.BLENDER):
        raise RuntimeError(f"Written for Blender {seal.BLENDER}, running {ver}")
    WORK.mkdir(parents=True, exist_ok=True)
    RENDERS.mkdir(parents=True, exist_ok=True)
    plan_walls()
    (WORK / "parts.json").write_text(json.dumps({"units": "studs", "tolerance": TOL, "parts": PARTS}, indent=2) + "\n",
                                     encoding="utf-8")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats = make_materials()
    coll = seal.collection("COL_" + NAME)
    objs, subs, mismatch = {}, [], []
    for keys, fn, kind in BUILDERS:
        keys = keys if isinstance(keys, tuple) else (keys,)
        for key, obj in zip(keys, fn(mats[kind], coll)):
            tris, lo, hi, _ = seal.mesh_info(obj)
            objs[key] = obj
            exp_lo, exp_hi = np.array(PARTS[key]["min"]), np.array(PARTS[key]["max"])
            dev = float(max(np.abs(lo - exp_lo).max(), np.abs(hi - exp_hi).max()))
            if dev > TOL:
                mismatch.append(f"{key}: bounds differ from the parts list by {dev:.2f} ({lo.round(2)} to {hi.round(2)})")
            subs.append({"name": obj.name, "material": obj.data.materials[0].name, "triangles": tris,
                         "bounds_min": [round(float(v), 3) for v in lo], "bounds_max": [round(float(v), 3) for v in hi],
                         "parts_list_deviation": round(dev, 3), "topology": seal.topology(obj)})
            print(f"GATE {obj.name}: {tris} triangles, bounds {lo.round(2)} to {hi.round(2)}, deviation {dev:.2f}",
                  flush=True)
    hard, notes = run_checks(objs)
    hard += mismatch
    for s in subs:
        if s["topology"]["flipped_edges"]:
            hard.append(f"{s['name']}: {s['topology']['flipped_edges']} edges with flipped winding")
    print("GATE checks: " + json.dumps(notes), flush=True)
    path = WORK / f"{NAME}.glb"
    seal.export_glb(list(objs.values()), path)
    allco = np.vstack([np.array([tuple(v.co) for v in o.data.vertices]) for o in objs.values()])
    lo, hi = allco.min(0), allco.max(0)
    piece = {"name": NAME, "glb": path.relative_to(ROOT).as_posix(), "glb_bytes": path.stat().st_size,
             "triangles": sum(s["triangles"] for s in subs), "sub_meshes": subs,
             "bounds_min": [round(float(v), 3) for v in lo], "bounds_max": [round(float(v), 3) for v in hi],
             "size": [round(float(h - l), 3) for l, h in zip(lo, hi)]}
    if not os.environ.get("GATE_NO_RENDER"):
        piece["render_mean_luminance"] = render_all(list(objs.values()))
    manifest = {"units": "studs (1 Blender unit)", "blender": ver,
                "axes": "Blender X across the way (span), Y along it (through the opening), Z up; GLB is Y up; "
                        "Roblox local = (-x, z, y), so the opening faces local +-Z",
                "grade_local_z": 0, "pivot": "base centre",
                "opening": {"clear_half_span": JX, "springing_z": ZS, "intrados_apex_z": round(APEX_I, 3),
                            "arc_centres_x": [-E, E], "intrados_radius": RI, "bed_half_width_clear": 22.0,
                            "bell_lowest_z": notes.get("bell_lowest_z")},
                "atlas": "GateArch_{Albedo,Normal,Roughness,Metalness}_2048.png, the region seal atlas with its lichen "
                         f"cell repainted as snow; stone {T:g} studs per tile, bronze {seal.T_BRONZE:g}",
                "parts_list": (WORK / "parts.json").relative_to(ROOT).as_posix(),
                "pieces": [piece], "checks": notes, "failures": hard}
    manifest["reimport"] = seal.reimport(path)
    (WORK / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    print(f"GATE reimport: {json.dumps(manifest['reimport'])}", flush=True)
    if hard:
        raise RuntimeError("GATE checks failed: " + "; ".join(hard))
    print("GATE done", flush=True)


if __name__ == "__main__":
    main()
