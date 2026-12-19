"""Rig a supplied quadruped boss sculpt for Roblox (creator, 3 Dec 2026: "these models need to also be fully animated,
appendages moving, mouth, etc.").

    Blender -b --factory-startup --python tools/blender/boss_import/rig_quadruped.py -- GLB SKELETON.json OUTDIR [RATIO]

1. Decimate (collapse, UV seams kept, triangulated) to RATIO (default 0.3): allowed for the boss sculpts only, after a
   matched before/after study (decimate_study.py).
2. Build ARM_<stem> from fit_quadruped.py's skeleton.json.
3. Weights are a function of position alone (inverse fourth power of the distance to each allowed bone, the four largest
   kept), so the duplicate vertices the glTF importer makes along every UV seam weigh exactly alike and the skin cannot
   tear there. Allowed bones: the tail follows only Hips and the tail chain (a separate tail piece, or, when the tail
   is joined to the body, what lies behind its root nearest a tail bone); the body never follows the tail past Tail1; a
   left bone never moves the right side, nor the reverse; the jaw takes what a flood fill from the chin reaches below
   the mouth plane (see jaw_region), softened at its edge. Then the weights are smoothed over the welded surface.
4. Split into skinned chunks of at most CHUNK triangles by recursive bisection along the longest axis (the tail piece
   on its own), all on the one armature.
5. Render rest and extreme poses (jaw open, a forelimb reaching, a hind limb driving, neck turned, tail curled) for the
   deformation gate, save OUTDIR/<stem>_rig.blend and .glb, and write OUTDIR/manifest.json.
"""
import json
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
SRC, SKEL, OUT = (os.path.abspath(a) for a in argv[:3])
RATIO = float(argv[3]) if len(argv) > 3 else 0.3
_base = os.path.splitext(os.path.basename(SRC))[0]
STEM = os.environ.get("ASURA_STEM") or (
    _base.split("-Phase-")[0].replace("-", "") + ("P" + _base.split("-Phase-")[1][0] if "-Phase-" in _base else ""))
os.makedirs(OUT, exist_ok=True)
CHUNK = 18000
SIDE_X = 0.06       # glTF units; past this a vertex is firmly on one side
JAW_SOFTEN = 6      # passes that soften the jaw region's edge
POWER = 3           # inverse-distance falloff
SMOOTH_PASSES = 60  # Laplacian passes over the welded surface (about 5 cm of blending at this density)


def g2b(p):
    """glTF (x, y up, z face) to Blender (x, -z, y)."""
    return Vector((p[0], -p[2], p[1]))


def tris(obj):
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def load():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=SRC)
    obj = next(o for o in bpy.context.scene.objects if o.type == "MESH")
    mw = obj.matrix_world.copy()
    obj.parent = None
    obj.matrix_world = mw
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for o in list(bpy.context.scene.objects):
        if o.type == "EMPTY":
            bpy.data.objects.remove(o)
    obj.name = "SM_%s" % STEM
    # ASURA_WELD (glTF units, opt-in; Skarn 19 Dec): weld the importer's UV-seam duplicates before decimating. Unwelded, each
    # side of a seam collapsed on its own and the seams cracked open (Skarn: 16k shells, 238k open edges; his sculpt has none).
    weld = float(os.environ.get("ASURA_WELD") or 0)
    if weld > 0:
        import bmesh
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        n = len(bm.verts)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=weld)
        bm.to_mesh(obj.data)
        bm.free()
        print("WELD %d -> %d verts at %g" % (n, len(obj.data.vertices), weld))
    before = tris(obj)
    mod = obj.modifiers.new("dec", "DECIMATE")
    mod.decimate_type = "COLLAPSE"
    mod.ratio = RATIO
    mod.use_collapse_triangulate = True
    mod.delimit = {"UV"}
    bpy.ops.object.modifier_apply(modifier=mod.name)
    print("DECIMATE %d -> %d tris" % (before, tris(obj)))
    return obj


