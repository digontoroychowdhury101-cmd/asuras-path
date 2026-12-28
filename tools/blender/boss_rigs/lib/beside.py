"""Live skin beside repaired skin at clip moments. python beside.py LIVE.glb REPAIRED.npz "CLIPDIR/PREFIX_" Clip:frac,... OUT.png [heat]   frac = share of the clip's length"""
import sys; from repair import *
glb, npz, pre, want, out = sys.argv[1:6]; heat = len(sys.argv) > 6; s = Skin(glb); q = np.load(npz); A4, B4 = four(s.W), four(q["W"]); rows, labs = [], []
def pic(W4, M, eye, c):
    x = s.pose(M, W4).astype(float); col = None
    if heat: r = np.linalg.norm(x[s.E[:, 0]] - x[s.E[:, 1]], axis=1) / s.L; v = np.ones(len(x)); np.maximum.at(v, s.E[:, 0], r); np.maximum.at(v, s.E[:, 1], r); g = np.clip(v - 1.5, 0, 1)[:, None]; col = np.array([.74, .74, .76]) * (1 - g) + np.array([.95, .1, .05]) * g
    return draw(x, s.T, eye, size=620, span=1.55, centre=tuple(c), col=col)
def one(w):
    n, f = w.split(":"); K = read(pre + n + ".rbxmx"); t, p = K[int(round(float(f) * (len(K) - 1)))]; M = s.mats(p); c = np.median(s.pose(M, B4), axis=0); return [pic(W, M, e, c) for e in ((.85, .25, .5), (-.8, -.15, .55)) for W in (A4, B4)], ["%s %.2f s, %s" % (n, t, l) for l in ("live", "new", "live", "new")]
with ThreadPoolExecutor(3) as ex: R = list(ex.map(one, want.split(",")))
sheet([r for r, _ in R], out, [l for _, l in R])
