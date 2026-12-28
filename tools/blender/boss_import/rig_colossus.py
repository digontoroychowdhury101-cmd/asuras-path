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

The split body is closed (11 Dec, t8seam): the `cut` mode, plus seam weight ramps of 0.06 and 0.12 and a whole-island fix,
still left stray stretched faces in all five test poses and see-through no better than the live body. Ramp-zone faces
get dragged by the far bone, and ramp width is not the lever. A clean split needs new geometry at the cuts: a model job.
"""
import json
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from weld_first import weld_first

argv = sys.argv[sys.argv.index("--") + 1:]
SRC, SKEL, OUT = (os.path.abspath(a) for a in argv[:3])
RATIO = float(argv[3]) if len(argv) > 3 and argv[3] not in ("cut", "nocap", "seal") else 0.3
STEM = os.path.splitext(os.path.basename(SRC))[0].replace("-PBR", "").replace("-", "").replace("_rig", "")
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
# The arms own only arm geometry (10 Dec): the right arm hangs against the back boulder, and nearest-bone weights let the
# raised arm drag half the boulder with it. An arm bone may weight a vertex only within ARM_R_UPPER of its upper arm
# or ARM_R_LOWER of its forearm, hand or fingers, and no further than SEAM_BAND inside the shoulder seam (the plane
# through the shoulder joint across the clavicle). Only the upper arm lies against the boulder; the forearm stones and
# fist reach 0.4 from their bones, and a 0.24 limit there cut them loose (they stayed behind as spikes when he raised
# his arms). The limit only removes arm weight, so the wide forearm radius cannot pull the thigh onto the arm.
ARM_CHAIN = ("Clavicle", "UpperArm", "Forearm", "Hand", "Fingers")
ARM_R_UPPER = 0.30
ARM_R_LOWER = 0.45
# The back boulder is one rock on his upper back (10 Dec): spread by distance over Spine1..Chest it sheared along its
# whole face in Strike's 44 degree fold. Every vertex behind BOULDER_Z and above BOULDER_Y that no arm or leg reaches
# follows Chest alone; the smoothing passes put the blend on its rim, where it meets the hips and flanks.
BOULDER_Z = -0.25   # glTF z (face is +z): the spine runs at about -0.13
BOULDER_Y = -0.05   # just above the hip joint
LEG_R = 0.22
SEAM_BAND = 0.10     # keeps the shoulder caps on the arm; at 0.04 about 14k vertices of each cap fell to the torso
TORSO = ("Hips", "Spine1", "Spine2", "Spine3", "Chest", "Neck", "Column")
TORSO_SLAB = 0.5      # a stone slab carrying at least this much torso weight is torso mass: one rigid piece on it
REWEIGHT = SRC.endswith(".blend")  # re-skin an existing rig's chunks in place: no decimation, geometry untouched
CUT = REWEIGHT and "cut" in argv[3:]  # also split the right arm from the back boulder (10 Dec, orchestrator-approved)
CAPS = not ({"nocap", "seal"} & set(argv[3:]))  # 11 Dec: the convex caps poked out at rest and stretched into spikes when posed
# 11 Dec: in place of the backstops, close each side along its own seam. The arm and the boulder were two shells fused
# along two crease lines; cut apart, each is open between its two crease chains. A strip zipped between them lies inside
# the body at rest and turns its stone face to the gap when the arm lifts.
SEAL = CUT and "seal" in argv[3:]
SEAL_ARM = ("R_UpperArm", "R_Forearm", "R_Hand")
SEAL_WIN = 64          # rock window for the strips' UVs, in cells of a 256 grid over the base-colour map
BOULDER_RAMP = next((float(a[5:]) for a in argv[3:] if a.startswith("ramp=")), 0.30)  # the boulder's lower rim up to BOULDER_Y + this follows Spine1..Chest, so the spine fold spreads
SPINE_RAMP = ("Spine1", "Spine2", "Spine3", "Chest")
# The cut. The sculpt welds the hanging right arm to the boulder along one chain of vertices down the back; weights
# alone only move where those faces stretch. Behind the spine (glTF z < RIP_Z) and away from the shoulder hinge, arm
# faces and torso faces get their own vertices and their own weights, and a dark closed backstop inside each side
# fills what opens when the arm lifts. At rest nothing moves, so the rest pose and the normal bake are unchanged.
RIP_Z = -0.13
RIP_SHOULDER_R = 0.15  # the shoulder keeps its blended hinge within this of the R_UpperArm head
BACKSTOP_BONES = ("R_UpperArm", "R_Forearm", "R_Hand")
BACKSTOP_ADJ = 0.12    # torso vertices this close to the arm bound the boulder's backstop
BACKSTOP_K = 0.85      # first shrink toward each piece's core; tightened until no backstop shows at rest
BACKSTOP_SHOWN = 0.005  # most backstop faces whose outward ray may miss the body at rest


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
    weld_first(obj)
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


def rigid_slabs(W, stone, edges, tcols):
    """Each stone slab, split by the bone leading each vertex, moves as one piece: every part takes its mean weights.
    Then SLAB_BLEND passes inside the slab only, so the seam between two parts of one slab is a short blend.
    A torso slab (TORSO_SLAB of its weight on torso bones, as the back boulder) is not split: it is one piece on the
    torso bones alone, since a slab split between the chest and an arm tears along the split when the arm rises."""
    m = len(stone)
    comp = components(stone, edges, m)
    ids, sizes = np.unique(comp[comp >= 0], return_counts=True)
    big = np.isin(comp, ids[sizes >= SLAB_MIN])
    slab = np.where(big, comp, -1)
    part = np.where(slab >= 0, slab * 64 + np.argmax(W, 1), -1)
    W = W.copy()
    tshare = W[:, tcols].sum(1)
    torso_slabs = [s for s in ids[sizes >= SLAB_MIN] if tshare[slab == s].mean() >= TORSO_SLAB]
    for s in torso_slabs:
        sel = slab == s
        W[sel] = np.where(tcols, W[sel], 0.0)
        W[sel] /= np.maximum(W[sel].sum(1, keepdims=True), 1e-12)
        part[sel] = s * 64 + 63
    print("SLABS %d torso slabs (%d stone vertices) held whole on the torso" % (
        len(torso_slabs), int(np.isin(slab, torso_slabs).sum())))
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


def side_weights(W, weld, rip, edges, rcols, D):
    """Inside the cut zone every vertex follows its own side only: the arm side the right arm chain, the torso side
    everything else. A vertex already led by its side's bones keeps its weights without the other side's; the rest
    take the mean of their same-side neighbours, filled outward, so no face on either side mixes arm and torso bones
    (11 Dec: the spatial arm capsule disagreed with the face sides and stretched 900+ faces into shards)."""
    m = len(W)
    sw = np.zeros(m, int)
    sw[weld] = rip
    u, v = both_ways(edges)
    W = W.copy()
    for lab, cols in ((1, rcols), (2, ~rcols)):
        sel = sw == lab
        ok = sel & (W[:, cols].sum(1) >= 0.5)
        W[sel] = np.where(cols, W[sel], 0.0)
        W[sel & ~ok] = 0.0
        for _ in range(500):
            empty = sel & (W.sum(1) < 1e-9)
            if not empty.any():
                break
            F = neighbour_mean(W, u, v, m)
            got = empty & (F[:, cols].sum(1) > 1e-9)
            if not got.any():
                break
            W[got] = np.where(cols, F[got], 0.0)
        empty = sel & (W.sum(1) < 1e-9)  # an isolated shell: its own side's nearest bone
        W[np.nonzero(empty)[0], np.argmin(np.where(cols, D[empty], np.inf), 1)] = 1.0
        W[sel] /= W[sel].sum(1, keepdims=True)
        for _ in range(SMOOTH_PASSES):
            S = 0.5 * W + 0.5 * neighbour_mean(W, u, v, m)
            S = np.where(cols, S, 0.0)
            fill = sel & ~ok  # kept rows hold rigid_slabs' even per-part weights; only the filled ones smooth
            W[fill] = S[fill] / np.maximum(S[fill].sum(1, keepdims=True), 1e-12)
        print("RIP %s side: %d welded vertices, %d kept their weights, %d filled from their neighbours" % (
            "arm" if lab == 1 else "torso", int(sel.sum()), int(ok.sum()), int((sel & ~ok).sum())))
    return W


def weights(obj, bones, rip=None):
    me = obj.data
    n = len(me.vertices)
    co = np.empty(n * 3)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    faces = [tuple(p.vertices) for p in me.polygons]
    # with a cut, the two sides of it never share a welded vertex, so their weights stay apart
    weld = weld_of(co if rip is None else np.c_[co, rip])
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
    for side in "LR":
        up = seg(gw, H[side + "_UpperArm"], T[side + "_UpperArm"])[0]
        lo = np.stack([seg(gw, H[side + "_" + k], T[side + "_" + k])[0] for k in ("Forearm", "Hand", "Fingers")], 1).min(1)
        n_seam = H[side + "_UpperArm"] - H[side + "_Clavicle"]
        seam = (gw - H[side + "_UpperArm"]) @ (n_seam / np.linalg.norm(n_seam))
        arm = ((up < ARM_R_UPPER) | (lo < ARM_R_LOWER)) & (seam > -SEAM_BAND)
        for k in ARM_CHAIN:
            allow[~arm, names.index(side + "_" + k)] = False
        print("ARM %s %d welded vertices may follow the arm" % (side, int(arm.sum())))
    legs = np.stack([seg(gw, H[s + "_" + k], T[s + "_" + k])[0] for s in "LR" for k in ("Thigh", "Shin", "Foot")], 1).min(1)
    armed = allow[:, [names.index(s + "_" + k) for s in "LR" for k in ARM_CHAIN]].any(1)
    boulder = (gw[:, 2] < BOULDER_Z) & (gw[:, 1] > BOULDER_Y) & ~armed & (legs >= LEG_R) & ~owned
    low = boulder & (gw[:, 1] < BOULDER_Y + BOULDER_RAMP)
    allow[boulder & ~low] = np.array(names) == "Chest"
    allow[low] = np.isin(names, SPINE_RAMP)
    print("BOULDER %d welded vertices rigid on Chest, %d on the rim ramp %s" % (
        int((boulder & ~low).sum()), int(low.sum()), "/".join(SPINE_RAMP)))
    tcols = np.isin(names, TORSO)
    lost = ~allow.any(1)  # led by an arm bone that no longer reaches it: the torso takes it
    allow[lost] = tcols & ~np.isin(names, list(SECONDARY))
    print("ARM %d welded vertices left the arms for the torso" % int(lost.sum()))
    W = np.where(allow, 1.0 / np.maximum(D, 0.01) ** POWER, 0.0)
    W /= np.maximum(W.sum(1, keepdims=True), 1e-12)
    W = smooth(W, edges, allow)
    # the column and antler already follow their own bone whole. The boulder's rim stays out of the rigid slabs (11 Dec):
    # held whole, its slab averaged the Spine1..Chest ramp to one weight and the spine fold cracked along the slab's edge
    stone = stone_label(obj, weld, edges) & ~owned & ~low
    W, part = rigid_slabs(W, stone, edges, tcols)
    if rip is not None:
        W = side_weights(W, weld, rip, edges, np.isin(names, ["R_" + k for k in ARM_CHAIN]), D)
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
    return stone[weld], part[weld], q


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
    # the deformation tests for the 10 Dec arm rule: both arms overhead (CairnMaul's raise), and a deep kneel with
    # the spine folded (the posture-break and deathblow kneel)
    "overhead": {"L_Clavicle": (X, -15), "R_Clavicle": (X, -15), "L_UpperArm": (X, -150), "R_UpperArm": (X, -150),
                 "L_Forearm": (X, -20), "R_Forearm": (X, -20)},
    "kneel": {"Hips": (X, -15), "L_Thigh": (X, -70), "R_Thigh": (X, -70), "L_Shin": (X, 110), "R_Shin": (X, 110),
              "L_Foot": (X, -40), "R_Foot": (X, -40), "Spine2": (X, -20), "Spine3": (X, -12), "Neck": (X, 15)},
}
BEAUTY = ("rest", "overhead", "kneel", "reach")  # matched before/after renders in reweight mode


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


def own_views(chunks, arm, q, src_of, names, sc, co, shots):
    """Tint every chunk by the body part leading each vertex: torso blue, right arm red, left arm green, legs yellow,
    head and neck violet. The check for the arm rule: no red or green on the back boulder."""
    tint = {"R_": (0.85, 0.2, 0.15), "L_": (0.2, 0.75, 0.25)}
    mat = bpy.data.materials.new("MAT_own")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(nd for nd in nt.nodes if nd.type == "BSDF_PRINCIPLED")
    at = nt.nodes.new("ShaderNodeVertexColor")
    at.layer_name = "own"
    nt.links.new(at.outputs[0], bsdf.inputs["Base Color"])
    lead = np.argmax(q, 1)
    col = []
    for k in names:
        side = k[:2] if k[:2] in tint and any(k.endswith(a) for a in ARM_CHAIN) else None
        col.append(tint[side] if side else (0.85, 0.8, 0.2) if k[:2] in tint else
                   (0.55, 0.35, 0.8) if k in ("Head", "Neck", "Antler") else (0.25, 0.45, 0.85))
    col = np.array(col)
    for c, src in zip(chunks, src_of):
        vals = np.ones((len(c.data.vertices), 4))
        ok = src >= 0
        vals[ok, :3] = col[lead[src[ok]]]
        ca = c.data.color_attributes.new("own", "FLOAT_COLOR", "POINT")
        ca.data.foreach_set("color", vals.ravel())
        c.data.materials.clear()
        c.data.materials.append(mat)
    for tag in ("rest", "overhead"):
        pose(arm, POSES[tag] if tag in POSES else {})
        render(sc, co, shots, "own", tag)


def reweight(bones, arm, chunks):
    """Re-skin an existing rig's chunks in place. A joined copy of the chunks (loose vertices dropped: the separate
    left the first chunk carrying the whole body's vertices, which nothing renders or exports) takes the weights, which
    are then written back to each chunk by vertex index. Geometry, UVs and materials are untouched."""
    bpy.ops.object.select_all(action="DESELECT")
    copies = []
    for ci, c in enumerate(chunks):
        d = c.copy()
        d.data = c.data.copy()
        d.modifiers.clear()
        d.vertex_groups.clear()
        d.parent = None
        bpy.context.scene.collection.objects.link(d)
        d.data.attributes.new("src_chunk", "INT", "POINT").data.foreach_set("value", [ci] * len(d.data.vertices))
        d.data.attributes.new("src_vi", "INT", "POINT").data.foreach_set("value", np.arange(len(d.data.vertices)))
        copies.append(d)
    for d in copies:
        d.select_set(True)
    bpy.context.view_layer.objects.active = copies[0]
    bpy.ops.object.join()
    tmp = copies[0]
    bpy.ops.object.mode_set(mode="EDIT")
    for _ in range(2):  # edges first, then the vertices they leave bare
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.mesh.delete_loose(use_verts=True, use_edges=True, use_faces=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    n = len(tmp.data.vertices)
    side = None
    if "rip_side" in tmp.data.attributes:
        side = np.empty(n, int)
        tmp.data.attributes["rip_side"].data.foreach_get("value", side)
    stone, part, q = weights(tmp, bones, side)
    sc_, sv = np.empty(n, int), np.empty(n, int)
    tmp.data.attributes["src_chunk"].data.foreach_get("value", sc_)
    tmp.data.attributes["src_vi"].data.foreach_get("value", sv)
    names = [b["name"] for b in bones if b["name"] != "Root"]
    src_of = []
    for ci, c in enumerate(chunks):
        sel = np.nonzero(sc_ == ci)[0]
        src = np.full(len(c.data.vertices), -1)
        src[sv[sel]] = sel
        src_of.append(src)
        c.vertex_groups.clear()
        for j, k in enumerate(names):
            vg = c.vertex_groups.new(name=k)
            col = q[sel, j]
            for val in np.unique(col[col > 0]):
                vg.add(sv[sel][col == val].tolist(), val / 512.0, "REPLACE")
    bpy.data.objects.remove(tmp)
    print("REWEIGHT %d chunks, %d skinned vertices" % (len(chunks), n))
    return q, src_of, names


def chunk_arrays(c):
    """A chunk's vertex positions (its mesh space is the world's: chunks sit at identity under the armature) and faces."""
    me = c.data
    co = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("co", co)
    lv = np.empty(len(me.loops), int)
    me.loops.foreach_get("vertex_index", lv)
    ls = np.empty(len(me.polygons), int)
    me.polygons.foreach_get("loop_start", ls)
    lt = np.empty(len(me.polygons), int)
    me.polygons.foreach_get("loop_total", lt)
    return co.reshape(-1, 3), lv, ls, lt


def to_gltf(co):
    return np.stack([co[:, 0], co[:, 2], -co[:, 1]], 1)


def in_zone(gw, H):
    return (gw[:, 2] < RIP_Z) & (np.linalg.norm(gw - H["R_UpperArm"], axis=1) >= RIP_SHOULDER_R)


def face_sides(chunks, q, src_of, names):
    """Arm side (True) or torso side per face of every chunk: half or more of its vertices' weight on the right arm
    chain. Then one arm piece and one torso piece only: arm islands left on the torso go to the torso, torso islands
    inside the arm go to the arm, so no stone leaves with the wrong side."""
    rc = np.isin(names, ["R_" + k for k in ARM_CHAIN])
    share = q[:, rc].sum(1) / 512.0
    cos, fv, fside, nfaces = [], [], [], []
    off = 0
    for c, src in zip(chunks, src_of):
        co, lv, ls, lt = chunk_arrays(c)
        vs = np.where(src >= 0, share[np.maximum(src, 0)], 0.0)
        f = np.repeat(np.arange(len(ls)), lt)
        fside.append(np.bincount(f, weights=vs[lv], minlength=len(ls)) / np.maximum(lt, 1) >= 0.5)
        fv.append(lv[ls] + off)  # each face's first vertex names its piece
        ring = np.stack([lv, lv[np.where(np.arange(len(lv)) + 1 < ls[f] + lt[f], np.arange(len(lv)) + 1, ls[f])]], 1)
        cos.append(co)
        nfaces.append((ring + off, f))
        off += len(co)
    weld = weld_of(np.concatenate(cos))
    m = weld.max() + 1
    side = np.concatenate(fside)
    first = weld[np.concatenate(fv)]
    fo = np.cumsum([0] + [len(x) for x in fside])
    for want in (True, False):
        e = np.concatenate([weld[r][side[fo[k] + ff] == want] for k, (r, ff) in enumerate(nfaces)])
        e = np.unique(np.sort(e[e[:, 0] != e[:, 1]], 1), axis=0)
        used = np.zeros(m, bool)
        used[first[side == want]] = True
        used[e.ravel()] = True
        lab = components(used, e, m)
        fl = lab[first]
        ids, cnt = np.unique(fl[side == want], return_counts=True)
        stray = (side == want) & (fl != ids[np.argmax(cnt)])
        side[stray] = not want
        print("RIP %s side: %d pieces, %d faces moved to the other side" % ("arm" if want else "torso", len(ids), int(stray.sum())))
    return np.split(side, fo[1:-1])


def rip(chunks, sides, H):
    """Give arm faces their own vertices wherever they share one with torso faces (the welded chain down the back),
    and mark each vertex: 1 arm side or 2 torso side inside the cut zone, 0 elsewhere (both sides blend as before)."""
    total = 0
    for c, fs in zip(chunks, sides):
        n0 = len(c.data.vertices)
        if fs.any() and not fs.all():
            bpy.ops.object.select_all(action="DESELECT")
            c.select_set(True)
            bpy.context.view_layer.objects.active = c
            bpy.ops.object.mode_set(mode="EDIT")
            bpy.ops.mesh.select_mode(type="FACE")
            bpy.ops.mesh.select_all(action="DESELECT")
            bpy.ops.object.mode_set(mode="OBJECT")
            c.data.polygons.foreach_set("select", fs.tolist())
            bpy.ops.object.mode_set(mode="EDIT")
            bpy.ops.mesh.split()
            bpy.ops.object.mode_set(mode="OBJECT")
            # the split can reorder the face list (two reviewers, 11 Dec); the split faces stay selected, so read the sides back
            want = int(fs.sum())
            fs = np.zeros(len(c.data.polygons), bool)
            c.data.polygons.foreach_get("select", fs)
            assert int(fs.sum()) == want, (c.name, want, int(fs.sum()))
        co, lv, ls, lt = chunk_arrays(c)
        f = np.repeat(np.arange(len(ls)), lt)
        on_arm = np.zeros(len(co), bool)
        on_arm[lv[fs[f]]] = True
        lab = np.where(on_arm, 1, 2)
        lab[~in_zone(to_gltf(co), H)] = 0
        if "rip_side" in c.data.attributes:
            c.data.attributes.remove(c.data.attributes["rip_side"])
        c.data.attributes.new("rip_side", "INT", "POINT").data.foreach_set("value", lab)
        total += len(co) - n0
    print("RIP %d vertices duplicated along the arm-torso join" % total)


def dark_texel(img):
    """UV of the darkest flat 17x17 texel block of the base-colour map: where every backstop face samples."""
    w, h = img.size
    px = np.empty(w * h * 4, np.float32)
    img.pixels.foreach_get(px)
    lum = px.reshape(h, w, 4)[:, :, :3].mean(2).astype(np.float64)
    r = 8
    k = 2 * r + 1

    def box(a):
        c = np.pad(a, ((r + 1, r), (r + 1, r)), mode="edge").cumsum(0).cumsum(1)
        return (c[k:, k:] - c[:-k, k:] - c[k:, :-k] + c[:-k, :-k]) / (k * k)
    mean = box(lum)
    var = box(lum * lum) - mean * mean
    score = mean + 2.0 * np.sqrt(np.maximum(var, 0))
    score[:k, :] = score[-k:, :] = score[:, :k] = score[:, -k:] = 9
    row, col = np.unravel_index(np.argmin(score), score.shape)
    print("BACKSTOP texel block at %d,%d: mean %.3f, sd %.3f" % (col, row, mean[row, col], math.sqrt(max(var[row, col], 0))))
    return np.array([(col + 0.5) / w, (row + 0.5) / h]), 4.0 / w


def backstops(chunks, q, src_of, names, H, T, arm):
    """Closed dark hulls inside the arm (one per bone) and inside the boulder behind it, each skinned like the nearest
    surface vertex of its own side, shrunk until no face of theirs shows at rest (a ray out along each face's normal
    must meet the body). When the arm lifts, the opening shows them instead of the sky. Joined into the smallest chunk."""
    import bmesh
    from mathutils.bvhtree import BVHTree
    from mathutils.kdtree import KDTree

    def kd(pts):
        t = KDTree(len(pts))
        for i, p in enumerate(pts):
            t.insert(p, i)
        t.balance()
        return t

    def hull(pts):
        bm = bmesh.new()
        vs = [bm.verts.new(p) for p in pts]
        bmesh.ops.convex_hull(bm, input=vs)
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")  # points inside the hull
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
        bm.verts.index_update()
        P = np.array([v.co[:] for v in bm.verts])
        tri = np.array([[v.index for v in f.verts] for f in bm.faces])
        bm.free()
        return P, tri
    gws, sides, rows = [], [], []
    for c, src in zip(chunks, src_of):
        co = chunk_arrays(c)[0]
        lab = np.empty(len(co), int)
        c.data.attributes["rip_side"].data.foreach_get("value", lab)
        ok = src >= 0
        gws.append(to_gltf(co)[ok])
        sides.append(lab[ok])
        rows.append(src[ok])
    gw, side, row = np.concatenate(gws), np.concatenate(sides), np.concatenate(rows)
    lead = np.argmax(q[row], 1)
    pieces = []
    for b in BACKSTOP_BONES:
        sel = (side == 1) & (lead == names.index(b))
        if sel.sum() >= 50:
            a, t = H[b], T[b]
            core = lambda p, a=a, t=t: a + np.clip(((p - a) @ (t - a)) / ((t - a) @ (t - a)), 0, 1)[:, None] * (t - a)
            pieces.append((b, gw[sel], core, 1))
    at = kd(gw[side == 1])
    tz = np.nonzero(side == 2)[0]
    sel = np.zeros(len(gw), bool)
    sel[tz[[at.find(gw[i])[2] < BACKSTOP_ADJ for i in tz]]] = True
    centre = gw[(side == 2) & (gw[:, 2] < BOULDER_Z)].mean(0)
    pieces.append(("boulder", gw[sel], lambda p, c=centre: np.broadcast_to(c, p.shape), 2))
    dg = bpy.context.evaluated_depsgraph_get()
    trees = [BVHTree.FromObject(c, dg) for c in chunks]
    tex = chunks[0].data.materials[0]
    img = next(n for n in tex.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].links[0].from_node.image
    uv0, span = dark_texel(img)
    uvname = chunks[0].data.uv_layers.active.name
    made = []
    for name, pts, core, sd in pieces:
        P0, remap = hull(pts)
        C = P0.mean(0)
        k = BACKSTOP_K
        for it in range(8):
            P = core(P0) + (P0 - core(P0)) * k
            tri = remap.copy()
            nrm = np.cross(P[tri[:, 1]] - P[tri[:, 0]], P[tri[:, 2]] - P[tri[:, 0]])
            flip = (nrm * (P[tri].mean(1) - C)).sum(1) < 0
            tri[flip] = tri[flip][:, ::-1]
            nrm[flip] *= -1
            nrm /= np.maximum(np.linalg.norm(nrm, axis=1, keepdims=True), 1e-12)
            cen = P[tri].mean(1)
            shown = 0
            for p, n in zip(cen, nrm):
                o, d = g2b(p + n * 1e-4), g2b(n)
                if not any(t.ray_cast(o, d, 5.0)[0] is not None for t in trees):
                    shown += 1
            print("BACKSTOP %s: %d points, %d tris, shrink %.2f, %d faces shown at rest" % (
                name, len(pts), len(tri), k, shown))
            if shown <= BACKSTOP_SHOWN * len(tri):
                break
            k *= 0.9
        own = kd(gw[side == sd])
        wq = q[row[side == sd][[own.find(p)[1] for p in P]]]
        me = bpy.data.meshes.new("SM_backstop_" + name)
        me.from_pydata([tuple(g2b(p)) for p in P], [], [tuple(t) for t in tri])
        me.polygons.foreach_set("use_smooth", [True] * len(tri))
        uvl = me.uv_layers.new(name=uvname)
        lv = np.empty(len(me.loops), int)
        me.loops.foreach_get("vertex_index", lv)
        jit = (P - P.min(0)) / np.maximum(np.ptp(P, 0), 1e-9)
        uvl.data.foreach_set("uv", (uv0 + (jit[lv][:, :2] - 0.5) * span).ravel())
        me.materials.append(tex)
        ob = bpy.data.objects.new("SM_backstop_" + name, me)
        bpy.context.scene.collection.objects.link(ob)
        for j, kname in enumerate(names):
            vg = ob.vertex_groups.new(name=kname)
            col = wq[:, j]
            for val in np.unique(col[col > 0]):
                vg.add(np.nonzero(col == val)[0].tolist(), val / 512.0, "REPLACE")
        made.append(ob)
    target = min(chunks, key=tris)
    bpy.ops.object.select_all(action="DESELECT")
    for ob in made:
        ob.select_set(True)
    target.select_set(True)
    bpy.context.view_layer.objects.active = target
    bpy.ops.object.join()
    print("BACKSTOP %d pieces joined into %s, now %d tris" % (len(made), target.name, tris(target)))


def rock_window(chunks):
    """UV centre and half-size of the SEAL_WIN-cell square of the base-colour map that is all mapped surface and closest
    to the map's median stone tone: what every seal strip samples."""
    tex = chunks[0].data.materials[0]
    img = next(n for n in tex.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].links[0].from_node.image
    w, h = img.size
    px = np.empty(w * h * 4, np.float32)
    img.pixels.foreach_get(px)
    g = 256
    lum = px.reshape(h, w, 4)[:, :, :3].mean(2).reshape(g, h // g, g, w // g).mean((1, 3)).astype(np.float64)
    cov = np.zeros((g, g))
    for c in chunks:
        uv = np.empty(len(c.data.loops) * 2)
        c.data.uv_layers.active.data.foreach_get("uv", uv)
        uv = np.clip((uv.reshape(-1, 2) * g).astype(int), 0, g - 1)
        cov[uv[:, 1], uv[:, 0]] = 1
    k = SEAL_WIN

    def box(a):
        s = np.pad(a, ((1, 0), (1, 0))).cumsum(0).cumsum(1)
        return (s[k:, k:] - s[:-k, k:] - s[k:, :-k] + s[:-k, :-k]) / (k * k)
    full, mean = box(cov), box(lum)
    sd = np.sqrt(np.maximum(box(lum * lum) - mean * mean, 0))
    med = float(np.median(lum[cov > 0]))
    score = np.abs(mean - med) + 0.5 * sd + (full < 0.999) * 9
    r, c0 = np.unravel_index(np.argmin(score), score.shape)
    assert full[r, c0] >= 0.999, ("no fully mapped rock window", float(full.max()))
    print("SEAL rock window at cells %d,%d (%d wide): mean %.3f vs median %.3f, sd %.3f, mapped %.3f" % (
        c0, r, k, mean[r, c0], med, sd[r, c0], full[r, c0]))
    return np.array([(c0 + k / 2) / g, (r + k / 2) / g]), k / 2 / g


def seal(chunks, q, src_of, names, H, T):
    """Close each side of the cut along its own seam (SEAL). A seam edge is open with its side's label but shared with
    the other side by position: the crease the rip opened. Per side, the two longest seam chains (the crease lines
    either side of where the arm lay in the boulder) are zipped into one strip. Strip vertices sit on the rim
    vertices and copy their weights, so nothing moves apart; its faces turn away from the arm on the arm side and
    toward it on the torso side; UVs are a planar projection into one rock window of the map at the body's texel
    density; corner normals are the rim's surface normal blended half with the strip's own, so its edge takes the light
    as the rim does. Each strip triangle joins the chunk that owns its first rim vertex."""
    from mathutils.bvhtree import BVHTree
    per, cos, labs = [], [], []
    for ci, (c, src) in enumerate(zip(chunks, src_of)):
        co, lv, ls, lt = chunk_arrays(c)
        lab = np.empty(len(co), int)
        c.data.attributes["rip_side"].data.foreach_get("value", lab)
        f = np.repeat(np.arange(len(ls)), lt)
        nxt = np.where(np.arange(len(lv)) + 1 < ls[f] + lt[f], np.arange(len(lv)) + 1, ls[f])
        fn = np.empty(len(ls) * 3)
        c.data.polygons.foreach_get("normal", fn)
        fa = np.empty(len(ls))
        c.data.polygons.foreach_get("area", fa)
        per.append((co, lv, nxt, f, fn.reshape(-1, 3) * fa[:, None], np.concatenate([src, np.full(len(co) - len(src), -1)])))
        cos.append(co)
        labs.append(lab)
    off = np.cumsum([0] + [len(x) for x in cos])
    allco, alllab = np.concatenate(cos), np.concatenate(labs)
    key = np.round(allco, 5)
    _, pid = np.unique(key, axis=0, return_inverse=True)
    _, lid = np.unique(np.c_[key, alllab], axis=0, return_inverse=True)
    pid, lid = pid.ravel(), lid.ravel()
    nl = lid.max() + 1
    _, rep = np.unique(lid, return_index=True)  # first global vertex of each labelled weld
    nrm = np.zeros((nl, 3))
    ea, eb = [], []
    for ci, (co, lv, nxt, f, fn, src) in enumerate(per):
        g = lv + off[ci]
        np.add.at(nrm, lid[g], fn[f])
        ea.append(g)
        eb.append(lv[nxt] + off[ci])
    ea, eb = np.concatenate(ea), np.concatenate(eb)
    ok = pid[ea] != pid[eb]
    ea, eb = ea[ok], eb[ok]

    def count(ids):
        a, b = np.minimum(ids[ea], ids[eb]), np.maximum(ids[ea], ids[eb])
        k_ = a.astype(np.int64) * (ids.max() + 1) + b
        u, inv, n = np.unique(k_, return_inverse=True, return_counts=True)
        return n[inv.ravel()]
    seam = (count(lid) == 1) & (count(pid) >= 2) & (alllab[ea] == alllab[eb]) & (alllab[ea] > 0)
    nrm /= np.maximum(np.linalg.norm(nrm, axis=1, keepdims=True), 1e-12)
    segs = [(H[b], T[b]) for b in SEAL_ARM]

    def arm_point(p):
        best, bd = None, np.full(len(p), np.inf)
        for a, t in segs:
            s = np.clip(((p - a) @ (t - a)) / ((t - a) @ (t - a)), 0, 1)
            x = a + s[:, None] * (t - a)
            d = np.linalg.norm(p - x, axis=1)
            best = x if best is None else np.where((d < bd)[:, None], x, best)
            bd = np.minimum(bd, d)
        return best
    centre, half = rock_window(chunks)
    uvd = []
    for c in chunks:
        uv = np.empty(len(c.data.loops) * 2)
        c.data.uv_layers.active.data.foreach_get("uv", uv)
        uv = uv.reshape(-1, 2)
        co, lv, ls, lt = chunk_arrays(c)
        t = lv.reshape(-1, 3) if (lt == 3).all() else None
        if t is None:
            continue
        lt3 = np.arange(len(lv)).reshape(-1, 3)
        a3 = np.linalg.norm(np.cross(co[t[:, 1]] - co[t[:, 0]], co[t[:, 2]] - co[t[:, 0]]), axis=1)
        u3 = np.abs(np.cross(uv[lt3[:, 1]] - uv[lt3[:, 0]], uv[lt3[:, 2]] - uv[lt3[:, 0]]))
        m = a3 > 1e-10
        uvd.append(np.sqrt(u3[m] / a3[m]))
    density = float(np.median(np.concatenate(uvd)))
    dg = bpy.context.evaluated_depsgraph_get()
    trees = [BVHTree.FromObject(c, dg) for c in chunks]
    strips = {ci: [] for ci in range(len(chunks))}
    for side in (1, 2):
        sel = seam & (alllab[ea] == side)
        a, b = lid[ea[sel]], lid[eb[sel]]
        adj = {}
        for x, y in zip(a.tolist(), b.tolist()):
            adj.setdefault(x, set()).add(y)
            adj.setdefault(y, set()).add(x)

        def far(s, allowed):
            prev, dist, order = {s: None}, {s: 0}, [s]
            for x in order:
                for y in adj[x]:
                    if y in allowed and y not in prev:
                        prev[y], dist[y] = x, dist[x] + 1
                        order.append(y)
            end = order[-1]
            path = [end]
            while prev[path[-1]] is not None:
                path.append(prev[path[-1]])
            return end, path
        seen, chains = set(), []
        for s in adj:
            if s in seen:
                continue
            comp, st = {s}, [s]
            while st:
                for y in adj[st.pop()]:
                    if y not in comp:
                        comp.add(y)
                        st.append(y)
            seen |= comp
            end, _ = far(s, comp)
            _, path = far(end, comp)  # the component's longest chain
            chains.append(path)
        chains.sort(key=len, reverse=True)
        print("SEAL side %d: %d seam edges in %d chains, longest %s" % (side, int(sel.sum()), len(chains), [len(x) for x in chains[:6]]))
        # the two crease lines: comparable lengths, or the cut opened in some other shape and a zip would fold
        assert len(chains) >= 2 and len(chains[1]) >= 0.5 * len(chains[0]), [len(x) for x in chains[:4]]
        A, B = chains[0], chains[1]
        P = lambda ids: allco[rep[np.array(ids)]]
        if np.linalg.norm(P(A[:1]) - P(B[:1])) + np.linalg.norm(P(A[-1:]) - P(B[-1:])) > \
                np.linalg.norm(P(A[:1]) - P(B[-1:])) + np.linalg.norm(P(A[-1:]) - P(B[:1])):
            B = B[::-1]
        tri, i, j = [], 0, 0
        while i < len(A) - 1 or j < len(B) - 1:
            step_a = j == len(B) - 1 or (i < len(A) - 1 and np.linalg.norm(P([A[i + 1]]) - P([B[j]])) <= np.linalg.norm(P([A[i]]) - P([B[j + 1]])))
            if step_a:
                tri.append((A[i], A[i + 1], B[j]))
                i += 1
            else:
                tri.append((A[i], B[j + 1], B[j]))
                j += 1
        tri = np.array(tri)
        V = allco[rep[tri]]  # Blender space, (n, 3, 3)
        fnrm = np.cross(V[:, 1] - V[:, 0], V[:, 2] - V[:, 0])
        cen = V.mean(1)
        gc = to_gltf(cen)
        out_g = gc - arm_point(gc) if side == 1 else arm_point(gc) - gc
        out = np.stack([out_g[:, 0], -out_g[:, 2], out_g[:, 1]], 1)  # glTF to Blender
        flip = (fnrm * out).sum(1) < 0
        tri[flip] = tri[flip][:, ::-1]
        fnrm[flip] *= -1
        fnrm /= np.maximum(np.linalg.norm(fnrm, axis=1, keepdims=True), 1e-12)
        shown = sum(1 for p, n in zip(cen, fnrm) if not any(
            t.ray_cast(Vector(p + n * 1e-4), Vector(n), 5.0)[0] is not None for t in trees))
        pts = allco[rep[np.unique(tri)]]
        mu = pts.mean(0)
        e = np.linalg.svd(pts - mu, full_matrices=False)[2][:2]
        reach = np.abs((pts - mu) @ e.T).max() * density
        squeeze = min(1.0, half * 0.95 / max(reach, 1e-9))
        print("SEAL side %d: strip of %d tris between chains of %d and %d, %d faces shown at rest, UV squeeze %.2f" % (
            side, len(tri), len(A), len(B), shown, squeeze))
        owner = np.searchsorted(off, rep[tri[:, 0]], side="right") - 1
        for t_, n_, ci in zip(tri, fnrm, owner):
            strips[int(ci)].append((t_, n_, e, mu, squeeze))
    added = 0
    for ci, items in strips.items():
        if not items:
            continue
        c = chunks[ci]
        me0 = c.data
        keep = np.empty(len(me0.loops) * 3, np.float32)
        me0.corner_normals.foreach_get("vector", keep)
        ids = np.unique(np.concatenate([t for t, *_ in items]))
        local = {int(x): k for k, x in enumerate(ids)}
        Pv = allco[rep[ids]]
        me = bpy.data.meshes.new("SM_seal_%d" % ci)
        me.from_pydata([tuple(p) for p in Pv], [], [tuple(local[int(x)] for x in t) for t, *_ in items])
        me.polygons.foreach_set("use_smooth", [True] * len(items))
        uvl = me.uv_layers.new(name=me0.uv_layers.active.name)
        lv = np.empty(len(me.loops), int)
        me.loops.foreach_get("vertex_index", lv)
        uv = np.concatenate([((Pv[lv[3 * k:3 * k + 3]] - mu) @ e.T) * density * sq for k, (t, n, e, mu, sq) in enumerate(items)])
        uvl.data.foreach_set("uv", (centre + uv).ravel())
        me.materials.append(me0.materials[0])
        cn = np.concatenate([nrm[ids[lv[3 * k:3 * k + 3]]] + n for k, (t, n, *_) in enumerate(items)])
        cn /= np.maximum(np.linalg.norm(cn, axis=1, keepdims=True), 1e-12)
        ob = bpy.data.objects.new(me.name, me)
        bpy.context.scene.collection.objects.link(ob)
        wq = np.zeros((len(ids), len(names)))
        for k, x in enumerate(ids):
            g = rep[x]
            cj = np.searchsorted(off, g, side="right") - 1
            s = per[cj][5][g - off[cj]]
            if s >= 0:
                wq[k] = q[s]
        assert (wq.sum(1) > 0).all(), "a seal vertex without weights"
        assert ((wq > 0).sum(1) <= 4).all(), "a seal vertex with more than four influences"
        for j, kname in enumerate(names):
            col = wq[:, j]
            if (col > 0).any():
                vg = ob.vertex_groups.new(name=kname)
                for val in np.unique(col[col > 0]):
                    vg.add(np.nonzero(col == val)[0].tolist(), val / 512.0, "REPLACE")
        bpy.ops.object.select_all(action="DESELECT")
        ob.select_set(True)
        c.select_set(True)
        bpy.context.view_layer.objects.active = c
        bpy.ops.object.join()
        c.data.normals_split_custom_set(np.concatenate([keep.reshape(-1, 3), cn]).tolist())
        added += len(items)
    print("SEAL %d strip tris added" % added)


def rest_diff(out):
    """Mean absolute difference and the share of pixels over 8/255 apart, before vs after, in the rest renders."""
    for view in ("side", "q1", "back"):
        a, b = (bpy.data.images.load(os.path.join(out, "%s_rest_%s.png" % (t, view))) for t in ("before", "after"))
        pa, pb = (np.array(i.pixels[:]).reshape(-1, 4)[:, :3] for i in (a, b))
        d = np.abs(pa - pb).max(1)
        print("REST_DIFF %s mean %.5f, pixels over 8/255 %.4f%%" % (view, float(np.abs(pa - pb).mean()), 100 * float((d > 8 / 255).mean())))


def main():
    bones = json.load(open(SKEL))["bones"]
    if REWEIGHT:
        bpy.ops.wm.open_mainfile(filepath=SRC)
        arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
        chunks = sorted((o for o in bpy.data.objects if o.type == "MESH" and o.find_armature() == arm),
                        key=lambda o: o.name)
        sc, co = bpy.context.scene, bpy.data.objects["CAM_review"]  # the rig run's own stage, saved with it
        pts = np.concatenate([np.array([v.co[:] for v in c.data.vertices]) for c in chunks])
        lo, hi = Vector(pts.min(0)), Vector(pts.max(0))
        cen, full = (lo + hi) / 2, max(hi - lo) * 1.1
        shots = [("side", cen, Vector((1, 0, 0)), full), ("q1", cen, Vector((0.7, -0.7, 0.25)).normalized(), full),
                 ("back", cen, Vector((-0.3, 1, 0.15)).normalized(), full)]
        for tag in BEAUTY:
            pose(arm, POSES.get(tag, {}))
            render(sc, co, shots, "before", tag)
        q, src_of, names = reweight(bones, arm, chunks)
        if CUT:
            pose(arm, {})  # the before renders leave the last gate pose on; the backstop rays need the rest pose
            H = {b["name"]: np.array(b["head"]) for b in bones}
            T = {b["name"]: np.array(b["tail"]) for b in bones}
            rip(chunks, face_sides(chunks, q, src_of, names), H)
            q, src_of, names = reweight(bones, arm, chunks)
            if CAPS:
                backstops(chunks, q, src_of, names, H, T, arm)
            if SEAL:
                seal(chunks, q, src_of, names, H, T)
            src_of = [np.concatenate([s, np.full(len(c.data.vertices) - len(s), -1)]) for c, s in zip(chunks, src_of)]
            for c in chunks:
                print("CHUNK %s %d tris" % (c.name, tris(c)))
        for tag in BEAUTY:
            pose(arm, POSES.get(tag, {}))
            render(sc, co, shots, "after", tag)
        rest_diff(OUT)
        pose(arm, {})
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "%s_rig.blend" % STEM))
        bpy.ops.object.select_all(action="DESELECT")
        for o in [arm] + chunks:
            o.select_set(True)
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "%s_rig.glb" % STEM), use_selection=True,
                                  export_skins=True, export_animations=False, export_yup=True)
        print("EXPORTED", len(chunks), "chunks")
        own_views(chunks, arm, q, src_of, names, sc, co, shots)
        print("DONE", STEM, len(chunks), "chunks")
        return
    obj = load()
    stone, part, _ = weights(obj, bones)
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
