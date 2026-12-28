"""The hair of the painted head where the modelled one is one solid piece (used by head.py): each brow is a roll and becomes a brow bone with single hairs on it; hanging locks end in blunt tongues and get points, with thin locks running on past them."""
import numpy as np
from scipy.sparse import diags, identity
from scipy.sparse.linalg import spsolve
from scipy.spatial import cKDTree
import wisps
from wisps import tube
wisps.SIDES = 3                              # hairs this thin show no fourth side, and there are over a thousand of them
from face import add, ramp, MID
BONE, SHORT, LONG = .012, 80, 5            # how far the bone stands out where the roll was, short hairs and long ones on each side
LINE = (.015, .06, .10, .14, .18, .21, .23, .25), (2.086, 2.092, 2.106, 2.119, 2.128, 2.120, 2.098, 2.060)      # the brow's middle: sideways from his nose, height
smooth = lambda t: np.linspace(0, 1, t)


def brow_points(P, A, hair):
    """the modelled roll with its hanging hook, and two rings of the skin round it"""
    s = np.abs(P[:, 0] - MID); d = P[:, 1] - np.interp(s, *LINE); k = hair & (s > .012) & (s < .275) & (d < np.where(s > .16, .050, .036)) & (d > np.where(s > .19, -.15, -.030)) & (P[:, 1] > 1.965) & (P[:, 2] < np.interp(s, (.15, .19, .24), (-.45, -.435, -.425)))
    for _ in range(2): k = k | ((A @ k.astype(float)) > 0) & (P[:, 1] > 2.066 + np.interp(s, (.02, .06, .14, .17), (.0, .030, .030, .0)))
    return k


def press(P, A, k):
    """the marked points become a skin stretched between the ones round them, with a low swelling for the bone; what stood off it (the hooks) shrinks into it"""
    i, o = np.flatnonzero(k), np.flatnonzero(~k); L = (diags(np.asarray(A.sum(1)).ravel()) - A).tocsr(); M = (L[i][:, i] + identity(len(i)) * 1e-9).tocsc(); P = P.copy(); P[i] = spsolve(M, -(L[i][:, o] @ P[o])); h = spsolve(M, np.ones(len(i))); side = P[i, 0] > MID
    for s in (side, ~side): h[s] /= np.percentile(h[s], 90)
    P[i] += np.clip(h, 0, 1)[:, None] ** .7 * ramp(np.abs(P[i, 0] - MID), .195, .13)[:, None] * BONE * np.array((0, -.25, -.97)); return P


def brows(P, k, rng):
    """single hairs on the pressed brow: paths and widths"""
    out = []
    for side in (1, -1):
        q = P[k & ((P[:, 0] - MID) * side > 0)]; s, y = (q[:, 0] - MID) * side, q[:, 1]; B = lambda s, y: np.stack([np.ones_like(s), s, y - 2.1, s * s, s * (y - 2.1), (y - 2.1) ** 2], -1); co = np.linalg.lstsq(B(s, y), q[:, 2], rcond=None)[0]; tree = cKDTree(np.c_[s, y])
        for n in range(SHORT + LONG):
            far = n >= SHORT; s0 = rng.uniform(.10, .205) if far else .016 + .185 * rng.beta(1.15, 1.1); y0 = np.interp(s0, *LINE) + rng.normal(-.002, .0080) * np.interp(s0, (.02, .06, .2), (.8, 1, .8)); a = np.radians(np.interp(s0, (.015, .05, .10, .15, .20), (68, 38, 20, 4, -14)) + rng.normal(0, 4 if far else 6)); long = rng.uniform(.095, .175) if far else np.interp(s0, (.02, .06, .20), (.026, .048, .062)) * rng.uniform(.7, 1.25); t = smooth(10 if far else 6)
            fall = np.radians(rng.uniform(55, 115) if far else rng.uniform(4, 26)); b = a - fall * t ** 1.5 + (np.radians(rng.uniform(8, 24)) if far else 0) * np.sin(np.pi * t); step = long / (len(t) - 1); s_, y_ = s0 + np.r_[0, np.cumsum(np.cos(b[1:]) * step)], y0 + np.r_[0, np.cumsum(np.sin(b[1:]) * step)]
            z = B(np.minimum(s_, .21), np.clip(y_, 2.06, 2.17)) @ co; near = q[tree.query(np.c_[s_, y_])[1], 2]; z = np.where(s_ < .19, np.minimum(z, near), z); z = z + np.maximum(s_ - .21, 0) * .45 - .0012 - (rng.uniform(.010, .024) if far else rng.uniform(.002, .008)) * t; path = np.c_[MID + side * s_, y_, z]; r = rng.uniform(.0013, .0019) if far else rng.uniform(.0010, .0017); out.append((path, r * np.minimum(t / .25 + .35, 1) * np.clip(1.02 - t, .03, 1) ** .6))
    return out


