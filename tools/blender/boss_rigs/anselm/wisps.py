"""Torn ends for the hair on his face: the two temple locks and the two ends of the moustache are solid blades in the sculpt. Each blade is drawn back and made thinner, and single thin locks of different length run on past it.
Also here: small triangles that carry a wrong colour of today's picture (black at the collar, brown dots in the white lock) take the colour of the good ones beside them."""
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree
# lowest point, how far up the blade is worked on, how many thin locks, how far they may run past the old tip
TIPS = [((.066, 1.857, -.306), .075, 15, .040), ((-.316, 1.846, -.319), .085, 17, .045), ((.001, 1.718, -.464), .080, 13, .040), ((-.248, 1.725, -.463), .075, 13, .040)]
SIDES, STEPS = 4, 9


def blade(m, tip, high):
    """the points of one hanging end: everything joined to its tip that lies lower than tip + high"""
    P, F = m["P"], m["F"]; box = (np.abs(P - tip) < (.055, high + .001, .07)).all(1) & (P[:, 1] < tip[1] + high); ids = np.flatnonzero(box); _, w = np.unique(np.round(P[ids] / 2e-5).astype(np.int64), axis=0, return_inverse=True); w = w.ravel(); at = np.full(len(P), -1); at[ids] = w; T = at[F]; T = T[(T >= 0).all(1)]; n = w.max() + 1
    _, part = connected_components(coo_matrix((np.ones(2 * len(T)), (np.r_[T[:, 0], T[:, 1]], np.r_[T[:, 1], T[:, 2]])), (n, n)), directed=False); first = w[np.linalg.norm(P[ids] - tip, axis=1).argmin()]; return ids[part[w] == part[first]]


def tube(path, wide):
    """a thin lock along the points of path, round, closed at both ends"""
    d = np.gradient(path, axis=0); d /= np.linalg.norm(d, axis=1, keepdims=True); a = np.cross(d, (0, 0, 1.)); a /= np.linalg.norm(a, axis=1, keepdims=True); b = np.cross(d, a); t = np.arange(SIDES) * 2 * np.pi / SIDES; n = len(path); out = a[:, None] * np.cos(t)[None, :, None] + b[:, None] * np.sin(t)[None, :, None]; P = (path[:, None] + out * wide[:, None, None]).reshape(-1, 3); at = lambda i, j: i * SIDES + j % SIDES
    F = np.array([f for i in range(n - 1) for j in range(SIDES) for f in ((at(i, j), at(i, j + 1), at(i + 1, j)), (at(i, j + 1), at(i + 1, j + 1), at(i + 1, j)))]); q = P[F]; mid = np.repeat((path[:-1] + path[1:]) / 2, 2 * SIDES, 0); turn = (np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]) * (q.mean(1) - mid)).sum(1).sum() < 0; return P, (F[:, ::-1] if turn else F), out.reshape(-1, 3)


