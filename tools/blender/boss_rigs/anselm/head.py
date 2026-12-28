"""Anselm's first form gets the head of his painting: the modelled head (light_n.npz from bake.py: P, N, F, C in its own space, its colour and normal picture) takes the place of the old Shen1_Head and Shen1_Beard.
python head.py BODY.npz HEADDIR OUT.npz PICDIR [NAME=VALUE ...]     BODY.npz = body_done.npz; the joints of the old body keep number and name, the five of the face come after them, as in face.py."""
import sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from scipy.spatial import cKDTree
from scipy.sparse import coo_matrix, diags
HERE = Path(__file__).resolve().parent; sys.path[:0] = [str(HERE)]
import face, head_hair, head_locks
from face import LIDS_JAW, MID, HINGE, u, ramp, slice_, split, sides, chain, add, normals, hold_of_jaw, pocket, facing, TILT
EYE_RAW, EYE_Y, SIZE, DEPTH, X0 = .172, 2.055, .90, -.135, .171      # height of the eyes in its own space and on him, its size, where its z = 0 goes, its own middle
LIP_HALF = .070
SHARE = .90                                  # the head's own picture takes this share of the sheet, the strip beside it eye, lids, mouth, teeth
STRIP = dict(Eye=(1856, 10, 180, 180), UpperLid=(1856, 210, 180, 120), LowerLid=(1856, 350, 180, 100), Mouth=(1856, 470, 180, 100), Teeth=(1856, 590, 180, 100), Hair=(1856, 710, 180, 1000), Cream=(1856, 1724, 180, 140), Navy=(1856, 1878, 180, 140))
TALL = 1.055                                 # laid over his painting at the same angle the modelled head is that much too short, from the hairline to the lips
place = lambda X: np.c_[MID - (X[:, 0] - X0) * SIZE, EYE_Y + (X[:, 1] - EYE_RAW) * SIZE * TALL, DEPTH - X[:, 2] * SIZE]
turn = lambda N: N * (-1, 1, -1)
def area(k, w): x, y, a, b = STRIP[k]; return (np.array((x, y)) + np.clip(w, .02, .98) * (a, b)) / 2048


def near_edges(F, n): e = sides(F); return coo_matrix((np.ones(2 * len(e)), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), (n, n)).tocsr()
def even(A, V, turns, hold=0.):
    """values spread along the mesh"""
    D = diags(1 / np.maximum(np.asarray(A.sum(1)).ravel(), 1)); V0 = V
    for _ in range(turns): V = (D @ (A @ V)) * (1 - hold) + V0 * hold
    return V


def flatten(P, F, C, k):
    """the marked points become a skin stretched between the ones round them; pieces that hang on nothing else go"""
    from scipy.sparse import identity
    from scipy.sparse.linalg import spsolve
    from scipy.sparse.csgraph import connected_components
    A = near_edges(F, len(P)); i = np.flatnonzero(k); o = np.flatnonzero(~k); _, part = connected_components(A[i][:, i], directed=False); tied = np.zeros(part.max() + 1, bool); tied[part[np.asarray(A[i][:, o].sum(1)).ravel() > 0]] = True; lost = np.zeros(len(P), bool); lost[i[~tied[part]]] = True; ok = ~lost[F].any(1); F, C = F[ok], C[ok]; i = i[tied[part]]; L = (diags(np.asarray(A.sum(1)).ravel()) - A).tocsr(); P = P.copy(); P[i] = spsolve((L[i][:, i] + identity(len(i)) * 1e-9).tocsc(), -(L[i][:, o] @ P[o])); print("torn hair: %d points pressed flat, %d in loose pieces gone" % (len(i), lost.sum())); return P, F, C


def close(P, F, C, most=.30):
    """small holes, through which one sees the beads behind his neck, get closed; the wide cut edges stay"""
    e = np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]); owner = np.tile(np.arange(len(F)), 3); _, back, n = np.unique(np.sort(e, 1), axis=0, return_inverse=True, return_counts=True); k = n[back.ravel()] == 1; go = {}
    for (a, b), t in zip(e[k], owner[k]): go.setdefault(b, []).append((a, t))
    seen, new, at, uv = set(), [], [], []
    for first in list(go):
        ring, tri, j = [], [], first
        while j in go and len(go[j]) == 1 and j not in seen: seen.add(j); ring.append(j); a, t = go[j][0]; tri.append(t); j = a
        if len(ring) < 3 or j != first: continue
        X = P[ring]
        if np.linalg.norm(X - np.roll(X, -1, 0), axis=1).sum() > most: continue
        c = len(P) + len(new); new.append(X.mean(0)); at += [(ring[i], ring[(i + 1) % len(ring)], c) for i in range(len(ring))]; uv += [np.repeat(C[t].mean(0)[None], 3, 0) for t in tri]
    print("holes closed: %d with %d triangles" % (len(new), len(at))); return (np.vstack([P, new]), np.vstack([F, at]), np.concatenate([C, uv])) if new else (P, F, C)


def no_scraps(P, F, C, least=400):
    """what the cuts left floating beside his hair goes; the pin and clasp above stay"""
    from scipy.sparse.csgraph import connected_components
    _, part = connected_components(near_edges(F, len(P)), directed=False); n = np.bincount(part[F[:, 0]], minlength=part.max() + 1); go = (n[part[F[:, 0]]] < least) & (P[F].mean(1)[:, 1] < 2.25); print("floating scraps: %d triangles in %d pieces gone" % (go.sum(), len(np.unique(part[F[go, 0]])))); return P, F[~go], C[~go]


