"""A fist that really goes round the shaft. The sculpt laid the shaft 37 degrees across the knuckles, beside the fingers, so they could only point along it. Here the shaft gets a new
seat in the hand (in the crook of the fingers, along their hinges) and every finger is bent until each of its three bones touches the wood; the thumb closes over them from the other side.
python fist.py HANDS.npz OUT.npz [PICTURE.jpg] -> HANDS with "closed" [thickness under the palm, thickness under the finger, angle], "thick", "along" (where each finger lies along the shaft), "seat" (a point of the shaft's middle and its way, in the right hand's rest place)"""
import sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
sys.path.insert(0, "C:/Users/disha/AsurasPath/work/boss_rigs/lib")
from scipy.optimize import least_squares
from right import turns, TIPS
unit = lambda v: v / np.linalg.norm(v)
z = dict(np.load(sys.argv[1])); X, F, H, B, ax, side, tips, rad = (z["Right_" + k].astype(float) for k in ("X", "F", "heads", "B", "axes", "side", "tips", "radius")); F = F.astype(int); names, par = [str(n) for n in z["names"]], [int(p) for p in z["parent"]]; own = B.argmax(1); THICK = np.array([.05, .08, .12, .14, .17]); FINE = np.linspace(.05, .17, 13)
hinge = unit(ax[1:].mean(0)); ahead = unit(np.mean([H[4 + 3 * i] - H[0] for i in range(4)], 0)); ahead = unit(ahead - hinge * (ahead @ hinge)); down = np.cross(hinge, ahead); knuckle = H[4:14:3].mean(0); row = unit(H[4] - H[13]); bent = np.mean([H[5 + 3 * i] - H[4 + 3 * i] for i in range(4)], 0); down = down * np.sign(down @ (np.mean([tips[1 + i] for i in range(4)], 0) - knuckle))      # out of the palm
pick = [np.flatnonzero((own == k) & (B[:, k] > .6))[::3] for k in range(16)]; use = np.concatenate(pick); part = np.concatenate([[k] * len(p) for k, p in enumerate(pick)])


def pose(a, k=slice(None)):
    G = turns(a, ax, side); A = [(np.eye(3), H[0])]
    for j in range(1, 16): pr, pp = A[par[j]]; A.append((pr @ G[names[j]], pp + pr @ (H[j] - H[par[j]])))
    ends = [A[3 + 3 * i][1] + A[3 + 3 * i][0] @ (tips[i] - H[3 + 3 * i]) for i in range(5)]; J = np.array([[A[1 + 3 * i + c][1] for c in range(3)] + [ends[i]] for i in range(5)]); return sum(B[k, j, None] * ((X[k] - H[j]) @ A[j][0].T + A[j][1]) for j in range(16)), J


def seat(v): return knuckle + ahead * v[0] * .1 + down * v[1] * .1, unit(row + ahead * v[2] * .3 + down * v[3] * .3)      # along the row of knuckles
def off(q, p, u): d = q - p; return np.linalg.norm(d - (d @ u)[:, None] * u, axis=1)
def apart(a, b, c, d):      # two bones: how near they come
    s = np.linspace(0, 1, 9); P, Q = a + s[:, None] * (b - a), c + s[:, None] * (d - c); return np.linalg.norm(P[:, None] - Q[None], axis=2).min()


low = np.r_[[-80, -50, -30, -80], np.tile([-35, -10, -30, -14], 4), -90, -1.5, .5, -1, -1.0]; high = np.r_[[80, 70, 80, 80], np.tile([85, 95, 70, 14], 4), 90, 1.5, 3, 1, 1.0]; S = np.r_[np.full(21, 30.0), np.ones(4)]