def wisps(m, add, area, seed=5):
    rng = np.random.default_rng(seed); m = {**m, "P": m["P"].copy()}; made = 0
    for tip, high, count, past in TIPS:
        tip = np.array(tip); ids = blade(m, tip, high); X = m["P"][ids].copy(); assert len(ids) > 30, "blade not found: %d points at %s" % (len(ids), tip); h = np.linspace(0, high, 7); mid = np.array([X[np.abs(X[:, 1] - tip[1] - y) < .012][:, [0, 2]].mean(0) for y in h]); line = lambda y: np.stack([np.interp(y, h, mid[:, k]) + np.minimum(y, 0) * (mid[1, k] - mid[0, k]) / h[1] * .5 for k in (0, 1)], -1)
        y = X[:, 1] - tip[1]; s = np.clip(1 - y / (high * .8), 0, 1); c = line(y); Y = X.copy(); Y[:, [0, 2]] = c + (X[:, [0, 2]] - c) * (1 - .35 * s)[:, None]; Y[:, 1] += high * .45 * s ** 1.5; m["P"][ids] = Y; near = cKDTree(Y); W = m["W"][ids]
        for k in range(count):
            wild = k % 5 == 4; y0 = high * rng.uniform(.45, .98); start = X[rng.choice(np.flatnonzero(np.abs(y - y0) < high * .12))]; y1 = -past * rng.uniform(.1, 1.) if k % 3 else high * rng.uniform(.0, .25); t = np.linspace(0, 1, STEPS); yy = y0 + (y1 - y0) * t; c = line(yy); off = start[[0, 2]] - line(np.array([y0]))[0]; end = off * .25 + rng.normal(0, .0035 if not wild else .009, 2); bow = rng.normal(0, .0025, 2)
            path = np.zeros((STEPS, 3)); path[:, 1] = tip[1] + yy; path[:, [0, 2]] = c + off * ((1 - t) ** .8)[:, None] + end * (t ** 1.3)[:, None] + bow * np.sin(np.pi * t)[:, None]; r = rng.uniform(.0016, .0030) * (.6 if wild else 1); wide = r * np.minimum(t / .3 + .15, 1) * np.clip(1.02 - t, .02, 1) ** .7
            Q, G, N = tube(path, wide); v = rng.uniform(.05, .95); uv = area("Hair", np.stack([np.repeat(t, SIDES), np.full(len(Q), v)], -1)); n0 = len(m["P"]); m = add(m, Q, G, uv[G], W[near.query(Q)[1]], "Shen1_Wisp"); m["N"] = m["N"].astype(float); m["N"][n0:] = N; made += len(G)
    print("  thin locks: %d triangles" % made); return m


def dots(m, colour):
    """triangles of today's picture with a colour that does not belong: black at the collar, brown dots in the white side locks -> they look at the nearest good one"""
    q = m["P"][m["F"]].mean(1); c = colour[np.clip((m["C"].mean(1)[:, 1] % 1 * 2048).astype(int), 0, 2047), np.clip((m["C"].mean(1)[:, 0] % 1 * 2048).astype(int), 0, 2047)].astype(float); lum = c.mean(1); sat = (c.max(1) - c.min(1)) / np.maximum(c.max(1), 1); side = np.abs(q[:, 0] + .129); C = m["C"].copy(); head = np.isin(m["who"].astype(str), ["Shen1_Head"])
    a = np.flatnonzero(head & (side < .32) & (q[:, 1] > 1.55) & (q[:, 1] < 1.86) & (q[:, 2] < -.12)); bad = lum[a] < 45; good = a[lum[a] > 120]; C[a[bad]] = m["C"][good[cKDTree(q[good]).query(q[a[bad]])[1]]].mean(1, keepdims=True)
    b = np.flatnonzero(head & (side > .165) & (q[:, 1] > 1.80) & (q[:, 1] < 2.25) & (q[:, 2] < -.05)); white = (sat[b] < .16) & (lum[b] > 125); near = cKDTree(q[b]).query(q[b], k=min(14, len(b)))[1]; odd = ~white & (white[near].mean(1) > .5); good = b[white]; C[b[odd]] = m["C"][good[cKDTree(q[good]).query(q[b[odd]])[1]]].mean(1, keepdims=True)
    print("  wrong colours: %d black at the collar, %d dots in the locks" % (bad.sum(), odd.sum())); return {**m, "C": C}