def other_cheek(P, F, C, hair):
    """under his left side lock the maker left no wall between jaw and neck, one looked into the head: the right one, mirrored, stands behind it, sunk under what is there"""
    s, y, z = P[:, 0] - MID, P[:, 1], P[:, 2]; k = ~hair & (s > .13) & (s < .34) & (y > 1.56) & (y < 1.99) & (z > -.42) & (z < .0); t = k[F].all(1); q = P[F[t]]; n = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]); mid = q.mean(1); out = np.sign(((mid - (MID, 1.78, -.17)) * n).sum(1)) > 0; g = F[np.flatnonzero(t)[out]]
    ids, T = np.unique(g, return_inverse=True); T = T.reshape(-1, 3)[:, ::-1]; X = P[ids].copy(); X[:, 0] = 2 * MID - X[:, 0]; c = C[np.flatnonzero(t)[out]][:, ::-1]; A = near_edges(T, len(X))
    left = np.flatnonzero((s < 0) & (y > 1.45) & (y < 2.06)); fl = F[np.isin(F, left).all(1)]; m = P[fl].mean(1); nl = u(np.cross(P[fl[:, 1]] - P[fl[:, 0]], P[fl[:, 2]] - P[fl[:, 0]])); outer = ((m - (MID, 1.78, -.17)) * nl).sum(1) > 0; d, i = cKDTree(m[outer]).query(X); way = nl[outer][i]; high = ((X - m[outer][i]) * way).sum(1); push = np.where((d < .09) & (high > -.016), -.016 - high, 0.)[:, None] * way
    move = push.copy()
    for _ in range(30): move = even(A, move, 1); move = np.where(np.abs(push).sum(1, keepdims=True) > 0, push, move)
    X2 = X + move; d, i = cKDTree(m[outer]).query(X2); out_ = (d < .04) & (((X2 - m[outer][i]) * nl[outer][i]).sum(1) > -.004); mid2 = X2[T].mean(1); keep_ = ~out_[T].any(1) & ~((mid2[:, 1] < 1.87) & (mid2[:, 2] > -.32)); T, c = T[keep_], c[keep_]      # what still comes through goes, and the crumpled edge under the ear, where the neck column closes the view
    from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
    at = np.unique(X2.round(5), axis=0, return_inverse=True)[1].reshape(-1)[T]; lab = connected_components(coo_matrix((np.ones(2 * len(T)), (np.r_[at[:, 0], at[:, 1]], np.r_[at[:, 1], at[:, 2]])), shape=(len(X2),) * 2), directed=False)[1][at[:, 0]]; big = np.bincount(lab)[lab] > 300; print("left jaw: %d loose shreds dropped" % (~big).sum()); T, c = T[big], c[big]
    print("left jaw: %d triangles mirrored behind it, pressed in by at most %.3f" % (len(T), np.linalg.norm(move, axis=1).max())); return X + move, T, c


def neck_line(P, F, C):
    """under his left jaw the neck ended over the collar in torn teeth: it ends in one clean line along the cloth, what hung below is gone"""
    x, y, z = P[:, 0] - MID, P[:, 1], P[:, 2] + .17; a = np.degrees(np.abs(np.arctan2(x, -z))); line = rim(a)[0] + .07; here = (x < -.135) & (a > 18) & (a < 110) & (y > 1.30); low = here & (y < line); t = low[F]; gone = t.all(1); part = t.any(1) & ~gone; P = P.copy(); m = np.unique(F[part][t[part]]); lift = line[m] - y[m]
    far = lift > .05; P[m[~far], 1] = line[m[~far]]; bad = np.zeros(len(P), bool); bad[m[far]] = True; gone |= bad[F].any(1); print("neck: %d triangles below the line are gone, %d points lie on it" % (gone.sum(), (~far).sum())); return P, F[~gone], C[~gone]


def column(P, F, C, hair, n=48, high=14):
    """the neck itself: a plain column of skin inside the collar, so that no gap between jaw, beard and cloth looks into an empty head"""
    a = np.arange(n) * 2 * np.pi / n; far = np.degrees(np.minimum(a, 2 * np.pi - a)); r = rim(far)[1] - np.interp(far, (0, 60, 180), (.070, .050, .045)); y = np.linspace(1.30, 2.00, high); up = ramp(y, 1.62, 1.78)[:, None]; r = r * (1 - up) + np.interp(far, (0, 35, 60, 90, 180), (.13, .14, .165, .165, .15)) * up      # above the collar slimmer in front: mouth and eyes lie there
    X = np.stack([MID + r * np.sin(a), np.outer(y, np.ones(n)), -.17 - r * np.cos(a)], -1).reshape(-1, 3); at = lambda i, j: i * n + j % n
    m = P[F].mean(1); N = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]); N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-12); o = ((m - (MID, 0, -.17)) * N * (1, 0, 1)).sum(1) > 0; tree = cKDTree(m[o])
    for _ in range(12):      # nothing of it may come through the skin
        d, i = tree.query(X); bad = (d < .05) & (((X - m[o][i]) * N[o][i]).sum(1) > -.010)
        X[bad, 0] += (MID - X[bad, 0]) * .06; X[bad, 2] += (-.17 - X[bad, 2]) * .06
    T = np.array([f for i in range(high - 1) for j in range(n) for f in ((at(i, j), at(i + 1, j), at(i, j + 1)), (at(i, j + 1), at(i + 1, j), at(i + 1, j + 1)))]); m = X[T].mean(1); out = ((np.cross(X[T[:, 1]] - X[T[:, 0]], X[T[:, 2]] - X[T[:, 0]]) * (m - (MID, 0, -.17))) * (1, 0, 1)).sum(1); T = T if out.mean() > 0 else T[:, ::-1]
    q = P[F].mean(1); good = np.flatnonzero(~hair[F].any(1) & (np.abs(q[:, 0] - MID) > .12) & (q[:, 1] > 1.62) & (q[:, 1] < 1.90) & (q[:, 2] > -.36)); return X, T, C[good][cKDTree(q[good]).query(m)[1]]


