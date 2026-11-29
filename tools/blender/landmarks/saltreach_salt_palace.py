"""Saltreach landmark: the Buried Salt Palace (LANDMARK-BUILD-SPEC section 3; concepts saltreach_1_region_sheet.webp bottom left and
saltreach_2_kit_sheet.webp bottom left and its turnaround).

  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --python-exit-code 1 -P tools/blender/landmarks/saltreach_salt_palace.py -- [out_dir]
  default out_dir: assets/source/landmarks/saltreach_palace     env: PALACE_MODE=clay|bake  VESP_RENDER_SAMPLES
  Needs <out_dir>/ground.json, the terrain in kit axes:
    python3 tools/lune_compat.py tools/saltreach_palace_ground.luau > assets/source/landmarks/saltreach_palace/ground.json

A palace of bleached salt-sandstone sunk to its first storey in the dunes on the rise north of the salt pan
(LandmarkLayout.SaltPalace), seen across the pan from the Gate Statue. A gilded main dome, swollen and pointed, stands on an arcaded
drum over the central hall; its front shoulder has broken in and shows the dark shell inside. The gateway is a tall pishtaq whose
pointed arch steps back through five receding archivolts to a doorway choked with sand. Two-storey arcaded wings run out to domed
corner pavilions, small domes ride the roofs, and two needle minarets rise behind. White salt crusts every cornice, sill and
parapet. The dunes themselves are terrain (LandmarkLayout.SaltPalace.Seats).

Hard-surface LOW (lobby_kit_geo solids) -> HIGH (LOW subdivided, chipped and pitted) -> vesp_bake per role on CC0 Poly Haven bases
(outputs/vesperhold/THIRD_PARTY.md):
  Stone   medieval_blocks_03, bleached salt sandstone   collision Precise (walls, pishtaq, towers, minaret shafts)
  Trim    medieval_blocks_03, warmer and darker         no collision (archivolts, cornices, columns, merlons, drums, small domes)
  Gilt    metal_plate_02, tarnished gold                no collision (main dome, its ribs, finials)
  Gloom   medieval_blocks_03, near black                no collision (behind every opening, the dome's inner shell)
  Salt    snow_02, warm white                           no collision (crust on ledges)
Units studs, Z up. Origin: the plateau at the palace's centre (z = 0); the footing is at Z0, buried. +Y toward the pan (the gate's
front), +X east.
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
from mathutils import Matrix, Vector  # noqa: E402

import amberfall_broken_bridge as BR  # noqa: E402
import amberfall_cliff_monastery as MO  # noqa: E402
import bellwood_temple_hall as H  # noqa: E402
import vesperhold_figures as FG  # noqa: E402
import vesperhold_gargoyles as G  # noqa: E402
from amberfall_broken_bridge import T, foil, lancet, pointed  # noqa: E402
from lobby_kit_geo import Mesh, xz_plane  # noqa: E402
from vesperhold_figures import log  # noqa: E402

ROOT = HERE.parents[2]
NAME = "Saltreach_SaltPalace"
BUILDER = "tools/blender/landmarks/saltreach_salt_palace.py (win-117, hard-surface + Cycles bake)"
# Stone and trim each bake as three map sets (win-117, creator: "the trim textures look soft very close up"): the gateway's own
# section, the wings and pavilions, and the crown (hall, domes, minarets). One 2048 set per role over the whole palace left the
# archivolts and the wall fields inside the gateway blurred at arm's length.
ROLES = ("Stone", "StoneWing", "StoneCrown", "Trim", "TrimWing", "TrimCrown", "Gilt", "Gloom", "Salt")
TAU = 2 * math.pi

# ---- plan (kit axes; z = 0 the plateau, Z0 the buried footing)
Z0 = -26.0
HALL = (-46.0, 46.0, -66.0, 14.0, 58.0)          # central hall: x0, x1, y0, y1, wall top
DOME_C = (0.0, -26.0)                            # drum and main dome centre
DRUM_R, DRUM_Z0, DRUM_Z1 = 32.0, 58.0, 84.0
DOME_RB, DOME_RMAX, DOME_TOP = 31.5, 36.5, 152.0
PISH = (-31.0, 31.0, 14.0, 36.0, 84.0)           # pishtaq: x0, x1, back (y), front (y), top
GATE_W, GATE_SPRING = 36.0, 40.0                 # the pishtaq's outer arch
WINGS = (46.0, 118.0, -46.0, 16.0, 46.0)         # each wing: inner x, outer x, y0, y1, wall top (mirrored)
PAV = (130.0, 6.0, 26.0, 64.0)                   # corner pavilion: centre |x|, y, side, wall top
MIN_XY = (102.0, -62.0)                          # minarets (mirrored in x)
SMALL_DOMES = ((80.0, -16.0), (-80.0, -16.0), (0.0, -78.0))
WING_STOREYS = [(-6.0, 10.0, 6.0), (18.0, 34.0, 6.0)]
HALL_STOREYS = [(20.0, 34.0, 6.0), (40.0, 50.0, 5.0)]
PAV_STOREYS = [(-4.0, 12.0, 7.0), (24.0, 44.0, 7.0)]


class Piece:
    def __init__(self):
        self.meshes = {}
        self.ledges = []  # (a, b, z, depth): the top faces the salt crusts
        self.sec = ""  # which section's stone and trim map sets the part being built draws into: "", "Wing" or "Crown"

    def m(self, role):
        if role in ("Stone", "Trim"):
            role = role + self.sec
        if role not in self.meshes:
            self.meshes[role] = Mesh(f"{NAME}__{role}", role, 8.0)
        return self.meshes[role]

    def ledge(self, a, b, z, depth):
        self.ledges.append((Vector(a), Vector(b), z, depth))


class Ground:
    def __init__(self, path):
        t = Path(path).read_text(encoding="utf-8")
        d = json.loads(t[t.index('{"x0"'):t.rindex("}") + 1])
        self.x0, self.dx, self.y0, self.dy = d["x0"], d["dx"], d["y0"], d["dy"]
        self.h = d["h"]
        self.nx, self.ny = len(self.h), len(self.h[0])
        self.seats = d.get("seats", [])

    def at(self, x, y):
        fx = min(max((x - self.x0) / self.dx, 0), self.nx - 1.001)
        fy = min(max((y - self.y0) / self.dy, 0), self.ny - 1.001)
        i, j = int(fx), int(fy)
        u, v = fx - i, fy - j
        h = self.h
        return (h[i][j] * (1 - u) + h[i + 1][j] * u) * (1 - v) + (h[i][j + 1] * (1 - u) + h[i + 1][j + 1] * u) * v


# ============================================================================================ walls
def persian_merlons(mesh, x0, x1, z, M, w=3.2, h=3.6, depth=1.6, gap=0.9):
    """Stepped Persian merlons (kungura) along a parapet top from x0 to x1 (local x, wall plane through local y = 0)."""
    n = max(int((x1 - x0) / (w + gap)), 1)
    step = (x1 - x0) / n
    for k in range(n):
        cx = x0 + step * (k + 0.5)
        out = [(cx - w / 2, z), (cx + w / 2, z), (cx + w / 2, z + h * 0.45), (cx + w * 0.3, z + h * 0.45),
               (cx + w * 0.3, z + h * 0.75), (cx + w * 0.12, z + h * 0.75), (cx, z + h), (cx - w * 0.12, z + h * 0.75),
               (cx - w * 0.3, z + h * 0.75), (cx - w * 0.3, z + h * 0.45), (cx - w / 2, z + h * 0.45)]
        mesh.prism(out, (), depth, M @ xz_plane(0, depth))


def window(pc, M, cx, z0, w, zs, depth, k=0.82, salt=True, columns=True):
    """Dressing for an arched opening cut through a wall of thickness `depth` (front face at local y = depth / 2): archivolt, sill,
    colonnettes, a dark panel behind the hole and a foil over the head."""
    tr, gl = pc.m("Trim"), pc.m("Gloom")
    f = depth / 2
    MO.arch_ring(tr, cx, w, zs, k, 0.9, 0.9, M @ T(0, f + 0.45, 0))
    gl.box((cx, -f - 0.35, (z0 + zs + w * 0.7) / 2), (w + 1.2, 0.5, zs + w * 0.75 - z0 + 1.0), M)
    tr.box((cx, f + 0.5, z0 - 0.4), (w + 2.6, 2.0, 0.8), M, bevel=0.1)
    if columns:
        for s in (-1, 1):
            tr.lathe([(0.55, z0), (0.42, z0 + 0.6), (0.42, zs - 0.8), (0.65, zs - 0.3), (0.65, zs)], 8,
                     M @ T(cx + s * (w / 2 + 0.2), f + 0.45, 0))
    tr.prism(foil(cx, zs + w * 0.95, w * 0.2, 4, 28), [foil(cx, zs + w * 0.95, w * 0.12, 4, 28)], 0.5,
             M @ T(0, f + 0.25, 0) @ xz_plane(0, 0.5))
    if salt:
        pc.ledge(M @ Vector((cx - w / 2 - 1.0, f + 0.6, 0)), M @ Vector((cx + w / 2 + 1.0, f + 0.6, 0)), z0, 1.6)


def facade(pc, M, x0, x1, z0, z1, depth, storeys, bays):
    """A dressed wall run from x0 to x1 (local x, outer face +y), footing z0 to top z1: `bays` arched windows on each storey
    (sill, springline, width), pilasters, string courses, a stepped cornice, a parapet and Persian merlons."""
    st, tr = pc.m("Stone"), pc.m("Trim")
    holes, wins = [], []
    pitch = (x1 - x0) / bays
    for (sill, zs, w) in storeys:
        for k in range(bays):
            cx = x0 + pitch * (k + 0.5)
            holes.append(lancet(cx, sill, w, zs, 0.82, 10))
            wins.append((cx, sill, w, zs))
    st.prism([(x0, z0), (x1, z0), (x1, z1), (x0, z1)], holes, depth, M @ xz_plane(0, depth))
    for cx, sill, w, zs in wins:
        window(pc, M, cx, sill, w, zs, depth)
    f = depth / 2
    for k in range(bays + 1):  # the end pilasters stand inside the corner so no slot opens against the next face
        px = min(max(x0 + pitch * k, x0 + 1.3), x1 - 1.3)
        tr.box((px, f + 0.45, (z0 + z1) / 2 - 1.0), (1.8, 0.9, z1 - z0 - 2.0), M, bevel=0.1)
    for (sill, zs, w) in storeys[1:]:
        zc = sill - 2.6
        tr.box(((x0 + x1) / 2, f + 0.7, zc), (x1 - x0 + 1.0, 1.4, 1.1), M, bevel=0.1)
        pc.ledge(M @ Vector((x0, f + 1.0, 0)), M @ Vector((x1, f + 1.0, 0)), zc + 0.55, 1.4)
    cornice(pc, M, x0, x1, z1, f)
    st.box(((x0 + x1) / 2, 0.0, z1 + 2.4), (x1 - x0, depth * 0.6, 3.0), M)
    persian_merlons(tr, x0 + 0.5, x1 - 0.5, z1 + 3.9, M)


def cornice(pc, M, x0, x1, z1, f):
    tr = pc.m("Trim")
    for (dz, dy, hh) in ((0.0, 0.8, 1.2), (1.2, 1.5, 1.0), (2.2, 2.2, 0.9)):
        tr.box(((x0 + x1) / 2, f + dy / 2, z1 - 1.6 + dz), (x1 - x0 + 2 * dy, dy + 0.4, hh), M, bevel=0.08)
    pc.ledge(M @ Vector((x0, f + 1.8, 0)), M @ Vector((x1, f + 1.8, 0)), z1 + 1.1, 2.2)


FACE_ROT = {"+y": 0.0, "-y": math.pi, "+x": -math.pi / 2, "-x": math.pi / 2}


def block(pc, x0, x1, y0, y1, z0, z1, faces, depth=4.0):
    """A walled block; faces = {face: (bays, storeys)} are dressed with facade(), the rest are plain walls with a cornice."""
    st = pc.m("Stone")
    runs = {"+y": (x0, x1, y1), "-y": (-x1, -x0, -y0), "+x": (-y1, -y0, x1), "-x": (y0, y1, -x0)}  # local x along each run
    for face, (a, b, off) in runs.items():
        M = Matrix.Rotation(FACE_ROT[face], 4, "Z") @ T(0, off - depth / 2, 0)
        if face in faces:
            bays, storeys = faces[face]
            facade(pc, M, a, b, z0, z1, depth, storeys, bays)
        else:
            st.prism([(a, z0), (b, z0), (b, z1 + 3.9), (a, z1 + 3.9)], (), depth, M @ xz_plane(0, depth))
            cornice(pc, M, a, b, z1, depth / 2)
    st.box(((x0 + x1) / 2, (y0 + y1) / 2, z1 - 0.5), (x1 - x0 - 2 * depth + 0.4, y1 - y0 - 2 * depth + 0.4, 1.0))


# ============================================================================================ domes
def bulb_profile(rb, rmax, z0, z1, n=26, neck=0.0):
    """Persian bulb: swells from rb to rmax over the lower fifth, then a pointed ogee to the tip at z1."""
    pts = []
    for k in range(n + 1):
        u = k / n
        if u < 0.22:
            r = rb + (rmax - rb) * math.sin(u / 0.22 * math.pi / 2)
        else:
            v = (u - 0.22) / 0.78
            r = rmax * (1 - v ** 1.7) ** 0.58
            r *= 1 - 0.1 * math.sin(math.pi * min(v / 0.92, 1.0)) ** 8 * neck
        pts.append((max(r, 0.0), z0 + (z1 - z0) * u))
    pts[-1] = (0.0, z1)
    return pts


def finial(pc, cx, cy, z, s):
    """Stacked gilt finial: collar, two balls, a spike."""
    pc.m("Gilt").lathe([(1.2 * s, z), (1.6 * s, z + 0.6 * s), (0.6 * s, z + 1.2 * s), (1.5 * s, z + 2.0 * s), (1.6 * s, z + 2.6 * s),
                        (0.5 * s, z + 3.6 * s), (1.1 * s, z + 4.2 * s), (1.1 * s, z + 4.8 * s), (0.4 * s, z + 5.6 * s),
                        (0.25 * s, z + 8.5 * s), (0.0, z + 11.0 * s)], 12, T(cx, cy, 0))


def small_dome(pc, cx, cy, z0, r, drum_h=8.0, ribs=12):
    """An octagonal drum with blind arches under a stone bulb dome with ribs and a gilt finial; returns the dome's tip."""
    tr = pc.m("Trim")
    tr.lathe([(r * 0.92, z0), (r * 0.92, z0 + drum_h), (r * 1.02, z0 + drum_h), (r * 1.02, z0 + drum_h + 0.9)], 8, T(cx, cy, 0),
             phase=math.pi / 8)
    rr = r * 0.92 * math.cos(math.pi / 8) + 0.05
    w = 2 * r * 0.92 * math.sin(math.pi / 8) * 0.48
    for k in range(8):
        a = TAU * (k + 0.5) / 8 + math.pi / 8 - math.pi / 8
        M = T(cx + rr * math.cos(a), cy + rr * math.sin(a), 0) @ Matrix.Rotation(a - math.pi / 2, 4, "Z")
        pc.m("Gloom").prism(lancet(0.0, z0 + 1.6, w, z0 + drum_h - w * 0.75, 0.82, 8), (), 0.3, M @ xz_plane(0.1, 0.3))
        MO.arch_ring(tr, 0.0, w, z0 + drum_h - w * 0.75, 0.82, 0.45, 0.5, M @ T(0, 0.4, 0))
    zt = z0 + drum_h + 0.9
    prof = bulb_profile(r, r * 1.12, zt, zt + r * 1.9, 18, neck=1.0)
    tr.lathe(prof, 24, T(cx, cy, 0))
    for k in range(ribs):
        a = TAU * k / ribs
        path = [Vector((cx + (pr + 0.18) * math.cos(a), cy + (pr + 0.18) * math.sin(a), pz)) for pr, pz in prof[:-2]]
        tr.sweep([(-0.22, -0.18), (0.22, -0.18), (0.22, 0.18), (-0.22, 0.18)], path)
    pc.ledge(Vector((cx - r, cy, 0)), Vector((cx + r, cy, 0)), zt + 0.4, 1.2)
    top = zt + r * 1.9
    finial(pc, cx, cy, top - 0.3, r * 0.22)
    return top


