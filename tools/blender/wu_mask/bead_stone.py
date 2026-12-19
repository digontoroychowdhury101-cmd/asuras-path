"""Hester P1 bead strands as clean cut stone (proof renders; 20 Dec round 5). Runs on the P1 rig blend after a glb swap, before
build_regalia.py and build_masks.py. Faces mostly weighted to CrownString_* below the bead necks are split into beads
(split_beads), fitted and deleted from their rig chunk (cut_beads); neck scraps the split cut loose are dropped. build_beads
remakes each bead as a 14x9 sphere on its fitted ellipsoid with a few percent of low-frequency irregularity, joins the strand's
beads with short necks, copies each old bead's weights rigidly, and puts them all in one sub-mesh (the chunks sit at their
17.5k cap) with a lavender stone material shaded bead to bead. For the upload, colour and roughness are baked onto the new
spheres' UVs. Prints BEADFIT, TRIS per rig chunk and BEADS <old faces> <beads>."""
import bpy, bmesh, random, os, math
from mathutils import Vector, noise

YCUT = 0.7845                      # glTF y of the bead necks (wu_even_strands.py); Blender z after the importer's axis swap


def stone():
    m = bpy.data.materials.new("MAT_BeadStone")
    m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    b = next(x for x in n if x.type == "BSDF_PRINCIPLED")
    att = n.new("ShaderNodeAttribute"); att.attribute_name, att.attribute_type = "BeadRand", "GEOMETRY"
    ramp = n.new("ShaderNodeValToRGB")                       # lavender jade, bead to bead: paler, greyer, deeper
    e = ramp.color_ramp.elements
    e[0].position, e[0].color = 0.0, (0.20, 0.15, 0.55, 1)
    e[1].position, e[1].color = 1.0, (0.36, 0.29, 0.78, 1)
    mid = e.new(0.55); mid.color = (0.27, 0.22, 0.58, 1)
    l.new(att.outputs["Fac"], ramp.inputs["Fac"])
    tc = n.new("ShaderNodeTexCoord")
    nz = n.new("ShaderNodeTexNoise"); nz.inputs["Scale"].default_value, nz.inputs["Detail"].default_value = 900.0, 5.0
    l.new(tc.outputs["Object"], nz.inputs["Vector"])
    mx = n.new("ShaderNodeMix"); mx.data_type, mx.blend_type = "RGBA", "MULTIPLY"   # cloudy mottling inside each stone
    mx.inputs["Factor"].default_value = 0.35
    l.new(ramp.outputs["Color"], mx.inputs["A"]); l.new(nz.outputs["Fac"], mx.inputs["B"])   # grey value: the colour output shifted the hue (r3c)
    l.new(mx.outputs["Result"], b.inputs["Base Color"])
    rr = n.new("ShaderNodeMapRange"); rr.inputs["To Min"].default_value, rr.inputs["To Max"].default_value = 0.35, 0.60   # 0.22 washed the lit beads white (r3c)
    l.new(att.outputs["Fac"], rr.inputs["Value"])
    l.new(rr.outputs["Result"], b.inputs["Roughness"])
    # no subsurface: Roblox has none, and at 0.15 it scattered through the 2 cm beads and turned them chalk white (r3b)
    return m

def split_beads(isl, row=0.002):
    """Welded strand pieces hold several beads (the strands hang straight down). Down a sphere the faces' normals turn
    from up to down; at a neck a row facing down sits right above a row facing up, so cut there."""
    cz = [f.calc_center_median().z for f in isl]
    top = max(cz)
    rows = {}
    for f, z in zip(isl, cz):
        r = rows.setdefault(int((top - z) / row), [0.0, 0.0]); a = f.calc_area()
        r[0] += f.normal.z * a; r[1] += a
    nz = {k: r[0] / r[1] for k, r in rows.items() if r[1] > 0}
    cuts = []                                        # (last row above, mixed row or None)
    for k in sorted(nz):
        if nz[k] >= -0.2:
            continue
        if nz.get(k + 1, 0) > 0.2:
            cuts.append((k, None))
        elif k + 1 in nz and nz.get(k + 2, 0) > 0.2 and abs(nz[k + 1]) <= 0.2:
            cuts.append((k, k + 1))                  # the neck falls inside row k+1: its faces go by their own normal
    seg = {}
    for f, z in zip(isl, cz):
        k = int((top - z) / row)
        below = sum(k > (c if m is None else m) or (k == m and f.normal.z > 0) for c, m in cuts)
        seg.setdefault(below, []).append(f)
    return [(fs, None) for fs in seg.values()]

