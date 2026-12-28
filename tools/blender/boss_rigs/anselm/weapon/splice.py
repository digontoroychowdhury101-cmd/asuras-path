"""Clean wood for torn wood: a stretch of the shaft is cut out square and a sound stretch of the same shaft is set in, turned round and end for end so that its picture never lies beside itself.
Both cuts are made exactly through the triangles; the two rims get the same points, so the wood is one closed skin again. Works on the straight glaive (straighten.py).
    splice.mend(PHASE, SRC.glb, OUT.glb, [(from, to, source from, turned end for end, degrees round or None), ...])      places along the shaft in model units, 0 at the collar"""
import json, os, struct, sys
import numpy as np
KEY = 1e-5


def load(path, o, X):
    from skinlib import Glb
    g = Glb(path); P, N, U, F, part, names, k = [], [], [], [], [], [], 0
    for nd in g.j["nodes"]:
        q = g.j["meshes"][nd["mesh"]]["primitives"][0]; a = q["attributes"]; p = np.array(g.acc(a["POSITION"]), float); f = np.array(g.acc(q["indices"])).reshape(-1, 3).astype(int)
        P.append((p - o) @ X); N.append(np.array(g.acc(a["NORMAL"]), float) @ X); U.append(np.array(g.acc(a["TEXCOORD_0"]), float)); F.append(f + k); part.append(np.full(len(f), len(names))); names.append(nd["name"]); k += len(p)
    return dict(P=np.vstack(P), N=np.vstack(N), U=np.vstack(U), F=np.vstack(F), part=np.concatenate(part)), names


def weld(P): return np.unique(np.round(P / KEY).astype(np.int64), axis=0, return_inverse=True)[1].ravel()


def pick(m, k):
    use, inv = np.unique(m["F"][k], return_inverse=True); return dict(P=m["P"][use], N=m["N"][use], U=m["U"][use], F=inv.reshape(-1, 3), part=m["part"][k])


def join(*ms):
    n = np.cumsum([0] + [len(m["P"]) for m in ms]); return {**{k: np.vstack([m[k] for m in ms]) for k in "PNU"}, "F": np.vstack([m["F"] + i for m, i in zip(ms, n)]), "part": np.concatenate([m["part"] for m in ms])}


def half(m, at, side):
    """what lies beyond the plane s = at on one side (+1 further, -1 nearer), cut exactly; shortcut: a plane that runs right through a ring of points leaves no clean rim, and rim() then stops with an error: shift the cut a little"""
    h = (m["P"][:, 0] - at) * side; h = np.where(np.abs(h) < 1e-7, 1e-7, h); f = h[m["F"]]; full = (f > 0).all(1); cross = np.flatnonzero((f > 0).any(1) & ~full); E, new, G, part = {}, [], [m["F"][full]], [m["part"][full]]; n = len(m["P"]); fan = []; fp = []
    def on(i, j):
        k = (i, j) if i < j else (j, i)
        if k not in E: a, b = k; E[k] = n + len(new); new.append((a, b, h[a] / (h[a] - h[b])))
        return E[k]
    for t in cross:
        q = []
        for i, j in zip(m["F"][t], np.roll(m["F"][t], -1)):
            if h[i] > 0: q.append(i)
            if (h[i] > 0) != (h[j] > 0): q.append(on(i, j))
        for r in range(1, len(q) - 1): fan.append((q[0], q[r], q[r + 1])); fp.append(m["part"][t])
    r = {"F": np.vstack(G + [np.array(fan, int).reshape(-1, 3)]), "part": np.concatenate(part + [np.array(fp, int)])}; a, b, w = (np.array(x) for x in zip(*new)); w = w[:, None]
    for k in "PNU": r[k] = np.vstack([m[k], m[k][a] * (1 - w) + m[k][b] * w])
    r["P"][n:, 0] = at; return pick(r, np.ones(len(r["F"]), bool))


