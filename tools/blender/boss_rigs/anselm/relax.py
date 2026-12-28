"""Anselm's body evened out over his own moves: only skin and armour under the cloth; his simulated cloth keeps its shares. python relax.py 1|2 [rounds] [moments per clip] -> relaxed_?.npz (W on the parted file's points)"""
import sys, os, glob, time; t0 = time.time(); sys.path[:0] = ["C:/Users/disha/AsurasPath/work/boss_rigs/lib", "C:/Users/disha/AsurasPath/work/boss_rigs/check3"]; from repair import *; import cliplib
ph = sys.argv[1]; ROUNDS = int(sys.argv[2]) if len(sys.argv) > 2 else 16; K = int(sys.argv[3]) if len(sys.argv) > 3 else 1
src = open("C:/Users/disha/AsurasPath/work/boss_rigs/check3/shen_measure.py").read().split("def both(G):")[0]; av = sys.argv; sys.argv = ["x", ph]; g = {}; exec(src, g); sys.argv = av; s = Skin("Shen_P%s_Parted.glb" % ph, apart=True); cl = [j for j, x in enumerate(s.names) if x.startswith("Cl_")]; cw = s.W[:, cl].sum(1); body = (cw[s.E[:, 0]] < .25) & (cw[s.E[:, 1]] < .25) & (s.L > .004); s.E, s.L = s.E[body], s.L[body]
# thin shells (the red veins, straps) lie a hair over the skin: each point listens as much to the skin under it as to its own shell, or the two drift apart and the edges fray
from scipy.spatial import cKDTree
own = connected_components(s.A, directed=False)[1]; dist, nb = cKDTree(s.P).query(s.P, k=14, distance_upper_bound=.012); ta, tb, tg = np.repeat(np.arange(len(s.P)), 14), nb.ravel(), dist.ravel(); k = np.isfinite(tg); ta, tb, tg = ta[k], tb[k], tg[k]; k = own[ta] != own[tb]; ta, tb, tg = ta[k], tb[k], tg[k]
k = (np.minimum(s.W[ta], s.W[tb]).sum(1) > .7) & (cw[ta] < .25) & (cw[tb] < .25); ta, tb, tg = ta[k], tb[k], tg[k]; tie = coo_matrix((1 / (tg + 1e-3), (ta, tb)), shape=s.A.shape).tocsr(); tie = tie + tie.T; has = np.asarray(tie.sum(1)).ravel(); tied = has > 0; s.A = (diags(np.where(tied, .5, 1.)) @ s.A + diags(np.where(tied, .5 / np.maximum(has, 1e-9), 0)) @ tie).tocsr().astype(np.float32); print("shell points tied to the skin under them: %d, pairs %d" % (tied.sum(), len(ta)), flush=True)
M = []
for c in sorted(glob.glob("C:/Users/disha/AsurasPath/assets/animations/opening_cast/shen/GrandmasterShen_P%s_*.rbxmx" % ph)):
    k = cliplib.read(c); t = np.array([x[0] for x in k])
    for q in (np.linspace(.3, .8, K) if K > 1 else [.5]): M.append((g["pose"](k[int(np.abs(t - q * t[-1]).argmin())][1]) @ s.RI).astype(np.float32))
def tell(W, what):
    with ThreadPoolExecutor(3) as ex: R = np.stack(list(ex.map(lambda m: s.ratio(m, four(W)), M)))
    drift = np.mean([np.linalg.norm(x[ta] - x[tb], axis=1) > tg + .006 for x in (s.pose(m, four(W)) for m in M)]) * 100
    print("%-7s body past 2x %.3f%%, past 1.5x %.3f%%, worst %.1fx, torn in half of all poses: %d edges, shells off their skin %.3f%% | %.0f s" % (what, (R > 2).mean() * 100, (R > 1.5).mean() * 100, R.max(), ((R > 2).mean(0) > .5).sum(), drift, time.time() - t0), flush=True); return (R > 2).mean(), (R > 1.5).mean(), drift
old = tell(s.W, "parted"); out = relax(s, s.W.copy(), M, ROUNDS, keep=cw > .25, cap=6); F = out[0] if isinstance(out, tuple) else out; F[:, cl] = np.minimum(F[:, cl], 1); new = tell(F, "relaxed")
if new[0] >= old[0] or new[1] >= old[1] or new[2] > old[2] * 1.1 + .02: sys.exit("evened out but not better: nothing written")
np.savez("relaxed_%s.npz" % ph, W=F[s.inv].astype(np.float32))
