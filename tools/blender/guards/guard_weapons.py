"""M1-07: the first three guards' weapons, built in code (ruler shapes), one weapon per run.

blender -b --factory-startup -P tools/blender/guards/guard_weapons.py -- <PickStaff|TollPole|QuartermasterBlade>

Each weapon draws over its kind's stock part (WeaponModels.STOCK), so the hit stays the kind's: origin at the stock
part's centre, the reach axis along Blender +Y (glTF -Z, the game's blade direction), the hand 0.4 stud inside the
butt end, and the grip-to-tip length within 10 % of the stock part's (work/expansion/m107/test_guard_weapons.luau).
All three share one packed 2048 atlas (GuardArms_*). Part, cameras, lights and the PNG writer come from jian.py.
"""
import json
import math
import os
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools/blender"))
import jian  # noqa: E402

SIDE = 2048
Q = 512
TILES = {
    "Wood": (0, 0, SIDE, Q),
    "Iron": (0, Q, Q, Q), "Edge": (Q, Q, Q, Q), "Wrap": (2 * Q, Q, Q, Q), "Rawhide": (3 * Q, Q, Q, Q),
    "Bronze": (0, 2 * Q, Q, Q), "Cord": (Q, 2 * Q, Q, Q), "Steel": (2 * Q, 2 * Q, Q, Q), "SteelEdge": (3 * Q, 2 * Q, Q, Q),
    "Lacquer": (0, 3 * Q, Q, Q), "Leather": (Q, 3 * Q, Q, Q), "Salt": (2 * Q, 3 * Q, Q, Q), "Brass": (3 * Q, 3 * Q, Q, Q),
}
# sRGB base, metalness, roughness. Bronze is aged dark bell bronze with no green (creator, 8 Dec).
FINISHES = {
    "Wood": ((50, 36, 25), 0.0, 0.62), "Iron": ((98, 94, 88), 0.78, 0.52), "Edge": ((170, 168, 160), 0.88, 0.30),
    "Wrap": ((74, 64, 49), 0.0, 0.86), "Rawhide": ((92, 72, 49), 0.0, 0.58), "Bronze": ((72, 52, 32), 0.80, 0.50),
    "Cord": ((58, 43, 30), 0.0, 0.82), "Steel": ((124, 132, 134), 0.90, 0.34), "SteelEdge": ((192, 198, 196), 0.93, 0.21),
    "Lacquer": ((104, 38, 28), 0.0, 0.40), "Leather": ((66, 45, 31), 0.0, 0.60), "Salt": ((206, 200, 186), 0.0, 0.90),
    "Brass": ((152, 118, 64), 0.85, 0.34),
}
jian.TILES = TILES  # Part.surface maps its 0-1 UVs into these tiles

STOCK = {"Guandao": 8.5, "Jian": 4.2}  # WeaponModels.STOCK Size.Z
GRIP_INSET = 0.4  # CharacterService: the hand sits 0.4 stud inside the butt end


def blob(rng, h, w, cells):
    """Smooth value noise in [-1, 1]: a coarse random grid, interpolated along both axes."""
    grid = rng.uniform(-1, 1, (cells + 1, cells + 1))
    xs, ys = np.linspace(0, cells, w), np.linspace(0, cells, h)
    rows = np.array([np.interp(xs, np.arange(cells + 1), r) for r in grid])
    return np.array([np.interp(ys, np.arange(cells + 1), rows[:, i]) for i in range(w)]).T