def rim(m, at):
    """the wood's outline on the plane s = at: open edges (face, corner) in order round the shaft, and the angle and radius of its points"""
    w = weld(m["P"]); F = w[m["F"]]; e = np.stack([F, np.roll(F, -1, 1)], 2).reshape(-1, 2); on = np.abs(m["P"][m["F"]][:, :, 0] - at) < 1e-9; k = np.flatnonzero((on & np.roll(on, -1, 1)).ravel()); u, c = np.unique(np.sort(e[k], 1), axis=0, return_counts=True); one = {tuple(x) for x, y in zip(u, c) if y == 1}; k = np.array([i for i in k if tuple(sorted(e[i])) in one and e[i, 0] != e[i, 1]])
    nxt = {}; [nxt.setdefault(e[i, 0], []).append(i) for i in k]; loops = []
    while nxt:
        a = next(iter(nxt)); i = nxt[a].pop(); nxt[a] or nxt.pop(a); l = [i]
        while e[l[-1], 1] in nxt and e[l[-1], 1] != a: b = e[l[-1], 1]; l.append(nxt[b].pop()); nxt[b] or nxt.pop(b)
        loops.append(l)
    size = [np.ptp(m["P"][m["F"].ravel()[l]][:, 1]) for l in loops]; l = np.array(loops[int(np.argmax(size))]); q = m["P"][m["F"].ravel()[l], 1:]; closed = e[l[-1], 1] == e[l[0], 0]; th = np.arctan2(q[:, 1], q[:, 0]); d = np.angle(np.exp(1j * (np.roll(th, -1) - th))); assert closed and abs(abs(d.sum()) - 2 * np.pi) < 1e-6, ("no closed outline round the wood at", at, closed, d.sum())
    back = (d * np.sign(d.sum()) <= 1e-9).sum(); return dict(edge=l, th=th, r=np.hypot(*q.T), way=np.sign(d.sum()), back=int(back), others=len(loops) - 1)


def radius(R, th): o = np.argsort(R["th"]); return np.interp(th, R["th"][o], R["r"][o], period=2 * np.pi)


def points(R, th):
    """the outline's own straight edges at these angles"""
    o = np.argsort(R["th"]); t, r = R["th"][o], R["r"][o]; i = np.searchsorted(t, th, side="right") - 1; a, b = i % len(t), (i + 1) % len(t); A, B = np.c_[r[a] * np.cos(t[a]), r[a] * np.sin(t[a])], np.c_[r[b] * np.cos(t[b]), r[b] * np.sin(t[b])]; d = np.c_[np.cos(th), np.sin(th)]; e = B - A; den = e[:, 0] * d[:, 1] - e[:, 1] * d[:, 0]; u = np.where(np.abs(den) > 1e-12, (A[:, 1] * d[:, 0] - A[:, 0] * d[:, 1]) / np.where(np.abs(den) > 1e-12, den, 1), 0); return A + np.clip(u, 0, 1)[:, None] * e