def pieces(co, faces):
    """Connected-piece label per vertex, welding by position first (the importer splits vertices at UV seams)."""
    key = np.round(co * 1e5).astype(np.int64)
    _, weld = np.unique(key, axis=0, return_inverse=True)
    weld = weld.ravel()
    par = np.arange(weld.max() + 1)

    def find(a):
        while par[a] != a:
            par[a] = par[par[a]]
            a = par[a]
        return a
    for f in faces:
        a = weld[f[0]]
        for b in weld[list(f[1:])]:
            ra, rb = find(a), find(b)
            if ra != rb:
                par[ra] = rb
    root = np.array([find(i) for i in range(len(par))])
    return root[weld], weld


def jaw_cut(obj, bones):
    """ASURA_JAW_CUT (opt-in; Skarn 19 Dec): a real lower jaw on a fused sculpt. Head and Jaw are told apart by geodesic
    distance over the surface from two seed sets (the snout above the mouth plane, the jaw's underside below it), so a fang
    follows the gum it grows from. Where the two halves touch in front (fused tooth and lip contacts, every ring of the
    label boundary lying wholly CUT_ALONG ahead of the hinge), the surface is cut and each side capped, so the jaw opens
    without dragging the upper teeth or stretching faces across the gap. The label is stored as the point attribute
    asura_jaw (1 = Jaw), which weights() reads instead of jaw_region. Toward the hinge (the cavity's back wall, the mouth
    corners, the cheeks) nothing is cut; weights() blends there."""
    import bmesh
    import heapq
    CUT_ALONG = float(os.environ.get("ASURA_JAW_CUT_ALONG") or 0.07)
    by = {b["name"]: b for b in bones}
    hinge, chin, mouth = (np.array(by["Jaw"][k]) for k in ("head", "tail", "mouth"))
    f = (mouth - hinge) / np.linalg.norm(mouth - hinge)
    lat = np.cross(f, [0.0, 1.0, 0.0]); lat /= np.linalg.norm(lat)
    up = np.cross(lat, f)
    if up[1] < 0:
        up = -up
    reach = np.linalg.norm(chin - hinge) + 0.06
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.verts.ensure_lookup_table(); bm.edges.ensure_lookup_table(); bm.faces.ensure_lookup_table()
    co = np.array([v.co[:] for v in bm.verts])
    g = np.stack([co[:, 0], co[:, 2], -co[:, 1]], 1)
    rel = g - hinge
    above, along, side = rel @ up, rel @ f, rel @ lat
    zone = (along > -0.08) & (along < reach) & (np.abs(side) < 0.2)
    nrm = np.array([v.normal[:] for v in bm.verts]); nrm = np.stack([nrm[:, 0], nrm[:, 2], -nrm[:, 1]], 1)
    head_seed = zone & (above > 0.035) & (nrm @ up > 0.3)
    jaw_seed = zone & (above < -0.07) & (nrm @ up < -0.3) & (along > 0.0)
    n = len(co)
    dist = {0: np.full(n, np.inf), 1: np.full(n, np.inf)}
    for lab, seed in ((0, head_seed), (1, jaw_seed)):
        d = dist[lab]
        heap = [(0.0, int(i)) for i in np.nonzero(seed)[0]]
        for _, i in heap:
            d[i] = 0.0
        heapq.heapify(heap)
        while heap:
            du, u = heapq.heappop(heap)
            if du > d[u]:
                continue
            for e in bm.verts[u].link_edges:
                w = e.other_vert(bm.verts[u]).index
                if not zone[w]:
                    continue
                nd = du + e.calc_length()
                if nd < d[w]:
                    d[w] = nd
                    heapq.heappush(heap, (nd, w))
    label = (dist[1] < dist[0]) & zone
    # the label boundary's rings: cut those wholly in front
    bound = [e for e in bm.edges if label[e.verts[0].index] != label[e.verts[1].index]]
    # boundary as faces: a face is Jaw when most of its corners are; the cut runs between Jaw and Head faces
    flab = np.array([sum(label[v.index] for v in fc.verts) * 2 > len(fc.verts) for fc in bm.faces])
    # islands: a jaw-side patch reached only through a fused contact (the beak's underside) belongs to the head, and the
    # reverse; each side keeps the face-connected piece that holds its seeds
    for side, seed in ((1, jaw_seed), (0, head_seed)):
        comp = np.full(len(bm.faces), -1)
        sizes, keep = [], set()
        for fc in bm.faces:
            if flab[fc.index] != side or comp[fc.index] >= 0:
                continue
            k = len(sizes); comp[fc.index] = k; stack = [fc]; n_f = 0; seeded = False
            while stack:
                x = stack.pop(); n_f += 1
                seeded = seeded or any(seed[v.index] for v in x.verts)
                for e in x.edges:
                    for y in e.link_faces:
                        if flab[y.index] == side and comp[y.index] < 0:
                            comp[y.index] = k; stack.append(y)
            sizes.append(n_f)
            if seeded:
                keep.add(k)
        flip = (comp >= 0) & ~np.isin(comp, list(keep))
        flab[flip] = not side
        print("JAWSIDE %s pieces %d kept %d flipped %d faces" % ("jaw" if side else "head", len(sizes), len(keep), int(flip.sum())))
    jf = bm.faces.layers.int.new("asura_jf")
    for fc in bm.faces:
        fc[jf] = int(flab[fc.index])
    cut_edges = [e for e in bm.edges if len(e.link_faces) == 2 and flab[e.link_faces[0].index] != flab[e.link_faces[1].index]]
    adj = {}
    for e in cut_edges:
        for v in e.verts:
            adj.setdefault(v.index, []).append(e)
    seen, rings = set(), []
    for e in cut_edges:
        if e.index in seen:
            continue
        comp, stack = [], [e]
        seen.add(e.index)
        while stack:
            x = stack.pop(); comp.append(x)
            for v in x.verts:
                for y in adj[v.index]:
                    if y.index not in seen:
                        seen.add(y.index); stack.append(y)
        rings.append(comp)
    chosen = []
    for comp in rings:
        al = np.array([along[v.index] for e in comp for v in e.verts])
        closed = all(len(adj[v.index]) % 2 == 0 for e in comp for v in e.verts)
        if al.min() > CUT_ALONG and closed:
            chosen += comp
        print("JAWRING edges %d along %.3f..%.3f closed %s %s" % (len(comp), al.min(), al.max(), closed,
              "CUT" if (al.min() > CUT_ALONG and closed) else "blend"))
    # cut, then cap each side on its own
    uv = bm.loops.layers.uv.active
    bmesh.ops.split_edges(bm, edges=chosen)
    holes = [e for e in bm.edges if e.is_boundary]
    made = bmesh.ops.holes_fill(bm, edges=holes, sides=0)["faces"]
    tri = bmesh.ops.triangulate(bm, faces=made)["faces"]
    capset = set(tri)
    for fc in tri:
        for lp in fc.loops:
            other = next((l for l in lp.vert.link_loops if l.face not in capset), None)
            if other is not None and uv is not None:
                lp[uv].uv = other[uv].uv
            if other is not None:
                fc.material_index = other.face.material_index
    bm.verts.ensure_lookup_table()
    # each vertex takes its faces' side (the cut's duplicates each keep their own side; caps carry none)
    caps = set(tri)
    bm.verts.index_update()
    lab_out = np.zeros(len(bm.verts))
    for v in bm.verts:
        js = [fc[jf] for fc in v.link_faces if fc not in caps]
        lab_out[v.index] = 1.0 if (js and sum(js) * 2 > len(js)) else 0.0
    bm.to_mesh(obj.data)
    bm.free()
    a = obj.data.attributes.get("asura_jaw") or obj.data.attributes.new("asura_jaw", "FLOAT", "POINT")
    a.data.foreach_set("value", lab_out)
    print("JAWCUT seeds head %d jaw %d, jaw label %d verts, cut %d edges in %d of %d rings, caps %d tris" %
          (int(head_seed.sum()), int(jaw_seed.sum()), int(label.sum()), len(chosen),
           sum(1 for c in rings if c[0] in chosen), len(rings), len(tri)))