def atlas(directory):
    colors, orm, normals = (np.zeros((SIDE, SIDE, 3), dtype=np.uint8) for _ in range(3))
    rng = np.random.default_rng(1207)
    for name, (x, y, w, h) in TILES.items():
        base, metal, rough = FINISHES[name]
        u, v = np.meshgrid(np.linspace(0, 1, w), np.linspace(0, 1, h))
        grain = rng.normal(0, 1, (h, w)) * 0.18
        low = blob(rng, h, w, 6)
        if name == "Wood":  # u runs along the pole, v around it: grain lines follow the length
            field = 0.55 * np.sin(170 * v + 2.4 * np.sin(9 * u) + 1.5 * low) + 0.35 * low + 0.25 * np.sin(31 * v)
            field += 0.35 * np.maximum(0, blob(rng, h, w, 40)) ** 3  # knots and handling marks
        elif name in {"Iron", "Edge"}:
            pits = np.maximum(0, blob(rng, h, w, 60) - 0.55) * (4 if name == "Iron" else 0.5)
            field = 0.6 * low - pits + (0.06 * np.sin(260 * u) if name == "Edge" else 0)
        elif name in {"Wrap", "Cord"}:
            field = 0.5 * low + 0.55 * np.sin(420 * u + 40 * v) * np.sin(310 * v - 30 * u)
        elif name == "Rawhide":
            field = 0.5 * low + 0.25 * blob(rng, h, w, 25)
        elif name == "Salt":
            field = 0.4 * low + 1.2 * (blob(rng, h, w, 80) > 0.5)
        elif name in {"Bronze", "Brass"}:  # cast metal: soft mottling, no banding
            field = 0.6 * low + 0.35 * blob(rng, h, w, 30)
        else:
            field = 0.7 * low + 0.25 * np.sin(55 * u + 13 * v)
        field = field + grain
        tile = np.s_[y:y + h, x:x + w]
        colors[tile] = np.clip(np.array(base)[None, None, :] + field[:, :, None] * (9 if name == "Salt" else 13), 0, 255)
        orm[tile] = np.stack([np.full_like(field, 255), np.clip(255 * rough + 14 * field, 0, 255), np.full_like(field, metal * 255)], axis=-1)
        dy, dx = np.gradient(field)
        normal = np.stack([-dx * 0.22, dy * 0.22, np.ones_like(field)], axis=-1)
        normal /= np.linalg.norm(normal, axis=-1, keepdims=True)
        normals[tile] = np.rint(np.clip(normal * 0.5 + 0.5, 0, 1) * 255)
    for name, data in (("Color", colors), ("MetalRough", orm), ("Normal", normals)):
        jian.png(directory / f"GuardArms_{name}.png", data)


def material(directory):
    mat = bpy.data.materials.new("GuardArms_Atlas")
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
    coords = nodes.new("ShaderNodeUVMap")
    coords.uv_map = "FinishAtlas"
    for name in ("Color", "MetalRough", "Normal"):
        tex = nodes.new("ShaderNodeTexImage")
        tex.image = bpy.data.images.load(str(directory / f"GuardArms_{name}.png"))
        tex.image.colorspace_settings.name = "sRGB" if name == "Color" else "Non-Color"
        tex.image.pack()
        links.new(coords.outputs["UV"], tex.inputs["Vector"])
        if name == "Color":
            links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
        elif name == "Normal":
            nm = nodes.new("ShaderNodeNormalMap")
            nm.uv_map = "FinishAtlas"
            nm.inputs["Strength"].default_value = 0.7
            links.new(tex.outputs["Color"], nm.inputs["Color"])
            links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
        else:
            split = nodes.new("ShaderNodeSeparateColor")
            links.new(tex.outputs["Color"], split.inputs["Color"])
            links.new(split.outputs["Green"], bsdf.inputs["Roughness"])
            links.new(split.outputs["Blue"], bsdf.inputs["Metallic"])
    return mat



def facet(part, profile, tile, sides, phase=0.0):
    """jian.Part.cylinder, flat-shaded: a smooth 4-sided section renders as a round rod."""
    part.rings([[(t * math.cos(phase + a * math.tau / sides), y, w * math.sin(phase + a * math.tau / sides)) for a in range(sides)]
                for y, t, w in profile], tile, smooth=False)

def resample(profile, per=3):
    """Catmull-Rom through (y, t, w) profile points, `per` steps per span: smooth outlines without hand-placed rings."""
    pts = [profile[0]] + list(profile) + [profile[-1]]
    out = []
    for i in range(1, len(pts) - 2):
        p0, p1, p2, p3 = (pts[i + k] for k in (-1, 0, 1, 2))
        for n in range(per):
            u = n / per
            out.append(tuple(0.5 * (2 * b + (-a + c) * u + (2 * a - 5 * b + 4 * c - d) * u * u + (-a + 3 * b - 3 * c + d) * u ** 3)
                             for a, b, c, d in zip(p0, p1, p2, p3)))
    out.append(profile[-1])
    return out


