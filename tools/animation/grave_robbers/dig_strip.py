"""A frame strip of the digger's dig clip on plain R15 boxes, with the server's spade in the right hand.

blender -b --factory-startup -P tools/animation/grave_robbers/dig_strip.py

Reads the frames dig_clip.py writes (work/opening_cast_bake/monk/GraveRobberDigger_Dig.json) and its spade
(work/expansion/m103/dig_spade.json, RightHand space); writes outputs/grave-robbers-2026-12/GraveRobberDigger_Dig-strip.png,
eight frames from the front three-quarter, an ember bar under the bite. Boxes, not the digger's mesh: a motion read.
"""
import json
import math
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools/animation/general_zhao"))
import rig  # noqa: E402

P = np.array([[1, 0, 0], [0, 0, -1], [0, 1, 0]], float)  # Roblox (x, y, z) -> Blender (x, -z, y)


def to_blender(M):
    out = np.eye(4)
    out[:3, :3] = P @ M[:3, :3] @ P.T
    out[:3, 3] = P @ M[:3, 3]
    return Matrix(out.tolist())


def material(name, rgb, metal=0.0, rough=0.7):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = tuple((v / 255) ** 2.2 for v in rgb) + (1,)
    b.inputs["Metallic"].default_value, b.inputs["Roughness"].default_value = metal, rough
    return m


def box(name, size, mat):
    bpy.ops.mesh.primitive_cube_add(size=1)
    o = bpy.context.active_object
    o.name = name
    for v in o.data.vertices:  # bake the Roblox-space size into the mesh, so matrix_world carries only the pose
        v.co = Vector(P @ (np.array([v.co.x, -v.co.z, v.co.y]) * np.array(size)))
    o.data.materials.append(mat)
    return o


def segment(name, a, b, width, depth, across, mat):
    """A box from a to b (RightHand space), `width` along `across`, as one child mesh of the hand."""
    a, b, across = np.asarray(a), np.asarray(b), np.asarray(across)
    axis = (b - a) / np.linalg.norm(b - a)
    third = np.cross(axis, across)
    R = np.column_stack([across, axis, third])
    M = np.eye(4)
    M[:3, :3], M[:3, 3] = R, (a + b) / 2
    o = box(name, (width, float(np.linalg.norm(b - a)), depth), mat)
    return o, M


def main():
    frames = json.loads((ROOT / "work/opening_cast_bake/monk/GraveRobberDigger_Dig.json").read_text())
    spade = {k: np.asarray(v) for k, v in json.loads((ROOT / "work/expansion/m103/dig_spade.json").read_text()).items()}
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    skin, cloth = material("Skin", (150, 120, 95)), material("Cloth", (92, 80, 62))
    parts = {}
    for name, size in rig.SIZES.items():
        if name != "HumanoidRootPart":
            parts[name] = box(name, size, skin if "Hand" in name or name == "Head" else cloth)
    held = [segment("Haft", spade["haft_from"], spade["haft_to"], 0.16, 0.16, spade["across"], material("Wood", (110, 80, 52))),
            segment("SpadeBlade", spade["haft_from"], spade["tip"], 0.62, 0.07, spade["across"], material("Iron", (120, 118, 112), 0.8, 0.45))]
    bpy.ops.mesh.primitive_plane_add(size=40, location=(0, 0, rig.GROUND))
    bpy.context.active_object.data.materials.append(material("Earth", (104, 86, 64), 0, 0.95))
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy, sun.rotation_euler = 3.0, (math.radians(45), 0, math.radians(140))
    scene.collection.objects.link(sun)
    scene.world = bpy.data.worlds.new("Day")
    scene.world.use_nodes = True
    next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND").inputs[0].default_value = (0.5, 0.58, 0.68, 1)
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    cam.data.lens = 40
    target = Vector((0, 0.8, -0.8))
    cam.location = target + Vector((-7.5, 8.5, 3.0))  # front-left three-quarter: Roblox -Z (forward) is Blender +Y
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(cam)
    scene.camera = cam
    scene.render.engine = "BLENDER_EEVEE" if "BLENDER_EEVEE" in [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items] else "CYCLES"
    scene.render.resolution_x, scene.render.resolution_y = 420, 560
    scene.render.image_settings.file_format = "PNG"
    fr = frames["frames"]
    bite = frames["contacts"][0]
    picks = sorted({int(round(i * (len(fr) - 1) / 7)) for i in range(8)} | {int(np.argmin([abs(f["t"] - bite) for f in fr]))})
    out = ROOT / "outputs/grave-robbers-2026-12"
    (out / "frames").mkdir(parents=True, exist_ok=True)
    tiles = []
    for i in picks:
        world = {k: np.array(v).reshape(4, 4) for k, v in fr[i]["parts"].items()}
        for name, o in parts.items():
            o.matrix_world = to_blender(world[name])
        for o, M in held:
            o.matrix_world = to_blender(world["RightHand"] @ M)
        p = out / "frames" / f"dig_{i:03d}.png"
        scene.render.filepath = str(p)
        bpy.ops.render.render(write_still=True)
        img = bpy.data.images.load(str(p))
        a = np.array(img.pixels[:], dtype=np.float32).reshape(img.size[1], img.size[0], 4)
        if abs(fr[i]["t"] - bite) < 1 / 120:
            a[:10, :, :3] = (1.0, 0.35, 0.21)
        tiles.append(a)
    sheet = np.concatenate(tiles, axis=1)
    o = bpy.data.images.new("Strip", sheet.shape[1], sheet.shape[0])
    o.pixels.foreach_set(sheet.ravel())
    o.filepath_raw, o.file_format = str(out / "GraveRobberDigger_Dig-strip.png"), "PNG"
    o.save()
    print("STRIP", o.filepath_raw, "frames", [round(fr[i]["t"], 3) for i in picks])


if __name__ == "__main__":
    main()
