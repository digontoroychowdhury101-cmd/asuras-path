"""Review renders of Sovereign Wu's baked clips on her rigged sculpt (EEVEE, 512 px; a heavy.lock Blender job).

    blender -b work/boss_import/wu/rig_p1/SovereignWuPhase1_rig.blend --python tools/animation/wu/wu_review.py -- 1 [Clip,...]

Reads work/wu_anim/bake/p<phase>/<Clip>.json (wu_clips.py), sets each bone's basis rotation at the review times below, and
writes work/wu_anim/review/p<phase>/<Clip>_<view>_<t>.png: a three-quarter view at every time and a front view at each
contact. wu_sheet.py lays them out as one sheet per clip. The rig, its weights and the meshes are not changed or saved."""
import json
import math
import os
import sys

import bpy
from mathutils import Quaternion, Vector

argv = sys.argv[sys.argv.index("--") + 1:]
PHASE = int(argv[0])
ONLY = [c for c in (argv[1].split(",") if len(argv) > 1 else []) if c]
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
BAKE = os.path.join(ROOT, "work", "wu_anim", "bake", "p%d" % PHASE)
OUT = os.path.join(ROOT, "work", "wu_anim", "review", "p%d" % PHASE)
os.makedirs(OUT, exist_ok=True)
TIMES = {
    "Idle": [0.0, 1.0, 2.0, 3.0],
    "Strike": [0.0, 0.32, 0.5, 0.68, 1.0],
    "SoulSpears": [0.0, 0.9, 1.12, 1.25, 1.45, 2.0],
    "StarlessSingularity": [0.0, 1.0, 1.55, 1.8, 2.2],
    "BloodflameRitual": [1.2, 2.36, 2.5, 2.75, 3.2],
    "Transform": [0.5, 1.2, 1.44, 1.54] if PHASE == 1 else [0.0, 0.36, 0.8, 1.26],  # the P2 clip starts at the reveal
    # travel and the blink (10 Dec): each also gets a side view, where her lean and the trailing hem read
    "WalkForward": [0.0, 0.4, 0.75, 1.1], "RunForward": [0.0, 0.25, 0.5, 0.75],  # one drive beat (11 Dec)
    "WalkBackward": [0.0, 0.375, 0.75],
    "StrafeLeft": [0.0, 0.375, 0.75], "StrafeRight": [0.0, 0.375, 0.75], "TurnLeft": [0.0, 0.3, 0.6],  # a quarter beat apart (11 Dec)
    "TurnRight": [0.0, 0.6],
    "GuardLoop": [0.0, 0.5, 1.0], "GuardHit": [0.0, 0.08, 0.4],
    "Takeoff": [0.0, 0.2, 0.36, 0.55], "Land": [0.0, 0.18, 0.5, 0.9],
    "TeleportGather": [0.0, 0.2, 0.5], "TeleportArrive": [0.0, 0.25, 0.5, 1.0],
    "HitLightFront": [0.07, 0.2], "HitLightBack": [0.07, 0.2], "HitLightLeft": [0.07, 0.2, 0.4], "PostureBreak": [0.12, 0.5, 1.0],
    "DeathblowVictim": [0.36, 1.4, 2.2], "Death": [0.0, 0.12, 0.6, 1.0, 1.4, 1.85, 2.35]  # (11 Dec)
}
SIDE = {"WalkForward", "RunForward", "WalkBackward", "Takeoff", "Land", "TeleportGather", "TeleportArrive", "GuardHit",
        "HitLightFront", "HitLightLeft", "PostureBreak", "DeathblowVictim", "Death"}


def stage(meshes):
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
    cam = bpy.data.cameras.new("cam")
    cam.type = "ORTHO"
    co = bpy.data.objects.new("CAM_review", cam)
    sc.collection.objects.link(co)
    sc.camera = co
    pts = [m.matrix_world @ Vector(c) for m in meshes for c in m.bound_box]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return sc, co, (lo + hi) / 2, max(hi - lo) * 1.25


def shoot(sc, co, cen, full, d, path):
    co.data.ortho_scale = full
    co.location = cen + d * 6
    co.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)


def main():
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    sc, co, cen, full = stage(meshes)
    q1 = Vector((0.7, -0.7, 0.2)).normalized()
    front = Vector((0.05, -1, 0.08)).normalized()
    side = Vector((1, -0.02, 0.06)).normalized()  # from her left: her front faces -Y, to the right of the frame
    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
    n = 0
    for name, times in TIMES.items():
        if ONLY and name not in ONLY:
            continue
        path = os.path.join(BAKE, name + ".json")
        if not os.path.exists(path):
            continue
        clip = json.load(open(path))
        for t in times:
            f = min(clip["frames"], key=lambda fr: abs(fr["t"] - t))
            for pb in arm.pose.bones:
                pb.rotation_quaternion = Quaternion(f["q"].get(pb.name, (1, 0, 0, 0)))
                # her root's rise and drift (wu_clips.py spec["root"]): the bake holds it in the Root bone's rest axes
                pb.location = Vector(f["p"]) if pb.name == "Root" and "p" in f else Vector((0, 0, 0))
            bpy.context.view_layer.update()
            shoot(sc, co, cen, full, q1, os.path.join(OUT, "%s_q1_%.2f.png" % (name, t)))
            n += 1
            if name in SIDE:
                shoot(sc, co, cen, full, side, os.path.join(OUT, "%s_side_%.2f.png" % (name, t)))
                n += 1
            if any(abs(t - c) < 1e-6 for c in clip["contacts"]):
                shoot(sc, co, cen, full, front, os.path.join(OUT, "%s_front_%.2f.png" % (name, t)))
                n += 1
    print("WU_REVIEW phase %d: %d renders -> %s" % (PHASE, n, OUT))


main()
