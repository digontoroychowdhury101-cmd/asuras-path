"""Frostmere colossal shrine: massing study for the creator (win-134, 4 Dec 2026).

Creator, 4 Dec: the first Frostmere shrine and waterfall "do not look colossal and grand enough"; this is also where the
player enters to fight Baize. This script lays the redesign out at full scale on the real ground (Overworld.heightAt,
exported by a temporary Lune probe to work/frost/hf.txt) and renders stills from the approach. Massing only: primitives
and simple materials, not upload kit. Design notes: side-session note frostmere-colossal-research.md and
workers/frostmere-shrine-blockout-plan.md.

Units: 1 Blender unit = 1 stud. Roblox (x, y, z) -> Blender (x, -z, y), so Blender +Y is Roblox -Z.

Run:  blender -b --factory-startup --python tools/blender/landmarks/frostmere_colossal_massing.py -- [OUTDIR] [shots]
"""
import math
import os
import sys

import bpy
import bmesh

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.join(ROOT, argv[0]) if argv else os.path.join(ROOT, "outputs", "claude-open-world-2026-11-14", "captures", "frostmere-colossal")
ONLY = set(argv[1].split(",")) if len(argv) > 1 else None
os.makedirs(OUT, exist_ok=True)


def B(x, y, z):
    """Roblox world point -> Blender."""
    return (x, -z, y)


# --- the plan (Roblox world numbers) -------------------------------------------------------------------------------
FLOOR = 376.0                 # arena floor: the frozen plunge-pool court
ARENA = (-2000.0, -4720.0)    # ring centre; the ring is 220 x 220 (Baize, clearance table) + 6 margin
RING = 220.0
PILLARS = [(-60, -50), (-60, 50), (60, -50), (60, 50)]  # BossBodies Beast: 8 x 8, 30 tall
TOWER = (-1852.0, -4720.0)    # front face on x -1884, outside the ring's margin
TOWER_TOP = FLOOR + 340.0
FACE_X = -1745.0              # the icefall's lower tier face
LIP = 990.0
FORECOURT = (-2240.0, -2116.0, -4790.0, -4650.0)  # x0, x1, z0, z1 at FLOOR
UPPER = (-2660.0, -2560.0, -4800.0, -4640.0, 412.0)  # the upper gate terrace (the reveal)

# --- scene -------------------------------------------------------------------------------------------------------
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
for name in ("COL_Reference", "COL_Terrain", "COL_Massing", "COL_Figures", "COL_Cameras"):
    scene.collection.children.link(bpy.data.collections.new(name))
COL = {c.name: c for c in bpy.data.collections}


def mat(name, color, rough=0.8, emit=None, strength=0.0, metal=0.0, alpha=1.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if emit:
        bsdf.inputs["Emission Color"].default_value = (*emit, 1)
        bsdf.inputs["Emission Strength"].default_value = strength
    if alpha < 1:
        bsdf.inputs["Alpha"].default_value = alpha
    return m


M = {
    "snow": mat("MAT_Snow", (0.86, 0.9, 0.96), 0.55),
    "rock": mat("MAT_RimRock", (0.075, 0.08, 0.1), 0.92),
    "ice": mat("MAT_Ice", (0.55, 0.78, 0.95), 0.12, emit=(0.35, 0.62, 0.9), strength=0.35),
    "iceDeep": mat("MAT_IceDeep", (0.22, 0.45, 0.7), 0.18, emit=(0.15, 0.35, 0.6), strength=0.25),
    "pool": mat("MAT_FrozenPool", (0.62, 0.78, 0.88), 0.08),
    "bone": mat("MAT_OssuaryStone", (0.62, 0.6, 0.55), 0.85),
    "boneDark": mat("MAT_OssuaryDark", (0.3, 0.29, 0.28), 0.9),
    "bronze": mat("MAT_Bronze", (0.45, 0.3, 0.14), 0.35, metal=1.0),
    "lantern": mat("MAT_Lantern", (1.0, 0.6, 0.25), 0.5, emit=(1.0, 0.55, 0.2), strength=25.0),
    "figure": mat("MAT_Figure", (0.55, 0.08, 0.06), 0.6),
    "baize": mat("MAT_Baize", (0.92, 0.9, 0.84), 0.7),
    "banner": mat("MAT_Banner", (0.35, 0.05, 0.05), 0.8),
}


def obj(name, mesh, col, material):
    o = bpy.data.objects.new(name, mesh)
    COL[col].objects.link(o)
    if material:
        o.data.materials.append(material)
    return o


def box(name, cx, cy, cz, sx, sy, sz, material, col="COL_Massing", yaw=0.0):
    """Roblox-axis box: centre (cx, cy, cz), sizes along Roblox X, Y, Z; yaw in degrees about Roblox Y."""
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= sx
        v.co.y *= sz
        v.co.z *= sy
    bm.to_mesh(me)
    bm.free()
    o = obj(name, me, col, material)
    o.location = B(cx, cy, cz)
    o.rotation_euler = (0, 0, math.radians(yaw))
    return o


def cyl(name, cx, cy, cz, r, h, material, col="COL_Massing", verts=24, r2=None):
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=verts, radius1=r, radius2=r if r2 is None else r2, depth=h)
    bm.to_mesh(me)
    bm.free()
    o = obj(name, me, col, material)
    o.location = B(cx, cy, cz)
    return o


