"""Rig the Slumbering Titan sculpt for Roblox: skinned, with stone that stays rigid and root tendons that bend.

    Blender -b --factory-startup --python tools/blender/boss_import/rig_colossus.py -- GLB SKELETON.json OUTDIR [RATIO]

The sibling of rig_quadruped.py (Baize), for fit_colossus.py's biped skeleton. Its helpers are copied from there (that
script runs on import), so Baize's proven rig stays untouched.

1. Decimate (collapse, UV seams kept, triangulated) to RATIO (default 0.3, chosen in decimate_study.py's matched renders):
   allowed for the supplied boss sculpts only.
2. Build ARM_<stem> from skeleton.json.
3. Weights by position, as for Baize: inverse cube of the distance to each allowed bone, then Laplacian smoothing over
   the welded surface so UV-seam duplicates weigh alike, top four kept, quantised to 1/512. Allowed bones: L_ bones
   never move the right side, nor R_ the left (about MID_X); the column and the antler branch follow only their own
   bone and its parent, and nothing else follows them.
4. Stone stays rigid. Each vertex is stone or root by the base-colour map (box-blurred so cracks do not count, then a
   majority vote over the welded surface). Stone vertices joined over welded edges form slabs; a slab is split by the
   bone that leads it, and every part takes the mean weights of its vertices, so it moves as one piece. A few blend
   passes inside the slab soften the seam between parts. Roots keep their smooth weights and do the bending.
5. Split into skinned chunks of at most CHUNK triangles (recursive bisection along the longest axis), one armature.
6. Save OUTDIR/<stem>_rig.blend, .glb and manifest.json in rest pose. Then the pose gate: rest, arm reach, stomp,
   crouch, head turn, grab, each turning bones about world axes at their joints as the client's BossBones does about
   the root's axes; and class views (stone grey, root brown, each rigid part its own shade) at rest and mid-stomp.
"""
import json
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

argv = sys.argv[sys.argv.index("--") + 1:]
SRC, SKEL, OUT = (os.path.abspath(a) for a in argv[:3])
RATIO = float(argv[3]) if len(argv) > 3 else 0.3
STEM = os.path.splitext(os.path.basename(SRC))[0].replace("-PBR", "").replace("-", "")
os.makedirs(OUT, exist_ok=True)
CHUNK = 18000
MID_X = 0.03          # glTF x of the Titan's midline (its pelvis and chest)
SIDE_X = 0.06         # past this from the midline a vertex is firmly on one side
POWER = 3
SMOOTH_PASSES = 60
CLASS_VOTES = 8       # majority passes that clean the stone/root label
SLAB_MIN = 40         # welded vertices; smaller stone flecks stay smooth
SLAB_BLEND = 3        # passes inside a slab across the seam between its parts
STONE_SAT, STONE_VAL = 0.26, 0.38  # on the sRGB texture: grey enough, or light enough, is stone
SECONDARY = {"Column": ("Chest", 0.13), "Antler": ("Head", 0.07)}  # bone: (parent it may share with, radius)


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


def weld_of(co):
    key = np.round(co * 1e5).astype(np.int64)
    _, weld = np.unique(key, axis=0, return_inverse=True)
    return weld.ravel()


def seg(p, a, b):
    """Distance from each point to segment ab, and the clamped position t along it."""
    ab = b - a
    t = np.clip(((p - a) @ ab) / max(ab @ ab, 1e-12), 0, 1)
    return np.linalg.norm(p - (a + t[:, None] * ab), axis=1), t


def welded_edges(weld, faces):
    e = set()
    for f in faces:
        w = [weld[i] for i in f]
        for a, b in zip(w, w[1:] + w[:1]):
            if a != b:
                e.add((min(a, b), max(a, b)))
    return np.array(sorted(e))


def both_ways(edges):
    return np.concatenate([edges[:, 0], edges[:, 1]]), np.concatenate([edges[:, 1], edges[:, 0]])


def neighbour_mean(X, u, v, m):
    deg = np.maximum(np.bincount(u, minlength=m), 1).astype(float)
    if X.ndim == 1:
        return np.bincount(u, weights=X[v], minlength=m) / deg
    return np.stack([np.bincount(u, weights=X[v, j], minlength=m) for j in range(X.shape[1])], 1) / deg[:, None]


