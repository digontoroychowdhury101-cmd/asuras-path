"""Anselm's polearm made straight. Only points (and the way they face) move, inside a copy of the file: grain, rings, wear, picture coordinates, joints and pieces stay byte for byte.
Each slice of the shaft slides square to the shaft until its middle lies on one straight line; the blade moves as one stiff piece, turned only so far that the shaft lies in its plane.
The line is the one that moves the grips and the tip least.
    python straighten.py measure            the bend of today's files, slice by slice, into MAIN/work/boss_rigs/anselm/shaft/line_*.npz
    python straighten.py PHASE OUT.glb      reads assets/build/grandmaster_shen/Shen_P<n>_Props.glb, never writes it
"""
import json, os, struct, sys
import numpy as np
from scipy.optimize import minimize
M = "C:/Users/disha/AsurasPath/"; sys.path[:0] = [M + "work/boss_rigs/check3"]; HERE = M + "work/boss_rigs/anselm/"; SRC = M + "assets/build/grandmaster_shen/Shen_P%d_Props.glb"; STUD = 1.3
from skinlib import Glb
unit = lambda v: v / np.linalg.norm(v)


class Weapon:
    """one glb or several laid together; points can be written back"""
    def __init__(s, *files):
        s.part = []; P, N, F, U, k = [], [], [], [], 0
        for f in files:
            g = Glb(f)
            for nd in g.j["nodes"]:
                if "mesh" in nd and ("Weapon" in nd["name"] or "Haft" in nd["name"]):
                    assert not {"matrix", "rotation", "translation", "scale"} & set(nd), nd["name"]
                    q = g.j["meshes"][nd["mesh"]]["primitives"][0]; a = q["attributes"]; p = np.array(g.acc(a["POSITION"]), float); P.append(p); N.append(np.array(g.acc(a["NORMAL"]), float)); U.append(np.array(g.acc(a["TEXCOORD_0"]), float))
                    F.append(np.array(g.acc(q["indices"])).reshape(-1, 3).astype(int) + k); s.part.append((nd["name"], k, len(p), a["POSITION"], a["NORMAL"])); k += len(p)
        s.P, s.N, s.F, s.U, s.files = np.vstack(P), np.vstack(N), np.vstack(F), np.vstack(U), files

    def cloud(s, n=400000):
        a = s.P[s.F]; ar = np.linalg.norm(np.cross(a[:, 1] - a[:, 0], a[:, 2] - a[:, 0]), axis=1); r = np.random.default_rng(1); i = r.choice(len(a), n, p=ar / ar.sum()); u = r.random((n, 2)); m = u.sum(1) > 1; u[m] = 1 - u[m]
        return a[i, 0] + u[:, :1] * (a[i, 1] - a[i, 0]) + u[:, 1:] * (a[i, 2] - a[i, 0])

    def write(s, out, P, N):
        b = bytearray(open(s.files[0], "rb").read()); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); base = 20 + n + 8
        for name, k, c, pa, na in s.part:
            for acc, X in ((pa, P), (na, N)):
                a = j["accessors"][acc]; v = j["bufferViews"][a["bufferView"]]; assert a["componentType"] == 5126 and a["count"] == c and v.get("byteStride", 12) == 12 and "sparse" not in a, name
                o = base + v.get("byteOffset", 0) + a.get("byteOffset", 0); x = X[k:k + c].astype("<f4"); b[o:o + 12 * c] = x.tobytes()
                if "min" in a: a["min"], a["max"] = x.min(0).tolist(), x.max(0).tolist()
        t = json.dumps(j, separators=(",", ":")).encode(); t += b" " * (-len(t) % 4); d = bytes(b[20 + n:]); open(out, "wb").write(struct.pack("<4sII", b"glTF", 2, 20 + len(t) + len(d)) + struct.pack("<I4s", len(t), b"JSON") + t + d)


