"""Starless Observatory kit: Sovereign Wu's arena on the Golden Ravine plateau, and reusable, snow-free pieces for any other
observatory ruin (outputs/boss-integration-2026-12-03/sovereign-wu/inspiration/wu_01_arena_establishing.jpg).

  blender -b --python-exit-code 1 -P tools/blender/landmarks/starless_observatory.py -- [out_dir]
  default out_dir: assets/source/landmarks/starless_observatory_kit    env: SO_MODE=low|clay|bake  SO_PIECES=Pier,PierSnapped,...

The observatory was a ring of clustered basalt piers carrying a bronze dome of open ribs, a star chart cut into its floor and
an armillary sphere at its heart. The dome fell in; the sphere rolled off its plinth.
  Pier:        64 tall. A stepped plinth, an octagonal core with four colonnettes on the diagonals, shaft rings every 12, a
               bronze band forged round it at 22 (studs and a riveted seam), a flared capital under an abacus, four corner
               pinnacles and a spirelet. A bronze springer leans inward from the abacus (+X), where a rib meets it.
  PierSnapped: the same pier sheared off in a climbing break at about 30; its band still holds; drums and blocks at its foot.
  Rib:         a dome rib, bronze: two curved members (the outer one moulded, the inner a plain bar) laced by struts, thorns
               along the back. It springs at the pier's springer (piece origin) and rises 70 over 140 inward (+X) to the
               crown, where it ends in a cast boss.
  RibBroken:   the rib torn off at two fifths of its run, the outer member bent down past the break.
  Armillary:   a stepped round plinth, cracked; the sphere (a globe in three rings, one ring split) toppled off it onto its
               side, resting on the floor against the plinth's foot, its polar axle snapped.
  Balustrade:  a 16-long run: base, seven turned balusters, rail, and a post at the origin end (chain them along +X).
Hard-surface LOW -> HIGH (subdivided, chipped, pitted; breaks roughened) -> vesp_bake per role on CC0 Poly Haven bases
(outputs/vesperhold/THIRD_PARTY.md):
  Stone   dark_rock, basalt (no block pattern), soot and lichen, no moss or snow       (collision: primitives in the manifest)
  Bronze  metal_plate_02, dark aged bronze, no verdigris (creator, the Bellwood bells)    (collision: primitives where low)
Units studs, Z up. Pivot: each piece's foot centre on the floor (z = 0); the Rib's at its springing point.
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
from mathutils import Matrix, Vector  # noqa: E402

import bellwood_temple_hall as H  # noqa: E402  (objects / src)
import titan_underhall_pillars as UP  # noqa: E402  (Piece, T, rot, high)
import vesperhold_figures as FG  # noqa: E402
import vesperhold_gargoyles as G  # noqa: E402
from vesperhold_figures import log  # noqa: E402

ROOT = HERE.parents[2]
BUILDER = "tools/blender/landmarks/starless_observatory.py (win, hard-surface basalt + bronze + Cycles bake)"
Piece, T, rot = UP.Piece, UP.T, UP.rot

PIER_H = 64.0
CORE = 4.2  # octagonal core, centre to flat
COL_R, COL_AT = 1.35, 4.6  # colonnettes on the diagonals
SHAFT0, SHAFT1 = 5.0, 52.0  # shaft from the pedestal to the capital
BAND_Z = 22.0
O8 = math.pi / 8  # an octagon lathe's phase that puts a flat face on each axis
RIB_RUN, RIB_RISE = 140.0, 70.0


def octr(r):
    """Vertex radius of an octagon whose flats are r from the centre."""
    return r / math.cos(math.pi / 8)


# --------------------------------------------------------------------------------------------------------------- the pier
def pier_base(pc, rng):
    s = pc.m("Stone")
    j = lambda a: rng.uniform(-a, a)  # noqa: E731
    s.box((0, 0, 0.9), (15.0, 15.0, 1.8), rot(rz=j(0.02)), bevel=0.3)
    s.box((0, 0, 2.35), (13.0, 13.0, 1.1), rot(rz=j(0.02)), bevel=0.2)
    # an octagonal pedestal with a hollow (scotia) between two rolls, as a gothic base
    s.lathe([(octr(6.2), 2.9), (octr(6.2), 3.5), (octr(5.8), 3.75), (octr(5.5), 4.1), (octr(5.75), 4.45), (octr(5.2), 4.8),
             (octr(CORE + 0.1), SHAFT0)], 8, phase=O8)
    pc.collider("Box", (15.0, 15.0, 2.9), T(0, 0, 1.45))


def shaft(pc, rng, top, col_tops=None):
    """The core and its colonnettes from SHAFT0 to top (each colonnette to its own col_tops[k] if given), ringed every 12
    studs; the bronze band at BAND_Z."""
    s = pc.m("Stone")
    col_tops = col_tops or [top] * 4
    low = min([top] + list(col_tops))
    rings = [z for z in (17.0, 29.0, 41.0) if z < low - 1.0]

    def lengths(t):
        zs = [SHAFT0] + [q for z in rings for q in (z - 0.5, z + 0.5)] + [t]
        return [(zs[k], zs[k + 1]) for k in range(0, len(zs), 2)]

    for z0, z1 in lengths(top):  # core lengths between rings, each its own block (a joint at every ring)
        s.lathe([(octr(CORE), z0), (octr(CORE), z1)], 8, phase=O8)
    for a in range(4):
        th = math.pi / 4 + a * math.pi / 2
        x, y = COL_AT * math.cos(th), COL_AT * math.sin(th)
        for z0, z1 in lengths(col_tops[a]):
            s.lathe([(COL_R - 0.08, z0), (COL_R, z0 + 0.15), (COL_R, z1 - 0.15), (COL_R - 0.08, z1)], 14, T(x, y, 0),
                    phase=rng.random())
    for z in rings:  # a shaft ring: a roll binding the whole cluster
        s.lathe([(octr(CORE + 0.4), z - 0.55), (octr(CORE + 1.75), z - 0.3), (octr(CORE + 1.9), z),
                 (octr(CORE + 1.75), z + 0.3), (octr(CORE + 0.4), z + 0.55)], 8, phase=O8)
    b = pc.m("Bronze")  # the forged band: a flat strap with a raised bead each edge, studs round it, a riveted seam plate
    r = octr(CORE + 1.95)
    b.lathe([(r - 0.3, BAND_Z - 1.6), (r + 0.25, BAND_Z - 1.5), (r + 0.25, BAND_Z - 1.1), (r + 0.05, BAND_Z - 1.0),
             (r + 0.05, BAND_Z + 1.0), (r + 0.25, BAND_Z + 1.1), (r + 0.25, BAND_Z + 1.5), (r - 0.3, BAND_Z + 1.6)], 8,
            phase=O8)
    for k in range(16):
        th = 2 * math.pi * k / 16
        rr = (r + 0.05) * math.cos(O8) / math.cos(((th + O8) % (math.pi / 4)) - O8)  # on the strap's octagonal face
        b.lathe([(0.32, 0), (0.3, 0.18), (0.16, 0.32), (0.0, 0.36)], 8,
                T(rr * math.cos(th), rr * math.sin(th), BAND_Z) @ rot(rz=th) @ rot(ry=math.pi / 2))  # a dome stud, facing out
    b.box((CORE + 2.35, 0, BAND_Z), (0.5, 1.6, 3.6), rot(rz=0), bevel=0.08)


def capital(pc, rng, z):
    """A flared bell capital under a heavy abacus, then the crown: four corner pinnacles and a central spirelet."""
    s = pc.m("Stone")
    s.lathe([(octr(CORE), z), (octr(CORE + 0.6), z + 0.4), (octr(CORE + 0.5), z + 0.9), (octr(CORE + 1.2), z + 2.2),
             (octr(CORE + 2.4), z + 3.4), (octr(CORE + 2.9), z + 3.8)], 8, phase=O8)
    s.box((0, 0, z + 4.5), (13.6, 13.6, 1.4), rot(rz=rng.uniform(-0.02, 0.02)), bevel=0.25)
    s.box((0, 0, z + 5.6), (11.6, 11.6, 0.8), bevel=0.15)
    top = z + 6.0
    for sx in (-1, 1):
        for sy in (-1, 1):
            P = T(sx * 4.6, sy * 4.6, top)
            s.box((0, 0, 1.8), (1.9, 1.9, 3.6), P, bevel=0.1)
            s.lathe([(octr(1.25), 3.6), (octr(1.25), 4.0), (0.0, 7.4)], 8, P, phase=O8)  # gabled pinnacle
            for k in range(4):  # crockets: a leaf knob up each edge
                th = math.pi / 4 + k * math.pi / 2
                s.lathe([(0.32, 0), (0.0, 0.45)], 6, P @ T(0.75 * math.cos(th), 0.75 * math.sin(th), 5.4) @ rot(rx=0.6))
    s.lathe([(octr(2.6), top), (octr(2.6), top + 2.4), (octr(2.9), top + 2.8), (octr(2.0), top + 3.2), (0.0, PIER_H)],
            8, phase=O8)
    pc.collider("Cylinder", (z - 3.0, 2 * octr(CORE + 2.0), 2 * octr(CORE + 2.0)), T(0, 0, 3.0 + (z - 3.0) / 2) @ rot(ry=math.pi / 2))
    pc.collider("Box", (13.6, 13.6, 6.0), T(0, 0, z + 3.0))
    return top


def springer(pc, z):
    """A bronze shoe on the abacus: the rib's foot (the Rib piece's origin sits at its tip, (5.2, 0, z + 1.6))."""
    b = pc.m("Bronze")
    b.box((3.2, 0, z + 0.7), (4.6, 3.4, 1.0), bevel=0.15)
    path = [Vector((1.4 + 3.8 * t, 0, z + 1.0 + 0.6 * t * t)) for t in (0.0, 0.25, 0.5, 0.75, 1.0)]
    b.sweep([(-1.1, 0), (1.1, 0), (1.1, 1.0), (0.6, 1.6), (-0.6, 1.6), (-1.1, 1.0)], path, up=Vector((0, 0, 1)))


def pier(pc, rng):
    pier_base(pc, rng)
    shaft(pc, rng, SHAFT1)
    capital(pc, rng, SHAFT1)
    springer(pc, SHAFT1 + 5.6)
    return PIER_H


def jagged_top(pc, rng, z, r, cx=0.0, cy=0.0, amp=1.0, segs=40):
    """A climbing, stepped shear across a round section of radius r centred on (cx, cy) at about z."""
    s = pc.m("Stone")
    a0 = rng.uniform(0, 2 * math.pi)
    rhos = (1.0, 0.78, 0.55, 0.32, 0.1)
    ths = [2 * math.pi * k / segs for k in range(segs)]
    jag = {(i, k): rng.uniform(-1, 1) for i in range(len(rhos)) for k in range(segs)}

    def h(i, k):
        rho, th = rhos[i], ths[k]
        q = z + amp * 2.6 * 0.5 * (1 + rho * math.cos(th - a0))
        q += amp * 1.4 / (1 + math.exp(-(math.cos(th - a0 - math.pi) * rho - 0.3) * 16))
        return q + amp * 0.22 * jag[(i, k)] * (0.4 + rho)

    rim = [h(0, k) for k in range(segs)]
    side = [[Vector((cx + r * math.cos(t), cy + r * math.sin(t), z - 0.6)) for t in ths]]
    side.append([Vector((cx + r * math.cos(t), cy + r * math.sin(t), rim[k])) for k, t in enumerate(ths)])
    s.grid(side, wrap=True)
    face = [[Vector((cx + r * rho * math.cos(t), cy + r * rho * math.sin(t), h(i, k))) for k, t in enumerate(ths)]
            for i, rho in enumerate(rhos)]
    s.grid(face, wrap=True, expect=Vector((0, 0, 1)))
    s.poly(face[-1])
    pc.breaks.append((Vector((cx, cy, z + 2.0 * amp)), r + 1.2))
    return z + 4.0 * amp


SNAP = 35.0  # the core's shear, 6 studs over the ring at 29: the break reads as stone torn through, not a ring lifted off
COL_SNAP = (33.0, 38.5, 31.2, 36.4)  # each colonnette snapped at its own height


def pier_snapped(pc, rng):
    s = pc.m("Stone")
    j = lambda a: rng.uniform(-a, a)  # noqa: E731
    pier_base(pc, rng)
    shaft(pc, rng, SNAP, COL_SNAP)
    crest = jagged_top(pc, rng, SNAP, octr(CORE) + 0.05, amp=1.3, segs=32)
    for a in range(4):
        th = math.pi / 4 + a * math.pi / 2
        jagged_top(pc, rng, COL_SNAP[a], COL_R + 0.03, COL_AT * math.cos(th), COL_AT * math.sin(th), amp=0.45, segs=16)
    pc.collider("Cylinder", (crest - 3.0, 2 * octr(CORE + 2.0), 2 * octr(CORE + 2.0)), T(0, 0, 3.0 + (crest - 3.0) / 2) @ rot(ry=math.pi / 2))
    # the fallen upper shaft on the low side: two lengths of the octagonal core lying on their flats, colonnette drums, a
    # pinnacle on its side, and spalled blocks
    for d, a, ln, yaw in ((15.0, 1.15, 9.0, 0.7), (24.0, 0.55, 7.0, -0.4)):
        D = T(d * math.cos(a), d * math.sin(a), CORE * 0.95) @ rot(rz=yaw) @ rot(ry=math.pi / 2) @ T(0, 0, -ln / 2)
        s.lathe([(octr(CORE), 0.0), (octr(CORE), ln)], 8, D, phase=O8)
        pc.breaks.append((D @ Vector((0, 0, ln)), CORE + 0.5))
        pc.collider("Box", (ln, 2 * CORE, 2 * CORE), T(d * math.cos(a), d * math.sin(a), CORE) @ rot(rz=yaw))
    for k in range(5):  # colonnette drums
        a = rng.uniform(0.2, 1.6)
        d = rng.uniform(9.0, 21.0)
        ln = rng.uniform(3.0, 6.0)
        D = T(d * math.cos(a), d * math.sin(a), COL_R * 0.95) @ rot(rz=rng.uniform(0, 3.1)) @ rot(ry=math.pi / 2) @ T(0, 0, -ln / 2)
        s.lathe([(COL_R, 0.0), (COL_R, ln)], 14, D, phase=rng.random())
        pc.breaks.append((D @ Vector((0, 0, 0)), COL_R + 0.3))
    P = T(19.0 * math.cos(0.95), 19.0 * math.sin(0.95), 1.2) @ rot(rz=2.1) @ rot(ry=math.radians(96))  # a fallen pinnacle
    s.box((0, 0, 1.8), (1.9, 1.9, 3.6), P, bevel=0.1)
    s.lathe([(octr(1.25), 3.6), (octr(1.25), 4.0), (0.0, 7.4)], 8, P, phase=O8)
    for k in range(4):  # spalled blocks
        a = rng.uniform(-0.6, 1.9)
        d = rng.uniform(9.0, 17.0)
        w = rng.uniform(1.2, 2.4)
        R = T(d * math.cos(a), d * math.sin(a), w * 0.4) @ rot(rx=j(0.4), ry=j(0.4), rz=rng.uniform(0, 3.1))
        s.box((0, 0, 0), (w * 1.5, w, w * 0.7), R, bevel=0.25)
        pc.breaks.append(((R @ Vector((0, 0, 0))), w))
    return crest


# ----------------------------------------------------------------------------------------------------------------- the rib
def rib_curve(t):
    """Springing (0) to crown (1): a quarter ellipse, steep at the foot and level at the crown, in the XZ plane."""
    a = t * math.pi / 2
    return Vector((RIB_RUN * (1 - math.cos(a)), 0.0, RIB_RISE * math.sin(a)))


K = 1.7  # the rib's section scale: a 150-stud span needs a member that reads from across the court
# sweep profiles are (side, lift); with up = +Y, side runs along the dome's outward normal and lift across the rib. The
# section is written (across, out) and swapped (reversed, to keep its winding): the moulded ridge faces the sky.
MOULD = [(y * K, x * K) for x, y in reversed([(-1.3, -1.0), (1.3, -1.0), (1.3, 0.2), (0.8, 0.6), (0.8, 1.3), (0.35, 1.9),
                                             (-0.35, 1.9), (-0.8, 1.3), (-0.8, 0.6), (-1.3, 0.2)])]
BAR = [(-1.0, -0.9), (1.0, -0.9), (1.0, 0.6), (0.6, 0.9), (-0.6, 0.9), (-1.0, 0.6)]
SQ = lambda w: [(-w, -w), (w, -w), (w, w), (-w, w)]  # noqa: E731


def frame(curve, t):
    p, q = curve(min(t + 1e-3, 1.0)), curve(max(t - 1e-3, 0.0))
    tan = (p - q).normalized()
    return tan, Vector((-tan.z, 0, tan.x))  # tangent, and the normal toward the dome's outside (up and out)


def rib(pc, rng, upto=1.0, inner_upto=None):
    """Two bronze members in the XZ plane: the moulded outer one, and an inner bar hanging under it by 4 at the foot to 11
    at mid-run, laced by ring tracery (an armillary echo) with raked struts between the rings; collars at a third and two
    thirds; thorns along the back."""
    b = pc.m("Bronze")
    up = Vector((0, 1, 0))  # the rib's plane is XZ: profiles lie across Y
    n = 72
    ts = [upto * k / n for k in range(n + 1)]
    outer = [rib_curve(t) for t in ts]
    depth = lambda t: 4.0 + 7.0 * math.sin(math.pi * min(t, 1.0))  # noqa: E731
    inn = [rib_curve(t) - frame(rib_curve, t)[1] * depth(t) for t in ts]
    b.sweep(MOULD, outer, up=up)
    iu = n if inner_upto is None else int(n * inner_upto / upto)
    b.sweep(BAR, inn[:iu + 1], up=up)
    if inner_upto is not None:
        pc.breaks.append((inn[iu], 2.4))
    for k in range(5, iu - 2, 8):  # rings: each touches both members, only where the gap is wide enough to read
        c = (outer[k] + inn[k]) / 2
        gap = (outer[k] - inn[k]).length
        if gap < 6.0:
            continue
        rad = gap / 2 - 0.4
        path = [c + Vector((rad * math.cos(2 * math.pi * q / 28), 0, rad * math.sin(2 * math.pi * q / 28))) for q in range(29)]
        b.sweep(SQ(0.45), path, up=up, caps=False)
        b.lathe([(0.0, -0.5), (0.9, -0.4), (1.0, 0.0), (0.9, 0.4), (0.0, 0.5)], 10, T(c.x, c.y, c.z) @ rot(rx=math.pi / 2))
    for k in range(9, iu - 2, 8):  # raked struts between the rings
        a, c = outer[k - 2], inn[k + 2]
        b.sweep(SQ(0.5), [a, c], up=up)
    for t in (1.0 / 3.0, 2.0 / 3.0):  # collars clasp the outer member
        if t >= upto - 0.02:
            continue
        k = int(round(n * t / upto))
        tan, _ = frame(rib_curve, ts[k])
        b.sweep([(x * 1.18 - 0.2, y * 1.18) for x, y in MOULD], [outer[k] - tan * 1.4, outer[k] + tan * 1.4], up=up)
    for k in range(4, n - 1, 6):  # thorns on the back, raked toward the crown
        tan, nrm = frame(rib_curve, ts[k])
        base = outer[k] + nrm * (1.9 * K - 0.3)
        tip = base + nrm * rng.uniform(3.0, 4.6) + tan * 2.2
        b.sweep(SQ(0.75), [base, base + (tip - base) * 0.45 + nrm * 0.3, tip], up=up, scales=[1.0, 0.55, 0.05])
    return outer, inn


def rib_whole(pc, rng):
    outer, _ = rib(pc, rng, 1.0)
    b = pc.m("Bronze")  # the crown boss: a cast eight-pointed star round a rosette, closing the rib's end and facing the court
    c = outer[-1] + Vector((2.0, 0, -1.6))
    M = T(c.x, c.y, c.z) @ rot(ry=math.pi / 2)
    b.lathe([(0.0, -3.6), (2.6, -3.2), (4.2, -1.6), (4.6, 0.0), (3.6, 1.4), (1.6, 2.6), (0.0, 2.9)], 16, M)
    for k in range(8):
        th = 2 * math.pi * k / 8
        d = Vector((0, math.cos(th), math.sin(th)))
        ln = 9.0 if k % 2 == 0 else 6.0
        b.sweep(SQ(0.9), [c + d * 3.6, c + d * (3.6 + ln * 0.5), c + d * (3.6 + ln)], up=Vector((1, 0, 0)),
                scales=[1.0, 0.6, 0.05])
    return RIB_RISE


def rib_broken(pc, rng):
    upto = 0.42
    outer, inn = rib(pc, rng, upto, inner_upto=0.34)
    b = pc.m("Bronze")
    # past the tear the outer member runs on a little, bends down under its own weight and ends torn
    p0 = outer[-1]
    tan, nrm = frame(rib_curve, upto)
    path = []
    for q in range(13):
        u = q / 12
        path.append(p0 + tan * (8.0 * u) - Vector((0, 0, 1)) * (13.0 * u * u) + Vector((0, 1, 0)) * (2.2 * u * u))
    b.sweep(MOULD, path, up=Vector((0, 1, 0)), scales=[1.0 - 0.18 * (q / 12) for q in range(13)])
    pc.breaks.append((path[-1], 3.2))
    pc.breaks.append((p0, 2.0))
    return p0.z


# ------------------------------------------------------------------------------------------------------- the armillary
def armillary(pc, rng):
    s, b = pc.m("Stone"), pc.m("Bronze")
    j = lambda a: rng.uniform(-a, a)  # noqa: E731
    # the plinth: three round steps, a drum and a cracked top, its sockets empty
    s.lathe([(13.0, 0.0), (13.0, 1.4), (11.6, 1.4), (11.6, 2.8), (10.2, 2.8), (10.2, 4.2), (8.4, 4.2), (8.0, 4.6), (7.4, 4.8),
             (7.4, 9.4), (8.2, 9.8), (8.6, 10.6), (0.0, 10.6)], 24, rot(rz=0.2))
    pc.breaks.append((Vector((5.5, 3.0, 10.6)), 3.5))
    # the drum's carving: a drip cornice under the top, and twelve star roundels (an eight-point star on a disc, the
    # observatory's own mark) round its face, one per month of the old sky
    s.lathe([(7.35, 8.5), (7.9, 8.7), (8.0, 9.05), (7.35, 9.2)], 24, rot(rz=0.2))
    for k in range(12):
        th = 2 * math.pi * k / 12 + 0.2
        Mk = T(7.4 * math.cos(th), 7.4 * math.sin(th), 6.6) @ rot(rz=th) @ rot(ry=math.pi / 2)
        s.lathe([(0.0, 0.0), (1.25, 0.0), (1.25, 0.18), (1.05, 0.3), (0.0, 0.3)], 16, Mk)
        for q in range(8):
            ph = 2 * math.pi * q / 8
            ln = 0.95 if q % 2 == 0 else 0.6
            d = Vector((math.cos(ph), math.sin(ph), 0))
            s.sweep([(-0.12, -0.08), (0.12, -0.08), (0.12, 0.08), (-0.12, 0.08)],
                    [Mk @ Vector((0, 0, 0.38)), Mk @ (d * ln + Vector((0, 0, 0.38)))], up=Mk.to_3x3() @ Vector((0, 0, 1)),
                    scales=[1.0, 0.2])
    pc.collider("Cylinder", (4.2, 26.0, 26.0), T(0, 0, 2.1) @ rot(ry=math.pi / 2))
    pc.collider("Cylinder", (6.4, 17.2, 17.2), T(0, 0, 7.4) @ rot(ry=math.pi / 2))
    # the sphere, built upright about its own centre, then toppled onto the floor beside the plinth
    R = 11.0
    M = T(-21.0, 6.0, R + 0.4) @ rot(rz=0.5) @ rot(rx=math.radians(58)) @ rot(ry=math.radians(14))
    b.lathe([(0.0, -5.0)] + [(5.0 * math.sin(math.pi * k / 16), -5.0 * math.cos(math.pi * k / 16)) for k in range(1, 16)]
            + [(0.0, 5.0)], 24, M)  # the globe
    band = [(-0.7, -0.35), (0.7, -0.35), (0.7, 0.35), (-0.7, 0.35)]

    def ring(rad, Mr, gap=None):
        k0, k1 = (0, 72) if gap is None else gap
        path = [Mr @ Vector((rad * math.cos(2 * math.pi * k / 72), rad * math.sin(2 * math.pi * k / 72), 0)) for k in range(k0, k1 + 1)]
        b.sweep(band, path, up=Mr.to_3x3() @ Vector((0, 0, 1)), caps=gap is not None)
        if gap is None:
            return
        pc.breaks.append((path[0], 1.2))
        pc.breaks.append((path[-1], 1.2))

    ring(R, M @ rot(rx=math.pi / 2))  # meridian
    ring(R - 0.9, M)  # equator
    ring(R - 1.8, M @ rot(rx=math.radians(23.4)), gap=(8, 61))  # ecliptic, split
    for k in range(24):  # degree marks on the meridian: small bosses every 15 degrees
        th = 2 * math.pi * k / 24
        b.box((0, 0, 0), (0.5, 0.5, 0.5), M @ rot(rx=math.pi / 2) @ T((R + 0.5) * math.cos(th), (R + 0.5) * math.sin(th), 0))
    axle = [M @ Vector((0, 0, -R - 2.4)), M @ Vector((0, 0, R + 0.8))]  # the polar axle, snapped off past the north pole
    b.sweep([(-0.45, -0.45), (0.45, -0.45), (0.45, 0.45), (-0.45, 0.45)], axle, up=M.to_3x3() @ Vector((1, 0, 0)))
    pc.breaks.append((axle[1], 1.0))
    c = M @ Vector((0, 0, 0))
    pc.collider("Ball", (2 * R, 2 * R, 2 * R), T(c.x, c.y, c.z))
    for k in range(5):  # rubble under it
        a = rng.uniform(0, 2 * math.pi)
        w = rng.uniform(1.2, 2.6)
        Rb = T(c.x + 9.0 * math.cos(a), c.y + 9.0 * math.sin(a), w * 0.4) @ rot(rx=j(0.3), ry=j(0.3), rz=rng.uniform(0, 3.1))
        s.box((0, 0, 0), (w * 1.4, w, w * 0.8), Rb, bevel=0.18)
        pc.breaks.append((Rb @ Vector((0, 0, 0)), w))
    return 2 * R + 0.4


# ------------------------------------------------------------------------------------------------------ the balustrade
def balustrade(pc, rng):
    s = pc.m("Stone")
    L = 16.0
    s.box((L / 2, 0, 0.45), (L, 1.9, 0.9), bevel=0.12)
    s.box((L / 2, 0, 1.0), (L - 0.4, 1.5, 0.2), bevel=0.05)
    s.box((1.1, 0, 2.6), (2.2, 2.2, 5.2), bevel=0.15)  # the post at the origin end
    s.box((1.1, 0, 5.35), (2.6, 2.6, 0.5), bevel=0.12)
    s.lathe([(octr(0.8), 5.6), (octr(0.6), 6.3), (0.0, 6.9)], 8, T(1.1, 0, 0), phase=O8)
    for k in range(7):  # octagonal, slim and sharply ringed: cut basalt, not turned marble
        x = 3.4 + k * (L - 4.0) / 6.5
        s.lathe([(octr(0.4), 1.1), (octr(0.4), 1.3), (octr(0.24), 1.42), (octr(0.24), 1.9), (octr(0.44), 2.05),
                 (octr(0.44), 2.35), (octr(0.24), 2.5), (octr(0.2), 3.55), (octr(0.36), 3.75), (octr(0.36), 4.05)],
                8, T(x, 0, 0), phase=O8)
    s.box(((L + 2.2) / 2, 0, 4.35), (L - 2.2, 1.7, 0.6), bevel=0.12)
    pc.collider("Box", (L, 1.9, 4.6), T(L / 2, 0, 2.3))
    return 6.9


PIECES = {"Pier": ("Observatory_Pier", pier, ("Stone", "Bronze")),
          "PierSnapped": ("Observatory_PierSnapped", pier_snapped, ("Stone", "Bronze")),
          "Rib": ("Observatory_Rib", rib_whole, ("Bronze",)),
          "RibBroken": ("Observatory_RibBroken", rib_broken, ("Bronze",)),
          "Armillary": ("Observatory_Armillary", armillary, ("Stone", "Bronze")),
          "Balustrade": ("Observatory_Balustrade", balustrade, ("Stone",))}


def run(key, out, mode):
    name, build, roles = PIECES[key]
    rdir = out / "renders"
    bpy.ops.wm.read_factory_settings(use_empty=True)
    t = time.time()
    rng = random.Random(f"observatory-{key}")
    pc = Piece(name, roles)
    top = build(pc, rng)
    H.NAME, H.ROLES = name, roles
    lows = H.objects(pc)
    log("LOW " + " ".join(f"{r}={sum(len(p.vertices) - 2 for p in o.data.polygons)}" for r, o in lows.items())
        + f"  top={top:.1f}  {time.time() - t:.1f}s")
    lo_b, hi_b = FG.bbox(list(lows.values()))
    log(f"BOUNDS {name} {tuple(round(v, 1) for v in lo_b)} {tuple(round(v, 1) for v in hi_b)}  colliders {len(pc.colliders)}")
    if mode == "low":  # geometry only: a light check, no HIGH, no bake, no render
        return []
    big = max(hi_b[k] - lo_b[k] for k in range(3))
    rkw = {"views": (("q34", 60.0), ("front", 90.0), ("side", 20.0)), "ez": 5.0, "res": (1200, 1400),
           "close": (55.0, lo_b, hi_b, min(12.0, big * 0.3))}
    if mode == "clay":
        cm = G.clay_mat()
        shown = []
        for role, o in lows.items():
            hi = UP.high(o, 41, (), pc.breaks, stone=role == "Stone")
            hi.data.materials.append(cm)
            o.hide_render = True
            shown.append(hi)
        return G.render_set(name, shown, rdir, "clay", **rkw)
    import vesp_bake as VB
    srcs = {"Stone": (H.src("dark_rock", "basalt"), 6.0), "Bronze": (H.src("metal_plate_02", "bronze"), 2.0)}
    highs = {}
    for i, role in enumerate(roles):
        highs[role] = UP.high(lows[role], 41 + 7 * i, (), pc.breaks, stone=role == "Stone")
        srcmap, tl = srcs[role]
        highs[role].data.materials.append(VB.hi_material(f"Hi_SO{role}", srcmap, tile=tl, metal=0.0 if role == "Stone" else 0.7))
        VB.unwrap(lows[role])
        log(f"HIGH {role} {VB.tris(highs[role])} tris")
    looks = {
        # basalt: near-black, soot streaks, a pale lichen on the weather faces; no moss and no snow (reusable anywhere dry)
        "Stone": VB.Look(base=0.2, grime=0.5, edge=0.35, sat=0.35, stone_tint=(1.0, 0.97, 0.92), lichen=0.18, cavity=0.8,
                         rough_base=0.82, wet_gloss=0.2, streak_dark=0.3),
        # dark aged bronze: brown-black with worn warm edges; no verdigris (creator, the Bellwood bells)
        "Bronze": VB.Look(base=0.22, grime=0.45, edge=0.55, sat=0.85, stone_tint=(0.72, 0.5, 0.3), cavity=0.7, rough_base=0.55),
    }
    files, entry = G.finish(name, "StarlessObservatory", lows, highs, out, looks, {r: (0.35, 0.7) for r in roles},
                            "Poly Haven dark_rock, metal_plate_02 (CC0)",
                            extra={"collision": {"Stone": "Primitives", "Bronze": "Primitives"}, "colliders": pc.colliders,
                                   "pivot": "foot centre, z = 0 on the floor (Rib: its springing point)"},
                            builder=BUILDER, render_kw=rkw)
    G.merge_manifest(out, {name: entry}, "Starless Observatory kit")
    return files


def main():
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = Path(a[0] if a else ROOT / "assets/source/landmarks/starless_observatory_kit").resolve()
    (out / "renders").mkdir(parents=True, exist_ok=True)
    mode = os.environ.get("SO_MODE", "clay")
    keys = os.environ.get("SO_PIECES", ",".join(PIECES)).split(",")
    rows = [run(k, out, mode) for k in keys]
    if mode == "low":
        return
    dst = out / "renders" / f"Observatory_{mode}_sheet.jpg"
    FG.sheet(rows, dst)
    log("sheet", dst)


if __name__ == "__main__":
    main()
