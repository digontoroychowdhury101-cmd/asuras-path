"""Rig a Sovereign Wu sculpt for Roblox: skinned robes and body, with her owned props each riding its own bone whole.

    Blender -b --factory-startup --python tools/blender/boss_import/rig_sorceress.py -- GLB FITDIR OUTDIR [RATIO]

FITDIR holds fit_sorceress.py's skeleton.json and roles.npy (a role per source face). The sibling of rig_colossus.py
(Titan); its weight helpers are copied from there, since that script runs on import.

1. Decimate the whole sculpt once (collapse, UV seams kept, triangulated) to RATIO, chosen from decimate_study.py's
   matched renders (supplied boss sculpts only). Decimating before any cut keeps the fused joins (the robe charm, the
   staff in the hand, the fan on the shoulders) closed.
2. Every decimated face takes the role of the source face nearest its centre (a KD-tree over the source centres); a
   vertex takes the role most of its faces have.
3. Phase 2 only: the sculpt holds three bloodflame orbs where the concept has five, so two are copied from the supplied
   ones (BloodOrb_04 mirrors 02 across the midline, BloodOrb_05 copies 01 behind her). Their bones are added.
4. Weights: a rigid vertex weighs 1.0 on its role's bone. Skin vertices weigh as on the Titan: inverse cube of the
   distance to each skin bone, allowed only along the surface region each bone reaches first (geodesic), L_ bones never
   on her right and R_ never on her left, 60 Laplacian passes over the welded surface, top four kept, 1/512 steps.
5. One armature ARM_<stem>; chunks of at most CHUNK triangles by recursive bisection; OUTDIR/<stem>_rig.blend, .glb
   and manifest.json (bones, chunk triangles, prop rest frames in glTF units).
6. Pose gate renders: rest, cast (left hand up), staff (right arm raises the staff), turn (head and chest), sway
   (robe and sleeve chains), each bone turned about a world axis at its own joint, as BossBones turns them.
"""
import json
import math
import os
import sys

import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from weld_first import weld_first
from mathutils.kdtree import KDTree

argv = sys.argv[sys.argv.index("--") + 1:]
SRC, FIT, OUT = (os.path.abspath(a) for a in argv[:3])
RATIO = float(argv[3]) if len(argv) > 3 else 0.3
STEM = os.path.splitext(os.path.basename(SRC))[0].replace("-PBR", "").replace("-", "")
os.makedirs(OUT, exist_ok=True)
CHUNK = 18000
MID_X = 0.0
SIDE_X = 0.05
POWER = 3
SMOOTH_PASSES = 60


def g2b(p):
    """glTF (x, y up, z face) to Blender (x, -z, y)."""
    return Vector((p[0], -p[2], p[1]))


def b2g(co):
    return np.stack([co[:, 0], co[:, 2], -co[:, 1]], 1)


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
    weld_first(obj)
    me = obj.data
    src_cen = np.array([p.center[:] for p in me.polygons])
    before = tris(obj)
    mod = obj.modifiers.new("dec", "DECIMATE")
    mod.decimate_type = "COLLAPSE"
    mod.ratio = RATIO
    mod.use_collapse_triangulate = True
    mod.delimit = {"UV"}
    bpy.ops.object.modifier_apply(modifier=mod.name)
    print("DECIMATE %d -> %d tris" % (before, tris(obj)))
    return obj, src_cen


def face_roles(obj, src_cen, src_role):
    kd = KDTree(len(src_cen))
    for i, c in enumerate(src_cen):
        kd.insert(c, i)
    kd.balance()
    role = np.array([src_role[kd.find(p.center)[1]] for p in obj.data.polygons])
    return role


def copy_orbs(obj, role, roles, bones):
    """Phase 2: two more bloodflame orbs from the supplied three."""
    if "BloodOrb_01" not in roles:
        return role
    plan = [("BloodOrb_04", "BloodOrb_02", "mirror"), ("BloodOrb_05", "BloodOrb_01", "behind")]
    by = {b["name"]: b for b in bones}
    for new, src, how in plan:
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        bm.faces.ensure_lookup_table()
        k = roles.index(src)
        faces = [bm.faces[i] for i in np.nonzero(role == k)[0]]
        dup = bmesh.ops.duplicate(bm, geom=faces)
        verts = [g for g in dup["geom"] if isinstance(g, bmesh.types.BMVert)]
        nf = [g for g in dup["geom"] if isinstance(g, bmesh.types.BMFace)]
        c = Vector(np.mean([v.co[:] for v in verts], 0))
        if how == "mirror":
            target = Vector((-c.x, c.y, c.z))
            for v in verts:
                v.co.x = -v.co.x
            bmesh.ops.reverse_faces(bm, faces=nf)
            target = None
        else:
            target = Vector((0.0, 0.40, 0.42))  # Blender: behind her (+Y is her back), at chest height
            for v in verts:
                v.co += target - c
        cen = np.mean([v.co[:] for v in verts], 0) if target is None else np.array(target)
        nfaces = len(nf)
        bm.to_mesh(obj.data)
        bm.free()
        roles.append(new)
        role = np.concatenate([role, np.full(nfaces, len(roles) - 1)])
        g = [cen[0], cen[2], -cen[1]]
        bones.append({"name": new, "parent": "Root", "head": [round(float(a), 4) for a in g],
                      "tail": [round(float(g[0]), 4), round(float(g[1] + 0.08), 4), round(float(g[2]), 4)], "rigid": new})
        print("COPY %s from %s (%s), %d faces" % (new, src, how, nfaces))
    obj.data.update()
    return role