def cut(P, F, o, X, at):
    """outlines of one slice square to X[:, 0]: (area, middle, open by how much, points) for each connected one"""
    q = (P - o) @ X; a = q[F]; h = a[:, :, 0] - at; k = (h.min(1) < 0) & (h.max(1) > 0); a, h = a[k], h[k]; A, B = [], []
    for t, g in zip(a, h):
        p = [(t[x] + (t[y] - t[x]) * g[x] / (g[x] - g[y]))[1:] for x, y in ((0, 1), (1, 2), (2, 0)) if g[x] * g[y] < 0]
        if len(p) == 2:
            n = np.cross(t[1] - t[0], t[2] - t[0])[1:]; e = p[1] - p[0]
            if n[0] * e[1] - n[1] * e[0] < 0: p = p[::-1]                       # outside on the right hand: every outline runs the same way round
            A.append(p[0]); B.append(p[1])
    if not A: return []
    A, B = np.array(A), np.array(B); _, i = np.unique(np.round(np.vstack([A, B]) / 1e-5).astype(np.int64), axis=0, return_inverse=True); i = i.ravel().reshape(2, -1); par = np.arange(i.max() + 1)
    while True:
        m = np.minimum(par[i[0]], par[i[1]]); new = par.copy(); np.minimum.at(new, i[0], m); np.minimum.at(new, i[1], m); new = new[new]
        if (new == par).all(): break
        par = new
    out = []
    for c in np.unique(par[i[0]]):
        k = par[i[0]] == c; x, y = A[k], B[k]; w = x[:, 0] * y[:, 1] - x[:, 1] * y[:, 0]; f = w.sum() / 2
        if abs(f) > 1e-4: out.append((abs(f), ((x + y) * w[:, None]).sum(0) / 6 / f, float(np.linalg.norm((y - x).sum(0))), x))
    return out


def middle(P, F, o, X, lo, hi, about=(.06, .03), step=.03):
    """the middle of the wood, slice by slice: place along, middle (2), radius of a round with the same area, share of the outline that is there.
    Closed outlines first; where the wood is torn open, the nearest closed outline is laid over what is left"""
    from scipy.spatial import cKDTree
    S = {round(a, 3): cut(P, F, o, X, a) for a in np.arange(lo, hi, step)}; K, shape = {}, {}
    for a, c in S.items():
        c = [q for q in c if .012 < q[0] < (.028 if .3 < a < 2.7 else .055) and q[2] < .02 and abs(q[1][0] - about[0]) < .11 and abs(q[1][1] - about[1]) < .07]
        if c: q = max(c, key=lambda q: q[0]); K[a] = (*q[1], np.sqrt(q[0] / np.pi), 1.); shape[a] = q[3] - q[1]
    k = np.array(sorted(K)); med = np.median([K[a][2] for a in k])
    for a in [a for a in S if a not in K and S[a]]:
        near = k[np.argmin(np.abs(k - a) + 9 * (np.abs([K[b][2] - med for b in k]) > .006))]; T = shape[near]; T = T[np.linspace(0, len(T) - 1, 90).astype(int)]; g = np.array([np.interp(a, k, [K[b][i] for b in k]) for i in (0, 1)]); tree = cKDTree(np.vstack([q[3] for q in S[a]])); best = 0, None
        for r, w in ((.09, .01), (.012, .002)):
            m = g if best[1] is None else best[1]
            for x in np.arange(-r, r + 1e-9, w):
                for y in np.arange(-r, r + 1e-9, w):
                    d = tree.query(T + m + (x, y))[0]; v = np.exp(-(d / .006) ** 2).mean() - .3 * np.hypot(*(m + (x, y) - g))
                    if v > best[0]: best = v, m + (x, y), (d < .012).mean()
        if best[1] is not None and best[2] > .55: K[a] = (*best[1], K[near][2], best[2])
    return np.array([(a, *K[a]) for a in sorted(K)])


def grip(ph):
    L = np.load(HERE + "weapon/grip%d.npz" % ph)["line"]; u = unit(L[0] - L[-1]); e = unit(np.cross(u, [0, 1, 0])); return L, L[-1], np.c_[u, e, np.cross(u, e)]


def bend(K):
    """furthest distance of the clean middles from their best straight line, and the line's length"""
    from numpy.linalg import svd
    p = K[:, :3]; c = p.mean(0); d = svd(p - c)[2][0]; r = p - c; r = np.linalg.norm(r - np.outer(r @ d, d), axis=1); return r.max(), np.ptp(p[:, 0])


WOOD = {1: (-.17, 3.66), 2: (-.17, 3.36)}         # collar to butt cap
HOLD = .5, 2.75                                  # where along the shaft his hands go
SOCKET = {1: (-.20, .20), 2: (-.20, .20)}        # between them the shaft's slide passes over into the blade's stiff move

WEIGH = {1: (.032, .25, .042), 2: (.03, .2, .2)}  # form 1 can keep hands and tip; form 2's blade stands 13 degrees out of line, so there the hands come first