def sweep(part, path, radii, tile, sides=8, phase=0.0, up=(0, 1, 0), smooth=False):
    """Closed sections along a path; radii[i] = (r along `up`, r across it)."""
    pts = [Vector(p) for p in path]
    upv = Vector(up)
    sections = []
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        n = (upv - d * upv.dot(d)).normalized()
        b = d.cross(n)
        ru, rb = radii[i]
        sections.append([tuple(p + n * ru * math.cos(phase + a * math.tau / sides) + b * rb * math.sin(phase + a * math.tau / sides))
                         for a in range(sides)])
    part.rings(sections, tile, smooth=smooth)


def arm(part, along, size, tile, edge_tile, sides, phase, n=12, split=0.66, smooth=False):
    """A forged arm in two sweeps that share a section: worn bright past `split`."""
    ts = [i / (n - 1) for i in range(n)]
    k = round(split * (n - 1))
    sweep(part, [along(t) for t in ts[:k + 1]], [size(t) for t in ts[:k + 1]], tile, sides, phase, smooth=smooth)
    sweep(part, [along(t) for t in ts[k:]], [size(t) for t in ts[k:]], edge_tile, sides, phase, smooth=smooth)


def helix(part, y0, y1, r0, r1, turns, radius, tile, steps=160, sides=6):
    pts = []
    for n in range(steps + 1):
        t = n / steps
        a = turns * math.tau * t
        r = r0 + (r1 - r0) * t
        pts.append((r * math.cos(a), y0 + (y1 - y0) * t, r * math.sin(a)))
    part.tube(pts, radius, tile, sides=sides)


def band(part, y, r, tile, h=0.03):
    part.cylinder([(y - h, r * 0.93, r * 0.93), (y - h * 0.6, r, r), (y + h * 0.6, r, r), (y + h, r * 0.93, r * 0.93)], tile, 20)


