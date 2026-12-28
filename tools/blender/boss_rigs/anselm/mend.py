"""Anselm's first form, cloth mended where the sculpt had been cut apart: the right sleeve's underside and the robe under his right hand (the torn border runs on).
python mend.py OUTDIR: OUTDIR/body_form1.npz -> OUTDIR/body_mended.npz (welded points P with N and W, triangles T, corner UVs, chunk a triangle, fresh)"""
import sys
import numpy as np
from scipy.spatial import cKDTree
sys.path[:0] = ["C:/Users/disha/AsurasPath/work/boss_rigs/lib"]
from patch import patch, stamp, rims
from lab import weld
u = lambda v: np.asarray(v, float) / np.linalg.norm(v)


def main(O):
    b = np.load(O + "/body_form1.npz"); W, T = b["W"], b["T"]; first, w = weld(b["P"]); far = np.abs(W - W[first][w]).sum(1) > .3; _, first, w = np.unique(w * 2 + far, return_index=True, return_inverse=True); w = w.ravel()      # points in one place held by different joints are the two sides of a cut and stay two
    F = w[T]; ok = (F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2]); P = b["P"][first]; m = dict(P=P, F=F[ok], C=b["UV"][T[ok]].astype(float), W=W[first].astype(float), who=b["chunk"][T[ok][:, 0]], fresh=np.zeros(ok.sum(), bool)); n0 = len(P); print("%d points kept apart along cuts" % far.sum())
    tex = np.load("C:/Users/disha/AsurasPath/work/shen_import/tex_p1_color.npy", mmap_mode="r"); sl = np.flatnonzero(m["who"] == "Shen1_RightLowerArm"); cen = P[m["F"][sl]].mean(1); uv = m["C"][sl].mean(1) % 1; px = np.array([tex[int(v * (tex.shape[0] - 1)), int(x * (tex.shape[1] - 1)), :3] for x, v in uv]).min(1)
    cream = cen[px > 115]; cream = cream[cKDTree(cen[px < 102]).query(cream)[0] > .03]; tree = cKDTree(cream)      # plain cream cloth, well away from red and blue
    m = patch(m, (1.07, .2, .13), 2, lambda c: cream[tree.query(c)[1]]); m = patch(m, (.72, -.53, -.4), 1, lambda c: c); m = patch(m, (.76, -.34, -.25), 1, lambda c: c + (0, .08, .05))
    eye = u((1, 0, -.6)); r = u(np.cross((0, 1, 0), eye)); mid = np.array((.72, -.6, -.42)); low = np.array((mid @ r, mid @ np.cross(eye, r))) + (-.066, -.023); run = np.array((.126, .136)); c = m["P"][m["F"]].mean(1); hem = np.flatnonzero(m["fresh"] & (np.linalg.norm(c - (.72, -.55, -.4), axis=1) < .17) & (c[:, 1] < -.42))
    m = stamp(m, hem, eye, lambda X: np.array((-.15, -.11)) + .026 * np.clip((X - low) @ run / (run @ run), -.3, 1.3)[..., None] * (.73, -.68))      # the woven border copied from just below, turned a little so it meets the upper piece
    N = b["N"][first]; fn = np.cross(m["P"][m["F"][:, 1]] - m["P"][m["F"][:, 0]], m["P"][m["F"][:, 2]] - m["P"][m["F"][:, 0]]); N2 = np.zeros_like(m["P"]); [np.add.at(N2, m["F"][:, i], fn) for i in range(3)]; N2 /= np.linalg.norm(N2, axis=1, keepdims=True) + 1e-12; new = np.unique(m["F"][m["fresh"]]); N = np.vstack([N, np.zeros((len(m["P"]) - n0, 3))]); N[new] = N2[new]
    print("open edges left, by loop:", sorted((len(l) for l in rims(m["F"])), reverse=True)[:12]); np.savez(O + "/body_mended.npz", P=m["P"], N=N, UV=m["C"], W=m["W"].astype("f4"), T=m["F"], chunk=m["who"], fresh=m["fresh"], names=b["names"], order=b["order"], places=b["places"])


main(sys.argv[1])