def lace(m, R, at, th, xy, nor):
    """the outline's edges are split so that it has a point at every angle of th, then every rim point is set onto xy"""
    f = m["F"].copy(); drop = np.zeros(len(f), bool); new = {k: [] for k in "PNU"}; tri, part, n = [], [], len(m["P"]); byf = {}
    for i, a in zip(R["edge"], R["th"]): byf.setdefault(i // 3, []).append(i)
    for t, ed in byf.items():
        poly = []
        for c in range(3):
            i, j = f[t, c], f[t, (c + 1) % 3]; poly.append(i)
            if 3 * t + c in ed:
                a, b = (np.arctan2(m["P"][x, 2], m["P"][x, 1]) for x in (i, j)); d = np.angle(np.exp(1j * (b - a))); g = np.angle(np.exp(1j * (th - a))) * np.sign(d); k = np.flatnonzero((g > 1e-7) & (g < abs(d) - 1e-7)); k = k[np.argsort(g[k])]; A, B = m["P"][i, 1:], m["P"][j, 1:]
                for q in k:
                    v = np.array([np.cos(th[q]), np.sin(th[q])]); e = B - A; u = np.clip((A[1] * v[0] - A[0] * v[1]) / (e[0] * v[1] - e[1] * v[0]), 0, 1); poly.append(n + len(new["P"])); [new[x].append(m[x][i] * (1 - u) + m[x][j] * u) for x in "PNU"]
        if len(poly) > 3:
            drop[t] = True; far = next(c for c in range(3) if 3 * t + c not in ed and True) if len(ed) < 3 else 0
            s = [i for i, x in enumerate(poly) if x == f[t][[c for c in range(3)][([c for c in range(3) if (3 * t + c) in ed][0] + 2) % 3]]][0]; q = poly[s:] + poly[:s]      # fanned from the corner opposite the rim
            for r in range(1, len(q) - 1): tri.append((q[0], q[r], q[r + 1])); part.append(m["part"][t])
    r = {k: np.vstack([m[k], np.array(new[k]).reshape(-1, m[k].shape[1])]) for k in "PNU"}; r["F"] = np.vstack([f[~drop], np.array(tri, int).reshape(-1, 3)]); r["part"] = np.concatenate([m["part"][~drop], np.array(part, int)])
    e = np.stack([r["F"], np.roll(r["F"], -1, 1)], 2).reshape(-1, 2); k = np.flatnonzero(np.abs(r["P"][:, 0] - at) < 1e-9); k = np.intersect1d(k, e); a = np.arctan2(r["P"][k, 2], r["P"][k, 1]); D = np.abs(np.angle(np.exp(1j * (a[:, None] - th)))); i = D.argmin(1); ok = D.min(1) < 2e-6; assert ok.mean() > .95, ok.mean()
    r["P"][k[ok], 1:] = xy[i[ok]]; r["N"][k[ok]] = nor[i[ok]]; return r


def normals(m, R, th): i = m["F"].ravel()[R["edge"]]; o = np.argsort(R["th"]); return np.stack([np.interp(th, R["th"][o], m["N"][i][o][:, c], period=2 * np.pi) for c in range(3)], 1)


def sew(A, B, at):
    """two halves meeting on the plane s = at become one skin"""
    a, b = rim(A, at), rim(B, at); th = np.r_[a["th"], b["th"]]; th = np.sort(th); th = th[np.r_[True, np.diff(th) > 1e-5]]; xy = points(a, th); n = normals(A, a, th) + normals(B, b, th); n /= np.linalg.norm(n, axis=1, keepdims=True)
    return join(lace(A, a, at, th, xy, n), lace(B, b, at, th, xy, n)), (a, b)


def piece(m, c, length, flip, turn, a):
    """a stretch of sound wood, from c on, laid at a: turned round the shaft and, if flip, end for end (a true turn, never a mirror)"""
    p = half(half(m, c, 1), c + length, -1); P, N = p["P"].copy(), p["N"].copy()
    if flip: P[:, 0] = c + length - P[:, 0]; P[:, 2] *= -1; N[:, 0] *= -1; N[:, 2] *= -1
    else: P[:, 0] -= c
    P[:, 0] = np.where(np.abs(P[:, 0]) < 1e-9, 0, np.where(np.abs(P[:, 0] - length) < 1e-9, length, P[:, 0])) + a; t = np.radians(turn); M = np.array([[np.cos(t), np.sin(t)], [-np.sin(t), np.cos(t)]]); P[:, 1:] = P[:, 1:] @ M; N[:, 1:] = N[:, 1:] @ M
    k = np.abs(P[:, 0] - a) < 1e-9; P[k, 0] = a; k = np.abs(P[:, 0] - a - length) < 1e-9; P[k, 0] = a + length; return {**p, "P": P, "N": N}


def fit(p, ends):
    """its thickness runs from one neighbour's outline to the other's; only the small unevenness of its own stays"""
    P = p["P"].copy(); th = np.arctan2(P[:, 2], P[:, 1]); (a, ra), (b, rb) = ends; k = np.clip((P[:, 0] - a) / (b - a), 0, 1); g = [radius(w, th) / radius(rim(p, at), th) for at, w in ends]; g = g[0] * (1 - k) + g[1] * k; P[:, 1:] *= g[:, None]; return {**p, "P": P}, (g.min(), g.max())


def turns(m, c, length, flip, ra, rb):
    """the wood is oval: the two turns, about half a round apart, in which the piece's ovals lie best on its neighbours'"""
    th = np.radians(np.arange(0, 360, 3)); p = piece(m, c, length, flip, 0, 0); own = [radius(rim(p, x), th) for x in (0, length)]; want = [radius(x, th) for x in (ra, rb)]; bad = [sum(np.ptp(np.log(w / np.roll(o, k))) for w, o in zip(want, own)) for k in range(len(th))]; a = int(np.argmin(bad)); far = [k for k in range(len(th)) if min((k - a) % len(th), (a - k) % len(th)) > len(th) / 3]; return a * 3, min(far, key=lambda k: bad[k]) * 3


def parts(m):
    """connected lumps of skin, as a number for each triangle"""
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    F = weld(m["P"])[m["F"]]; n = F.max() + 1; return connected_components(coo_matrix((np.ones(F.size), (F.ravel(), np.roll(F, 1, 1).ravel())), (n, n)))[1][F[:, 0]]


def state(m, lo, hi):
    """open edges, edges with more than two faces, loose lumps and doubled skin between two places along the shaft"""
    w = weld(m["P"]); F = w[m["F"]]; c = m["P"][m["F"]].mean(1); k = (c[:, 0] > lo) & (c[:, 0] < hi); e = np.sort(np.stack([F, np.roll(F, -1, 1)], 2).reshape(-1, 2), 1); u, i, n = np.unique(e, axis=0, return_inverse=True, return_counts=True); n = n[i.ravel()].reshape(-1, 3)[k]; l = parts(m); return dict(faces=int(k.sum()), open_edges=int((n == 1).sum()), crowded_edges=int((n > 2).sum()), lumps=int(len(np.unique(l[k]))), degenerate=int((np.sort(F[k], 1)[:, :2] == np.sort(F[k], 1)[:, 1:]).any(1).sum()), furthest_out=round(float(np.hypot(*c[k][:, 1:].T).max()), 3))


def write(src, out, m, names, o, X, images=None):
    b = open(src, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); B = b[28 + n:]; A, V, D = [], [], bytearray()
    def view(x, target=None): D.extend(b"\0" * (-len(D) % 4)); V.append({"buffer": 0, "byteOffset": len(D), "byteLength": len(x), **({"target": target} if target else {})}); D.extend(x); return len(V) - 1
    def acc(x, kind, comp, target, **more): A.append({"bufferView": view(x.tobytes(), target), "componentType": comp, "count": len(x) if kind != "SCALAR" else x.size, "type": kind, **more}); return len(A) - 1
    for im in j["images"]: v = j["bufferViews"][im["bufferView"]]; im["bufferView"] = view(images[im["name"]] if images else B[v.get("byteOffset", 0):][:v["byteLength"]]); im["mimeType"] = "image/png" if images else im["mimeType"]
    for i, nm in enumerate(names):
        q = pick(m, m["part"] == i); u, first, inv = np.unique(np.c_[np.round(q["P"], 7), np.round(q["N"], 4), np.round(q["U"], 7)], axis=0, return_index=True, return_inverse=True); f = inv.ravel()[q["F"]]; f = f[(f != np.roll(f, 1, 1)).all(1)]; assert len(f) < 20000, (nm, len(f)); p = (o + q["P"][first] @ X.T).astype("<f4"); nn = q["N"][first] @ X.T; nn = (nn / np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-9)).astype("<f4")
        pr = j["meshes"][next(x["mesh"] for x in j["nodes"] if x["name"] == nm)]["primitives"][0]; pr["attributes"] = {"POSITION": acc(p, "VEC3", 5126, 34962, min=p.min(0).tolist(), max=p.max(0).tolist()), "NORMAL": acc(nn, "VEC3", 5126, 34962), "TEXCOORD_0": acc(q["U"][first].astype("<f4"), "VEC2", 5126, 34962)}; pr["indices"] = acc(f.astype("<u4").ravel(), "SCALAR", 5125, 34963)
    D.extend(b"\0" * (-len(D) % 4)); j.update(accessors=A, bufferViews=V, buffers=[{"byteLength": len(D)}]); t = json.dumps(j, separators=(",", ":")).encode(); t += b" " * (-len(t) % 4); open(out, "wb").write(struct.pack("<4sII", b"glTF", 2, 28 + len(t) + len(D)) + struct.pack("<I4s", len(t), b"JSON") + t + struct.pack("<I4s", len(D), b"BIN\0") + bytes(D))


