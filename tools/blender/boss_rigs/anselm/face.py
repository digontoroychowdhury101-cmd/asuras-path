"""Anselm's first form gets a jaw and eyelids: the closed lips parted along their crease with a closed dark mouth behind them, two eyeballs, four lids that turn about the eyeball's middle.
python face.py IN.npz OUT.npz   body_done.npz -> the same body with five joints added AFTER all others (LIDS_JAW); at rest nothing of the old body's joints, numbers or names changes."""
import sys
from pathlib import Path
import numpy as np
from scipy.sparse import coo_matrix, diags, identity
from scipy.sparse.linalg import spsolve
HERE = Path(__file__).resolve().parent; sys.path[:0] = [str(HERE), "C:/Users/disha/AsurasPath/work/boss_rigs/lib"]; TODAY = "C:/Users/disha/AsurasPath/work/shen_import/tex_p1_color.npy"
LIDS_JAW = ["Jaw", "RightUpperLid", "LeftUpperLid", "RightLowerLid", "LeftLowerLid"]
MID = -.129                                  # his middle, by the nose
R, BACK, SINK = .046, .014, .010           # eyeball; how far behind the sculpted skin its front lies; how far the skin round the slit sinks in with it
EYES = {"Right": MID + .112, "Left": MID - .112}      # his right is +x
EYE_Y = 2.063                                # right under the brow, as in his concept picture
HINGE = np.array((MID, 1.985, -.265))        # just before the ears
LIP = (1.842, .072, .7)                     # height of the crease in the middle, half its width, how much the corners hang
FULL = dict(Jaw=-18., RightUpperLid=-16., LeftUpperLid=-16., RightLowerLid=3., LeftLowerLid=3.)      # degrees about his +x: mouth wide open, eyes shut
UPPER, LOWER, WIDE, TILT = 16., 13., 60., 14.   # the slit in the skin, degrees above and below its middle and to each side, and how much its outer corner stands higher
UP, LOW = -1., -11.                          # degrees above and below straight ahead at which the lids' edges stand at rest: a heavy upper lid lies over the top of the iris, as in his concept picture; both edges run with TILT
u = lambda v: v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)
ramp = lambda x, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((np.asarray(x, float) - a) / (b - a), 0, 1))


def split(m, E, t):
    """edges E (n,2) get a point at share t of the way; every triangle on them is divided, pictures and hold go along"""
    n = len(m["P"]); E = np.sort(E, 1) if len(E) else E.reshape(0, 2); new = {(int(a), int(b)): n + i for i, (a, b) in enumerate(E)}; s = dict(zip(new.values(), t)); a, b, k = E[:, 0], E[:, 1], np.asarray(t)[:, None]
    out = {**m, **{x: np.vstack([m[x], m[x][a] * (1 - k) + m[x][b] * k]).astype(m[x].dtype) for x in ("P", "N", "W")}}; hit = np.zeros(n, bool); hit[E.ravel()] = True; F, C = m["F"], m["C"]; go = np.flatnonzero(hit[F].sum(1) > 1); keep = np.ones(len(F), bool); f2, c2, src = [], [], []
    for i in go:
        f, c = F[i], C[i]; p = [new.get((min(f[j], f[(j + 1) % 3]), max(f[j], f[(j + 1) % 3]))) for j in range(3)]; q = [None if x is None else c[j] + (c[(j + 1) % 3] - c[j]) * (s[x] if f[j] < f[(j + 1) % 3] else 1 - s[x]) for j, x in enumerate(p)]; k = sum(x is not None for x in p)
        if not k: continue
        keep[i] = False; g = next(j for j in range(3) if (k == 1 and p[j] is not None) or (k == 2 and p[j] is not None and p[(j + 1) % 3] is not None) or k == 3); v = lambda j: (f[(g + j) % 3], c[(g + j) % 3]); w = lambda j: (p[(g + j) % 3], q[(g + j) % 3]); A, B, D = v(0), v(1), v(2)
        tri = [(A, w(0), D), (w(0), B, D)] if k == 1 else [(w(0), B, w(1)), (A, w(0), w(1)), (A, w(1), D)] if k == 2 else [(A, w(0), w(2)), (w(0), B, w(1)), (w(2), w(1), D), (w(0), w(1), w(2))]
        for x in tri: f2.append([y[0] for y in x]); c2.append([y[1] for y in x]); src.append(i)
    src = np.array(src, int); out["F"] = np.vstack([F[keep], np.array(f2, F.dtype).reshape(-1, 3)]); out["C"] = np.concatenate([C[keep], np.array(c2, C.dtype).reshape(-1, 3, 2)])
    for x in ("who", "fresh"): out[x] = np.concatenate([m[x][keep], m[x][src]])
    return out


