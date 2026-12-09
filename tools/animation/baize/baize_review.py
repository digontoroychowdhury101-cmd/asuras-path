"""Pose-gate renders and the skinned floor gate for Venerable Baize's baked clips (EEVEE, 400 px; a heavy.lock job).

    blender -b work/boss_import/baize_p1/rig/VenerableBaizeP1_rig.blend --python tools/animation/baize/baize_review.py -- 1 [Clip,...]
    blender -b work/boss_import/baize_p2/rig/VenerableBaizeP2_rig.blend --python tools/animation/baize/baize_review.py -- 2

Reads work/baize_anim/bake_p<n>/<Clip>.json (baize_clips.py), sets each bone's basis rotation and Root's location at
the review times (quarter points of a loop; start, each contact, the read before it, and the end of a one-shot), and
writes work/baize_anim/review_p<n>/<Clip>_<view>_<t>.png: three-quarter and side views. The floor gate walks every clip
at 0.1 s on the skinned mesh: the bake checks joints only, so a paw pad, the jaw or the belly could pass the ground
unseen. Frames inside a clip's airborne window (the pounce) are skipped. The rig and meshes are not changed or saved.
"""
import json
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Quaternion, Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PHASE = int(argv[0]) if argv else 1
ONLY = [c for c in (argv[1].split(",") if len(argv) > 1 else []) if c]
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
BAKE = os.path.join(ROOT, "work", "baize_anim", "bake_p%d" % PHASE)
OUT = os.path.join(ROOT, "work", "baize_anim", "review_p%d" % PHASE)
os.makedirs(OUT, exist_ok=True)
READ_BEFORE = 0.2
FLOOR_STEP = 0.1
AIRBORNE = {"MeteorPounce": (0.22, 2.05)}  # baize_clips.meteor_pounce_spec


def times_for(clip):
    L = clip["length"]
    if clip["loop"]:
        return [round(L * k / 4, 3) for k in range(4)]
    ts = {0.0, L}
    for c in clip["contacts"]:
        ts.update({c, max(0.0, round(c - READ_BEFORE, 3))})
    if not clip["contacts"] or L > 2.4:
        ts.update({round(L * 0.25, 3), round(L * 0.5, 3)})
    return sorted(ts)


def stage(arm, meshes, ground):
    sc = bpy.context.scene
    try:
        sc.render.engine = "BLENDER_EEVEE"
    except TypeError:
        sc.render.engine = "BLENDER_EEVEE_NEXT"
    sc.render.resolution_x = sc.render.resolution_y = 400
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
    mesh = bpy.data.meshes.new("ground")
    s = 3.0
    mesh.from_pydata([(-s, -s, ground), (s, -s, ground), (s, s, ground), (-s, s, ground)], [], [(0, 1, 2, 3)])
    mat = bpy.data.materials.new("MAT_ground")
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs[0].default_value = (0.42, 0.36, 0.30, 1)
    mesh.materials.append(mat)
    plane = bpy.data.objects.new("SM_review_ground", mesh)
    plane.matrix_world = arm.matrix_world
    sc.collection.objects.link(plane)
    cam = bpy.data.cameras.new("cam")
    cam.type = "ORTHO"
    co = bpy.data.objects.new("CAM_review", cam)
    sc.collection.objects.link(co)
    sc.camera = co
    pts = [m.matrix_world @ Vector(c) for m in meshes for c in m.bound_box]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return sc, co, (lo + hi) / 2, max(hi - lo) * 1.3


def pose(arm, clip, t):
    f = min(clip["frames"], key=lambda fr: abs(fr["t"] - t))
    for pb in arm.pose.bones:
        pb.rotation_quaternion = Quaternion(f["q"].get(pb.name, (1, 0, 0, 0)))
        pb.location = Vector(f["loc"]) if pb.name == "Root" else Vector((0, 0, 0))
    bpy.context.view_layer.update()


def lowest(arm, meshes):
    """Lowest deformed vertex in the armature's space, and the bone that weights it most (which part goes through)."""
    dg = bpy.context.evaluated_depsgraph_get()
    inv = arm.matrix_world.inverted()
    az, part = 9.0, "-"
    for m in meshes:
        ev = m.evaluated_get(dg)
        me = ev.to_mesh()
        mw = inv @ ev.matrix_world
        r2 = mw.row[2]
        co = np.empty(len(me.vertices) * 3, dtype=np.float64)
        me.vertices.foreach_get("co", co)
        zs = co.reshape(-1, 3) @ np.array((r2[0], r2[1], r2[2])) + r2[3]
        if len(zs) and float(zs.min()) < az:
            az = float(zs.min())
            v = m.data.vertices[int(zs.argmin())]
            if v.groups:
                part = m.vertex_groups[max(v.groups, key=lambda g: g.weight).group].name
        ev.to_mesh_clear()
    return az, part


def shoot(sc, co, cen, full, d, path):
    co.data.ortho_scale = full
    co.location = cen + d * 8
    co.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)


def main():
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    ground = arm.data.bones["Root"].head_local.z
    sc, co, cen, full = stage(arm, meshes, ground)
    M = arm.matrix_world.to_3x3()
    q1 = (M @ Vector((0.7, -0.7, 0.3))).normalized()   # its front-left three-quarter
    side = (M @ Vector((-1.0, 0.0, 0.08))).normalized()  # its right side: its front to the right of frame
    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
    pose(arm, {"frames": [{"t": 0.0, "q": {}, "loc": (0, 0, 0)}]}, 0.0)
    bind = ground - lowest(arm, meshes)[0]
    floor = {"_bind": round(bind, 4)}
    print("BAIZE_FLOOR %-13s any %+.3f  (below ground +)" % ("bind pose", bind))
    n = 0
    for path in sorted(os.listdir(BAKE)):
        name = path[:-5]
        if not path.endswith(".json") or (ONLY and name not in ONLY):
            continue
        clip = json.load(open(os.path.join(BAKE, path)))
        air = AIRBORNE.get(name)
        worst, at, part = 9.0, 0.0, "-"
        t = 0.0
        while t <= clip["length"] + 1e-6:
            if not (air and air[0] < t < air[1]):
                pose(arm, clip, t)
                z, p = lowest(arm, meshes)
                if z < worst:
                    worst, at, part = z, t, p
            t = round(t + FLOOR_STEP, 4)
        floor[name] = {"depth": round(ground - worst, 4), "t": at, "part": part}
        print("BAIZE_FLOOR %-13s any %+.3f at %.2f %s  (below ground +)" % (name, ground - worst, at, part))
        for t in times_for(clip):
            pose(arm, clip, t)
            for view, d in (("q1", q1), ("side", side)):
                shoot(sc, co, cen, full, d, os.path.join(OUT, "%s_%s_%.2f.png" % (name, view, t)))
                n += 1
    with open(os.path.join(OUT, "floor.json"), "w") as fh:
        json.dump(floor, fh, indent=1)
    print("BAIZE_REVIEW: %d renders -> %s" % (n, OUT))


main()
