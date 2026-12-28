"""Where the finger joints of Anselm's sculpted left hand lie: tips are the points farthest from the wrist along the skin, the centre line is the middle of each
cut from the tip inwards, and the joints stand where that line bends.   python trace.py OUT.png -> joints.json beside it"""
import sys, json, heapq
import numpy as np
sys.path.insert(0, "C:/Users/disha/AsurasPath/work/boss_rigs/lib")
from lab import load_skin
from scipy.spatial import cKDTree
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import dijkstra, connected_components
BODY = "C:/Users/disha/AsurasPath/work/boss_rigs/anselm/up/out/Anselm_P1_B.glb"; NAMES = ("Thumb", "Index", "Middle", "Ring", "Little")


def joined(P, tol=3e-5):
    """one number for points at the same place; a rounding grid would split pairs that lie across its lines"""
    q = cKDTree(P).query_pairs(tol, output_type="ndarray"); return connected_components(coo_matrix((np.ones(len(q)), q.T), (len(P),) * 2), False)[1]


def hand(chunk="Shen1_LeftHand"):
    d = load_skin(BODY); k = np.flatnonzero(d["chunk"] == chunk); P = d["P"][k]; inv = joined(P); first = np.unique(inv, return_index=True)[1]; T = d["T"]; T = T[(T[:, 0] >= k[0]) & (T[:, 0] <= k[-1])] - k[0]; F = inv[T]
    return d, k, P[first], F[(F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])], inv


def graph(P, F): e = np.unique(np.sort(np.r_[F[:, :2], F[:, 1:], F[:, [2, 0]]], 1), axis=0); return coo_matrix((np.linalg.norm(P[e[:, 0]] - P[e[:, 1]], axis=1), e.T), (len(P),) * 2).tocsr(), e


def rim(F): e, c = np.unique(np.sort(np.r_[F[:, :2], F[:, 1:], F[:, [2, 0]]], 1), axis=0, return_counts=True); return np.unique(e[c == 1])


def cut(P, F, v, near):
    """the closed line v = 0 on the skin that lies nearest to a point: its middle and its length"""
    w = v[F]; f = F[(w.min(1) < 0) & (w.max(1) >= 0)]; key, seg, pts = {}, [], []
    for t in f:
        s = []
        for a, b in ((t[0], t[1]), (t[1], t[2]), (t[2], t[0])):
            if (v[a] < 0) != (v[b] < 0):
                k = (min(a, b), max(a, b))
                if k not in key: key[k] = len(pts); pts.append(P[a] + (P[b] - P[a]) * v[a] / (v[a] - v[b]))
                s.append(key[k])
        if len(s) == 2: seg.append(s)
    if not seg: return None
    pts, seg = np.array(pts), np.array(seg); _, l = connected_components(coo_matrix((np.ones(len(seg)), seg.T), (len(pts),) * 2), False); L = np.linalg.norm(pts[seg[:, 0]] - pts[seg[:, 1]], axis=1); m = pts[seg].mean(1); best = None
    for c in np.unique(l):
        q = l[seg[:, 0]] == c; mid = (m[q] * L[q, None]).sum(0) / L[q].sum(); g = np.linalg.norm(mid - near)
        if q.sum() > 5 and (best is None or g < best[0]): best = g, mid, L[q].sum()
    return best


def march(P, F, G, tip, step=.01):
    """rings of equal distance from the tip along the skin; they stop where a ring leaves the finger (much longer than the last ones)"""
    g = dijkstra(G, directed=False, indices=tip); line, ring = [P[tip]], [0]
    for h in np.arange(.02, .45, step):
        b = cut(P, F, g - h, line[-1])
        if b is None: break
        if len(ring) > 5 and b[2] > 1.35 * np.median(ring[-4:]): break
        line.append(b[1]); ring.append(b[2])
    return np.array(line), np.array(ring), g


if __name__ == "__main__":
    d, k, P, F, inv = hand(); G, e = graph(P, F); wrist = rim(F); wrist = wrist[P[wrist, 1] > np.quantile(P[:, 1], .8)]
    D = dijkstra(G, directed=False, indices=wrist, min_only=True); nb = [[] for _ in P]; [(nb[a].append(b), nb[b].append(a)) for a, b in e]
    order = np.argsort(-D); peak, owner, tips = {}, np.full(len(P), -1), []      # peaks that stand out (watershed)
    for v in order:
        c = {owner[b] for b in nb[v] if owner[b] >= 0}; c = {peak[x] for x in c}
        if not c: owner[v] = v; peak[v] = v; continue
        top = max(c, key=lambda x: D[x]); owner[v] = top
        for x in c - {top}:
            if D[x] - D[v] > .035: tips.append((x, D[x] - D[v]))
            for y in [y for y in peak if peak[y] == x]: peak[y] = top
    tips = [order[0]] + [t for t, _ in tips]; print("tips", len(tips), P[tips].round(3).tolist(), "reach along the skin", D[tips].round(3))
    out = []
    for t in tips:
        l, r, _ = march(P, F, G, t); out.append((t, l, r)); print("tip", P[t].round(3), "line", len(l), "length", round(np.linalg.norm(np.diff(l, axis=0), axis=1).sum(), 3), "rings", np.round(r[1:], 3).tolist(), "ends", l[-1].round(3))
    np.savez(sys.argv[1] + ".npz", P=P, F=F, tips=np.array(tips), D=D, **{"line%d" % i: o[1] for i, o in enumerate(out)}, **{"rad%d" % i: o[2] for i, o in enumerate(out)})
