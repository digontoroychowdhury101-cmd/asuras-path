"""Matched before/after stills of the Iron Bull texture pass (retexture.py), for the creator's verdict.

    Blender -b --factory-startup --python tools/blender/bull_import/render_retexture.py -- GLB MAPDIR OUTDIR

Renders the supplied sculpt with its own maps, then swaps in MAPDIR's T_IronBull_diffuse and _metallicRoughness and adds
the amber glow through T_IronBull_emissive, and renders again from the same cameras under the same light. Writes
OUTDIR/<view>_before.png, <view>_after.png and cmp_<view>.jpg (side by side) for front, q1, back, head and shield.
"""
import math
import os
import sys

import bpy
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
SRC, MAPS, OUT = (os.path.abspath(a) for a in argv[:3])
os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
pts = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]
lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
cen, size = (lo + hi) / 2, hi - lo
scene = bpy.context.scene
try:
    scene.render.engine = "BLENDER_EEVEE"
except TypeError:
    scene.render.engine = "BLENDER_EEVEE_NEXT"
scene.render.resolution_x, scene.render.resolution_y = 800, 944
world = bpy.data.worlds.new("w")
world.use_nodes = True
bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
bg.inputs[0].default_value = (0.42, 0.42, 0.45, 1)
bg.inputs[1].default_value = 0.5
scene.world = world
for name, rot, energy in (("key", (55, 0, 35), 3.0), ("fill", (70, 0, -60), 1.0), ("rim", (120, 0, 170), 1.8)):
    light = bpy.data.lights.new(name, "SUN")
    light.energy = energy
    ob = bpy.data.objects.new(name, light)
    ob.rotation_euler = tuple(math.radians(a) for a in rot)
    scene.collection.objects.link(ob)
cam = bpy.data.cameras.new("cam")
cam.type = "ORTHO"
camob = bpy.data.objects.new("cam", cam)
scene.collection.objects.link(camob)
scene.camera = camob

# glTF (x, y, z) is Blender (x, -z, y); the Bull faces glTF +Z, Blender -Y
VIEWS = [("front", 0, cen, max(size) * 1.08), ("q1", 40, cen, max(size) * 1.08), ("back", 180, cen, max(size) * 1.08),
         ("head", 20, Vector((cen.x, cen.y, lo.z + size.z * 0.82)), size.z * 0.32),
         ("shield", -35, Vector((lo.x + size.x * 0.22, cen.y, cen.z)), size.z * 0.62)]


def shoot(tag):
    for label, deg, at, scale in VIEWS:
        a = math.radians(deg)
        d = Vector((math.sin(a), -math.cos(a), 0.08))
        cam.ortho_scale = scale
        camob.location = at + d * (max(size) * 3)
        camob.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(OUT, "%s_%s.png" % (label, tag))
        bpy.ops.render.render(write_still=True)


shoot("before")

mat = objs[0].data.materials[0]
nt = mat.node_tree
bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")


def feeding(socket):
    link = socket.links[0] if socket.links else None
    while link:
        node = link.from_node
        if node.type == "TEX_IMAGE":
            return node
        ins = [i for i in node.inputs if i.links]
        link = ins[0].links[0] if ins else None
    return None


feeding(bsdf.inputs["Base Color"]).image = bpy.data.images.load(os.path.join(MAPS, "T_IronBull_diffuse.png"))
mr = feeding(bsdf.inputs["Roughness"])
mr.image = bpy.data.images.load(os.path.join(MAPS, "T_IronBull_metallicRoughness.png"))
mr.image.colorspace_settings.name = "Non-Color"
glow = nt.nodes.new("ShaderNodeTexImage")
glow.image = bpy.data.images.load(os.path.join(MAPS, "T_IronBull_emissive.png"))
glow.image.colorspace_settings.name = "Non-Color"
uv = feeding(bsdf.inputs["Base Color"]).inputs[0].links
if uv:
    nt.links.new(uv[0].from_socket, glow.inputs[0])
tint = nt.nodes.new("ShaderNodeMix")
tint.data_type = "RGBA"
tint.blend_type = "MULTIPLY"
tint.inputs["Factor"].default_value = 1.0
nt.links.new(glow.outputs["Color"], tint.inputs["A"])
tint.inputs["B"].default_value = (1.0, 0.45, 0.08, 1)
nt.links.new(tint.outputs["Result"], bsdf.inputs["Emission Color"])
bsdf.inputs["Emission Strength"].default_value = 6.0
shoot("after")