def smooth_hem(P, F, C, on, colour, turns=40):
    """where gold and cloth meet the border ran along single triangles like saw teeth: the points on it are drawn to a line, the ones beside it follow"""
    from scipy.sparse.csgraph import connected_components
    t = np.flatnonzero(on); C = C.copy(); w = np.unique(np.round(P, 5), axis=0, return_inverse=True)[1].ravel(); G = w[F[t]]; n = w.max() + 1; first = np.zeros(n, int); first[w] = np.arange(len(P)); look = lambda: (lambda c: (lambda v: v[:, 0] > v[:, 2] + 25)(colour[(c[:, 1] * 2047).astype(int), (c[:, 0] * 2047).astype(int)].astype(float)))(C[t].mean(1) % 1); gold = look()
    e = np.sort(np.concatenate([G[:, [0, 1]], G[:, [1, 2]], G[:, [2, 0]]]), 1); own = np.tile(np.arange(len(G)), 3); o = np.lexsort((e[:, 1], e[:, 0])); e, own = e[o], own[o]; same = np.flatnonzero((e[1:] == e[:-1]).all(1)); a, b = own[same], own[same + 1]
    link = gold[a] == gold[b]; _, part = connected_components(coo_matrix((np.ones(link.sum()), (a[link], b[link])), (len(G), len(G))), directed=False); few = np.bincount(part)[part] < 12; q = P[F[t]].mean(1)
    for g in (True, False): bad = np.flatnonzero(few & (gold == g)); good = np.flatnonzero(~few & (gold != g)); C[t[bad]] = C[t[good]][cKDTree(q[good]).query(q[bad])[1]].mean(1, keepdims=True)
    gold = look(); rim = e[same][gold[a] != gold[b]]; B = coo_matrix((np.ones(2 * len(rim)), (np.r_[rim[:, 0], rim[:, 1]], np.r_[rim[:, 1], rim[:, 0]])), (n, n)).tocsr(); B.data[:] = 1; onrim = np.asarray(B.sum(1)).ravel() >= 2
    whole = np.bincount(w[F].ravel(), minlength=n) == np.bincount(G.ravel(), minlength=n); allE = np.unique(e, axis=0); A = coo_matrix((np.ones(2 * len(allE)), (np.r_[allE[:, 0], allE[:, 1]], np.r_[allE[:, 1], allE[:, 0]])), (n, n)).tocsr(); used = np.bincount(e[same].ravel(), minlength=n) * 1.; edge = np.zeros(n, bool); single = np.ones(len(e), bool); single[same] = single[same + 1] = False; edge[e[single].ravel()] = True
    free = whole & ~edge; near = np.asarray((A @ (A @ onrim.astype(float)))).ravel() > 0; X = P[first].copy(); X0 = X.copy(); mean = lambda M, Y: (M @ Y) / np.maximum(np.asarray(M.sum(1)).ravel(), 1)[:, None]
    for _ in range(turns): X = np.where((onrim & free)[:, None], mean(B, X) * .5 + X * .5, np.where((near & free & ~onrim)[:, None], mean(A, X), X))
    old = np.cross(X0[G[:, 1]] - X0[G[:, 0]], X0[G[:, 2]] - X0[G[:, 0]])
    for _ in range(12):      # a triangle that would turn over: its corners go half way back
        new = np.cross(X[G[:, 1]] - X[G[:, 0]], X[G[:, 2]] - X[G[:, 0]]); bad = (new * old).sum(1) < 0
        if not bad.any(): break
        j = np.unique(G[bad]); X[j] = (X[j] + X0[j]) / 2
    P = P.copy(); hit = np.zeros(n, bool); hit[G.ravel()] = True; P[hit[w]] = X[w[hit[w]]]; print("hem: %d single flecks recoloured, %d points drawn to a line, by at most %.3f, %d triangles still turned" % (few.sum(), (onrim & free).sum(), np.linalg.norm(X - X0, axis=1).max(), bad.sum())); return P, C


def one_colour(P, F, C, on, colour, near=16):
    """single triangles of the robe that wear the colour of another cloth (blue teeth in the gold hem, pale ones in the dark cloth) take that of the ones round them"""
    t = np.flatnonzero(on); q = P[F[t]].mean(1); c = C[t].mean(1) % 1; v = colour[(c[:, 1] * 2047).astype(int), (c[:, 0] * 2047).astype(int)].astype(float); gold = v[:, 0] > v[:, 2] + 25; tree = cKDTree(q); i = tree.query(q, k=near)[1]; share = gold[i].mean(1); lum = v.mean(1); mid = np.array([np.median(lum[j][gold[j] == g]) if (gold[j] == g).any() else l for j, g, l in zip(i, gold, lum)]); pale = (v[:, 2] > v[:, 0] + 4) & (lum > 95); odd = pale | (~gold & (share > .50)) | (gold & (share < .42)) | (~gold & (lum > 1.7 * mid)); print("pale blue flecks: %d" % pale.sum()); want = np.where(pale | (~gold & (share > .50)), True, np.where(gold & (share < .42), False, gold)); C = C.copy()
    for g in (True, False): good = np.flatnonzero(~odd & (gold == g)); bad = np.flatnonzero(odd & (want == g)); C[t[bad]] = C[t[good]][cKDTree(q[good]).query(q[bad])[1]].mean(1, keepdims=True)
    print("robe at the collar: %d of %d triangles recoloured" % (odd.sum(), len(t))); return C