# ---------------------------------------------------------------- the grave-robber captain's pick-staff (Guandao)
def pick_staff():
    half = STOCK["Guandao"] / 2  # 4.25; the hand at -3.85
    shaft = jian.Part("Shaft")
    prof = []
    for k in range(29):
        t = k / 28
        r = 0.106 - 0.010 * t + 0.0035 * math.sin(k * 1.9)
        prof.append((-4.02 + 7.20 * t, r, r * 0.97))
    shaft.cylinder(prof, "Wood", 20)
    shaft.cylinder([(-half, 0.03, 0.03), (-4.21, 0.08, 0.08), (-4.14, 0.119, 0.119), (-3.99, 0.123, 0.123), (-3.96, 0.112, 0.112)], "Iron", 20)
    helix(shaft, -3.97, -3.18, 0.112, 0.110, 10, 0.014, "Wrap")
    for y in (-3.99, -3.17):
        band(shaft, y, 0.122, "Rawhide", 0.022)
    helix(shaft, 2.88, 3.14, 0.104, 0.103, 4, 0.013, "Rawhide", 60)

    head = jian.Part("Head")  # sized to the stock moon blade's mass so the guard never reads as holding a stick
    head.cylinder([(3.12, 0.112, 0.112), (3.16, 0.150, 0.150), (3.66, 0.144, 0.144), (3.72, 0.165, 0.165), (3.78, 0.140, 0.140)], "Iron", 20)
    eye = 3.98
    head.badge([(-0.27, 0.20, 0.17), (-0.24, 0.25, 0.21), (0.24, 0.25, 0.21), (0.27, 0.20, 0.17)], (0, eye, 0), "Iron", math.pi / 8, 8)
    # Pick arm: rounded square section, curving back toward the hand, worn bright past two-thirds.
    arm(head, lambda t: (0.24 + 1.52 * t, eye - 0.62 * t * t, 0),
        lambda t: (0.15 * (1 - t) ** 0.75 + 0.008, 0.125 * (1 - t) ** 0.75 + 0.008), "Iron", "Edge", 8, math.pi / 8, n=24, smooth=True)
    # Adze arm: thin across the swing, flaring wide to a chisel edge.
    arm(head, lambda t: (-0.24 - 1.02 * t, eye - 0.30 * t * t, 0),
        lambda t: (0.10 - 0.062 * t, 0.17 + 0.26 * t * t), "Iron", "Edge", 8, 0, n=20, smooth=True)
    # Langets: two riveted iron straps down the shaft from the socket, the usual polearm head fixing.
    for sz in (-1, 1):
        sweep(head, [(0, 3.18, sz * 0.104), (0, 2.56, sz * 0.100)], [(0.005, 0.036), (0.005, 0.028)], "Iron", 4, math.pi / 4, up=(0, 0, 1))
        for y in (3.06, 2.80, 2.64):
            sweep(head, [(0, y, sz * 0.104), (0, y, sz * 0.120)], [(0.016, 0.016), (0.011, 0.011)], "Iron", 6, 0, up=(0, 1, 0))
    # Poll spike: the reach tip, 8.4 studs from the hand.
    head.cylinder([(4.16, 0.160, 0.160), (4.26, 0.120, 0.120), (4.44, 0.045, 0.045), (4.55, 0.004, 0.004)], "Iron", 4, math.pi / 4)

    charm = jian.Part("Charm")  # the robbed grave's bronze name tablet, hung on a cord from an iron ring below the langets
    band(charm, 2.46, 0.112, "Iron", 0.03)
    charm.tube([(0.0, 2.46, -0.11), (0.0, 2.47, -0.22), (0.0, 2.46, -0.32)], 0.012, "Cord", sides=6)  # hangs: world down is -Z
    sweep(charm, [(0.0, 2.46, -0.33), (0.0, 2.46, -0.64)], [(0.17, 0.024), (0.15, 0.022)], "Bronze", 4, math.pi / 4, up=(0, 1, 0))
    return [shaft, head, charm], {"grip": (0, -half + GRIP_INSET, 0), "tip": (0, 4.55, 0), "kind": "Guandao"}


# ---------------------------------------------------------------- the toll captain's bell-tipped toll-pole (Guandao)
def toll_pole():
    half = STOCK["Guandao"] / 2
    shaft = jian.Part("Shaft")
    shaft.cylinder([(-4.02 + 6.80 * t, 0.102 - 0.010 * t, 0.102 - 0.010 * t) for t in (k / 20 for k in range(21))], "Lacquer", 20)
    shaft.cylinder([(-half, 0.03, 0.03), (-4.20, 0.085, 0.085), (-4.12, 0.116, 0.116), (-3.98, 0.118, 0.118), (-3.95, 0.108, 0.108)], "Iron", 20)
    helix(shaft, -3.96, -3.22, 0.108, 0.106, 9, 0.016, "Leather")
    for y in (-3.92, -3.26, -1.2, 0.9, 2.30):  # brass sleeves: the Compact's caravan-guard issue
        band(shaft, y, 0.120 if y < 0 else 0.112, "Brass", 0.085)

    head = jian.Part("Head")
    head.cylinder([(2.72, 0.100, 0.100), (2.76, 0.135, 0.135), (3.02, 0.120, 0.120), (3.08, 0.080, 0.080)], "Iron", 16)
    # Leaf point for the long thrust, near the stock moon blade's length: crisp diamond section, edges in the swing plane.
    leaf = resample([(3.02, 0.070, 0.085), (3.10, 0.066, 0.110), (3.24, 0.074, 0.250), (3.52, 0.070, 0.300), (3.86, 0.060, 0.270),
                     (4.18, 0.046, 0.190), (4.44, 0.030, 0.105), (4.62, 0.013, 0.040), (4.72, 0.002, 0.003)])
    head.rings([[(t * math.cos(a * math.tau / 4), y, w * math.sin(a * math.tau / 4)) for a in range(4)] for y, t, w in leaf], "Steel")
    head.sharp_deg = 35
    # The toll bell hangs under the pole from an iron ring behind the socket (world down is Blender -Z when held).
    band(head, 2.56, 0.118, "Iron", 0.04)
    sweep(head, [(0, 2.56, -0.10), (0, 2.56, -0.24)], [(0.016, 0.016)] * 2, "Cord", 6, 0, up=(1, 0, 0))
    bell = [(-0.24, 0.035), (-0.27, 0.105), (-0.34, 0.150), (-0.45, 0.168), (-0.58, 0.195), (-0.67, 0.240), (-0.70, 0.252), (-0.715, 0.236)]
    sweep(head, [(0, 2.56, z) for z, _ in bell], [(r, r) for _, r in bell], "Bronze", 32, 0, up=(1, 0, 0), smooth=True)
    head.badge([(-0.05, 0.05, 0.05), (0.05, 0.05, 0.05)], (0, 2.56, -0.74), "Bronze", 0, 12)  # clapper
    tags = jian.Part("Tags")  # three square-holed toll coins on a cord, tied to the second brass sleeve
    tags.tube([(0.0, 2.24, -0.11), (0.0, 2.23, -0.24), (0.0, 2.22, -0.62)], 0.010, "Cord", sides=6)
    for i, z in enumerate((-0.27, -0.42, -0.57)):
        tags.badge([(-0.012, 0.070, 0.070), (-0.006, 0.074, 0.074), (0.006, 0.074, 0.074), (0.012, 0.070, 0.070)],
                   (0.0, 2.22, z), "Bronze", 0, 16)
    return [shaft, head, tags], {"grip": (0, -half + GRIP_INSET, 0), "tip": (0, 4.72, 0), "kind": "Guandao"}


