"""Read-only: dump Hester P2's skin for the pass 5b edge-stretch proof (Wu 70951281, 20 Dec; a heavy.lock Blender job).

    blender -b <rig blend> --python skin_dump.py -- <out.npz> [<bake dir>,...]

Writes, per armature-deformed mesh: world rest positions, edges, triangles and the bone weights (vertex, bone, weight).
With bake dirs, also every frame's per-bone deform matrix in world space (pose @ rest^-1), for each clip JSON in them, and
one check frame: Blender's own evaluated positions of the mesh with the most vertices, so the numpy skinning can be
compared against the real modifier. Nothing is saved to the blend."""
import glob
import json
import os
import sys

import bpy
import numpy as np
from mathutils import Quaternion, Vector

argv = sys.argv[sys.argv.index("--") + 1:]
OUT, BAKES = argv[0], argv[1:]
arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
meshes = sorted((o for o in bpy.data.objects if o.type == "MESH" and not o.hide_render
                 and any(m.type == "ARMATURE" and m.object == arm for m in o.modifiers)), key=lambda o: o.name)
bones = [b.name for b in arm.data.bones]
bix = {n: i for i, n in enumerate(bones)}
out = {"bones": np.array(bones), "meshes": np.array([o.name for o in meshes])}
for k, o in enumerate(meshes):
    me, mw = o.data, o.matrix_world
    co = np.empty(len(me.vertices) * 3, np.float32)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3) @ np.array(mw.to_3x3()).T + np.array(mw.translation)
    ed = np.empty(len(me.edges) * 2, np.int32)
    me.edges.foreach_get("vertices", ed)
    me.calc_loop_triangles()
    tri = np.empty(len(me.loop_triangles) * 3, np.int32)
    me.loop_triangles.foreach_get("vertices", tri)
    gb = {g.index: bix.get(g.name, -1) for g in o.vertex_groups}
    vi, bi, ww = [], [], []
    for v in me.vertices:
        for g in v.groups:
            if g.weight > 1e-6 and gb.get(g.group, -1) >= 0:
                vi.append(v.index); bi.append(gb[g.group]); ww.append(g.weight)
    out["co%d" % k], out["ed%d" % k], out["tri%d" % k] = co, ed.reshape(-1, 2), tri.reshape(-1, 3)
    out["wv%d" % k], out["wb%d" % k], out["ww%d" % k] = np.array(vi, np.int32), np.array(bi, np.int16), np.array(ww, np.float32)


def pose(fr):
    for pb in arm.pose.bones:
        pb.rotation_quaternion = Quaternion(fr["q"].get(pb.name, (1, 0, 0, 0)))
        pb.location = Vector(fr["p"]) if pb.name == "Root" and "p" in fr else Vector(fr.get("pp", {}).get(pb.name, (0, 0, 0)))
    bpy.context.view_layer.update()


if BAKES:
    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
    amw = arm.matrix_world
    rest_inv = [(amw @ arm.data.bones[n].matrix_local).inverted() for n in bones]
    mats, names, src = [], [], []
    for d in BAKES:
        for f in sorted(glob.glob(os.path.join(d, "*.json"))):
            clip = json.load(open(f))
            tag = os.path.basename(os.path.dirname(os.path.dirname(f))) + "/" + os.path.basename(f)[:-5]
            for fr in clip["frames"]:
                pose(fr)
                mats.append([np.array((amw @ arm.pose.bones[n].matrix) @ rest_inv[i]) for i, n in enumerate(bones)])
                names.append("%s@%.4f" % (tag, fr["t"]))
                src.append((f, fr))
    out["mats"], out["frames"] = np.array(mats, np.float32), np.array(names)
    mid = len(names) // 2                     # check frame: Blender's own deform of the biggest mesh
    pose(src[mid][1])
    k = max(range(len(meshes)), key=lambda i: len(meshes[i].data.vertices))
    ev = meshes[k].evaluated_get(bpy.context.evaluated_depsgraph_get())
    em = ev.to_mesh()
    c = np.empty(len(em.vertices) * 3, np.float32)
    em.vertices.foreach_get("co", c)
    mw = meshes[k].matrix_world
    out["check_mesh"], out["check_frame"] = np.array(k), np.array(mid)
    out["check_co"] = c.reshape(-1, 3) @ np.array(mw.to_3x3()).T + np.array(mw.translation)
    ev.to_mesh_clear()
np.savez_compressed(OUT, **out)
print("DUMP %s: %d meshes, %d bones, %d frames" % (OUT, len(meshes), len(bones), len(out.get("frames", []))))