def seg_dist(p, a, b):
    ab = b - a
    t = np.clip(((p - a) @ ab) / max(ab @ ab, 1e-12), 0, 1)
    return np.linalg.norm(p - (a + t[:, None] * ab), axis=1)


def welded_edges(weld, faces):
    e = set()
    for f in faces:
        w = [weld[i] for i in f]
        for a, b in zip(w, w[1:] + w[:1]):
            if a != b:
                e.add((min(a, b), max(a, b)))
    return np.array(sorted(e))


def jaw_region(g, weld, edges, hinge, chin, mouth, on_tail):
    """Jaw weight per vertex. The mouth plane runs through the hinge along the line to the front of the lip, level
    across the head; the jaw is what a flood fill from the chin reaches through vertices below that plane, so the
    upper sabre fangs (below the plane, but joined to the lower jaw only through the gum above it) stay on the skull.
    The edge of the region is softened by a few passes over the welded surface."""
    f = (mouth - hinge) / np.linalg.norm(mouth - hinge)
    lat = np.cross(f, [0.0, 1.0, 0.0])
    lat /= np.linalg.norm(lat)
    up = np.cross(lat, f)
    if up[1] < 0:
        up = -up
    m = weld.max() + 1
    gw = np.zeros((m, 3))
    gw[weld] = g
    tw = np.zeros(m, bool)
    tw[weld] = on_tail
    rel = gw - hinge
    below, along, side = -(rel @ up), rel @ f, rel @ lat
    reach = np.linalg.norm(chin - hinge) + 0.06
    ok = (below > 0.004) & (along > -0.05) & (along < reach) & (np.abs(side) < 0.17) & ~tw
    adj = [[] for _ in range(m)]
    for a, b in edges:
        if ok[a] and ok[b]:
            adj[a].append(b)
            adj[b].append(a)
    cand = np.nonzero(ok)[0]
    start = cand[np.argmin(np.linalg.norm(gw[cand] - chin, axis=1))]
    jw = np.zeros(m)
    jw[start] = 1
    stack = [start]
    while stack:
        u = stack.pop()
        for v in adj[u]:
            if not jw[v]:
                jw[v] = 1
                stack.append(v)
    u = np.concatenate([edges[:, 0], edges[:, 1]])
    v = np.concatenate([edges[:, 1], edges[:, 0]])
    deg = np.maximum(np.bincount(u, minlength=m), 1)
    for _ in range(JAW_SOFTEN):
        jw = 0.5 * jw + 0.5 * np.bincount(u, weights=jw[v], minlength=m) / deg
    jw[tw] = 0
    return jw[weld]


