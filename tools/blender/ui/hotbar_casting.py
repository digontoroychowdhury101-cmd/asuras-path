"""The Bell-Lip Casting hotbar (docs/reference/ui-systems-2026-12-10/HOTBAR_ART_SPEC.md), first
deliverable (spec section 9): the left end of RailLeft from the end cap to the first post, inner
x 0 to 106, at 2x authored size, plus the Light glyph and the pearl as separate layers that the
board composites and tints the way ImageColor3 will.

    blender -b --factory-startup -P tools/blender/ui/hotbar_casting.py -- --out-dir work/hotbar-art/render
        [--end lion|stepped|both] [--hdri <hdr>] [--samples 256]   (out-dir may be relative; it is resolved first)

Writes rail_lion.png, rail_stepped.png, glyph_light.png, pearl.png and parts.json. Every layer
uses one orthographic camera, so they stack pixel for pixel. Units are authored px: x right,
z up (z = 92 - spec y), the casting's front face at y = 0, the camera looking along +Y.
The lion is the CC0 Zenodo scan (record 10324226) used as-is, checked by MD5, recast in bronze.
"""

import argparse
import hashlib
import json
import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[3]
LION = ROOT / "assets/source/props_cc0/zenodo_lion_scan/lion_scan.glb"
LION_MD5 = "77f9da14228246a2758105c2368be79f"

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
parser = argparse.ArgumentParser()
parser.add_argument("--out-dir", required=True)
parser.add_argument("--end", default="both", choices=("lion", "stepped", "both"))
parser.add_argument("--hdri", default="")  # neutral dark world; the sunset HDRI turned the bronze copper and greyed the lacquer
parser.add_argument("--samples", type=int, default=256)
parser.add_argument("--lion-yaw", type=float, default=115.0)  # scan faces -X; 115 turns it to the camera, 25 degrees inward
args = parser.parse_args(argv)
OUT = Path(args.out_dir).resolve()  # Blender writes relative render paths against its own folder
OUT.mkdir(parents=True, exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
REGION = (-4, 106, -4, 80)  # x0, x1, z0, z1: the piece plus the 4 px shadow margin left and below
SOCKET = (72, 33, 48)       # Slash: centre x, centre z, size (root 52, 35, 48 -> inner x 48..96, z 9..57)
parts = []


def lin(hexcode):
    """sRGB hex to linear RGBA."""
    c = [int(hexcode[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return tuple(v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in c) + (1.0,)


def collection(name):
    col = bpy.data.collections.new(name)
    scene.collection.children.link(col)
    return col


COL = {n: collection(n) for n in ("COL_Casting", "COL_End_Lion", "COL_End_Stepped", "COL_Glyphs", "COL_Pearl")}


def adopt(ob, col, mat, smooth):
    """Move a primitive-op object into its collection with one material."""
    for c in ob.users_collection:
        c.objects.unlink(ob)
    COL[col].objects.link(ob)
    ob.data.materials.append(mat)
    for p in ob.data.polygons:
        p.use_smooth = smooth
    parts.append({"name": ob.name, "collection": col})
    return ob


def obj_from_bm(name, bm, col, mat, smooth=False):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    scene.collection.objects.link(ob)
    return adopt(ob, col, mat, smooth)


def bevelled(ob, width, segments=2):
    mod = ob.modifiers.new("Bevel", "BEVEL")
    mod.width, mod.segments, mod.limit_method = width, segments, "ANGLE"
    ob.modifiers.new("Normals", "WEIGHTED_NORMAL").keep_sharp = True
    return ob


def loft(name, rings, col, mat):
    """Rings of equal-length (x, z) polygons, each at its own y, joined into one closed solid."""
    bm = bmesh.new()
    loops = [[bm.verts.new((x, y, z)) for x, z in poly] for poly, y in rings]
    n = len(loops[0])
    for a, b in zip(loops, loops[1:]):
        for k in range(n):
            bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]))
    bm.faces.new(loops[0])
    bm.faces.new(list(reversed(loops[-1])))
    return obj_from_bm(name, bm, col, mat)


def frame(name, outer, inner, y0, y1, col, mat):
    """A flat frame between two equal-length polygons, from y0 (front) to y1 (back)."""
    bm = bmesh.new()
    o0, o1 = [bm.verts.new((x, y0, z)) for x, z in outer], [bm.verts.new((x, y1, z)) for x, z in outer]
    i0, i1 = [bm.verts.new((x, y0, z)) for x, z in inner], [bm.verts.new((x, y1, z)) for x, z in inner]
    n = len(outer)
    for k in range(n):
        j = (k + 1) % n
        for quad in ((o0[k], o0[j], i0[j], i0[k]), (o1[k], i1[k], i1[j], o1[j]), (o0[k], o1[k], o1[j], o0[j]), (i0[k], i0[j], i1[j], i1[k])):
            bm.faces.new(quad)
    return obj_from_bm(name, bm, col, mat)


def box(name, x0, x1, z0, z1, y0, y1, col, mat):
    rect = [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]
    return loft(name, [(rect, y0), (rect, y1)], col, mat)


def octagon(cx, cz, w, h, ch):
    x0, x1, z0, z1 = cx - w / 2, cx + w / 2, cz - h / 2, cz + h / 2
    return [(x0 + ch, z0), (x1 - ch, z0), (x1, z0 + ch), (x1, z1 - ch), (x1 - ch, z1), (x0 + ch, z1), (x0, z1 - ch), (x0, z0 + ch)]


def rod(name, x0, x1, cz, cy, r, col, mat, round_left=False):
    """A horizontal moulding along X (the bell-lip bead, step fillets)."""
    bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=r, depth=x1 - x0, location=((x0 + x1) / 2, cy, cz), rotation=(0, math.pi / 2, 0))
    ob = adopt(bpy.context.active_object, col, mat, True)
    ob.name = parts[-1]["name"] = name
    if round_left:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=r, location=(x0, cy, cz))
        cap = adopt(bpy.context.active_object, col, mat, True)
        cap.name = parts[-1]["name"] = name + "Cap"
    return ob


