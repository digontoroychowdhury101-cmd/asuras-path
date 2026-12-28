"""The wrist of a hand on the shaft, over a whole clip: which way round the shaft the hand sits and how far the elbow swings, chosen for all pictures together, so the wrist stays easy and nothing jumps. Where no way round is easy (the shaft runs nearly along the forearm), lean() finds the smallest turn of the shaft about the place where its blade drags.
python wrist.py    checks the search on a made-up road"""
import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.optimize import minimize
from scipy.spatial import cKDTree
STEP, ROUND, SWING = 6, np.arange(-180, 180, 10.0), np.arange(-60, 61, 15.0)
HARD = 75, 50      # degrees of twist and bend above which a wrist looks broken


def cheapest(cost, dp, sw, turn=25.0):
    """one state per key picture, cheapest over the whole road. cost: keys x states; dp wraps at 360"""
    d = (dp[:, None] - dp[None] + 180) % 360 - 180; go = (d / turn) ** 2 + ((sw[:, None] - sw[None]) / 30) ** 2; best, back = cost[0], []
    for c in cost[1:]: t = best[:, None] + go; k = t.argmin(0); back.append(k); best = t[k, np.arange(len(k))] + c
    k = [int(best.argmin())]
    for b in back[::-1]: k.append(int(b[k[-1]]))
    return np.array(k[::-1])


def route(feel, N, home=1e9):
    """feel(i, round, swing) -> wrist off its place, twist, bend (degrees)  =>  round and swing for every picture. home: degrees round the shaft that cost as much as a wrist at its limit; small keeps the hand near the animator's way"""
    def cost(i, a, b): off, tw, be = feel(i, a, b); return 900 * off ** 2 + (tw / 75) ** 2 + (be / 50) ** 2 + (max(abs(tw) - 65, 0) / 8) ** 2 + (max(be - 42, 0) / 6) ** 2 + (b / 80) ** 2 + (((a + 180) % 360 - 180) / home) ** 2
    keys = np.unique(np.r_[np.arange(0, N, STEP), N - 1]); dp, sw = (g.ravel() for g in np.meshgrid(ROUND, SWING, indexing="ij")); k = cheapest(np.array([[cost(i, a, b) for a, b in zip(dp, sw)] for i in keys]), dp, sw); v = np.c_[np.degrees(np.unwrap(np.radians(dp[k]))), sw[k]]
    for size in (1.0, .6, .3, .3):      # off the grid
        for j in range(len(keys)):
            by = [v[q] for q in (j - 1, j + 1) if 0 <= q < len(keys)]; v[j] = min((v[j] + (a, b) for a in (-6 * size, -3 * size, 0, 3 * size, 6 * size) for b in (-8 * size, 0, 8 * size)), key=lambda x: cost(keys[j], *x) + sum(((x[0] - q[0]) / 25) ** 2 + ((x[1] - q[1]) / 30) ** 2 for q in by))
    return PchipInterpolator(keys, v)(np.arange(N)) if len(keys) > 1 else np.repeat(v, N, 0)


def stretches(bad, gap=30, least=6):
    """runs of bad pictures, short pauses between them left out"""
    i = np.flatnonzero(bad); return [(int(r[0]), int(r[-1])) for r in np.split(i, np.flatnonzero(np.diff(i) > gap) + 1) if len(r) >= least] if len(i) else []


def fade(N, a, b, n=36): t = np.arange(N); return .5 - .5 * np.cos(np.pi * np.clip(np.minimum((t - a + 12 + n) / n, (b + 12 + n - t) / n), 0, 1))


def leaned(k, sh, yaw, steep, pivot, wood):
    """the shaft turned about a point of itself, its lowest point as high as before"""
    from film import about, unit
    r = about((0, 1, 0), yaw) @ about(unit(np.cross(k[:3, :3] @ sh.way(sh.s0 - 2), (0, 1, 0))), steep); m = np.eye(4); m[:3, :3] = r @ k[:3, :3]; p = k[:3, :3] @ pivot + k[:3, 3]; m[:3, 3] = r @ (k[:3, 3] - p) + p; m[1, 3] += (wood @ k[1, :3] + k[1, 3]).min() - (wood @ m[1, :3] + m[1, 3]).min(); return m


def lean(sh, K, pics, place, hand, bodies, arm, bad):
    """one turn for all pictures of a stretch -> yaw, steeper (radians), place on the shaft. bad(place) says how ill a hand closes there. arm(i, 4x4 of the hand, swing) -> wrist place, off, twist, bend"""
    wood = sh.P[::9]; line = np.array([sh.point(s) for s in np.linspace(.1, sh.far[-1] - .1, 60)]); mid = K[pics[len(pics) // 2]]; pivot = wood[(wood @ mid[1, :3]).argmin()]; trees = [cKDTree(b) for b in bodies]; clear = lambda t, m: t.query(line @ m[:3, :3].T + m[:3, 3])[0].min(); was = [clear(t, K[i]) for t, i in zip(trees, pics)]; home = float(np.median(place))
    def cost(x):
        c = []
        for t, i, w in zip(trees, pics, was): m = leaned(K[i], sh, x[0], x[1], pivot, wood); at, off, tw, be = arm(i, m @ sh.hand("Right", x[2], x[3]), x[4]); c.append(900 * off ** 2 + (max(abs(tw) - 55, 0) / 12) ** 2 + (max(be - 40, 0) / 8) ** 2 + 80 * max(min(w, .2) - clear(t, m), 0) ** 2 + .6 * ((at - hand(i)) ** 2).sum())
        return np.mean(c) + .5 * max(c) + 6 * (x[0] ** 2 + x[1] ** 2) + .15 * x[4] ** 2 + 15 * bad(x[2]) + 4 * max(abs(x[2] - home) - .3, 0) ** 2
    got = []
    for a in range(-150, 181, 60):
        for y in (-.2, .2): v = np.array([y, 0, home, np.radians(a), -.3]); o = minimize(cost, v, method="Nelder-Mead", options=dict(maxfev=350, initial_simplex=np.vstack([v, v + np.diag([.3, .2, .2, .7, .5])]))); got.append((o.fun, o.x))
    return min(got, key=lambda g: g[0])[1], pivot, wood


if __name__ == "__main__":
    # a road whose easy way moves from 150 to 198 degrees (across the seam) and which has a tempting wrong valley for a moment
    easy = lambda i: 150 + i * .8
    def feel(i, a, b): d = (a - easy(i) + 180) % 360 - 180; return 0.0, 0.0, (5.0 if 20 < i < 26 and abs((a + 60 + 180) % 360 - 180) < 12 else min(abs(d), 90))
    v = route(feel, 61); d = (v[:, 0] - [easy(i) for i in range(61)] + 180) % 360 - 180; assert np.abs(d).max() < 25 and np.abs(np.diff(v[:, 0])).max() < 5 and np.abs(v[:, 1]).max() < 1, (np.abs(d).max(), np.abs(np.diff(v[:, 0])).max()); assert stretches(np.r_[np.zeros(5), np.ones(8), np.zeros(9), np.ones(7), np.zeros(50), np.ones(3)] > 0) == [(5, 28)]
    near = route(lambda i, a, b: (0.0, 0.0, abs((a - 40 + 180) % 360 - 180)), 31, 60); assert 0 < near[:, 0].min() and near[:, 0].max() < 40, near; print("ok")
