"""Repair a live boss skin without touching its shape, its joints or its clips: each joint keeps only skin near its own patch, shares are evened out, and the last hot spots are relaxed over the boss's own clips.
python repair.py LIVE.glb "CLIPS*.rbxmx" OUT.npz [rounds] -> OUT.npz (P, T, W on the live joints, welded; inv back to the file's points), before/after table"""
import sys, glob, os, time, numpy as np; HERE = "C:/Users/disha/AsurasPath/work/boss_rigs/"; sys.path[:0] = [HERE + "lib", HERE + "check3"]; from lab import *; from cliplib import read
from scipy.sparse import coo_matrix, diags; from scipy.sparse.csgraph import connected_components, dijkstra; from concurrent.futures import ThreadPoolExecutor
REACH = dict(Scapula=(.05, .13), Thigh=(.05, .13), UpperArm=(.04, .11), Shin=(.03, .09), Forearm=(.03, .09), Spine=(.10, .22), Neck=(.08, .18), Hips=(.10, .22), Head=(.06, .15), Tail=(.04, .10))
RINGS, TURNS = (5, 9, 28, 14, 3, 45, 9, 4), (14, 24, 120, 40, 8, 240, 24, 10)
class Skin:
    def __init__(s, glb, apart=False):   # apart: points in one place with different shares are the two sides of a cut and stay two points
        d = load_skin(glb); s.raw = d; s.first, s.inv = weld(d["P"], 1e-6)
        if apart: far = np.abs(d["W"] - d["W"][s.first][s.inv]).sum(1) > .3; n0 = len(s.first); _, s.first, s.inv = np.unique(s.inv * 2 + far, return_index=True, return_inverse=True); s.inv = s.inv.ravel(); print("points kept apart along cuts: %d" % (len(s.first) - n0), flush=True)
        s.P = d["P"][s.first].astype(np.float32); s.T = s.inv[d["T"]]; W = np.zeros((len(s.P), d["W"].shape[1]), np.float32); np.add.at(W, s.inv, d["W"].astype(np.float32)); s.W = W / W.sum(1, keepdims=True)
        s.names = [str(n) for n in d["names"]]; s.par = list(d["parent"]); s.REST = np.array(d["rest"]); s.RI = np.linalg.inv(s.REST); s.Ea = edges(s.T); L = np.linalg.norm(s.P[s.Ea[:, 0]] - s.P[s.Ea[:, 1]], axis=1); k = L > .002; s.E, s.L = s.Ea[k], L[k]
        el = 1 / (L + 1e-4); n = len(s.P); a, b = s.Ea.T; s.A = coo_matrix((np.r_[el, el], (np.r_[a, b], np.r_[b, a])), shape=(n, n)).tocsr(); s.A = (diags(1 / np.maximum(np.asarray(s.A.sum(1)).ravel(), 1e-9)) @ s.A).tocsr().astype(np.float32); s.G = coo_matrix((np.r_[L, L] + 1e-6, (np.r_[a, b], np.r_[b, a])), shape=(n, n)).tocsr()
    def mats(s, p):
        G = [None] * len(s.names)
        def g(i):
            if G[i] is None: m = np.array(p.get(s.names[i], np.eye(4)), float).copy(); m[:3, 3] = 0; G[i] = (g(s.par[i]) @ s.RI[s.par[i]] if s.par[i] >= 0 else np.eye(4)) @ s.REST[i] @ m
            return G[i]
        return np.stack([g(i) @ s.RI[i] for i in range(len(s.names))]).astype(np.float32)
    def pose(s, M, W4): t, w = W4; B = np.einsum("ij,ijkl->ikl", w, M[t][:, :, :3]); return np.einsum("ikl,il->ik", B[:, :, :3], s.P) + B[:, :, 3]
    def ratio(s, M, W4): x = s.pose(M, W4); return np.linalg.norm(x[s.E[:, 0]] - x[s.E[:, 1]], axis=1) / s.L