def fret(name, spans, x_origin, z0, col, mat, period=14, width=1.8, lift=1.2):
    """Leiwen key-fret: a square spiral that turns once, one module per period, clipped to spans."""
    path = [(0, 0), (12, 0), (12, 10), (2, 10), (2, 3), (9, 3), (9, 7), (5, 7)]
    segs = list(zip(path, path[1:])) + [((12, 0), (14, 0))]
    bm = bmesh.new()
    h = width / 2
    k = 0
    while x_origin + k * period < max(s[1] for s in spans):
        ox = x_origin + k * period
        for (ax, az), (bx, bz) in segs:
            if az == bz:
                x0, x1, za, zb = min(ax, bx) + ox - h, max(ax, bx) + ox + h, az + z0 - h, az + z0 + h
            else:
                x0, x1, za, zb = ax + ox - h, ax + ox + h, min(az, bz) + z0 - h, max(az, bz) + z0 + h
            for s0, s1 in spans:
                c0, c1 = max(x0, s0), min(x1, s1)
                if c1 - c0 > 0.2:
                    v = [bm.verts.new((x, y, z)) for y in (-lift, 0.2) for x, z in ((c0, za), (c1, za), (c1, zb), (c0, zb))]
                    for f in ((0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)):
                        bm.faces.new([v[i] for i in f])
        k += 1
    return bevelled(obj_from_bm(name, bm, col, mat), 0.35)


# ---------- materials ----------
def principled(name):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    return mat, mat.node_tree, next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")


