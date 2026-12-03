"""Build the title screen's field: rolling ground, far rises that hide its edge, and the torii mound.

    blender -b -P tools/blender/ui/title_ground.py -- \
        [--out assets/source/ui/title_ground] [--preview work/title-ground] \
        [--torii assets/source/ui/title_torii/SM_TitleTorii.glb] [--samples 64] [--report PATH]

The camera stands 12 studs over the field, so everything from the pampas out to two thousand studs
packs into a thin band under the horizon. What reads there is shape, not texture: the land stays flat
where the pampas and tufts are placed (TitleScene keeps them at GROUND_Y), then rolls from 350 studs
out, and a band of rises about 1850 studs out lifts its crests a little above eye level, so the
ground's far edge is never seen as a ruled line against the sky. The rises stay low on the left,
where the sun sets, so its glare keeps a clear horizon.

Coordinates are the title origin's frame in Roblox studs (x right, y up, -z ahead of the camera),
written into Blender as (-x, z, y): the Roblox importer maps Blender (x, y, z) back to (-x, z, y)
(assets/FOUNDRY_KIT_UPLOADED.json). A MeshPart is at most 2048 studs on a side, so the ground is
three panels, SM_TitleGround_C, _L and _R. SM_TitleMound is the torii's rise as its own finer mesh,
its skirt sunk under the ground. UVs are planar, one unit per 24 studs, so a tiled material repeats.
Bounds of each mesh, in Roblox studs in the origin's frame, go to title_ground.json.
"""

import argparse
import json
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector, noise

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
parser = argparse.ArgumentParser()
parser.add_argument("--out", default="assets/source/ui/title_ground")
parser.add_argument("--preview", default="work/title-ground")
parser.add_argument("--torii", default="assets/source/ui/title_torii/SM_TitleTorii.glb")
parser.add_argument("--hdri", default="work/title-sky/download/qwantani_sunset_puresky/qwantani_sunset_puresky_4k.hdr")
parser.add_argument("--samples", type=int, default=64)
parser.add_argument("--report", default="")
args = parser.parse_args(argv)

# Kept in step with src/loading/TitleScene.luau.
GROUND_Y = -4.5
CAMERA_Y = 7.5
TORII_Z = -260.0
TORII_X = abs(TORII_Z) * math.tan(math.radians(35)) * (16 / 9) / 3
TORII_YAW = math.radians(-14)
MOUND_H = 7.5
UV_STUDS = 24.0
NEAR_FLAT = 330.0   # pampas and tufts stand on GROUND_Y inside this
FAR = 2020.0


def smooth(a: float, b: float, x: float) -> float:
    t = min(max((x - a) / (b - a), 0.0), 1.0)
    return t * t * (3 - 2 * t)


def field_height(x: float, z: float) -> float:
    """Height over GROUND_Y at (x, z) in the origin frame."""
    d = -z
    p = Vector((x / 420.0, z / 420.0, 0.37))
    roll = noise.fractal(p, 0.9, 2.1, 4, noise_basis="PERLIN_ORIGINAL")
    rolling = smooth(NEAR_FLAT, 800.0, d) * (3.0 + 9.0 * smooth(800.0, 1600.0, d)) * roll
    # Far rises: a band peaking ~1850 out, varied along its length, low toward the setting sun.
    bearing = math.degrees(math.atan2(x, max(d, 1.0)))       # + right of the view axis
    sun_side = smooth(-48.0, -8.0, bearing)                   # 0 on the far left, 1 from centre right
    crest = noise.fractal(Vector((x / 640.0, 0.5, 1.3)), 0.8, 2.0, 3, noise_basis="PERLIN_ORIGINAL")
    ridge = 1.0 - abs(noise.noise(Vector((x / 900.0, 2.1, 0.4)), noise_basis="PERLIN_ORIGINAL"))
    rise_h = (14.0 + 36.0 * ridge + 14.0 * crest) * (0.35 + 0.65 * sun_side)
    band = smooth(1250.0, 1830.0, d) * (1.0 - 0.45 * smooth(1880.0, FAR, d))
    return rolling + rise_h * band


def mound_height(u: float, v: float) -> float:
    """Torii rise in its own frame (u along the gate, v through it): a flat top under the footings."""
    r = ((abs(u) / 24.0) ** 4 + (abs(v) / 14.0) ** 4) ** 0.25
    t = smooth(1.0, 3.4, r)
    wobble = noise.noise(Vector((u / 30.0, v / 30.0, 4.2)), noise_basis="PERLIN_ORIGINAL") * 0.7 * t * (1 - t) * 4
    return MOUND_H * (1.0 - t) + wobble - 0.9 * smooth(3.0, 3.4, r)


bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
root = bpy.data.collections.new("COL_TitleGround")
scene.collection.children.link(root)
cols = {}
for name in ("COL_Geo", "COL_Camera", "COL_Reference"):
    c = bpy.data.collections.new(name)
    root.children.link(c)
    cols[name] = c


def grid_object(name, xs, zs, height_of):
    """A grid over Roblox (x, z) samples; heights from height_of(x, z) -> Roblox y."""
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    rows = []
    for z in zs:
        rows.append([bm.verts.new((-x, z, height_of(x, z))) for x in xs])
    for j in range(len(zs) - 1):
        for i in range(len(xs) - 1):
            f = bm.faces.new((rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j + 1][i]))
            for loop in f.loops:
                co = loop.vert.co
                loop[uv].uv = (-co.x / UV_STUDS, co.y / UV_STUDS)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if sum(f.normal.z for f in bm.faces) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(name, me)
    cols["COL_Geo"].objects.link(obj)
    for p in me.polygons:
        p.use_smooth = True
    return obj


def depth_rows(n: int, near: float, far: float):
    """Rows from `near` (+z behind the camera) to -far, spaced finer close to the camera."""
    out = []
    for k in range(n + 1):
        t = k / n
        out.append(near - (near + far) * (t ** 1.9))
    return out


zs = depth_rows(64, 20.0, FAR)
meshes = [
    grid_object("SM_TitleGround_C", [-1020 + 2040 * i / 96 for i in range(97)], zs,
                lambda x, z: GROUND_Y + field_height(x, z)),
    grid_object("SM_TitleGround_L", [-3056 + 2040 * i / 48 for i in range(49)], zs,
                lambda x, z: GROUND_Y + field_height(x, z)),
    grid_object("SM_TitleGround_R", [1016 + 2040 * i / 48 for i in range(49)], zs,
                lambda x, z: GROUND_Y + field_height(x, z)),
]

cy, sy = math.cos(TORII_YAW), math.sin(TORII_YAW)
bm = bmesh.new()
uvl = bm.loops.layers.uv.new("UVMap")
us = [-92 + 184 * i / 46 for i in range(47)]
vs = [-56 + 112 * j / 28 for j in range(29)]
rows = []
for v in vs:
    row = []
    for u in us:
        x = TORII_X + u * cy + v * sy
        z = TORII_Z - u * sy + v * cy
        row.append(bm.verts.new((-x, z, GROUND_Y + mound_height(u, v))))
    rows.append(row)
for j in range(len(vs) - 1):
    for i in range(len(us) - 1):
        f = bm.faces.new((rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j + 1][i]))
        for loop in f.loops:
            co = loop.vert.co
            loop[uvl].uv = (-co.x / UV_STUDS, co.y / UV_STUDS)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
if sum(f.normal.z for f in bm.faces) < 0:
    bmesh.ops.reverse_faces(bm, faces=bm.faces)
me = bpy.data.meshes.new("SM_TitleMound")
bm.to_mesh(me)
bm.free()
mound = bpy.data.objects.new("SM_TitleMound", me)
cols["COL_Geo"].objects.link(mound)
for p in me.polygons:
    p.use_smooth = True
meshes.append(mound)

# Bounds back in Roblox studs: Blender (bx, by, bz) is Roblox (-bx, bz, by).
info = {}
for obj in meshes:
    co = [v.co for v in obj.data.vertices]
    rx = [-c.x for c in co]
    ry = [c.z for c in co]
    rz = [c.y for c in co]
    lo, hi = (min(rx), min(ry), min(rz)), (max(rx), max(ry), max(rz))
    size = [h - l for h, l in zip(hi, lo)]
    tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
    if max(size) > 2048 or tris > 18000:
        raise SystemExit(f"{obj.name}: size {size} or {tris} tris over the MeshPart limits")
    info[obj.name] = {"tris": tris, "size": size, "centre": [(h + l) / 2 for h, l in zip(hi, lo)]}
print("GROUND", json.dumps(info))
os.makedirs(args.out, exist_ok=True)
os.makedirs(args.preview, exist_ok=True)
with open(os.path.join(args.out, "title_ground.json"), "w") as handle:
    json.dump({"frame": "title origin, Roblox studs", "uvStuds": UV_STUDS, "meshes": info}, handle, indent=1)
if args.report:
    with open(args.report, "w") as handle:
        json.dump({"collections": {c.name: [o.name for o in c.objects] for c in bpy.data.collections},
                   "meshes": info}, handle, indent=1)

