"""Render the Asura's Path wheel seal: a gilt six-spoke wheel with its ring broken at the lower
right and one spoke lost, as a square PNG with alpha for the interface.

    blender -b -P tools/blender/ui/wheel_emblem.py -- --out assets/source/ui/wheel_seal.png
        [--hdri work/title-sky/download/qwantani_sunset_puresky/qwantani_sunset_puresky_4k.hdr]
        [--size 512] [--samples 128]

The motif follows Forge.wheel in src/client/Controllers/HudForge.luau: spokes every 60 degrees
from the top, the third one missing, the break at the lower right. The ring and spokes are
bevelled cast metal with worn high points and darkened recesses, lit from the upper left like
the title lettering. The HDRI only feeds reflections.
"""

import argparse
import math
import sys

import bmesh
import bpy
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
parser = argparse.ArgumentParser()
parser.add_argument("--out", required=True)
parser.add_argument("--hdri", default="")
parser.add_argument("--size", type=int, default=512)
parser.add_argument("--samples", type=int, default=128)
args = parser.parse_args(argv)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


def link(obj):
    scene.collection.objects.link(obj)
    return obj


def bevelled(obj, width, segments=3):
    mod = obj.modifiers.new("Bevel", "BEVEL")
    mod.width, mod.segments, mod.limit_method = width, segments, "ANGLE"
    obj.modifiers.new("Normals", "WEIGHTED_NORMAL").keep_sharp = True
    return obj


def ring(name, inner, outer, depth, gap_from, gap_to, steps=192):
    """An annulus in the XZ plane (facing -Y, toward the camera), open between two angles."""
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    arc = []
    a0, a1 = gap_to, gap_from + 2 * math.pi
    for i in range(steps + 1):
        a = a0 + (a1 - a0) * i / steps
        c, s = math.cos(a), math.sin(a)
        arc.append([bm.verts.new((r * c, y, r * s)) for r, y in ((inner, -depth), (outer, -depth), (outer, depth), (inner, depth))])
    for i in range(steps):
        for k in range(4):
            bm.faces.new((arc[i][k], arc[i][(k + 1) % 4], arc[i + 1][(k + 1) % 4], arc[i + 1][k]))
    bm.faces.new(list(reversed(arc[0])))
    bm.faces.new(arc[-1])
    bm.normal_update()
    bm.to_mesh(mesh)
    return link(bpy.data.objects.new(name, mesh))