def smooth(W, edges, allow):
    """Laplacian smoothing over the welded surface (rig_quadruped.smooth); the allowed mask holds after every pass."""
    m = len(W)
    u, v = both_ways(edges)
    for _ in range(SMOOTH_PASSES):
        W = 0.5 * W + 0.5 * neighbour_mean(W, u, v, m)
        W = np.where(allow, W, 0.0)
        W /= np.maximum(W.sum(1, keepdims=True), 1e-12)
    return W


def stone_label(obj, weld, edges):
    """Stone (True) or root per welded vertex, from the base-colour map under each vertex's UV."""
    me = obj.data
    bsdf = next(n for n in me.materials[0].node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    img = bsdf.inputs["Base Color"].links[0].from_node.image
    w, h = img.size
    px = np.empty(w * h * 4, np.float32)
    img.pixels.foreach_get(px)
    # A byte image's pixels come back as stored (sRGB), not linearised, so the thresholds apply to them directly.
    rgb = px.reshape(h, w, 4)[:, :, :3].astype(np.float64)
    print("CLASS map %s %dx%d %s, mean %.3f" % (img.name, w, h, img.colorspace_settings.name, rgb.mean()))
    r = 4  # box blur, so the dark cracks in the stone read as stone
    c = np.pad(rgb, ((r + 1, r), (r + 1, r), (0, 0)), mode="edge").cumsum(0).cumsum(1)
    k = 2 * r + 1
    rgb = (c[k:, k:] - c[:-k, k:] - c[k:, :-k] + c[:-k, :-k]) / (k * k)
    n = len(me.vertices)
    uv = np.empty(len(me.loops) * 2)
    me.uv_layers.active.data.foreach_get("uv", uv)
    lv = np.empty(len(me.loops), int)
    me.loops.foreach_get("vertex_index", lv)
    uv = uv.reshape(-1, 2)
    cnt = np.maximum(np.bincount(lv, minlength=n), 1)
    uvv = np.stack([np.bincount(lv, weights=uv[:, j], minlength=n) for j in range(2)], 1) / cnt[:, None]
    rows = np.clip((uvv[:, 1] % 1) * (h - 1), 0, h - 1).astype(int)  # Blender pixel rows run bottom-up, like its v
    cols = np.clip((uvv[:, 0] % 1) * (w - 1), 0, w - 1).astype(int)
    col = rgb[rows, cols]
    mx, mn = col.max(1), col.min(1)
    sat = (mx - mn) / np.maximum(mx, 1e-6)
    vote = ((sat < STONE_SAT) | (mx > STONE_VAL)).astype(float)
    m = weld.max() + 1
    lab = np.bincount(weld, weights=vote, minlength=m) / np.maximum(np.bincount(weld, minlength=m), 1)
    u, v = both_ways(edges)
    for _ in range(CLASS_VOTES):
        lab = 0.5 * lab + 0.5 * neighbour_mean(lab, u, v, m)
    print("CLASS stone %.1f%% of welded vertices (raw vote %.1f%%)" % (100 * (lab > 0.5).mean(), 100 * vote.mean()))
    return lab > 0.5


def components(mask, edges, m):
    """Union-find label per welded vertex over edges whose ends are both in mask; -1 outside it."""
    par = np.arange(m)

    def find(a):
        while par[a] != a:
            par[a] = par[par[a]]
            a = par[a]
        return a
    for a, b in edges[mask[edges[:, 0]] & mask[edges[:, 1]]]:
        ra, rb = find(a), find(b)
        if ra != rb:
            par[ra] = rb
    lab = np.array([find(i) for i in range(m)])
    lab[~mask] = -1
    return lab


def rigid_slabs(W, stone, edges):
    """Each stone slab, split by the bone leading each vertex, moves as one piece: every part takes its mean weights.
    Then SLAB_BLEND passes inside the slab only, so the seam between two parts of one slab is a short blend."""
    m = len(stone)
    comp = components(stone, edges, m)
    ids, sizes = np.unique(comp[comp >= 0], return_counts=True)
    big = np.isin(comp, ids[sizes >= SLAB_MIN])
    slab = np.where(big, comp, -1)
    part = np.where(slab >= 0, slab * 64 + np.argmax(W, 1), -1)
    out = W.copy()
    pids, inv = np.unique(part, return_inverse=True)
    for k, pid in enumerate(pids):
        if pid >= 0:
            sel = inv == k
            out[sel] = W[sel].mean(0)
    inside = (slab[edges[:, 0]] == slab[edges[:, 1]]) & (slab[edges[:, 0]] >= 0)
    u, v = both_ways(edges[inside])
    touched = np.zeros(m, bool)
    touched[u] = True
    for _ in range(SLAB_BLEND):
        out[touched] = (0.5 * out + 0.5 * neighbour_mean(out, u, v, m))[touched]
    out /= np.maximum(out.sum(1, keepdims=True), 1e-12)
    print("SLABS %d slabs (%d flecks left smooth), %d rigid parts, %d stone vertices" %
          (int((sizes >= SLAB_MIN).sum()), int((sizes < SLAB_MIN).sum()), int((pids >= 0).sum()), int(big.sum())))
    print("SLABS largest", sorted(sizes.tolist())[-6:], "of", m)
    return out, part


def geodesic_region(gw, edges, D, allow, names, by):
    """Which bones each welded vertex may take weight from, measured along the surface rather than through the air.
    The Titan's hand hangs by its knee and its arm lies against the back boulder, so the nearest bone in a straight line
    is often the wrong limb. Each bone is seeded with the closest fifth of the vertices it is nearest to, every vertex
    takes the bone it is reached from first across the welded mesh (edge-length shortest paths), and it may then blend
    only with that bone, its parent and its children. A shell the paths never reach (a loose plate) takes the bone
    nearest to the shell as a whole."""
    m, nb = D.shape
    Dm = np.where(allow, D, np.inf)
    near = np.argmin(Dm, 1)
    dn = Dm[np.arange(m), near]
    dist, lab = np.full(m, np.inf), near.copy()
    for j in range(nb):
        own = near == j
        if own.any():
            seed = own & (dn <= np.percentile(dn[own], 20))
            dist[seed] = dn[seed]
    u, v = both_ways(edges)
    length = np.linalg.norm(gw[u] - gw[v], axis=1)
    for it in range(5000):
        cand = dist[u] + length
        best = dist.copy()
        np.minimum.at(best, v, cand)
        better = (cand < dist[v] - 1e-9) & (cand <= best[v])
        if not better.any():
            break
        lab[v[better]] = lab[u[better]]
        dist = best
    loose = ~np.isfinite(dist)
    if loose.any():
        comp = components(loose, edges, m)
        for c in np.unique(comp[loose]):
            sel = comp == c
            lab[sel] = int(np.argmin(np.where(allow[sel], D[sel], 1e3).mean(0)))
    near_ok = np.eye(nb, dtype=bool)
    for j, k in enumerate(names):
        p = by[k]["parent"]
        if p in names:
            near_ok[j, names.index(p)] = near_ok[names.index(p), j] = True
    moved = int((lab != near).sum())
    print("GEODESIC %d passes, %d of %d vertices change bone from the straight-line nearest, %d on loose shells" %
          (it, moved, m, int(loose.sum())))
    return near_ok[lab]


def weights(obj, bones):
    me = obj.data
    n = len(me.vertices)
    co = np.empty(n * 3)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    faces = [tuple(p.vertices) for p in me.polygons]
    weld = weld_of(co)
    m = weld.max() + 1
    gw = np.zeros((m, 3))
    gw[weld] = np.stack([co[:, 0], co[:, 2], -co[:, 1]], 1)  # back to glTF, where skeleton.json lives
    edges = welded_edges(weld, faces)
    names = [b["name"] for b in bones if b["name"] != "Root"]
    by = {b["name"]: b for b in bones}
    H = {k: np.array(by[k]["head"]) for k in names}
    T = {k: np.array(by[k]["tail"]) for k in names}
    D = np.stack([seg(gw, H[k], T[k])[0] for k in names], 1)
    allow = np.ones_like(D, bool)
    owned = np.zeros(m, bool)
    for k, (parent, radius) in SECONDARY.items():
        d, t = seg(gw, H[k], T[k])
        own = (d < radius) & (t > 0.05)
        owned |= own
        j, pj = names.index(k), names.index(parent)
        allow[~own, j] = False
        keep = np.zeros(len(names), bool)
        keep[[j, pj]] = True
        allow[own] &= keep
        print("SECONDARY %s %d welded vertices" % (k, int(own.sum())))
    for j, k in enumerate(names):
        if k.startswith("L_"):
            allow[:, j] &= gw[:, 0] > MID_X - SIDE_X
        if k.startswith("R_"):
            allow[:, j] &= gw[:, 0] < MID_X + SIDE_X
    allow &= geodesic_region(gw, edges, D, allow, names, by)
    W = np.where(allow, 1.0 / np.maximum(D, 0.01) ** POWER, 0.0)
    W /= np.maximum(W.sum(1, keepdims=True), 1e-12)
    W = smooth(W, edges, allow)
    stone = stone_label(obj, weld, edges) & ~owned  # the column and antler already follow their own bone whole
    W, part = rigid_slabs(W, stone, edges)
    keep = np.zeros_like(W)
    top = np.argsort(-W, 1)[:, :4]
    rows = np.arange(m)[:, None]
    keep[rows, top] = W[rows, top]
    keep /= np.maximum(keep.sum(1, keepdims=True), 1e-12)
    keep[keep < 0.03] = 0
    keep /= np.maximum(keep.sum(1, keepdims=True), 1e-12)
    q = np.round(keep[weld] * 512).astype(int)
    for j, k in enumerate(names):
        vg = obj.vertex_groups.new(name=k)
        col = q[:, j]
        for val in np.unique(col[col > 0]):
            vg.add(np.nonzero(col == val)[0].tolist(), val / 512.0, "REPLACE")
    print("WEIGHTS %d verts (%d welded), max influences %d" % (n, m, int((keep > 0).sum(1).max())))
    return stone[weld], part[weld]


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


def split(obj):
    """Recursive bisection of face centres along the longest axis until every chunk is at most CHUNK triangles."""
    me = obj.data
    cen = np.array([p.center[:] for p in me.polygons])
    chunk = np.zeros(len(cen), int)
    nxt = 0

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
    cut(np.arange(len(cen)))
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
        print("CHUNK %s %d tris" % (o.name, tris(o)))
    return out


def stage():
    sc = bpy.context.scene
    try:
        sc.render.engine = "BLENDER_EEVEE"
    except TypeError:
        sc.render.engine = "BLENDER_EEVEE_NEXT"
    sc.render.resolution_x = sc.render.resolution_y = 800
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


def render(sc, co, shots, prefix, tag):
    for name, target, d, scale in shots:
        co.data.ortho_scale = scale
        co.location = target + d * 6
        co.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(OUT, "%s_%s_%s.png" % (prefix, tag, name))
        bpy.ops.render.render(write_still=True)


# Gate poses: bone -> (Blender world axis, degrees), turned about the bone's own joint. Blender: +X the Titan's left,
# -Y its front, +Z up. An arm hanging down swings forward under a negative turn about X.
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
POSES = {
    "reach": {"L_Clavicle": (X, -10), "L_UpperArm": (X, -65), "L_Forearm": (X, -25), "L_Hand": (X, -15),
              "R_UpperArm": (X, 25), "Spine3": (X, -6)},
    "stomp": {"R_Thigh": (X, -50), "R_Shin": (X, 55), "R_Foot": (X, -15), "Spine2": (Y, -6), "L_UpperArm": (Y, -15)},
    "crouch": {"Hips": (X, -12), "L_Thigh": (X, -35), "R_Thigh": (X, -35), "L_Shin": (X, 55), "R_Shin": (X, 55),
               "L_Foot": (X, -20), "R_Foot": (X, -20), "Spine2": (X, -10), "Neck": (X, 15)},
    "turn": {"Neck": (Z, 25), "Head": (Z, 15), "Chest": (Z, 8), "Column": (Y, 10), "Antler": (X, -8)},
    "grab": {"L_Fingers": (X, 55), "L_Hand": (X, 25), "R_Fingers": (Y, -45), "R_Hand": (Y, -20), "R_Forearm": (X, -20)},
}


def ordered(arm):
    out, seen = [], set()

    def visit(b):
        if b.name in seen:
            return
        if b.parent:
            visit(b.parent)
        seen.add(b.name)
        out.append(b)
    for b in arm.pose.bones:
        visit(b)
    return out


def pose(arm, spec):
    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = (1, 0, 0, 0)
    bpy.context.view_layer.update()
    for pb in ordered(arm):
        if pb.name not in spec:
            continue
        axis, deg = spec[pb.name]
        head = (arm.matrix_world @ pb.matrix).to_translation()
        turn = Matrix.Translation(head) @ Matrix.Rotation(math.radians(deg), 4, axis) @ Matrix.Translation(-head)
        pb.matrix = arm.matrix_world.inverted() @ turn @ arm.matrix_world @ pb.matrix
        bpy.context.view_layer.update()


def class_views(chunks, arm, stone, part, sc, co, shots):
    """Tint every chunk by class: root brown, stone in slab flecks light grey, each rigid part its own shade."""
    rng = np.random.default_rng(3)
    shade = {}
    mat = bpy.data.materials.new("MAT_review")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(nd for nd in nt.nodes if nd.type == "BSDF_PRINCIPLED")
    at = nt.nodes.new("ShaderNodeVertexColor")
    at.layer_name = "review"
    nt.links.new(at.outputs[0], bsdf.inputs["Base Color"])
    for c in chunks:
        me = c.data
        src = np.empty(len(me.vertices), int)
        me.attributes["src_index"].data.foreach_get("value", src)
        vals = np.zeros((len(src), 4))
        vals[:, 3] = 1
        vals[:, :3] = np.where(stone[src][:, None], [0.8, 0.8, 0.8], [0.45, 0.22, 0.1])
        for i, p in enumerate(part[src]):
            if p >= 0:
                if p not in shade:
                    shade[p] = 0.3 + 0.6 * rng.random(3)
                vals[i, :3] = shade[p]
        ca = me.color_attributes.new("review", "FLOAT_COLOR", "POINT")
        ca.data.foreach_set("color", vals.ravel())
        me.materials.clear()
        me.materials.append(mat)
    for tag in ("rest", "stomp"):
        pose(arm, POSES.get(tag, {}))
        render(sc, co, shots, "class", tag)


def main():
    bones = json.load(open(SKEL))["bones"]
    obj = load()
    stone, part = weights(obj, bones)
    obj.data.attributes.new("src_index", "INT", "POINT").data.foreach_set("value", np.arange(len(obj.data.vertices)))
    arm = armature(bones)
    chunks = split(obj)
    for c in chunks:
        c.parent = arm
        md = c.modifiers.new("Armature", "ARMATURE")
        md.object = arm
    sc, co = stage()
    pts = np.concatenate([np.array([v.co[:] for v in c.data.vertices]) for c in chunks])
    lo, hi = Vector(pts.min(0)), Vector(pts.max(0))
    cen, full = (lo + hi) / 2, max(hi - lo) * 1.1
    headc = arm.matrix_world @ arm.data.bones["Head"].head_local
    handc = arm.matrix_world @ arm.data.bones["L_Hand"].head_local
    shots = [("side", cen, Vector((1, 0, 0)), full), ("q1", cen, Vector((0.7, -0.7, 0.25)).normalized(), full),
             ("front", cen, Vector((0.05, -1, 0.08)).normalized(), full),
             ("head", headc, Vector((0.3, -1, 0.15)).normalized(), full * 0.4),
             ("hand", handc, Vector((0.6, -0.8, 0.1)).normalized(), full * 0.45)]
    # src_index is a custom integer attribute, which the glTF exporter leaves out unless asked; it maps chunk
    # vertices back to the class labels for the review views after export
    pose(arm, {})
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "%s_rig.blend" % STEM))
    bpy.ops.object.select_all(action="DESELECT")
    for o in [arm] + chunks:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "%s_rig.glb" % STEM), use_selection=True, export_skins=True,
                              export_animations=False, export_yup=True)
    json.dump({"source": os.path.basename(SRC), "ratio": RATIO, "armature": arm.name,
               "bones": [b["name"] for b in bones],
               "stone_fraction": round(float(stone.mean()), 3),
               "chunks": [{"name": c.name, "tris": tris(c)} for c in chunks]},
              open(os.path.join(OUT, "manifest.json"), "w"), indent=1)
    print("EXPORTED", len(chunks), "chunks")
    render(sc, co, shots, "pose", "rest")
    for tag, spec in POSES.items():
        pose(arm, spec)
        render(sc, co, shots, "pose", tag)
    class_views(chunks, arm, stone, part, sc, co, shots[:3])
    print("DONE", STEM, len(chunks), "chunks")


main()
