"""Close an open cut with new skin: the smallest surface across the rim, split to the rim's own fineness, then smoothed. The rim itself never moves, so the join is exact.
    loops = rims_of(T, n)            every open rim as an ordered ring of point numbers, in the direction the patch must run
    V, F = patch(ring_points, ban)   V starts with the ring, F faces the way the neighbours do; ban = chords(ring, T, n), edges the old skin already has
python fill.py runs its own check on a ball with a cap cut off."""
import numpy as np; from scipy.sparse import coo_matrix, diags; from scipy.sparse.linalg import spsolve
def rims_of(T, n):
    e = np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]).astype(np.int64); k = e[:, 0] * n + e[:, 1]; r = e[:, 1] * n + e[:, 0]; o = e[~np.isin(k, r)][:, ::-1]; nx = {}   # reversed: the patch runs against its neighbours
    for a, b in o.tolist(): nx.setdefault(a, []).append(b)
    out = []
    while nx:
        s = next(iter(nx)); path, seen = [s], {s: 0}
        while True:
            c = path[-1]
            if c not in nx: path = []; break
            d = nx[c].pop(); nx[c] or nx.pop(c)
            if d in seen:   # a ring closed; a pinched rim gives several rings
                i = seen[d]; ring = path[i:]; out.append(ring); path = path[:i + 1]
                for v in ring[1:]: seen.pop(v, None)
                if i == 0 and d not in nx: break
                if d not in nx: break
                continue
            seen[d] = len(path); path.append(d)
    return sorted([r for r in out if len(r) >= 3], key=lambda r: -len(r))
def chords(ring, T, n):   # pairs of ring places already joined by an old edge: a patch that used one would fold over itself
    at = np.full(n, -1); at[ring] = np.arange(len(ring)); e = at[np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]])]; e = np.sort(e[(e >= 0).all(1)], 1); g = e[:, 1] - e[:, 0]; return {(int(a), int(b)) for a, b in e[(g > 1) & (g < len(ring) - 1)]}
def smallest(Q, ban=()):   # least-area triangles across a ring, by dynamic programming
    ban_at = {}; [ban_at.setdefault(b - a, []).append((a, b)) for a, b in ban]; n = len(Q); C = np.zeros((n, n)); K = np.zeros((n, n), int); C[:] = np.inf; i = np.arange(n - 1); C[i, i + 1] = 0; tri = lambda a, b, c: np.linalg.norm(np.cross(b - a, c - a), axis=-1) / 2 + 1e-9 * (np.linalg.norm(a - b, axis=-1) + np.linalg.norm(c - b, axis=-1))
    for g in range(2, n):
        i = np.arange(n - g); k = i[:, None] + np.arange(1, g)[None]; j = i + g; c = C[i[:, None], k] + C[k, j[:, None]] + tri(Q[i][:, None], Q[k], Q[j][:, None]); m = c.argmin(1); C[i, j] = c[i, m]; K[i, j] = k[i, m]
        for a, b in ban_at.get(g, ()): C[a, b] += 1e3   # only if nothing else closes the ring
    F, st = [], [(0, n - 1)]
    while st:
        a, b = st.pop()
        if b - a < 2: continue
        k = K[a, b]; F.append((a, k, b)); st += [(a, k), (k, b)]
    return np.array(F)
def split(V, F, rim, size, ban=()):   # halve inner edges longer than size
    for _ in range(14):
        e = np.sort(np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]), 1); u, inv = np.unique(e, axis=0, return_inverse=True); inv = inv.ravel(); inner = np.bincount(inv) == 2; L = np.linalg.norm(V[u[:, 0]] - V[u[:, 1]], axis=1); cut = inner & (L > size)
        if not cut.any(): break
        n = len(F); E = inv.reshape(3, n).T; W = np.where(cut[E], L[E], 0); best = W.argmax(1); has = W.max(1) > 0; want = E[np.arange(n), best]; ok = np.zeros(len(u), bool); cnt = np.bincount(want[has], minlength=len(u)); ok = cnt == 2   # both neighbours agree this is their longest
        if not ok.any(): ok = np.zeros(len(u), bool); ok[np.where(cut, L, 0).argmax()] = True
        new = np.full(len(u), -1); new[ok] = len(V) + np.arange(ok.sum()); V = np.concatenate([V, (V[u[ok, 0]] + V[u[ok, 1]]) / 2]); G = []
        hit = ok[E]; used = hit.any(1); G.append(F[~used]); t = np.nonzero(used)[0]; s = hit[t].argmax(1); a, b, c = F[t, s], F[t, (s + 1) % 3], F[t, (s + 2) % 3]; m = new[E[t, s]]; G += [np.c_[a, m, c], np.c_[m, b, c]]; F = np.concatenate(G)
        F = flip(V, F, rim, ban=ban)
    return V, F