def cost(v, R, fixed=None):
    v = v * S; a = v[:21]; p, u = seat(v[21:]) if fixed is None else fixed; q, J = pose(a, use); g = off(q, p, u) - R; f = [3 * np.minimum(g + .004, 0)]
    for k in range(1, 16): f.append((1.0 if k > 3 else .7) * np.sort(g[part == k])[:4])      # every bone of every finger on the wood
    f.append(1.2 * (off(J[:, 2:].reshape(-1, 3), p, u).reshape(5, 2) - R - 1.05 * rad[:, None]).ravel())      # the ends hug it, they do not stand off along a straight line
    f.append(1.5 * np.sort(g[part == 0])[:6])
    for i in range(1, 4): f.append([2 * min(apart(J[i, c], J[i, c + 1], J[i + 1, e], J[i + 1, e + 1]) - rad[i] - rad[i + 1] + .006, 0) for c in range(3) for e in range(3)])
    f.append(.35 * (J[0, 3] - p - (R + rad[0]) * (-.60 * ahead + .80 * down) - u * ((J[1, 2] - p) @ u)))      # the thumb goes round the other way, to meet the index finger's end
    f.append([.6 * max((J[0, 2] - p) @ ahead + .5 * R, 0)])
    f.append([2 * min(apart(J[0, c], J[0, c + 1], J[i, e], J[i, e + 1]) - rad[0] - rad[i] + .008, 0) for c in (1, 2) for i in (1, 2, 3) for e in range(3)])
    A = a[:20].reshape(5, 4); f += [.0002 * (A[1:, 2] - .65 * A[1:, 1]), .0008 * A[:, 3], .0002 * A[0], [.0002 * a[20]], .0002 * np.diff(A[1:, 0]), .0002 * np.diff(A[1:, 1]), .0002 * np.diff(A[1:, 2]), .03 * v[23:]]; return np.concatenate([np.ravel(x) for x in f])


def finger(i, Rp, Rl, full, p, u):
    """one finger closed on wood of its own thickness, the palm resting on another"""
    which = np.r_[4 * i:4 * i + 4, [20] if i == 0 else []].astype(int); mine = np.isin(part, (1 + 3 * i, 2 + 3 * i, 3 + 3 * i)); k = use[mine]; o = part[mine] - 1 - 3 * i; w = p + down * (Rp - THICK[2]); x0 = full[which]
    def c(x):
        a = full.copy(); a[which] = x * 30; q, J = pose(a, k); g = off(q, w, u) - Rl; return np.concatenate([3 * np.minimum(g + .004, 0), *[np.sort(g[o == b])[:4] * (.7 if i == 0 else 1) for b in range(3)], 1.2 * (off(J[i, 2:], w, u) - Rl - 1.05 * rad[i]), .0008 * (x * 30 - x0)])
    r = least_squares(c, np.clip(x0, low[which] + .1, high[which] - .1) / 30, bounds=(low[which] / 30, high[which] / 30), max_nfev=30); return which, r.x * 30


def closes(i, a, full, p, u):
    """that finger on every thickness, each step begun from its neighbour, so that it never jumps between two ways of closing"""
    out = {}
    for way in (range(np.abs(FINE - THICK[a]).argmin(), len(FINE)), range(np.abs(FINE - THICK[a]).argmin(), -1, -1)):
        f = full.copy()
        for b in way: which, x = finger(i, THICK[a], FINE[b], f, p, u); f[which] = x; out[b] = x
    return which, np.array([out[b] for b in range(len(FINE))])


def fit(R, starts, fixed=None):
    b = low / S, high / S; r = min((least_squares(cost, np.clip(s / S, b[0] + .01, b[1] - .01), bounds=b, args=(R, fixed), max_nfev=45) for s in starts), key=lambda r: r.cost); return r.x * S, r.cost