def spoke(name, angle, r0, r1, w0, w1, depth):
    """A tapered bar from radius r0 to r1 along one direction in the XZ plane."""
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    d = Vector((math.cos(angle), 0, math.sin(angle)))
    n = Vector((-d.z, 0, d.x))
    quads = []
    for r, w in ((r0, w0), (r1, w1)):
        c = d * r
        quads.append([bm.verts.new(c + n * sx * w + Vector((0, sy * depth, 0))) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
    for k in range(4):
        bm.faces.new((quads[0][k], quads[0][(k + 1) % 4], quads[1][(k + 1) % 4], quads[1][k]))
    bm.faces.new(list(reversed(quads[0])))
    bm.faces.new(quads[1])
    bm.normal_update()
    bm.to_mesh(mesh)
    return link(bpy.data.objects.new(name, mesh))


# Forge.wheel works in screen space (y down, angles from +X, clockwise). Blender's XZ view from -Y
# has Z up, so a screen angle maps to the negative angle here.
BREAK = math.radians(-45)  # lower right on screen
GAP = math.radians(11)
bevelled(ring("SM_SealRing", 0.80, 1.0, 0.11, BREAK - GAP, BREAK + GAP), 0.035)
bevelled(ring("SM_SealInnerLip", 0.70, 0.75, 0.07, BREAK - GAP, BREAK + GAP), 0.015)
for i in range(6):
    if i == 2:
        continue  # the lost spoke
    a = math.radians(-(-90 + i * 60))
    bevelled(spoke(f"SM_SealSpoke{i}", a, 0.16, 0.74, 0.11, 0.065, 0.075), 0.025)
bpy.ops.mesh.primitive_cylinder_add(vertices=64, radius=0.2, depth=0.2, rotation=(math.pi / 2, 0, 0))
hub = bpy.context.active_object
hub.name = "SM_SealHub"
bevelled(hub, 0.05, 4)
bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=24, radius=0.1, location=(0, -0.09, 0))
boss = bpy.context.active_object
boss.name = "SM_SealBoss"
boss.scale = (1, 0.55, 1)
for obj in scene.objects:
    if obj.type == "MESH":
        for p in obj.data.polygons:
            p.use_smooth = True

# Gilt: polished on the raised faces, darker where grime settles (AO), with fine wear in the roughness.
mat = bpy.data.materials.new("MAT_SealGilt")
mat.use_nodes = True
nt = mat.node_tree
bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
ao.inputs["Distance"].default_value = 0.12
tone = nt.nodes.new("ShaderNodeMix")
tone.data_type = "RGBA"
tone.inputs[6].default_value = (0.09, 0.04, 0.012, 1)  # grime
tone.inputs[7].default_value = (0.95, 0.58, 0.18, 1)  # polished gold
nt.links.new(ao.outputs["AO"], tone.inputs[0])
nt.links.new(tone.outputs[2], bsdf.inputs["Base Color"])
noise = nt.nodes.new("ShaderNodeTexNoise")
noise.inputs["Scale"].default_value = 70
noise.inputs["Detail"].default_value = 8
rough = nt.nodes.new("ShaderNodeMapRange")
rough.inputs["From Min"].default_value, rough.inputs["From Max"].default_value = 0.42, 0.62
rough.inputs["To Min"].default_value, rough.inputs["To Max"].default_value = 0.28, 0.14
nt.links.new(noise.outputs["Fac"], rough.inputs["Value"])
nt.links.new(rough.outputs["Result"], bsdf.inputs["Roughness"])
bsdf.inputs["Metallic"].default_value = 1.0
for obj in scene.objects:
    if obj.type == "MESH":
        obj.data.materials.append(mat)

# A field of cinnabar lacquer behind the spokes, deep enough that the gilt reads against it at 20 px.
bpy.ops.mesh.primitive_cylinder_add(vertices=128, radius=0.74, depth=0.04, location=(0, 0.06, 0), rotation=(math.pi / 2, 0, 0))
field = bpy.context.active_object
field.name = "SM_SealEnamel"
lacquer = bpy.data.materials.new("MAT_SealLacquer")
lacquer.use_nodes = True
lq = next(n for n in lacquer.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
lq.inputs["Base Color"].default_value = (0.055, 0.005, 0.003, 1)
lq.inputs["Roughness"].default_value = 0.35
lq.inputs["Coat Weight"].default_value = 0.6
lq.inputs["Coat Roughness"].default_value = 0.04
field.data.materials.append(lacquer)

# Key from the upper left, a warm rim from the lower right, a soft fill.
for name, loc, energy, size, color in (
    ("LGT_Key", (-2.2, -3.0, 2.6), 650, 1.6, (1.0, 0.92, 0.80)),
    ("LGT_Rim", (2.6, 1.2, -1.6), 420, 1.0, (1.0, 0.70, 0.45)),
    ("LGT_Fill", (2.0, -3.4, 0.6), 120, 3.0, (0.85, 0.88, 1.0)),
):
    light = bpy.data.lights.new(name, "AREA")
    light.energy, light.size, light.color = energy, size, color
    obj = link(bpy.data.objects.new(name, light))
    obj.location = loc
    obj.rotation_euler = (Vector((0, 0, 0)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()

world = bpy.data.worlds.new("WorldSeal")
scene.world = world
world.use_nodes = True
background = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
if args.hdri:
    env = world.node_tree.nodes.new("ShaderNodeTexEnvironment")
    env.image = bpy.data.images.load(args.hdri)
    world.node_tree.links.new(env.outputs["Color"], background.inputs["Color"])
    background.inputs["Strength"].default_value = 0.35
else:
    background.inputs["Color"].default_value = (0.05, 0.045, 0.04, 1)

cam_data = bpy.data.cameras.new("CAM_Seal")
cam_data.type = "ORTHO"
cam_data.ortho_scale = 2.16
cam = link(bpy.data.objects.new("CAM_Seal", cam_data))
cam.location = (0, -6, 0)
cam.rotation_euler = (math.pi / 2, 0, 0)
scene.camera = cam

render = scene.render
render.engine = "CYCLES"
scene.cycles.samples = args.samples
scene.cycles.use_denoising = True
render.film_transparent = True
render.resolution_x = render.resolution_y = args.size
render.image_settings.file_format = "PNG"
render.image_settings.color_mode = "RGBA"
# Standard, not AgX: an interface icon wants the gilt and the cinnabar saturated, not filmic.
scene.view_settings.view_transform = "Standard"
scene.view_settings.exposure = -0.3
render.filepath = args.out
bpy.ops.render.render(write_still=True)
print("wrote", args.out)
