"""Hair of the painted head as locks of its own (used by head.py). The modelled side locks and the hair behind his ears are torn pieces: they are pressed flat, and flat pointed locks, each with its strands painted on, are laid over them in the way the painting's hair falls. The same locks make the body of his brows and the ends of moustache and beard."""
import numpy as np
from scipy.spatial import cKDTree
from face import add, MID, u
from head_hair import LINE
ROUND = 6                                    # points round a lock
WINDOW = .17                                 # how much of the strand picture's width one lock shows


def torn(P, hair):
    """points of the torn pieces: the locks before his ears, the shards behind them; and the loops that stand off at the sides"""
    s, y, z = np.abs(P[:, 0] - MID), P[:, 1], P[:, 2]; front = hair & (z < -.24) & (y < 2.055) & (s > np.interp(y, (1.60, 1.85, 2.0, 2.12), (.175, .188, .200, .212))); back = hair & (z >= -.24) & (z < .16) & (y < 2.02) & (s > .17) | hair & (z > -.24) & (z < .03) & (y > 2.015) & (y < 2.145) & (s > .288); loops = (s > .335) & (y < 2.15) & (z < .10) & hair; return front, back, loops | hair & (z < -.24) & (P[:, 0] < MID) & ((y < 1.83) & (s > .183) | (y > 1.42) & (y < 1.70) & (s > np.interp(y, (1.42, 1.70), (.148, .168))))      # below his jaw the left side lock hangs free: nothing to press it onto; the right one lies on neck and beard


def lock(path, wide, thick, out):
    """a flat lock along the points of path, widest in its first half, ending in a point; out = which way its flat side looks"""
    n = len(path); d = u(np.gradient(path, axis=0)); side = u(np.cross(d, out)); up = np.cross(side, d); a = np.arange(ROUND) * 2 * np.pi / ROUND; X = path[:, None] + side[:, None] * (np.cos(a)[None, :, None] * wide[:, None, None]) + up[:, None] * (np.sin(a)[None, :, None] * thick[:, None, None]); at = lambda i, j: i * ROUND + j % ROUND
    F = np.array([f for i in range(n - 1) for j in range(ROUND) for f in ((at(i, j), at(i, j + 1), at(i + 1, j)), (at(i, j + 1), at(i + 1, j + 1), at(i + 1, j)))]); X = X.reshape(-1, 3); q = X[F]; mid = np.repeat((path[:-1] + path[1:]) / 2, 2 * ROUND, 0)
    if (np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]) * (q.mean(1) - mid)).sum() < 0: F = F[:, ::-1]
    return X, F, np.tile((np.cos(a) + 1) / 2, n), np.repeat(np.linspace(0, 1, n), ROUND)


class Ground:
    """what a lock lies on: it is lifted off the head's surface and out of the beads"""
    def __init__(self, P, F, balls, r):
        q = P[F]; n = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]); N = np.zeros_like(P); [np.add.at(N, F[:, i], n) for i in range(3)]; use = np.unique(F); self.P, self.N = P[use], u(N[use]); self.tree = cKDTree(self.P); self.balls, self.r = balls, r

    def lift(self, path, high, far=.05):
        path = path.copy()
        for _ in range(3):
            d, i = self.tree.query(path, k=6); n = u(self.N[i].mean(1)); h = ((path - self.P[i].mean(1)) * n).sum(1); near = d[:, 0] < far; want = high * np.minimum(np.linspace(0, 4, len(path)), 1) - .003 * np.maximum(1 - np.linspace(0, 6, len(path)), 0); path += (np.maximum(want - h, 0) * near)[:, None] * n      # the root grows out of the hair below it
            for c, r in zip(self.balls, self.r): v = path - c; e = np.linalg.norm(v, axis=1); path += (np.maximum(r + .006 - e, 0) / np.maximum(e, 1e-6))[:, None] * v
            path[1:-1] = (path[:-2] + 2 * path[1:-1] + path[2:]) / 4
        return path, n


def curve(a, b, c, d, n): t = np.linspace(0, 1, n)[:, None]; return a * (1 - t) ** 3 + 3 * b * t * (1 - t) ** 2 + 3 * c * t * t * (1 - t) + d * t ** 3


def width(n, w, root=.03): t = np.linspace(0, 1, n); return w * np.minimum(root + (1 - root) * t / .30, 1) ** .8 * np.clip(1.004 - t, .004, 1) ** .62