def mend(m, jobs):
    """jobs: (from, to, source from, end for end, degrees or None for the best and next best turn in turn); one after another, always copied from the wood as it was"""
    was, A0, B0 = m, jobs[0][0], jobs[-1][1]; r0, r1 = rim(half(m, A0, -1), A0), rim(half(m, B0, 1), B0); ang = np.radians(np.arange(0, 360, 1)); between = lambda x: dict(th=ang, r=radius(r0, ang) * (B0 - x) / (B0 - A0) + radius(r1, ang) * (x - A0) / (B0 - A0))
    for n, (a, b, c, flip, turn) in enumerate(jobs):
        want = [between(x) for x in (a, b)]; turn = turns(was, c, b - a, flip, *want)[n % 2] if turn is None else turn; p = piece(was, c, b - a, flip, turn, a); l = parts(p); p = pick(p, l == np.bincount(l).argmax()); p["part"][:] = np.bincount(m["part"][np.abs(m["P"][m["F"]][:, :, 0].mean(1) - B0) < .1]).argmax(); p, g = fit(p, ((a, want[0]), (b, want[1])))
        new = p if n == 0 else sew(new, p, a)[0]; print("  %.2f to %.2f: sound wood from %.2f, %s, turned %d degrees; thickness changed by %.3f to %.3f" % (a, b, c, "end for end" if flip else "same way", turn, *g))
    m, x = sew(half(was, A0, -1), new, A0); m, y = sew(m, half(was, B0, 1), B0); print("  rims: steps back %s, other outlines there %s" % ([q["back"] for q in (*x, *y)], [q["others"] for q in (*x, *y)]))
    return m


