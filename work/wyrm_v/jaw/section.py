"""Profile sections of Skarn's head (Blender -b RIG.blend --python section.py -- OUTDIR): the welded body cut by planes
x = 0, +-0.01, +-0.025 (glTF units, lateral), drawn as 2D (y forward, z up) line plots coloured by Jaw weight, so the
mouth cleft (the gap between upper and lower jaw) shows. Writes section.json; plot_section.py draws it."""
import bpy, bmesh, json, os, sys
from mathutils import Vector
OUT = sys.argv[sys.argv.index("--") + 1]
os.makedirs(OUT, exist_ok=True)
sc = bpy.context.scene
bm = bmesh.new()
jl = bm.verts.layers.float.new("jaw")
for o in sorted([o for o in sc.objects if o.type == "MESH"], key=lambda o: o.name):
    g = o.vertex_groups.get("Jaw")
    me = o.data.copy(); me.transform(o.matrix_world)
    b2 = bmesh.new(); b2.from_mesh(me)
    l2 = b2.verts.layers.float.new("jaw")
    for v, mv in zip(b2.verts, me.vertices):
        v[l2] = next((x.weight for x in mv.groups if g and x.group == g.index), 0.0)
    b2.to_mesh(me); b2.free()
    bm.from_mesh(me)
jl = bm.verts.layers.float.get("jaw")
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
arm = next(o for o in sc.objects if o.type == "ARMATURE")
jaw = arm.data.bones["Jaw"]; head = arm.data.bones["Head"]
hinge = arm.matrix_world @ jaw.head_local; chin = arm.matrix_world @ jaw.tail_local
print("JAW hinge", [round(c, 3) for c in hinge], "tail", [round(c, 3) for c in chin], "head bone", [round(c, 3) for c in arm.matrix_world @ head.head_local], [round(c, 3) for c in arm.matrix_world @ head.tail_local])
y0, y1 = min(hinge.y, chin.y) - 0.12, max(hinge.y, chin.y) + 0.12
z0, z1 = min(hinge.z, chin.z) - 0.12, max(hinge.z, chin.z) + 0.12
res = {}
for x in (0.0, 0.01, -0.01, 0.025, -0.025):
    b = bm.copy()
    geom = b.verts[:] + b.edges[:] + b.faces[:]
    r = bmesh.ops.bisect_plane(b, geom=geom, plane_co=(x, 0, 0), plane_no=(1, 0, 0))
    segs = []
    l = b.verts.layers.float.get("jaw")
    for e in r["geom_cut"]:
        if isinstance(e, bmesh.types.BMEdge):
            a, c = e.verts
            if y0 < a.co.y < y1 and z0 < a.co.z < z1:
                segs.append([round(a.co.y, 4), round(a.co.z, 4), round(c.co.y, 4), round(c.co.z, 4), round((a[l] + c[l]) / 2, 2)])
    res[str(x)] = segs
    print("SECTION x", x, "segments", len(segs))
json.dump({"hinge": list(hinge), "chin": list(chin), "box": [y0, y1, z0, z1], "sections": res}, open(os.path.join(OUT, "section.json"), "w"))