# ---------------------------------------------------------------- the deserter quartermaster's garrison blade (Jian)
NICKS = (-1.10, -0.98, -0.86, -0.74, -0.62)  # one cut in the edge per toll collected for a garrison that left


def quartermaster_blade():
    half = STOCK["Jian"] / 2  # 2.1; the hand at -1.70
    blade = jian.Part("Blade")  # broad issue blade, diamond section (ridge +-X, edges +-Z), tally nicks cut into the +Z edge

    def width(y):
        pts = [(-1.30, 0.225), (-0.40, 0.215), (0.60, 0.200), (1.30, 0.178), (1.70, 0.148), (1.95, 0.100), (2.08, 0.050), (2.15, 0.003)]
        for (y0, w0), (y1, w1) in zip(pts, pts[1:]):
            if y <= y1:
                return w0 + (w1 - w0) * (y - y0) / (y1 - y0)
        return pts[-1][1]

    ys = sorted({-1.30, -0.40, 0.60, 1.30, 1.70, 1.95, 2.08, 2.15} | {n + d for n in NICKS for d in (-0.014, 0.0, 0.014)})
    sections = []
    for y in ys:
        w = width(y)
        t = max(0.002, 0.058 * w / 0.225)
        cut = 0.045 if any(abs(y - n) < 1e-6 for n in NICKS) else 0.0
        bev = min(0.07, 0.45 * w)  # the honed edge bevel, a brighter band along both edges
        sections.append([(t, y, 0), (0.22 * t, y, w - bev), (0, y, w - cut), (-0.22 * t, y, w - bev),
                         (-t, y, 0), (-0.22 * t, y, -(w - bev)), (0, y, -w), (0.22 * t, y, -(w - bev))])
    blade.rings(sections, "Steel", smooth=False, material_for=lambda j: "SteelEdge" if j in {1, 2, 5, 6} else "Steel")

    fittings = jian.Part("Fittings")
    # Heavy downswept guard: square iron bars curving toward the hand, brass-capped.
    for sz in (-1, 1):
        path = [(0, -1.31 - 0.20 * u ** 2.2, sz * 0.44 * math.sin(u * math.pi / 2)) for u in (k / 9 for k in range(10))]
        sweep(fittings, path, [(0.070 - 0.025 * k / 9,) * 2 for k in range(10)], "Iron", 8, math.pi / 8, up=(1, 0, 0), smooth=True)
        fittings.badge([(-0.06, 0.04, 0.04), (-0.04, 0.065, 0.065), (0.04, 0.065, 0.065), (0.06, 0.04, 0.04)], (0, -1.53, sz * 0.46), "Brass", 0, 12)
    fittings.cylinder([(-1.40, 0.062, 0.090), (-1.36, 0.075, 0.120), (-1.30, 0.068, 0.230), (-1.27, 0.058, 0.226)], "Iron", 8, math.pi / 8)  # collar
    fittings.cylinder([(-2.03, 0.070, 0.074), (-1.37, 0.074, 0.078)], "Wood", 12)
    helix(fittings, -2.01, -1.39, 0.074, 0.076, 9, 0.010, "Cord")
    fittings.cylinder([(-2.11, 0.050, 0.050), (-2.08, 0.085, 0.085), (-2.04, 0.085, 0.085), (-2.02, 0.074, 0.074)], "Iron", 8, math.pi / 8)
    # Ring pommel in the blade plane: the tally hangs from it.
    ring = [(0.0, -2.215 + 0.105 * math.cos(a * math.tau / 24), 0.105 * math.sin(a * math.tau / 24)) for a in range(24)]
    fittings.tube(ring, 0.030, "Iron", closed=True, sides=8)

    tally = jian.Part("Tally")  # the quartermaster's toll tally, notched on both edges
    tally.tube([(0.0, -2.32, -0.02), (0.0, -2.33, -0.12), (0.0, -2.33, -0.21)], 0.011, "Cord", sides=6)  # hangs: world down is -Z
    zs = [-0.22, -0.30]
    for z in (-0.34, -0.41, -0.48, -0.55):
        zs += [z + 0.012, z, z - 0.012]
    zs += [-0.60, -0.64]
    path = [(0.0, -2.33, z) for z in zs]
    radii = [((0.075 if (i >= 2 and i < len(zs) - 2 and (i - 2) % 3 == 1) else 0.115), 0.040) for i in range(len(zs))]
    sweep(tally, path, radii, "Wood", 4, math.pi / 4, up=(0, 1, 0))
    return [blade, fittings, tally], {"grip": (0, -half + GRIP_INSET, 0), "tip": (0, 2.15, 0), "kind": "Jian"}