def map_wood(m, lo, hi, step=.02, r=(.045, .106)):
    """place by place: is the wood sound there? One closed outline of the right size and nothing else near it"""
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    P, F, w = m["P"], m["F"], weld(m["P"]); at = np.arange(lo, hi, step) + 1.3e-5; ok = []
    for t in at:
        h = P[F][:, :, 0] - t; k = np.flatnonzero((h.min(1) < 0) & (h.max(1) > 0)); G = []; A = []
        for f, g in zip(F[k], h[k]):
            e = [(tuple(sorted((w[f[i]], w[f[j]]))), P[f[i], 1:] + (P[f[j], 1:] - P[f[i], 1:]) * g[i] / (g[i] - g[j])) for i, j in ((0, 1), (1, 2), (2, 0)) if g[i] * g[j] < 0]
            if len(e) == 2: G.append((e[0][0], e[1][0])); A.append((e[0][1], e[1][1]))
        n = {}; ids = np.array([[n.setdefault(a, len(n)) for a in g] for g in G]).reshape(-1, 2); deg = np.bincount(ids.ravel(), minlength=len(n)); l = connected_components(coo_matrix((np.ones(len(ids)), ids.T), (len(n), len(n))))[0] if len(n) else 0; q = np.array(A).reshape(-1, 2); R = np.hypot(*q.T) if len(q) else np.zeros(1); ok.append(l == 1 and (deg == 2).all() and R.min() > r[0] and R.max() < r[1])
    return at, np.array(ok)


def plan(at, ok, room=.05):
    """the one torn stretch, and which sound wood goes where: in two pieces, so that neither lies beside its own copy"""
    bad = np.flatnonzero(~ok); a, b = at[bad[0]] - room, at[bad[-1]] + room; far = at[-1]; n = 1 if (b - a) < (far - b - .1) / 2 else 2; L = (b - a) / n; top = far - .03 - L; low = b + .06; assert top > low, ("not enough sound wood", a, b, far)
    return [(a, b, top, True, None)] if n == 1 else [(a, a + L, low, True, None), (a + L, b, at[0] + .03 if a - at[0] > L + .1 else top, True, None)]      # wood from beyond the tear goes to the collar side and the other way round