def prism(name, pts, y0, y1, material, col="COL_Massing"):
    """Extrude a Roblox XZ polygon from y0 to y1."""
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bot = [bm.verts.new(B(x, y0, z)) for x, z in pts]
    top = [bm.verts.new(B(x, y1, z)) for x, z in pts]
    bm.faces.new(bot[::-1])
    bm.faces.new(top)
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((bot[i], bot[j], top[j], top[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    return obj(name, me, col, material)


# --- terrain from the exported heightfield ------------------------------------------------------------------------
def load_hf(path):
    rows, head, roads = [], None, []
    for line in open(path, encoding="utf-8"):
        if line.startswith("HF "):
            head = [int(v) for v in line.split()[1:]]
        elif line.startswith("R "):
            rows.append([float(v) for v in line.split()[1:]])
        elif line.startswith("ROAD "):
            parts = line.split()
            roads.append((parts[1], [tuple(float(c) for c in p.split(",")) for p in parts[2:]]))
    return head, rows, roads


(X0, X1, Z0, Z1, S), H, ROADS = load_hf(os.path.join(ROOT, "work", "frost", "hf.txt"))
NZ, NX = len(H), len(H[0])


def ground(x, z):
    j = min(max((x - X0) / S, 0), NX - 1.001)
    i = min(max((z - Z0) / S, 0), NZ - 1.001)
    j0, i0 = int(j), int(i)
    fx, fz = j - j0, i - i0
    a = H[i0][j0] * (1 - fx) + H[i0][j0 + 1] * fx
    b = H[i0 + 1][j0] * (1 - fx) + H[i0 + 1][j0 + 1] * fx
    return a * (1 - fz) + b * fz


def pads():
    """The study's own pads: ring + forecourt at FLOOR, the upper terrace, eased like Overworld box pads."""
    out = [
        (ARENA[0], ARENA[1], RING / 2 + 6, RING / 2 + 6, FLOOR - 0.5, 40),
        ((FORECOURT[0] + FORECOURT[1]) / 2, (FORECOURT[2] + FORECOURT[3]) / 2,
         (FORECOURT[1] - FORECOURT[0]) / 2, (FORECOURT[3] - FORECOURT[2]) / 2, FLOOR - 0.5, 30),
        ((UPPER[0] + UPPER[1]) / 2, (UPPER[2] + UPPER[3]) / 2, (UPPER[1] - UPPER[0]) / 2, (UPPER[3] - UPPER[2]) / 2,
         UPPER[4] - 0.5, 30),
        # the plunge pool round the tower, down to the fall's foot
        (-1815.0, -4720.0, 70.0, 200.0, FLOOR - 2.0, 25),
    ]
    return out


PADS = pads()


def smooth(t):
    t = min(max(t, 0.0), 1.0)
    return t * t * (3 - 2 * t)


def padded(x, z):
    h = ground(x, z)
    wsum, wt, wmax = 0.0, 0.0, 0.0
    for px, pz, hx, hz, y, blend in PADS:
        dx, dz = max(abs(x - px) - hx, 0), max(abs(z - pz) - hz, 0)
        w = 1 - smooth(math.sqrt(dx * dx + dz * dz) / blend)
        if w > 0:
            wsum += w
            wt += w * y
            wmax = max(wmax, w)
    if wmax > 0:
        h += wmax * (wt / wsum - h)
    # the stair bed: from the upper terrace down to the forecourt, 40 wide
    sx0, sx1 = UPPER[1], FORECOURT[0]
    if sx0 <= x <= sx1 and abs(z - ARENA[1]) < 20 + 12:
        t = (x - sx0) / (sx1 - sx0)
        y = UPPER[4] + (FLOOR - UPPER[4]) * t
        w = 1 - smooth((abs(z - ARENA[1]) - 20) / 12)
        h += w * (y - 0.6 - h)
    return h


def terrain():
    me = bpy.data.meshes.new("SM_Terrain")
    bm = bmesh.new()
    step = 2  # every second sample: 16 studs
    xs = list(range(0, NX, step))
    zs = list(range(0, NZ, step))
    grid = []
    for i in zs:
        row = []
        for j in xs:
            x, z = X0 + j * S, Z0 + i * S
            row.append(bm.verts.new(B(x, padded(x, z), z)))
        grid.append(row)
    for a in range(len(zs) - 1):
        for b in range(len(xs) - 1):
            bm.faces.new((grid[a][b], grid[a][b + 1], grid[a + 1][b + 1], grid[a + 1][b]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    o = obj("SM_Terrain", me, "COL_Terrain", None)
    # snow on the flats, rock on the steeps (world normal Z in Blender)
    m = bpy.data.materials.new("MAT_Ground")
    m.use_nodes = True
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.62
    ramp.color_ramp.elements[0].color = (0.1, 0.11, 0.14, 1)
    ramp.color_ramp.elements[1].position = 0.8
    ramp.color_ramp.elements[1].color = (0.84, 0.88, 0.95, 1)
    nt.links.new(geo.outputs["Normal"], sep.inputs[0])
    nt.links.new(sep.outputs["Z"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.75
    o.data.materials.append(m)
    for p in o.data.polygons:
        p.use_smooth = True
    return o


terrain()

# the high country beyond the rim (the world edge): a snow plateau and far peaks, so the skyline is not empty sky
prism("SM_RimPlateau", [(-1480, -5600), (-900, -5600), (-900, -3400), (-1480, -3400)], 300, 860, M["rock"], "COL_Terrain")
def rnd(seed):
    """Deterministic 0..1 noise from an integer seed (no random module state between runs)."""
    return (math.sin(seed * 12.9898 + 78.233) * 43758.5453) % 1.0


def crag(name, cx, cz, r, y0, y1, material, seed, sides=7, rings=6, top=0.3, lean=(0.0, 0.0), col="COL_Massing",
         cap=None):
    """A tapering, leaning rock mass: rings of jittered radius from y0 to y1, each ring stepped in or out a little so
    the flank shows ledges and strata (not a box, not a cone). lean = top drift in Roblox X, Z. cap = snow material on
    the upper ring faces."""
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    loops = []
    for i in range(rings + 1):
        t = i / rings
        y = y0 + (y1 - y0) * t
        rr = r * (1 - (1 - top) * t ** 0.8)
        ox, oz = lean[0] * t, lean[1] * t
        step = 1.0 + (0.12 if i % 2 else -0.06) * (1 - t)  # ledges: alternate rings step out and in
        ring = []
        for s in range(sides):
            a = 2 * math.pi * s / sides + 0.4 * rnd(seed + s)
            j = 0.75 + 0.5 * rnd(seed * 31 + i * 7 + s)
            ring.append(bm.verts.new(B(cx + ox + math.cos(a) * rr * j * step, y, cz + oz + math.sin(a) * rr * j * step)))
        loops.append(ring)
    bm.faces.new(loops[0][::-1])
    tipy = y1 + (y1 - y0) * 0.06 * rnd(seed + 99)
    tip = bm.verts.new(B(cx + lean[0] * 1.05, tipy, cz + lean[1] * 1.05))
    for i in range(rings):
        for s in range(sides):
            n = (s + 1) % sides
            bm.faces.new((loops[i][s], loops[i][n], loops[i + 1][n], loops[i + 1][s]))
    for s in range(sides):
        bm.faces.new((loops[-1][s], loops[-1][(s + 1) % sides], tip))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    o = obj(name, me, col, material)
    if cap is not None:
        o.data.materials.append(cap)
        for p in o.data.polygons:
            if p.normal.z > 0.55:
                p.material_index = 1
    return o


# far ranges: broad snow-capped crags beyond the rim and across the valley
for k, (px, pz, r, h) in enumerate([(-1200, -5250, 420, 1560), (-1000, -4500, 360, 1380), (-1250, -3850, 380, 1300),
                                    (-2600, -6300, 460, 1300), (-3350, -5950, 520, 1220), (-560, -4950, 560, 1780),
                                    (-700, -3700, 480, 1450)]):
    crag("SM_FarPeak_%d" % k, px, pz, r, 280, h, M["rock"], 500 + k * 17, sides=9, rings=7, top=0.08,
         lean=(40 * math.sin(k), 60 * math.cos(k)), col="COL_Terrain", cap=M["snow"])

# roads near the site, as low ribbons
for name, pts in ROADS:
    for k in range(1, len(pts)):
        (ax, az, ay), (bx, bz, by) = pts[k - 1], pts[k]
        L = math.hypot(bx - ax, bz - az)
        if L < 1:
            continue
        yaw = math.degrees(math.atan2(-(bz - az), bx - ax))
        box("SM_Road_%s_%d" % (name.replace(">", "_"), k), (ax + bx) / 2, (ay + by) / 2 + 0.6, (az + bz) / 2,
            L + 1, 1.2, 18, M["boneDark"], "COL_Reference", yaw=yaw)

# --- the icefall: three tiers on the rim wall, flanked by a concave cirque of dark buttresses ----------------------
# The cirque: crags on a concave arc round the court (centre of curvature west of the fall), the fall in its notch.
# The left shoulder (south, -Z: on the left as you face the fall from the approach) stands higher, so the skyline
# is not symmetric. A second row behind and above fills the arc to the rim plateau.
CC = (-2010.0, ARENA[1])  # centre of the arc
for row, (R, hbase, rbase) in enumerate([(300, 0, 95), (430, 120, 130)]):
    for k in range(14):
        a = math.radians(-112 + k * 16)  # around +X, from south-west of the court to north-west
        if abs(math.degrees(a)) < 26 and row == 0:
            continue  # the fall's notch
        x, z = CC[0] + R * math.cos(a), CC[1] + R * math.sin(a)
        if x < -2140 and row == 0:
            continue  # keep the processional axis and forecourt open to the west
        shoulder = 1.0 + (0.18 if z < ARENA[1] else 0.0)  # left shoulder higher
        near = 1 - abs(math.degrees(a)) / 112
        h = (FLOOR + 260 + 520 * near + hbase + 90 * rnd(k * 3 + row)) * shoulder
        # never into the fight: the crag's foot keeps 130 from the ring centre (half ring 110 + margin + air)
        r = min(rbase * (0.8 + 0.5 * rnd(k + 40 * row)), math.hypot(x - ARENA[0], z - ARENA[1]) - 130)
        if r < 30:
            continue
        crag("SM_Crag_%d_%d" % (row, k), x, z, r, FLOOR - 30, h, M["rock"],
             100 + k * 13 + row * 101, sides=7, rings=7, top=0.22 + 0.15 * rnd(k + 7),
             lean=(30 + 25 * rnd(k + 3), (z - CC[1]) * 0.08), cap=M["snow"])
# the mountain the fall hangs on: big crags behind the notch, their crowns notched round the lip
for k, (dz, h, r) in enumerate([(-150, LIP + 70, 150), (0, LIP + 30, 170), (150, LIP + 110, 150), (-60, LIP + 160, 120),
                                (90, LIP + 60, 130)]):
    crag("SM_RimCrag_%d" % k, FACE_X + 170 + 40 * rnd(k), ARENA[1] + dz, r, FLOOR - 30, h, M["rock"], 300 + k * 11,
         sides=8, rings=8, top=0.25, lean=(60, dz * 0.1), cap=M["snow"])

# The icefall: three tiers, each a curtain of fused ice columns of uneven girth, hanging from a brow and widening
# to a ragged hem; each tier set back and shifted a little off the axis, so the cascade steps and twists.
tiers = [  # (face x, y0, y1, width, z offset)
    (FACE_X, FLOOR - 4, 560, 420, 0),
    (FACE_X + 40, 540, 790, 300, -18),
    (FACE_X + 78, 770, LIP, 180, 10),
]
for k, (fx, y0, y1, w, zo) in enumerate(tiers):
    zc = ARENA[1] + zo
    # the backing sheet, set in from the face so the columns carry the silhouette
    box("SM_IceSheet_%d" % k, fx + 50, (y0 + y1) / 2, zc, 90, y1 - y0, w * 0.92, M["iceDeep"])
    n = int(w / 11)
    for c in range(n):
        u = (c + 0.5) / n
        z = zc - w / 2 + u * w
        edge = 1 - abs(2 * u - 1)  # columns near the middle of the tier hang longest
        hh = (y1 - y0) * (0.55 + 0.45 * edge ** 0.5) * (0.85 + 0.3 * rnd(c + 50 * k))
        rb = 7 + 9 * rnd(c * 3 + k)  # girth at the hem
        cyl("SM_IceColumn_%d_%d" % (k, c), fx - 4 + 10 * rnd(c + 9 * k), y1 - hh / 2, z, rb, hh, M["ice"], verts=7,
            r2=rb * 0.45)
    # the brow: a rolled lip of ice over each tier, and a few spears longer than the rest
    cyl("SM_IceBrow_%d" % k, fx + 6, y1 + 4, zc, 16, w + 24, M["ice"], verts=10).rotation_euler = (math.radians(90), 0, 0)
    for c in range(0, n, 4):
        z = zc - w / 2 + (c + 0.3) * w / n
        spear = 90 if c % 12 == 0 else 34
        cyl("SM_Icicle_%d_%d" % (k, c), fx - 10, y1 - spear / 2, z, 5, spear, M["ice"], verts=6, r2=0.4)
# the frozen spray at the foot: a hummocked bank where the fall met the pool
for k in range(11):
    z = ARENA[1] - 230 + k * 46
    crag("SM_FootBank_%d" % k, FACE_X - 20 - 20 * rnd(k), z, 34 + 14 * rnd(k + 5), FLOOR - 4, FLOOR + 30 + 40 * rnd(k + 9),
         M["ice"], 700 + k, sides=7, rings=3, top=0.35)
# (spindrift off the lip is a particle effect in game; a solid stand-in read as a grey slab, so the study leaves it out)

# --- the frozen plunge pool and the arena court ------------------------------------------------------------------
box("SM_FrozenPool", -1815, FLOOR - 2.5, ARENA[1], 140, 2, 400, M["pool"])
box("SM_CourtFloor", ARENA[0], FLOOR - 1.0, ARENA[1], RING, 2, RING, M["pool"])
# the ring's rim: a low broken Ossuary kerb outside the 6-stud margin (dressing, never inside the fight)
for k in range(28):
    t = k / 28 * 4
    side = int(t)
    f = t - side
    half = RING / 2 + 12
    if side == 0:
        x, z, yaw = ARENA[0] - half + f * 2 * half, ARENA[1] - half, 0
    elif side == 1:
        x, z, yaw = ARENA[0] + half, ARENA[1] - half + f * 2 * half, 90
    elif side == 2:
        x, z, yaw = ARENA[0] + half - f * 2 * half, ARENA[1] + half, 0
    else:
        x, z, yaw = ARENA[0] - half, ARENA[1] + half - f * 2 * half, 90
    if side == 3 and abs(z - ARENA[1]) < 30:
        continue  # the gate gap on the west face
    if side == 1 and abs(z - ARENA[1]) < 70:
        continue  # the tower stands there
    hgt = 4 + 6 * abs(math.sin(k * 1.9))
    box("SM_Kerb_%d" % k, x, FLOOR + hgt / 2, z, 22, hgt, 6, M["bone"], yaw=yaw)
# Baize's four perches: frost-split Ossuary piers (8 x 8 x 30, BossBodies Beast)
for k, (dx, dz) in enumerate(PILLARS):
    box("SM_Pier_%d" % k, ARENA[0] + dx, FLOOR + 15, ARENA[1] + dz, 8, 30, 8, M["bone"])
    box("SM_PierCap_%d" % k, ARENA[0] + dx, FLOOR + 31, ARENA[1] + dz, 11, 2, 11, M["boneDark"])
    box("SM_PierIce_%d" % k, ARENA[0] + dx + 3, FLOOR + 10, ARENA[1] + dz, 4, 20, 9, M["ice"])

# --- the bell tower: Ossuary masonry, 340 above the court, ice to two thirds of its height ----------------------
tx, tz = TOWER
box("SM_TowerPlinth", tx + 18, FLOOR + 10, tz, 100, 20, 120, M["boneDark"])
# three shaft stages, each narrower, with stepped corner buttresses and a deep stone eave (no clock face, no spire)
stages = [(64, 100), (58, 80), (52, 60)]
y = FLOOR + 20
for k, (w, h) in enumerate(stages):
    box("SM_TowerShaft_%d" % k, tx, y + h / 2, tz, w, h, w, M["bone"])
    for sx in (-1, 1):
        for sz in (-1, 1):
            bw = 12 - 2 * k
            box("SM_TowerButtress_%d_%d_%d" % (k, sx, sz), tx + sx * (w / 2 + bw / 2 - 3), y + (h - 8) / 2,
                tz + sz * (w / 2 + bw / 2 - 3), bw, h - 8, bw, M["bone"])
    box("SM_TowerEave_%d" % k, tx, y + h + 1.5, tz, w + 26, 3, w + 26, M["boneDark"])
    box("SM_TowerEaveBand_%d" % k, tx, y + h - 3, tz, w + 6, 6, w + 6, M["boneDark"])
    # lancets at avatar scale, three a face on the court side and the flanks: the cue that tells you its size
    for c in range(3):
        off = (c - 1) * w / 3.2
        box("SM_TowerLancetW_%d_%d" % (k, c), tx - w / 2 - 0.5, y + h * 0.55, tz + off, 1, 12, 4, M["boneDark"])
        box("SM_TowerLancetN_%d_%d" % (k, c), tx + off, y + h * 0.55, tz - w / 2 - 0.5, 4, 12, 1, M["boneDark"])
        box("SM_TowerLancetS_%d_%d" % (k, c), tx + off, y + h * 0.55, tz + w / 2 + 0.5, 4, 12, 1, M["boneDark"])
    y += h
# the belfry: open on all four sides between corner piers, the great bell hanging in the middle, a parapet over it
bw, bh = 48, 50
for sx in (-1, 1):
    for sz in (-1, 1):
        box("SM_BelfryPier_%d_%d" % (sx, sz), tx + sx * (bw / 2 - 6), y + bh / 2, tz + sz * (bw / 2 - 6), 12, bh, 12,
            M["bone"])
box("SM_BelfryFloor", tx, y + 1, tz, bw, 2, bw, M["boneDark"])
box("SM_BelfryHead", tx, y + bh + 3, tz, bw + 8, 6, bw + 8, M["boneDark"])
cyl("SM_GreatBell", tx, y + bh - 16, tz, 13, 26, M["bronze"], r2=7)
y += bh + 6
# the crown: stepped stone slabs and a squat finial, 340 above the court in all
for k, (w, h) in enumerate([(44, 8), (34, 8), (24, 7), (14, 7)]):
    box("SM_TowerCrown_%d" % k, tx, y + h / 2, tz, w, h, w, M["boneDark"] if k % 2 else M["bone"])
    y += h
cyl("SM_TowerFinial", tx, y + (TOWER_TOP - y) / 2, tz, 4, TOWER_TOP - y, M["bronze"], verts=8, r2=1.5)
# the ice that has swallowed the tower's lower two thirds, heaped on the fall side and thinning round the front
crag("SM_TowerIce_E", tx + 34, tz, 52, FLOOR, FLOOR + 235, M["ice"], 901, sides=8, rings=5, top=0.45, lean=(-8, 0))
crag("SM_TowerIce_N", tx + 8, tz - 38, 26, FLOOR, FLOOR + 170, M["ice"], 911, sides=7, rings=4, top=0.4, lean=(-4, 6))
crag("SM_TowerIce_S", tx + 8, tz + 38, 26, FLOOR, FLOOR + 140, M["ice"], 921, sides=7, rings=4, top=0.4, lean=(-4, -6))
# the porch on the ring's edge: an arch with the low mourning bell, reachable from the floor
box("SM_PorchPierN", -1888, FLOOR + 12, tz - 14, 6, 24, 6, M["bone"])
box("SM_PorchPierS", -1888, FLOOR + 12, tz + 14, 6, 24, 6, M["bone"])
box("SM_PorchLintel", -1888, FLOOR + 27, tz, 8, 6, 36, M["boneDark"])
cyl("SM_MourningBell", -1888, FLOOR + 17, tz, 4, 8, M["bronze"], r2=2.5)

# --- forecourt, chapel, cloisters, lanterns, the processional stair and the upper gate ---------------------------
fx0, fx1, fz0, fz1 = FORECOURT
box("SM_Forecourt", (fx0 + fx1) / 2, FLOOR - 1, (fz0 + fz1) / 2, fx1 - fx0, 2, fz1 - fz0, M["bone"])
# the fog gate: a 60-wide Ossuary arch on the ring's west face
box("SM_FogGatePierN", -2122, FLOOR + 24, ARENA[1] - 34, 10, 48, 10, M["bone"])
box("SM_FogGatePierS", -2122, FLOOR + 24, ARENA[1] + 34, 10, 48, 10, M["bone"])
box("SM_FogGateLintel", -2122, FLOOR + 52, ARENA[1], 12, 8, 78, M["boneDark"])
# the Ossuary chapel on the north flank: 100 x 70, ridge ~70, its front to the axis
box("SM_Chapel", -2185, FLOOR + 22, -4605, 96, 44, 66, M["bone"])
prism("SM_ChapelRoof", [(-2237, -4640), (-2133, -4640), (-2133, -4570), (-2237, -4570)], FLOOR + 44, FLOOR + 50,
      M["boneDark"])
box("SM_ChapelRidge", -2185, FLOOR + 62, -4605, 100, 24, 30, M["boneDark"])
box("SM_ChapelDoor", -2185, FLOOR + 6, -4638.5, 8, 12, 1, M["boneDark"])
# cloisters on the south flank: an arcade of ossuary bays
for k in range(7):
    x = -2232 + k * 16
    box("SM_CloisterPier_%d" % k, x, FLOOR + 7, -4818, 3, 14, 3, M["bone"])
box("SM_CloisterRoof", -2184, FLOOR + 15, -4824, 104, 3, 22, M["boneDark"])
box("SM_CloisterWall", -2184, FLOOR + 8, -4834, 104, 16, 2, M["bone"])
# lantern avenue along the axis, forecourt and stair
for k in range(6):
    for side in (-1, 1):
        x = -2228 + k * 20
        box("SM_LanternPost_%d_%d" % (k, side), x, FLOOR + 3, ARENA[1] + side * 26, 1.6, 6, 1.6, M["bone"])
        box("SM_Lantern_%d_%d" % (k, side), x, FLOOR + 6.8, ARENA[1] + side * 26, 2.2, 1.8, 2.2, M["lantern"])
# banners (40 tall) at the forecourt corners
for k, (x, z) in enumerate([(-2236, -4655), (-2236, -4785), (-2126, -4655), (-2126, -4785)]):
    box("SM_BannerPole_%d" % k, x, FLOOR + 20, z, 1.2, 40, 1.2, M["boneDark"])
    box("SM_Banner_%d" % k, x + 2.5, FLOOR + 30, z, 0.3, 18, 4, M["banner"])
# the processional stair: 40 wide, from the upper gate terrace (412) down east to the forecourt, landings every 80
ux0, ux1, uz0, uz1, uy = UPPER
run = fx0 - ux1
steps = int(round(uy - FLOOR))
for k in range(steps):
    x = ux1 + (k + 0.5) * run / steps
    yv = uy - (k + 1) * (uy - FLOOR) / steps
    box("SM_Step_%d" % k, x, (yv + ground(x, ARENA[1]) - 6) / 2 + 0.5, ARENA[1], run / steps + 0.2,
        max(yv - ground(x, ARENA[1]) + 7, 2), 40, M["bone"])
for side in (-1, 1):
    for k in range(9):
        x = ux1 + k * run / 8
        yv = uy + (FLOOR - uy) * k / 8
        box("SM_StairLantern_%d_%d" % (k, side), x, yv + 4, ARENA[1] + side * 23, 2.2, 1.8, 2.2, M["lantern"])
# the upper gate terrace and the processional gate (60 wide, 40 high) that frames the first full view
box("SM_UpperTerrace", (ux0 + ux1) / 2, uy - 1, (uz0 + uz1) / 2, ux1 - ux0, 2, uz1 - uz0, M["bone"])
box("SM_GatePierN", ux1 - 6, uy + 20, ARENA[1] - 34, 10, 40, 10, M["bone"])
box("SM_GatePierS", ux1 - 6, uy + 20, ARENA[1] + 34, 10, 40, 10, M["bone"])
box("SM_GateLintel", ux1 - 6, uy + 43, ARENA[1], 14, 8, 82, M["boneDark"])
box("SM_GateRoof", ux1 - 6, uy + 50, ARENA[1], 20, 4, 90, M["boneDark"])

# --- scale: avatars (5 studs) and Baize (scale 1.5, curled at the porch over the dead sister) -------------------
def figure(name, x, z, y=None):
    gy = padded(x, z) if y is None else y
    cyl(name, x, gy + 2.5, z, 0.9, 5, M["figure"], "COL_Figures", verts=10)


figure("FIG_UpperGate", -2575, ARENA[1] - 4, uy)
figure("FIG_UpperGate2", -2578, ARENA[1] + 3, uy)
figure("FIG_Forecourt", -2150, ARENA[1] + 6, FLOOR)
figure("FIG_Arena", -2040, ARENA[1] + 20, FLOOR)
box("FIG_Baize", -1915, FLOOR + 6, ARENA[1] + 8, 22, 12, 12, M["baize"], "COL_Figures", yaw=20)
box("FIG_Sister", -1906, FLOOR + 1, ARENA[1] - 10, 6, 2, 2, M["boneDark"], "COL_Figures")

# --- light and air -----------------------------------------------------------------------------------------------
sun = bpy.data.lights.new("LGT_Sun", "SUN")
sun.energy = 4.8
sun.angle = math.radians(0.6)
sun.color = (1.0, 0.97, 0.93)
so = bpy.data.objects.new("LGT_Sun", sun)
COL["COL_Reference"].objects.link(so)
# low afternoon sun from the west-south-west: the cirque faces west, so its face takes the light and the
# buttresses throw long blue shadows across the court
so.rotation_euler = (math.radians(70), 0, math.radians(-112))

world = bpy.data.worlds.new("WORLD_Frost")
scene.world = world
world.use_nodes = True
wn = world.node_tree
bg = next(n for n in wn.nodes if n.type == "BACKGROUND")
# A cold sky graded from a pale horizon to a deeper zenith (view direction Z). No world volume: over thousands of studs
# it swallowed the sun and blacked the sky out (first render, 4 Dec).
coord = wn.nodes.new("ShaderNodeTexCoord")
sep = wn.nodes.new("ShaderNodeSeparateXYZ")
ramp = wn.nodes.new("ShaderNodeValToRGB")
ramp.color_ramp.elements[0].position = 0.0
ramp.color_ramp.elements[0].color = (0.78, 0.84, 0.92, 1)
ramp.color_ramp.elements[1].position = 0.55
ramp.color_ramp.elements[1].color = (0.14, 0.23, 0.42, 1)
wn.links.new(coord.outputs["Generated"], sep.inputs[0])
wn.links.new(sep.outputs["Z"], ramp.inputs["Fac"])
wn.links.new(ramp.outputs["Color"], bg.inputs["Color"])
bg.inputs["Strength"].default_value = 1.0

# render engine: EEVEE if offered (names differ between versions), else Cycles
engines = [i.identifier for i in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
for e in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE", "CYCLES"):
    if e in engines:
        try:
            scene.render.engine = e
            break
        except TypeError:
            continue
ee = getattr(scene, "eevee", None)
if ee is not None:
    for attr, val in (("volumetric_end", 6000.0), ("volumetric_start", 1.0), ("volumetric_tile_size", "8"),
                      ("use_shadows", True), ("taa_render_samples", 64), ("use_raytracing", True)):
        try:
            setattr(ee, attr, val)
        except (AttributeError, TypeError):
            pass
scene.render.resolution_x, scene.render.resolution_y = 1920, 1080
scene.render.image_settings.file_format = "PNG"
try:
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"
except TypeError:
    pass
scene.view_settings.exposure = 0.0

# --- the shots (Roblox eye positions; eye = ground + 6) ----------------------------------------------------------
def shoot(name, eye, target, lens=24.0, eyeAbove=6.0):
    ex, ey, ez = eye
    if ey is None:
        ey = padded(ex, ez) + eyeAbove
    cam = bpy.data.cameras.new("CAM_" + name)
    cam.lens = lens
    cam.clip_start, cam.clip_end = 0.5, 20000
    c = bpy.data.objects.new("CAM_" + name, cam)
    COL["COL_Cameras"].objects.link(c)
    c.location = B(ex, ey, ez)
    t = bpy.data.objects.new("EMPTY_CamTarget_" + name, None)
    COL["COL_Cameras"].objects.link(t)
    t.location = B(*target)
    con = c.constraints.new("TRACK_TO")
    con.target, con.track_axis, con.up_axis = t, "TRACK_NEGATIVE_Z", "UP_Y"
    return name, c


SHOTS = [
    # far road, below the Bamboo altar: only the crown and the upper tier should show over the ridge
    shoot("01_far_road", (-2571, None, -3737), (-1745, 760, -4720), 30),
    # mid road at the spur, 690 out: the full face reads
    shoot("02_spur_road", (-2690, None, -4640), (-1760, 640, -4720), 24),
    # the upper gate: the first full view, framed by the processional gate
    shoot("03_upper_gate", (-2640, None, -4720), (-1800, 600, -4720), 20),
    # the forecourt at the fog gate: the court, the piers, the tower porch and the fall above
    shoot("04_fog_gate", (-2150, None, -4720), (-1850, 560, -4720), 16),
    # inside the ring by a pier, looking up past the tower to the lip
    shoot("05_arena", (-2100, None, -4704), (-1880, 470, -4720), 16),
    # aerial over the approach, for scale against the whole site
    shoot("06_aerial", (-2900, 1250, -5350), (-1980, 480, -4700), 24),
    # the road's best reveal (sightline audit, frostmere-sightlines.md): S1, 886 out; face 400..1050, tower and arena all show
    shoot("07_s1_reveal", (-2800, None, -5100), (-1790, 640, -4720), 26),
]

for name, cam in SHOTS:
    if ONLY and name not in ONLY and name[:2] not in ONLY:
        continue
    scene.camera = cam
    scene.render.filepath = os.path.join(OUT, "frostmere_colossal_%s.png" % name)
    bpy.ops.render.render(write_still=True)
    print("RENDERED", scene.render.filepath)

bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, "work", "frost", "frostmere_colossal_massing.blend"))
print("MASSING_DONE")
