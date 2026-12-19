"""Skarn jaw range proof (19 Dec): blender -b RIG.blend --python range_render.py -- OUTDIR TAG [ANGLES]
Renders the head at the Jaw angles (deg, +X opens; default 0,10,20,30,40) from side, front, below, three-quarter and a
roar close-up, beside a stretch check: per angle, the worst edge-length ratio against rest over the head's faces (a torn
or stretched face reads > 2). Writes <TAG>_<angle>_<view>.png and <TAG>_range.json."""
import json, math, os, sys
import bpy
import numpy as np
from mathutils import Vector
a = sys.argv[sys.argv.index("--") + 1:]
OUT, TAG = os.path.abspath(a[0]), a[1]
ANG = [float(x) for x in (a[2] if len(a) > 2 else "0,10,20,30,40").split(",")]
os.makedirs(OUT, exist_ok=True)
sc = bpy.context.scene
arm = next(o for o in sc.objects if o.type == "ARMATURE")
cam = sc.camera or next(o for o in sc.objects if o.type == "CAMERA")
sc.render.resolution_x = sc.render.resolution_y = 900
pb = arm.pose.bones["Jaw"]; pb.rotation_mode = "XYZ"
hd = arm.matrix_world @ arm.data.bones["Head"].head_local
jt = arm.matrix_world @ arm.data.bones["Jaw"].tail_local
c = (hd + jt) / 2
views = [("side", Vector((1, -0.15, 0.05)), 0.42), ("front", Vector((0.05, -1, 0.1)), 0.42),
         ("below", Vector((0.15, -0.35, -1)), 0.42), ("q1", Vector((0.75, -0.65, 0.2)), 0.42),
         ("roar", Vector((0.55, -0.8, 0.25)), 0.26)]
chunks = [o for o in sc.objects if o.type == "MESH"]
def edges_len():
    dg = bpy.context.evaluated_depsgraph_get(); out = []
    for o in chunks:
        e = o.evaluated_get(dg); me = e.to_mesh()
        co = np.array([(o.matrix_world @ v.co)[:] for v in me.vertices])
        ed = np.array([ed.vertices[:] for ed in me.edges])
        near = np.linalg.norm(co[ed[:, 0]] - np.array(c[:]), axis=1) < 0.35
        out.append((co[ed[near, 0]] - co[ed[near, 1]]))
        e.to_mesh_clear()
    return np.linalg.norm(np.concatenate(out), axis=1)
rep = {}
L0 = None
for ang in ANG:
    pb.rotation_euler = (math.radians(ang), 0, 0)
    bpy.context.view_layer.update()
    L = edges_len()
    if L0 is None:
        L0 = np.maximum(L, 1e-6)
    r = L / L0
    rep[str(ang)] = {"max_ratio": float(r.max()), "over2": int((r > 2).sum()), "over1_5": int((r > 1.5).sum())}
    for name, d, sc_ in views:
        d = d.normalized()
        cam.data.type = "ORTHO"; cam.data.ortho_scale = sc_
        cam.location = c + d * 4
        cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(OUT, "%s_%02d_%s.png" % (TAG, int(ang), name))
        bpy.ops.render.render(write_still=True)
    print("RANGE", TAG, ang, rep[str(ang)])
pb.rotation_euler = (0, 0, 0)
json.dump(rep, open(os.path.join(OUT, "%s_range.json" % TAG), "w"), indent=1)