BEAD = (974, 303, 124)       # x, y, size: the free square of the body's picture that holds one painted bead (colours.py paints it)


def bead_places(P, F, C, on, balls):
    """every bead shows the same painted half ball, front and back alike, each turned its own way; before, a triangle showed one pixel and the beads looked cut"""
    t = np.flatnonzero(on); q = P[F[t]]; near = cKDTree(balls).query(q.mean(1))[1]; C = C.copy(); rng = np.random.default_rng(17)
    for i, c in enumerate(balls):
        k = near == i; a, _ = np.linalg.qr(rng.normal(size=(3, 3))); d = u(q[k] - c) @ a; s = np.where(d.mean(1)[:, 2] < 0, -1., 1.)[:, None]; z = d[..., 2] * s; r = np.sqrt(np.maximum(1 - z, 0)) / np.maximum(np.hypot(d[..., 0], d[..., 1]), 1e-9); x, y, n = BEAD; C[t[k]] = (np.array((x, y)) + n / 2 + np.stack([d[..., 0] * r, d[..., 1] * r], -1) * n / 2 * .84) / 2048
    return C


def rim(far):
    """the upper edge of his collar, going round from the front (0) to the nape (180): height, distance from the middle of the neck"""
    return np.interp(far, (20, 40, 60, 90, 120, 180), (1.44, 1.56, 1.655, 1.715, 1.725, 1.73)), np.interp(far, (20, 40, 60, 90, 120, 180), (.262, .250, .228, .208, .205, .210))


def keep(P, N, hair):
    """what stays of the modelled head: not its cut base behind neck and beard, not the end of its loose hair, which his own long hair takes over"""
    x, y, z = (P - (MID, 0, 0)).T; ax, y1, z1, y2, z2 = 0, 1.735, .02, 1.05, -.575; w = u(np.array((y2 - y1, -(z2 - z1)))); behind = (y - y1) * w[1] + (z - z1) * w[0]      # the base is a plate from his nape down to the beard's tip
    n = np.array((0, w[1], w[0])); s = np.sign(n[2]) or 1; behind, back = behind * s, N @ n * s; half = np.interp(y, (1.05, 1.2, 1.4, 1.6, 1.75), (.05, .10, .15, .19, .24)); plate = (y < 1.74) & (behind > -.035) & (back > .55); wide = (y < 1.60) & (np.abs(x) > half) & (z > -.52)
    a = np.arctan2(x, z); jag = .035 * np.sin(a * 23) + .03 * np.sin(a * 41 + 1) + .02 * np.sin(a * 77 + 2)      # it ends in tufts, not in a line
    edge, wide_ = rim(np.degrees(np.abs(np.arctan2(x, -(P[:, 2] + .17))))); shoulder = ~hair & (y < edge + .03) & (np.hypot(x, P[:, 2] + .17) > wide_ + np.where(y < edge, -.002, .02)) & (np.abs(np.arctan2(x, -(P[:, 2] + .17))) > .7); loose = hair & (z > -.30) & ((y < 1.72 + jag) | ((np.abs(x) > .36) & (y < 1.90 + jag)))
    return ~(wide | loose | shoulder | (plate & ((y > 1.62) | (np.abs(x) > half * .8))))


def hold(P, body, al, beard):
    """each point is held as the old head's, beard's or hair's points beside it were"""
    F, who, W = body["F"], body["who"].astype(str), body["W"]; out = np.zeros((len(P), len(al)))
    for mine, names in ((beard, ["Shen1_Beard"]), (~beard, ["Shen1_Head"] + ["Shen1_HairBack_%d" % i for i in range(1, 5)])):
        ids = np.unique(F[np.isin(who, names)]); d, i = cKDTree(body["P"][ids]).query(P[mine], k=24); k = 1 / (d + .01) ** 2; k /= k.sum(1, keepdims=True); out[mine, :W.shape[1]] = np.einsum("nk,nkj->nj", k, W[ids][i])
    return out


def four(W): lost = np.argsort(-W, 1)[:, 4:]; W = W.copy(); np.put_along_axis(W, lost, 0, 1); return W / W.sum(1, keepdims=True)


def ball_of(P, side):
    """the same ball for both eyes, its front as deep as the modelled one; it is modelled flatter than a ball, so a fit through its points gives two unlike eyes"""
    x = MID + (1 if side == "Right" else -1) * EYE_X; near = P[(np.abs(P[:, 0] - x) < .024) & (np.abs(P[:, 1] - BALL_Y) < .007) & (P[:, 2] < -.42)]; d = near[:, :2] - (x, BALL_Y); z = near[:, 2] + np.sqrt(BALL ** 2 - (d ** 2).sum(1)); return np.array((x, BALL_Y, np.percentile(z, BACK))), BALL, near


def crease(P):
    """the line between his lips: at every place sideways the deepest point"""
    xs = np.linspace(-LIP_HALF, LIP_HALF, 29); ys = []
    for x in xs: q = P[(np.abs(P[:, 0] - MID - x) < .006) & (np.abs(P[:, 1] - LIP_Y) < .014) & (P[:, 2] < -.44)]; ys.append(np.average(q[:, 1], weights=np.exp((q[:, 2] - q[:, 2].max()) / .0012)) if len(q) else np.nan)
    ys = np.array(ys); ok = np.isfinite(ys); k = np.polyfit(xs[ok], ys[ok], 4, w=np.exp(-(xs[ok] / .06) ** 2)); return lambda X: np.polyval(k, np.clip(X - MID, -LIP_HALF, LIP_HALF))


