"""The thumb of the fist once more, inside what a thumb can do: the first fit bent its middle joint 50 degrees backwards and rolled it a quarter turn, so it touched the wood with that joint and its end stuck out.
Here it bends only the way a thumb bends, both outer bones lie on the wood, and its end goes round as far as it can.
python thumb.py HANDS_FIST.npz OUT.npz PICTURE.jpg -> the same table, only the thumb's five columns new; the picture shows old | new for five thicknesses"""
import sys
import numpy as np
from scipy.optimize import least_squares
from fist import B, F, FINE, H, THICK, X, ahead, apart, down, off, own, part, pose, rad, unit, use, z
T = np.array([0, 1, 2, 3, 20]); LOW, HIGH = np.array([-55., -5, -10, -60, -50]), np.array([60., 60, 75, 60, 50]); mine = np.isin(part, (1, 2, 3)); K, O = use[mine], part[mine]; old = z["closed"].astype(float); p0, u = z["seat"]


def round_(J, w): c = (J[0, 3] - w) - ((J[0, 3] - w) @ u) * u; return np.degrees(np.arctan2(-(c @ ahead), -(c @ down)))      # 0 at the palm, grows on the thumb's side


def one(x0, a, b, near=None):
    full = old[a, b].copy(); w = p0 + down * (THICK[a] - THICK[2]); R = FINE[b]
    def c(x, tell=False):
        f = full.copy(); f[T] = x * 30; q, J = pose(f, K); g = off(q, w, u) - R; ends = off(J[0, 2:], w, u) - R - 1.05 * rad[0]; pad = np.sort(g[O == 3])
        if tell: return round_(J, w), float(np.sort(g[O == 2])[:4].mean()), float(pad[:len(pad) // 4].mean()), float(g.min()), float(min(apart(J[0, 2], J[0, 3], J[i, e], J[i, e + 1]) - rad[0] - rad[i] for i in (1, 2) for e in (1, 2)))
        r = [4 * np.minimum(g + .004, 0), np.sort(g[O == 2])[:4], 1.5 * pad[:len(pad) // 4], 2 * ends, [.0012 * max(150 - round_(J, w), 0)], [2 * min(apart(J[0, h], J[0, h + 1], J[i, e], J[i, e + 1]) - rad[0] - rad[i] + .004, 0) for h in (1, 2) for i in (1, 2, 3) for e in range(3)], .0004 * x * 30 * np.array([.5, .3, .3, .5, 1])]
        if near is not None: r.append(.0012 * (x - near) * 30)
        return np.concatenate([np.ravel(v) for v in r])
    s = least_squares(c, np.clip(x0, LOW + .5, HIGH - .5) / 30, bounds=(LOW / 30, HIGH / 30), max_nfev=60); return s.cost, s.x * 30, c(s.x, True)


if __name__ == "__main__":
    a0, b0 = 2, 6; starts = [np.array((k, 15., 20, s, r)) for k in (-30, 0, 30) for s in (-40, 0, 40) for r in (-35, 0, 35)]; got = sorted((one(s, a0, b0) for s in starts), key=lambda g: g[0]); print("best three starts:", [(round(g[0], 5), g[1].round().tolist(), np.round(g[2], 3).tolist()) for g in got[:3]]); new = old.copy(); new[a0, b0, T] = got[0][1]; told = {(a0, b0): got[0][2]}
    for a in (2, 1, 0, 3, 4):      # every place begun from its neighbour, so the thumb never jumps
        prev = None if a == 2 else (a + 1 if a < 2 else a - 1)
        if prev is not None: s = new[prev, b0, T] / 30; _, x, t = one(s * 30, a, b0, s); new[a, b0, T] = x; told[a, b0] = t
        for way in (range(b0 + 1, len(FINE)), range(b0 - 1, -1, -1)):
            s = new[a, b0, T] / 30
            for b in way: _, x, t = one(s * 30, a, b, s); new[a, b, T] = x; told[a, b] = t; s = x / 30
    print("biggest step between neighbours %.0f degrees" % max(np.abs(np.diff(new[..., T], axis=k)).max() for k in (0, 1)))
    for a in range(5):
        for b in (2, 5, 7, 9): print("palm on %.2f, thumb on %.3f: knuckle %3.0f middle %3.0f end %3.0f side %3.0f roll %3.0f | goes round %3.0f, middle bone off %.3f, end's pad off %.3f, deepest %.3f, to the fingers %.3f" % (THICK[a], FINE[b], *new[a, b, T], *told[a, b]))
    np.savez(sys.argv[2], **{**z, "closed": new})
    from lab import draw; from PIL import Image
    o = Image.new("RGB", (8 * 250, 5 * 250)); n = 28; t = np.linspace(0, 2 * np.pi, n, endpoint=False); e1 = unit(np.cross(u, ahead)); e2 = np.cross(u, e1)
    for r, R in enumerate(THICK):
        w = p0 + down * (R - THICK[2]); ring = np.cos(t)[:, None] * e1 + np.sin(t)[:, None] * e2; C = np.vstack([w + R * ring - .4 * u, w + R * ring + .4 * u])
        for m, tab in enumerate((old, new)):
            q = pose(tab[r, np.abs(FINE - R).argmin()])[0]; tri = np.array([[i, (i + 1) % n, n + i] for i in range(n)] + [[(i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)]) + len(q); col = np.r_[np.full(len(F), .85), np.full(len(tri), .3)][:, None].repeat(3, 1)
            for k, d in enumerate((-ahead, unit(down - ahead), down, unit(u - ahead))): im = np.asarray(draw(np.vstack([q, C]), np.vstack([F, tri]), d, size=250, span=.8, centre=w, col=col, cull=False)); im = im * 255 if im.dtype.kind == "f" else im; o.paste(Image.fromarray(im.astype("u1")[..., :3]), ((4 * m + k) * 250, r * 250))
    o.save(sys.argv[3], quality=90)
