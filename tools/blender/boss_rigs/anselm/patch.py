"""Close a torn hole in a skinned cloth: ragged rim off, smooth sheet in, picture cloned from the good cloth beside it.
patch(m, near, rings, source) on m = dict(P welded points, F triangles, C corner UVs (F,3,2), W weights, who chunk of a triangle)."""
import numpy as np
from scipy.sparse import coo_matrix, diags, identity
from scipy.sparse.csgraph import connected_components
from scipy.sparse.linalg import spsolve
from scipy.spatial import Delaunay, cKDTree


def rims(F):
    """open edges walked into closed loops, in the triangles' own direction"""
    d = np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]); have = {(a, b) for a, b in d.tolist()}; nxt = {}
    for a, b in d.tolist():
        if (b, a) not in have: nxt.setdefault(a, []).append(b)
    out = []
    while nxt:
        a = next(iter(nxt)); loop = [a]; b = nxt[a].pop(); nxt[a] or nxt.pop(a)
        while b != a and b in nxt: loop.append(b); c = nxt[b].pop(); nxt[b] or nxt.pop(b); b = c
        if b == a: out.append(loop)
    return out


def smooth(F, n, fixed, X, power):
    """interior points of the sheet from the fixed ones: power 1 a soap film, 2 also carries the cloth's slope on"""
    e = np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]); e = np.unique(np.sort(e, 1), axis=0); A = coo_matrix((np.ones(2 * len(e)), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), (n, n)).tocsr()
    L = identity(n) - diags(1 / np.maximum(np.asarray(A.sum(1)).ravel(), 1)) @ A; K = (L.T @ L if power == 2 else L).tocsr(); f = ~fixed; X = X.copy(); X[f] = spsolve(K[f][:, f].tocsc(), -(K[f][:, fixed] @ X[fixed])).reshape(f.sum(), -1); return X


