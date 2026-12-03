"""Bake a decimated boss's lost sculpt detail into its normal map, then prove it with matched beauty renders.

    Blender -b RIG.blend --factory-startup --python tools/blender/boss_import/bake_normals.py -- SOURCE.glb OUTDIR STEM [FOCUS.json]

The creator allows the supplied boss sculpts a slight decimation only when the lost detail goes into the normal map and
matched before/after renders prove it (CLAUDE.md). This joins a copy of the rig's chunks into one low mesh (same UVs,
rest pose), imports the full sculpt with its own maps, and bakes Cycles' shading normal (the sculpt's geometry plus its
normal map) from high to low in tangent space at the source map's size. It writes OUTDIR/T_STEM_normal.png (baked) and
renders each camera three ways with identical light: the source, the decimated mesh with the source normal map, and the
decimated mesh with the baked map, into OUTDIR/beauty_<camera>_<source|decimated|baked>.png.

FOCUS.json holds extra close-up cameras, [{"name", "center": glTF [x, y, z], "dir": glTF [x, y, z], "size"}].
"""
import json
import math
import os
import sys

import bpy
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
SRC, OUT, STEM = os.path.abspath(argv[0]), os.path.abspath(argv[1]), argv[2]
FOCUS = argv[3] if len(argv) > 3 else None
os.makedirs(OUT, exist_ok=True)
EXTRUDE, RAY = 0.006, 0.02  # glTF units: the decimated surface sits within a few thousandths of the sculpt


def g2b(p):
    return Vector((p[0], -p[2], p[1]))


def tex_node(mat, socket_name):
    """The image node feeding a BSDF input, through a normal-map or separate-colour node if there is one."""
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    link = bsdf.inputs[socket_name].links[0] if bsdf.inputs[socket_name].links else None
    while link:
        if link.from_node.type == "TEX_IMAGE":
            return link.from_node
        ins = [i for i in link.from_node.inputs if i.links]
        link = ins[0].links[0] if ins else None
    return None


sc = bpy.context.scene
for o in sc.objects:
    o.hide_render = True
chunks = [o for o in sc.objects if o.type == "MESH"]
bpy.ops.object.select_all(action="DESELECT")
copies = []
for o in chunks:  # a rest-pose copy of every chunk, joined: the bake target
    c = o.copy()
    c.data = o.data.copy()
    c.modifiers.clear()
    c.parent = None
    c.matrix_world = o.matrix_world.copy()
    sc.collection.objects.link(c)
    copies.append(c)
for c in copies:
    c.select_set(True)
bpy.context.view_layer.objects.active = copies[0]
bpy.ops.object.join()
low = bpy.context.view_layer.objects.active
low.name = "SM_%s_BakeLow" % STEM
low.hide_render = False
low.data.materials[0] = low.data.materials[0].copy()
lmat = low.data.materials[0]

before = set(sc.objects)
bpy.ops.import_scene.gltf(filepath=SRC)
high = next(o for o in sc.objects if o not in before and o.type == "MESH")
mw = high.matrix_world.copy()
high.parent = None
high.matrix_world = mw
high.name = "SM_%s_Source" % STEM
src_normal = tex_node(high.data.materials[0], "Normal").image
w, h = src_normal.size
print("BAKE high %d tris -> low %d tris, %dx%d" % (sum(len(p.vertices) - 2 for p in high.data.polygons),
                                                    sum(len(p.vertices) - 2 for p in low.data.polygons), w, h))

sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
sc.cycles.samples = 4
baked = bpy.data.images.new("T_%s_normal" % STEM, w, h, alpha=False, float_buffer=False)
baked.colorspace_settings.name = "Non-Color"
node = lmat.node_tree.nodes.new("ShaderNodeTexImage")
node.image = baked
lmat.node_tree.nodes.active = node
bpy.ops.object.select_all(action="DESELECT")
high.hide_render = False
high.select_set(True)
low.select_set(True)
bpy.context.view_layer.objects.active = low
bk = sc.render.bake
bk.use_selected_to_active = True
bk.cage_extrusion = EXTRUDE
bk.max_ray_distance = RAY
bk.margin = 16
bk.normal_space = "TANGENT"
bpy.ops.object.bake(type="NORMAL")
baked.filepath_raw = os.path.join(OUT, "T_%s_normal.png" % STEM)
baked.file_format = "PNG"
baked.save()
lmat.node_tree.nodes.remove(node)
print("BAKED", baked.filepath_raw)

# matched beauty renders: one light rig, three subjects
try:
    sc.render.engine = "BLENDER_EEVEE"
except TypeError:
    sc.render.engine = "BLENDER_EEVEE_NEXT"
sc.render.resolution_x = sc.render.resolution_y = 900
world = bpy.data.worlds.new("w")
world.use_nodes = True
bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
bg.inputs[0].default_value = (0.42, 0.42, 0.45, 1)
bg.inputs[1].default_value = 0.5
sc.world = world
for rot, energy in (((50, 0, 30), 3.5), ((65, 0, -70), 1.0), ((115, 0, 165), 1.8)):
    sun = bpy.data.objects.new("LGT_sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = energy
    sun.rotation_euler = [math.radians(a) for a in rot]
    sc.collection.objects.link(sun)
cam = bpy.data.objects.new("CAM_beauty", bpy.data.cameras.new("cam"))
cam.data.type = "ORTHO"
sc.collection.objects.link(cam)
sc.camera = cam
lo, hi = Vector((1e9,) * 3), Vector((-1e9,) * 3)
for v in high.data.vertices:
    p = high.matrix_world @ v.co
    lo, hi = Vector(map(min, lo, p)), Vector(map(max, hi, p))
cen = (lo + hi) / 2
cams = [("q1", cen, Vector((0.7, -0.7, 0.25)).normalized(), max(hi - lo) * 1.08),
        ("back", cen, Vector((-0.5, 0.85, 0.35)).normalized(), max(hi - lo) * 1.08)]
if FOCUS:
    for c in json.load(open(FOCUS)):
        cams.append((c["name"], g2b(c["center"]), g2b(c["dir"]).normalized(), c["size"]))
low_normal = tex_node(lmat, "Normal")
variants = [("source", high, None), ("decimated", low, src_normal), ("baked", low, baked)]
for name, at, d, size in cams:
    cam.location = at + d * 6
    cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    cam.data.ortho_scale = size
    for tag, obj, nmap in variants:
        high.hide_render, low.hide_render = obj is not high, obj is not low
        if nmap is not None:
            low_normal.image = nmap
        sc.render.filepath = os.path.join(OUT, "beauty_%s_%s.png" % (name, tag))
        bpy.ops.render.render(write_still=True)
print("DONE beauty", [c[0] for c in cams])
