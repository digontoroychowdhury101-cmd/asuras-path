"""Frostmere Ruined Observatory: establishing renders of the assembled ring (render only; no geometry is built or exported).

  "C:/Program Files/Blender Foundation/Blender 5.3/blender" -b --python tools/blender/landmarks/frostmere_observatory_establish.py -- <slots.json>

<slots.json> is the list of BiomeDressing Snowfields heroes (Id, Piece, X, Y, Z, Yaw, Sink) dumped from BiomeDressing.build.
Each Frost_Obs_* GLB from assets/source/overworld/frostmere is imported once and linked-duplicated per slot. It is placed as the
Roblox importer and BiomeDressingService place it: the model's bounding-box foot centre sits on (X, Y - Sink, Z), turned by Yaw
about the up axis. Roblox (X, Y, Z) maps to Blender (-X, Z, Y), and a Roblox yaw is the same signed turn about Blender Z.
Renders go to outputs/claude-open-world-2026-11-14/captures/kit/frostmere/obs_ring_establish_*.png.
"""
import json
import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[3]
SRC = ROOT / "assets/source/overworld/frostmere"
CAP = ROOT / "outputs/claude-open-world-2026-11-14/captures/kit/frostmere"
CENTRE = (-4230.0, 707.0, -7410.0)  # the FrostObservatory pad, Roblox studs

slots = json.loads(Path(sys.argv[sys.argv.index("--") + 1]).read_text())
slots = [s for s in slots if s["Id"].startswith("Obs_")]

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
ring = bpy.data.collections.new("COL_ObsRing")
sc.collection.children.link(ring)
lib = bpy.data.collections.new("COL_Library")  # the imported originals, hidden from the render


def import_piece(piece):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(SRC / f"{piece}.glb"))
    new = [o for o in bpy.data.objects if o not in before]
    meshes = []
    for o in new:
        if o.type == "MESH":
            mw = o.matrix_world.copy()
            o.parent = None
            o.data.transform(mw)
            o.matrix_world = Matrix.Identity(4)
            meshes.append(o)
    for o in new:
        if o.type != "MESH":
            bpy.data.objects.remove(o, do_unlink=True)
    pts = [Vector(c) for o in meshes for c in o.bound_box]
    foot = Vector(((min(p.x for p in pts) + max(p.x for p in pts)) / 2, (min(p.y for p in pts) + max(p.y for p in pts)) / 2, min(p.z for p in pts)))
    for o in meshes:
        o.data.transform(Matrix.Translation(-foot))
        for c in o.users_collection:
            c.objects.unlink(o)
        lib.objects.link(o)
        o.hide_render = True
    return meshes


library = {}
for s in slots:
    piece = s["Piece"]
    if piece not in library:
        library[piece] = import_piece(piece)
    loc = Vector((-(s["X"] - CENTRE[0]), s["Z"] - CENTRE[2], s["Y"] - s.get("Sink", 0) - CENTRE[1]))
    mw = Matrix.Translation(loc) @ Matrix.Rotation(math.radians(s["Yaw"]), 4, "Z")
    for src in library[piece]:
        o = src.copy()  # linked duplicate: shares the mesh data
        o.name = f"SM_{s['Id']}__{src.name.split('__')[-1]}"
        o.matrix_world = mw
        o.hide_render = False
        ring.objects.link(o)

# Snow pad and the slope beyond it.
me = bpy.data.meshes.new("SM_SnowGround")
me.from_pydata([(-2500, -2500, 0), (2500, -2500, 0), (2500, 2500, 0), (-2500, 2500, 0)], [], [(0, 1, 2, 3)])
ground = bpy.data.objects.new("SM_SnowGround", me)
gm = bpy.data.materials.new("MAT_Snow_Ground")
try:
    gm.use_nodes = True
except Exception:
    pass
bsdf = next(n for n in gm.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
bsdf.inputs["Base Color"].default_value = (0.80, 0.84, 0.90, 1)
bsdf.inputs["Roughness"].default_value = 0.6
me.materials.append(gm)
sc.collection.objects.link(ground)

# Scale figure: a 5.5-stud avatar beside the first pier.
fig = bpy.data.meshes.new("SM_ScaleFigure")
w, h = 1.0, 5.5
fig.from_pydata([(-w, -w, 0), (w, -w, 0), (w, w, 0), (-w, w, 0), (-w, -w, h), (w, -w, h), (w, w, h), (-w, w, h)], [],
                [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)])
figo = bpy.data.objects.new("SM_ScaleFigure", fig)
fm = bpy.data.materials.new("MAT_Figure")
try:
    fm.use_nodes = True
except Exception:
    pass
next(n for n in fm.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (0.45, 0.06, 0.04, 1)
fig.materials.append(fm)
figo.location = (-112, 18, 0)
sc.collection.objects.link(figo)

# Cold blue sky fill and a low sun for long, crisp shadows.
ids = {e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items}
sc.render.engine = next(e for e in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT", "CYCLES") if e in ids)
sc.render.resolution_x, sc.render.resolution_y = 1920, 1080
try:
    sc.view_settings.view_transform = "AgX"
except TypeError:
    pass
world = bpy.data.worlds.new("WLD_ColdSky")
try:
    world.use_nodes = True
except Exception:
    pass
bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
bg.inputs["Color"].default_value = (0.50, 0.62, 0.80, 1)
bg.inputs["Strength"].default_value = 0.8
sc.world = world
sun = bpy.data.objects.new("LGT_Sun_Low", bpy.data.lights.new("LGT_Sun_Low", "SUN"))
sun.data.energy = 3.2
sun.data.color = (1.0, 0.93, 0.84)
sun.data.angle = math.radians(0.6)  # small disc: crisp shadow edges
sun.rotation_euler = (math.radians(76), 0, math.radians(-125))  # 14 degrees above the horizon, raking across the ring
sc.collection.objects.link(sun)
try:
    sc.eevee.use_shadows = True
    sc.eevee.shadow_ray_count = 2
except AttributeError:
    pass

cam = bpy.data.objects.new("CAM_Establish", bpy.data.cameras.new("CAM_Establish"))
cam.data.clip_start, cam.data.clip_end = 0.5, 8000
sc.collection.objects.link(cam)
sc.camera = cam
CAP.mkdir(parents=True, exist_ok=True)
SHOTS = {
    # name: (camera position, look-at, lens mm)
    "eye": ((-340, -250, 6), (0, 0, 40), 30),  # a player on the slope below the pad
    "high": ((-430, -330, 190), (0, 0, 30), 35),  # high three-quarter: the whole ring and the collapsed side
    "court": ((-60, -40, 6), (110, 60, 60), 24),  # inside the ring, looking up at the ribs
}
for name, (pos, at, lens) in SHOTS.items():
    cam.location = pos
    d = Vector(at) - Vector(pos)
    cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = lens
    sc.render.filepath = str(CAP / f"obs_ring_establish_{name}.png")
    bpy.ops.render.render(write_still=True)
    print("ESTABLISH_SHOT", name, flush=True)
print("ESTABLISH_OK", len(slots), "slots", flush=True)