def weld_of(co):
    key = np.round(co * 1e5).astype(np.int64)
    _, weld = np.unique(key, axis=0, return_inverse=True)
    return weld.ravel()


def seg(p, a, b):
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


def components(mask, edges, m):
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


def geodesic_region(gw, edges, D, allow, names, by):
    """rig_colossus.geodesic_region: each vertex blends only with the bone it is reached from first across the welded
    surface, that bone's parent and its children."""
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
    print("GEODESIC %d passes, %d of %d vertices off their straight-line bone, %d on loose shells" %
          (it, int((lab != near).sum()), m, int(loose.sum())))
    return near_ok[lab]


def weights(obj, bones, role, roles):
    me = obj.data
    n = len(me.vertices)
    co = np.empty(n * 3)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    faces = [tuple(p.vertices) for p in me.polygons]
    weld = weld_of(co)
    m = weld.max() + 1
    gw = np.zeros((m, 3))
    gw[weld] = b2g(co)
    edges = welded_edges(weld, faces)
    # role per welded vertex: the role most of its faces carry (-1 skin)
    votes = {}
    for f, r in zip(faces, role):
        for i in f:
            votes.setdefault(weld[i], []).append(r)
    vrole = np.full(m, -1)
    for w, rs in votes.items():
        vals, cnt = np.unique(rs, return_counts=True)
        vrole[w] = vals[np.argmax(cnt)]
    by = {b["name"]: b for b in bones}
    rigid_bone = {b["rigid"]: b["name"] for b in bones if b.get("rigid")}
    names = [b["name"] for b in bones if b["name"] != "Root"]
    skin = [k for k in names if not by[k].get("rigid") and k != "HaloRoot"]
    S = [names.index(k) for k in skin]
    H = {k: np.array(by[k]["head"]) for k in skin}
    T = {k: np.array(by[k]["tail"]) for k in skin}
    body = vrole < 0
    D = np.stack([seg(gw, H[k], T[k])[0] for k in skin], 1)
    allow = np.ones_like(D, bool)
    for j, k in enumerate(skin):
        if k.startswith("L_"):
            allow[:, j] &= gw[:, 0] > MID_X - SIDE_X
        if k.startswith("R_"):
            allow[:, j] &= gw[:, 0] < MID_X + SIDE_X
    be = edges[body[edges[:, 0]] & body[edges[:, 1]]]
    allow &= geodesic_region(gw, be, D, allow, skin, by)
    # a vertex the masks cut off from every bone kept no weight and exported on glTF's neutral_bone, outside the Root
    # (Hester P1, 19 back-waist vertices, found 11 Dec): let it follow its nearest bone instead
    lost = ~allow.any(1)
    allow[lost, D[lost].argmin(1)] = True
    print("UNREACHED %d welded vertices -> nearest bone" % int(lost.sum()))
    Ws = np.where(allow, 1.0 / np.maximum(D, 0.01) ** POWER, 0.0)
    Ws /= np.maximum(Ws.sum(1, keepdims=True), 1e-12)
    u, v = both_ways(be)
    for _ in range(SMOOTH_PASSES):
        Ws = 0.5 * Ws + 0.5 * neighbour_mean(Ws, u, v, m)
        Ws = np.where(allow, Ws, 0.0)
        Ws /= np.maximum(Ws.sum(1, keepdims=True), 1e-12)
    W = np.zeros((m, len(names)))
    W[:, S] = Ws
    for k, rname in enumerate(roles):
        sel = vrole == k
        W[sel] = 0
        W[sel, names.index(rigid_bone[rname])] = 1.0
        print("RIGID %-14s -> %-14s %6d welded vertices" % (rname, rigid_bone[rname], int(sel.sum())))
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
    print("WEIGHTS %d verts (%d welded), max influences %d, rigid %d" %
          (n, m, int((keep > 0).sum(1).max()), int((vrole >= 0).sum())))
    return vrole[weld]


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
    """rig_colossus.split: recursive bisection of face centres until every chunk is at most CHUNK triangles."""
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
    me.attributes.new("chunk", "INT", "FACE").data.foreach_set("value", chunk)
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