def rubble(mesh, c, s, rng):
    tmp = bmesh.new()
    bmesh.ops.create_icosphere(tmp, subdivisions=1, radius=1.0)
    sx, sy, sz = s * rng.uniform(0.8, 1.4), s * rng.uniform(0.8, 1.4), s * rng.uniform(0.5, 0.9)
    k = rng.uniform(0.85, 1.15)
    for v in tmp.verts:
        v.co = Vector((v.co.x * sx * k, v.co.y * sy * k, v.co.z * sz * k))
    mesh.merge(tmp, T(*c) @ Matrix.Rotation(rng.uniform(0, TAU), 4, "Z"))
    tmp.free()


def main_dome(pc, rng):
    """The gilded main dome on its arcaded drum, broken through on the front-left shoulder."""
    cx, cy = DOME_C
    st, tr, gi, gl = pc.m("Stone"), pc.m("Trim"), pc.m("Gilt"), pc.m("Gloom")
    # drum: 16 facets, each a wall panel with an arched window; pilasters at the corners; cornices
    nf = 16
    apo = DRUM_R * math.cos(math.pi / nf)
    side = 2 * DRUM_R * math.sin(math.pi / nf)
    for k in range(nf):
        a = TAU * (k + 0.5) / nf
        M = T(cx + (apo - 1.5) * math.cos(a), cy + (apo - 1.5) * math.sin(a), 0) @ Matrix.Rotation(a - math.pi / 2, 4, "Z")
        w, sill, zs = side * 0.46, DRUM_Z0 + 5.0, DRUM_Z1 - 9.0
        st.prism([(-side / 2, DRUM_Z0), (side / 2, DRUM_Z0), (side / 2, DRUM_Z1), (-side / 2, DRUM_Z1)],
                 [lancet(0.0, sill, w, zs, 0.82, 10)], 3.0, M @ xz_plane(0, 3.0))
        window(pc, M, 0.0, sill, w, zs, 3.0)
        b = TAU * k / nf
        tr.box((0.0, 0.0, (DRUM_Z0 + DRUM_Z1) / 2), (1.6, 1.6, DRUM_Z1 - DRUM_Z0),
               T(cx + (DRUM_R + 0.1) * math.cos(b), cy + (DRUM_R + 0.1) * math.sin(b), 0) @ Matrix.Rotation(b, 4, "Z"), bevel=0.1)
    tr.lathe([(DRUM_R + 1.6, DRUM_Z0 - 1.2), (DRUM_R + 1.6, DRUM_Z0 + 0.6), (DRUM_R + 0.4, DRUM_Z0 + 1.2)], 48, T(cx, cy, 0))
    tr.lathe([(DRUM_R + 0.2, DRUM_Z1 - 1.0), (DRUM_R + 1.8, DRUM_Z1), (DRUM_R + 2.6, DRUM_Z1 + 1.2), (DRUM_R + 2.6, DRUM_Z1 + 2.0),
              (DRUM_R + 0.6, DRUM_Z1 + 2.4)], 48, T(cx, cy, 0))
    pc.ledge(Vector((cx - DRUM_R - 2, cy, 0)), Vector((cx + DRUM_R + 2, cy, 0)), DRUM_Z1 + 2.2, 2.6)
    # the bulb: an outer gilt skin with a broken hole, a dark inner shell, a stone core round the break, ribs, the finial
    z0 = DRUM_Z1 + 2.4
    prof = bulb_profile(DOME_RB, DOME_RMAX, z0, DOME_TOP, 56, neck=0.6)
    nseg = 96
    hole_a, hole_u = math.radians(116.0), 0.4  # front-left shoulder (front is +y = 90 degrees)
    ph = [rng.uniform(0, TAU) for _ in range(4)]
    flakes = [(hole_a + rng.uniform(-0.75, 0.75), hole_u + rng.uniform(-0.3, 0.3), rng.uniform(0.04, 0.08)) for _ in range(7)]

    def field(a, u):
        """Signed distance-like value: > 0 solid skin, < 0 broken away (the main break and a few spalled flakes)."""
        da = (a - hole_a + math.pi) % TAU - math.pi
        phi = math.atan2(u - hole_u, da)
        jag = (0.2 * math.sin(3 * phi + ph[0]) + 0.13 * math.sin(7 * phi + ph[1]) + 0.08 * math.sin(13 * phi + ph[2])
               + 0.05 * math.sin(29 * phi + ph[3]))
        g = math.hypot(da / 0.4, (u - hole_u) / 0.19) - (1.0 + jag)
        for fa, fu, fr in flakes:
            g = min(g, math.hypot((a - fa + math.pi) % TAU - math.pi, (u - fu) * 1.6) / fr - 1.0)
        return g

    nr = len(prof)
    rings = [[Vector((cx + r * math.cos(TAU * j / nseg), cy + r * math.sin(TAU * j / nseg), z)) for j in range(nseg)]
             for r, z in prof]
    inner = [[Vector((cx + max(r - 1.6, 0) * math.cos(TAU * j / nseg), cy + max(r - 1.6, 0) * math.sin(TAU * j / nseg), z - 0.8))
              for j in range(nseg)] for r, z in prof]
    hv = [[field(TAU * j / nseg, i / (nr - 1)) for j in range(nseg)] for i in range(nr)]
    # marching-squares clip of each skin cell against the break, wound outward (Roblox culls back faces), so the edge runs smooth
    # and jagged instead of stepping cell by cell; a stone core strip joins the skin to the dark shell along every cut
    for i in range(nr - 1):
        for j in range(nseg):
            jn = (j + 1) % nseg
            corners = ((i, j), (i, jn), (i + 1, jn), (i + 1, j))
            vals = [hv[a][b] for a, b in corners]
            if min(vals) >= 0:
                gi.poly([rings[a][b] for a, b in corners], open_surface=True)
                continue
            if max(vals) < 0:
                continue
            out, ins, cuts = [], [], []
            for k in range(4):
                (a0, b0), (a1, b1) = corners[k], corners[(k + 1) % 4]
                v0, v1 = vals[k], vals[(k + 1) % 4]
                if v0 >= 0:
                    out.append(rings[a0][b0])
                    ins.append(None)
                if (v0 >= 0) != (v1 >= 0):
                    t = v0 / (v0 - v1)
                    po = rings[a0][b0].lerp(rings[a1][b1], t)
                    pi = inner[a0][b0].lerp(inner[a1][b1], t)
                    out.append(po)
                    ins.append(pi)
                    cuts.append((len(out) - 1, v0 >= 0))
            if len(out) >= 3:
                gi.poly(out, open_surface=True)
            for k, (idx, leaving) in enumerate(cuts):
                if not leaving:
                    continue
                nxt = next(((c, l) for c, l in cuts[k + 1:] + cuts[:k] if not l), None)
                if nxt is None:
                    continue
                e, n_ = idx, nxt[0]
                st.poly([out[e], ins[e], ins[n_], out[n_]], open_surface=True)
    gl.grid(inner[:-1], wrap=True, open_surface=True)
    rib = [(-0.55, -0.1), (0.55, -0.1), (0.38, 0.6), (-0.38, 0.6)]
    for k in range(16):
        j = k * nseg // 16
        seg = []
        for i in range(nr - 1):
            if hv[i][j] < 0.12:
                if len(seg) > 2:
                    gi.sweep(rib, seg)
                seg = []
                continue
            r, z = prof[i]
            seg.append(Vector((cx + (r + 0.05) * math.cos(TAU * j / nseg), cy + (r + 0.05) * math.sin(TAU * j / nseg), z)))
        if len(seg) > 2:
            gi.sweep(rib, seg)
    for k in range(32):  # a gilt lotus collar at the bulb's foot
        a = TAU * (k + 0.5) / 32
        r = DOME_RB + 0.6
        M = T(cx + r * math.cos(a), cy + r * math.sin(a), 0) @ Matrix.Rotation(a - math.pi / 2, 4, "Z")
        gi.prism([(-2.2, z0), (2.2, z0), (1.6, z0 + 2.6), (0.0, z0 + 4.6), (-1.6, z0 + 2.6)], (), 0.8, M @ xz_plane(0, 0.8))
    finial(pc, cx, cy, DOME_TOP - 0.5, 2.3)
    for _ in range(9):  # pieces of the break lying on the drum's cornice below it
        a = hole_a + rng.uniform(-0.35, 0.35)
        r = DRUM_R + rng.uniform(-0.5, 2.0)
        rubble(st, (cx + r * math.cos(a), cy + r * math.sin(a), DRUM_Z1 + 2.6), rng.uniform(0.9, 1.8), rng)
    return DOME_TOP + 11 * 2.3


