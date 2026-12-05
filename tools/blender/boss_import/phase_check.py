"""Prove a skinned boss never phases through itself at the poses the game gives it, and that its chunks never part.

    Blender -b RIG.blend --factory-startup --python tools/blender/boss_import/phase_check.py -- OUTDIR

The game moves the Slumbering Titan's bones on each client (BossBones): every mapped bone turns by its CreatureMotion
role's (pitch, yaw, roll) times a weight, about the root's axes at its own joint; a bone with two roles takes both, in
map order. MOTION and angles() below copy src/shared/CreatureBones.luau (colossus) and CreatureMotion.angles; keep them
in step (tools/test_creature_bones.luau holds the Luau side to the same numbers).

For every pose (the walk through one stride at full speed, each attack's pose standing, and each attack on top of the
walk's furthest swings) this checks:
- Phasing: the posed surface is split into body regions (torso and head, each arm, each leg) by skin weight, leaving
  out the joint bands where two regions blend. Every pair of regions is tested for intersecting triangles (BVH overlap).
  A pair already touching in the sculpt's own rest pose is not phasing; any new intersecting pair is, and fails.
- Seams: the chunks share their cut edges. Vertices that sit together at rest must stay together posed; the largest
  gap must stay under SEAM_TOL glTF units.
- Ground: how far any point sinks below the rest pose's lowest point.
- Reach: how far ahead of the root the body reaches, in studs at scale 1 (3.2 studs per unit, root over the pelvis),
  which sizes the fight's standoff (BossBodies.TitanSculpt.Front).
Writes OUTDIR/phase_check.json, renders of each pose (pose_<name>_<view>.png) and a PASS or FAIL line.
"""
import json
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

argv = sys.argv[sys.argv.index("--") + 1:]
OUT = os.path.abspath(argv[0])
os.makedirs(OUT, exist_ok=True)
K, ROOT_Z = 3.2, -0.12          # studs per glTF unit at scale 1; the root's glTF z (over the pelvis)
SEAM_TOL = 1e-4
REGION_MIN = 0.9                # a vertex belongs to a region when that region holds this much of its weight

# src/shared/CreatureBones.luau, colossus(): bone, role, weight (map order)
MOTION = [
    ("L_UpperArm", "LegHL", 0.5), ("L_UpperArm", "Slam", -1), ("L_Forearm", "LegHL", 0.2),
    ("R_UpperArm", "LegHR", 0.5), ("R_UpperArm", "Slam", 1), ("R_Forearm", "LegHR", 0.2),
    ("L_Thigh", "LegHL", 0.7), ("L_Shin", "LegHL", -0.1), ("L_Foot", "LegHL", -0.6),
    ("R_Thigh", "LegHR", 0.7), ("R_Shin", "LegHR", -0.1), ("R_Foot", "LegHR", -0.6),
    ("L_Fingers", "Jaw", -1), ("R_Fingers", "Jaw", -1),
    ("Neck", "Neck", 0.5), ("Head", "Neck", 0.5),
    ("Spine2", "Mane", 0.4), ("Chest", "Mane", 0.4), ("Column", "Mane", 0.6),
]
LEG_PHASE = {"LegFL": 0, "LegHR": 0, "LegFR": math.pi, "LegHL": math.pi}
REGIONS = {
    "torso": ("Hips", "Spine1", "Spine2", "Spine3", "Chest", "Neck", "Head", "Antler", "Column"),
    "L_arm": ("L_UpperArm", "L_Forearm", "L_Hand", "L_Fingers"), "R_arm": ("R_UpperArm", "R_Forearm", "R_Hand", "R_Fingers"),
    "L_leg": ("L_Thigh", "L_Shin", "L_Foot", "L_Toes"), "R_leg": ("R_Thigh", "R_Shin", "R_Foot", "R_Toes"),
}
PAIRS = [("L_arm", "torso"), ("R_arm", "torso"), ("L_arm", "L_leg"), ("L_arm", "R_leg"), ("R_arm", "L_leg"),
         ("R_arm", "R_leg"), ("L_arm", "R_arm"), ("L_leg", "R_leg"), ("L_leg", "torso"), ("R_leg", "torso")]


def angles(role, t, gait, stride, attack):
    """CreatureMotion.angles, radians (pitch, yaw, roll) about the root's axes."""
    if role in LEG_PHASE:
        # CreatureBones.stance, the Titan's planted-foot wave (BossBones uses it for maps with a CreatureBones.Gaits entry;
        # its swing-half knee lift and the hips bob are not posed here)
        u = (gait + LEG_PHASE[role]) % (2 * math.pi)
        sweep = 1 - 2 * u / math.pi if u < math.pi else -math.cos(u - math.pi)
        return sweep * math.radians(28) * stride, 0, 0
    if role == "Neck":
        lunge = math.radians(-12) if attack in ("PerilousGrab", "Breath", "Kneel") else math.radians(-6) if attack else 0
        return math.sin(t * 1.3) * math.radians(3) + lunge, 0, 0
    if role == "Jaw":
        return (math.radians(28) if attack in ("PerilousGrab", "Breath") else math.radians(3) + math.sin(t * 2.1) * math.radians(2)), 0, 0
    if role == "Mane":
        return 0, 0, math.sin(t * 1.7) * math.radians(4)
    if role == "Slam":
        return 0, 0, (math.radians(35) if attack == "Shockwave" else math.radians(20) if attack == "Ritual"
                      else math.radians(10) if attack == "PerilousGrab" else math.sin(t * 0.9) * math.radians(1.5))
    return 0, 0, 0


