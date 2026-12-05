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
