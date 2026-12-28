"""Find the separate objects in a fused sculpt (plates, straps, cloth, fingers, stones) by the grooves between them. numpy only.
    v = grooves(P, T, reach)                       how deep each point sits in a groove, at that size (0 none, about 1 a sharp fold)
    seg = objects(P, T, v, small, merge)           one number per face; small = least area, merge = grooves shallower than this never part two objects
    picture(P, T, seg, eye, ...)                   a drawing with each object's number on it, to pick from by eye
python objects.py checks itself on two balls pressed together."""
import sys; sys.path.insert(0, "C:/Users/disha/AsurasPath/work/boss_rigs/lib"); from lab import *; from scipy.sparse import coo_matrix, diags; from PIL import Image, ImageDraw
def smooth_op(P, T): e = edges(T); L = np.linalg.norm(P[e[:, 0]] - P[e[:, 1]], axis=1); n = len(P); w = 1 / (L + 1e-6); A = coo_matrix((np.r_[w, w], (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), shape=(n, n)).tocsr(); return (diags(1 / np.maximum(np.asarray(A.sum(1)).ravel(), 1e-12)) @ A).tocsr(), np.median(L)
def point_normals(P, T): f = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]); N = np.zeros_like(P); [np.add.at(N, T[:, k], f) for k in range(3)]; return N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-15)
def grooves(P, T, reach):   # a point in a groove lies below the smoothed surface around it
    A, l = smooth_op(P, T); N = point_normals(P, T); n = int(np.clip((reach / l) ** 2, 3, 160)); Q = P.copy()
    for _ in range(n): Q = .3 * Q + .7 * (A @ Q)
    d = ((Q - P) * N).sum(1) / reach; return np.clip(d * 2.5, 0, 2)
def pairs(T, n): e = np.sort(np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]), 1).astype(np.int64); f = np.tile(np.arange(len(T)), 3); k = e[:, 0] * n + e[:, 1]; o = np.argsort(k, kind="stable"); s = np.nonzero(k[o][1:] == k[o][:-1])[0]; return f[o][s], f[o][s + 1], e[o][s]
def objects(P, T, v, small, merge, extra=None):   # extra: added wall height per pair, e.g. a change of colour
    a, b, e = pairs(T, len(P)); w = v[e].mean(1) + (0 if extra is None else extra(a, b)); L = np.linalg.norm(P[e[:, 0]] - P[e[:, 1]], axis=1); ar = np.linalg.norm(np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]), axis=1) / 2; area = ar.tolist(); up = list(range(len(T))); low = [0.0] * len(T)
    def find(x):
        while up[x] != x: up[x] = up[up[x]]; x = up[x]
        return x
    for i in np.argsort(w, kind="stable").tolist():   # flood upwards from the flats: a wall holds once both sides are big and it stands clear of both floors
        x, y = find(a[i]), find(b[i])
        if x != y and (min(area[x], area[y]) < small or w[i] < merge * .35):
            if area[x] < area[y]: x, y = y, x
            up[y] = x; area[x] += area[y]
    r = np.array([find(i) for i in range(len(T))]); u, seg = np.unique(r, return_inverse=True)
    while True:   # then join neighbours whose shared wall is shallow all along, shallowest first
        m = seg[a] != seg[b]; k = np.sort(np.c_[seg[a][m], seg[b][m]], 1); q, inv = np.unique(k, axis=0, return_inverse=True); inv = inv.ravel(); wall = np.bincount(inv, w[m] * L[m]) / np.bincount(inv, L[m]); o = np.argsort(wall); o = o[wall[o] < merge]
        if not len(o): break
        used, to = set(), np.arange(seg.max() + 1)
        for i in o:
            x, y = q[i]
            if x in used or y in used: continue
            used |= {x, y}; to[y] = x
        seg = np.unique(to[seg], return_inverse=True)[1]
    big = np.argsort(-np.bincount(seg, ar)); name = np.empty(len(big), int); name[big] = np.arange(len(big)); return name[seg]
