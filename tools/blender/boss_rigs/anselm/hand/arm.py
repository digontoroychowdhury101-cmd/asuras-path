"""The right bracer is torn on its inner side: the whole left one is mirrored, laid over it, and its top edge drawn onto the sleeve.
python arm.py OUTDIR (reads hand.npz, hand_rig.npz, right_rig.npz) -> bracer.npz, bracer_new.png"""
import sys
import numpy as np
sys.path.insert(0, "C:/Users/disha/AsurasPath/work/boss_rigs/lib")
from lab import load_skin, draw, sheet
from right import normals
from trace import joined, graph, cKDTree
from scipy.optimize import least_squares
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial.transform import Rotation
UP = "C:/Users/disha/AsurasPath/work/boss_rigs/anselm/up/out/Anselm_P1_%s.glb"; TEX = "C:/Users/disha/AsurasPath/work/shen_import/tex_p1_color.npy"


def pieces(n, F, on):
    """triangles that hang together by their edges, among those switched on"""
    e = np.sort(np.r_[F[:, :2], F[:, 1:], F[:, [2, 0]]], 1); _, k = np.unique(e, axis=0, return_inverse=True); t = np.tile(np.arange(len(F)), 3); o = np.argsort(k.ravel(), kind="stable"); same = k.ravel()[o][1:] == k.ravel()[o][:-1]; a, b = t[o][:-1][same], t[o][1:][same]; ok = on[a] == on[b]
    return connected_components(coo_matrix((np.ones(ok.sum()), (a[ok], b[ok])), (len(F),) * 2), directed=False)[1]


def split(d, tex, side):
    """lower arm -> points, triangles, which of them are the red bracer, which the sleeve"""
    name = "Shen1_%sLowerArm" % side; k = np.flatnonzero(d["chunk"] == name); T = d["T"][np.isin(d["T"][:, 0], k)]; inv = joined(d["P"][k]); F = inv[T - k[0]]; good = (F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2]); T, F = T[good], F[good]; X = d["P"][k][np.unique(inv, return_index=True)[1]]
    uv = d["UV"][T].mean(1) % 1; h, w = tex.shape[:2]; c = tex[np.minimum((uv[:, 1] * h).astype(int), h - 1), np.minimum((uv[:, 0] * w).astype(int), w - 1), :3].astype(float); red = (c[:, 0] > 1.7 * c[:, 1]) & (c[:, 0] > 1.7 * c[:, 2])
    for _ in range(4):      # small islands take the colour round them
        g = pieces(len(X), F, red); n = np.bincount(g); red = np.where(n[g] < 150, ~red, red)
    g = pieces(len(X), F, red); n = np.bincount(g); big = lambda on: g == np.argmax(np.where(np.isin(np.arange(len(n)), g[on]), n, 0)); return X, F, T, big(red), big(~red), red, n


def loops(F):
    e, c = np.unique(np.sort(np.r_[F[:, :2], F[:, 1:], F[:, [2, 0]]], 1), axis=0, return_counts=True); e = e[c == 1]; g = connected_components(coo_matrix((np.ones(len(e)), e.T), (F.max() + 1,) * 2), directed=False)[1]; return [e[g[e[:, 0]] == q] for q in np.unique(g[e[:, 0]])]


if __name__ == "__main__":
    O = sys.argv[1]; d = load_skin(UP % "A"); raw = np.load(TEX); tex = raw / 255.0; m = np.array([-1, 1, 1.0])
    XL, FL, TL, red, _, _, n = split(d, raw, "Left"); print("left arm pieces", sorted(n[n > 0])[::-1][:6], "bracer", red.sum()); F, T = FL[red], TL[red]; ids = np.unique(F); at = np.full(len(XL), -1); at[ids] = np.arange(len(ids)); X, F = XL[ids] * m, at[F][:, ::-1]
    for l in loops(F): print("   edge", len(l), X[np.unique(l)].mean(0).round(3))
    XR, FR, TR, old, sleeve, _, n = split(d, raw, "Right"); print("right arm pieces", sorted(n[n > 0])[::-1][:8], "bracer", old.sum(), "sleeve", sleeve.sum(), "left out", (~old & ~sleeve).sum())
    hand, right = np.load(O + "/hand_rig.npz"), np.load(O + "/right_rig.npz"); dist, own = cKDTree(hand["X"] * m).query(X); low = np.flatnonzero(dist < 6e-4); print("points shared with the hand", len(low)); goal = right["X"][own[low]]
    Y, NY, N, c = XR[np.unique(FR[old])], normals(XR, FR)[np.unique(FR[old])], normals(X, F), X.mean(0); tree = cKDTree(np.c_[Y, .06 * NY]); v = np.zeros(6)
    for step in range(60):
        R = Rotation.from_rotvec(v[:3]).as_matrix(); q = (X - c) @ R.T + c + v[3:]; g, k = tree.query(np.c_[q, .06 * N @ R.T]); keep = g < np.quantile(g, .8)
        f = lambda v: np.concatenate([(((X[keep] - c) @ Rotation.from_rotvec(v[:3]).as_matrix().T + c + v[3:] - Y[k[keep]]) * NY[k[keep]]).sum(1), .6 * ((X[low] - c) @ Rotation.from_rotvec(v[:3]).as_matrix().T + c + v[3:] - goal).ravel()]); v = least_squares(f, v, max_nfev=3).x
    R = Rotation.from_rotvec(v[:3]).as_matrix(); q = (X - c) @ R.T + c + v[3:]; print("laid over: turn %.0f, gap median %.3f, nine tenths %.3f; hand's edge off by %.3f, %.3f at most" % (np.degrees(np.linalg.norm(v[:3])), np.median(g), np.quantile(g, .9), np.median(np.linalg.norm(q[low] - goal, axis=1)), np.linalg.norm(q[low] - goal, axis=1).max()))
    np.savez(O + "/bracer.npz", X=q, F=F, T=T, ids=ids, low=low, own=own[low], XR=XR, FR=FR, TR=TR, old=old, sleeve=sleeve)
    UV = d["UV"]; cc = Y.mean(0); rows, lab = [], []
    views = ((0, 0, -1), (1, 0, 0), (-1, 0, 0), (0, 0, 1), (-.5, -1, .3))
    rows.append([draw(XR, FR[old | sleeve], e, size=520, span=1.0, centre=cc, tex=tex, UVc=UV[TR[old | sleeve]]) for e in views]); lab.append(["today"] + [""] * 4)
    P = np.vstack([q, XR]); FF = np.vstack([F, FR[sleeve] + len(q)]); U = np.vstack([UV[T][:, ::-1], UV[TR[sleeve]]]); rows.append([draw(P, FF, e, size=520, span=1.0, centre=cc, tex=tex, UVc=U) for e in views]); lab.append(["mirrored bracer laid in, edges not joined yet"] + [""] * 4); sheet(rows, O + "/bracer_new.png", lab)
