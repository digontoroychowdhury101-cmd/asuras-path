"""The skeleton test measured: fingers round the pole (closed, not through it), planted feet, skin that tears.
python check.py SLIM.npz FILM.npz GLAIVE.npz"""
import sys
import numpy as np
z, f, g = (dict(np.load(p)) for p in sys.argv[1:4]); D = f["D"].astype(float); cols = [str(c) for c in f["cols"]]; P, F, I, w = z["P"].astype(float), z["F"], z["I"].astype(int), z["w"].astype(float); H = np.c_[P, np.ones(len(P))]; line = g["line"].astype(float); fps = int(f["fps"])


def skin(i, v): return sum(w[v, j, None] * np.einsum("nij,nj->ni", D[i][I[v, j]], H[v]) for j in range(4))


def off(X, S):
    """distance from the pole's middle line, in the pole's own rest place"""
    Y = (X - S[:, 3]) @ S[:, :3]; a, b = line[:-1], line[1:]; d = b - a; t = np.clip(((Y[:, None] - a) * d).sum(2) / (d * d).sum(1), 0, 1); return np.linalg.norm(Y[:, None] - a - t[..., None] * d, axis=2).min(1)


Lg = np.array([[np.inf]]); G = g["P"].astype(float); r = np.sort(off(G, np.eye(4)[:3])); R = float(np.median(r[r < .16])); print("pole's radius about %.3f" % R)
hold = lambda k: (w * np.isin(I, k)).sum(1)
for j, s in enumerate(("Right", "Left")):
    tips = {n: np.flatnonzero(hold([cols.index(s + n + str(q)) for q in (2, 3)]) > .7) for n in ("Thumb", "Index", "Middle", "Ring", "Little")}; rows = []
    for i in range(0, len(D), 5):
        if f["on"][i, j] < .98: continue
        rows.append([i / fps] + [x for v in tips.values() for q in [off(skin(i, v), f["shaft"][i]) - R] for x in (np.percentile(q, 3), np.mean(q < .04))])
    q = np.array(rows); print(s, "holds %.1f s. Finger: nearest skin to the pole's surface (minus = inside), middle / deepest / furthest" % (len(q) * 5 / fps))
    for k, n in enumerate(tips): c = q[:, 1 + 2 * k]; print("   %-7s %6.3f / %6.3f at %.1f s / %6.3f at %.1f s, skin touching %.0f%%" % (n, np.median(c), c.min(), q[c.argmin(), 0], c.max(), q[c.argmax(), 0], 100 * np.median(q[:, 2 + 2 * k])))
for s in ("Right", "Left"):
    v = np.flatnonzero(hold([cols.index("Sk_%sFoot" % s), cols.index(s + "Toes")]) > .8); v = v[P[v, 1] < np.percentile(P[v, 1], 12)]; X = np.array([skin(i, v) for i in range(len(D))]); low = X[:, :, 1].min(1); step = np.linalg.norm(np.diff(X[:, :, [0, 2]], axis=0), axis=2); down = (X[1:, :, 1] < -3.17) & (X[:-1, :, 1] < -3.17); k = np.where(down.any(1), np.where(down, step, 9).min(1), 0); print("%s foot: down %.0f%% of the time, sole slides at most %.3f a picture (%.1f s), %.2f in all; lowest %.3f under the floor" % (s, 100 * down.any(1).mean(), k.max(), k.argmax() / fps, k.sum(), -3.19 - low.min()))
e = np.unique(np.sort(np.vstack([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]), 1), axis=0); l0 = np.linalg.norm(P[e[:, 0]] - P[e[:, 1]], axis=1); e = e[l0 > .004]; l0 = l0[l0 > .004]; who = np.char.replace(np.char.rstrip(z["who"].astype(str), "_0123456789"), "Shen1_", ""); kinds, wi = np.unique(who, return_inverse=True); of = np.zeros(len(P), int); of[F] = wi[:, None]; tot = np.zeros(len(kinds)); al = np.arange(len(P)); fr = range(15, len(D), 80)
if "feet" in sys.argv: sys.exit()
for i in fr: X = skin(i, al); l = np.linalg.norm(X[e[:, 0]] - X[e[:, 1]], axis=1); bad = (l > 2 * l0) & (l - l0 > .03); tot += np.bincount(of[e[bad, 0]], minlength=len(kinds))
print("edges torn (twice as long and .03 more) a picture:", {str(kinds[k]): round(tot[k] / len(fr), 1) for k in np.argsort(-tot)[:12]}, "of", len(e))