WEAPONS = {
    "PickStaff": ("AsuraWeapon_GraveRobberPickStaff", pick_staff),
    "TollPole": ("AsuraWeapon_TollPole", toll_pole),
    "QuartermasterBlade": ("AsuraWeapon_QuartermasterBlade", quartermaster_blade),
}


def setup_review(length):
    scene = bpy.context.scene
    scene.world = bpy.data.worlds.new("Ink Cyclorama")
    scene.world.use_nodes = True
    bg = next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value, bg.inputs[1].default_value = (0.035, 0.048, 0.043, 1), 0.36
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 32
    scene.cycles.use_denoising = True
    scene.render.image_settings.file_format = "JPEG"
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.exposure = -0.6
    s = length / 4.2
    jian.panel("LGT_Key", (3.4 * s, 0.8, 3.3 * s), (0, 0.2, 0), 430 * s * s, (0.87, 0.95, 1.0), 4.0 * s, 1.1 * s)
    jian.panel("LGT_Warm", (2.7 * s, -1, -0.8 * s), (0, -1.1, 0), 160 * s * s, (1.0, 0.75, 0.48), 2.5 * s, 0.38 * s)
    jian.panel("LGT_Rim", (-2.4 * s, -0.65, 2.1 * s), (0, -0.8, 0), 380 * s * s, (1.0, 0.84, 0.60), 3.7 * s, 0.65 * s)
    jian.panel("LGT_Bounce", (3.9 * s, -0.55, 0.25), (0, -0.4, 0), 58 * s * s, (0.86, 0.92, 1.0), 5.1 * s, 4.0 * s)
    return scene