def sides(F): e = np.sort(np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]), 1); return np.unique(e, axis=0)


def slice_(m, tris, f, near=.12):
    """the mesh divided along f(points) = 0 inside `tris`; points nearer than `near` of an edge are drawn onto the line instead of making slivers -> mesh, value at every point"""
    E = sides(m["F"][tris]); v = f(m["P"]); a, b = v[E[:, 0]], v[E[:, 1]]; x = a * b < 0; t = np.where(x, a / np.where(x, a - b, 1), .5); P = m["P"].copy(); done = set()
    for (i, j), s in zip(E[x], t[x]):
        k = i if s < near else j if s > 1 - near else -1
        if k >= 0 and k not in done: P[k] = m["P"][i] * (1 - s) + m["P"][j] * s; done.add(int(k))
    m = {**m, "P": P}; z = np.array(sorted(done), int); v = f(P); v[z] = 0; a, b = v[E[:, 0]], v[E[:, 1]]; x = a * b < -1e-16; t = a[x] / (a[x] - b[x]); n = len(P); m = split(m, E[x], t); return m, np.r_[v, np.zeros(len(m["P"]) - n)]


def loops(E):
    """directed edges walked into closed loops"""
    nx = {}; [nx.setdefault(int(a), []).append(int(b)) for a, b in E]; out = []
    while nx:
        a = next(iter(nx)); l = [a]; b = nx[a].pop(); nx[a] or nx.pop(a)
        while b != a and b in nx: l.append(b); c = nx[b].pop(); nx[b] or nx.pop(b); b = c
        if b == a: out.append(l)
    return out


def rim(F): d = np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]); s = {(int(a), int(b)) for a, b in d}; return np.array([(a, b) for a, b in s if (b, a) not in s])


def add(m, P, F, C, W, who): n = len(m["P"]); return {**m, "P": np.vstack([m["P"], P]), "N": np.vstack([m["N"], np.zeros((len(P), 3), m["N"].dtype)]), "W": np.vstack([m["W"], W]).astype(m["W"].dtype), "F": np.vstack([m["F"], np.asarray(F) + n]), "C": np.concatenate([m["C"], C]), "who": np.concatenate([m["who"], [who] * len(F)]), "fresh": np.concatenate([m["fresh"], np.ones(len(F), bool)])}


def normals(P, F): q = P[F]; k = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]); n = np.zeros_like(P); [np.add.at(n, F[:, i], k) for i in range(3)]; return u(n)


def skin(m):
    """his face's own triangles: the front of the head, no hair, no pin"""
    q = m["P"][m["F"]].mean(1); return np.isin(m["who"], ["Shen1_Head", "Shen1_Beard"]) & (np.abs(q[:, 0] - MID) < .20) & (q[:, 1] > 1.70) & (q[:, 1] < 2.25) & (q[:, 2] < -.30)


def finer(m, turns=3):
    """shorter edges where he moves and is looked at; the new points follow the roundness of the old ones"""
    for _ in range(turns):
        t = skin(m); E = sides(m["F"][t]); a, b = m["P"][E[:, 0]], m["P"][E[:, 1]]; c = (a + b) / 2; most = np.full(len(E), .0125); most[(np.abs(c[:, 0] - MID) < .09) & (np.abs(c[:, 1] - 1.855) < .03)] = .006
        for x in EYES.values(): most[(np.abs(c[:, 0] - x) < .068) & (np.abs(c[:, 1] - EYE_Y) < .045)] = .006
        k = np.linalg.norm(a - b, axis=1) > most * 1.4; na, nb = u(m["N"][E[k, 0]].astype(float)), u(m["N"][E[k, 1]].astype(float)); n = len(m["P"]); d = b[k] - a[k]; lift = ((d * na).sum(1)[:, None] * na - (d * nb).sum(1)[:, None] * nb) / 8; m = split(m, E[k], np.full(k.sum(), .5)); m["P"][n:] -= -lift * (np.linalg.norm(lift, axis=1) < .25 * np.linalg.norm(d, axis=1))[:, None]
    return m