# ============================================================================================ the gateway (pishtaq)
def pishtaq(pc, rng):
    """The tall gateway: a rectangular frame with a pointed arch that recedes through five archivolts to a sand-choked doorway."""
    x0, x1, yb, yf, top = PISH
    st, tr, gl = pc.m("Stone"), pc.m("Trim"), pc.m("Gloom")
    n = 5
    depth = (yf - yb) / (n + 1)
    widths = [GATE_W - k * 3.6 for k in range(n + 1)]
    springs = [GATE_SPRING - k * 1.2 for k in range(n + 1)]
    st.prism([(x0, Z0), (x1, Z0), (x1, top), (x0, top)], [lancet(0.0, Z0, widths[0], springs[0], 0.78, 14)], depth,
             T(0, yf - depth / 2, 0) @ xz_plane(0, depth))
    w0, apex0 = widths[0], max(p[1] for p in lancet(0.0, Z0, widths[0], springs[0], 0.78, 14))
    for sx in (-1, 1):  # the frame's solid flanks behind its face, and the mass over the arch
        st.box((sx * (x1 + w0 / 2) / 2, (yb + yf - depth) / 2, (Z0 + top) / 2), (x1 - w0 / 2, yf - depth - yb, top - Z0))
    st.box((0.0, (yb + yf - depth) / 2, (apex0 - 1.0 + top) / 2), (w0 + 0.2, yf - depth - yb, top - apex0 + 1.0))
    for k in range(1, n + 1):  # receding rings: each fills the step from the previous opening to its own
        y = yf - depth * (k + 0.5)
        role = tr if k % 2 else st
        role.prism(lancet(0.0, Z0, widths[k - 1] + 0.2, springs[k - 1], 0.78, 14), [lancet(0.0, Z0, widths[k], springs[k], 0.78, 14)],
                   depth, T(0, y, 0) @ xz_plane(0, depth))
        lip = lancet(0.0, Z0, widths[k] + 0.6, springs[k], 0.78, 14)
        tr.sweep([(-0.4, -0.4), (0.4, -0.4), (0.4, 0.4), (-0.4, 0.4)],
                 [Vector((px, y + depth / 2 + 0.1, pz)) for px, pz in lip[2:] + lip[:1]])
    wb = widths[-1]
    st.prism([(-wb / 2 - 0.5, Z0), (wb / 2 + 0.5, Z0), (wb / 2 + 0.5, top - 10), (-wb / 2 - 0.5, top - 10)],
             [lancet(0.0, Z0, 11.0, 18.0, 0.82, 10)], 2.5, T(0, yb + 1.25, 0) @ xz_plane(0, 2.5))
    gl.box((0.0, yb - 1.0, (Z0 + 26.0) / 2), (13.0, 0.6, 26.0 - Z0))
    MO.arch_ring(tr, 0.0, 11.0, 18.0, 0.82, 1.1, 1.0, T(0, yb + 3.0, 0))
    # the alfiz: a carved frame round the arch with a band of foils over it, rosettes in the spandrels
    zf0, zf1 = springs[0] + widths[0] * 0.78 + 3.5, top - 6.0
    for (xa, za, xb, zb, d) in ((x0 + 3, Z0, x0 + 5, zf1 + 0.3, 1.4), (x1 - 5, Z0, x1 - 3, zf1 + 0.3, 1.4),
                                (x0 + 5, zf1 - 2, x1 - 5, zf1, 1.1)):
        tr.box(((xa + xb) / 2, yf + d / 2, (za + zb) / 2), (xb - xa, d, zb - za), bevel=0.1)
    tr.box((0.0, yf + 0.5, (zf0 + zf1 - 2) / 2), (x1 - x0 - 10, 0.8, zf1 - 2 - zf0), bevel=0.05)
    for k in range(13):
        cx = x0 + 6.5 + k * (x1 - x0 - 13) / 12
        tr.prism(foil(cx, (zf0 + zf1 - 2) / 2, 1.6, 4, 20), [foil(cx, (zf0 + zf1 - 2) / 2, 0.9, 4, 20)], 0.5,
                 T(0, yf + 1.15, 0) @ xz_plane(0, 0.5))
    for s in (-1, 1):
        cxs = s * (widths[0] / 2 + (x1 - widths[0] / 2 - 5) / 2)
        cz = springs[0] + widths[0] * 0.42
        tr.prism(foil(cxs, cz, 4.6, 8, 48, 0.0), [foil(cxs, cz, 2.6, 8, 48, 0.0)], 0.8, T(0, yf + 0.4, 0) @ xz_plane(0, 0.8))
        pc.m("Gilt").lathe([(1.0, 0.0), (0.0, 0.8)], 12, T(cxs, yf + 0.8, cz) @ Matrix.Rotation(-math.pi / 2, 4, "X"))
    for (dz, dy, hh) in ((0.0, 1.0, 1.2), (1.2, 1.8, 1.0), (2.2, 2.6, 1.0)):
        tr.box((0.0, (yf + yb) / 2 + dy / 2, top - 1.4 + dz), (x1 - x0 + 2 * dy, yf - yb + dy, hh), bevel=0.08)
    pc.ledge(Vector((x0, yf + 2.0, 0)), Vector((x1, yf + 2.0, 0)), top + 1.3, 2.6)
    persian_merlons(tr, x0 + 1, x1 - 1, top + 1.8, T(0, yf - 1.0, 0), w=3.6, h=4.4, depth=1.8)
    for s in (-1, 1):  # guldastas: slender turrets at the frame's corners with tiny domes
        gx = s * (x1 + 1.5)
        tr.lathe([(2.6, Z0), (2.6, top - 4), (3.0, top - 3), (2.2, top - 2), (2.2, top + 9), (2.8, top + 10), (2.8, top + 11)], 8,
                 T(gx, yf - 1.5, 0), phase=math.pi / 8)
        for zz in range(int(Z0) + 8, int(top) - 6, 12):
            tr.lathe([(2.8, zz), (3.1, zz + 0.6), (2.8, zz + 1.2)], 8, T(gx, yf - 1.5, 0), phase=math.pi / 8)
        tr.lathe(bulb_profile(2.8, 3.3, top + 11, top + 17.5, 12, neck=1.0), 16, T(gx, yf - 1.5, 0))
        finial(pc, gx, yf - 1.5, top + 17.2, 0.7)
        # engaged colonnettes up the arch's jambs: base, shaft, a bell capital at the springing
        tr.lathe([(1.6, Z0), (1.6, Z0 + 1.2), (1.05, Z0 + 2.0), (1.05, springs[0] - 3.2), (1.4, springs[0] - 2.4), (1.05, springs[0] - 1.6),
                  (1.7, springs[0] - 0.4), (1.7, springs[0])], 10, T(s * (widths[0] / 2 + 0.9), yf + 0.3, 0))
    return top


