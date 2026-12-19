# Weld all chunks with remove_doubles at two distances; count boundary edges, islands, and boundary loops by size
import bpy, bmesh, json, sys
from collections import Counter
sc = bpy.context.scene
bm = bmesh.new()
for o in sorted([o for o in sc.objects if o.type == "MESH"], key=lambda o: o.name):
    me = o.data.copy(); me.transform(o.matrix_world); bm.from_mesh(me)
for dist in (1e-5, 1e-4, 1e-3):
    b = bm.copy()
    bmesh.ops.remove_doubles(b, verts=b.verts, dist=dist)
    b.edges.ensure_lookup_table()
    bnd = [e for e in b.edges if e.is_boundary]
    # islands
    seen, islands, sizes = set(), 0, []
    for f in b.faces:
        if f.index in seen: continue
        islands += 1; stack = [f]; n = 0; seen.add(f.index)
        while stack:
            g = stack.pop(); n += 1
            for e in g.edges:
                for h in e.link_faces:
                    if h.index not in seen: seen.add(h.index); stack.append(h)
        sizes.append(n)
    sizes.sort(reverse=True)
    print("WELD", dist, "verts", len(b.verts), "faces", len(b.faces), "boundary", len(bnd), "islands", islands, "largest", sizes[:6], "tiny(<20 faces)", sum(1 for s in sizes if s < 20))
    b.free()
