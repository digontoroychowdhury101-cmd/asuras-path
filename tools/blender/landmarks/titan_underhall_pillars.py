"""Titan Underhall kit, piece 1: the hall's granite pillars (outputs/boss-integration-2026-12-03/titan-underhall/BRIEF.md).

  blender -b --python-exit-code 1 -P tools/blender/landmarks/titan_underhall_pillars.py -- [out_dir]
  default out_dir: assets/source/landmarks/titan_underhall_kit     env: UHP_MODE=clay|bake  UHP_PIECES=Standing,Snapped,Fallen

The hall lies under the Bellwood shelf, so its pillars come from the same quarry as the Bellwood colonnade, older and wetter.
  Standing: 50 tall, the four ring pillars that steer the Colossus (BossBodies.pillars). A stepped 11 x 11 plinth, a heavy
            torus base, seven settled drums (radius 4.2 at the foot, 3.95 under the neck) with sunken joints, a cushion
            capital under a square abacus. One carved band on the third drum: seven shallow bowls round the shaft, the table
            of seven bowls the vow-holders were fed at. The bowls are cut into the surface, so they live in the bake.
  Snapped:  the plinth and three drums, the fourth sheared across in a climbing break with a stepped ledge (crest about
            26), two spalls on the floor. An iron collar sits round the second drum with a stub of chain hanging from its
            staple.
  Fallen:   a pillar that came down along +X: a sheared stump on the plinth at the origin, the drums spread and turned on
            the floor, the capital farthest out, on its side, its abacus with a corner sheared off.
Hard-surface LOW -> HIGH (subdivided, chipped, pitted; snapped faces roughened; the bowl band carved) -> vesp_bake per role
on CC0 Poly Haven bases (outputs/vesperhold/THIRD_PARTY.md):
  Stone   rock_04, grey-green Bellwood granite (no block pattern: the drums are monoliths), moss on top faces   (collision: primitives in the manifest)
  Iron    metal_plate_02, rust                                                  (no collision)
Units studs, Z up. Pivot: the plinth's foot centre on the hall floor (z = 0). Manifest colliders are in piece space (Z up);
a Cylinder's size[0] is its length along its own local X, as Roblox reads a cylinder Part.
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
from mathutils import Matrix, Vector  # noqa: E402

import bellwood_temple_hall as H  # noqa: E402  (objects / src)
import vesperhold_figures as FG  # noqa: E402
import vesperhold_gargoyles as G  # noqa: E402
from lobby_kit_geo import Mesh  # noqa: E402
from vesperhold_figures import log  # noqa: E402

ROOT = HERE.parents[2]
BUILDER = "tools/blender/landmarks/titan_underhall_pillars.py (win, hard-surface drums + carved bowl band + Cycles bake)"

HEIGHT = 50.0  # plinth foot to abacus top
R0, R1 = 4.2, 3.95  # shaft radius at the foot, under the neck
FOOT = 3.9  # shaft starts above the plinth steps and the torus base
CAP = 5.2  # cushion capital + abacus above the shaft
DRUMS = 7
SEGS = 32
BAND = 2  # the bowl band is on this drum (0 = lowest)
BOWLS = 7


class Piece:
    def __init__(self, name, roles):
        self.name, self.roles = name, roles
        self.meshes = {}
        self.drums = []  # (M, z0, z1) per drum in its own frame
        self.band = []  # (M, z) centre of a bowl band
        self.breaks = []  # (point, radius) snapped stone, roughened in high()
        self.colliders = []  # primitive colliders in piece space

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


def shaft_r(z):
    t = max(0.0, min(1.0, (z - FOOT) / (HEIGHT - CAP - FOOT)))
    return R0 + (R1 - R0) * t + 0.08 * math.sin(math.pi * t)  # slight entasis


def plinth(pc, M, rng):
    s = pc.m("Stone")
    j = lambda a: rng.uniform(-a, a)  # noqa: E731
    s.box((0, 0, 0.8), (11.0, 11.0, 1.6), M @ rot(rz=j(0.02)), bevel=0.3)
    s.box((0, 0, 2.05), (9.8, 9.8, 0.9), M @ rot(rz=j(0.03)), bevel=0.18)
    s.lathe([(4.85, 2.5), (5.0, 2.75), (5.0, 3.05), (4.7, 3.35), (4.45, 3.45), (4.5, 3.6), (R0 + 0.06, 3.8), (R0, FOOT)],
            SEGS, M)  # heavy torus and a fillet
    pc.collider("Box", (11.0, 11.0, 2.5), M @ T(0, 0, 1.25))


def drum_profile(z0, z1, rng, top=None):
    """A drum from z0 to z1: each end is pinched in (a sunken bed joint), the face between is hammer-dressed. The lathe
    caps both ends flat unless `top` closes the profile to the axis."""
    pts = []
    n = 6
    for k in range(n + 1):
        z = z0 + (z1 - z0) * k / n
        r = shaft_r(z) + rng.uniform(-0.035, 0.035)
        if k == 0 or k == n:
            r -= 0.16
        pts.append((r, z))
    pts.insert(1, (shaft_r(z0) - 0.04, z0 + 0.12))  # round the arrises into the joint
    pts.insert(-1, (shaft_r(z1) - 0.04, z1 - 0.12))
    if top is not None:
        pts.append((0.0, top))
    return pts


def drums(pc, M, rng, upto=None):
    """Seven drums on the plinth, each settled a little off true. upto = number of whole drums left standing."""
    s = pc.m("Stone")
    j = lambda a: rng.uniform(-a, a)  # noqa: E731
    h = (HEIGHT - CAP - FOOT) / DRUMS
    count = DRUMS if upto is None else upto
    for k in range(count):
        z0, z1 = FOOT + k * h, FOOT + (k + 1) * h
        D = M @ T(j(0.06), j(0.06), 0) @ rot(rz=j(0.2))
        s.lathe(drum_profile(z0, z1, rng), SEGS, D, phase=rng.random())
        pc.drums.append((D, z0, z1))
        if k == BAND:
            pc.band.append((D, (z0 + z1) / 2))
    return FOOT + count * h


def capital(pc, M, rng, top, broken=False):
    """A cushion capital: a collar, then the shaft swelling into a block that squares off under a heavy abacus.
    broken: the abacus lost a corner in the fall, sheared along a ragged line that high() roughens."""
    s = pc.m("Stone")
    rt = shaft_r(top)
    s.lathe([(rt - 0.16, top), (rt + 0.18, top + 0.12), (rt + 0.25, top + 0.45), (rt + 0.05, top + 0.6),
             (rt + 0.1, top + 1.0), (rt + 0.55, top + 1.7), (rt + 1.1, top + 2.4), (rt + 1.35, top + 2.85),
             (0.0, top + 2.85)], SEGS, M)
    s.box((0, 0, top + 3.15), (8.4, 8.4, 0.7), M @ rot(rz=rng.uniform(-0.03, 0.03)), bevel=0.25)
    if not broken:
        s.box((0, 0, top + 4.2), (10.2, 10.2, 1.4), M @ rot(rz=rng.uniform(-0.03, 0.03)), bevel=0.3)
        return top + CAP - 0.3
    a, b = (5.1, -0.6 + rng.uniform(-0.4, 0.4)), (0.4 + rng.uniform(-0.4, 0.4), 5.1)
    cut = [(a[0] + (b[0] - a[0]) * t + rng.uniform(-0.35, 0.35) * (t * (1 - t) * 4),
            a[1] + (b[1] - a[1]) * t + rng.uniform(-0.35, 0.35) * (t * (1 - t) * 4)) for t in (0.0, 0.2, 0.4, 0.6, 0.8, 1.0)]
    s.prism([(-5.1, -5.1), (5.1, -5.1)] + cut + [(-5.1, 5.1)], depth=1.4, M=M @ T(0, 0, top + 3.5))
    pc.breaks.append((M @ Vector(((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, top + 4.2)), 3.2))
    return top + CAP - 0.3


def snapped_top(pc, M, rng, top, spalls=2):
    """The fourth drum sheared across. The break climbs from one side to the other and stands up in a ledge where the
    stone split along its bedding; the face is faceted, not rounded, and meets the shaft at a hard arris (its own
    vertices, so smooth shading cannot round it). Two spalls from it lie on the floor."""
    s = pc.m("Stone")
    j = lambda a: rng.uniform(-a, a)  # noqa: E731
    segs, a0 = 48, rng.uniform(0, 2 * math.pi)
    low, rise = top + 0.6, 2.4  # lowest point of the break and its climb across the diameter
    ledge = a0 + math.pi + j(0.4)  # the high side keeps a standing ledge
    rhos = (1.0, 0.86, 0.7, 0.52, 0.34, 0.17, 0.05)
    ths = [2 * math.pi * k / segs for k in range(segs)]
    jag = {(i, k): rng.uniform(-1, 1) for i in range(len(rhos)) for k in range(segs)}

    def h(i, k):
        rho, th = rhos[i], ths[k]
        z = low + rise * 0.5 * (1 + rho * math.cos(th - a0))
        d = math.cos(th - ledge) * rho  # the ledge: a near-vertical scarp where d crosses 0.35
        z += 1.5 / (1 + math.exp(-(d - 0.35) * 18))
        z += 0.3 * abs(math.sin(3.0 * th + 4.0 * rho + a0))  # ridged conchoidal ripples
        return z + 0.16 * jag[(i, k)] * (0.4 + rho)

    rim = [h(0, k) for k in range(segs)]
    side = []
    for zf, inset in ((0.0, 0.16), (0.12, 0.04)):
        r = shaft_r(top + zf) - inset
        side.append([M @ Vector((r * math.cos(t), r * math.sin(t), top + zf)) for t in ths])
    for f in (0.4, 0.8, 1.0):  # the side, straight up to the arris
        side.append([M @ Vector((shaft_r(top) * math.cos(t), shaft_r(top) * math.sin(t), top + 0.12 + (rim[k] - top - 0.12) * f))
                     for k, t in enumerate(ths)])
    s.grid(side, wrap=True)
    face = []
    for i, rho in enumerate(rhos):
        r = shaft_r(top) * rho
        face.append([M @ Vector((r * math.cos(t), r * math.sin(t), h(i, k))) for k, t in enumerate(ths)])
    s.grid(face, wrap=True, expect=M.to_3x3() @ Vector((0, 0, 1)))
    s.poly(face[-1])
    for k in range(spalls):  # spalls on the floor past the plinth, on the low side where they dropped
        a = a0 + j(0.9)
        d, th = rng.uniform(6.6, 7.6), rng.uniform(0.7, 1.0)
        R = T(d * math.cos(a), d * math.sin(a), th / 2 - 0.08) @ rot(rx=j(0.12), ry=j(0.12), rz=a + j(0.6))
        s.box((0, 0, 0), (rng.uniform(1.4, 2.2), rng.uniform(1.0, 1.6), th), R, bevel=0.15)
    pc.breaks.append((M @ Vector((0, 0, low + rise / 2 + 0.6)), 4.2))
    return low + rise + 2.2


def chain_link(s, M, length=1.6, width=0.9, thick=0.22, segs=12):
    """One oval link in its local XZ plane (long axis Z), a hexagonal tube swept round the oval."""
    path = [M @ Vector(((width / 2) * math.cos(2 * math.pi * k / segs), 0, (length / 2) * math.sin(2 * math.pi * k / segs)))
            for k in range(segs + 1)]
    ring = [(thick * math.cos(2 * math.pi * k / 6), thick * math.sin(2 * math.pi * k / 6)) for k in range(6)]
    s.sweep(ring, path, up=(M.to_3x3() @ Vector((0, 1, 0))), caps=False)


def collar(pc, D, z, rng):
    """A forged iron collar round the drum at height z, a staple block on its face and four links hanging from it."""
    s = pc.m("Iron")
    r = shaft_r(z) + 0.05
    s.lathe([(r - 0.02, z - 0.55), (r + 0.28, z - 0.5), (r + 0.34, z - 0.25), (r + 0.34, z + 0.25), (r + 0.28, z + 0.5),
             (r - 0.02, z + 0.55)], SEGS, D, caps=(False, False))
    a = rng.uniform(0, 2 * math.pi)
    face = D @ rot(rz=a) @ T(r + 0.34, 0, z)
    s.box((0.25, 0, 0), (0.5, 1.2, 0.5), face, bevel=0.06)
    link = face @ T(0.55, 0, -0.9)
    for k in range(4):
        chain_link(s, link @ rot(rz=(math.pi / 2) * (k % 2)) @ rot(ry=rng.uniform(-0.12, 0.12)))
        link = link @ T(0, 0, -1.3)


def standing(pc, rng):
    M = rot(ry=math.radians(0.6), rz=rng.uniform(0, 0.4))
    plinth(pc, Matrix.Identity(4), rng)
    top = drums(pc, M, rng)
    end = capital(pc, M, rng, top)
    pc.collider("Cylinder", (HEIGHT - 2.5, R0 * 2, R0 * 2), M @ T(0, 0, 2.5 + (HEIGHT - 2.5) / 2) @ rot(ry=math.pi / 2))
    pc.collider("Box", (10.2, 10.2, 2.1), M @ T(0, 0, HEIGHT - 1.05))
    return end


def snapped(pc, rng):
    M = rot(ry=math.radians(1.2), rz=rng.uniform(0, 0.4))
    plinth(pc, Matrix.Identity(4), rng)
    top = drums(pc, M, rng, upto=3)
    crest = snapped_top(pc, M, rng, top)
    D, z0, z1 = pc.drums[1]
    collar(pc, D, (z0 + z1) / 2 + 0.6, rng)
    pc.collider("Cylinder", (crest - 3.0, R0 * 2, R0 * 2), M @ T(0, 0, 2.5 + (crest - 3.0) / 2) @ rot(ry=math.pi / 2))
    return crest


def fallen(pc, rng):
    """It came down along +X: a stump on the plinth at the origin, the other drums spread and turned on the floor."""
    s = pc.m("Stone")
    j = lambda a: rng.uniform(-a, a)  # noqa: E731
    plinth(pc, Matrix.Identity(4), rng)
    h = (HEIGHT - CAP - FOOT) / DRUMS
    D0 = rot(rz=j(0.2))
    stump = snapped_top(pc, D0, rng, FOOT, spalls=0) - 2.2  # the first drum, sheared like the snapped pillar's
    pc.drums.append((D0, FOOT, stump))
    pc.collider("Cylinder", (stump - 2.5, R0 * 2, R0 * 2), T(0, 0, 2.5 + (stump - 2.5) / 2) @ rot(ry=math.pi / 2))
    x = 6.5
    for k in range(1, DRUMS):
        z0, z1 = FOOT + k * h, FOOT + (k + 1) * h
        r = shaft_r((z0 + z1) / 2)
        x += j(0.8) + (1.4 if k in (3, 5) else 0.35)
        y = j(2.2) + (2.5 if k == 4 else 0.0)
        yaw, roll = j(0.35), rng.uniform(0, 2 * math.pi)
        at = T(x + h / 2, y, r - 0.15) @ rot(rz=yaw)
        D = at @ rot(rx=roll) @ rot(ry=math.pi / 2) @ T(0, 0, -(z0 + z1) / 2)  # lying, axis along X, on its side
        s.lathe(drum_profile(z0, z1, rng), SEGS, D)
        pc.drums.append((D, z0, z1))
        if k == BAND:
            pc.band.append((D, (z0 + z1) / 2))
        pc.collider("Cylinder", (h, 2 * r, 2 * r), at)
        x += h
    # the capital went farthest: on its side, abacus outboard and neck back toward the drums, turned off the line of
    # the fall and rolled onto an abacus corner, which is sunk a little into the floor
    tc = HEIGHT - CAP
    C = T(x + 3.4, j(1.0), 0) @ rot(rz=0.45 + j(0.1)) @ rot(ry=math.radians(86)) @ rot(rz=0.38) @ T(0, 0, -tc)
    probe = [Vector((sx * 5.1, sy * 5.1, tc + zz)) for sx in (-1, 1) for sy in (-1, 1) for zz in (3.5, 4.9)]
    probe += [Vector((5.4 * math.cos(q), 5.4 * math.sin(q), tc + 2.85)) for q in [2 * math.pi * i / 16 for i in range(16)]]
    C = T(0, 0, -0.3 - min((C @ v).z for v in probe)) @ C
    capital(pc, C, rng, HEIGHT - CAP, broken=True)
    pc.collider("Box", (10.2, 10.2, 5.2), C @ T(0, 0, HEIGHT - CAP + 2.6))
    return 10.0


PIECES = {"Standing": ("Underhall_PillarStanding", standing, ("Stone",)),
          "Snapped": ("Underhall_PillarSnapped", snapped, ("Stone", "Iron")),
          "Fallen": ("Underhall_PillarFallen", fallen, ("Stone",))}

MAX_EDGE = 0.3  # HIGH subdivision (studs)
FINE = 0.09  # on the bowl band: a bowl's rim is about 0.18 wide


def near_band(co, bands, pad=0.5, half=2.0):
    hit = np.zeros(len(co), bool)
    for M, zc in bands:
        inv = np.array(M.inverted())
        loc = co @ inv[:3, :3].T + inv[:3, 3]
        hit |= (np.abs(np.hypot(loc[:, 0], loc[:, 1]) - shaft_r(zc)) < pad) & (np.abs(loc[:, 2] - zc) < half)
    return hit


def high(lo, seed, bands=(), breaks=(), stone=True):
    """HIGH = LOW subdivided to MAX_EDGE (FINE on the bowl band), chipped arrises and pitting; snapped faces roughened."""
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
    for _ in range(3 if bands else 0):
        bm.verts.index_update()
        hit = near_band(np.array([v.co for v in bm.verts]), bands)
        long = [e for e in bm.edges if e.calc_length() > FINE and (hit[e.verts[0].index] or hit[e.verts[1].index])]
        if not long:
            break
        bmesh.ops.subdivide_edges(bm, edges=long, cuts=1, use_grid_fill=True)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    me.shade_smooth()
    if stone:
        FG.weather(ob, chip=0.1, erode=0.006, freq=0.55, seed=seed, edge_pct=(90, 99.6))
        G.detail(ob, bump=0.018, pit=0.022, freq=1.6, seed=seed + 1)
    else:  # forged iron: pitting, no chipped arrises
        G.detail(ob, bump=0.01, pit=0.012, freq=3.0, seed=seed + 1)
    if breaks:
        co, nr = G._co_nr(ob)
        amp = np.zeros(len(co))
        for p, rad in breaks:
            amp = np.maximum(amp, G.sst(rad, 0.4 * rad, np.linalg.norm(co - np.array(p), axis=1)))
        d = amp * (0.16 * G.fbm(co * 0.9, 3, seed + 3) + 0.12 * G.fbm(co * 2.8, 2, seed + 4))  # crisp, not lumpy
        ob.data.vertices.foreach_set("co", (co + nr * d[:, None]).astype(np.float32).ravel())
        ob.data.update()
    return ob


def bowl_band(obj, bands, depth=0.2, seed=0):
    """Carve the band: a raised fillet above and below, and between them seven bowls in profile, left proud of a cut-back
    field: a flat rim, a rounded belly, a short foot. Worn patches lose the carving. Cut inward along the normal."""
    co, nr = G._co_nr(obj)
    out = np.zeros(len(co))
    sst = G.sst
    for M, zc in bands:
        inv = np.array(M.inverted())
        loc = co @ inv[:3, :3].T + inv[:3, 3]
        rho, z = np.hypot(loc[:, 0], loc[:, 1]), loc[:, 2] - zc
        r = shaft_r(zc)
        on = (np.abs(rho - r) < 0.4) & (np.abs(z) < 1.9)
        if not on.any():
            continue
        u = (np.arctan2(loc[:, 1], loc[:, 0]) / (2 * np.pi) + 0.5) * BOWLS
        pw = 2 * np.pi * r / BOWLS
        fu = (np.mod(u, 1.0) - 0.5) * pw  # across the bowl, studs
        field = sst(1.45, 1.3, np.abs(z))
        fillet = sst(0.12, 0.06, np.abs(np.abs(z) - 1.6))
        bw, bh = 1.25, 1.1
        belly = ((fu / bw) ** 2 + ((z - 0.55) / bh) ** 2 < 1.0) & (z < 0.55)
        rim = (np.abs(z - 0.55) < 0.09) & (np.abs(fu) < bw + 0.15)
        foot = (np.abs(fu) < 0.45) & (z < -0.5) & (z > -0.9)
        bowl = np.where(belly | rim | foot, 1.0, 0.0)
        worn = sst(-0.4, 0.2, G.fbm(loc * 0.3, 3, seed))
        cut = depth * field * (1.0 - bowl) * (0.2 + 0.8 * worn) - 0.06 * fillet * worn
        out = np.where(on, np.maximum(out, cut), out)
    obj.data.vertices.foreach_set("co", (co - nr * out[:, None]).astype(np.float32).ravel())
    obj.data.update()


def run(key, out, mode):
    name, build, roles = PIECES[key]
    rdir = out / "renders"
    bpy.ops.wm.read_factory_settings(use_empty=True)
    t = time.time()
    rng = random.Random(f"underhall-{key}")
    pc = Piece(name, roles)
    top = build(pc, rng)
    H.NAME, H.ROLES = name, roles  # the hall's objects() iterates its module ROLES
    lows = H.objects(pc)
    log("LOW " + " ".join(f"{r}={sum(len(p.vertices) - 2 for p in o.data.polygons)}" for r, o in lows.items())
        + f"  top={top:.1f}  {time.time() - t:.1f}s")
    lo_b, hi_b = FG.bbox(list(lows.values()))
    rkw = {"views": (("q34", 60.0), ("front", 90.0), ("side", 20.0)), "ez": 5.0, "res": (1200, 1400),
           "close": (55.0, lo_b, hi_b, 10.0)}
    if mode == "clay":
        cm = G.clay_mat()
        shown = []
        for role, o in lows.items():
            stone = role == "Stone"
            hi = high(o, 31, *((pc.band, pc.breaks) if stone else ((), ())), stone=stone)
            if stone:
                bowl_band(hi, pc.band, seed=5)
            hi.data.materials.append(cm)
            o.hide_render = True
            shown.append(hi)
        return G.render_set(name, shown, rdir, "clay", **rkw)
    import vesp_bake as VB
    srcs = {"Stone": (H.src("rock_04", "granite"), 5.0), "Iron": (H.src("metal_plate_02", "iron"), 2.0)}
    highs = {}
    for i, role in enumerate(roles):
        stone = role == "Stone"
        highs[role] = high(lows[role], 31 + 7 * i, *((pc.band, pc.breaks) if stone else ((), ())), stone=stone)
        if stone:
            bowl_band(highs[role], pc.band, seed=5)
        srcmap, tl = srcs[role]
        highs[role].data.materials.append(VB.hi_material(f"Hi_UH{role}", srcmap, tile=tl, metal=0.0 if stone else 0.6))
        VB.unwrap(lows[role])
        log(f"HIGH {role} {VB.tris(highs[role])} tris")
    moss = (0.29, 0.38, 0.2)  # the brief's moss (74, 96, 52)
    looks = {
        "Stone": VB.Look(base=0.34, grime=0.55, edge=0.3, sat=0.2, stone_tint=(0.93, 1.02, 0.95), moss=1.0, moss_open=0.75,
                         moss_col=moss, lichen=0.15, cavity=0.85, rough_base=0.74, wet_gloss=0.45, streak_dark=0.26),
        "Iron": VB.Look(base=0.2, grime=0.5, edge=0.4, sat=0.9, stone_tint=(0.55, 0.3, 0.18), cavity=0.6, rough_base=0.82),
    }
    files, entry = G.finish(name, "TitanUnderhall", lows, highs, out, looks, {r: (0.35, 0.7) for r in roles},
                            "Poly Haven rock_04, metal_plate_02 (CC0)",
                            extra={"collision": {"Stone": "Primitives"}, "colliders": pc.colliders,
                                   "pivot": "plinth foot centre, z = 0 on the hall floor"},
                            builder=BUILDER, render_kw=rkw)
    G.merge_manifest(out, {name: entry}, "Titan Underhall kit")
    return files


def main():
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = Path(a[0] if a else ROOT / "assets/source/landmarks/titan_underhall_kit").resolve()
    (out / "renders").mkdir(parents=True, exist_ok=True)
    mode = os.environ.get("UHP_MODE", "clay")
    keys = os.environ.get("UHP_PIECES", "Standing,Snapped,Fallen").split(",")
    rows = [run(k, out, mode) for k in keys]
    dst = out / "renders" / f"Underhall_Pillars_{mode}_sheet.jpg"
    FG.sheet(rows, dst)
    log("sheet", dst)


if __name__ == "__main__":
    main()
