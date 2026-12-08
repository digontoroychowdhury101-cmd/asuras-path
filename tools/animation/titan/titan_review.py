"""Pose-gate renders of the Slumbering Titan's baked clips on his skinned rig (EEVEE, 512 px; a heavy.lock Blender job).

    blender -b work/boss_import/titan/rig/SlumberingTitan_rig.blend --python tools/animation/titan/titan_review.py -- [Clip,...]

Reads work/titan_anim/bake/<Clip>.json (titan_clips.py), sets each bone's basis rotation, and Root's location, at the
review times (start, every contact, the read before each contact, and the end), and writes
work/titan_anim/review/<Clip>_<view>_<t>.png: three-quarter and side views at every time, plus a front view at each
contact. A ground plane sits at his footing (titan_clips.GROUND) so planted feet, knees and fists can be judged. The rig,
its weights and the meshes are not changed or saved.
"""
import json
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Quaternion, Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
ONLY = [c for c in (argv[0].split(",") if argv else []) if c]
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
BAKE = os.path.join(ROOT, "work", "titan_anim", "bake")
OUT = os.path.join(ROOT, "work", "titan_anim", "review")
os.makedirs(OUT, exist_ok=True)
GROUND = -0.90  # titan_clips.GROUND, armature space
READ_BEFORE = 0.2  # seconds before a contact: the held anticipation


def times_for(clip):
    L = clip["length"]
    if clip["loop"]:
        return [round(L * k / 4, 3) for k in range(4)]
    ts = {0.0, L}
    for c in clip["contacts"]:
        ts.update({c, max(0.0, round(c - READ_BEFORE, 3))})
    if not clip["contacts"]:
        ts.update({round(L * 0.25, 3), round(L * 0.5, 3), round(L * 0.75, 3)})
    return sorted(ts)


def stage(arm, meshes):
    sc = bpy.context.scene
    try:
        sc.render.engine = "BLENDER_EEVEE"
    except TypeError:
        sc.render.engine = "BLENDER_EEVEE_NEXT"
    sc.render.resolution_x = sc.render.resolution_y = 512
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value = (0.6, 0.6, 0.62, 1)
    bg.inputs[1].default_value = 0.5
    sc.world = w
    for rot, energy in (((55, 0, 35), 3.2), ((70, 0, -60), 1.2), ((120, 0, 170), 1.6)):
        light = bpy.data.lights.new("sun", "SUN")
        light.energy = energy
        ob = bpy.data.objects.new("LGT_sun", light)
        ob.rotation_euler = [math.radians(a) for a in rot]
        sc.collection.objects.link(ob)
    # the ground: a plane at his footing, in the armature's space
    mesh = bpy.data.meshes.new("ground")
    s = 4.0
    mesh.from_pydata([(-s, -s, GROUND), (s, -s, GROUND), (s, s, GROUND), (-s, s, GROUND)], [], [(0, 1, 2, 3)])
    mat = bpy.data.materials.new("MAT_ground")
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs[0].default_value = (0.42, 0.36, 0.30, 1)
    mesh.materials.append(mat)
    ground = bpy.data.objects.new("SM_review_ground", mesh)
    ground.matrix_world = arm.matrix_world
    sc.collection.objects.link(ground)
    cam = bpy.data.cameras.new("cam")
    cam.type = "ORTHO"
    co = bpy.data.objects.new("CAM_review", cam)
    sc.collection.objects.link(co)
    sc.camera = co
    pts = [m.matrix_world @ Vector(c) for m in meshes for c in m.bound_box]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return sc, co, (lo + hi) / 2, max(hi - lo) * 1.35


FLOOR_STEP = 0.1  # seconds between floor samples
HAND_GROUPS = ("L_Hand", "L_Fingers", "R_Hand", "R_Fingers")


def pose(arm, clip, t):
    f = min(clip["frames"], key=lambda fr: abs(fr["t"] - t))
    for pb in arm.pose.bones:
        pb.rotation_quaternion = Quaternion(f["q"].get(pb.name, (1, 0, 0, 0)))
        pb.location = Vector(f["loc"]) if pb.name == "Root" else Vector((0, 0, 0))
    bpy.context.view_layer.update()


