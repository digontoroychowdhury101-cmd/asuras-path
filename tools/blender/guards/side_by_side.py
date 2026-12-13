"""M1-07 review: each guard's current weapon look beside its new mesh, held the way the game holds it.

blender -b --factory-startup -P tools/blender/guards/side_by_side.py -- <PickStaff|TollPole|QuartermasterBlade>

Left: the stock part plus WeaponModels.dress fittings (or the shipped Jian mesh) as the game draws them today.
Right: the new GLB, re-imported into this empty scene; its counts and bounds print as REIMPORT (checklist item 14).
Both hang from a blocky stand-in figure at the guard's Scale, welded as CharacterService does:
part = hand * (0, -hand.Y/2, -Z/2 + 0.4). Roblox (x, y, z) is Blender (x, -z, y), so a weapon points along +Y.
Lighting is a sun and sky. Sheet: rows CURRENT (top) and NEW, columns a three-quarter close view and the same view from
40 studs; one camera direction and one light for all four panels. A Blender stand-in, not a Studio capture.
"""
import json
import math
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[3]
CASES = {  # weapon: (glb, kind, guard scale)
    "PickStaff": ("assets/source/guards/PickStaff/PickStaff.glb", "Guandao", 1.1),
    "TollPole": ("assets/source/guards/TollPole/TollPole.glb", "Guandao", 1.1),
    "QuartermasterBlade": ("assets/source/guards/QuartermasterBlade/QuartermasterBlade.glb", "Jian", 1.0),
}
STOCK = {"Guandao": ((0.22, 0.22, 8.5), (92, 70, 52)), "Jian": ((0.12, 0.28, 4.2), (196, 202, 210))}


def mat(name, color, metal=0.0, rough=0.6):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = tuple((v / 255) ** 2.2 for v in color) + (1,)
    b.inputs["Metallic"].default_value, b.inputs["Roughness"].default_value = metal, rough
    return m


def box(name, size, at, material, parent=None, wedge=False):
    """A Roblox Part: size and position in Roblox axes, local to `parent` when given."""
    sx, sy, sz = size
    bpy.ops.mesh.primitive_cube_add(size=1)
    o = bpy.context.active_object
    o.name = name
    if wedge:  # Roblox wedge: the top front edge (Roblox -Z, Blender +Y) drops to the bottom
        for v in o.data.vertices:
            if v.co.z > 0 and v.co.y > 0:
                v.co.z = -0.5
    o.scale = (sx, sz, sy)
    o.location = (at[0], -at[2], at[1])
    o.data.materials.append(material)
    if parent:
        o.parent = parent
    return o


def figure(x, s, skin):
    """Blocky R15-sized stand-in; returns the right hand's centre (Roblox space) and its Y size."""
    for name, size, at in [("Torso", (2, 2, 1), (0, 3, 0)), ("Head", (1.2, 1.2, 1.2), (0, 4.6, 0)), ("LeftArm", (1, 2, 1), (-1.5, 3, 0)),
                           ("RightArm", (1, 1.6, 1), (1.5, 3.2, 0)), ("LeftLeg", (1, 2, 1), (-0.5, 1, 0)), ("RightLeg", (1, 2, 1), (0.5, 1, 0))]:
        box(name, tuple(v * s for v in size), (x + at[0] * s, at[1] * s, at[2] * s), skin)
    hand = Vector((x + 1.5 * s, 2.2 * s, -0.1 * s))
    box("RightHand", (0.9 * s, 0.4 * s, 0.9 * s), tuple(hand), skin)
    return hand, 0.4 * s


def holder(name, hand, hand_y, length):
    e = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(e)
    c = hand + Vector((0, -hand_y * 0.5, -length * 0.5 + 0.4))
    e.location = (c.x, -c.z, c.y)
    return e


def adopt(at):
    for o in bpy.context.selected_objects:
        if o.parent is None:
            o.parent = at
    return [o for o in bpy.context.selected_objects if o.type == "MESH"]