def tips(P, A, hair):
    """the ends of his hanging locks: lowest points of the hair in front, with everything joined to them up to where the lock grows into the next one"""
    ok = hair & (P[:, 2] < -.10) & (P[:, 1] < 1.95); y = P[:, 1]; T = A.tocsr(); low = [i for i in np.flatnonzero(ok) if (y[T.indices[T.indptr[i]:T.indptr[i + 1]]] >= y[i]).all()]; low = sorted(low, key=lambda i: y[i]); kept, out = [], []
    for i in low:
        if all(np.linalg.norm(P[i] - P[j]) > .022 for j in kept): kept.append(i)
    for i in kept:
        best = None
        for high in (.014, .022, .032, .045, .06):
            have, edge = {i}, [i]
            while edge: j = edge.pop(); new = [n for n in T.indices[T.indptr[j]:T.indptr[j + 1]] if n not in have and y[n] < y[i] + high]; have.update(new); edge += new
            ids = np.fromiter(have, int); wide = np.ptp(P[ids][:, [0, 2]], axis=0).max()
            if wide > .075 or not hair[ids].mean() > .8: break
            if len(ids) >= 8: best = (i, high, ids)
        if best and best[1] >= .022: out.append(best)
    return out


def points(P, found, rng, more=4):
    """every end drawn together to a point; thin locks of different length run on past it"""
    P = P.copy(); out = []
    for i, high, ids in found:
        X = P[ids]; y = X[:, 1] - P[i, 1]; h = np.linspace(0, high, 6); mid = np.array([X[np.abs(y - a) <= max(high / 5, np.sort(np.abs(y - a))[min(3, len(y) - 1)])][:, [0, 2]].mean(0) for a in h]); mid[0] = P[i, [0, 2]]; lean = np.clip((mid[0] - mid[2]) / h[2], -1.2, 1.2); c = lambda v: np.stack([np.interp(v, h, mid[:, k]) for k in (0, 1)], -1) + np.maximum(-v, 0)[:, None] * lean * .6; k = np.clip(y / high, 0, 1); P[np.ix_(ids, [0, 2])] = c(y) + (X[:, [0, 2]] - c(y)) * (.10 + .90 * k ** .75)[:, None]; r0 = np.linalg.norm(X[:, [0, 2]] - c(y), axis=1)
        for n in range(more):
            t = smooth(8); v0 = high * rng.uniform(.45, .95); v = v0 + (-high * rng.uniform(.25, 1.15) - v0) * t; near = np.abs(y - v0) < high * .15; off = X[near][rng.integers(near.sum())][[0, 2]] - c(np.array([v0]))[0] if near.any() else np.zeros(2); wave = rng.normal(0, .0035, 2) * np.sin(np.pi * t)[:, None] + rng.normal(0, .006, 2) * t[:, None] ** 2; q = c(v) + off * ((1 - t) ** .7)[:, None] * .95 + wave; out.append((np.c_[q[:, 0], P[i, 1] + v, q[:, 1]], rng.uniform(.0016, .0030) * np.minimum(t / .3 + .2, 1) * np.clip(1.02 - t, .03, 1) ** .6))
    return P, out


def fringe(P, F, hair, rng, many=380):
    """where his loose hair was cut off, thin locks run on over the cut into the long hair behind"""
    e = np.sort(np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]), 1); e, n = np.unique(e, axis=0, return_counts=True); cut = np.unique(e[n == 1]); cut = cut[hair[cut] & (P[cut, 2] > -.32) & (P[cut, 1] > 1.6)]; out = []; tree = cKDTree(P[hair])
    for i in rng.choice(cut, min(many, len(cut)), replace=False):
        side = np.clip((P[i, 0] - MID) / .3, -1, 1); t = smooth(7)[:, None]; long = rng.uniform(.10, .24); go = np.array((side * .10 + rng.normal(0, .10), -1, .34 + rng.normal(0, .12))); go /= np.linalg.norm(go); root = P[i] - go * long * .28; root = P[hair][tree.query(root)[1]]; off = np.array((side, .1, .5)) * rng.uniform(.004, .012); q = root + off * np.sin(np.pi * np.minimum(t * 1.2, 1)) + go * long * t + rng.normal(0, .006, 3) * np.sin(2 * np.pi * t); out.append((q, rng.uniform(.0009, .0024) * np.minimum(t[:, 0] / .25 + .3, 1) * np.clip(1.02 - t[:, 0], .03, 1) ** .6))
    print("cut ends of loose hair: %d points, %d thin locks over them" % (len(cut), len(out))); return out