def smooth(W, weld, edges, allow):
    """Laplacian smoothing of the weights over the welded surface, so neighbouring vertices never follow very
    different bones (the steep inverse-distance changes stretched cheek and mane into streaks under a head turn).
    Works on welded vertices, so seam duplicates stay identical; the allowed-bone mask is applied after every pass."""
    m = weld.max() + 1
    Wn = np.zeros((m, W.shape[1]))
    Wn[weld] = W
    An = np.ones((m, W.shape[1]), bool)
    An[weld] = allow
    u = np.concatenate([edges[:, 0], edges[:, 1]])
    v = np.concatenate([edges[:, 1], edges[:, 0]])
    deg = np.bincount(u, minlength=m).astype(float)
    for _ in range(SMOOTH_PASSES):
        acc = np.stack([np.bincount(u, weights=Wn[v, j], minlength=m) for j in range(Wn.shape[1])], 1)
        Wn = 0.5 * Wn + 0.5 * acc / np.maximum(deg, 1)[:, None]
        Wn = np.where(An, Wn, 0.0)
        Wn /= np.maximum(Wn.sum(1, keepdims=True), 1e-12)
    return Wn[weld]


def weights(obj, bones):
    me = obj.data
    n = len(me.vertices)
    co = np.empty(n * 3)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    g = np.stack([co[:, 0], co[:, 2], -co[:, 1]], 1)        # back to glTF frame, where skeleton.json lives
    faces = [tuple(p.vertices) for p in me.polygons]
    lab, weld = pieces(co, faces)
    labels, counts = np.unique(lab, return_counts=True)
    body = labels[np.argmax(counts)]
    names = [b["name"] for b in bones if b["name"] != "Root"]
    by = {b["name"]: b for b in bones}
    H = {k: np.array(by[k]["head"]) for k in names}
    T = {k: np.array(by[k]["tail"]) for k in names}
    D = np.stack([seg_dist(g, H[k], T[k]) for k in names], 1)
    tail_cols = [j for j, k in enumerate(names) if k.startswith("Tail")]
    root_z = H["Tail1"][2] if "Tail1" in H else -9.0
    tail_label = None
    for l, c in sorted(zip(labels, counts), key=lambda t: -t[1]):
        sel = lab == l
        if l != body and c > 300 and abs(g[sel, 0].mean()) < 0.1 and g[sel, 2].mean() < root_z:
            tail_label = l
            break
    connected = tail_label is None and bool(tail_cols)
    if tail_label is not None:
        on_tail = lab == tail_label
    elif connected:
        # the tail is part of the body (phase 1): it is whatever lies behind its root and is nearest a tail bone
        on_tail = np.isin(np.argmin(D, 1), tail_cols) & (g[:, 2] < root_z)
    else:
        on_tail = np.zeros(n, bool)
    allow = np.ones_like(D, bool)
    for j, k in enumerate(names):
        tailish = k.startswith("Tail")
        # a joined tail may pull the rump with its first bone, so the join bends instead of creasing
        body_ok = (not tailish) or (connected and k == "Tail1")
        allow[:, j] &= np.where(on_tail, tailish or k == "Hips", body_ok)
        if k.startswith("L_"):
            allow[:, j] &= g[:, 0] > -SIDE_X
        if k.startswith("R_"):
            allow[:, j] &= g[:, 0] < SIDE_X
    # Wings (fit_dragon.py's L_Wing1..3 and Sec_L_Membrane): a wing is what lies nearest one of its own bones, off the
    # tail. It follows only its own wing and the chest it springs from; the body follows a wing only through Wing1, so
    # the shoulder skin bends with the humerus and the back never lifts with a wing beat.
    chest = next((b["parent"] for b in bones if b["name"].endswith("_Wing1")), None)
    for side in ("L", "R"):
        cols = [j for j, k in enumerate(names) if k.startswith(side + "_Wing") or k == "Sec_%s_Membrane" % side]
        if not cols:
            continue
        on_wing = np.isin(np.argmin(D, 1), cols) & ~on_tail
        for j, k in enumerate(names):
            if j in cols:
                allow[:, j] &= on_wing | (k == side + "_Wing1")
            elif k != chest:
                allow[:, j] &= ~on_wing
        print("WING %s %d verts" % (side, int(on_wing.sum())))
    edges = welded_edges(weld, faces)
    cut = obj.data.attributes.get("asura_jaw")
    if cut is not None:
        # jaw_cut's label: hard ahead of the hinge, blended toward it over the welded surface (the front stays fixed)
        lab = np.empty(n); cut.data.foreach_get("value", lab)
        m = weld.max() + 1
        jw_w = np.zeros(m); jw_w[weld] = lab
        # hard only ahead of the mouth corners (every cut ring lies past 0.13 along the mouth line), so the corners and the
        # cheek wall take a long gradient and their stretch spreads over many faces
        f_m = np.array(by["Jaw"]["mouth"]) - H["Jaw"]
        fixed = np.zeros(m, bool); fixed[weld] = ((g - H["Jaw"]) @ (f_m / np.linalg.norm(f_m))) > 0.125
        keep_w = jw_w.copy()
        u = np.concatenate([edges[:, 0], edges[:, 1]]); v = np.concatenate([edges[:, 1], edges[:, 0]])
        deg = np.maximum(np.bincount(u, minlength=m), 1)
        for _ in range(JAW_SOFTEN * 4):
            jw_w = 0.5 * jw_w + 0.5 * np.bincount(u, weights=jw_w[v], minlength=m) / deg
            jw_w[fixed] = keep_w[fixed]
        jw = jw_w[weld] * ~on_tail
        jw = np.where(np.isin(weld, np.nonzero(fixed)[0]), lab, jw)
    else:
        jw = jaw_region(g, weld, edges, H["Jaw"], T["Jaw"], np.array(by["Jaw"]["mouth"]), on_tail)
    jaw = names.index("Jaw")
    allow[:, jaw] = False
    W = np.where(allow, 1.0 / np.maximum(D, 0.01) ** POWER, 0.0)
    W /= np.maximum(W.sum(1, keepdims=True), 1e-12)
    W = smooth(W, weld, edges, allow)
    top = np.argsort(-W, 1)[:, :4]
    keep = np.zeros_like(W)
    rows = np.arange(n)[:, None]
    keep[rows, top] = W[rows, top]
    keep /= np.maximum(keep.sum(1, keepdims=True), 1e-12)
    keep[keep < 0.03] = 0
    keep /= np.maximum(keep.sum(1, keepdims=True), 1e-12)
    keep *= (1 - jw)[:, None]
    keep[:, jaw] = jw
    # the jaw blend can make a fifth influence: drop the smallest
    over = (keep > 0).sum(1) > 4
    if over.any():
        sub = keep[over]
        sub[np.arange(len(sub)), np.argmin(np.where(sub > 0, sub, 9), 1)] = 0
        keep[over] = sub / sub.sum(1, keepdims=True)
    q = np.round(keep * 512).astype(int)
    for j, k in enumerate(names):
        vg = obj.vertex_groups.new(name=k)
        col = q[:, j]
        for val in np.unique(col[col > 0]):
            vg.add(np.nonzero(col == val)[0].tolist(), val / 512.0, "REPLACE")
    print("WEIGHTS %d verts, tail piece %d, jaw-led %d, max influences %d" %
          (n, int(on_tail.sum()), int((jw > 0.5).sum()), int((keep > 0).sum(1).max())))
    return on_tail