def main():
    which = sys.argv[sys.argv.index("--") + 1]
    asset, build = WEAPONS[which]
    base = Path(os.environ.get("ASURA_GUARDS_SOURCE", ROOT / "assets/source/guards"))
    source, maps = base / which, base / "Maps"
    review = Path(os.environ.get("ASURA_GUARDS_REVIEW", ROOT / "outputs/guards-2026-12"))
    for d in (source, review, maps):
        d.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    collection = bpy.data.collections.new(f"COL_{which}")
    bpy.context.scene.collection.children.link(collection)
    if not (maps / "GuardArms_Color.png").exists() or os.environ.get("ASURA_GUARDS_ATLAS") == "1":
        atlas(maps)
    mat = material(maps)
    parts, frame = build()
    objs = [p.object(mat, collection) for p in parts]
    for p, o in zip(parts, objs):
        if getattr(p, "sharp_deg", None):  # smooth faces, split normals only across folds sharper than this
            o.data.set_sharp_from_angle(angle=math.radians(p.sharp_deg))
    for obj in objs:
        obj.data.name = f"SM_{which}_{obj.name}"
    root = bpy.data.objects.new(asset, None)
    collection.objects.link(root)
    for obj in objs:
        obj.parent = root
    grip, tip = Vector(frame["grip"]), Vector(frame["tip"])
    length = STOCK[frame["kind"]]
    reach, stock = (tip - grip).length, length - GRIP_INSET
    assert abs(reach - stock) <= 0.1 * stock, (reach, stock)

    def gltf(v):
        return [round(float(v.x), 4), round(float(v.z), 4), round(float(-v.y), 4)]

    root["GripGltf"], root["TipGltf"] = gltf(grip), gltf(tip)
    pts = [gltf(o.matrix_world @ v.co) for o in objs for v in o.data.vertices]
    info = {
        "asset": asset, "kind": frame["kind"], "unit": "stud", "origin": "stock part centre",
        "axes": "glTF/Roblox: reach -Z (Blender +Y), hand end +Z",
        "grip_gltf": gltf(grip), "tip_gltf": gltf(tip), "grip_to_tip": round(reach, 3), "stock_grip_to_tip": stock,
        "gltf_bounds": [[round(min(p[i] for p in pts), 3) for i in range(3)], [round(max(p[i] for p in pts), 3) for i in range(3)]],
        "parts_triangles": {o.name: len(o.data.loop_triangles) for o in objs}, "texture_dimensions": [SIDE, SIDE],
        "maps": "Maps/GuardArms_Color|MetalRough|Normal.png",
        "source": "Original procedural geometry and maps (tools/blender/guards/guard_weapons.py)", "blender": bpy.app.version_string,
    }
    print("MANIFEST", json.dumps(info))
    (source / "manifest.json").write_text(json.dumps(info, indent=2), encoding="utf-8")
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(source / f"{which}.blend"))
    for obj in bpy.context.scene.objects:
        obj.select_set(obj in objs or obj == root)
    bpy.ops.export_scene.gltf(filepath=str(source / f"{which}.glb"), export_format="GLB", use_selection=True,
                              export_yup=True, export_extras=True, export_cameras=False, export_lights=False)
    if os.environ.get("ASURA_GUARDS_NO_RENDER") == "1":
        return
    scene = setup_review(length)
    mid = (grip + tip) / 2
    hero = jian.camera("CAM_Hero", tuple(mid), (mid.x + 2.2 * length, mid.y - 0.1, 0.7 * length), length * 1.16, -0.12)
    head = jian.camera("CAM_Head", tuple(tip - Vector((0, 0.5, 0))), (tip.x + 0.9 * length, tip.y - 0.6, 0.35 * length), length * 0.34, -0.2)
    side = jian.camera("CAM_Profile", tuple(mid), (mid.x, mid.y, 2.4 * length), length * 1.12, 0)
    for cam, name, w, h in ((hero, "hero", 1600, 640), (head, "head", 1200, 900), (side, "profile", 1600, 560)):
        scene.camera = cam
        scene.render.resolution_x, scene.render.resolution_y = w, h
        scene.render.filepath = str(review / f"{which}-{name}.jpg")
        bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    main()