def mix_rgb(nt, fac, a, b):
    node = nt.nodes.new("ShaderNodeMix")
    node.data_type = "RGBA"
    sock = {s.identifier: s for s in node.inputs}
    for key, val in (("Factor_Float", fac), ("A_Color", a), ("B_Color", b)):
        if isinstance(val, (tuple, float)):
            sock[key].default_value = val
        else:
            nt.links.new(val, sock[key])
    return next(s for s in node.outputs if s.identifier == "Result_Color")


def math_node(nt, op, a, b=None, clamp=False):
    node = nt.nodes.new("ShaderNodeMath")
    node.operation, node.use_clamp = op, clamp
    for i, v in enumerate((a, b)):
        if v is None:
            continue
        if isinstance(v, (int, float)):
            node.inputs[i].default_value = v
        else:
            nt.links.new(v, node.inputs[i])
    return node.outputs[0]


def bronze_material():
    """Aged dark bronze: Patina in the cavities, Bronze on worn high points, Gilt only on the
    sharpest crests that face the key light. No green anywhere."""
    mat, nt, bsdf = principled("MAT_Casting_Bronze")
    ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
    ao.inputs["Distance"].default_value, ao.only_local = 2.5, True
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    bevel = nt.nodes.new("ShaderNodeBevel")
    bevel.inputs["Radius"].default_value = 0.6
    dot = nt.nodes.new("ShaderNodeVectorMath")
    dot.operation = "DOT_PRODUCT"
    nt.links.new(bevel.outputs["Normal"], dot.inputs[0])
    nt.links.new(geo.outputs["Normal"], dot.inputs[1])
    edge = math_node(nt, "MULTIPLY", math_node(nt, "SUBTRACT", 1.0, dot.outputs["Value"]), 6.0, clamp=True)
    light = nt.nodes.new("ShaderNodeVectorMath")
    light.operation = "DOT_PRODUCT"
    light.inputs[1].default_value = Vector((-0.66, -0.35, 0.66)).normalized()
    nt.links.new(geo.outputs["Normal"], light.inputs[0])
    facing = math_node(nt, "MAXIMUM", light.outputs["Value"], 0.0)
    mottle = nt.nodes.new("ShaderNodeTexNoise")
    mottle.inputs["Scale"].default_value, mottle.inputs["Detail"].default_value = 0.12, 6
    base = mix_rgb(nt, mottle.outputs["Fac"], lin("#40321F"), lin("#55432D"))
    toned = mix_rgb(nt, ao.outputs["AO"], lin("#2A2118"), base)  # cavities fall to a dark patina
    worn = mix_rgb(nt, math_node(nt, "MULTIPLY", edge, 0.85, clamp=True), toned, lin("#8C7451"))
    crest = math_node(nt, "MULTIPLY", math_node(nt, "SUBTRACT", math_node(nt, "MULTIPLY", edge, facing), 0.55), 4.0, clamp=True)
    nt.links.new(mix_rgb(nt, crest, worn, lin("#D6B680")), bsdf.inputs["Base Color"])
    grain = nt.nodes.new("ShaderNodeTexNoise")
    grain.inputs["Scale"].default_value = 1.4
    nt.links.new(math_node(nt, "ADD", math_node(nt, "MULTIPLY", grain.outputs["Fac"], 0.14), 0.36), bsdf.inputs["Roughness"])
    bsdf.inputs["Metallic"].default_value = 0.9
    return mat