def eye(m, side, al):
    """one eye: skin laid round the ball, an opening cut, its edge turned in, the ball and its two lids"""
    c0 = np.array((EYES[side], EYE_Y)); q = m["P"][m["F"]]; t = np.flatnonzero(skin(m) & (np.abs(q.mean(1)[:, :2] - c0) < (.09, .08)).all(1)); v = np.unique(m["F"][t]); P = m["P"].copy(); out = 1 if side == "Right" else -1; tilt = np.radians(TILT) * out
    def almond(d):      # below 0 inside the slit: higher at its outer corner, as his brow runs
        x, y = d[:, 0] * np.cos(tilt) + d[:, 1] * np.sin(tilt), d[:, 1] * np.cos(tilt) - d[:, 0] * np.sin(tilt); a = np.degrees(np.arctan2(y, np.maximum(-d[:, 2], 1e-6))); b = np.degrees(np.arctan2(x, np.hypot(y, d[:, 2]))); return np.abs(a) / np.where(a > 0, UPPER, LOWER) - 1 + np.abs(b / WIDE) ** np.where(a > 0, 3., 2.)      # a nearly straight upper edge, a curved lower one
    z = np.mean([np.median(P[(np.linalg.norm(P[:, :2] - (x, EYE_Y), axis=1) < .02) & (P[:, 2] < -.42)][:, 2]) for x in EYES.values()]); c = np.array((*c0, z + R + BACK)); clear = R + .0055      # both eyes in one plane
    d = P[v] - c; r = np.linalg.norm(d, axis=1); w = d / r[:, None]; front = d[:, 2] < -.15 * r; hold = front * ramp(-almond(d), -1.6, -.15); sink = SINK * np.tanh(np.maximum(r - clear, 0) * hold / SINK)      # near the slit the skin sinks in a little; brow and nose, which stand far out, keep their shape
    new = np.where(front, np.maximum(r - sink, R + .004), r); P[v] = c + w * new[:, None]; print("  %s eye: skin pushed forward by at most %.4f, sunk by at most %.4f" % (side, (new - r).max(), (r - new).max())); m = {**m, "P": P}
    def inside(X): d = X - c; return almond(d) + 9 * ((d[:, 2] > 0) | (np.linalg.norm(d, axis=1) > .088))
    m, val = slice_(m, t, inside); q = m["P"][m["F"]].mean(1); near = np.isin(m["who"], ["Shen1_Head"]) & (np.abs(q - c) < (.07, .06, .11)).all(1); gone = near & (val[m["F"]] < 1e-9).all(1) & (inside(q) < 0); print("  %s eye: middle %s, %d triangles make the opening" % (side, c.round(4), gone.sum())); m = {k: (x[~gone] if k in ("F", "C", "who", "fresh") else x) for k, x in m.items()}
    e = rim(m["F"]); e = e[(np.linalg.norm(m["P"][e[:, 0]] - c, axis=1) < .092)]; L = max(loops(e), key=len); print("    edge of %d points" % len(L)); sk = np.zeros(len(al)); sk[al.index("Skull")] = 1; A = m["P"][L]; n = len(L); rings = [u(A - c) * s + c for s in (R + .0045, R + .0032)]; rings[1][:, 1] += (rings[1][:, 1] - c[1]) * .06; rings.append(u(rings[1] - c) * (R - .001) + c); base = len(m["P"]); at = {p: i for i, p in enumerate(L)}
    ids = np.vstack([L] + [base + i * n + np.arange(n) for i in range(3)]); Fr = []; uvof = dict(zip(m["F"].ravel().tolist(), m["C"].reshape(-1, 2).tolist()))
    for a, b in zip(ids, ids[1:]): Fr += [(a[(i + 1) % n], a[i], b[i]) for i in range(n)] + [(a[(i + 1) % n], b[i], b[(i + 1) % n]) for i in range(n)]
    Fr = np.array(Fr); uvs = np.array([uvof[p] for p in L]); uvs = np.vstack([uvs] * 4); back = {int(p): i for i, p in enumerate(ids.ravel())}; Cr = np.array([[uvs[back[int(p)]] for p in f] for f in Fr]); Cr[:] = Cr.mean(1, keepdims=True); m = add(m, np.vstack(rings), Fr - base, Cr, np.tile(sk, (3 * n, 1)), "Shen1_Face")      # the last ring lies in the ball: seen from the side, no gap in the corner
    m = add(m, *ball(c), np.zeros((len(ball(c)[1]), 3, 2)), np.tile(sk, (len(ball(c)[0]), 1)), "Shen1_Eye")
    for lid, edge, s in (("UpperLid", UP, 1), ("LowerLid", LOW, -1)): Q, G = shell(c, edge, s); Q = (Q - c) @ turned(tilt).T + c; w = np.zeros((len(Q), len(al))); w[:, al.index(side + lid)] = 1; m = add(m, Q, G, np.zeros((len(G), 3, 2)), w, "Shen1_%s%s" % (side, lid))
    return m, c


