"""Read-only: posed edge-stretch proof for a Hester P2 weight set against the live weights (Wu 70951281, 20 Dec).

    python edge_proof.py <live.npz with mats> <candidate.npz> [<label>]

Both npz come from skin_dump.py. Linear blend skinning, Blender's armature-modifier rule (contributions divided by the
weight total), checked against Blender's own evaluated check frame first. For every edge touching a vertex whose weights
differ from live, every frame: L_cand / L_live, and each against the rest length. An edge is NEW-OVER when in some frame
L_cand > 1.5 L_live and L_cand > 1.5 L_rest while L_live <= 1.5 L_rest (live is not already stretched there). Also lists
small islands (<= 150 vertices) that the candidate carries more than 1 cm away from where live carries them, relative to
their nearest unchanged neighbour vertex: a piece leaving the surface it sat on."""
import sys

import numpy as np
from scipy.sparse import coo_matrix, csr_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree

RATIO, MIN_EDGE, SPECK_N, DRIFT, VISIBLE = 1.5, 1e-4, 150, 0.01, 0.005
live, cand = np.load(sys.argv[1]), np.load(sys.argv[2])
label = sys.argv[3] if len(sys.argv) > 3 else sys.argv[2]
M = live["mats"]                                   # F, B, 4, 4
F, B = M.shape[:2]
M12 = M[:, :, :3, :].reshape(F, B, 12)
names = live["frames"]


def weights(z, k, n):
    return csr_matrix(coo_matrix((z["ww%d" % k], (z["wv%d" % k], z["wb%d" % k].astype(np.int64))), shape=(n, B)))


def skin(W, co, f):
    """Posed positions of the rows of W (dense N x B, normalised) for frame f."""
    A = (W @ M12[f]).reshape(-1, 3, 4)
    return np.einsum("nij,nj->ni", A[:, :, :3], co) + A[:, :, 3]


def norm(Wsp):
    W = Wsp.toarray()
    s = W.sum(1, keepdims=True)
    return np.where(s > 1e-4, W / np.maximum(s, 1e-9), 0.0), (s[:, 0] <= 1e-4)


# 1. the skinning matches Blender's own deform on the check frame
k = int(live["check_mesh"]); co = live["co%d" % k]
Wl, zero = norm(weights(live, k, len(co)))
p = skin(Wl, co, int(live["check_frame"]))
p[zero] = co[zero]
err = np.abs(p - live["check_co"]).max()
print("CHECK numpy skin vs Blender, mesh %s frame %s: max error %.2e" % (live["meshes"][k], names[int(live["check_frame"])], err))
assert err < 1e-3, "numpy skinning does not match Blender"