def part_lips(m, line):
    q = m["P"][m["F"]].mean(1); t = np.flatnonzero((np.abs(q[:, 0] - MID) < LIP_HALF) & (np.abs(q[:, 1] - line(q[:, 0])) < .02) & (q[:, 2] < -.43)); m, val = slice_(m, t, lambda X: X[:, 1] - line(X[:, 0])); P, F = m["P"], m["F"]
    c = P[F].mean(1); near = np.flatnonzero((np.abs(c[:, 0] - MID) < LIP_HALF + .02) & (np.abs(c[:, 1] - LIP_Y) < .05) & (c[:, 2] < -.42)); z = np.abs(val) < 1e-9; E = sides(F[near]); E = E[z[E].all(1)]; path = chain(E, P); up = val[F[near]].sum(1) > 0; print("  lips: %d points from %s to %s" % (len(path), P[path[0]].round(3), P[path[-1]].round(3))); inner = path[1:-1]; n0 = len(P); twin = np.arange(n0); twin[inner] = n0 + np.arange(len(inner)); G = F.copy(); below = near[~up]; touch = np.isin(G[below], inner).any(1)
    G[below[touch]] = twin[G[below[touch]]]; return {**m, "F": G, **{k: np.vstack([m[k], m[k][inner]]) for k in ("P", "N", "W")}}, np.array(path), twin[path]


def fine(m, at, r, most, turns=3):
    for _ in range(turns):
        P = m["P"]; c = P[m["F"]].mean(1); t = np.linalg.norm((c - at) / r, axis=1) < 1; E = sides(m["F"][t]); a, b = P[E[:, 0]], P[E[:, 1]]; k = np.linalg.norm(a - b, axis=1) > most * 1.4
        if not k.any(): break
        m = split(m, E[k], np.full(k.sum(), .5))
    return m


def lids_and_ball(m, side, c, R, al):
    """a ball just in front of the modelled one, so that it can show an own picture and no gap can open; two lids that lie hidden under the modelled ones and come out to shut the eye"""
    face.R = R; sk = np.zeros(len(al)); sk[al.index("Skull")] = 1; X, G = face.ball(c); m = add(m, c + (X - c) * (1 + .0007 / R), G, np.zeros((len(G), 3, 2)), np.tile(sk, (len(X), 1)), "Shen1_Eye"); t = np.radians(TILT_) * (1 if side == "Right" else -1)
    for lid, edge, s in (("UpperLid", UP, 1), ("LowerLid", LOW, -1)): Q, G = face.shell(c, edge, s); Q = (Q - c) @ face.turned(t).T + c; w = np.zeros((len(Q), len(al))); w[:, al.index(side + lid)] = 1; m = add(m, Q, G, np.zeros((len(G), 3, 2)), w, "Shen1_%s%s" % (side, lid))
    return m


def almond(X, c, side):
    """how far inside the opening between his lids a point lies (negative: outside), and its height over the opening's middle"""
    d = X - c; t = np.radians(TILT_) * (1 if side == "Right" else -1); x, y = d[..., 0] * np.cos(t) + d[..., 1] * np.sin(t), d[..., 1] * np.cos(t) - d[..., 0] * np.sin(t) + DOWN; k = 1 - (np.abs(x) / WIDE) ** 2.2; return np.where(d[..., 2] < 0, np.minimum(TOP * k - y, BOTTOM * k + y), -1.), y


def open_lids(m, side, c, R):
    """the modelled lids lie unevenly on the ball: the opening is cut along one clean line, its rim lies on the ball, a heavier one above, and the modelled ball sinks behind the new one"""
    m = fine(m, c + (0, 0, -R), np.array((.062, .036, .05)), .0032); q = m["P"][m["F"]].mean(1); t = np.flatnonzero(np.linalg.norm((q - c - (0, 0, -R)) / (.062, .036, .05), axis=1) < 1); m, f = slice_(m, t, lambda X: almond(X, c, side)[0], .25); P = m["P"].copy(); near = np.linalg.norm((P - c - (0, 0, -R)) / (.07, .045, .06), axis=1) < 1; g, y = almond(P, c, side); f = np.where(np.abs(f) < 1e-9, 0, g); d = P - c; r = np.linalg.norm(d, axis=1); want = R + np.where(y > 0, .0062, .0042); new = np.where(f > 0, np.minimum(r, R - .006), r + np.maximum(want - r, 0) * ramp(-f, .024, .008)); P[near] = (c + d * (new / np.maximum(r, 1e-9))[:, None])[near]
    print("  %s lids: rim of %d points, skin raised by at most %.4f" % (side, (near & (f == 0)).sum(), np.max((new - r)[near]))); return {**m, "P": P}