def lacquer_material(name, vignette):
    """Black urushi with a clear coat; the socket floor lifts toward Trough at the centre and
    falls off to the corners (the smoky vignette)."""
    mat, nt, bsdf = principled(name)
    if vignette:
        tc = nt.nodes.new("ShaderNodeTexCoord")
        centre = nt.nodes.new("ShaderNodeVectorMath")
        centre.operation = "SUBTRACT"
        centre.inputs[1].default_value = (0.5, 0.5, 0.5)
        nt.links.new(tc.outputs["Generated"], centre.inputs[0])
        sep = nt.nodes.new("ShaderNodeSeparateXYZ")
        nt.links.new(centre.outputs["Vector"], sep.inputs[0])
        # Generated spans the plate's x and z (y is its thin depth): 0.5 at the edge midpoints, 0.7 at the corners.
        d = math_node(nt, "SQRT", math_node(nt, "ADD", math_node(nt, "POWER", sep.outputs["X"], 2.0), math_node(nt, "POWER", sep.outputs["Z"], 2.0)))
        fall = math_node(nt, "MULTIPLY", math_node(nt, "SUBTRACT", d, 0.18), 1.6, clamp=True)
        nt.links.new(mix_rgb(nt, fall, lin("#1D1916"), lin("#0B0A09")), bsdf.inputs["Base Color"])
    else:
        bsdf.inputs["Base Color"].default_value = lin("#0E0D0C")
    bsdf.inputs["Roughness"].default_value = 0.32
    bsdf.inputs["Coat Weight"].default_value = 0.7
    bsdf.inputs["Coat Roughness"].default_value = 0.12
    return mat


def bone_material():
    """Polished bone inlay, near-white so ImageColor3 can tint it, with a faint grain."""
    mat, nt, bsdf = principled("MAT_Glyph_Bone")
    grain = nt.nodes.new("ShaderNodeTexWave")
    grain.inputs["Scale"].default_value, grain.inputs["Distortion"].default_value = 0.35, 4.0
    nt.links.new(mix_rgb(nt, math_node(nt, "MULTIPLY", grain.outputs["Fac"], 0.25), lin("#F4EEE2"), lin("#D9CFBD")), bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.3
    bsdf.inputs["Subsurface Weight"].default_value = 0.12
    return mat


def pearl_material():
    mat, nt, bsdf = principled("MAT_Pearl")
    bsdf.inputs["Base Color"].default_value = lin("#F2EEE6")
    bsdf.inputs["Roughness"].default_value = 0.14
    for key, val in (("Thin Film Thickness", 420.0), ("Thin Film IOR", 1.45), ("Coat Weight", 0.5)):
        if key in bsdf.inputs:
            bsdf.inputs[key].default_value = val
    return mat


BRONZE = bronze_material()
LACQUER = lacquer_material("MAT_Lacquer", False)
FLOOR = lacquer_material("MAT_Lacquer_Floor", True)
BONE = bone_material()
PEARL = pearl_material()


def helper(ob):
    ob.hide_render = ob.hide_viewport = True
    parts[-1]["helper"] = True
    return ob


# ---------- the casting shared by both ends ----------
cx, cz, size = SOCKET
body = box("SM_RailBody", 48, 106, 0, 70, 0, 12, "COL_Casting", BRONZE)
cutter = helper(loft("SM_SocketCutter", [(octagon(cx, cz, 44, 44, 5.5), -4), (octagon(cx, cz, 44, 44, 5.5), 0.9),
                                          (octagon(cx, cz, 42, 42, 5), 0.9), (octagon(cx, cz, 42, 42, 5), 1.2),
                                          (octagon(cx, cz, 40, 40, 3), 3.4)], "COL_Casting", BRONZE))
cut = body.modifiers.new("Socket", "BOOLEAN")
cut.operation, cut.object = "DIFFERENCE", cutter
bevelled(frame("SM_SocketLip", octagon(cx, cz, 48, 48, 6), octagon(cx, cz, 44, 44, 5.5), -1.6, 0.3, "COL_Casting", BRONZE), 0.55, 3)
bevelled(frame("SM_SocketWire", octagon(cx, cz, 43, 43, 5.3), octagon(cx, cz, 42, 42, 5), -0.1, 1.0, "COL_Casting", BRONZE), 0.2)
floor = loft("SM_SocketFloor", [(octagon(cx, cz, 40, 40, 3), 3.0), (octagon(cx, cz, 40, 40, 3), 3.2)], "COL_Casting", FLOOR)
# Wear signature 1 (Slash): lacquer chipped at the mouth's top-right corner, bronze showing behind.
chip_pts = [(cx + dx, cz + dz) for dx, dz in ((12.5, 20.5), (17.5, 20.5), (20.5, 17.5), (20.5, 13.5), (18.6, 15.4), (16.2, 17.0), (13.8, 18.4))]
chip = helper(loft("SM_ChipCutter", [(chip_pts, 2.5), (chip_pts, 3.6)], "COL_Casting", FLOOR))
nick = floor.modifiers.new("Chip", "BOOLEAN")
nick.operation, nick.object = "DIFFERENCE", chip

# Frieze: a fillet under it and a cap over it, the key cartouche over the socket, fret in the gaps, a boss over the post.
bevelled(box("SM_FriezeFillet", 48, 106, 57.2, 58.6, -0.8, 0.5, "COL_Casting", BRONZE), 0.3)
bevelled(box("SM_FriezeCap", 48, 106, 69.0, 70.4, -0.9, 0.5, "COL_Casting", BRONZE), 0.3)
bevelled(frame("SM_Cartouche", octagon(cx, 64, 40, 12, 2), octagon(cx, 64, 37, 9, 1.5), -1.2, 0.3, "COL_Casting", BRONZE), 0.3)
loft("SM_CartoucheInfill", [(octagon(cx, 64, 37, 9, 1.5), -0.4), (octagon(cx, 64, 37, 9, 1.5), 0.2)], "COL_Casting", LACQUER)
fret("SM_Fret", [(48, 51.6), (92.4, 98.8), (103.2, 106)], 48 - 9, 59, "COL_Casting", BRONZE)
bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, radius=2.2, location=(101, -0.6, 64))
adopt(bpy.context.active_object, "COL_Casting", BRONZE, True).scale.y = 0.6
bpy.context.active_object.name = parts[-1]["name"] = "SM_PostBoss"

