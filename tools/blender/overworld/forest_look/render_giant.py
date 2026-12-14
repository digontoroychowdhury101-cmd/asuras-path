"""Render the exported game meshes at player scale."""
import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from ancient_giant import OUT, SPECS, layout, variants


def surface(obj, color):
    mat = bpy.data.materials.new(obj.name)
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Roughness"].default_value = .94
    obj.data.materials.append(mat)


def render(name):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(OUT/(name+".glb")))
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 24
    sc.cycles.use_denoising = True
    sc.cycles.transparent_max_bounces = 48
    sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = "PNG"
    sc.world = bpy.data.worlds.new("Cloud cover")
    sc.world.use_nodes = True
    sky = next(n for n in sc.world.node_tree.nodes if n.type == "BACKGROUND")
    sky.inputs["Color"].default_value = (.64, .76, .71, 1)
    sky.inputs["Strength"].default_value = 1.25
    bpy.ops.object.light_add(type="SUN", rotation=(.78, -.64, -.5))
    sun = bpy.context.object.data
    sun.angle, sun.energy = .65, 2.1
    bpy.ops.mesh.primitive_plane_add(size=1600)
    surface(bpy.context.object, (.075, .089, .06))

    s = SPECS[name]
    roots = layout(s)["roots"]
    # Look through a gap between buttresses. The first root always has a raised arch.
    a = roots[0]["angle"]
    gap = (a+roots[1]["angle"])/2

    def at(angle, distance, z):
        return Vector((math.cos(angle)*distance, math.sin(angle)*distance, z))

    bpy.ops.mesh.primitive_uv_sphere_add(radius=.85, location=at(gap, 29, 2.75))
    figure = bpy.context.object
    figure.name = "Scale_5.5"
    for v in figure.data.vertices:
        v.co.z += 1.9 if v.co.z > 0 else -1.9
    figure.data.update()
    surface(figure, (.53, .27, .09))
    bpy.ops.object.camera_add()
    cam = sc.camera = bpy.context.object
    cam.data.clip_end = 1800
    cam.data.sensor_fit = "VERTICAL"
    cam.data.sensor_height = 36
    h = s["height"]
    shots = [
        ("whole", at(gap+.48, 387, 87), Vector((0, 0, h*.49)), 43, 768, 1152),
        ("path", at(gap, 25, 5), Vector((0, 0, 30)), 16, 768, 1024),
        ("roots", at(gap, 44, 6), at(a, 23, 4), 38, 1152, 768),
        ("crown", at(gap, 36, 102), Vector((0, 0, 177)), 22, 1152, 768),
    ]
    for tag, eye, target, lens, width, height in shots:
        cam.location = eye
        cam.rotation_euler = (target-eye).to_track_quat("-Z", "Y").to_euler()
        cam.data.lens = lens
        sc.render.resolution_x, sc.render.resolution_y = width, height
        sc.render.filepath = str(OUT/"renders"/f"{name}_{tag}.png")
        print(name, tag, eye, target, lens, flush=True)
        bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    print("Blender", bpy.app.version_string)
    assert bpy.app.version[0] == 5
    (OUT/"renders").mkdir(exist_ok=True)
    for tree in variants():
        render(tree)