def four(W):   # four joints at most; the fifth share is taken off the others first, so a joint fades out instead of snapping off between neighbours
    t = np.argpartition(W, -5, axis=1)[:, -5:]; w = np.take_along_axis(W, t, 1); o = np.argsort(-w, axis=1); t, w = np.take_along_axis(t, o, 1), np.take_along_axis(w, o, 1); soft = w[:, :4] - w[:, 4:]; m = soft.sum(1) < .15; soft[m] = w[m, :4]; soft = np.where(soft < .002, 0, soft); return t[:, :4], soft / soft.sum(1, keepdims=True)
class Creases:   # angle between neighbouring triangles, posed against rest: finds crinkled skin that stretch alone misses
    def __init__(s, P, T):
        e = np.sort(np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]), axis=1); f = np.tile(np.arange(len(T)), 3); k = e[:, 0].astype(np.int64) * len(P) + e[:, 1]; o = np.argsort(k, kind="stable"); same = np.nonzero(k[o][1:] == k[o][:-1])[0]; s.T, s.a, s.b, s.e = T, f[o][same], f[o][same + 1], e[o][same]; s.r = s.angle(P)
    def angle(s, x): n = np.cross(x[s.T[:, 1]] - x[s.T[:, 0]], x[s.T[:, 2]] - x[s.T[:, 0]]); n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12); return np.degrees(np.arccos(np.clip((n[s.a] * n[s.b]).sum(1), -1, 1)))
    def share(s, x, over=25): return float((s.angle(x) - s.r > over).mean() * 100)
def full(W4, n): t, w = W4; K = np.zeros((len(t), n), np.float32); np.put_along_axis(K, t, w, 1); return K
def moments(pattern, k): return [(os.path.basename(f)[:-6], *K[i]) for f in sorted(glob.glob(pattern)) for K in [read(f)] for i in sorted({int(x) for x in np.linspace(0, len(K) - 1, k)})]
def own_skin(s, W, smooth=30, reach=REACH, quiet=False):
    F = W.copy()
    for _ in range(smooth): F = .4 * F + .6 * (s.A @ F)
    best = F.argmax(1)
    def one(j):
        core = np.nonzero((best == j) & (F[:, j] > .4))[0]; a, b = next((v for k, v in reach.items() if k in s.names[j]), (.02, .07))
        if not len(core): return j, None
        lab = connected_components(s.G[core][:, core], directed=False)[1]; cnt = np.bincount(lab); core = core[cnt[lab] >= .25 * cnt.max()]; d = dijkstra(s.G, indices=core, min_only=True, limit=b); t = np.clip((b - d) / (b - a), 0, 1); return j, (t * t * (3 - 2 * t)).astype(np.float32)
    with ThreadPoolExecutor(3) as ex:
        for j, t in ex.map(one, range(len(s.names))):
            if t is None: continue
            cut = F[:, j] * (1 - t); F[:, j] -= cut
            if not quiet and (cut > .05).sum() > 20: print("   %-12s let go of %6d points, worst %.2f" % (s.names[j], (cut > .05).sum(), cut.max()))
    lab = connected_components(s.G, directed=False)[1]; cnt = np.bincount(lab); loose = cnt[lab] < 1500   # a loose spike or tooth rides as one piece
    left = F.sum(1); left[loose] = 0; hold = left > .33; F[hold] /= left[hold, None]; low = np.nonzero(~hold & ~loose)[0]; AL = s.A[low]
    for _ in range(200): o = AL @ F; F[low] = o / np.maximum(o.sum(1, keepdims=True), 1e-6)
    for _ in range(smooth): F = .4 * F + .6 * (s.A @ F)
    for k in np.unique(lab[loose]): m = lab == k; F[m] = W[m].mean(0)
    return F / F.sum(1, keepdims=True), len(low)