turned = lambda t: np.array(((np.cos(t), -np.sin(t), 0), (np.sin(t), np.cos(t), 0), (0, 0, 1)))      # about straight ahead


def ball(c, a=12, b=24):
    th = np.linspace(0, np.pi * .41, a + 1)[1:]; ph = np.arange(b) * 2 * np.pi / b; X = [np.array((0, 0, -R))] + [R * np.array((np.sin(t) * np.cos(p), np.sin(t) * np.sin(p), -np.cos(t))) for t in th for p in ph]; at = lambda i, j: 1 + i * b + j % b; F = [(0, at(0, j + 1), at(0, j)) for j in range(b)] + [f for i in range(a - 1) for j in range(b) for f in ((at(i, j), at(i, j + 1), at(i + 1, j)), (at(i, j + 1), at(i + 1, j + 1), at(i + 1, j)))]; P = np.array(X) + c; return P, facing(P, np.array(F), c)


def facing(P, F, c, s=1): q = P[F]; k = (np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]) * (q.mean(1) - c)).sum(1) * s < 0; F = F.copy(); F[k] = F[k][:, ::-1]; return F


def shell(c, edge, s, a=9, b=16):
    """a lid: part of a sphere from pole to pole. Its edge is a line of longitude, so both lids always meet along their whole length when they shut."""
    reach = 62 if s > 0 else 46; out = R + (.0028 if s > 0 else .0010);      # shut, the upper lid lies over the lower one
    lat = np.linspace(-1, 1, b + 1) * np.radians(60); turn = np.radians(edge) + s * np.r_[0, 0, np.radians(reach) * np.linspace(0, 1, a) ** 1.3]; rad = np.r_[R + .0006, out - .0004, np.full(a, out)]; rad[2] = out - .0001; turn[2:] += s * np.radians(1.2)
    P = np.array([[r * np.sin(l), r * np.cos(l) * np.sin(t), -r * np.cos(l) * np.cos(t)] for r, t in zip(rad, turn) for l in lat]) + c; at = lambda i, j: i * (b + 1) + j; F = np.array([f for i in range(len(turn) - 1) for j in range(b) for f in ((at(i, j), at(i, j + 1), at(i + 1, j)), (at(i, j + 1), at(i + 1, j + 1), at(i + 1, j)))]); G = facing(P, F, c); n = 2 * b
    G[:n] = facing(P, G[:n], c + np.array((0, 0, -R)) + R * np.array((0, np.sin(np.radians(edge)) + s * .5, 0)), 1); return P, G


