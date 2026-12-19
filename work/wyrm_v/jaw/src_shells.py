# The supplied sculpt as imported (before decimation): open edges and shells, unwelded and welded
import bpy, bmesh
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath="C:/Users/disha/AsurasPath/work/boss_inputs/glb/Azure-Wyrm-Grimdark-PBR.glb")
bm = bmesh.new()
for o in [o for o in bpy.context.scene.objects if o.type == "MESH"]:
    me = o.data.copy(); me.transform(o.matrix_world); bm.from_mesh(me)
span = max((max(v.co[i] for v in bm.verts) - min(v.co[i] for v in bm.verts)) for i in range(3))
print("SRC span", round(span, 3), "verts", len(bm.verts), "faces", len(bm.faces))
for dist in (0.0, 1e-6, 1e-5):
    b = bm.copy()
    if dist: bmesh.ops.remove_doubles(b, verts=b.verts, dist=dist)
    seen, islands, small = set(), 0, 0
    for f in b.faces:
        if f.index in seen: continue
        islands += 1; stack = [f]; n = 0; seen.add(f.index)
        while stack:
            g = stack.pop(); n += 1
            for e in g.edges:
                for h in e.link_faces:
                    if h.index not in seen: seen.add(h.index); stack.append(h)
        small += n < 20
    print("SRC weld", dist, "verts", len(b.verts), "boundary", sum(1 for e in b.edges if e.is_boundary), "nonmanifold", sum(1 for e in b.edges if len(e.link_faces) > 2), "islands", islands, "tiny", small)
    b.free()