def hand_vertices(meshes):
    """Per mesh, the indices of vertices whose strongest weight is a hand or finger bone."""
    out = {}
    for m in meshes:
        ids = {m.vertex_groups[g].index for g in HAND_GROUPS if g in m.vertex_groups}
        if not ids:
            continue
        picked = []
        for v in m.data.vertices:
            if v.groups:
                top = max(v.groups, key=lambda g: g.weight)
                if top.group in ids:
                    picked.append(v.index)
        out[m.name] = np.array(picked, dtype=np.int64)
    return out


def lowest(arm, meshes, hands):
    """Lowest deformed hand vertex and lowest deformed vertex overall, in the armature's space."""
    dg = bpy.context.evaluated_depsgraph_get()
    inv = arm.matrix_world.inverted()
    hz = az = 9.0
    for m in meshes:
        ev = m.evaluated_get(dg)
        me = ev.to_mesh()
        mw = inv @ ev.matrix_world
        r2 = mw.row[2]
        co = np.empty(len(me.vertices) * 3, dtype=np.float64)
        me.vertices.foreach_get("co", co)
        zs = co.reshape(-1, 3) @ np.array((r2[0], r2[1], r2[2])) + r2[3]
        if len(zs):
            az = min(az, float(zs.min()))
            idx = hands.get(m.name)
            if idx is not None and len(idx):
                hz = min(hz, float(zs[idx].min()))
        ev.to_mesh_clear()
    return hz, az


def shoot(sc, co, cen, full, d, path):
    co.data.ortho_scale = full
    co.location = cen + d * 8
    co.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)


def main():
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    sc, co, cen, full = stage(arm, meshes)
    M = arm.matrix_world.to_3x3()
    q1 = (M @ Vector((0.7, -0.7, 0.25))).normalized()   # his front-left three-quarter
    side = (M @ Vector((-1.0, 0.0, 0.06))).normalized()  # his right side: his front to the right of frame
    front = (M @ Vector((0.05, -1, 0.08))).normalized()
    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
    hands = hand_vertices(meshes)
    floor = {}
    pose(arm, {"frames": [{"t": 0.0, "q": {}, "loc": (0, 0, 0)}]}, 0.0)
    hz, az = lowest(arm, meshes, hands)
    floor["_bind"] = {"hand": {"depth": round(GROUND - hz, 4), "t": 0}, "any": {"depth": round(GROUND - az, 4), "t": 0}}
    print("TITAN_FLOOR %-13s hand %+.3f  any %+.3f  (below ground +)" % ("bind pose", GROUND - hz, GROUND - az))
    n = 0
    for path in sorted(os.listdir(BAKE)):
        name = path[:-5]
        if not path.endswith(".json") or (ONLY and name not in ONLY):
            continue
        clip = json.load(open(os.path.join(BAKE, path)))
        # Floor gate on the skinned mesh: the bake checks joints only, so a fist's knuckles can pass the floor unseen.
        worst = {"hand": (9.0, 0.0), "any": (9.0, 0.0)}
        t = 0.0
        while t <= clip["length"] + 1e-6:
            pose(arm, clip, t)
            hz, az = lowest(arm, meshes, hands)
            if hz < worst["hand"][0]:
                worst["hand"] = (hz, t)
            if az < worst["any"][0]:
                worst["any"] = (az, t)
            t = round(t + FLOOR_STEP, 4)
        floor[name] = {k: {"depth": round(GROUND - z, 4), "t": tt} for k, (z, tt) in worst.items()}
        print("TITAN_FLOOR %-13s hand %+.3f at %.2f  any %+.3f at %.2f  (below ground +)" % (
            name, GROUND - worst["hand"][0], worst["hand"][1], GROUND - worst["any"][0], worst["any"][1]))
        for t in times_for(clip):
            pose(arm, clip, t)
            for view, d in (("q1", q1), ("side", side)):
                shoot(sc, co, cen, full, d, os.path.join(OUT, "%s_%s_%.2f.png" % (name, view, t)))
                n += 1
            if any(abs(t - c) < 1e-6 for c in clip["contacts"]):
                shoot(sc, co, cen, full, front, os.path.join(OUT, "%s_front_%.2f.png" % (name, t)))
                n += 1
    with open(os.path.join(OUT, "floor.json"), "w") as fh:
        json.dump(floor, fh, indent=1)
    print("TITAN_REVIEW: %d renders -> %s" % (n, OUT))


main()