# ============================================================================================ minarets
def minaret(pc, cx, cy, h_scale=1.0):
    """Square base, octagonal shaft with two corbelled balconies, an arcaded lantern and a needle spire; returns the tip."""
    st, tr, gl = pc.m("Stone"), pc.m("Trim"), pc.m("Gloom")
    base_top = 44.0
    st.box((cx, cy, (Z0 + base_top) / 2), (15.0, 15.0, base_top - Z0), bevel=0.2)
    for face in range(4):
        M = T(cx, cy, 0) @ Matrix.Rotation(face * math.pi / 2, 4, "Z") @ T(0, 7.5, 0)
        gl.box((0.0, 0.1, 30.0), (3.4, 0.4, 9.0), M)
        MO.arch_ring(tr, 0.0, 3.2, 31.5, 0.82, 0.5, 0.6, M @ T(0, 0.4, 0))
    tr.box((cx, cy, base_top + 0.5), (17.0, 17.0, 1.2), bevel=0.1)
    pc.ledge(Vector((cx - 8, cy + 8.2, 0)), Vector((cx + 8, cy + 8.2, 0)), base_top + 1.1, 1.6)
    z = base_top + 1.1
    z_b1, z_b2, z_top = z + 52 * h_scale, z + 92 * h_scale, z + 112 * h_scale
    oct8 = math.pi / 8
    st.lathe([(6.2, z), (6.2, z_b1)], 8, T(cx, cy, 0), phase=oct8)
    st.lathe([(5.2, z_b1), (5.2, z_b2)], 8, T(cx, cy, 0), phase=oct8)
    st.lathe([(4.2, z_b2), (4.2, z_top)], 8, T(cx, cy, 0), phase=oct8)
    for zz, r in ((z + 12, 6.2), (z + 26, 6.2), (z + 40, 6.2), (z_b1 + 14, 5.2), (z_b1 + 28, 5.2)):
        tr.lathe([(r + 0.1, zz), (r + 0.5, zz + 0.5), (r + 0.1, zz + 1.0)], 8, T(cx, cy, 0), phase=oct8)
    for zb, r in ((z_b1, 6.2), (z_b2, 5.2)):  # corbelled balcony: stepped rings, a deck, a balustrade of posts
        for (dr, dz) in ((0.6, -3.0), (1.4, -2.0), (2.4, -1.0)):
            tr.lathe([(r + dr - 0.8, zb + dz), (r + dr, zb + dz + 0.3), (r + dr, zb + dz + 1.0)], 16, T(cx, cy, 0))
        tr.lathe([(r + 3.0, zb), (r + 3.0, zb + 0.6)], 16, T(cx, cy, 0))
        pc.ledge(Vector((cx - r - 3, cy, 0)), Vector((cx + r + 3, cy, 0)), zb + 0.6, 2.0)
        for k in range(20):
            a = TAU * k / 20
            tr.box((cx + (r + 2.6) * math.cos(a), cy + (r + 2.6) * math.sin(a), zb + 1.8), (0.4, 0.4, 2.4))
        tr.lathe([(r + 2.9, zb + 3.0), (r + 2.9, zb + 3.4)], 16, T(cx, cy, 0))
    gl.lathe([(2.6, z_top), (2.6, z_top + 9)], 8, T(cx, cy, 0), phase=oct8)  # the lantern: eight posts round a dark core
    for k in range(8):
        a = TAU * k / 8 + oct8
        tr.box((cx + 3.9 * math.cos(a), cy + 3.9 * math.sin(a), z_top + 4.5), (1.0, 1.0, 9.0))
    for k in range(8):
        a = TAU * (k + 0.5) / 8 + oct8
        M = T(cx + 4.0 * math.cos(a), cy + 4.0 * math.sin(a), 0) @ Matrix.Rotation(a - math.pi / 2, 4, "Z")
        head = pointed(0.0, 3.0, z_top + 6.0, 0.82, 6)
        tr.prism(head + [(-1.6, z_top + 9.0), (1.6, z_top + 9.0)], (), 0.6, M @ xz_plane(0, 0.6))
    tr.lathe([(4.6, z_top + 9), (5.2, z_top + 9.8), (5.2, z_top + 10.8), (4.2, z_top + 11.4)], 16, T(cx, cy, 0))
    pc.ledge(Vector((cx - 5, cy, 0)), Vector((cx + 5, cy, 0)), z_top + 10.8, 1.4)
    tip = z_top + 11.4 + 34 * h_scale
    st.lathe([(4.0, z_top + 11.4), (3.4, z_top + 15), (2.2, z_top + 24), (0.9, tip - 6), (0.0, tip)], 8, T(cx, cy, 0), phase=oct8)
    for zz, r in ((z_top + 15, 3.5), (z_top + 22, 2.5)):
        tr.lathe([(r, zz), (r + 0.4, zz + 0.4), (r - 0.1, zz + 0.8)], 8, T(cx, cy, 0), phase=oct8)
    finial(pc, cx, cy, tip - 1.0, 0.55)
    return tip