if __name__ == "__main__":
    starts = [np.r_[t, np.tile([c, 30, 20, 0], 4), roll, 0, 1.5, 0, 0] for t, roll in (((-30., 10, 20, 0), 0), ((0, 20, 30, 40), 20), ((-20, 20, 20, -40), -20)) for c in (5, 40)]; pool = ProcessPoolExecutor(3); v, c = min(pool.map(fit, [THICK[2]] * len(starts), [[s] for s in starts]), key=lambda r: r[1]); pool.shutdown(); p, u = seat(v[21:]); print("cost %.4f; shaft's middle %s, way %s; %.0f degrees to the hinges" % (c, p.round(3), u.round(3), np.degrees(np.arccos(abs(u @ hinge))))); closed = []
    for R in THICK:      # the shaft lies in the same crook; a thicker one stands further out
        palm = pose(v[:21], use)[0][part == 0]; w = p + down * (R - THICK[2]) - 0; f, c = fit(R, [v], (w, u)); closed.append(f[:21]); q, J = pose(f[:21]); g = off(q, w, u) - R; print("thickness %.3f, cost %.4f" % (R, c)); print("   nearest skin, palm %.3f" % np.sort(g[own == 0])[:4].mean())
        for i, n in enumerate(TIPS):
            c3 = lambda x: (x - w) - ((x - w) @ u) * u; a0 = c3(J[i, 0]); e = [np.degrees(np.arccos(np.clip(unit(a0) @ unit(c3(x)), -1, 1))) for x in J[i, 1:]]; print("   %-6s knuckle %3.0f middle %3.0f end %3.0f side %3.0f; its bones off the wood %s; goes round %s degrees" % (n, *f[4 * i:4 * i + 4], [round(float(np.sort(g[own == 1 + 3 * i + c])[:4].mean()), 3) for c in range(3)], [round(float(np.degrees(np.arccos(np.clip(unit(c3(J[i, c])) @ unit(c3(J[i, c + 1])), -1, 1))))) for c in range(3)]))
        print("   thumb's end to index or middle finger: %.3f; deepest skin in the wood %.3f" % (min(apart(J[0, 2], J[0, 3], J[i, c], J[i, c + 1]) - rad[0] - rad[i] for i in (1, 2) for c in (0, 1, 2)), g.min()))
    table = np.zeros((len(THICK), len(FINE), 21))
    with ProcessPoolExecutor(3) as pool:
        jobs = {(a, i): pool.submit(closes, i, a, closed[a], p, u) for a in range(len(THICK)) for i in range(5)}
        for (a, i), j in jobs.items(): which, x = j.result(); table[a][:, which] = x
    J = pose(closed[2])[1]; along = (J[:, 1:3].mean(1) - p) @ u; print("biggest step between neighbours in the table %.0f degrees; fingers along the shaft %s" % (max(np.abs(np.diff(table, axis=k)).max() for k in (0, 1)), along.round(2)))
    np.savez(sys.argv[2], **{**z, "Left_side": -np.asarray(z["Left_side"]),      # a turn seen in a mirror runs the other way
        "along": along, "closed": table, "fine": FINE, "thick": THICK, "seat": np.array([p, u]), "out": down})
    if len(sys.argv) > 3:
        from lab import draw; from PIL import Image
        o = Image.new("RGB", (6 * 330, len(THICK) * 330)); n = 28; t = np.linspace(0, 2 * np.pi, n, endpoint=False); e1 = unit(np.cross(u, ahead)); e2 = np.cross(u, e1)
        for r, R in enumerate(THICK):
            w = p + down * (R - THICK[2]); q = pose(table[r, np.abs(FINE - R).argmin()])[0]; ring = np.cos(t)[:, None] * e1 + np.sin(t)[:, None] * e2; C = np.vstack([w + R * ring - .3 * u, w + R * ring + .3 * u]); T = np.array([[i, (i + 1) % n, n + i] for i in range(n)] + [[(i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)]) + len(q); c = np.r_[np.full(len(F), .85), np.full(len(T), .3)][:, None].repeat(3, 1)
            for k, d in enumerate((down, -down, ahead, -ahead, u, unit(down + ahead))): im = np.asarray(draw(np.vstack([q, C]), np.vstack([F, T]), d, size=330, span=.75, centre=w, col=c, cull=False)); im = im * 255 if im.dtype.kind == "f" else im; o.paste(Image.fromarray(im.astype("u1")[..., :3]), (k * 330, r * 330))
        o.save(sys.argv[3], quality=90)