def lock(P, F, A, hair, rng, many=150, low=1.60, high=.17):
    """the lock before his shoulder is cut off straight where the head was cut from its base: it narrows downwards, and thin locks run on over the cut, together into one thin curved end as in the painting"""
    e = np.sort(np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]), 1); e, n = np.unique(e, axis=0, return_counts=True); open_ = np.zeros(len(P), bool); open_[e[n == 1]] = True; out = []; Q = P.copy()
    for s in (-1, 1):
        on = hair & (s * (P[:, 0] - MID) > .13) & (P[:, 2] < -.10) & (P[:, 1] < low + high) & (P[:, 1] > low - .01); cut = np.flatnonzero(on & open_ & (P[:, 1] < low + .035) & (P[:, 2] < -.27) & (s * (P[:, 0] - MID) > .16))
        if len(cut) < 12: continue
        end = P[cut].mean(0); t = np.clip((P[on, 1] - low) / high, 0, 1)[:, None]; free = np.clip((s * (P[on, 0] - MID) - .13) / .05, 0, 1)[:, None] * (.55 + .4 * np.clip((P[on, 2] + .30) / .05, 0, 1))[:, None]; Q[on] = P[on] + ((end - P[on]) * (1, 0, 1) - (0, .03, 0) * rng.uniform(0, 1, (on.sum(), 1)) * open_[on, None]) * (1 - t) ** 1.5 * free      # what is cut off behind the lock goes into its end altogether
        knots = rng.normal(0, .015, (6, 3)) * (1, 0, .6)
        for i in rng.choice(cut, many): v = smooth(10)[:, None]; long = rng.uniform(.10, .30) if rng.random() < .8 else rng.uniform(.3, .42); a = Q[i] + (0, rng.uniform(.03, .11), 0); a = Q[on][np.argmin(np.linalg.norm(Q[on] - a, axis=1))] + np.array((0, 0, -1)) * rng.uniform(.001, .007); goal = end + np.array((s * (.01 + .55 * long ** 1.5), -long, -.02)) + knots[rng.integers(6)] + rng.normal(0, .004, 3) * (1, 0, 1); bow = np.array((-s * .035 * long / .3, 0, 0)) * np.sin(np.pi * v); q = a + (goal - a) * v + bow + rng.normal(0, .004, 3) * np.sin(2 * np.pi * v); out.append((q, rng.uniform(.0008, .0020) * np.minimum(v[:, 0] / .2 + .35, 1) * np.clip(1.02 - v[:, 0], .03, 1) ** .6))
        print("lock before the shoulder, side %+d: %d cut points, %d thin locks over them" % (s, len(cut), many))
    return Q, out


def plant(m, paths, area, rng, light):
    """the hairs as thin closed locks, held by what the head's points beside their roots are held by"""
    n = len(m["P"]); tree = cKDTree(m["P"]); W = m["W"]; P, F, C, H, at = [], [], [], [], 0
    for path, wide in paths: Q, G, _ = tube(path, wide); uv = area("Hair", np.stack([np.full(len(Q), rng.uniform(*light)), np.repeat(smooth(len(path)), len(Q) // len(path))], -1)); P.append(Q); F.append(G + at); C.append(uv[G]); H.append(np.repeat(W[tree.query(path[:1])[1]], len(Q), 0)); at += len(Q)
    return add(m, np.vstack(P), np.vstack(F), np.concatenate(C), np.vstack(H), "Shen1_Hairs")


if __name__ == "__main__":      # a sheet with a bump: the bump goes, the rest stays
    from scipy.sparse import coo_matrix
    n = 30; x, y = np.meshgrid(np.linspace(-.2, .2, n), np.linspace(0, .4, n)); P = np.c_[x.ravel() + MID, y.ravel(), np.zeros(n * n)]; I = np.arange(n * n).reshape(n, n); e = np.r_[np.c_[I[:, :-1].ravel(), I[:, 1:].ravel()], np.c_[I[:-1].ravel(), I[1:].ravel()]]; A = coo_matrix((np.ones(2 * len(e)), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), (n * n,) * 2).tocsr(); k = np.hypot(np.abs(P[:, 0] - MID) - .1, P[:, 1] - .2) < .05; P[k, 2] = -.1; Q = press(P, A, k); assert np.allclose(Q[~k], P[~k]) and Q[k, 2].min() > -BONE * 1.01 and Q[k, 2].min() < -BONE * .8; print("ok", int(k.sum()))