class Straight:
    def __init__(s, w, ph):
        s.L, s.o, s.X = grip(ph); s.w, s.ph = w, ph; C = w.cloud(); g = s.K = middle(w.P, w.F, s.o, s.X, *WOOD[ph])
        t = np.arange(g[0, 0], g[-1, 0] + .01, .025); G = []
        for x in t:                                 # smooth middle: a straight piece laid through the slices round each place
            k = (np.exp(-((g[:, 0] - x) / .05) ** 2 / 2) + 1e-4 * np.exp(-np.abs(g[:, 0] - x) / .15)) * np.where(g[:, 4] == 1, 1, .15 * g[:, 4] ** 2); A = np.c_[np.ones(len(g)), g[:, 0] - x] * k[:, None] ** .5; G.append(np.linalg.lstsq(A, g[:, 1:3] * k[:, None] ** .5, rcond=None)[0][0])
        s.t, s.G = t, np.array(G); s.ends = [np.polyfit(t[:8], s.G[:8], 1)[0], np.polyfit(t[-8:], s.G[-8:], 1)[0]]
        q = (C - s.o) @ s.X; b = C[q[:, 0] < SOCKET[ph][0] - .25]; s.cen = b.mean(0); s.n = np.linalg.svd(b - s.cen, full_matrices=False)[2][2]; s.sc = np.mean(SOCKET[ph]); P = w.P; s.tip = P[np.argmin((P - s.o) @ s.X[:, 0])]
        s.p = s.fit(*WEIGH[ph])

    def fit(s, hand, butt, tip):
        """the line that keeps hands, butt and tip nearest their places: model units, the smaller the stricter"""
        t = np.arange(*HOLD, .05); e = np.array([s.K[-1, 0], 0.]); far = lambda x, p: np.linalg.norm(s.slide(x, p), axis=-1)
        cost = lambda p: ((far(t, p) / hand) ** 6).mean() + ((far(e, p) / butt) ** 4).mean() + (np.linalg.norm(s.blade(s.tip[None], p)[0] - s.tip) / tip) ** 4
        a, b = np.polyfit(s.t, s.G, 1); return min((minimize(cost, np.r_[b, a], method=m, options=dict(maxiter=8000)) for m in ("Nelder-Mead", "Powell")), key=lambda r: r.fun).x

    def mid(s, x):
        x = np.asarray(x, float); c = np.stack([np.interp(x, s.t, s.G[:, i]) for i in (0, 1)], -1)
        return c + np.minimum(x - s.t[0], 0)[..., None] * s.ends[0] + np.maximum(x - s.t[-1], 0)[..., None] * s.ends[1]      # beyond the last slice it runs on as it pointed: the cap keeps its seat

    def slide(s, x, p): return p[:2] + np.multiply.outer(x, p[2:]) - s.mid(x)

    def way(s, p): return unit(s.X @ np.r_[1, p[2:]])

    def blade(s, x, p):
        u = s.way(p); m = unit(s.n - (s.n @ u) * u); v = np.cross(s.n, m); c = s.n @ m; V = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]]); R = np.eye(3) + V + V @ V / (1 + c)
        a = s.o + s.X @ np.r_[s.sc, s.mid(s.sc)]; b = s.o + s.X @ np.r_[s.sc, p[:2] + s.sc * p[2:]]; return (x - a) @ R.T + b - (s.n @ (s.cen - a)) * m

    def move(s, x):
        q = (x - s.o) @ s.X; a, b = SOCKET[s.ph]; k = np.clip((q[:, 0] - a) / (b - a), 0, 1); k = (k * k * (3 - 2 * k))[:, None]; return k * (x + s.slide(q[:, 0], s.p) @ s.X[:, 1:].T) + (1 - k) * s.blade(x, s.p)

    def turn(s, x, N, h=1e-4):                       # the way each point faces, through the same move
        J = np.stack([(s.move(x + h * e) - s.move(x - h * e)) / 2 / h for e in np.eye(3)], 2); n = np.linalg.solve(J.transpose(0, 2, 1), N[..., None])[..., 0]; return n / np.linalg.norm(n, axis=1, keepdims=True), J


