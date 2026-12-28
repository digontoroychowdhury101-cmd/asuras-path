"""Anselm's necklace as a full loop: the sculptor's nine beads stay where they are, the string goes on up his left side and round the nape, every bead is its own closed shape on its own joint. Used by body.py."""
import numpy as np
from scipy.spatial import cKDTree
from patch import rims
MADE = np.array([(.154, 1.732, -.038), (.258, 1.632, -.222), (.25, 1.512, -.383), (.229, 1.365, -.518), (.173, 1.201, -.614), (.121, 1.023, -.695), (.002, .879, -.783), (-.172, .809, -.8), (-.318, .891, -.745)])      # measured on the sculpt, as is CUT, the size he cut them: across, along the string (pressed in to .086), out from the chest. HALF is ours: so large that every neighbour touches, also while he walks; the string itself keeps his spacing
ON = np.array([(-.40, 1.04, -.70), (-.445, 1.20, -.614), (-.485, 1.365, -.518), (-.505, 1.512, -.383), (-.50, 1.625, -.215), (-.405, 1.72, -.03), (-.28, 1.75, .11), (-.12, 1.76, .15), (.04, 1.75, .11)])      # up his left side as on his right, then under the hair
CUT = np.array((.104, .100, .120)); HALF = np.array((.1144, .118, .1272)); GAP = .2; unit = lambda v: v / (np.linalg.norm(v, axis=-1, keepdims=True) + 1e-12)


def lay(skin, normal):
    """where the new beads lie: evenly strung between the last and the first old one, resting on the cloth"""
    path = np.vstack([MADE[-1], ON, MADE[0]]); at = np.r_[0, np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))]; n = int(round(at[-1] / GAP)) - 1; t = np.linspace(0, at[-1], n + 2); X = np.stack([np.interp(t, at, path[:, i]) for i in range(3)], 1); tree = cKDTree(skin); path = np.stack([np.interp(np.linspace(0, at[-1], 600), at, path[:, i]) for i in range(3)], 1); hang = (X[:, 2] < -.08)[:, None] * 1.      # under the hair there is no skin to lie on: those keep to the path
    for _ in range(300):
        j = tree.query(X, 24)[1]; N = unit(normal[j].mean(1)); deep = ((X[:, None] - skin[j]) * N[:, None]).sum(2).min(1); X[1:-1] += (hang * N * np.clip(CUT[1] - .005 - deep, -.01, .05)[:, None])[1:-1] * .5; X += .1 * hang * (path[np.linalg.norm(path - X[:, None], axis=2).argmin(1)] - X)
        for k in range(n + 1): v = X[k + 1] - X[k]; s = np.linalg.norm(v); c = v * (1 - at[-1] / (n + 1) / s) * .5; X[k] += c * (k > 0); X[k + 1] -= c * (k < n)
    return np.vstack([MADE, X[1:-1]])


def frames(X, skin, normal):
    """rest frame of each bead: x across, y back up the string, z away from the body"""
    y = unit(np.roll(X, 1, 0) - np.roll(X, -1, 0)); z = unit(normal[cKDTree(skin).query(X, 40)[1]].mean(1)); z = unit(z - (z * y).sum(1, keepdims=True) * y); M = np.tile(np.eye(4), (len(X), 1, 1)); M[:, :3, 0], M[:, :3, 1], M[:, :3, 2], M[:, :3, 3] = np.cross(y, z), y, z, X; return M


def ball(n=18, m=11):
    """an egg, pressed in at both ends of the string"""
    th = np.linspace(0, np.pi, m + 2); ring = [(np.sin(a) * np.cos(b), np.cos(a), np.sin(a) * np.sin(b)) for a in th[1:-1] for b in np.arange(n) * 2 * np.pi / n]; V = np.array([(0, .86, 0)] + ring + [(0, -.86, 0)], float); k = lambda i, j: 1 + i * n + j % n
    T = np.array([(0, k(0, j + 1), k(0, j)) for j in range(n)] + [t for i in range(m - 1) for j in range(n) for t in ((k(i, j), k(i, j + 1), k(i + 1, j)), (k(i, j + 1), k(i + 1, j + 1), k(i + 1, j)))] + [(len(V) - 1, k(m - 1, j), k(m - 1, j + 1)) for j in range(n)])
    return V, T if (np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]) * V[T].mean(1)).sum() > 0 else T[:, ::-1]