def cut_beads(bm, groups, lay, dl, names):
    """r5 (20 Dec): the supplied beads are lumpy low-poly blobs whose necks crumple like twisted wrappers, so normals alone
    could not fix them. Fit each bead (box centre and half extents, local space), note its weights by group name (top 4,
    normalised) and delete it from the chunk; build_beads remakes them all in one sub-mesh."""
    fits = []
    for fs, _ in groups:
        vs = {v for f in fs for v in f.verts}
        lo = Vector([min(v.co[j] for v in vs) for j in range(3)]); hi = Vector([max(v.co[j] for v in vs) for j in range(3)])
        w = {}
        for v in vs:
            for g, x in v[dl].items():
                w[names[g]] = w.get(names[g], 0.0) + x
        top = sorted(w.items(), key=lambda t: -t[1])[:4]; tot = sum(x for _, x in top)
        fits.append({"c": (lo + hi) / 2, "e": (hi - lo) / 2, "w": {g: x / tot for g, x in top}, "r": fs[0][lay]})
    dead = {f for fs, _ in groups for f in fs}
    edges = {e for f in dead for e in f.edges}; verts = {v for f in dead for v in f.verts}
    bmesh.ops.delete(bm, geom=list(dead), context="FACES_ONLY")
    bmesh.ops.delete(bm, geom=[e for e in edges if e.is_valid and not e.link_faces], context="EDGES")
    bmesh.ops.delete(bm, geom=[v for v in verts if v.is_valid and not v.link_edges], context="VERTS")
    return fits