tot_new, worst_all, drift_all, nchanged = 0, [], [], 0
NEWLIST = []
DRIFTLIST = []
tot_vis = 0
for k in range(len(live["meshes"])):
    co = live["co%d" % k]
    n = len(co)
    Wl_sp, Wc_sp = weights(live, k, n), weights(cand, k, n)
    diff = np.asarray(abs(Wl_sp - Wc_sp).max(1).todense()).ravel() > 1e-4
    if not diff.any():
        continue
    nchanged += int(diff.sum())
    ed = live["ed%d" % k]
    sel = ed[diff[ed[:, 0]] | diff[ed[:, 1]]]
    L0 = np.linalg.norm(co[sel[:, 0]] - co[sel[:, 1]], axis=1)
    sel, L0 = sel[L0 > MIN_EDGE], L0[L0 > MIN_EDGE]
    vs = np.unique(sel)
    # islands touched by the change, and each small one's nearest unchanged neighbour vertex in the same mesh
    g = coo_matrix((np.ones(len(ed)), (ed[:, 0], ed[:, 1])), shape=(n, n))
    ncomp, comp = connected_components(g, directed=False)
    size = np.bincount(comp, minlength=ncomp)
    small = np.unique(comp[diff & (size[comp] <= SPECK_N)])
    stb = [list(live["bones"]).index(x) for x in ("Staff", "StaffOrb")]
    staff_v = np.asarray(Wc_sp[:, stb].sum(1)).ravel() > 0.999     # pieces now wholly on the staff ride it by design
    small = np.array([c for c in small if not staff_v[comp == c].all()], dtype=int)
    anchors = {}
    if len(small):
        steady = np.where(~diff)[0]
        tree = cKDTree(co[steady])
        for c in small:
            mem = np.where(comp == c)[0]
            d, j = tree.query(co[mem].mean(0))
            anchors[c] = (mem, int(steady[j]))
    av = np.unique(np.concatenate([vs] + [np.r_[m, a] for m, a in anchors.values()])) if anchors else vs
    idx = {v: i for i, v in enumerate(av)}
    Wl_d, zl = norm(Wl_sp[av]); Wc_d, zc = norm(Wc_sp[av])
    a_i, b_i = np.array([idx[v] for v in sel[:, 0]]), np.array([idx[v] for v in sel[:, 1]])
    worst_r = np.zeros(len(sel)); worst_f = np.zeros(len(sel), int); new = np.zeros(len(sel), bool); vis = np.zeros(len(sel), bool)
    drift = {c: (0.0, 0) for c in anchors}
    cav = co[av]
    for f in range(F):
        pl, pc = skin(Wl_d, cav, f), skin(Wc_d, cav, f)
        pl[zl] = cav[zl]; pc[zc] = cav[zc]
        Ll = np.linalg.norm(pl[a_i] - pl[b_i], axis=1); Lc = np.linalg.norm(pc[a_i] - pc[b_i], axis=1)
        r = Lc / np.maximum(Ll, 1e-9)
        up = r > worst_r
        worst_r[up], worst_f[up] = r[up], f
        new |= (r > RATIO) & (Lc > RATIO * L0) & (Ll <= RATIO * L0)
        vis |= (r > RATIO) & (Lc > RATIO * L0) & (Ll <= RATIO * L0) & (Lc - Ll > VISIBLE)
        for c, (mem, an) in anchors.items():
            mi = [idx[v] for v in mem]
            rel0 = cav[mi].mean(0) - cav[idx[an]]          # a virtual edge from the piece to the surface vertex it sat on
            dl = float(np.linalg.norm(pl[mi].mean(0) - pl[idx[an]] - rel0))
            dc = float(np.linalg.norm(pc[mi].mean(0) - pc[idx[an]] - rel0))
            if dc > DRIFT and dc > RATIO * dl and dc > drift[c][0]:   # leaves its surface further than live ever lets it
                drift[c] = (dc, f)
    tot_new += int(new.sum()); tot_vis += int(vis.sum())
    for i in np.where(new)[0]:
        NEWLIST.append((k, int(sel[i, 0]), int(sel[i, 1]), int(worst_f[i]), float(worst_r[i])))
    o = np.argsort(-worst_r)[:5]
    for i in o:
        worst_all.append((worst_r[i], str(live["meshes"][k]), names[worst_f[i]], co[sel[i, 0]], bool(new[i])))
    for c, (dd, f) in drift.items():
        if dd > DRIFT:
            DRIFTLIST.append((k, int(anchors[c][0].min())))
            mem = anchors[c][0]
            drift_all.append((dd, str(live["meshes"][k]), len(mem), names[f], co[mem].mean(0)))
    print("MESH %s: %d changed vertices, %d edges touch them, %d NEW-OVER, worst L_cand/L_live %.2f; %d small islands, %d drift > %.0f mm"
          % (live["meshes"][k], int(diff.sum()), len(sel), int(new.sum()), worst_r.max() if len(sel) else 0, len(anchors),
             sum(1 for c in drift if drift[c][0] > DRIFT), DRIFT * 1000))
print("== %s: %d changed vertices over %d frames; NEW-OVER edges %d, of them opening more than %.0f mm %d" % (label, nchanged, F, tot_new, VISIBLE * 1000, tot_vis))
for r, m, fr, p, nw in sorted(worst_all, key=lambda x: -x[0])[:12]:
    print("  worst %.2f %s %s @ (%.3f,%.3f,%.3f)%s" % (r, m, fr, *p, " NEW-OVER" if nw else ""))
print("== small body islands (not staff pieces) carried off their neighbours (> %.0f mm): %d" % (DRIFT * 1000, len(drift_all)))
for dd, m, nv, fr, p in sorted(drift_all, key=lambda x: -x[0])[:15]:
    print("  drift %.3f %s n=%d %s @ (%.3f,%.3f,%.3f)" % (dd, m, nv, fr, *p))
if len(sys.argv) > 4:
    np.save(sys.argv[4], np.array(NEWLIST, dtype=float).reshape(-1, 5))   # mesh, v0, v1, worst frame, worst ratio
if len(sys.argv) > 5:
    np.save(sys.argv[5], np.array(DRIFTLIST, dtype=float).reshape(-1, 2))   # mesh, island's lowest vertex