# Roblox root frame (facing -Z, +X its right) to Blender (the Titan faces -Y, +X its left): b = (-x, z, y)
C = Matrix(((-1, 0, 0), (0, 0, 1), (0, 1, 0)))


def roblox_rot(p, y, r):
    """CFrame.Angles(p, y, r): Z, then Y, then X."""
    return Matrix.Rotation(p, 3, "X") @ Matrix.Rotation(y, 3, "Y") @ Matrix.Rotation(r, 3, "Z")


POSES = []
for k in range(8):
    POSES.append(("walk%d" % k, dict(t=1.2, gait=k * math.pi / 4, stride=1, attack=None)))
for attack in ("Shockwave", "Ritual", "PerilousGrab"):
    POSES.append((attack.lower(), dict(t=1.2, gait=0, stride=0, attack=attack)))
    for k in range(1, 8):
        POSES.append(("%s_walk%d" % (attack.lower(), k), dict(t=1.2, gait=k * math.pi / 4, stride=1, attack=attack)))
POSES.append(("breath", dict(t=2.0, gait=0, stride=0, attack=None)))
POSES.append(("kneel", dict(t=1.2, gait=0, stride=0, attack="Kneel")))  # stance broken: the head bows, the body keeps its height

sc = bpy.context.scene
arm = next(o for o in sc.objects if o.type == "ARMATURE")
chunks = sorted((o for o in sc.objects if o.type == "MESH"), key=lambda o: o.name)
AW = arm.matrix_world.to_3x3()


def apply(spec):
    """Each bone's local rotation is its rest frame's view of the root-axis turn, so turns compose down the chain as
    Bone.Transform does in Roblox."""
    for pb in arm.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    if spec is not None:
        acc = {}
        for bone, role, wgt in MOTION:
            p, y, r = angles(role, spec["t"], spec["gait"], spec["stride"], spec["attack"])
            a = roblox_rot(p * wgt, y * wgt, r * wgt)
            acc[bone] = acc[bone] @ a if bone in acc else a
        for bone, a in acc.items():
            rest = AW @ arm.data.bones[bone].matrix_local.to_3x3()  # the bone's rest axes in the world (root) frame
            pb = arm.pose.bones[bone]
            pb.rotation_mode = "QUATERNION"
            pb.rotation_quaternion = (rest.inverted() @ (C @ a @ C.inverted()) @ rest).to_quaternion()
    bpy.context.view_layer.update()


names = [b.name for b in arm.data.bones]
info, allpos = [], []
for o in chunks:
    me = o.data
    n = len(me.vertices)
    W = np.zeros((n, len(names)))
    gidx = {g.index: names.index(g.name) for g in o.vertex_groups if g.name in names}
    for v in me.vertices:
        for g in v.groups:
            if g.group in gidx:
                W[v.index, gidx[g.group]] = g.weight
    W /= np.maximum(W.sum(1, keepdims=True), 1e-9)
    reg = np.full(n, -1)
    for ri, bones in enumerate(REGIONS.values()):
        reg[W[:, [names.index(b) for b in bones]].sum(1) >= REGION_MIN] = ri
    me.calc_loop_triangles()
    tri = np.empty(len(me.loop_triangles) * 3, int)
    me.loop_triangles.foreach_get("vertices", tri)
    info.append((o, reg, tri.reshape(-1, 3)))
    co = np.empty(n * 3)
    me.vertices.foreach_get("co", co)
    mw = np.array(o.matrix_world)
    allpos.append((mw[:3, :3] @ co.reshape(-1, 3).T).T + mw[:3, 3])
key = np.round(np.concatenate(allpos) * 1e5).astype(np.int64)
_, inv, cnt = np.unique(key, axis=0, return_inverse=True, return_counts=True)
inv = inv.ravel()
seam_rows = np.nonzero(cnt[inv] > 1)[0]
seam_groups = inv[seam_rows]
print("SEAMS %d vertices shared between chunks" % len(seam_rows))


def posed():
    dg = bpy.context.evaluated_depsgraph_get()
    out = []
    for o, _, _ in info:
        ev = o.evaluated_get(dg)
        me = ev.to_mesh()
        co = np.empty(len(me.vertices) * 3)
        me.vertices.foreach_get("co", co)
        mw = np.array(ev.matrix_world)
        out.append((mw[:3, :3] @ co.reshape(-1, 3).T).T + mw[:3, 3])
        ev.to_mesh_clear()
    return out