def mouth(m, al):
    """the lips parted along the crease under the moustache; behind them a closed pocket"""
    y, half, hang = LIP; line = lambda X: X[:, 1] - (y - hang * (X[:, 0] - MID) ** 2); q = m["P"][m["F"]].mean(1); nn = np.cross(*(m["P"][m["F"]][:, i] - m["P"][m["F"]][:, 0] for i in (1, 2))); t = np.flatnonzero(np.isin(m["who"], ["Shen1_Head", "Shen1_Beard"]) & (np.abs(q[:, 0] - MID) < half) & (np.abs(q[:, 1] - y) < .03) & (q[:, 2] < -.40)); m, val = slice_(m, t, line)
    P, F = m["P"], m["F"]; near = np.flatnonzero(np.isin(m["who"], ["Shen1_Head", "Shen1_Beard"]) & (np.abs(P[F].mean(1)[:, 0] - MID) < half + .03) & (np.abs(P[F].mean(1)[:, 1] - y) < .06) & (P[F].mean(1)[:, 2] < -.38)); z = np.abs(val) < 1e-9; E = sides(F[near]); E = E[z[E].all(1)]; path = chain(E, P); up = val[F[near]].sum(1) > 0
    print("  lips: line of %d points from %s to %s" % (len(path), P[path[0]].round(3), P[path[-1]].round(3))); inner = path[1:-1]; n0 = len(P); twin = np.arange(n0); twin[inner] = n0 + np.arange(len(inner)); G = F.copy(); below = near[~up]; touch = np.isin(G[below], inner).any(1)
    G[below[touch]] = twin[G[below[touch]]]; m = {**m, "F": G, **{k: np.vstack([m[k], m[k][inner]]) for k in ("P", "N", "W")}}; return m, np.array(path), twin[path]


def chain(E, P):
    """the edges of the crease as one line of points from his right corner to his left"""
    nb = {}; [(nb.setdefault(int(a), []).append(int(b)), nb.setdefault(int(b), []).append(int(a))) for a, b in E]; ids = np.array(list(nb)); a = int(ids[P[ids, 0].argmax()]); b = int(ids[P[ids, 0].argmin()]); best, front = {a: (0., None)}, [a]      # shortest way along the line: side twigs fall away
    while front:
        k = min(front, key=lambda q: best[q][0]); front.remove(k)
        for q in nb[k]:
            d = best[k][0] + np.linalg.norm(P[k] - P[q])
            if q not in best or d < best[q][0] - 1e-12: best[q] = (d, k); front.append(q)
    assert b in best, "the crease is broken: %d of %d points reached" % (len(best), len(ids)); out = [b]
    while out[-1] != a: out.append(best[out[-1]][1])
    return out[::-1]