# The post: a flat pilaster with one vertical rib (deliberately quiet).
bevelled(box("SM_Post", 96.6, 105.4, 8.5, 56.8, -0.8, 0.5, "COL_Casting", BRONZE), 0.3)
bevelled(box("SM_PostRib", 100, 102, 10, 55.2, -1.8, 0, "COL_Casting", BRONZE), 0.4)

# The bell-lip bead along the bottom, swelling into a bezel that holds the pearl under the socket.
rod("SM_Bead", 2, 106, 4, -1.0, 4.0, "COL_Casting", BRONZE, round_left=True)
bpy.ops.mesh.primitive_torus_add(major_radius=6.4, minor_radius=1.3, major_segments=48, minor_segments=12, location=(cx, -4.4, 4), rotation=(math.pi / 2, 0, 0))
bezel = adopt(bpy.context.active_object, "COL_Casting", BRONZE, True)
bezel.name = parts[-1]["name"] = "SM_PearlBezel"
bezel.scale.z = 0.8
loft("SM_PearlSeat", [(octagon(cx, 4, 10.5, 8.5, 2.5), -4.6), (octagon(cx, 4, 10.5, 8.5, 2.5), -3.0)], "COL_Casting", LACQUER)
# Plinth step between the end cap and the rail.
bevelled(box("SM_Plinth", 40, 48, 8, 62, -0.6, 12, "COL_Casting", BRONZE), 0.5)
bevelled(box("SM_PlinthCap", 39.4, 48, 60.6, 62.6, -1.4, 12, "COL_Casting", BRONZE), 0.4)

# ---------- end caps ----------
# Stepped cast end: three steps rising toward the rail, each capped by a fillet, a fret return on two.
for i, (x0, z0, z1, y0) in enumerate(((2, 8, 24, -1.6), (13, 24, 44, -0.9), (25, 44, 62, -0.3))):
    bevelled(box(f"SM_Step{i}", x0, 40, z0, z1, y0, 12, "COL_End_Stepped", BRONZE), 0.5)
    rod(f"SM_StepFillet{i}", x0, 40, z1 - 0.6, y0 - 0.2, 1.1, "COL_End_Stepped", BRONZE, round_left=True)