def relax(s, F, MATS, rounds, t0=None, keep=None, cap=None):   # keep: points never to change; cap: one edge counts at most as stretched this many times, and how often it is stretched counts too (without it one wild edge buys thousands of small faults)
    n, nj = len(s.P), F.shape[1]
    def score(W4):
        with ThreadPoolExecutor(3) as ex: R = list(ex.map(lambda M: s.ratio(M, W4), MATS))
        if cap: often[:] = [np.mean([x > 2 for x in R], 0) + .5 * np.mean([x > 1.5 for x in R], 0)]
        return np.maximum.reduce(R), np.minimum.reduce(R)
    often = [0.]; bad = lambda r, c: np.clip((np.minimum(r, cap) if cap else r) - 1.5, 0, None) ** 2 + 4 * (r > 2) + 12 * np.clip(.5 - c, 0, None) ** 2 + 2 * (c < .25)   # stretched, and squashed into a crease
    F = full(four(F), nj); r, c = score(four(F)); f = often[0]
    for it in range(rounds):
        grow = np.zeros(n, bool); grow[s.E[r > 1.85].ravel()] = True
        for _ in range(RINGS[it % 8]): grow = grow | ((s.A @ grow.astype(np.float32)) > 0)
        if keep is not None: grow &= ~keep
        v = np.nonzero(grow)[0]; Av = s.A[v]; lab = np.full(n, -1); lab[v] = connected_components(Av[:, v], directed=False)[1]; G = F.copy()
        for _ in range(TURNS[it % 8]): G[v] = .35 * G[v] + .65 * (Av @ G)
        G[v] = full(four(G[v]), nj); r2, c2 = score(four(G)); f2 = often[0]; m = lab.max() + 1; e = np.maximum(lab[s.E[:, 0]], lab[s.E[:, 1]]); o = e >= 0; cost = lambda a, b, h: np.bincount(e[o], (bad(a, b) + 20 * h)[o], m); good = cost(r2, c2, f2) < cost(r, c, f) - 1e-9; take = np.zeros(n, bool); take[v] = good[lab[v]]; F[take] = G[take]; r, c = score(four(F)); f = often[0]
        print("   relax %d: patches %d, better %d | worst-moment edges past 2x %d, past 1.5x %d, under a quarter %d, worst %.1f%s" % (it + 1, m, good.sum(), (r > 2).sum(), (r > 1.5).sum(), (c < .25).sum(), r.max(), " | %.0f s" % (time.time() - t0) if t0 else ""), flush=True)
    return F
def table(s, jobs, sets):
    M = [s.mats(p) for _, _, p in jobs]; cr = Creases(s.P, s.T)
    for lab, W4 in sets:
        with ThreadPoolExecutor(3) as ex: R = list(ex.map(lambda m: (lambda r: ((r > 2).mean() * 100, (r > 1.5).mean() * 100, r.max(), (r < .25).mean() * 100, cr.share(s.pose(m, W4))))(s.ratio(m, W4)), M))
        a = np.array(R); print("%-8s past 2x %.3f%%  past 1.5x %.3f%%  worst %.1fx  squashed under a quarter %.3f%%  crinkled %.3f%%   (mean of %d moments, %d edges)" % (lab, a[:, 0].mean(), a[:, 1].mean(), a[:, 2].max(), a[:, 3].mean(), a[:, 4].mean(), len(jobs), len(s.E)))
if __name__ == "__main__":
    t0 = time.time(); glb, clips, out = sys.argv[1:4]; rounds = int(sys.argv[4]) if len(sys.argv) > 4 else 6; s = Skin(glb); print("points", len(s.P), "tris", len(s.T), "joints", len(s.names)); F, low = own_skin(s, s.W); print("points that lost their joint and took their neighbours' share:", low, "| %.0f s" % (time.time() - t0)); fit = moments(clips, 3); F2 = relax(s, F, [s.mats(p) for _, _, p in fit], rounds, t0)
    table(s, moments(clips, 5), [("live", four(s.W)), ("own", four(F)), ("relaxed", four(F2))]); np.savez(out, P=s.P, T=s.T, W=F2, inv=s.inv, first=s.first, names=s.names, parent=s.par, rest=s.REST); print("saved", out, "%.0f s" % (time.time() - t0))