def collar(m, old, al):
    """the standing collar of his under-robe and the robe's own round it; they hide where head and body meet"""
    a = np.radians(np.linspace(26, 334, 57)); far = np.degrees(np.minimum(a, 2 * np.pi - a)); tree = cKDTree(old["P"][np.unique(old["F"][old["who"] == "Shen1_UpperTorso"])]); ids = np.unique(old["F"][old["who"] == "Shen1_UpperTorso"])
    for name, drop, out in (("Cream", 0., 0.), ("Navy", .045, .024)):
        top, r = rim(far); top, r = top - drop, r + out; rows = [(r + .030, top - .17), (r + .012, top - .08), (r + .003, top - .012), (r - .001, top), (r - .008, top + .002), (r - .012, top - .006), (r - .010, top - .10)]      # outside from below, over the edge, inside down again
        wave = .0035 * np.sin(a * 5 + (2 if drop else 0)) + .002 * np.sin(a * 11); X = np.array([np.stack([MID + (s + wave) * np.sin(a), y + wave * .8, -.17 - (s + wave) * np.cos(a)], -1) for s, y in rows]); n, k = X.shape[:2]; at = lambda i, j: i * k + j; F = np.array([f for i in range(n - 1) for j in range(k - 1) for f in ((at(i, j), at(i, j + 1), at(i + 1, j)), (at(i, j + 1), at(i + 1, j + 1), at(i + 1, j)))]); X = X.reshape(-1, 3); mid = np.array((MID, 0, -.17)); q = X[F]; nn = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]); first = F[:, 0] < k; F = F[:, ::-1] if ((nn * (q.mean(1) - mid) * (1, 0, 1)).sum(1)[first]).mean() < 0 else F
        uv = np.stack([np.tile(np.linspace(0, 1, k), n), np.repeat(np.linspace(1, 0, n), k)], -1); W = np.zeros((len(X), len(al))); d, i = tree.query(X, k=6); w = 1 / (d + .02) ** 2; w /= w.sum(1, keepdims=True); W[:, :old["W"].shape[1]] = np.einsum("nk,nkj->nj", w, old["W"][ids[i]]); m = add(m, X, F, area(name, uv)[F], four(W), "Shen1_Collar" + name)
    return m