fret("SM_FretReturn1", [(15, 38)], 15, 29, "COL_End_Stepped", BRONZE)
fret("SM_FretReturn2", [(27, 39)], 27, 48, "COL_End_Stepped", BRONZE)
bevelled(box("SM_EndBase", 2, 40, 0, 8, -0.5, 12, "COL_End_Stepped", BRONZE), 0.4)


def lion():
    """The CC0 scan untouched in shape, turned to face the camera 25 degrees inward, fitted to
    40 x 70 px on a cast base, recast in the bar's bronze."""
    digest = hashlib.md5(LION.read_bytes()).hexdigest()
    if digest != LION_MD5:
        raise SystemExit(f"lion scan MD5 {digest} != {LION_MD5}; refusing an unverified base")
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(LION))
    new = list(set(bpy.data.objects) - before)
    ob = next(o for o in new if o.type == "MESH")
    me = ob.data.copy()
    me.transform(ob.matrix_world)
    for o in new:
        bpy.data.objects.remove(o, do_unlink=True)
    me.transform(Matrix.Rotation(math.radians(args.lion_yaw), 4, "Z"))
    xs, ys, zs = zip(*[v.co for v in me.vertices])
    k = min(40 / (max(xs) - min(xs)), 70 / (max(zs) - min(zs)))
    me.transform(Matrix.Translation((20, -7, 8)) @ Matrix.Scale(k, 4) @ Matrix.Translation((-(min(xs) + max(xs)) / 2, -(min(ys) + max(ys)) / 2, -min(zs))))
    me.materials.clear()
    lion_ob = bpy.data.objects.new("SM_LionLeft", me)
    scene.collection.objects.link(lion_ob)
    adopt(lion_ob, "COL_End_Lion", BRONZE, True)
    parts[-1]["scale_px_per_unit"] = round(k, 3)


if args.end in ("lion", "both"):
    lion()
    bevelled(box("SM_LionBase", 2, 40, 0, 8, -0.5, 12, "COL_End_Lion", BRONZE), 0.4)


# ---------- the Light glyph and the pearl (own layers) ----------
def glyph_light():
    """One crescent dao arc: a centreline arc swept from a pointed tail (lower left) over the top
    to a broad, obliquely cut head (right), extruded as raised bone inlay."""
    outer, inner = [], []
    steps = 48
    for i in range(steps + 1):
        t = i / steps
        a = math.radians(215 - 195 * t)
        w = 0.25 + 5.6 * t ** 0.9
        c = Vector((cx + 11.5 * math.cos(a), cz - 2 + 11.5 * math.sin(a)))
        n = Vector((math.cos(a), math.sin(a)))
        outer.append(c + n * w * 0.62)
        inner.append(c - n * w * 0.38)
    outer[-1] += Vector((1.2, -1.6))  # oblique cut at the head
    poly = [(p.x, p.y) for p in outer] + [(p.x, p.y) for p in reversed(inner)]
    bm = bmesh.new()
    front = [bm.verts.new((x, 1.0, z)) for x, z in poly]
    back = [bm.verts.new((x, 2.6, z)) for x, z in poly]
    bm.faces.new(front)
    bm.faces.new(list(reversed(back)))
    n = len(poly)
    for k in range(n):
        bm.faces.new((front[k], back[k], back[(k + 1) % n], front[(k + 1) % n]))
    bevelled(obj_from_bm("SM_GlyphLight", bm, "COL_Glyphs", BONE), 0.5, 3)


glyph_light()
bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=1, location=(cx, -5.4, 4))
pearl = adopt(bpy.context.active_object, "COL_Pearl", PEARL, True)
pearl.name = parts[-1]["name"] = "SM_Pearl"
pearl.scale = (5.0, 2.2, 4.0)

