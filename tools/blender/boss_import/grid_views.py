"""Orthographic reference views of a supplied boss sculpt on an exact glTF grid, for placing skeleton landmarks.

    Blender -b --factory-startup --python tools/blender/boss_import/grid_views.py -- GLB OUTDIR

Renders front (looking down -Z, from the face), side (from +X), back and top at ortho scale 2.0 about the glTF origin,
1000 px square, so one pixel is 0.002 glTF units about the image centre. Screen right is glTF +X (front, top), -Z (side)
or -X (back); screen up is +Y, or -Z for the top view. OUTDIR/grid_<view>.png is the plain render.
"""
import math
import os
import sys

import bpy
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
SRC, OUT = os.path.abspath(argv[0]), os.path.abspath(argv[1])
os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
sc = bpy.context.scene
try:
    sc.render.engine = "BLENDER_EEVEE"
except TypeError:
    sc.render.engine = "BLENDER_EEVEE_NEXT"
sc.render.resolution_x = sc.render.resolution_y = 1000
w = bpy.data.worlds.new("w")
w.use_nodes = True
bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
bg.inputs[0].default_value = (0.85, 0.85, 0.88, 1)
bg.inputs[1].default_value = 0.6
sc.world = w
for rot, energy in (((55, 0, 35), 3.2), ((70, 0, -60), 1.2), ((120, 0, 170), 1.6)):
    light = bpy.data.lights.new("sun", "SUN")
    light.energy = energy
    ob = bpy.data.objects.new("LGT_sun", light)
    ob.rotation_euler = [math.radians(a) for a in rot]
    sc.collection.objects.link(ob)
cam = bpy.data.cameras.new("cam")
cam.type = "ORTHO"
cam.ortho_scale = 2.0
co = bpy.data.objects.new("CAM_grid", cam)
sc.collection.objects.link(co)
sc.camera = co
# Blender frame: glTF (x, y, z) -> (x, -z, y). Directions point from the target to the camera.
views = {"front": Vector((0, -1, 0)), "side": Vector((1, 0, 0)), "back": Vector((0, 1, 0)), "top": Vector((0, 0, 1))}
for name, d in views.items():
    co.location = d * 6
    # the camera's local Y is screen up: world +Z for the elevations, Blender +Y (glTF -Z, the back) for the top view
    co.rotation_euler = (0, 0, 0) if name == "top" else (-d).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = os.path.join(OUT, "grid_%s.png" % name)
    bpy.ops.render.render(write_still=True)
print("DONE grid views")