def sides(ground, hairy, rng):
    """the locks from his temples down before the ears, and those behind the ears that run into his long hair"""
    out = []; s_, y_, z_ = np.abs(hairy[:, 0] - MID), hairy[:, 1], hairy[:, 2]
    for side in (1, -1):
        mine = (hairy[:, 0] - MID) * side > 0; roots = hairy[mine & (y_ > 2.056) & (y_ < 2.105) & (s_ > .205) & (s_ < .262) & (z_ < -.24)]; bundle = [np.array((x, y, -.335)) for x, y in ((.232, 1.60), (.250, 1.74))]; sway = [rng.normal(0, .010, 2) for _ in bundle]
        for n in range(17 if len(roots) else 0):      # three layers: wide ones first, narrow ones over them, single ones that end early
            a = roots[rng.integers(len(roots))]; g = int(rng.random() < .35); e = bundle[g] + rng.normal(0, (.007, .045, .006)); layer = n % 3; e[1] += (0, .05, .14)[layer]; e = np.array((MID + side * e[0], e[1], e[2])); far = np.linalg.norm(e - a); b = a + np.array((side * (.006 + sway[g][0]), -.32 * far, -.012)); c = e + np.array((side * (-.016 + sway[g][1]), .36 * far, .004)); w = (.0105, .0070, .0038)[layer] * rng.uniform(.8, 1.2); p = curve(a, b, c, e, 14); t = np.linspace(0, 1, 14); p[:, 0] += side * (.012 * np.sin(t * 5.2 + 1.3 * g) + .004 * np.sin(t * 9 + n)) * t; p[:, 2] += .008 * np.sin(t * 4.4 + g) * t; p, up = ground.lift(p, .004 + .003 * layer); out.append((p, width(14, w), width(14, w * .36), up, 1.))
        roots = hairy[mine & (y_ > 2.05) & (y_ < 2.20) & (s_ > .22) & (z_ > -.11) & (z_ < .19)]
        for n in range(100 if len(roots) else 0):
            a = roots[rng.integers(len(roots))]; layer = n % 3; long = rng.uniform(.38, .60) * (1, .85, .6)[layer]; go = u(np.array((side * rng.uniform(-.06, .16), -1., rng.uniform(.25, .75)))); e = a + go * long; b = a + np.array((side * .020, -.30 * long, .05 * long)); c = e - u(go + (0, 0, .5)) * long * .33; w = (.0270, .0140, .0060)[layer] * rng.uniform(.8, 1.2); p = curve(a, b, c, e, 13); t = np.linspace(0, 1, 13); p[:, 2] += .012 * np.sin(5 * t + n) * t; p, up = ground.lift(p, .003 + .005 * layer); up = u(up + np.array((side * .8, 0, 0))); out.append((p, width(13, w), width(13, w * .36), up, 1.))
    return out


def beard(ground, hairy, rng):
    """over moustache and beard: locks that follow the way they fall and end past the modelled ends, each in a point"""
    out = []; s_, y_, z_ = np.abs(hairy[:, 0] - MID), hairy[:, 1], hairy[:, 2]
    for side in (1, -1):
        mine = (hairy[:, 0] - MID) * side > 0; m = hairy[mine & (y_ > 1.80) & (y_ < 1.885) & (s_ > .055) & (s_ < .125) & (z_ < -.44)]
        for n in range(9 if len(m) else 0): a = m[rng.integers(len(m))]; e = np.array((MID + side * rng.uniform(.125, .172), rng.uniform(1.42, 1.72), rng.uniform(-.47, -.42))); long = np.linalg.norm(e - a); b = a + np.array((side * .045, -.10 * long, .004)); c = e + np.array((side * .012, .45 * long, 0)); w = rng.uniform(.0045, .0095); p, up = ground.lift(curve(a, b, c, e, 14), .003); out.append((p, width(14, w), width(14, w * .4), up, 1.))
        m = hairy[mine & (y_ > 1.12) & (y_ < 1.60) & (s_ < .175) & (z_ < -.42)]
        for n in range(24 if len(m) else 0): a = m[rng.integers(len(m))]; long = rng.uniform(.18, .38); e = a + np.array(((MID - a[0]) * long * rng.uniform(.4, 1.2) + rng.normal(0, .008), -long, rng.uniform(-.01, .02))); b = a + np.array((rng.normal(0, .006), -.33 * long, -.004)); c = e + np.array((rng.normal(0, .012), .33 * long, -.006)); w = rng.uniform(.0045, .0105); p, up = ground.lift(curve(a, b, c, e, 13), .0025); out.append((p, width(13, w), width(13, w * .4), up, 1.))
    return out