def flip(V, F, rim, rounds=4, ban=()):   # rounder triangles: swap an edge when the other diagonal is shorter
    for _ in range(rounds):
        n = len(F); e = np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]); s = np.sort(e, 1); k = s[:, 0].astype(np.int64) * len(V) + s[:, 1]; o = np.argsort(k, kind="stable"); q = np.nonzero(k[o][1:] == k[o][:-1])[0]; x, y = o[q], o[q + 1]; f, g = x % n, y % n; p, r = F[f, (x // n + 2) % 3], F[g, (y // n + 2) % 3]; a, b = e[x].T
        gain = np.linalg.norm(V[a] - V[b], axis=1) - np.linalg.norm(V[p] - V[r], axis=1); n1 = np.cross(V[b] - V[a], V[p] - V[a]); n2 = np.cross(V[a] - V[b], V[r] - V[b]); m1, m2 = np.cross(V[r] - V[a], V[p] - V[a]), np.cross(V[p] - V[b], V[r] - V[b]); nn = lambda v: v / np.maximum(np.linalg.norm(v, axis=1, keepdims=True), 1e-15); ok = (gain > 1e-9) & (p != r) & ((nn(m1) * nn(n1 + n2)).sum(1) > .2) & ((nn(m2) * nn(n1 + n2)).sum(1) > .2)
        have = set(k.tolist()) | {a_ * len(V) + b_ for a_, b_ in ban}; done = np.zeros(n, bool); any_ = False
        for i in np.argsort(-gain):
            if not ok[i]: continue
            if done[f[i]] or done[g[i]]: continue
            lo, hi = sorted((p[i], r[i])); key = int(lo) * len(V) + int(hi)
            if key in have: continue
            F[f[i]] = (a[i], r[i], p[i]); F[g[i]] = (b[i], p[i], r[i]); done[f[i]] = done[g[i]] = any_ = True; have.add(key)
        if not any_: break
    return F
def patch(Q, ban=(), size=None, stiff=.35):   # stiff 0: a soap film; towards 1: rounder
    Q = np.asarray(Q, float); n = len(Q); size = size or 1.6 * np.median(np.linalg.norm(Q - np.roll(Q, 1, 0), axis=1)); V, F = split(Q.copy(), smallest(Q, ban), n, size, ban)
    if len(V) == n: return V, F
    e = np.unique(np.sort(np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]), 1), axis=0); m = len(V); A = coo_matrix((np.ones(2 * len(e)), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), shape=(m, m)).tocsr(); L = (diags(1 / np.asarray(A.sum(1)).ravel()) @ A - diags(np.ones(m))).tocsr(); K = (L.T @ L * stiff - (A - diags(np.asarray(A.sum(1)).ravel())) * (1 - stiff) * .1).tocsr(); i = np.arange(n, m); V[n:] = spsolve(K[i][:, i].tocsc(), -(K[i][:, :n] @ V[:n])).reshape(-1, 3); return V, F
if __name__ == "__main__":
    from scipy.spatial import ConvexHull; g = np.random.default_rng(3).normal(size=(4000, 3)); P = g / np.linalg.norm(g, axis=1, keepdims=True); T = ConvexHull(P).simplices; c = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]); fl = (c * P[T].mean(1)).sum(1) < 0; T[fl] = T[fl][:, ::-1]; T = T[P[T][:, :, 1].max(1) < .7]
    R = rims_of(T, len(P)); assert len(R) == 1; V, F = patch(P[R[0]], chords(R[0], T, len(P))); ring = np.array(R[0]); m = len(P); mp = np.r_[ring, m + np.arange(len(V) - len(ring))]; A = np.concatenate([P, V[len(ring):]]); B = np.concatenate([T, mp[F]]); e = np.concatenate([B[:, [0, 1]], B[:, [1, 2]], B[:, [2, 0]]]); u, k = np.unique(np.sort(e, 1), axis=0, return_counts=True); d = np.unique(e, axis=0); assert (k == 2).all() and len(d) == len(e), "not closed or runs the wrong way"
    v = np.einsum("ij,ij->i", A[B[:, 0]], np.cross(A[B[:, 1]], A[B[:, 2]])).sum() / 6; q = np.linalg.norm(np.cross(A[mp[F][:, 1]] - A[mp[F][:, 0]], A[mp[F][:, 2]] - A[mp[F][:, 0]]), axis=1); print("ring", len(ring), "patch triangles", len(F), "| closed, one direction, volume %.3f of a ball's %.3f | smallest patch triangle %.1e" % (v, 4 / 3 * np.pi, q.min() / 2))
