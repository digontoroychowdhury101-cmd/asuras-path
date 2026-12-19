"""Skarn jaw cut, step 0 (19 Dec): read the rig blend's mouth before cutting. Headless, under heavy.lock:
    blender -b work/boss_import/wyrm/rig/AzureWyrm_rig.blend --python work/wyrm_v/jaw/jaw_inspect.py -- OUTDIR
Prints per-chunk Jaw counts, the open boundary loops of the welded body, and renders the head coloured by Jaw weight
(red = jaw, blue = skull, mixed = the soften band) at rest and at 30 deg open, side / front / below / three-quarter."""
import math, os, sys, json
import bpy
import numpy as np
from mathutils import Vector

OUT = os.path.abspath(sys.argv[sys.argv.index("--") + 1]); os.makedirs(OUT, exist_ok=True)
sc = bpy.context.scene
arm = next(o for o in sc.objects if o.type == "ARMATURE")
chunks = sorted([o for o in sc.objects if o.type == "MESH"], key=lambda o: o.name)
report = {"chunks": [], "loops": []}

# 1. per chunk: tris and Jaw-led vertices
for o in chunks:
    g = o.vertex_groups.get("Jaw")
    n = 0
    if g:
        for v in o.data.vertices:
            for e in v.groups:
                if e.group == g.index and e.weight > 0.5: n += 1
    report["chunks"].append({"name": o.name, "tris": sum(len(p.vertices) - 2 for p in o.data.polygons), "jaw_led": n})

# 2. open boundaries of the whole body, welded by position (chunk cuts and UV seams are not holes)
P, F = [], []
for o in chunks:
    base = len(P)
    P += [tuple(round(c, 5) for c in (o.matrix_world @ v.co)) for v in o.data.vertices]
    F += [[base + i for i in p.vertices] for p in o.data.polygons]
key = {}
idx = np.array([key.setdefault(p, len(key)) for p in P])
pos = np.array(list(key.keys()))
count = {}
for f in F:
    w = [idx[i] for i in f]
    for a, b in zip(w, w[1:] + w[:1]):
        if a == b: continue
        e = (min(a, b), max(a, b)); count[e] = count.get(e, 0) + 1
bnd = [e for e, c in count.items() if c == 1]
adj = {}
for a, b in bnd:
    adj.setdefault(a, []).append(b); adj.setdefault(b, []).append(a)
seen = set()
bones = {b.name: (arm.matrix_world @ b.head_local, arm.matrix_world @ b.tail_local) for b in arm.data.bones}
def nearest_bone(p):
    p = Vector(p); best = None
    for n, (h, t) in bones.items():
        d = t - h; u = max(0.0, min(1.0, (p - h).dot(d) / max(d.length_squared, 1e-9)))
        dist = (h + d * u - p).length
        if best is None or dist < best[1]: best = (n, dist)
    return best[0]
for s in adj:
    if s in seen: continue
    comp, stack = [], [s]
    while stack:
        u = stack.pop()
        if u in seen: continue
        seen.add(u); comp.append(u); stack += adj[u]
    c = pos[comp].mean(0)
    report["loops"].append({"verts": len(comp), "centre": [round(x, 3) for x in c], "near": nearest_bone(c),
                            "span": round(float(np.ptp(pos[comp], 0).max()), 3)})
report["loops"].sort(key=lambda l: -l["verts"])
report["boundary_edges"], report["welded_verts"] = len(bnd), len(pos)
report["nonmanifold_edges"] = sum(1 for c in count.values() if c > 2)
print("CHUNKS", json.dumps(report["chunks"]))
print("BOUNDARY edges %d in %d loops, non-manifold edges %d" % (len(bnd), len(report["loops"]), report["nonmanifold_edges"]))
for l in report["loops"][:40]: print("LOOP", json.dumps(l))
json.dump(report, open(os.path.join(OUT, "inspect.json"), "w"), indent=1)

# 3. renders coloured by Jaw weight
for o in chunks:
    me = o.data
    g = o.vertex_groups.get("Jaw")
    col = me.color_attributes.new("jawcol", "FLOAT_COLOR", "POINT")
    for v in me.vertices:
        w = 0.0
        if g:
            for e in v.groups:
                if e.group == g.index: w = e.weight
        col.data[v.index].color = (0.15 + 0.85 * w, 0.2 * (1 - abs(2 * w - 1)), 0.15 + 0.85 * (1 - w), 1)
sc.render.engine = "BLENDER_WORKBENCH"
sc.display.shading.light = "STUDIO"; sc.display.shading.color_type = "VERTEX"
sc.display.shading.show_cavity = True
sc.render.resolution_x = sc.render.resolution_y = 768
cam = bpy.data.objects.new("CAM_jaw", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
cam.data.type = "ORTHO"
jawb = arm.data.bones["Jaw"]
hinge = arm.matrix_world @ jawb.head_local; chin = arm.matrix_world @ jawb.tail_local
centre = (hinge + chin) / 2
span = (chin - hinge).length * 2.6
fwd = (chin - hinge).normalized(); fwd.z = 0; fwd.normalize()
side = fwd.cross(Vector((0, 0, 1))).normalized()
views = {"side": side, "front": fwd, "below": Vector((0, 0, -1)) + fwd * 0.3, "q1": (side + fwd * 0.8 + Vector((0, 0, 0.35)))}
pb = arm.pose.bones["Jaw"]
pb.rotation_mode = "XYZ"
for pose, deg in (("rest", 0), ("open30", 30)):
    pb.rotation_euler = (math.radians(deg), 0, 0)  # +X opens (the clips key the jaw open positive; rig_quadruped's "jaw" pose shuts it)
    bpy.context.view_layer.update()
    for name, d in views.items():
        d = d.normalized()
        cam.location = centre + d * span * 3
        cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
        cam.data.ortho_scale = span
        cam.data.clip_end = span * 10
        sc.render.filepath = os.path.join(OUT, "mouth_%s_%s.png" % (pose, name))
        bpy.ops.render.render(write_still=True)
pb.rotation_euler = (0, 0, 0)
print("INSPECT DONE", OUT)
