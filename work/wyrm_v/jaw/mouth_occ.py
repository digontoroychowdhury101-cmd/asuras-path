"""Skarn's mouth interior, step 1 (19 Dec): occlusion of the mouth's surface at rest, for a throat that falls to dark.
    blender -b RIG.blend --python mouth_occ.py -- OUT.json
For every vertex near the mouth plane (the cavity, lips, gums and teeth) casts 64 rays over its normal's hemisphere,
0.25 glTF units long, against the whole body; occ = the share that hit. Writes the mouth's triangles with their UVs and
per-corner occ (mouth_dark.py paints the diffuse from it)."""
import json, math, sys
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
OUT = sys.argv[sys.argv.index("--") + 1]
sc = bpy.context.scene
arm = next(o for o in sc.objects if o.type == "ARMATURE")
def bone_g(name, end):  # bone point in glTF axes, as skeleton.json writes them
    p = arm.matrix_world @ getattr(arm.data.bones[name], end + "_local")
    return np.array([p.x, p.z, -p.y])
hinge = bone_g("Jaw", "head")
mouth = hinge + np.array([0.0, -0.07, 0.155])          # skeleton.json's Jaw "mouth" point less its hinge
f = (mouth - hinge) / np.linalg.norm(mouth - hinge); lat = np.array([1.0, 0, 0]); up = np.cross(lat, f)
if up[1] < 0: up = -up
dg = bpy.context.evaluated_depsgraph_get()
V, Fc, UVs, owner = [], [], [], []
for o in sorted([o for o in sc.objects if o.type == "MESH"], key=lambda o: o.name):
    me = o.evaluated_get(dg).to_mesh()
    base = len(V)
    V += [(o.matrix_world @ v.co)[:] for v in me.vertices]
    uv = me.uv_layers.active.data
    me.calc_loop_triangles()
    for t in me.loop_triangles:
        Fc.append([base + i for i in t.vertices]); UVs.append([uv[l].uv[:] for l in t.loops])
    o.evaluated_get(dg).to_mesh_clear()
V = np.array(V); Fc = np.array(Fc); UVs = np.array(UVs)
bvh = BVHTree.FromPolygons([tuple(x) for x in V], [tuple(x) for x in Fc], epsilon=0.0)
g = np.stack([V[:, 0], V[:, 2], -V[:, 1]], 1); rel = g - hinge
along, above, side = rel @ f, rel @ up, rel @ lat
zone = (along > -0.06) & (along < 0.24) & (np.abs(side) < 0.1) & (above > -0.09) & (above < 0.06)
tri_zone = zone[Fc].any(1)
# vertex normals from the triangles (area-weighted)
fn = np.cross(V[Fc[:, 1]] - V[Fc[:, 0]], V[Fc[:, 2]] - V[Fc[:, 0]])
vn = np.zeros_like(V)
for k in range(3): np.add.at(vn, Fc[:, k], fn)
vn /= np.maximum(np.linalg.norm(vn, axis=1, keepdims=True), 1e-12)
rng = np.random.default_rng(7); N = 64
u1, u2 = rng.random(N), rng.random(N)
hemi = np.stack([np.sqrt(u1) * np.cos(2 * math.pi * u2), np.sqrt(u1) * np.sin(2 * math.pi * u2), np.sqrt(1 - u1)], 1)
occ = np.zeros(len(V)); idx = np.unique(Fc[tri_zone])
for i in idx:
    n = vn[i]; a = np.array([1.0, 0, 0]) if abs(n[0]) < 0.9 else np.array([0, 1.0, 0])
    t1 = np.cross(n, a); t1 /= np.linalg.norm(t1); t2 = np.cross(n, t1)
    p = Vector(V[i] + n * 2e-4); hits = 0
    for h in hemi:
        d = t1 * h[0] + t2 * h[1] + n * h[2]
        if bvh.ray_cast(p, Vector(d), 0.25)[0] is not None: hits += 1
    occ[i] = hits / N
T = np.nonzero(tri_zone)[0]
json.dump({"tris": [{"uv": UVs[t].tolist(), "occ": occ[Fc[t]].tolist()} for t in T]}, open(OUT, "w"))
print("OCC verts %d tris %d mean %.3f >0.8 %d" % (len(idx), len(T), occ[idx].mean(), int((occ[idx] > 0.8).sum())))