def calm(m, colour, near=24, turns=2):
    """flecks: a triangle at ears, neck, collar or hair behind whose colour jumps, or differs from the ones round it, takes the colour of the neighbour that is most like them all"""
    SEE = np.array(((.34, .33, .33), (.8, .1, .1), (.1, .8, .1), (.1, .1, .8), (.45, .45, .1), (.1, .45, .45), (.45, .1, .45))); who = m["who"].astype(str); q = m["P"][m["F"]].mean(1); side = np.abs(q[:, 0] + .129); C = m["C"].copy()
    for name, t in (("ears", (who == "Shen1_Head") & (side > .19) & (q[:, 1] > 1.88) & (q[:, 1] < 2.16) & (q[:, 2] > -.29) & (q[:, 2] < -.02)), ("hair behind", np.char.startswith(who, "Shen1_HairBack") & (side < .50) & (q[:, 1] > 1.50))):
        t = np.flatnonzero(t); tree = cKDTree(q[t]).query(q[t], k=near)[1]; n = 0
        for _ in range(turns):
            uv = np.einsum("sj,njk->nsk", SEE, C[t]) % 1; k = colour[(uv[..., 1] * 2047).astype(int), (uv[..., 0] * 2047).astype(int)].astype(float); mean = k.mean(1); want = np.median(mean[tree], 1); bad = (np.ptp(k, axis=1).max(1) > 34) | (np.abs(mean - want).max(1) > 20); spots = k[tree][bad].reshape(bad.sum(), -1, 3); best = np.abs(spots - want[bad][:, None]).sum(2).argmin(1); C[t[bad]] = uv[tree[bad, best // len(SEE)], best % len(SEE)][:, None]; n += bad.sum()
        print("  flecks, %s: %d of %d" % (name, n, len(t)))
    back = np.flatnonzero(np.char.startswith(who, "Shen1_HairBack") & (side < .50)); lies = (who == "Shen1_Head") & (q[:, 1] > 1.88) & (q[:, 1] < 1.985) & (q[:, 2] > -.24) & (side > .20); lies[lies] = (cKDTree(q[back]).query(q[lies])[0] < .006) | (q[lies][:, 0] < -.355 - .9 * np.clip(q[lies][:, 1] - 1.94, 0, 1))      # the strip of the head that is the lock behind his left ear
    for name, most, t in (("white locks", 14, lies | np.char.startswith(who, "Shen1_HairBack") & (side < .50) & (q[:, 1] > 1.50) & (q[:, 1] < 1.99)), ("left collar", 48, (who == "Shen1_Head") & (q[:, 0] < -.255) & (q[:, 0] > -.45) & (q[:, 1] > 1.55) & (q[:, 1] < 1.73) & (q[:, 2] < -.12))):
        t = np.flatnonzero(t); uv = np.einsum("sj,njk->nsk", SEE, C[t]) % 1; k = colour[(uv[..., 1] * 2047).astype(int), (uv[..., 0] * 2047).astype(int)].astype(float); red = ((k[..., 0] - k[..., 2]) > most).any(1); C[t[red]] = C[t[~red]][cKDTree(q[t[~red]]).query(q[t[red]])[1]].mean(1, keepdims=True); print("  skin on the %s: %d of %d" % (name, red.sum(), len(t)))
    return {**m, "C": C}


# where the collar is open and one looks through his throat onto a bead: x from, to, y from, to
OPEN = [(-.43, -.265, 1.575, 1.72), (-.10, .10, 1.585, 1.665)]


def depth(P, F, X, Y):
    """how far forward (smallest z) the front of these triangles lies at each place, nan where there is none"""
    q = P[F]; n = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]); q = q[n[:, 2] < 0]; A, B = q[:, :, 0], q[:, :, 1]; d = (A[:, 1] - A[:, 0]) * (B[:, 2] - B[:, 0]) - (B[:, 1] - B[:, 0]) * (A[:, 2] - A[:, 0]); out = np.full(X.shape, np.nan)
    for i in np.ndindex(X.shape):
        x, y = X[i], Y[i]; u = ((x - A[:, 0]) * (B[:, 2] - B[:, 0]) - (y - B[:, 0]) * (A[:, 2] - A[:, 0])) / d; v = ((A[:, 1] - A[:, 0]) * (y - B[:, 0]) - (B[:, 1] - B[:, 0]) * (x - A[:, 0])) / d; on = (u >= 0) & (v >= 0) & (u + v <= 1)
        if on.any(): w = np.stack([1 - u[on] - v[on], u[on], v[on]], 1); out[i] = (w * q[on][:, :, 2]).sum(1).min()
    return out