# ---------- light, world, camera, render ----------
centre = Vector(((REGION[0] + REGION[1]) / 2, 0, (REGION[2] + REGION[3]) / 2))
for name, direction, energy, lsize, color in (
    ("LGT_Key", (-1.0, -1.15, 1.0), 5.2e6, 160, (1.0, 0.93, 0.82)),  # top left, 45 degrees
    ("LGT_Rim", (1.2, 0.5, -0.7), 1.6e6, 90, (1.0, 0.74, 0.5)),
    ("LGT_Fill", (0.9, -1.5, 0.2), 0.9e6, 260, (0.86, 0.88, 1.0)),
):
    light = bpy.data.lights.new(name, "AREA")
    light.energy, light.size, light.color = energy, lsize, color
    lob = bpy.data.objects.new(name, light)
    scene.collection.objects.link(lob)
    lob.location = centre + Vector(direction).normalized() * 420
    lob.rotation_euler = (centre - lob.location).to_track_quat("-Z", "Y").to_euler()

world = bpy.data.worlds.new("WorldCasting")
scene.world = world
world.use_nodes = True
background = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
if args.hdri and Path(args.hdri).exists():
    env = world.node_tree.nodes.new("ShaderNodeTexEnvironment")
    env.image = bpy.data.images.load(args.hdri)
    world.node_tree.links.new(env.outputs["Color"], background.inputs["Color"])
    background.inputs["Strength"].default_value = 0.35
else:
    background.inputs["Color"].default_value = (0.05, 0.045, 0.04, 1)

cam_data = bpy.data.cameras.new("CAM_Casting")
cam_data.type = "ORTHO"
cam_data.ortho_scale = REGION[1] - REGION[0]
cam_data.clip_end = 5000
cam = bpy.data.objects.new("CAM_Casting", cam_data)
scene.collection.objects.link(cam)
cam.location = (centre.x, -1000, centre.z)
cam.rotation_euler = (math.pi / 2, 0, 0)
scene.camera = cam

render = scene.render
render.engine = "CYCLES"
scene.cycles.samples = args.samples
scene.cycles.use_denoising = True
render.film_transparent = True
render.resolution_x = (REGION[1] - REGION[0]) * 2
render.resolution_y = (REGION[3] - REGION[2]) * 2
render.image_settings.file_format = "PNG"
render.image_settings.color_mode = "RGBA"
scene.view_settings.view_transform = "Standard"
scene.view_settings.exposure = -0.3


def shot(name, show):
    for key, col in COL.items():
        col.hide_render = key not in show
    render.filepath = str(OUT / f"{name}.png")
    bpy.ops.render.render(write_still=True)
    print("wrote", render.filepath)


for end in (("lion", "stepped") if args.end == "both" else (args.end,)):
    shot(f"rail_{end}", {"COL_Casting", "COL_End_Lion" if end == "lion" else "COL_End_Stepped"})
shot("glyph_light", {"COL_Glyphs"})
shot("pearl", {"COL_Pearl"})

# Parts list with measured bounds and triangle counts (0XKENSE1 checklist items 3, 7 and 16).
deps = bpy.context.evaluated_depsgraph_get()
for part in parts:
    ob = bpy.data.objects.get(part["name"])
    if not ob:
        continue
    ev = ob.evaluated_get(deps)
    me = ev.to_mesh()
    me.calc_loop_triangles()
    ws = [ev.matrix_world @ v.co for v in me.vertices]
    part["tris"] = len(me.loop_triangles)
    if ws:
        part["bounds_px"] = [[round(min(c[i] for c in ws), 2) for i in range(3)], [round(max(c[i] for c in ws), 2) for i in range(3)]]
    ev.to_mesh_clear()
(OUT / "parts.json").write_text(json.dumps({"blender": bpy.app.version_string, "region_px": REGION, "scale": 2,
                                           "socket": SOCKET, "parts": parts}, indent=1))
print("CASTING_DONE parts", len(parts), "tris", sum(p.get("tris", 0) for p in parts if not p.get("helper")))