# ============================================================================================ salt crust
def salt_crust(pc, rng):
    """White salt along every ledge: overlapping flattened lumps, thicker toward the middle of each run."""
    sa = pc.m("Salt")
    n = 0
    for a, b, z, depth in pc.ledges:
        L = (b - a).length
        if L < 0.5:
            continue
        t = (b - a).normalized()
        nrm = Vector((-t.y, t.x, 0))
        ang = math.atan2(t.y, t.x)
        k = max(int(L / 1.6), 2)
        for i in range(k):
            if rng.random() < 0.28:
                continue
            u = (i + rng.uniform(0.1, 0.9)) / k
            p = a + (b - a) * u + nrm * rng.uniform(-depth * 0.3, depth * 0.3)
            s = rng.uniform(0.5, 1.0) * (0.6 + 0.6 * math.sin(math.pi * u))
            tmp = bmesh.new()
            bmesh.ops.create_icosphere(tmp, subdivisions=1, radius=1.0)
            sx, sy = s * rng.uniform(1.2, 2.2), s * rng.uniform(0.6, 1.0) * min(depth, 2.4) / 1.6
            for v in tmp.verts:
                v.co = Vector((v.co.x * sx, v.co.y * sy, max(v.co.z, -0.2) * s * 0.55))
            sa.merge(tmp, T(p.x, p.y, z + 0.05) @ Matrix.Rotation(ang, 4, "Z"))
            tmp.free()
            n += 1
    log(f"salt crust {n} lumps on {len(pc.ledges)} ledges")