def main(ph, src, out, line, lo, hi):
    """line: middle line of the straight shaft, butt first; lo, hi: the open wood between collar and butt cap"""
    L = np.array(line); u = L[0] - L[-1]; u /= np.linalg.norm(u); e = np.cross(u, [0, 1, 0]); e /= np.linalg.norm(e); X = np.c_[u, e, np.cross(u, e)]; o = L[-1]; m, names = load(src, o, X); at, ok = map_wood(m, lo, hi); print("form", ph, "sound:", "".join(".#"[int(x)] for x in ok), "from %.2f to %.2f" % (at[0], at[-1]))
    l = parts(m); main_ = np.bincount(l).argmax(); c = m["P"][m["F"]].mean(1)[:, 0]; stray = [x for x in np.unique(l) if x != main_ and c[l == x].min() > lo and c[l == x].max() < hi and np.hypot(*(m["P"][m["F"][l == x]].mean(1)[:, 1:].T)).min() > .1]; k = ~np.isin(l, stray); print("  loose scraps off the wood taken away:", [(int((l == x).sum()), round(float(c[l == x].mean()), 2)) for x in stray]); before = state(m, lo, hi)
    m0 = m; m = pick(m, k); at, ok = map_wood(m, lo, hi); jobs = plan(at, ok); print("  jobs", [(round(float(a), 3), round(float(b), 3), round(float(s), 3), f, t) for a, b, s, f, t in jobs]); m = mend(m, jobs); after = state(m, lo, hi); at, ok = map_wood(m, lo, hi); print("  before", before, "\n  after ", after, "\n  sound now: %d of %d slices" % (ok.sum(), len(ok)))
    far = lambda q: q["P"][[q["P"][:, 0].argmin(), q["P"][:, 0].argmax()]]; assert np.abs(far(m0) - far(m)).max() < 1e-9, "an end has moved"; cuts = [jobs[0][0]] + [j[1] for j in jobs]; import shaft_paint; m, images = shaft_paint.paint(m, src, cuts); write(src, out, m, names, o, X, images); m2, _ = load(out, o, X); print("  written again and read:", state(m2, lo, hi), [int((m2["part"] == i).sum()) for i in range(len(names))])
    assert after["open_edges"] == after["crowded_edges"] == 0 and ok.all(), "not closed"


if __name__ == "__main__" and len(sys.argv) > 1:      # python splice.py PHASE STRAIGHT.glb OUT.glb LO HI (the straightener's .json lies beside STRAIGHT.glb)
    main(int(sys.argv[1]), sys.argv[2], sys.argv[3], json.load(open(sys.argv[2][:-4] + ".json"))["line"], float(sys.argv[4]), float(sys.argv[5]))
elif __name__ == "__main__":      # a made-up shaft with a hole: one closed skin must come out
    a, b = np.meshgrid(np.linspace(0, 3, 121), np.arange(40) * 2 * np.pi / 40, indexing="ij"); r = .08 + .003 * np.sin(9 * a + b); P = np.c_[a.ravel(), (1.2 * r * np.cos(b)).ravel(), (r * np.sin(b)).ravel()]; N = np.c_[0 * a.ravel(), np.cos(b).ravel(), np.sin(b).ravel()]; i, j = np.meshgrid(np.arange(120), np.arange(40), indexing="ij"); i, j = i.ravel(), j.ravel(); q = lambda i, j: i * 40 + j % 40; F = np.vstack([np.c_[q(i, j), q(i + 1, j), q(i + 1, j + 1)], np.c_[q(i, j), q(i + 1, j + 1), q(i, j + 1)]]); c = P[F].mean(1); F = F[~((abs(c[:, 0] - 1) < .12) & (c[:, 1] > 0))]
    m = dict(P=P, N=N, U=P[:, :2], F=F, part=np.zeros(len(F), int)); s0 = state(m, .3, 2.7); s = state(mend(m, [(.803, 1.0, 2.013, True, None), (1.0, 1.207, 2.413, True, None)]), .3, 2.7); print(s0, s); at, ok = map_wood(m, .1, 2.9); print(plan(at, ok)); assert s0["open_edges"] > 20 and s["open_edges"] == s["crowded_edges"] == s["degenerate"] == 0 and s["lumps"] == 1