def shades(n): g = np.random.default_rng(5); h = (np.arange(n) * .61803) % 1; s, v = g.uniform(.35, .75, n), g.uniform(.6, .95, n); i = (h * 6).astype(int) % 6; f = h * 6 - np.floor(h * 6); p, q, t = v * (1 - s), v * (1 - s * f), v * (1 - s * (1 - f)); return np.stack([np.choose(i, c) for c in ((v, q, p, p, t, v), (t, v, v, q, p, p), (p, p, t, v, v, q))], 1)
def picture(P, T, seg, eye, size=900, span=None, centre=None, least=60, only=None, tint=None):
    c = tint if tint is not None else shades(seg.max() + 1)[seg]; c0 = P.mean(0) if centre is None else np.asarray(centre, float); span = span or np.ptp(P, axis=0).max() * 1.05; t = slice(None) if only is None else only; im = Image.fromarray(draw(P, T[t], eye, size=size, span=span, centre=c0, col=c[t])); ids = np.arange(seg.max() + 1); code = np.stack([ids % 256, ids // 256, np.full(len(ids), 255)], 1) / 255.
    d = np.asarray(eye, float); d /= np.linalg.norm(d); r = np.cross((0, 1, 0), d); r /= np.linalg.norm(r); u = np.cross(d, r); cen = P[T[t]].mean(1); X = np.stack([(cen - c0) @ r * size / span + size / 2, size / 2 - (cen - c0) @ u * size / span], 1).round().astype(int); z = cen @ d; ok = ((X >= 0) & (X < size)).all(1); o = np.nonzero(ok)[0]; o = o[np.argsort(z[o])]; buf = np.full((size, size), -1); buf[X[o, 1], X[o, 0]] = seg[t][o]; dr = ImageDraw.Draw(im); y, x = np.nonzero(buf >= 0); s = buf[y, x]; cnt = np.bincount(s, minlength=len(ids))
    for k in np.nonzero(cnt > least)[0]: m = s == k; mx, my = np.median(x[m]), np.median(y[m]); j = np.argmin((x[m] - mx) ** 2 + (y[m] - my) ** 2); q = (x[m][j], y[m][j]); [dr.text((q[0] + i, q[1] + l), str(k), fill=(0, 0, 0), anchor="mm") for i in (-1, 0, 1) for l in (-1, 0, 1)]; dr.text(q, str(k), fill=(255, 255, 255), anchor="mm")
    return np.asarray(im)
if __name__ == "__main__":
    n = 70; h = 2.6 / n; g = np.linspace(-1.3 * 1.6, 1.3 * 1.6, int(n * 1.6)); th = np.linspace(0, 2 * np.pi, 120, endpoint=False); x = np.linspace(-1.55, 1.55, 160); r = np.sqrt(np.maximum(np.maximum(1 - (x - .6) ** 2, 1 - (x + .6) ** 2), 1e-4)); P = np.stack([np.repeat(x, 120), np.outer(r, np.cos(th)).ravel(), np.outer(r, np.sin(th)).ravel()], 1); i = np.arange(159)[:, None] * 120; j = np.arange(120); k = (j + 1) % 120; T = np.concatenate([np.stack([i + j, i + k, i + 120 + j], -1).reshape(-1, 3), np.stack([i + k, i + 120 + k, i + 120 + j], -1).reshape(-1, 3)]); f = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]); T = T if (f * (P[T].mean(1) * [0, 1, 1])).sum() > 0 else T[:, ::-1]
    s = objects(P, T, grooves(P, T, .12), .3, .15); c = P[T].mean(1)[:, 0]; assert s.max() == 1 and len(np.unique(s[c < -.05])) == 1 and len(np.unique(s[c > .05])) == 1, (s.max(), np.bincount(s)); print("two balls found as two objects, parted at the waist")