EYE_X, BALL_Y, BALL, BACK, LIP_Y, TILT_, UP, LOW = .0975, 2.066, .052, 45., 1.828, 5., 3., -16.
WIDE, TOP, BOTTOM, DOWN = .040, .0135, .0108, .0060      # the opening between his lids: half its width, above and below its middle, the middle below the ball's
if __name__ == "__main__":
    body, D, out, pics = sys.argv[1:5]; globals().update({k: float(x) for k, x in (a.split("=") for a in sys.argv[5:])}); b = np.load(body); old = {k: b[k] for k in ("P", "N", "W", "F", "C", "who", "fresh")}; al = [str(x) for x in b["names"]] + [str(x) for x in b["order"]] + LIDS_JAW
    h = np.load(D + "/light_n.npz"); P, N, F, C = place(h["P"]), turn(h["N"]), h["F"], h["C"].astype(float); col = np.asarray(Image.open(D + "/pic1.png")).astype(float); px = lambda c: col[np.clip((c[..., 1] * 2048).astype(int), 0, 2047), np.clip((c[..., 0] * 2048).astype(int), 0, 2047)]; tone = np.zeros((len(P), 3)); many = np.zeros(len(P)); [(np.add.at(tone, F[:, i], px(C[:, i])), np.add.at(many, F[:, i], 1)) for i in range(3)]; tone /= many[:, None]; tone = even(near_edges(F, len(P)), tone, 2); hair = (tone.max(1) - tone.min(1)) / np.maximum(tone.max(1), 1) < .20
    ok = keep(P, N, hair); F, C = F[ok[F].all(1)], C[ok[F].all(1)]
    # small loose scraps go
    from scipy.sparse.csgraph import connected_components
    _, part = connected_components(near_edges(F, len(P)), directed=False); size = np.bincount(part[F[:, 0]], minlength=part.max() + 1); good = size[part[F[:, 0]]] > 150; print("cut: %d of %d triangles stay, %d scraps" % (good.sum(), len(h["F"]), (~good).sum())); F, C = F[good], C[good]; ids, T = np.unique(F, return_inverse=True); P, N, hair, F = P[ids], N[ids], hair[ids], T.reshape(-1, 3); A = near_edges(F, len(P))
    # locks do not go through the beads
    beads = b["beads"][:, :3, 3]; ring = np.isin(old["who"], ["Shen1_Necklace", "Shen1_Beads"]); X = old["P"][np.unique(old["F"][ring])]; rad = np.array([np.percentile(np.linalg.norm(X[np.linalg.norm(X - c, axis=1) < .14] - c, axis=1), 60) for c in beads]); move = np.zeros_like(P)
    for _ in range(12):
        Q = P + move; push = np.zeros_like(P)
        for c, r in zip(beads, rad): d = Q - c; e = np.linalg.norm(d, axis=1); k = np.maximum(r + .010 - e, 0); w = u(np.array((MID, c[1], -.36)) - c); push += (k * hair * (P[:, 2] < -.12))[:, None] * u(u(d) * .5 + w)
        move = even(A, move + push, 3)
    print("beads: radius %.3f, locks moved by at most %.3f" % (rad.mean(), np.linalg.norm(move, axis=1).max())); P = P + move
    # his neck stays inside the collar (it came through it in torn scraps), up to where the collar ends
    x, z = P[:, 0] - MID, P[:, 2] + .17; edge, wide_ = rim(np.degrees(np.abs(np.arctan2(x, -z)))); far = np.hypot(x, z); most = wide_ - .016 + np.maximum(P[:, 1] - edge, 0) * 2.5; k = ~hair & (P[:, 1] < edge + .06) & (np.abs(np.arctan2(x, -z)) > .45) & (far > most); move = np.zeros_like(P); move[k, 0] = (x * (most / far - 1))[k]; move[k, 2] = (z * (most / far - 1))[k]; near = even(A, k.astype(float)[:, None], 3)[:, 0] > 0; P = P + np.where(k[:, None], move, even(A, move, 3) * (near & ~hair)[:, None]); print("neck: %d points drawn inside the collar, by at most %.3f" % (k.sum(), np.linalg.norm(move, axis=1).max()))
    # the torn side pieces of the hair go flat, the loops at the sides go; new locks take their place
    front, back, loops = head_locks.torn(P, hair); F, C = F[~loops[F].any(1)], C[~loops[F].any(1)]; use = np.unique(F); has = np.zeros(len(P), bool); has[use] = True; flat_ = (front | back) & has; P, F, C = flatten(P, F, C, flat_); A = near_edges(F, len(P)); bare = P[front & has]; P, F, C = no_scraps(P, F, C); n_ = len(P); P, F, C = close(P, F, C); X_, T_, c_ = other_cheek(P, F, C, np.r_[hair, np.zeros(len(P) - n_, bool)]); F = np.vstack([F, T_ + len(P)]); P = np.vstack([P, X_]); C = np.concatenate([C, c_]); P, F, C = neck_line(P, F, C); X_, T_, c_ = column(P, F, C, np.r_[hair, np.zeros(len(P) - n_, bool)]); F = np.vstack([F, T_ + len(P)]); P = np.vstack([P, X_]); C = np.concatenate([C, c_]); more_ = len(P) - n_; N = np.vstack([N, np.tile((0, 0, -1.), (more_, 1))]); hair, front, back = (np.r_[a, np.zeros(more_, bool)] for a in (hair, front, back)); ids, T = np.unique(F, return_inverse=True); P, N, hair, front, back, F = P[ids], N[ids], hair[ids], front[ids], back[ids], T.reshape(-1, 3); A = near_edges(F, len(P))
    # a dent across the bridge of his nose is a fault of the model
    dent = ramp(np.linalg.norm((P - (MID, 2.042, -.53)) / (.040, .080, .08), axis=1), 1., .45)[:, None]; before = P
    for _ in range(150): P = P + (even(A, P, 1) - P) * dent
    print("bridge of the nose: smoothed by at most %.4f" % np.linalg.norm(P - before, axis=1).max())
    rng = np.random.default_rng(11); brow = head_hair.brow_points(P, A, hair); P = head_hair.press(P, A, brow); before = P; s_ = np.abs(P[:, 0] - MID); knob = np.maximum(ramp(np.hypot((s_ - .190) / .045, (P[:, 1] - 2.138) / .036), 1., .5), np.maximum(ramp(np.hypot((s_ - .143) / .024, (P[:, 1] - 2.060) / .024), 1., .4), np.maximum(ramp(np.hypot((s_ - .042) / .017, (P[:, 1] - 2.043) / .017), 1., .4), np.maximum(ramp(np.hypot((s_ - .104) / .050, (P[:, 1] - 2.240) / .044), 1., .6), ramp(np.hypot((s_ - .018) / .013, (P[:, 1] - 1.952) / .013), 1., .5)))))[:, None] * (P[:, 2:] < -.30)      # a knob where the hook grew from his brow, a small ball at the outer corner of the eye
    for _ in range(60): P = P + (even(A, P, 1) - P) * knob
    print("knobs: smoothed by at most %.4f" % np.linalg.norm(P - before, axis=1).max()); paths = head_hair.brows(P, brow, rng)
    calm = (~hair & (P[:, 2] < -.22)) * np.where(P[:, 1] > 2.13, .95, .62) * ramp(np.minimum(np.hypot(s_ - EYE_X, P[:, 1] - 2.06), np.hypot(s_, (P[:, 1] - 1.96) * .55)), .050, .085) * ramp(P[:, 1], 1.86, 1.92); calm = even(A, calm[:, None], 6); before = P; P = P + (even(A, P, 34) - P) * calm; print("skin: small lumps smoothed by at most %.4f" % np.linalg.norm(P - before, axis=1).max())      # the folds are wide and stay, the ripples on them go
    firm = hair & ~front & ~back; ends = head_hair.tips(P, A, firm); P, more = head_hair.points(P, ends, rng, 1); ground = head_locks.Ground(P, F, beads, rad); used = np.zeros(len(P), bool); used[F] = True; hairy = P[firm & used]; locks = head_locks.sides(ground, hairy, rng) + head_locks.beard(ground, hairy, rng) + head_locks.brows(ground, rng); print("brows: %d points pressed, %d hairs; %d ends of locks drawn to points, from %s" % (brow.sum(), len(paths), len(ends), [(P[i].round(2).tolist(), h) for i, h, _ in ends[:40]])); browed = P[brow]
    beard = (P[:, 1] < 1.775) & (P[:, 2] < -.36) & (np.abs(P[:, 0] - MID) < np.interp(P[:, 1], (1.05, 1.6, 1.775), (.2, .22, .13))) & hair; W = even(A, hold(P, old, al, beard), 6); m = dict(P=P, N=N, W=four(W), F=F, C=C, who=np.array(["Shen1_Head"] * len(F), "U24"), fresh=np.ones(len(F), bool)); m["beard_"] = beard; m.pop("beard_")
    eyes = {}
    for s in ("Right", "Left"): c, R, near = ball_of(P, s); print("  %s eye: middle %s radius %.4f, off by at most %.4f over %d points" % (s, c.round(4), R, np.abs(np.linalg.norm(near - c, axis=1) - R).max(), len(near))); eyes[s] = (c, R)
    for s, (c, R) in eyes.items(): m = open_lids(m, s, c, R)
    m = fine(m, np.array((MID, LIP_Y, -.52)), np.array((.085, .035, .12)), .005); line = crease(P); face.LIP = (float(line(np.array(MID))), LIP_HALF, 0.); face.near = None
    m, top, low = part_lips(m, line); ids, g = hold_of_jaw(m, top, low); W = m["W"].copy(); j = al.index("Jaw")
    for k in (al.index("Skull"), al.index("Sk_Head")): v = W[ids, k] * g; W[ids, k] -= v; W[ids, j] += v
    W[ids] = four(W[ids]); m = pocket({**m, "W": W}, top, low, al); m = head_hair.plant(m, paths, area, rng, (.05, .60)); m = head_hair.plant(m, more, area, rng, (.5, 1.)); m = head_locks.plant(m, locks, area, rng); m = collar(m, old, al)
    for s, (c, R) in eyes.items(): m = lids_and_ball(m, s, c, R, al)
    F = m["F"]; n = normals(m["P"], F); m["N"] = n; who = m["who"].astype(str); q = m["P"][F]; C = m["C"].copy(); hd = who == "Shen1_Head"; C[hd] *= SHARE
    for s, (c, R) in eyes.items():
        near = np.linalg.norm(q.mean(1) - c, axis=1) < 2 * R; k = (who == "Shen1_Eye") & near; e = u(q[k] - c); f = np.arccos(np.clip(-e[..., 2], -1, 1)) / 2; r = np.linalg.norm(e[..., :2], axis=-1); C[k] = area("Eye", .5 + e[..., :2] * (1, -1) / np.maximum(r, 1e-9)[..., None] * (f * .85)[..., None])
        for lid, edge, z in (("UpperLid", UP, 1), ("LowerLid", LOW, -1)): k = who == "Shen1_" + s + lid; e = u((q[k] - c) @ face.turned(np.radians(TILT_) * (1 if s == "Right" else -1))); up = np.degrees(np.arctan2(e[..., 1], -e[..., 2])); C[k] = area(lid, np.stack([.5 + np.arcsin(np.clip(e[..., 0], -1, 1)) / np.pi, np.where(z > 0, 1 - (up - edge) / 60, (edge - up) / 60)], -1))
    k = who == "Shen1_Mouth"; C[k] = area("Mouth", np.stack([.5 + (q[k][..., 0] - MID) / (2.2 * LIP_HALF), 1 - (q[k][..., 2] - q[k][..., 2].min()) / np.ptp(q[k][..., 2])], -1)); k = who == "Shen1_Teeth"; C[k] = area("Teeth", np.stack([.5 + (q[k][..., 0] - MID) / .1, np.abs(q[k][..., 1] - face.LIP[0]) / .03], -1)); part_ = who.copy(); who[hd] = "Shen1_Face"; who[~hd] = "Shen1_FaceInner"
    # joined to the body without its old head and beard
    old["C"] = bead_places(old["P"], old["F"], old["C"], np.isin(old["who"], ["Shen1_Necklace", "Shen1_Beads"]), beads)
    q = old["P"][old["F"]].mean(1); old["C"] = one_colour(old["P"], old["F"], old["C"], (old["who"] == "Shen1_UpperTorso") & (q[:, 1] > 1.30) & (np.abs(q[:, 0] - MID) < .36) & (q[:, 2] < .05), np.load("C:/Users/disha/AsurasPath/work/shen_import/tex_p1_color.npy", mmap_mode="r")); old["P"], old["C"] = smooth_hem(old["P"], old["F"], old["C"], (old["who"] == "Shen1_UpperTorso") & (q[:, 1] > 1.30) & (np.abs(q[:, 0] - MID) < .36) & (q[:, 2] < .05), np.load("C:/Users/disha/AsurasPath/work/shen_import/tex_p1_color.npy", mmap_mode="r"))
    q = old["P"][old["F"]].mean(1); tuft = (old["who"] == "Shen1_HairBack_2") & (q[:, 2] < -.10) & (q[:, 1] > 1.70); gone = np.isin(old["who"], ["Shen1_Head", "Shen1_Beard"]) | tuft
    c = old["C"].mean(1) % 1; t = np.asarray(np.load("C:/Users/disha/AsurasPath/work/shen_import/tex_p1_color.npy", mmap_mode="r")[(c[:, 1] * 2048).astype(int), (c[:, 0] * 2048).astype(int)]).astype(float)[:, :3]; collar = (old["who"] == "Shen1_Head") & (q[:, 1] < 1.75) & (t.max(1) - t.min(1) < .25 * t.max(1)) & (t.mean(1) > 150); hit = np.isin(old["F"], old["F"][collar]).any(1) & (old["who"] == "Shen1_Head") & (q[:, 1] < 1.75); print("old inner collar: %d triangles go, the new one takes their place" % hit.sum()); G = old["F"][~gone]; ids, T = np.unique(G, return_inverse=True); n0 = len(ids); m0 = {k: old[k][ids] for k in ("P", "N")}; W0 = np.c_[old["W"][ids], np.zeros((n0, 5))]; res = dict(P=np.vstack([m0["P"], m["P"]]), N=np.vstack([m0["N"], m["N"]]), W=np.vstack([W0, m["W"]]).astype("f4"), F=np.vstack([T.reshape(-1, 3), F + n0]), C=np.concatenate([old["C"][~gone], C]).astype("f4"), who=np.concatenate([old["who"][~gone].astype("U24"), who.astype("U24")]), fresh=np.concatenate([old["fresh"][~gone], m["fresh"]])); assert np.abs(res["W"].sum(1) - 1).max() < 1e-3 and (res["W"] > 0).sum(1).max() <= 4, "weights"
    e = np.array([eyes[s][0] for s in ("Right", "Left")]); np.savez(out, **res, names=b["names"], order=[str(x) for x in b["order"]] + LIDS_JAW, places=np.vstack([b["places"], HINGE, e[0], e[1], e[0], e[1]]), beads=b["beads"], brow=browed, bare=bare, almond=(WIDE, TOP, BOTTOM, DOWN, TILT_), al=al, eyes=e, radius=[eyes[s][1] for s in ("Right", "Left")], part=np.concatenate([old["who"][~gone].astype("U24"), part_.astype("U24")])); print("done:", {k: int((who == k).sum()) for k in np.unique(who)}, "triangles")
