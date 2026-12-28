"""The sculpted left hand has a sixth fingertip lying on the ring finger. Take it off, close the skin with a smooth patch, trace the five fingers again.   python five.py OUTDIR -> hand.npz"""
import sys
import numpy as np
sys.path.insert(0, "C:/Users/disha/AsurasPath/work/boss_rigs/lib")
from trace import hand, graph, joined, march, connected_components, coo_matrix, dijkstra
from scipy.sparse import csr_matrix, diags, eye
from scipy.sparse.linalg import spsolve
EXTRA, CUT = np.array([-.999, -.695, -.405]), .088
TIPS = {"Thumb": (-.937, -.621, -.575), "Index": (-.925, -.728, -.531), "Middle": (-.983, -.796, -.511), "Ring": (-1.027, -.764, -.421), "Little": (-1.082, -.672, -.335)}


def loops(F):
    e = np.r_[F[:, :2], F[:, 1:], F[:, [2, 0]]]; s = set(map(tuple, e.tolist())); nxt = {b: a for a, b in s if (b, a) not in s}; out = []      # the hole is walked against its neighbours
    while nxt:
        a = next(iter(nxt)); l = [a]; b = nxt.pop(a)
        while b != a and b in nxt: l.append(b); b = nxt.pop(b)
        out.append(l)
    return out


def close(P, F, loop, rings=4, soft=2):
    """rings of new points inside the hole, then all of them and the nearest skin laid as smooth as a bent sheet"""
    n, mid, Q, T, last = len(loop), P[loop].mean(0), [], [], list(loop); k = len(P)
    for r in range(1, rings):
        cur = list(range(k, k + n)); k += n; Q.append(P[loop] + (mid - P[loop]) * r / rings)
        for i in range(n): a, b, c, d = last[i], last[(i + 1) % n], cur[i], cur[(i + 1) % n]; T += [(a, b, d), (a, d, c)]
        last = cur
    Q.append(mid[None]); T += [(last[i], last[(i + 1) % n], k) for i in range(n)]
    P2, F2 = np.vstack([P, *Q]), np.vstack([F, np.array(T)]); e = np.unique(np.sort(np.r_[F2[:, :2], F2[:, 1:], F2[:, [2, 0]]], 1), axis=0); A = coo_matrix((np.ones(len(e)), e.T), (len(P2),) * 2); A = (A + A.T).tocsr(); L = diags(1 / np.asarray(A.sum(1)).ravel()) @ A - eye(len(P2))
    free = np.zeros(len(P2), bool); free[len(P):] = True; near = np.zeros(len(P2)); near[loop] = 1
    for _ in range(soft): near = np.maximum(near, (A @ near > 0))
    free[near > 0] = True; B = (L.T @ L).tocsr(); X = P2.copy(); X[free] = spsolve(B[free][:, free].tocsc(), -(B[free][:, ~free] @ P2[~free])); return X, F2, free


def without_sixth():
    """points as in the file (split along the picture's seams) + the patch"""
    d, k, P, F, inv = hand(); raw = {n: d[n][k] for n in ("P", "N", "UV", "W")}; T = d["T"]; T = T[(T[:, 0] >= k[0]) & (T[:, 0] <= k[-1])] - k[0]
    G, _ = graph(P, F); tip = np.argmin(np.linalg.norm(P - EXTRA, axis=1)); _, _, g = march(P, F, G, tip); keep = ~(g[inv[T]] < CUT).all(1); old = [set(l) for l in loops(F)]
    F1 = inv[T[keep]]; ok = (F1[:, 0] != F1[:, 1]) & (F1[:, 1] != F1[:, 2]) & (F1[:, 0] != F1[:, 2]); c = connected_components(coo_matrix((np.ones(2 * ok.sum()), np.r_[F1[ok][:, :2], F1[ok][:, 1:]].T), (len(P),) * 2), False)[1]; main = np.bincount(c[F1[:, 0]]).argmax(); keep[np.flatnonzero(keep)[c[F1[:, 0]] != main]] = False
    F1 = inv[T[keep]]; ok = (F1[:, 0] != F1[:, 1]) & (F1[:, 1] != F1[:, 2]) & (F1[:, 0] != F1[:, 2]); F1 = F1[ok]; new = [l for l in loops(F1) if set(l) not in old]; print("triangles off", int((~keep).sum()), "holes", [len(l) for l in new]); assert len(new) == 1
    X, F2, moved = close(P, F1, new[0]); patch = F2[len(F1):]
    # the picture: each new triangle shows a spot of the finger's own skin beside the hole
    Tk = T[keep]; ring = np.isin(inv[Tk], new[0]).any(1); spot = Tk[ring]; uv = raw["UV"][spot].mean(1); at = X[inv[spot]].mean(1)
    pc = X[patch]; near = np.argmin(np.linalg.norm(pc.mean(1)[:, None] - at[None], axis=2), 1); u0 = uv[near]; n0 = len(raw["P"]); P3 = np.vstack([X[inv], pc.reshape(-1, 3)]); U3 = np.vstack([raw["UV"], np.repeat(u0, 3, 0)]); W3 = np.vstack([raw["W"], np.repeat(raw["W"][spot[:, 0]][near], 3, 0)]); T3 = np.vstack([Tk, np.arange(n0, n0 + 3 * len(patch)).reshape(-1, 3)])
    w3 = np.r_[inv, patch.ravel()]; used = np.unique(T3); re = np.full(len(P3), -1); re[used] = range(len(used)); wu, w3 = np.unique(w3[used], return_inverse=True)
    r = dict(P=P3[used], UV=U3[used], W=W3[used], T=re[T3], weld=w3, X=X[wu], names=np.array(d["names"]), rest=d["rest"], parent=np.array(d["parent"])); return r


def lines(X, F): G, _ = graph(X, F); return {n: march(X, F, G, int(np.argmin(np.linalg.norm(X - np.array(t), axis=1)))) for n, t in TIPS.items()}


if __name__ == "__main__":
    r = without_sixth(); X = r["X"]; F = r["weld"][r["T"]]; F = F[(F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])]; e, c = np.unique(np.sort(np.r_[F[:, :2], F[:, 1:], F[:, [2, 0]]], 1), axis=0, return_counts=True); print("points", len(X), "triangles", len(F), "open edges", int((c == 1).sum()), "bad", int((c > 2).sum()), "holes", [len(l) for l in loops(F)])
    L = lines(X, F); out = {}
    for i, (n, (l, ring, g)) in enumerate(L.items()):
        s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(l, axis=0), axis=1))]; u = np.arange(0, s[-1], .01); q = np.stack([np.interp(u, s, l[:, a]) for a in range(3)], 1); w = 3; turn = [np.degrees(np.arccos(np.clip((q[j] - q[j - w]) @ (q[j + w] - q[j]) / np.linalg.norm(q[j] - q[j - w]) / np.linalg.norm(q[j + w] - q[j]), -1, 1))) for j in range(w, len(q) - w)]
        print("%-7s length %.3f ring %.3f  bend every .01 from %.2f: %s" % (n, s[-1], np.median(ring[4:12]), w * .01, " ".join("%d" % t for t in turn))); out["line%d" % i] = l
    np.savez(sys.argv[1] + "/hand.npz", **r); np.savez(sys.argv[1] + "/seen.png.npz", P=X, F=F, **out)