# ============================================================================================ assembly
def build(pc):
    rng = random.Random(116)
    hx0, hx1, hy0, hy1, htop = HALL
    upper = [(44.0, 51.0, 4.2)]  # the hall's flanks show only above the wing roofs
    pc.sec = "Crown"
    block(pc, hx0, hx1, hy0, hy1, Z0, htop, {"-y": (4, HALL_STOREYS), "+x": (4, upper), "-x": (4, upper)})
    wx0, wx1, wy0, wy1, wtop = WINGS
    pc.sec = "Wing"
    for s in (-1, 1):
        a, b = (wx0, wx1) if s > 0 else (-wx1, -wx0)
        block(pc, a, b, wy0, wy1, Z0, wtop, {"+y": (6, WING_STOREYS), "-y": (4, WING_STOREYS)})
        px, py, ps, pt = s * PAV[0], PAV[1], PAV[2], PAV[3]
        block(pc, px - ps / 2, px + ps / 2, py - ps / 2, py + ps / 2, Z0, pt,
              {"+y": (1, PAV_STOREYS), "-y": (1, PAV_STOREYS), ("+x" if s > 0 else "-x"): (1, PAV_STOREYS)})
        small_dome(pc, px, py, pt + 5.0, 11.0, drum_h=9.0)
        for (ox, oy) in ((-1, -1), (1, -1), (-1, 1), (1, 1)):  # pinnacles on the pavilion's parapet corners
            pc.m("Trim").lathe([(0.9, pt + 3.9), (0.9, pt + 7.0), (0.0, pt + 10.5)], 8,
                               T(px + ox * (ps / 2 - 1.2), py + oy * (ps / 2 - 1.2), 0))
    pc.sec = "Crown"
    for (dx, dy) in SMALL_DOMES[:2]:
        small_dome(pc, dx, dy, wtop + 5.0, 9.0, drum_h=7.0)
    small_dome(pc, SMALL_DOMES[2][0], SMALL_DOMES[2][1], htop + 5.0, 8.0, drum_h=6.0)
    top = main_dome(pc, rng)
    pc.sec = ""
    ptop = pishtaq(pc, rng)
    pc.sec = "Crown"
    tips = [minaret(pc, s * MIN_XY[0], MIN_XY[1], h) for s, h in ((-1, 1.0), (1, 0.92))]
    salt_crust(pc, rng)
    log(f"dome tip {top:.1f}  pishtaq top {ptop:.1f}  minaret tips {tips[0]:.1f} {tips[1]:.1f}")
    return {"dome_top": top, "pishtaq_top": ptop, "minarets": tips}