def hold_of_jaw(m, top, low):
    """how far each point of head and beard goes with the jaw: 1 at lower lip and chin, 0 at upper lip, cheekbones and neck, evenly spread in between along the skin"""
    P, F = m["P"], m["F"]; t = np.isin(m["who"], ["Shen1_Head", "Shen1_Beard"]); ids, T = np.unique(F[t], return_inverse=True); T = T.reshape(-1, 3); X = P[ids]; at = np.full(len(P), -1); at[ids] = np.arange(len(ids)); a = np.degrees(np.arctan2(HINGE[1] - X[:, 1], HINGE[2] - X[:, 2])); one = np.zeros(len(ids), bool); zero = np.zeros(len(ids), bool)
    zero |= (a < 20) | (X[:, 2] > HINGE[2] - .02) | (np.abs(X[:, 0] - MID) > .23); zero[at[top]] = True; chin = (np.abs(X[:, 0] - MID) < LIP[1] * .8) & (X[:, 1] < LIP[0] - .045) & (X[:, 2] < -.42) & (X[:, 1] > 1.70); one |= chin; one[at[low]] = True; zero &= ~one; h = one.astype(float); h[at[low]] = lip(P[low, 0])
    e = sides(T); w = 1 / np.maximum(np.linalg.norm(X[e[:, 0]] - X[e[:, 1]], axis=1), 1e-3); n = len(ids); A = coo_matrix((np.r_[w, w], (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), (n, n)).tocsr(); fix = zero | one; f = ~fix; L = diags(np.asarray(A.sum(1)).ravel() + 1e-9) - A; h[f] = spsolve(L[f][:, f].tocsc(), A[f][:, fix] @ h[fix]); return ids, np.clip(h, 0, 1)


lip = lambda x: np.clip(1 - np.abs((x - MID) / LIP[1]) ** 1.6, 0, 1) ** .9      # the lower lip goes down fully in the middle and not at all in the corners


def pocket(m, top, low, al):
    """the inside of the mouth: a closed bag from the rim of both lips backwards, its roof on the skull and its floor on the jaw; a row of teeth above and below"""
    P = m["P"]; n = len(top); ring = np.r_[top, low[1:-1][::-1]]; A = P[ring]; k = len(ring); c = A.mean(0); isup = np.r_[np.ones(n), np.zeros(n - 2)]; x = (A[:, 0] - MID) / LIP[1]; sk, jaw = al.index("Skull"), al.index("Jaw"); rows, hold = [], []
    for z, h, s in ((.006, .004, 1.), (.016, .013, .99), (.045, .022, .93), (.085, .024, .75), (.110, .015, .40)): Q = A.copy(); Q[:, 0] = MID + (A[:, 0] - MID) * s; Q[:, 2] = A[:, 2] * (1 - min(z / .05, 1)) + (c[2]) * min(z / .05, 1) + z; Q[:, 1] = A[:, 1] * (1 - min(z / .05, 1)) + c[1] * min(z / .05, 1) + (2 * isup - 1) * h * np.sqrt(np.clip(1 - x ** 2, 0, 1)); rows.append(Q); hold.append((1 - isup) * lip(A[:, 0]) * (1 - .5 * z / .110) + isup * .5 * (z / .110) ** 2)
    end = rows[-1].mean(0) + (0, 0, .004); base = len(P); ids = [ring] + [base + i * k + np.arange(k) for i in range(len(rows))]; F = []; mid = base + len(rows) * k
    for a, b in zip(ids, ids[1:]): F += [f for i in range(k) for f in ((a[i], a[(i + 1) % k], b[i]), (a[(i + 1) % k], b[(i + 1) % k], b[i]))]
    F += [(ids[-1][i], ids[-1][(i + 1) % k], mid) for i in range(k)]; F = np.array(F); d = {(int(a), int(b)) for a, b in rim(m["F"])}; F = F if (int(F[0][1]), int(F[0][0])) in d else F[:, ::-1]; X = np.vstack(rows + [end]); h = np.r_[np.concatenate(hold), .5]; W = np.zeros((len(X), len(al))); W[:, sk], W[:, jaw] = 1 - h, h; m = add(m, X, F - base, np.zeros((len(F), 3, 2)), W, "Shen1_Mouth")
    for s, j in ((1, sk), (-1, jaw)):      # teeth: a curved band just behind the lip, rounded at its edge
        b = np.linspace(-1, 1, 33); z0 = c[2] + .013 + .020 * b ** 2; y0 = c[1] + (.0045 if s > 0 else -.0170); prof = np.array([(0, .000), (-s * .008, -.0005), (-s * .0095, .0015), (-s * .0095, .004), (0, .006)]); wob = .0011 * np.abs(np.sin(b * np.pi * 5)); Q = np.array([[MID + t * .047, y0 + dy * (1 - .12 * abs(t)) + s * (.0012 - w) * (dy != 0), z + dz] for t, z, w in zip(b, z0, wob) for dy, dz in prof]); g = len(prof); G = np.array([f for i in range(32) for q in range(g - 1) for f in ((i * g + q, i * g + q + 1, (i + 1) * g + q), (i * g + q + 1, (i + 1) * g + q + 1, (i + 1) * g + q))]); q = Q[G]; nz = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]); mid_ = np.array([np.r_[MID + t * .047, y0 - s * .004, z + .003] for t, z in zip(b, z0)])[np.minimum(G.min(1) // g, 32)]; flip = (nz * (q.mean(1) - mid_)).sum(1) < 0; G[flip] = G[flip][:, ::-1]
        W = np.zeros((len(Q), len(al))); W[:, j] = 1; m = add(m, Q, G, np.zeros((len(G), 3, 2)), W, "Shen1_Teeth")
    return m


def jaw(m, al):
    """the jaw's share taken from the skull's and the old head's; the beard's cloth joints keep theirs (they hang from the jaw themselves)"""
    m, top, low = mouth(m, al); ids, h = hold_of_jaw(m, top, low); W = m["W"].copy(); own = [al.index("Skull"), al.index("Sk_Head")]; j = al.index("Jaw")
    for k in own: v = W[ids, k] * h; W[ids, k] -= v; W[ids, j] += v
    lost = np.argsort(-W[ids], 1)[:, 4:]; w = W[ids]; np.put_along_axis(w, lost, 0, 1); W[ids] = w / w.sum(1, keepdims=True); return pocket({**m, "W": W}, top, low, al), top, low


SIDE, TALL, SCALE = 1365, 2048, 1550.          # the face's own picture: its left 1365 pixels hold face and beard laid flat round an upright axis, SCALE pixels a unit; the strip beside it the eye, lids, mouth and teeth
AXIS, TOP, ROUND = np.array((MID, -.17)), 2.415, .30
STRIP = dict(Eye=(1400, 40, 600, 600), UpperLid=(1400, 700, 600, 400), LowerLid=(1400, 1140, 600, 300), Mouth=(1400, 1480, 600, 240), Teeth=(1400, 1760, 600, 200), Hair=(1400, 1976, 600, 64))       # x, y, width, height


def area(k, w): x, y, a, b = STRIP[k]; return (np.array((x, y)) + np.clip(w, .01, .99) * (a, b)) / 2048


def flat(X):
    """a place on the face -> pixel in its picture, and how far out it lies"""
    d = X[..., [0, 2]] - AXIS; return np.stack([SIDE / 2 - np.arctan2(d[..., 0], -d[..., 1]) * ROUND * SCALE, (TOP - X[..., 1]) * SCALE], -1), np.linalg.norm(d, axis=-1)


def cover(uv, r, wide, tall):
    """which triangle lies outermost at every pixel -> number (-1 = none), its three shares, how far out"""
    ids, far, bary = np.full((tall, wide), -1), np.full((tall, wide), -1.), np.zeros((tall, wide, 3), "f4"); lo, hi = np.floor(uv.min(1)).astype(int), np.ceil(uv.max(1)).astype(int); lo = np.maximum(lo, 0); hi = np.minimum(hi, (wide - 1, tall - 1))
    for i in np.flatnonzero((hi >= lo).all(1)):
        a, b, c = uv[i]; k = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if abs(k) < 1e-6: continue
        x, y = np.meshgrid(np.arange(lo[i, 0], hi[i, 0] + 1) + .5, np.arange(lo[i, 1], hi[i, 1] + 1) + .5); q = ((x - a[0]) * (c[1] - a[1]) - (y - a[1]) * (c[0] - a[0])) / k; s = ((b[0] - a[0]) * (y - a[1]) - (b[1] - a[1]) * (x - a[0])) / k; w = np.stack([1 - q - s, q, s], -1); z = w @ r[i]; box = np.s_[lo[i, 1]:hi[i, 1] + 1, lo[i, 0]:hi[i, 0] + 1]; on = (w > -1e-3).all(-1) & (z > far[box]); ids[box][on] = i; far[box][on] = z[on]; bary[box][on] = w[on]
    return ids, bary, far


def unfold(m, eyes):
    """the front of head and beard becomes a piece of its own (Shen1_Face) that looks at its own picture; what lies hidden behind something else in that picture keeps the old one"""
    P, F, who = m["P"], m["F"], m["who"].astype(str); q = P[F]; mid = q.mean(1); uv, r = flat(q); n = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]); d = np.c_[mid[:, 0] - AXIS[0], 0 * mid[:, 0], mid[:, 2] - AXIS[1]]; out = (u(n) * u(d)).sum(1); a = np.degrees(np.arctan2(d[:, 0], -d[:, 2])); own = who == "Shen1_Face"
    may = (np.isin(who, ["Shen1_Head", "Shen1_Beard"]) & (np.abs(a) < 80) & (mid[:, 1] < TOP - .01) & (out > -.05)) | own; own |= (who == "Shen1_Head") & (np.abs(mid[:, 0] - MID) < .055) & (np.abs(mid[:, 1] - 1.925) < .025) & (mid[:, 2] < -.45); may |= own; t = np.flatnonzero(may); ids, bary, far = cover(uv[t], r[t], SIDE, TALL); px = np.clip(uv[t].mean(1).astype(int), 0, (SIDE - 1, TALL - 1)); t = t[(r[t].mean(1) > far[px[:, 1], px[:, 0]] - .012) | own[t]]; C = m["C"].copy(); old = m["C"].copy(); C[t] = uv[t] / 2048; who = who.astype("U24"); who[t] = "Shen1_Face"
    for side, c in zip(EYES, eyes):
        near = np.linalg.norm(mid - c, axis=1) < 2 * R; k = (who == "Shen1_Eye") & near; e = q[k] - c; e = e / np.linalg.norm(e, axis=-1, keepdims=True); f = np.arccos(np.clip(-e[..., 2], -1, 1)) / 2; g = np.linalg.norm(e[..., :2], axis=-1); C[k] = area("Eye", .5 + e[..., :2] * (1, -1) / np.maximum(g, 1e-9)[..., None] * (f * .85)[..., None])
        for lid, edge, s in (("UpperLid", UP, 1), ("LowerLid", LOW, -1)): k = who == "Shen1_" + side + lid; e = (q[k] - c) @ turned(np.radians(TILT) * (1 if side == "Right" else -1)); e = e / np.linalg.norm(e, axis=-1, keepdims=True); up = np.degrees(np.arctan2(e[..., 1], -e[..., 2])); C[k] = area(lid, np.stack([.5 + np.arcsin(np.clip(e[..., 0], -1, 1)) / np.pi, np.where(s > 0, 1 - (up - edge) / 60, (edge - up) / 60)], -1))
    k = who == "Shen1_Mouth"; C[k] = area("Mouth", np.stack([.5 + (q[k][..., 0] - MID) / (2.2 * LIP[1]), 1 - (q[k][..., 2] - q[k][..., 2].min()) / np.ptp(q[k][..., 2])], -1)); k = who == "Shen1_Teeth"; C[k] = area("Teeth", np.stack([.5 + (q[k][..., 0] - MID) / .1, np.abs(q[k][..., 1] - LIP[0]) / .03], -1)); who[np.isin(who, ["Shen1_Eye", "Shen1_Mouth", "Shen1_Teeth", "Shen1_Wisp"]) | (np.char.find(who, "Lid") > 0)] = "Shen1_FaceInner"; return {**m, "C": C, "who": who}, old