def patch(m, near, rings, source, power=2, only=None):
    """near: a place by the hole; rings: how many rows of ragged triangles go first; source: point of the sheet -> place on the good cloth to copy the picture from; only: close the hole these triangles alone would have"""
    if only is not None: r = patch({**m, **{k: m[k][only] for k in ('F', 'C', 'who', 'fresh')}}, near, rings, source, power); return {**r, **{k: np.concatenate([r[k], m[k][~only]]) for k in ('F', 'C', 'who', 'fresh')}}
    P, F, C, W, who = (m[k] for k in ("P", "F", "C", "W", "who")); near = np.asarray(near, float); far = lambda l: np.linalg.norm(P[l] - near, axis=1).min(); mine = who == who[np.linalg.norm(P[F].mean(1) - near, axis=1).argmin()]
    loop = min((l for l in rims(F) if len(l) > 5), key=far); ring = np.isin(np.arange(len(P)), loop); keep = np.ones(len(F), bool)
    for _ in range(rings): keep &= ~ring[F].any(1); ring[F[~keep]] = True
    for _ in range(12):      # single teeth sticking into the hole
        k = np.flatnonzero(keep & np.isin(F, np.flatnonzero(ring)).any(1)); e = np.sort(np.stack([F[k][:, [0, 1]], F[k][:, [1, 2]], F[k][:, [2, 0]]], 1), 2).reshape(-1, 2); inv, cnt = np.unique(e, axis=0, return_inverse=True, return_counts=True)[1:]; teeth = k[((cnt[inv.ravel()] == 1).reshape(-1, 3) & ring[F[k]] & ring[F[k][:, [1, 2, 0]]]).sum(1) > 1]
        if not len(teeth): break
        keep[teeth] = False; ring[F[teeth]] = True
    G = F[keep]; loop = max(rims(G), key=lambda l: (np.isin(l, np.flatnonzero(ring)).mean() > .6) * len(l))      # trimming can run it into a neighbouring slit
    print("hole of %d edges near %s, now %d" % (ring.sum(), near, len(loop)))
    # stray scraps the trimming cut loose go with it
    n = len(P); lab = connected_components(coo_matrix((np.ones(3 * len(G)), (G.ravel(), G[:, [1, 2, 0]].ravel())), (n, n)))[1]; size = np.bincount(lab[G[:, 0]], minlength=lab.max() + 1); loose = (size[lab[F[:, 0]]] < 60) & np.isin(F, np.flatnonzero(ring)).any(1); keep &= ~loose
    P = P.copy()
    for _ in range(8): P[loop] = .5 * P[loop] + .25 * (np.roll(P[loop], 1, 0) + np.roll(P[loop], -1, 0))      # teeth of the rim drawn flat
    Lp = P[loop[::-1]]; seg = np.linalg.norm(Lp - np.roll(Lp, 1, 0), axis=1); a = 2 * np.pi * np.cumsum(seg) / seg.sum(); rim = np.c_[np.cos(a), np.sin(a)]; step = 2 * np.pi / len(loop); g = np.arange(-1, 1, step); gx, gy = np.meshgrid(g, g * .866 * 2 / 1.732); gx = gx + (np.arange(len(g)) % 2)[:, None] * step / 2; q = np.c_[gx.ravel(), gy.ravel()]; q = q[np.hypot(*q.T) < 1 - .7 * step]
    if len(loop) > 90:      # a wide sheet: rows from the rim inwards, each a little coarser
        q, r, h = [np.zeros((1, 2))], 1 - .87 * step, step
        while r > h: k = max(int(2 * np.pi * r / h), 6); t = 2 * np.pi * (np.arange(k) + .5 * (len(q) % 2)) / k; q.append(np.c_[r * np.cos(t), r * np.sin(t)]); h *= 1.2; r -= .87 * h
        q = np.vstack(q)
    flat = np.vstack([rim, q]); tri = Delaunay(flat).simplices; ar = np.cross(np.c_[flat[tri[:, 1]] - flat[tri[:, 0]], np.zeros(len(tri))], np.c_[flat[tri[:, 2]] - flat[tri[:, 0]], np.zeros(len(tri))])[:, 2]; tri = tri[np.abs(ar) > 1e-6]; ar = ar[np.abs(ar) > 1e-6]; tri[ar < 0] = tri[ar < 0][:, ::-1]
    ids = np.r_[loop[::-1], n + np.arange(len(q))]; new = ids[tri]; N = n + len(q); d = {(x, y) for x, y in np.concatenate([G[:, [0, 1]], G[:, [1, 2]], G[:, [2, 0]]]).tolist()}
    if (int(new[0][0]), int(new[0][1])) in d or sum((int(x), int(y)) in d for t in new for x, y in zip(t, np.roll(t, -1))) > len(loop) / 2: new = new[:, ::-1]
    band = np.isin(np.arange(N), loop)      # three rows of good cloth around the hole give the slope
    for _ in range(3): band[G[band[G].any(1)]] = True
    loc = np.vstack([G[band[G].all(1)], new]); use, inv = np.unique(loc, return_inverse=True); inv = inv.reshape(-1, 3); fixed = use < n; X = np.vstack([P, np.zeros((len(q), 3))])[use]; V = np.vstack([W, np.zeros((len(q), W.shape[1]))])[use]
    X, V = smooth(inv, len(use), fixed, X, power), smooth(inv, len(use), fixed, V, 1); P2, W2 = np.vstack([P, X[~fixed]]), np.vstack([W, np.clip(V[~fixed], 0, None)]); o = np.argsort(-W2[n:], 1)[:, 4:]; tail = W2[n:]; np.put_along_axis(tail, o, 0, 1); W2[n:] = tail / tail.sum(1, keepdims=True)
    good = np.flatnonzero(keep & mine); cen = P[F[good]].mean(1); tree = cKDTree(cen); cn = P2[new].mean(1); src = np.array([source(c) for c in cn]); near_t = good[tree.query(src)[1]]; UVn = np.zeros((len(new), 3, 2))
    for i, t in enumerate(near_t):      # kept inside the source triangle: past its edge the picture may belong to something else
        A, B = P[F[t]], P2[new[i]] + (src[i] - cn[i]); M = np.linalg.lstsq(np.c_[A[1] - A[0], A[2] - A[0]], (B - A[0]).T, rcond=None)[0]; b = np.clip(np.c_[1 - M.sum(0), M.T], 0, 1); UVn[i] = b / b.sum(1, keepdims=True) @ C[t]
    more = {}
    if "N" in m: fn = np.cross(P2[new[:, 1]] - P2[new[:, 0]], P2[new[:, 2]] - P2[new[:, 0]]); N2 = np.zeros_like(P2); [np.add.at(N2, new[:, i], fn) for i in range(3)]; N2 /= np.linalg.norm(N2, axis=1, keepdims=True) + 1e-12; more["N"] = np.vstack([m["N"], N2[n:]])
    return dict(**more, P=P2, F=np.vstack([F[keep], new]), C=np.concatenate([C[keep], UVn]), W=W2, who=np.r_[who[keep], np.repeat(who[good[0]], len(new))], fresh=np.r_[m.get("fresh", np.zeros(len(F), bool))[keep], np.ones(len(new), bool)])