def objects(pc):
    out = {}
    for role in ROLES:
        if role not in pc.meshes:
            continue
        mesh = pc.meshes[role]
        bm = mesh.finish()
        me = bpy.data.meshes.new(mesh.name)
        bm.to_mesh(me)
        bm.free()
        me.shade_smooth()
        me.set_sharp_from_angle(angle=math.radians(38))
        me.validate(clean_customdata=False)
        ob = bpy.data.objects.new(mesh.name, me)
        bpy.context.scene.collection.objects.link(ob)
        out[role] = ob
    return out


# ============================================================================================ review renders (dune context)
def ground_context(Gd):
    """The rise round the palace from ground.json, and the dunes the Seats build, in clay."""
    m = Mesh("Dunes", "Clay", 8.0)
    rows = [[Vector((Gd.x0 + Gd.dx * i, Gd.y0 + Gd.dy * j, Gd.h[i][j])) for j in range(Gd.ny)] for i in range(Gd.nx)]
    m.grid(rows, expect=Vector((0, 0, 1)), open_surface=True)
    for st in Gd.seats:
        (x, y, z), (a, b, c) = st["kit"], st["size"]
        if st["mat"] == "Air":
            continue
        if st["shape"] == "Ball":
            r = a / 2
            m.lathe([(max(r * math.sin(math.pi * k / 12), 0.0), z - r * math.cos(math.pi * k / 12)) for k in range(13)], 28, T(x, y, 0))
        elif st["shape"] == "Cylinder":
            m.lathe([(a / 2, z - c / 2), (a / 2, z + c / 2)], 28, T(x, y, 0))
        else:
            m.box((x, y, z), (a, b, c))
    bm = m.finish()
    me = bpy.data.meshes.new("Dunes")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("Dunes", me)
    bpy.context.scene.collection.objects.link(ob)
    mat = bpy.data.materials.new("DuneClay")
    mat.use_nodes = True
    p = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    p.inputs["Base Color"].default_value = (0.78, 0.74, 0.66, 1)
    p.inputs["Roughness"].default_value = 0.95
    me.materials.append(mat)
    return ob


def light_clay():
    m = bpy.data.materials.new("PalaceClay")
    m.use_nodes = True
    p = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    p.inputs["Base Color"].default_value = (0.5, 0.44, 0.36, 1)
    p.inputs["Roughness"].default_value = 0.8
    return m


VIEWS = {
    # from the Gate Statue on the salt pan, 690 studs south (kit (0, 693, -98)): the acceptance view
    "statue": ((0, 680, -84), (0, 0, 70)),
    # the concept's angle: three-quarter from the front left, a little above the dunes
    "concept": ((-230, 250, 40), (-10, -10, 62)),
    "front": ((10, 190, 22), (0, 0, 60)),
    "q34r": ((240, 200, 70), (10, -20, 60)),
    "gate": ((18, 92, 10), (0, 20, 40)),
    "dome": ((-70, 60, 120), (-12, -18, 110)),
    "rear": ((-160, -300, 90), (0, -20, 60)),
    "side": ((-380, -20, 60), (0, -20, 60)),
}