def lining(m, add, colour):
    """a piece of cloth just behind each opening of the collar, as smooth as the cloth round it"""
    from scipy.interpolate import RBFInterpolator
    for x0, x1, y0, y1 in OPEN:
        who = m["who"].astype(str); q = m["P"][m["F"]].mean(1); t = np.flatnonzero(np.isin(who, ["Shen1_Head", "Shen1_UpperTorso"]) & (np.abs(q[:, 0] - (x0 + x1) / 2) < (x1 - x0)) & (np.abs(q[:, 1] - (y0 + y1) / 2) < (y1 - y0)) & (q[:, 2] < -.18)); s = .008; X, Y = np.meshgrid(np.arange(x0 - 2 * s, x1 + 2.1 * s, s), np.arange(y0 - 2 * s, y1 + 2.1 * s, s)); Z = depth(m["P"], m["F"][t], X, Y); have = np.isfinite(Z); hides = np.flatnonzero(np.isin(who, ["Shen1_Face", "Shen1_Beard"]) & (np.abs(q[:, 0] - (x0 + x1) / 2) < (x1 - x0)) & (np.abs(q[:, 1] - (y0 + y1) / 2) < (y1 - y0))); gap = ~have & ~np.isfinite(depth(m["P"], m["F"][hides], X, Y))      # what the beard covers needs no cloth
        if gap.sum() < 4: print("  lining: nothing open at", (x0, y0)); continue
        f = RBFInterpolator(np.c_[X[have], Y[have]], Z[have], neighbors=40, smoothing=2e-3, kernel="thin_plate_spline"); z = f(np.c_[X.ravel(), Y.ravel()]).reshape(X.shape); z = np.where(have, np.fmax(z, Z), z) + .004; near = gap.copy()
        for _ in range(2): g = np.pad(near, 1); near = g[1:-1, 1:-1] | g[2:, 1:-1] | g[:-2, 1:-1] | g[1:-1, 2:] | g[1:-1, :-2] | g[2:, 2:] | g[:-2, :-2] | g[2:, :-2] | g[:-2, 2:]
        h, w = X.shape; at = lambda i, j: i * w + j; G = np.array([f_ for i in range(h - 1) for j in range(w - 1) if near[i:i + 2, j:j + 2].all() for f_ in ((at(i, j), at(i + 1, j), at(i, j + 1)), (at(i, j + 1), at(i + 1, j), at(i + 1, j + 1)))]); Q = np.stack([X, Y, z], -1).reshape(-1, 3); k = Q[G]; n = np.cross(k[:, 1] - k[:, 0], k[:, 2] - k[:, 0]); G[n[:, 2] > 0] = G[n[:, 2] > 0][:, ::-1]; use, G = np.unique(G, return_inverse=True); G = G.reshape(-1, 3); Q = Q[use]
        c = m["C"][t].mean(1) % 1; lum = colour[(c[:, 1] * 2047).astype(int), (c[:, 0] * 2047).astype(int)].astype(float); good = t[(lum.mean(1) > 150) & (np.ptp(lum, axis=1) < 45)]; tree = cKDTree(q[good]); uv = m["C"][good[tree.query(Q[G].mean(1))[1]]].mean(1, keepdims=True).repeat(3, 1); ids = np.unique(m["F"][t]); hold = m["W"][ids[cKDTree(m["P"][ids]).query(Q)[1]]]; n0 = len(m["P"]); m = add(m, Q, G, uv, hold, "Shen1_Head"); k = Q[G]; n = np.cross(k[:, 1] - k[:, 0], k[:, 2] - k[:, 0]); N = np.zeros_like(Q); [np.add.at(N, G[:, i], n) for i in range(3)]; m["N"] = m["N"].astype(float); m["N"][n0:] = N / np.linalg.norm(N, axis=1, keepdims=True); print("  lining: %d open places of %d, %d triangles, z %.3f to %.3f" % (gap.sum(), gap.size, len(G), Q[:, 2].min(), Q[:, 2].max()))
    return m


if __name__ == "__main__":
    t = np.linspace(0, 1, STEPS); p = np.c_[0 * t, -t, .1 * t]; P, F, N = tube(p, .1 * (1.02 - t)); q = P[F]; assert (np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]) * N[F].mean(1)).sum(1).min() > 0; print("ok")