def current_look(kind, at):
    (sx, sy, sz), color = STOCK[kind]
    if kind == "Jian":  # the shipped Jian mesh draws over the stock blade today
        bpy.ops.import_scene.gltf(filepath=str(ROOT / "assets/source/weapons/jian/Jian.glb"))
        adopt(at)
        return
    z = sz / 2
    box("Stock", (sx, sy, sz), (0, 0, 0), mat("StockWood", color), at)
    box("MoonBlade", (0.18, 1.1, 2.2), (0, 0.4, -z - 0.8), mat("Moon", (176, 182, 188), 0.9, 0.3), at, wedge=True)
    box("DragonMouth", (0.4, 0.42, 0.6), (0, 0, -z + 0.2), mat("Gold", (176, 140, 64), 0.9, 0.35), at)
    box("Tassel", (0.24, 0.7, 0.24), (0, -0.4, -z + 0.6), mat("Tassel", (150, 30, 34)), at)
    box("Counterweight", (0.32, 0.32, 0.5), (0, 0, z), mat("Weight", (90, 88, 86), 0.6, 0.5), at)


def new_look(glb, at):
    bpy.ops.import_scene.gltf(filepath=str(ROOT / glb))
    meshes = adopt(at)
    counts = {}
    for o in meshes:
        o.data.calc_loop_triangles()
        counts[o.name] = len(o.data.loop_triangles)
    pts = [o.matrix_local @ v.co for o in meshes for v in o.data.vertices]
    bounds = [[round(f(p[i] for p in pts), 3) for i in range(3)] for f in (min, max)]
    print("REIMPORT", json.dumps({"glb": glb, "meshes": len(meshes), "triangles": counts, "blender_bounds": bounds}))


SHOTS = {"close": None, "fight": 40.0}  # close: the weapon fills the frame; fight: 40 studs away, the fight read
DIRECTION = Vector((0.62, 0.55, 0.56)).normalized()  # three-quarter: front-right of the figure and above, as the fight camera sits


def render_panel(scene, cam, target, distance, path):
    cam.location = target + DIRECTION * distance
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)
    return path


def main():
    which = sys.argv[sys.argv.index("--") + 1]
    glb, kind, scale = CASES[which]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    skin = mat("StandIn", (128, 120, 110), 0, 0.8)
    length = STOCK[kind][0][2]
    targets = {}
    for side, x in (("Current", -150.0), ("New", 150.0)):  # far apart, so no panel sees the other figure
        hand, hand_y = figure(x, scale, skin)
        at = holder(f"Hold_{side}", hand, hand_y, length)
        current_look(kind, at) if side == "Current" else new_look(glb, at)
        targets[side] = Vector((hand.x, length * 0.5 - 0.3, hand.y))  # Blender space: the weapon's middle, ahead of the hand
    bpy.ops.mesh.primitive_plane_add(size=800)
    bpy.context.active_object.data.materials.append(mat("Ground", (96, 88, 72), 0, 0.95))
    scene.world = bpy.data.worlds.new("Day")
    scene.world.use_nodes = True
    bg = next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value, bg.inputs[1].default_value = (0.55, 0.65, 0.8, 1), 0.9
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy = 3.2
    sun.rotation_euler = (math.radians(50), math.radians(10), math.radians(150))
    scene.collection.objects.link(sun)
    cam = bpy.data.objects.new("CAM_Fight", bpy.data.cameras.new("CAM_Fight"))
    cam.data.lens = 35
    scene.collection.objects.link(cam)
    scene.camera = cam
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 48
    scene.cycles.use_denoising = True
    scene.view_settings.view_transform = "AgX"
    scene.render.resolution_x, scene.render.resolution_y = 960, 540
    scene.render.image_settings.file_format = "PNG"
    tmp = ROOT / "work/expansion/m107/panels"
    tmp.mkdir(parents=True, exist_ok=True)
    rows = []
    for side in ("Current", "New"):
        row = []
        for shot, distance in SHOTS.items():
            d = distance or length * 1.25 + 2.0
            img = bpy.data.images.load(str(render_panel(scene, cam, targets[side], d, tmp / f"{which}-{side}-{shot}.png")))
            px = np.empty(img.size[0] * img.size[1] * 4, dtype=np.float32)
            img.pixels.foreach_get(px)
            row.append(px.reshape(img.size[1], img.size[0], 4))
        rows.append(np.concatenate(row, axis=1))
    sheet = np.concatenate(rows[::-1], axis=0)  # Blender pixels run bottom-up: CURRENT ends on top
    out = bpy.data.images.new("Sheet", sheet.shape[1], sheet.shape[0])
    out.pixels.foreach_set(sheet.ravel())
    out.filepath_raw = str(ROOT / f"outputs/guards-2026-12/{which}-side-by-side.jpg")
    out.file_format = "JPEG"
    out.save()
    print("SHEET rows=CURRENT,NEW cols=close,40studs", out.filepath_raw)


if __name__ == "__main__":
    main()