def stamp(m, chosen, eye, shift):
    """the picture of the chosen triangles copied from the same cloth `shift` (right, up; or a function of the place) away, as seen flat from `eye`: for a woven border that must run on straight"""
    P, F, C = m["P"], m["F"], m["C"]; d = np.asarray(eye, float) / np.linalg.norm(eye); r = np.cross((0, 1, 0), d); r /= np.linalg.norm(r); X = np.c_[P @ r, P @ np.cross(d, r)]; z = P @ d
    goal = X[F[chosen]]; goal = goal + (shift(goal) if callable(shift) else shift); lo, hi = goal.min((0, 1)) - .02, goal.max((0, 1)) + .02; mid = X[F].mean(1); fn = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]); src = np.flatnonzero((m["who"] == m["who"][chosen[0]]) & ~m["fresh"] & (fn @ d > 0) & (mid > lo).all(1) & (mid < hi).all(1)); A = X[F[src]]; e, f = A[:, 1] - A[:, 0], A[:, 2] - A[:, 0]; det = e[:, 0] * f[:, 1] - e[:, 1] * f[:, 0]; uv = np.unique(np.round(C[src].reshape(-1, 2) * 8192).astype(int), axis=0, return_inverse=True)[1].reshape(-1, 3); isle = connected_components(coo_matrix((np.ones(3 * len(src)), (uv.ravel(), uv[:, [1, 2, 0]].ravel())), (uv.max() + 1,) * 2))[1][uv[:, 0]]; C = C.copy()
    def bary(q): g = q - A[:, 0]; u = (g[:, 0] * f[:, 1] - g[:, 1] * f[:, 0]) / det; v = (e[:, 0] * g[:, 1] - e[:, 1] * g[:, 0]) / det; return np.c_[1 - u - v, u, v]
    for i, t in enumerate(chosen):
        c = goal[i].mean(0); b = bary(c); inside = b.min(1) > -1e-6; j = np.flatnonzero(inside)[z[F[src[inside]]].mean(1).argmax()] if inside.any() else b.min(1).argmax(); same = isle == isle[j]      # one island of the picture for one triangle
        for k in range(3): b = bary(goal[i][k]); b[~same] = -9; h = b.min(1).argmax(); w = np.clip(b[h], 0, 1); C[t, k] = w / w.sum() @ m["C"][src[h]]
    return {**m, "C": C}


if __name__ == "__main__":      # a wavy sheet with a ragged hole closes, keeps its wave and turns no triangle over
    g = np.linspace(0, 1, 41); x, z = np.meshgrid(g, g); P = np.c_[x.ravel(), .08 * np.sin(4 * x.ravel()), z.ravel()]; i = np.arange(1600).reshape(40, 40) + np.arange(40)[:, None]; i = i.ravel(); F = np.vstack([np.c_[i, i + 41, i + 1], np.c_[i + 1, i + 41, i + 42]]); r = np.random.default_rng(1); hole = np.linalg.norm(P[F].mean(1)[:, [0, 2]] - .5, axis=1) < .12 + .03 * r.random(len(F)); F = F[~hole]
    m = patch(dict(P=P, F=F, C=P[F][:, :, [0, 2]], W=np.c_[P[:, 0], 1 - P[:, 0]], who=np.zeros(len(F), int)), (.5, .07, .5), 1, lambda c: c + (.25, 0, 0)); q = m["P"][len(P):]; T = m["P"][m["F"]]; ny = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0])[:, 1]
    assert len(rims(m["F"])) == 1 and np.abs(q[:, 1] - .08 * np.sin(4 * q[:, 0])).max() < .01 and (np.sign(ny) == np.sign(ny[0])).all() and np.abs(m["C"][m["fresh"]] - (T[m["fresh"]][:, :, [0, 2]] + (.25, 0))).max() < .09, "patch"
    s = stamp(m, np.flatnonzero(m["fresh"]), (0, 1, 1e-6), (.33, 0)); assert np.abs(s["C"][s["fresh"]] - T[m["fresh"]][:, :, [0, 2]] - (.33, 0)).max() < .02, "stamp"; print("patch ok")