# Preview material: the dusk field's colour, with a distance haze standing in for the Atmosphere.
mat = bpy.data.materials.new("MAT_TitleGroundPreview")
mat.use_nodes = True
nt = mat.node_tree
bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
bsdf.inputs["Base Color"].default_value = (0.117, 0.076, 0.034, 1)
bsdf.inputs["Roughness"].default_value = 1.0
camdata = nt.nodes.new("ShaderNodeCameraData")
haze = nt.nodes.new("ShaderNodeMath")
haze.operation = "MULTIPLY"
haze.inputs[1].default_value = -1.0 / 1500.0
L = nt.links
L.new(camdata.outputs["View Distance"], haze.inputs[0])
expn = nt.nodes.new("ShaderNodeMath")
expn.operation = "EXPONENT"
L.new(haze.outputs[0], expn.inputs[0])
inv = nt.nodes.new("ShaderNodeMath")
inv.operation = "SUBTRACT"
inv.inputs[0].default_value = 1.0
L.new(expn.outputs[0], inv.inputs[1])
emit = nt.nodes.new("ShaderNodeEmission")
emit.inputs["Color"].default_value = (0.62, 0.45, 0.31, 1)
emit.inputs["Strength"].default_value = 1.0
mix = nt.nodes.new("ShaderNodeMixShader")
L.new(inv.outputs[0], mix.inputs[0])
L.new(bsdf.outputs["BSDF"], mix.inputs[1])
L.new(emit.outputs["Emission"], mix.inputs[2])
L.new(mix.outputs["Shader"], out.inputs["Surface"])
for obj in meshes:
    obj.data.materials.append(mat)

if os.path.exists(args.torii):
    bpy.ops.import_scene.gltf(filepath=os.path.abspath(args.torii))
    for obj in bpy.context.selected_objects:
        if obj.type == "MESH":
            stone = bpy.data.materials.new("MAT_PreviewStone")
            stone.use_nodes = True
            next(n for n in stone.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (0.09, 0.085, 0.078, 1)
            obj.data.materials.clear()
            obj.data.materials.append(stone)
            obj.location = (-TORII_X, TORII_Z, GROUND_Y + MOUND_H)
            obj.rotation_euler = (0, 0, TORII_YAW)
        for c in obj.users_collection:
            c.objects.unlink(obj)
        cols["COL_Reference"].objects.link(obj)

world = bpy.data.worlds.new("WLD_TitleDusk")
scene.world = world
world.use_nodes = True
bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
if os.path.exists(args.hdri):
    env = world.node_tree.nodes.new("ShaderNodeTexEnvironment")
    env.image = bpy.data.images.load(os.path.abspath(args.hdri))
    world.node_tree.links.new(env.outputs["Color"], bg.inputs["Color"])
bg.inputs["Strength"].default_value = 0.6

sun_vec = Vector((math.sin(math.radians(35.5)), -math.cos(math.radians(35.5)), math.tan(math.radians(6.1)))).normalized()
sun = bpy.data.objects.new("LGT_Sun", bpy.data.lights.new("LGT_Sun", "SUN"))
cols["COL_Camera"].objects.link(sun)
sun.data.energy = 3.2
sun.data.color = (1.0, 0.64, 0.38)
sun.rotation_euler = (-sun_vec).to_track_quat("-Z", "Y").to_euler()

cam = bpy.data.objects.new("CAM_Title", bpy.data.cameras.new("CAM_Title"))
cols["COL_Camera"].objects.link(cam)
scene.camera = cam
cam.location = (0, 0, CAMERA_Y)
cam.rotation_euler = (Vector((0, -260, 26.0)) - Vector((0, 0, CAMERA_Y))).to_track_quat("-Z", "Y").to_euler()
cam.data.sensor_fit = "VERTICAL"
cam.data.angle_y = math.radians(70)
cam.data.clip_end = 6000
render = scene.render
render.engine = "CYCLES"
scene.cycles.samples = args.samples
scene.cycles.use_denoising = True
render.resolution_x, render.resolution_y = 1920, 1080
scene.view_settings.view_transform = "AgX"
render.filepath = os.path.abspath(os.path.join(args.preview, "title_camera.png"))
bpy.ops.render.render(write_still=True)
print("RENDERED", render.filepath)

# Export only the field meshes, each object's origin at the title origin.
bpy.ops.object.select_all(action="DESELECT")
for obj in meshes:
    obj.data.materials.clear()
    obj.select_set(True)
glb = os.path.abspath(os.path.join(args.out, "SM_TitleGround.glb"))
bpy.ops.export_scene.gltf(filepath=glb, export_format="GLB", use_selection=True, export_apply=True,
                          export_materials="PLACEHOLDER", export_yup=True)
print("EXPORTED", glb)