def armature(bones):
    ad = bpy.data.armatures.new("ARM_%s" % STEM)
    arm = bpy.data.objects.new("ARM_%s" % STEM, ad)
    bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for b in bones:
        eb = ad.edit_bones.new(b["name"])
        eb.head, eb.tail = g2b(b["head"]), g2b(b["tail"])
        if (eb.tail - eb.head).length < 1e-3:
            eb.tail = eb.head + Vector((0, 0, 0.02))
    for b in bones:
        if b["parent"]:
            ad.edit_bones[b["name"]].parent = ad.edit_bones[b["parent"]]
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm


def split(obj, on_tail):
    """Recursive bisection of face centres along the longest axis until every chunk is at most CHUNK triangles."""
    me = obj.data
    cen = np.array([p.center[:] for p in me.polygons])
    vt = np.array([p.vertices[0] for p in me.polygons])
    tail_face = on_tail[vt]
    chunk = np.zeros(len(cen), int)
    groups, nxt = [], 0

    def cut(idx):
        nonlocal nxt
        if len(idx) <= CHUNK:
            chunk[idx] = nxt
            nxt += 1
            return
        c = cen[idx]
        ax = np.argmax(c.max(0) - c.min(0))
        order = idx[np.argsort(c[:, ax])]
        parts = math.ceil(len(idx) / CHUNK)
        half = len(order) * (parts // 2) // parts
        cut(order[:half])
        cut(order[half:])
    cut(np.nonzero(~tail_face)[0])
    first_tail = nxt
    cut(np.nonzero(tail_face)[0])
    attr = me.attributes.new("chunk", "INT", "FACE")
    attr.data.foreach_set("value", chunk)
    out = []
    for k in range(nxt):
        src = obj
        vals = np.empty(len(src.data.polygons), int)
        src.data.attributes["chunk"].data.foreach_get("value", vals)
        if (vals == k).all():
            src.name = "SM_%s_%02d" % (STEM, k)
            out.append(src)
            break
        src.data.polygons.foreach_set("select", (vals == k).tolist())
        bpy.ops.object.select_all(action="DESELECT")
        src.select_set(True)
        bpy.context.view_layer.objects.active = src
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_mode(type="FACE")
        bpy.ops.object.mode_set(mode="OBJECT")
        src.data.polygons.foreach_set("select", (vals == k).tolist())
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.separate(type="SELECTED")
        bpy.ops.object.mode_set(mode="OBJECT")
        new = next(o for o in bpy.context.selected_objects if o is not src)
        new.name = "SM_%s_%02d" % (STEM, k)
        out.append(new)
    for o in out:
        if "chunk" in o.data.attributes:
            o.data.attributes.remove(o.data.attributes["chunk"])
        print("CHUNK %s %d tris%s" % (o.name, tris(o), " (tail)" if int(o.name[-2:]) >= first_tail else ""))
    return out


def stage():
    sc = bpy.context.scene
    try:
        sc.render.engine = "BLENDER_EEVEE"
    except TypeError:
        sc.render.engine = "BLENDER_EEVEE_NEXT"
    sc.render.resolution_x = sc.render.resolution_y = 900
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
    return sc, co


def render(sc, co, shots, tag):
    for name, target, d, scale in shots:
        co.data.ortho_scale = scale
        co.location = target + d * 6
        co.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(OUT, "pose_%s_%s.png" % (tag, name))
        bpy.ops.render.render(write_still=True)


POSES = {
    "jaw": {"Jaw": (-20, 0, 0)},
    "jawshut": {"Jaw": (15, 0, 0)},
    "extreme": {"Jaw": (-20, 0, 0), "Neck1": (0, 0, 6), "Neck2": (0, 0, 6), "Neck3": (0, 0, 5), "Head": (-5, 0, 5),
                "L_UpperArm": (-35, 0, 0), "L_Forearm": (30, 0, 0), "L_ForePaw": (-25, 0, 0),
                "R_Thigh": (30, 0, 0), "R_Shin": (-35, 0, 0), "R_HindPaw": (30, 0, 0),
                "Spine2": (0, 0, 6), "Spine3": (0, 0, 6),
                **{"Tail%d" % i: (0, 0, 14) for i in range(1, 13)}},
    # a winged skeleton only: the wings opened and raised for a beat, the membranes spread
    "wings": {"L_Wing1": (0, 0, -35), "L_Wing2": (0, 0, -25), "L_Wing3": (0, 0, -15), "Sec_L_Membrane": (0, 0, -20),
              "R_Wing1": (0, 0, 35), "R_Wing2": (0, 0, 25), "R_Wing3": (0, 0, 15), "Sec_R_Membrane": (0, 0, 20)},
}


def pose(arm, spec):
    for pb in arm.pose.bones:
        pb.rotation_mode = "XYZ"
        pb.rotation_euler = [math.radians(a) for a in spec.get(pb.name, (0, 0, 0))]
    bpy.context.view_layer.update()


def main():
    bones = json.load(open(SKEL))["bones"]
    obj = load()
    if os.environ.get("ASURA_JAW_CUT"):
        jaw_cut(obj, bones)
    on_tail = weights(obj, bones)
    arm = armature(bones)
    chunks = split(obj, on_tail)
    for c in chunks:
        c.parent = arm
        m = c.modifiers.new("Armature", "ARMATURE")
        m.object = arm
    sc, co = stage()
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "%s_rig.blend" % STEM))
    pts = []
    for c in chunks:
        a = np.empty(len(c.data.vertices) * 3)
        c.data.vertices.foreach_get("co", a)
        pts.append(a.reshape(-1, 3))
    pts = np.concatenate(pts)
    lo, hi = Vector(pts.min(0)), Vector(pts.max(0))
    cen, full = (lo + hi) / 2, max(hi - lo) * 1.1
    headc = arm.matrix_world @ arm.data.bones["Head"].head_local
    shots = [("side", cen, Vector((1, 0, 0)), full), ("q1", cen, Vector((0.7, -0.7, 0.25)).normalized(), full),
             ("headside", headc, Vector((1, -0.2, 0.05)).normalized(), full * 0.32),
             ("headfront", headc, Vector((0.15, -1, 0.1)).normalized(), full * 0.32)]
    pose(arm, {})
    render(sc, co, shots, "rest")
    for tag, spec in POSES.items():
        if not any(k in arm.pose.bones for k in spec):
            continue
        pose(arm, spec)
        render(sc, co, shots, tag)
    pose(arm, {})
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "%s_rig.blend" % STEM))
    bpy.ops.object.select_all(action="DESELECT")
    for o in [arm] + chunks:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "%s_rig.glb" % STEM), use_selection=True, export_skins=True,
                              export_animations=False, export_yup=True)
    json.dump({"source": os.path.basename(SRC), "ratio": RATIO, "armature": arm.name,
               "bones": [b["name"] for b in bones],
               "chunks": [{"name": c.name, "tris": tris(c)} for c in chunks]},
              open(os.path.join(OUT, "manifest.json"), "w"), indent=1)
    print("DONE", STEM, len(chunks), "chunks")


main()