def brows(ground, rng):
    """the thick soft body of each brow, and its long ends that hang out past the temple as in the painting"""
    out = []; T = ground.tree
    for side in (1, -1):
        for n in range(66):
            far = n >= 58; layer = n % 2; s = rng.uniform(.150, .212) if far else .018 + .180 * (n + rng.random()) / 58; y = np.interp(s, *LINE) + rng.uniform(-.0105, .0105) * np.interp(s, (.02, .07, .2), (.7, 1, .7)); a = np.radians(np.interp(s, (.015, .05, .10, .15, .20), (46, 30, 17, 2, -16)) + rng.normal(0, 4)); long = rng.uniform(.13, .23) if far else np.interp(s, (.02, .06, .20), (.034, .056, .075)) * rng.uniform(.8, 1.2); k = 13 if far else 7; t = np.linspace(0, 1, k); b = a - np.radians(rng.uniform(60, 96) if far else rng.uniform(8, 24)) * t ** 1.3; step = long / (k - 1); q = np.c_[s + np.r_[0, np.cumsum(np.cos(b[1:]) * step)], y + np.r_[0, np.cumsum(np.sin(b[1:]) * step)]]
            root = ground.P[(np.abs(ground.P[:, 0] - MID - side * s) < .012) & (np.abs(ground.P[:, 1] - y) < .012) & (ground.P[:, 2] < -.33)]; z = (root[:, 2].min() if len(root) else -.45) + np.interp(q[:, 0], (s, .20, .30), (0, .05 * (s < .2), .10)); p = np.c_[MID + side * q[:, 0], q[:, 1], z]; w = rng.uniform(.0028, .0040) if far else rng.uniform(.0036, .0058); p, up = ground.lift(p, .002 + .002 * layer + (.012 * t if far else .004 * t), .03); out.append((p, width(k, w, .25), width(k, w * .45, .25), up, 0.))
    return out


def plant(m, locks, area, rng):
    """locks as closed pieces, held by what the head beside their roots is held by"""
    n = len(m["P"]); tree = cKDTree(m["P"]); P, F, C, H, at = [], [], [], [], 0
    for path, wide, thick, up, shade in locks: X, G, x, t = lock(path, wide, thick, up); x0 = rng.uniform(0, .50) if shade == 0 else rng.uniform(.12, 1 - WINDOW); uv = area("Hair", np.stack([x0 + WINDOW * x, .22 + .76 * t], -1)); P.append(X); F.append(G + at); C.append(uv[G]); H.append(np.repeat(m["W"][tree.query(path[:1])[1]], len(X), 0)); at += len(X)
    print("locks: %d, %d triangles" % (len(locks), sum(map(len, F)))); return add(m, np.vstack(P), np.vstack(F), np.concatenate(C), np.vstack(H), "Shen1_Hairs")


if __name__ == "__main__":      # a lock is closed, points outwards and ends in a point; lifting takes it out of the ground
    p = np.c_[np.zeros(9), np.linspace(0, -.2, 9), np.zeros(9)]; X, F, x, t = lock(p, width(9, .01), width(9, .004), np.tile((0, 0, -1.), (9, 1))); q = X[F]; assert (np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]) * (q.mean(1) * (1, 0, 1))).sum(1).min() > -1e-9; assert max(np.ptp(X[-ROUND:], axis=0).max(), np.ptp(X[:ROUND], axis=0).max()) < .003 and np.ptp(X[3 * ROUND:4 * ROUND, 0]) > .014
    g = np.stack(np.meshgrid(np.linspace(-.1, .1, 21), np.linspace(-.3, .1, 41)), -1).reshape(-1, 2); S = np.c_[g, np.zeros(len(g))]; I = np.arange(len(g)).reshape(41, 21); T = np.r_[np.c_[I[:-1, :-1].ravel(), I[1:, :-1].ravel(), I[:-1, 1:].ravel()], np.c_[I[:-1, 1:].ravel(), I[1:, :-1].ravel(), I[1:, 1:].ravel()]]; G = Ground(S, T, np.zeros((0, 3)), []); s = np.sign(G.N[:, 2].mean()); L, _ = G.lift(p - (0, 0, .01 * s), .004); assert L[0, 2] * s < -.001 and (L[3:-1, 2] * s).min() > .003, L[:, 2]; print("ok")