def report(s, P1, J):
    P, F = s.w.P, s.w.F; d = np.linalg.norm(P1 - P, axis=1) * STUD; x = (P - s.o) @ s.X[:, 0]; u = s.way(s.p); deg = np.degrees; out = dict(points=len(P))
    def look(Q, name):
        w = Weapon.__new__(Weapon); w.P, w.F = Q, F; C = w.cloud(); X = s.X if name == "before" else np.c_[u, unit(np.cross(u, [0, 1, 0])), np.cross(u, unit(np.cross(u, [0, 1, 0])))]; z = s.o if name == "before" else s.o + s.X @ np.r_[0, s.p[:2]]; g = middle(Q, F, z, X, *WOOD[s.ph], (.06, .03) if name == "before" else (0, 0)); b, l = bend(g); p = g[:, :3]; c = p.mean(0); v = np.linalg.svd(p - c)[2][0]; v = X @ (v * np.sign(v[0]))
        q = (C - s.o) @ s.X[:, 0]; B = C[q < SOCKET[s.ph][0] - .25]; n = np.linalg.svd(B - B.mean(0), full_matrices=False)[2][2]; tip = Q[np.argmin((P - s.o) @ s.X[:, 0])]; root = z + X @ np.r_[0, np.polyfit(p[:, 0], p[:, 1:], 1)[1]]; e = tip - root; inp = e - (e @ n) * n; vv = v - (v @ n) * n
        a = Q[F]; vol = np.einsum("ij,ij->i", a[:, 0], np.cross(a[:, 1], a[:, 2])) / 6; hea = (C.mean(0)); bx = p[1:, 1:] - p[:-1, 1:]
        c1 = bend(g[g[:, 4] == 1]); out[name] = dict(clean=len(g), furthest_studs=round(b * STUD, 4), percent=round(100 * b / l, 2), whole_wood_studs=round(c1[0] * STUD, 4), whole_wood_percent=round(100 * c1[0] / c1[1], 2), above_deg=round(float(deg(np.arcsin(abs(v @ n)))), 2), side_deg=round(float(deg(np.arccos(unit(inp) @ -unit(vv)))), 2), tip=tip.round(3).tolist(), middle_of_surface=hea.round(3).tolist(), length=round(float(np.ptp(Q @ u)) * STUD, 3))
    look(P, "before"); look(P1, "after"); t = np.arange(*HOLD, .05); E = np.sort(np.vstack([F[:, [0, 1]], F[:, [1, 2]]]), 1); l0, l1 = (np.linalg.norm(Q[E[:, 0]] - Q[E[:, 1]], axis=1) for Q in (P, P1)); k = l0 > 1e-3; r = l1[k] / l0[k]
    old = s.L if s.ph == 2 else np.vstack([s.L, [.354, -1.563, -1.495], [-.390, -2.137, -3.620]]); out.update(marks_old_new=[(a.round(3).tolist(), b.round(3).tolist()) for a, b in zip(old[-3:], s.move(old)[-3:])], grip_slide_most=round(float(np.linalg.norm(s.slide(t, s.p), axis=1).max()) * STUD, 4), grip_slide_mean=round(float(np.linalg.norm(s.slide(t, s.p), axis=1).mean()) * STUD, 4), tip_moved=round(float(d[np.argmin(x)]), 4), butt_moved=round(float(d[np.argmax(x)]), 4), most_moved=round(float(d.max()), 4), edges_1_99=np.percentile(r, [.1, 1, 99, 99.9]).round(3).tolist(), swell=np.percentile(np.linalg.det(J), [0, 100]).round(3).tolist(),
        line=[(s.o + s.X @ np.r_[z, s.p[:2] + z * s.p[2:]]).round(4).tolist() for z in np.linspace((s.L[0] - s.o) @ s.X[:, 0], 0, 9)], old_line_off=[round(float(np.linalg.norm((np.array(g_) - s.o) @ s.X[:, 1:] - s.p[:2] - ((np.array(g_) - s.o) @ s.X[:, 0]) * s.p[2:])) * STUD, 4) for g_ in s.L])
    return out


if __name__ == "__main__":
    if sys.argv[1] == "measure":
        for tag, ph, files in (("live1", 1, [SRC % 1]), ("live2", 2, [SRC % 2]), ("mend1", 1, [HERE + "weapon/m4/Shen_P1_Props.glb", HERE + "weapon/m4/Shen_P1_Haft.glb"]), ("mend2", 2, [HERE + "weapon/m4/Shen_P2_Props.glb", HERE + "weapon/m4/Shen_P2_Haft.glb"])):
            w = Weapon(*files); L, o, X = grip(ph); g = middle(w.P, w.F, o, X, *WOOD[ph]); np.savez(HERE + "shaft/line_%s.npz" % tag, K=g, o=o, X=X)
            s = (w.P - o) @ X[:, 0]; print("== %s: %d points along %.2f to %.2f, clean slices %d from %.2f to %.2f, furthest from straight %.3f over %.2f" % (tag, len(s), s.min(), s.max(), len(g), g[0, 0], g[-1, 0], *bend(g)))
            for q in g[::2]: print("   s %5.2f  middle %6.3f %6.3f  R %.3f  there %.2f" % tuple(q))
    else:
        ph, out = int(sys.argv[1]), sys.argv[2]; assert os.path.abspath(out) != os.path.abspath(SRC % ph); w = Weapon(SRC % ph); s = Straight(w, ph); P1 = s.move(w.P); N1, J = s.turn(w.P, w.N); w.write(out, P1, N1); z = Weapon(out); assert np.abs(z.P - P1).max() < 1e-5 and (z.F == w.F).all() and (z.U == w.U).all()
        r = report(s, P1, J); json.dump(r, open(out[:-4] + ".json", "w"), indent=1); np.savez(out[:-4] + "_views.npz", P0=w.P, P1=P1, F=w.F, U=w.U, u=s.way(s.p), n=s.n, o=s.o); [print(k, v) for k, v in r.items()]
