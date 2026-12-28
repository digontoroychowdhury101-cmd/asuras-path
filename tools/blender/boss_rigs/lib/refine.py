"""Finer triangles in one place, with nothing opened: both neighbours split the same edge.
V, F, A, W = halve(V, F, A, W, where, long, place, rounds). A = corner values, W = point weights; where(points) -> bool, place(points) -> points, new points only."""
import numpy as np
def onto(tree, P, N, reach):   # new points go to the full sculpt when it is nearer than reach
    def f(m): q = tree.query(m)[1]; off = ((P[q] - m) * N[q]).sum(1, keepdims=True); return m + np.where(np.abs(off) < reach, off, 0) * N[q]
    return f
def halve(V, F, A, W, where, long, place=lambda m: m, rounds=4):
    for _ in range(rounds):
        e = np.sort(np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]), 1); u, iv = np.unique(e[:, 0] * len(V) + e[:, 1], return_inverse=True); a, b = u // len(V), u % len(V); m = (V[a] + V[b]) / 2; cut = (np.linalg.norm(V[a] - V[b], axis=1) > long) & where(m)
        if not cut.any(): break
        new = np.full(len(u), -1); new[cut] = len(V) + np.arange(cut.sum()); V = np.concatenate([V, place(m[cut])]); W = np.concatenate([W, (W[a[cut]] + W[b[cut]]) / 2]); E3 = new[iv.reshape(3, -1).T]; c = (E3 >= 0).sum(1); NF, NA = [F[c == 0]], [A[c == 0]]
        for f, at, h in zip(F[c > 0], A[c > 0], E3[c > 0]):
            poly, pa = [], []
            for k in range(3):
                poly.append(f[k]); pa.append(at[k])
                if h[k] >= 0: poly.append(h[k]); pa.append((at[k] + at[(k + 1) % 3]) / 2)
            n = len(poly); mids = [i for i, p in enumerate(poly) if p in h]
            if n == 4: i = mids[0]; tr = [(i, (i + 1) % 4, (i + 2) % 4), (i, (i + 2) % 4, (i + 3) % 4)]
            elif n == 5: i, j = mids if (mids[1] - mids[0]) == 2 else mids[::-1]; w = (i + 1) % 5; r = [(j + 1) % 5, (j + 2) % 5]; tr = [(i, w, j), (i, j, r[0]), (i, r[0], r[1])]
            else: tr = [(mids[0], mids[1], mids[2])] + [(mids[k - 1], (mids[k] - 1) % 6, mids[k]) for k in range(3)]
            NF.append(np.array([[poly[t] for t in q] for q in tr])); NA.append(np.array([[pa[t] for t in q] for q in tr]))
        F, A = np.concatenate(NF), np.concatenate(NA)
    return V, F, A, W