def build_beads(fits, src):
    """One clean 14x9 sphere per bead on its fitted ellipsoid, pushed a few percent by low-frequency noise so it reads as cut
    stone, and a short 6-sided neck to the bead below in its strand (strands by x/y, top to bottom). Every vertex takes its
    bead's weights: rigid on the bone. Own sub-mesh: the chunks sit at their 17.5k cap. Coincident copies are kept once."""
    if os.environ.get("WU_BEAD_DEBUG"):
        for f in sorted(fits, key=lambda f: (round(f["c"].x, 2), -f["c"].z)): print("FIT", tuple(round(v, 4) for v in f["c"]), tuple(round(v, 4) for v in f["e"]))
    wid = sorted(min(f["e"].x, f["e"].y) for f in fits)
    frag = [f for f in fits if min(f["e"].x, f["e"].y) < 0.75 * wid[int(len(wid) * 0.9)]]   # neck scraps the old split cut loose: they outnumber the beads, so measure against a real one (90th percentile; real half-widths 6.6-8 mm, scraps 5 mm or less)
    uniq = []
    for f in (f for f in fits if all(f is not x for x in frag)):
        if all((f["c"] - u["c"]).length > 0.001 for u in uniq):
            uniq.append(f)
    strands = []
    for f in sorted(uniq, key=lambda f: -f["c"].z):
        for st in strands:
            l = st[-1]
            if (f["c"].xy - l["c"].xy).length < 0.5 * min(l["e"].x, l["e"].y):
                st.append(f); break
        else:
            strands.append([f])
    gaps = []
    for st in strands:                               # neighbours that overlap shrink evenly (all axes, round stays round) to open a neck
        for u, l in zip(st, st[1:]):
            gap = (u["c"].z - u["e"].z) - (l["c"].z + l["e"].z); gaps.append(gap)
            need = 0.08 * (u["e"].z + l["e"].z) / 2 - gap
            if need > 0:
                for b in (u, l):
                    b["e"] *= 1 - need / 2 / b["e"].z
    me = bpy.data.meshes.new("SM_SovereignWuPhase1_Beads")
    ob = bpy.data.objects.new(me.name, me)
    for col in src.users_collection:
        col.objects.link(ob)
    ob.parent, ob.parent_type, ob.matrix_world = src.parent, src.parent_type, src.matrix_world.copy()
    for m in src.modifiers:
        if m.type == "ARMATURE":
            ob.modifiers.new("Armature", "ARMATURE").object = m.object
    me.materials.append(MAT)
    bm = bmesh.new(); bm.loops.layers.uv.new("UVMap"); dl = bm.verts.layers.deform.verify(); lay = bm.faces.layers.float.new("BeadRand")
    gid = {}
    def add(vs, fit):
        for v in vs:
            for g, x in fit["w"].items():
                if g not in gid:
                    gid[g] = ob.vertex_groups.new(name=g).index
                v[dl][gid[g]] = x
        for f in {f for v in vs for f in v.link_faces}:
            f.smooth, f[lay] = True, fit["r"]
    for fit in uniq:
        vs = bmesh.ops.create_uvsphere(bm, u_segments=14, v_segments=9, radius=1.0, calc_uvs=True)["verts"]
        c, e, off = fit["c"], fit["e"], Vector((fit["r"] * 37.0, fit["r"] * 11.0, fit["r"] * 5.0))
        for v in vs:
            d = v.co.normalized()
            k = 1.0 + 0.035 * noise.noise(d * 1.4 + off)   # a few percent, low frequency: worn cut stone, not a ball bearing
            v.co = c + Vector((d.x * e.x, d.y * e.y, d.z * e.z)) * k
        add(vs, fit)
    if os.environ.get("WU_BEAD_DEBUG"):
        for st in strands: print("STR", len(st), [(tuple(round(v, 4) for v in b["c"]), tuple(round(v, 4) for v in b["e"])) for b in st][:3])
    necks = 0
    for st in strands:
        for u, l in zip(st, st[1:]):
            rn = 0.3 * min(u["e"].x, u["e"].y, l["e"].x, l["e"].y)
            ring = [[bm.verts.new((c.x + rn * math.cos(a * math.pi / 3), c.y + rn * math.sin(a * math.pi / 3), z)) for a in range(6)]
                    for z, c in ((u["c"].z - 0.8 * u["e"].z, u["c"]), (l["c"].z + 0.8 * l["e"].z, l["c"]))]
            for a in range(6):
                bm.faces.new((ring[0][a], ring[0][(a + 1) % 6], ring[1][(a + 1) % 6], ring[1][a]))
            add(ring[0] + ring[1], u); necks += 1
    bm.to_mesh(me); bm.free()
    me.calc_loop_triangles()
    gaps.sort()
    print("BEADFIT fragments dropped %d" % len(frag))
    print("BEADFIT beads %d (of %d) strands %d %s necks %d gap min %.4f median %.4f tris %d" % (len(uniq), len(fits), len(strands),
          [len(s) for s in strands], necks, gaps[0] if gaps else 0, gaps[len(gaps) // 2] if gaps else 0, len(me.loop_triangles)))
    assert len(me.loop_triangles) < 18000
    return len(uniq)

MAT = stone()
faces = beads = 0
fits, src = [], None
for ob in [o for o in bpy.context.scene.objects if o.type == "MESH" and o.vertex_groups]:
    gi = {g.index for g in ob.vertex_groups if g.name.startswith("CrownString_")}
    if not gi:
        continue
    me = ob.data
    main = [max(v.groups, key=lambda g: g.weight).group if v.groups else -1 for v in me.vertices]
    bm = bmesh.new(); bm.from_mesh(me)
    lay = bm.faces.layers.float.new("BeadRand")      # before picking: a new layer reallocates faces and kills held refs
    dl = bm.verts.layers.deform.verify()
    bm.verts.ensure_lookup_table()
    pick = {f for f in bm.faces if sum(main[v.index] in gi for v in f.verts) >= 2
            and sum((ob.matrix_world @ v.co).z for v in f.verts) / len(f.verts) < YCUT}
    if not pick:
        bm.free(); continue

    bye = {}                                         # weld by edge position: UV seams duplicate edges, beads meet at a point
    ek = lambda e: frozenset((e.verts[0].co.to_tuple(5), e.verts[1].co.to_tuple(5)))
    for f in pick:
        for e in f.edges:
            bye.setdefault(ek(e), []).append(f)
    seen, groups = set(), []
    for f in sorted(pick, key=lambda x: x.index):    # index order keeps the random shades stable run to run
        if f in seen:
            continue
        isl, stack = [], [f]
        seen.add(f)
        while stack:
            g = stack.pop()
            isl.append(g)
            for e in g.edges:
                for h in bye[ek(e)]:
                    if h not in seen:
                        seen.add(h); stack.append(h)
        sp = split_beads(isl); groups += [(fs, len(seen)) for fs, _ in sp]   # len(seen) grows per island: a stable strand id
        if os.environ.get("WU_BEAD_DEBUG"): print("STRAND", ob.name, len(isl), round(max(g.calc_center_median().z for g in isl), 3), [len(x[0]) for x in sp])
    for isl, _ in groups:                           # shade seeded by the bead's place: coincident copies in two chunks match
        c = sum((g.calc_center_median() for g in isl), Vector()) / len(isl)
        r = random.Random(str(c.to_tuple(2))).random()
        for g in isl:
            g[lay] = r
    faces += len(pick)
    fits += cut_beads(bm, groups, lay, dl, {g.index: g.name for g in ob.vertex_groups})
    bm.to_mesh(me); bm.free()
    me.calc_loop_triangles(); print("TRIS", ob.name, len(me.loop_triangles))
    assert src is None or src.matrix_world == ob.matrix_world; src = ob
beads = build_beads(fits, src)
assert faces > 1000 and 10 < beads < 400, (faces, beads)   # about 5300 bead faces in the even glb
print("BEADS", faces, beads)