def strip(m):
    """the fused beads off, the cloth behind them given back to the chest; the old beads' triangles come back too, for their picture"""
    tex = np.load("C:/Users/disha/AsurasPath/work/shen_import/tex_p1_color.npy", mmap_mode="r"); bd = np.flatnonzero(m["who"] == "Shen1_Beads"); uv = m["C"][bd].mean(1) % 1; px = np.array([tex[int(v * (tex.shape[0] - 1)), int(x * (tex.shape[1] - 1)), :3] for x, v in uv]).astype(int); d, who = cKDTree(MADE).query(m["P"][m["F"][bd]].mean(1)); wood = (px[:, 0] >= px[:, 2]) & (px.max(1) < 130) & (d < .15); print("old beads: %d triangles, %d of cloth behind them kept" % (wood.sum(), (~wood).sum()))
    keep = np.ones(len(m["F"]), bool); keep[bd[wood]] = False; old = (m["P"][m["F"][bd[wood]]], m["C"][bd[wood]], who[wood]); m = {**m, **{k: m[k][keep] for k in ("F", "C", "who", "fresh")}}; m["who"][m["who"] == "Shen1_Beads"] = "Shen1_UpperTorso"; return m, old


def string(m, old):
    """all beads whole and new, each held by a joint of its own (the last columns of W); returns m and the beads' rest frames"""
    w = np.char.replace(np.char.rstrip(m["who"].astype(str), "_0123456789"), "Shen1_", ""); ids = np.unique(m["F"][np.isin(w, ("UpperTorso", "RightMantle", "LeftMantle", "LowerTorso"))]); X = lay(m["P"][ids], m["N"][ids]); M = frames(X, m["P"][ids], m["N"][ids]); V, T = ball(); n0, k = len(m["P"]), len(X); mid = V[T].mean(1)
    P = np.concatenate([V * HALF @ f[:3, :3].T + f[:3, 3] for f in M]); N = np.concatenate([unit(V / HALF) @ f[:3, :3].T for f in M]); F = np.concatenate([T + n0 + i * len(V) for i in range(k)]); C = np.zeros((k, len(T), 3, 2)); W = np.zeros((n0 + len(P), m["W"].shape[1] + k), "f4"); W[:n0, :-k] = m["W"]; W[n0 + np.arange(len(P)), m["W"].shape[1] + np.repeat(np.arange(k), len(V))] = 1
    for i in range(k):      # its wood from one of the sculptor's own beads; the far side, which he never painted, mirrors the near one
        s = i if 1 <= i <= 7 else 1 + (i * 3) % 7; q = old[2] == s; tri = (old[0][q] - MADE[s]) @ M[s][:3, :3] / CUT; uv = old[1][q]; near = cKDTree(unit(tri.mean(1))); front = V[T] * np.where(mid[:, None, 2:] < 0, (1, 1, -1), 1); hit = near.query(unit(front.mean(1)))[1]
        for j, t in enumerate(hit): A = tri[t]; e = np.c_[A[1] - A[0], A[2] - A[0]]; h = np.linalg.lstsq(e, (front[j] - front[j].mean(0) + A.mean(0) - A[0]).T, rcond=None)[0]; b = np.clip(np.c_[1 - h.sum(0), h.T], 0, 1); C[i, j] = b / b.sum(1, keepdims=True) @ uv[t]
    print("%d beads, %.3f to %.3f apart, %d triangles" % (k, *(f(np.linalg.norm(X - np.roll(X, -1, 0), axis=1)) for f in (np.min, np.max)), len(F))); return dict(P=np.vstack([m["P"], P]), N=np.vstack([m["N"], N]), W=W, F=np.vstack([m["F"], F]), C=np.vstack([m["C"], C.reshape(-1, 3, 2)]), who=np.r_[m["who"], ["Shen1_Necklace"] * len(F)], fresh=np.r_[m["fresh"], np.zeros(len(F), bool)]), M


if __name__ == "__main__":
    V, T = ball(); assert not rims(T) and len(np.unique(np.sort(np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]), 1), axis=0)) * 2 == 3 * len(T) and len(V) - len(T) / 2 == 2, "ball"; print("bead ok, %d triangles" % len(T))