if __name__ == "__main__":
    globals().update({k: float(x) for k, x in (a.split("=") for a in sys.argv[3:])})      # a version to compare: EYE_Y=2.06 UPPER=9
    b = np.load(sys.argv[1]); m = {k: b[k] for k in ("P", "N", "W", "F", "C", "who", "fresh")}; m["P"] = m["P"].astype(float); al = [str(x) for x in b["names"]] + [str(x) for x in b["order"]] + LIDS_JAW; m["W"] = np.c_[m["W"], np.zeros((len(m["W"]), 5), m["W"].dtype)]; n0 = len(m["F"])
    m = finer(m); print("finer: %d triangles more, face has %d" % (len(m["F"]) - n0, skin(m).sum())); C = {}
    for s in EYES: m, C[s] = eye(m, s, al)
    m, top, low = jaw(m, al); from wisps import wisps, dots, lining, calm; today = np.load(TODAY, mmap_mode="r")[..., :3]; m = wisps(calm(lining(dots(m, today), add, today), today), add, area); F = m["F"]; near = np.unique(F[skin(m) | np.isin(m["who"], ["Shen1_" + x for x in ("Face", "Eye", "Mouth", "Teeth")]) | (np.char.find(m["who"].astype(str), "Lid") > 0)]); N = normals(m["P"], F); m["N"] = m["N"].astype(float); near = np.setdiff1d(near, F[m["who"] == "Shen1_Wisp"]); m["N"][near] = N[near]; assert np.abs(m["W"].sum(1) - 1).max() < 1e-4 and (m["W"] > 0).sum(1).max() <= 4, "weights"
    eyes = np.array([C[s] for s in EYES]); m, old = unfold(m, eyes); print("done: %d triangles more than before;" % (len(m["F"]) - n0), {k: int((m["who"] == k).sum()) for k in ("Shen1_Head", "Shen1_Beard", "Shen1_Face", "Shen1_FaceInner")})
    order = [str(x) for x in b["order"]] + LIDS_JAW; places = np.vstack([b["places"], HINGE, eyes[0], eyes[1], eyes[0], eyes[1]]); np.savez(sys.argv[2], **m, names=b["names"], order=order, places=places, beads=b["beads"], old=old, al=al, eyes=eyes)