# Gate poses: bone -> (Blender world axis, degrees) about the bone's own joint. Blender: +X her left, -Y her front,
# +Z up. A hanging arm swings forward under a negative turn about X.
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
POSES = {
    "cast": {"L_UpperArm": (X, -35), "L_Forearm": (X, -25), "L_Hand": (X, -10), "Spine2": (Z, -8), "Neck": (X, 8)},
    "staff": {"R_UpperArm": (X, -30), "R_Forearm": (X, -20), "R_Clavicle": (Y, 8), "Spine2": (X, 6)},
    "turn": {"Neck": (Z, 25), "Head": (Z, 12), "Spine2": (Z, 10), "Spine1": (Z, 6)},
    "sway": {"RobeFront1": (X, 14), "RobeFront2": (X, 10), "RobeBack1": (X, 14), "RobeBack2": (X, 10),
             "RobeLeft1": (Y, -12), "RobeRight1": (Y, -12), "L_Sleeve1": (X, -18), "R_Sleeve1": (X, -18),
             "Hips": (Z, 8)},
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


def class_view(chunks, vrole_by_chunk, roles, sc, co, shots):
    """Tint skin grey and each rigid role its own colour, to check the props and collar came out whole."""
    rng = np.random.default_rng(4)
    shade = 0.25 + 0.7 * rng.random((len(roles), 3))
    mat = bpy.data.materials.new("MAT_review")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(nd for nd in nt.nodes if nd.type == "BSDF_PRINCIPLED")
    at = nt.nodes.new("ShaderNodeVertexColor")
    at.layer_name = "review"
    nt.links.new(at.outputs[0], bsdf.inputs["Base Color"])
    for c, vr in zip(chunks, vrole_by_chunk):
        vals = np.ones((len(vr), 4))
        vals[:, :3] = np.where(vr[:, None] >= 0, shade[np.maximum(vr, 0)], 0.35)
        ca = c.data.color_attributes.new("review", "FLOAT_COLOR", "POINT")
        ca.data.foreach_set("color", vals.ravel())
        c.data.materials.clear()
        c.data.materials.append(mat)
    render(sc, co, shots, "class", "rest")


def main():
    skel = json.load(open(os.path.join(FIT, "skeleton.json")))
    bones, roles = skel["bones"], list(skel["roles"])
    src_role = np.load(os.path.join(FIT, "roles.npy"))
    obj, src_cen = load()
    role = face_roles(obj, src_cen, src_role)
    role = copy_orbs(obj, role, roles, bones)
    vrole = weights(obj, bones, role, roles)
    obj.data.attributes.new("vrole", "INT", "POINT").data.foreach_set("value", vrole)
    arm = armature(bones)
    chunks = split(obj)
    vrole_by_chunk = []
    for c in chunks:
        c.parent = arm
        md = c.modifiers.new("Armature", "ARMATURE")
        md.object = arm
        v = np.empty(len(c.data.vertices), int)
        c.data.attributes["vrole"].data.foreach_get("value", v)
        vrole_by_chunk.append(v)
    sc, co = stage()
    pts = np.concatenate([np.array([v.co[:] for v in c.data.vertices]) for c in chunks])
    lo, hi = Vector(pts.min(0)), Vector(pts.max(0))
    cen, full = (lo + hi) / 2, max(hi - lo) * 1.08
    headc = arm.matrix_world @ arm.data.bones["Head"].head_local
    shots = [("front", cen, Vector((0.05, -1, 0.08)).normalized(), full),
             ("q1", cen, Vector((0.7, -0.7, 0.2)).normalized(), full),
             ("side", cen, Vector((1, 0, 0.05)).normalized(), full),
             ("head", headc + Vector((0, 0, 0.08)), Vector((0.25, -1, 0.12)).normalized(), full * 0.42)]
    pose(arm, {})
    for c in chunks:
        if "vrole" in c.data.attributes:
            c.data.attributes.remove(c.data.attributes["vrole"])
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "%s_rig.blend" % STEM))
    bpy.ops.object.select_all(action="DESELECT")
    for o in [arm] + chunks:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "%s_rig.glb" % STEM), use_selection=True, export_skins=True,
                              export_animations=False, export_yup=True)
    json.dump({"source": os.path.basename(SRC), "ratio": RATIO, "armature": arm.name,
               "bones": [{k: b[k] for k in ("name", "parent", "head", "tail", "rigid")} for b in bones],
               "roles": roles, "chunks": [{"name": c.name, "tris": tris(c)} for c in chunks]},
              open(os.path.join(OUT, "manifest.json"), "w"), indent=1)
    print("EXPORTED", len(chunks), "chunks,", sum(tris(c) for c in chunks), "tris")
    render(sc, co, shots, "pose", "rest")
    for tag, spec in POSES.items():
        pose(arm, spec)
        render(sc, co, shots[:2] + shots[3:], "pose", tag)
    pose(arm, {})
    class_view(chunks, vrole_by_chunk, roles, sc, co, shots[:3])
    print("DONE", STEM, len(chunks), "chunks")


main()