def context_render(Gd, rdir, tag, samples=24):
    for o in list(bpy.data.objects):
        if o.type in ("LIGHT", "CAMERA") or o.name.startswith(("Ground", "Mannequin", "Dunes")):
            bpy.data.objects.remove(o, do_unlink=True)
    sc, cam, man = FG.setup_scene(samples)
    BR.cpu_only()
    for o in list(bpy.data.objects):
        if o.name in ("Ground",):
            o.hide_render = True
    man.location = (8.0, 60.0, 0.0)
    bg = next(n for n in sc.world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (0.62, 0.6, 0.62, 1)
    bg.inputs["Strength"].default_value = 0.7
    for L in (o for o in bpy.data.objects if o.type == "LIGHT"):
        L.data.color = (1.0, 0.93, 0.82)
    ground_context(Gd)
    sc.render.resolution_x, sc.render.resolution_y = 1600, 900
    sc.render.image_settings.file_format = "PNG"
    cam.data.lens = 30
    cam.data.clip_end = 6000
    out = []
    for name, (eye, look) in VIEWS.items():
        cam.location = eye
        d = Vector(look) - Vector(eye)
        cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
        f = Path(rdir) / f"{NAME}_{tag}_{name}.png"
        sc.render.filepath = str(f)
        bpy.ops.render.render(write_still=True)
        out.append(f)
        log(f"render {f.name}")
    return out


def main():
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = Path(a[0] if a else ROOT / "assets/source/landmarks/saltreach_palace").resolve()
    rdir = out / "renders"
    rdir.mkdir(parents=True, exist_ok=True)
    Gd = Ground(out / "ground.json")
    mode = os.environ.get("PALACE_MODE", "clay")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    t = time.time()
    pc = Piece()
    info = build(pc)
    lows = objects(pc)
    log("LOW " + " ".join(f"{r}={sum(len(p.vertices) - 2 for p in o.data.polygons)}" for r, o in lows.items())
        + f"  total={sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in lows.values())}  {time.time() - t:.1f}s")
    (out / "fit.json").write_text(json.dumps(info, indent=1))
    if mode == "clay":
        cm = light_clay()
        for o in lows.values():
            o.data.materials.append(cm)
        files = context_render(Gd, rdir, "clay", int(os.environ.get("VESP_RENDER_SAMPLES", 24)))
    else:
        import vesp_bake as VB
        BR.cpu_cycles()
        stone, metal, snow = H.src("medieval_blocks_03", "stone"), H.src("metal_plate_02", "metal"), H.src("snow_02", "salt")
        srcs = {"Stone": (stone, 6.0, 0.6), "StoneWing": (stone, 6.0, 0.6), "StoneCrown": (stone, 6.0, 0.6), "Trim": (stone, 4.5, 0.45), "TrimWing": (stone, 4.5, 0.45),
                "TrimCrown": (stone, 4.5, 0.45), "Gilt": (metal, 4.0, 0.5), "Gloom": (stone, 6.0, 0.8),
                "Salt": (snow, 3.0, 0.3)}
        highs = {}
        for i, (role, lo) in enumerate(lows.items()):
            s, tl, edge = srcs[role]
            highs[role] = BR.high_copy(lo, 131 + 7 * i, edge)
            highs[role].data.materials.append(VB.hi_material(f"Hi_Palace{role}", s, tile=tl))
            VB.unwrap(lo)
            log(f"HIGH {role} {VB.tris(highs[role])} tris")
        salt_stone = dict(base=0.62, grime=0.28, edge=0.4, sat=0.22, stone_tint=(1.06, 0.98, 0.86), cavity=0.55, rough_base=0.88,
                          lichen=0.35, lichen_col=(0.95, 0.94, 0.9), streak_dark=0.18)
        looks = {
            "Stone": VB.Look(**salt_stone), "StoneWing": VB.Look(**salt_stone), "StoneCrown": VB.Look(**salt_stone),
            "Trim": VB.Look(**dict(salt_stone, base=0.54, grime=0.36, cavity=0.7, stone_tint=(1.08, 0.94, 0.76))),
            "TrimWing": VB.Look(**dict(salt_stone, base=0.54, grime=0.36, cavity=0.7, stone_tint=(1.08, 0.94, 0.76))),
            "TrimCrown": VB.Look(**dict(salt_stone, base=0.54, grime=0.36, cavity=0.7, stone_tint=(1.08, 0.94, 0.76))),
            "Gilt": VB.Look(base=0.5, grime=0.42, edge=0.6, sat=0.78, stone_tint=(1.0, 0.76, 0.34), cavity=0.7, rough_base=0.42,
                            lichen=0.4, lichen_col=(0.92, 0.9, 0.84)),
            "Gloom": VB.Look(base=0.05, grime=0.2, edge=0.05, sat=0.2, stone_tint=(0.9, 0.82, 0.72), cavity=0.3, rough_base=0.95),
            "Salt": VB.Look(base=0.86, grime=0.08, edge=0.1, sat=0.08, stone_tint=(1.0, 0.98, 0.94), cavity=0.35, rough_base=0.75),
        }
        rkw = {"views": (("q34", 150.0), ("front", 180.0)), "ez": 6.0, "res": (1600, 1000)}
        files, entry = G.finish(NAME, "Saltreach", lows, highs, out, looks, {r: (0.35, 0.7) for r in lows},
                                "Poly Haven medieval_blocks_03, metal_plate_02, snow_02 (CC0)",
                                extra={"collision": {r: "PreciseConvexDecomposition" for r in ("Stone", "StoneWing", "StoneCrown")}},
                                builder=BUILDER, render_kw=rkw)
        G.merge_manifest(out, {NAME: entry}, "Saltreach landmark: Buried Salt Palace")
        files = files + context_render(Gd, rdir, "baked", 48)
    dst = rdir / f"{NAME}_{mode}_sheet.jpg"
    try:
        FG.sheet([files[:4], files[4:8]] if len(files) >= 8 else [files], dst)
        log("sheet", dst)
    except Exception as e:  # noqa: BLE001
        log("sheet skipped:", e)


if __name__ == "__main__":
    main()