def trees_of(P):
    verts, tris, base = {r: [] for r in REGIONS}, {r: [] for r in REGIONS}, {r: 0 for r in REGIONS}
    for (o, reg, tri), pos in zip(info, P):
        for ri, rname in enumerate(REGIONS):
            keep = (reg[tri] == ri).all(1)
            if not keep.any():
                continue
            used = np.unique(tri[keep])
            remap = np.full(len(pos), -1)
            remap[used] = np.arange(len(used)) + base[rname]
            verts[rname].append(pos[used])
            tris[rname].append(remap[tri[keep]])
            base[rname] += len(used)
    return {r: BVHTree.FromPolygons(np.concatenate(verts[r]).tolist(), np.concatenate(tris[r]).tolist(), all_triangles=True)
            for r in REGIONS if verts[r]}


def measure(P):
    trees = trees_of(P)
    hits = {"%s|%s" % pr: set(trees[pr[0]].overlap(trees[pr[1]])) for pr in PAIRS if pr[0] in trees and pr[1] in trees}
    flat = np.concatenate(P)
    gap = 0.0
    if len(seam_rows):
        order = np.argsort(seam_groups, kind="stable")
        g, pts = seam_groups[order], flat[seam_rows][order]
        first = np.r_[0, np.nonzero(np.diff(g))[0] + 1]
        ref = np.repeat(pts[first], np.diff(np.r_[first, len(g)]), axis=0)
        gap = float(np.linalg.norm(pts - ref, axis=1).max())
    front = float(((-flat[:, 1]) - ROOT_Z).max() * K)  # Blender -Y is the face (glTF +z)
    low = int(np.argmin(flat[:, 2]))
    owner = int(np.searchsorted(np.cumsum([len(p) for p in P]), low, side="right"))
    lo_reg = info[owner][1][low - (sum(len(p) for p in P[:owner]))]
    return hits, gap, float(flat[low, 2]), front, (list(REGIONS) + ["joint"])[lo_reg]


apply(None)
rest_hits, rest_gap, rest_z, rest_front, _ = measure(posed())
print("REST front %.2f studs, seam gap %.2g, touching pairs %s" % (rest_front, rest_gap, {k: len(v) for k, v in rest_hits.items() if v}))

try:
    sc.render.engine = "BLENDER_EEVEE"
except TypeError:
    sc.render.engine = "BLENDER_EEVEE_NEXT"
sc.render.resolution_x = sc.render.resolution_y = 560
world = bpy.data.worlds.new("w")
world.use_nodes = True
bg = next(nd for nd in world.node_tree.nodes if nd.type == "BACKGROUND")
bg.inputs[0].default_value = (0.5, 0.5, 0.53, 1)
sc.world = world
for rot, energy in (((50, 0, 30), 3.2), ((115, 0, 165), 1.6)):
    sun = bpy.data.objects.new("LGT_sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = energy
    sun.rotation_euler = [math.radians(a) for a in rot]
    sc.collection.objects.link(sun)
cam = bpy.data.objects.new("CAM_sweep", bpy.data.cameras.new("cam"))
cam.data.type, cam.data.ortho_scale = "ORTHO", 2.3
sc.collection.objects.link(cam)
sc.camera = cam
VIEWS = {"q1": (0.7, -0.7, 0.25), "side": (1, 0, 0.05), "front": (0, -1, 0.05)}

report, failures = [], 0
for name, spec in POSES:
    apply(spec)
    hits, gap, zmin, front, lowest = measure(posed())
    bad = {k: len(v - rest_hits.get(k, set())) for k, v in hits.items()}
    bad = {k: c for k, c in bad.items() if c}
    ok = not bad and gap < SEAM_TOL
    failures += not ok
    report.append({"pose": name, **spec, "new_intersections": bad, "seam_gap": gap,
                   "sink_below_rest": max(0.0, rest_z - zmin), "lowest_region": lowest, "front_studs": round(front, 3), "pass": ok})
    print("POSE %-20s %s new=%s gap=%.2g sink=%.4f (%s) front=%.2f" % (name, "PASS" if ok else "FAIL", bad, gap, max(0.0, rest_z - zmin), lowest, front))
    for view, d in VIEWS.items():
        dv = Vector(d).normalized()
        cam.location = dv * 6
        cam.rotation_euler = (-dv).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(OUT, "pose_%s_%s.png" % (name, view))
        bpy.ops.render.render(write_still=True)
summary = {"rest_touching": {k: len(v) for k, v in rest_hits.items()}, "rest_front_studs": round(rest_front, 3),
           "max_front_studs": max(r["front_studs"] for r in report), "max_seam_gap": max(r["seam_gap"] for r in report),
           "poses": report, "failures": failures}
json.dump(summary, open(os.path.join(OUT, "phase_check.json"), "w"), indent=1)
print("%s phase check: %d poses, %d failing, max seam gap %.2g, max front %.2f studs (rest %.2f)" %
      ("PASS" if failures == 0 else "FAIL", len(report), failures, summary["max_seam_gap"], summary["max_front_studs"], rest_front))
