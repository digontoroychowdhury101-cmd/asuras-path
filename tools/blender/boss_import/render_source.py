"""Headless turnarounds of an untouched boss sculpt, so every later cut is judged against the source at a matched camera.

    Blender -b --factory-startup --python tools/blender/boss_import/render_source.py -- GLB OUTDIR [RES]

Boss-agnostic copy of tools/blender/shen_import/render_source.py. Writes OUTDIR/<stem>_<view>.png for front, three-quarter,
right and back views (orthographic, neutral grey world, key/fill/rim suns).
"""
import math
import os
import sys

import bpy
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
src, outdir = os.path.abspath(argv[0]), os.path.abspath(argv[1])
res = int(argv[2]) if len(argv) > 2 else 900
stem = os.path.splitext(os.path.basename(src))[0]
os.makedirs(outdir, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
if not objs:
    raise SystemExit("no mesh in " + src)
pts = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]
lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
cen, size = (lo + hi) / 2, hi - lo
print("BOUNDS", stem, tuple(round(v, 4) for v in lo), tuple(round(v, 4) for v in hi))
scene = bpy.context.scene
try:
    scene.render.engine = "BLENDER_EEVEE"
except TypeError:
    scene.render.engine = "BLENDER_EEVEE_NEXT"
scene.render.resolution_x, scene.render.resolution_y = res, int(res * 1.18)
world = bpy.data.worlds.new("w")
world.use_nodes = True
bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
bg.inputs[0].default_value = (0.62, 0.62, 0.64, 1)
bg.inputs[1].default_value = 0.55
scene.world = world
for name, rot, energy in (("key", (55, 0, 35), 3.2), ("fill", (70, 0, -60), 1.2), ("rim", (120, 0, 170), 1.6)):
    light = bpy.data.lights.new(name, "SUN")
    light.energy = energy
    ob = bpy.data.objects.new(name, light)
    ob.rotation_euler = tuple(math.radians(a) for a in rot)
    scene.collection.objects.link(ob)
cam = bpy.data.cameras.new("cam")
cam.type = "ORTHO"
cam.ortho_scale = max(size.x, size.y, size.z) * 1.08
camob = bpy.data.objects.new("cam", cam)
scene.collection.objects.link(camob)
scene.camera = camob
for label, deg in (("front", 0), ("q1", 45), ("right", 90), ("back", 180)):
    a = math.radians(deg)
    # glTF +Z (facing the viewer) imports as Blender -Y
    d = Vector((math.sin(a), -math.cos(a), 0))
    camob.location = cen + d * (max(size) * 3)
    camob.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(outdir, f"{stem}_{label}.png")
    bpy.ops.render.render(write_still=True)
print("DONE", stem)
