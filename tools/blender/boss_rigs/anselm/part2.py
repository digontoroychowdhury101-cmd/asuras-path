"""Anselm's second form: the skirt cut free from trousers, sleeves and hands it was welded to, and his three loose beads left off (the string tears at the change).
python part2.py BODY.glb OUT.glb   joints stay exactly as they are; only points, holds and pieces change"""
import json, sys
import numpy as np
sys.path[:0] = ["C:/Users/disha/AsurasPath/work/boss_rigs/lib"]
from lab import load_skin, weld
from write_all import write_all
from part import part, free, tidy
import write
from patch import patch, rims
from scipy.spatial import cKDTree
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components


def colour(m):
    tex = np.load("C:/Users/disha/AsurasPath/work/shen_import/tex_p2_color.npy", mmap_mode="r"); uv = m["C"].mean(1) % 1; return np.asarray(tex[(uv[:, 1] * (tex.shape[0] - 1)).astype(int), (uv[:, 0] * (tex.shape[1] - 1)).astype(int)])[:, :3].astype(int)


def close_hip(m, names, rings=2, power=2):
    """the gap in the cloth at his right hip, where the hand was joined to it: wrap, blue cloth and gold hem run on from both sides. Robe and trunk count as one cloth, else the belt line is taken for the hole"""
    # the ragged cloth round the old join was filed under forearm and hand, though skirt and hips hold it: off with it, or it lies over the new piece
    held = m["W"][:, [i for i, n in enumerate(names) if n.startswith(("Cl_Coat", "Cl_Under")) or n in ("LowerTorso", "UpperTorso")]].sum(1)[m["F"]].mean(1); arm = np.isin(np.char.replace(np.char.rstrip(m["who"], "_0123456789"), "Shen2_", ""), ("RightHand", "RightLowerArm")); off = arm & (held > .5); X = m["P"][m["F"][off]].mean(1); assert off.sum() < 6000 and (np.linalg.norm(X - (.85, -.2, -.19), axis=1) < .8).all(), (off.sum(), X.min(0), X.max(0))
    print("  %d triangles of cloth filed under hand and forearm taken off (held in between by both: %d)" % (off.sum(), (arm & (held > .1) & (held < .5)).sum())); m = {**m, **{k: m[k][~off] for k in ("F", "C", "who", "fresh")}}
    cloth = (np.char.find(m["who"], "Robe") > -1) | (np.char.find(m["who"], "Torso") > -1); at = np.array((.8, -.43, -.45)); before = len(m["F"]); old = m["P"][m["F"][cloth]].mean(1); m = patch(m, at, rings, lambda c: c, power, only=cloth); new = np.flatnonzero(m["fresh"] & (np.linalg.norm(m["P"][m["F"]].mean(1) - (.8, -.2, -.19), axis=1) < .8)); print("  hip cloth: %d triangles before, %d after, %d new" % (before, len(m["F"]), len(new)))
    # round the body by angle and height: the gap takes the picture of the clean cloth behind its rear edge, mirrored there. The gold hem is followed: level with the hem's ends on both sides
    way = lambda X: np.arctan2(X[..., 0] - .1, -X[..., 2]); P, F, C = m["P"], m["F"], m["C"].copy(); px = colour(m); gold = (px[:, 0] > 90) & (px[:, 0] > 1.4 * px[:, 2]) & (px[:, 1] > .7 * px[:, 0]); isnew = np.isin(np.arange(len(F)), new); rim = np.intersect1d(F[new], F[~isnew]); a, y = way(P[rim]), P[rim][:, 1]; rear = a > np.median(way(P[F[new]].mean(1)))
    edge = lambda h, s: np.average(a[s], weights=np.exp(-((y[s] - h) / .05) ** 2) + 1e-9)
    ok = np.flatnonzero(((np.char.find(m["who"], "RobeRight") > -1) | (np.char.find(m["who"], "RobeBack") > -1) | (np.char.find(m["who"], "LowerTorso") > -1)) & ~m["fresh"]); T = P[F[ok]].mean(1); fn = np.cross(P[F[ok][:, 1]] - P[F[ok][:, 0]], P[F[ok][:, 2]] - P[F[ok][:, 0]]); fn /= np.linalg.norm(fn, axis=1, keepdims=True) + 1e-12; ang = way(T); out = ((fn * (T - (.1, 0, 0)) * (1, 0, 1)).sum(1) > .2) & (T[:, 1] > -.6) & (T[:, 1] < .5) & (np.abs(ang - np.median(a)) < 1.6); ok, T, ang = ok[out], T[out], ang[out]
    hem = gold[ok] & (T[:, 1] < -.2); h = lambda g: np.array([np.median(T[hem & (np.abs(ang - x) < w), 1]) if (hem & (np.abs(ang - x) < w)).sum() > 5 else np.nan for x in np.atleast_1d(g) for w in (.06,)]); lo, hi = edge(-.43, ~rear), edge(-.43, rear); ends = h([lo - .06, hi + .06]); print("  hem at the ends of the gap: %s, gap %.2f to %.2f round the body" % (ends.round(3), lo, hi)); g = np.linspace(hi, hi + 1.2, 60); hg = h(g); hg = np.interp(g, g[~np.isnan(hg)], hg[~np.isnan(hg)])
    def source(X): b, y0 = way(X), X[..., 1]; e = np.array([edge(v, rear) for v in y0.ravel()]).reshape(y0.shape); q = e + np.abs(b - e); low = np.clip((-.1 - y0) / .15, 0, 1); here = np.interp(b, (lo, hi), ends); return np.stack([q * .75, np.maximum(y0 - here, np.where(low == 1, -.03, -9)) * low + y0 * (1 - low) + np.interp(q, g, hg) * low], -1)
    far = .35 * np.hypot(T[:, 0] - .1, T[:, 2]); S = np.c_[ang * .75, T[:, 1], far]; tree = cKDTree(S); uv = np.unique(np.round(C[ok].reshape(-1, 2) * 8192).astype(int), axis=0, return_inverse=True)[1].reshape(-1, 3); isle = connected_components(coo_matrix((np.ones(3 * len(ok)), (uv.ravel(), uv[:, [1, 2, 0]].ravel())), (uv.max() + 1,) * 2))[1][uv[:, 0]]; trees = {}; flat = np.stack([way(P[F[ok]]) * .75, P[F[ok]][:, :, 1]], -1)
    def lookup(q, j): A = flat[j]; M = np.linalg.lstsq(np.c_[A[1] - A[0], A[2] - A[0]], q - A[0], rcond=None)[0]; w = np.clip(np.r_[1 - M.sum(), M], 0, 1); return w / w.sum() @ m["C"][ok[j]]
    for t in new:      # one island of the picture for one triangle, but each corner finds its own place on it
        X = P[F[t]]; q = source(X); c = source(X.mean(0)[None])[0]; r0 = tree.query(np.r_[c, S[:, 2].max()])[1]; i = isle[r0]
        if i not in trees: k = np.flatnonzero(isle == i); trees[i] = (k, cKDTree(S[k]))
        k, kt = trees[i]; C[t] = [lookup(v, k[kt.query(np.r_[v, S[r0, 2]])[1]]) for v in q]
    return {**m, "C": C}


def close_sleeve(m):
    """the black hole in the white cloth of his left sleeve is only painted: its picture is taken from the white cloth beside it"""
    px = colour(m); F, P = m["F"], m["P"]; cen = P[F].mean(1); arm = np.char.find(m["who"], "LeftUpperArm") > -1; at = np.array((-.824, .731, -.108)); d = np.flatnonzero(arm & (px.max(1) < 60)); e = np.vstack([F[d][:, :2], F[d][:, 1:]]); L = connected_components(coo_matrix((np.ones(len(e)), e.T), shape=(len(P),) * 2), False)[1][F[d][:, 0]]; pick = np.zeros(len(F), bool); pick[d[L == L[np.linalg.norm(cen[d] - at, axis=1).argmin()]]] = True
    for _ in range(3): pick |= np.isin(F, np.unique(F[pick])).any(1) & arm      # the painted rim of the hole goes too
    i = np.flatnonzero(pick); white = np.flatnonzero(arm & ~pick & (px.min(1) > 165) & (np.ptp(px, axis=1) < 40)); fn = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]); fn /= np.linalg.norm(fn, axis=1, keepdims=True) + 1e-12; n = fn[i].mean(0); n /= np.linalg.norm(n); u = np.cross(n, (0, 1, 0)); u /= np.linalg.norm(u); v = np.cross(n, u); size = np.ptp((cen[i] - at) @ np.c_[u, v], axis=0).max(); tree = cKDTree(cen[white]); best = min(((size * k * (np.cos(a) * u + np.sin(a) * v)) for k in (1., 1.3, 1.7) for a in np.linspace(0, 2 * np.pi, 24, endpoint=False)), key=lambda s: tree.query(cen[i] + s)[0].mean() + .02 * np.linalg.norm(s)); C = m["C"].copy(); j = white[tree.query(cen[i] + best)[1]]
    for t, k in zip(i, j): A = P[F[k]]; M = np.linalg.lstsq(np.c_[A[1] - A[0], A[2] - A[0]], (P[F[t]] + best - A[0]).T, rcond=None)[0]; w = np.clip(np.c_[1 - M.sum(0), M.T], 0, 1); C[t] = w / w.sum(1, keepdims=True) @ m["C"][k]
    m = {**m, "C": C}; print("  sleeve: %d triangles given white cloth, from %s away; darkest now %d, was %d" % (len(i), best.round(2), colour(m)[i].max(1).min(), px[i].max(1).min())); return m


def close_arm(m, rings=1, power=2):
    """the inside of his right forearm, open from elbow to hand since the arm was cut off the hip: a rounded sheet, its picture the wrap and skin beside it, mirrored at the nearer edge of the opening"""
    part = lambda m: np.isin(np.char.replace(np.char.rstrip(m["who"], "_0123456789"), "Shen2_", ""), ("RightHand", "RightLowerArm", "RightUpperArm")); before = m["fresh"].sum(); m = patch({**m, "fresh": np.zeros(len(m["F"]), bool)}, (1.13, -.1, -.2), rings, lambda c: c, power, only=part(m)); P, F, C = m["P"], m["F"], m["C"].copy(); new = np.flatnonzero(m["fresh"]); arm = part(m)
    cen = P[F].mean(1); rim = np.intersect1d(F[new], F[~m["fresh"]]); lo, hi = P[rim][:, 1].min(), P[rim][:, 1].max(); near = arm & (cen[:, 1] > lo) & (cen[:, 1] < hi); c0 = cen[near].mean(0); ax = np.linalg.svd(cen[near] - c0, full_matrices=False)[2][0]; ax *= np.sign(ax[1]); mid = cen[new].mean(0) - c0; mid -= mid @ ax * ax; mid /= np.linalg.norm(mid); side = np.cross(ax, mid)
    # height along the arm, angle round it: nothing in the middle of the opening
    way = lambda X: np.stack([(X - c0) @ ax, np.arctan2((X - c0) @ side, (X - c0) @ mid)], -1); h, a = way(P[rim]).T; edge = lambda y, s: np.average(a[s], weights=np.exp(-((h[s] - y) / .04) ** 2) + 1e-9); left = a < 0; r = .16
    px = colour(m); bone = arm & (px[:, 1] > 70)
    for _ in range(3): bone |= np.isin(F, np.unique(F[bone])).any(1)      # no spike smeared round the arm
    fn = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]); out = cen - c0; out = out - (out @ ax)[:, None] * ax; ok = np.flatnonzero(arm & ~m["fresh"] & ((fn * out).sum(1) > 0) & ~bone & (np.linalg.norm(cen - c0, axis=1) < 1)); S = way(cen[ok]) * (1, r); flat = way(P[F[ok]]) * (1, r); uv = np.unique(np.round(C[ok].reshape(-1, 2) * 8192).astype(int), axis=0, return_inverse=True)[1].reshape(-1, 3); isle = connected_components(coo_matrix((np.ones(3 * len(ok)), (uv.ravel(), uv[:, [1, 2, 0]].ravel())), (uv.max() + 1,) * 2))[1][uv[:, 0]]; tree = cKDTree(S); trees = {}
    def source(X): q = way(X); e = np.array([[edge(y, left), edge(y, ~left)] for y in q[:, 0]]); near = np.abs(q[:, 1:] - e).argmin(1); e = e[np.arange(len(e)), near]; return np.c_[q[:, 0], (e + np.where(near == 0, -1, 1) * np.abs(q[:, 1] - e)) * r]
    for t in new:
        q = source(P[F[t]]); i = isle[tree.query(source(cen[t][None])[0])[1]]
        if i not in trees: k = np.flatnonzero(isle == i); trees[i] = (k, cKDTree(S[k]))
        k, kt = trees[i]; j = k[kt.query(q)[1]]
        for n in range(3): A = flat[j[n]]; M = np.linalg.lstsq(np.c_[A[1] - A[0], A[2] - A[0]], q[n] - A[0], rcond=None)[0]; w = np.clip(np.r_[1 - M.sum(), M], 0, 1); C[t, n] = w / w.sum() @ m["C"][ok[j[n]]]
    print("  forearm: %d new triangles, opening %.2f long" % (len(new), hi - lo)); return {**m, "C": C}


RIBBON = "RagRibbonR"


def hang_ribbon(m, names, rest):
    """the red ribbon that floated .2 behind his right wrist, tied to nothing: the whole band goes to the outer side of the wrist, its torn end under the wrap and held by the forearm. Returns how a place moves: its joints and its places in the game's cloth table go the same way"""
    P, F, who = m["P"], m["F"], m["who"]; tri = np.char.find(who, "RibbonRight") > -1; v = np.unique(F[tri]); arm = np.isin(np.char.replace(np.char.rstrip(who, "_0123456789"), "Shen2_", ""), ("RightHand", "RightLowerArm")); fore = names.index("RightLowerArm"); assert not np.isin(v, F[~tri]).any()
    line = np.array([(1.226, -.2496, .0762)] + [rest[i][:3, 3] for i, n in enumerate(names) if RIBBON in n]); seg = np.linalg.norm(np.diff(line, axis=0), axis=1); far = np.zeros(len(v)); best = np.full(len(v), 9.)
    for i, l in enumerate(seg): u = np.clip((P[v] - line[i]) @ (line[i + 1] - line[i]) / l ** 2, 0, 1); d = np.linalg.norm(P[v] - line[i] - u[:, None] * (line[i + 1] - line[i]), axis=1); far = np.where(d < best, seg[:i].sum() + u * l, far); best = np.minimum(d, best)
    # not turned: turned to run along the wrist, the band went through the hip cloth while he stands. The torn edge is bent onto the wrap instead and tucked a little under
    open_ = np.unique(np.concatenate([l for l in rims(F[tri]) if len(l) > 5])); e = P[open_]; e = e[np.isin(open_, v[far < .06])]; a = P[np.unique(F[arm])]; mid = e.mean(0); high = mid[1] + .02
    skin = a[(np.abs(a[:, 1] - high) < .05) & (a[:, 0] > np.median(a[np.abs(a[:, 1] - high) < .05][:, 0]))]; zs = np.arange(-.3, .01, .02); out = np.array([np.percentile(skin[np.abs(skin[:, 2] - z) < .03][:, 0], 90) if (np.abs(skin[:, 2] - z) < .03).sum() > 4 else np.nan for z in zs]); ok = ~np.isnan(out); zs, out = zs[ok], out[ok]; at = -.15
    goal = np.array((np.interp(at, zs, out) - .02, high, at)); move = lambda X: np.asarray(X) - mid + goal
    f = np.clip((far - .05) / .17, 0, 1); f = 1 - f * f * (3 - 2 * f); X = move(P[v]); on = np.interp(X[:, 2], zs, out) - .02; near = np.clip((.22 - far) / .16, 0, 1); near = near * near * (3 - 2 * near); X[:, 0] += near * (on - X[:, 0]); P, W = P.copy(), m["W"].copy(); P[v] = X; W[v] *= (1 - f)[:, None]; W[v, fore] += f
    print("  ribbon: %d points, torn edge to %s, %d points held by the forearm" % (len(v), goal.round(3), (f > .5).sum())); return {**m, "P": P, "W": W}, move


def cut(src):
    d = load_skin(src); names = [str(n).replace("Sk_", "") for n in d["names"]]; T = d["T"]; first, w = weld(d["P"]); far = np.abs(d["W"] - d["W"][first][w]).sum(1) > .3; _, first, w = np.unique(w * 2 + far, return_index=True, return_inverse=True); F = w.ravel()[T]      # two sides of an old cut stay two
    who = np.asarray(d["chunk"]).astype("U40")[T[:, 0]]; ok = (F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2]) & (np.char.find(who, "Bead") < 0); N = np.zeros((len(first), 3)); np.add.at(N, w.ravel(), d["N"]); N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
    m = dict(P=d["P"][first].astype(float), N=N, F=F[ok], C=d["UV"][T[ok]].astype(float), W=d["W"][first].astype(float), who=who[ok]); print("%d triangles, %d of them beads left off" % (len(T), (np.char.find(who, "Bead") > 0).sum()))
    col = lambda *k: [i for i, n in enumerate(names) if any(x in n for x in k)]; bare = lambda: np.char.replace(np.char.rstrip(m["who"], "_0123456789"), "Shen2_", ""); hip = names.index("LowerTorso"); skirt = col("Cl_Coat", "Cl_Under"); leg = np.flatnonzero(np.isin(bare(), [s + x for s in ("Right", "Left") for x in ("UpperLeg", "LowerLeg", "Foot")]))
    # dark patches grown together with the trousers were filed under the skirt: whole patches go back
    tex = np.load("C:/Users/disha/AsurasPath/work/shen_import/tex_p2_color.npy", mmap_mode="r"); uv = m["C"].mean(1) % 1; px = np.asarray(tex[(uv[:, 1] * (tex.shape[0] - 1)).astype(int), (uv[:, 0] * (tex.shape[1] - 1)).astype(int)])[:, :3].astype(int); q = np.flatnonzero((np.char.find(m["who"], "Robe") > -1) & (px.max(1) < 75) & (np.ptp(px, axis=1) < 32)); hold = m["W"][m["F"]].mean(1); e = np.vstack([m["F"][q][:, :2], m["F"][q][:, 1:]]); L = connected_components(coo_matrix((np.ones(len(e)), e.T), shape=(len(m["P"]),) * 2), False)[1][m["F"][q][:, 0]]; thigh = {s: hold[:, col(s + "UpperLeg", s + "LowerLeg")].sum(1) for s in ("Right", "Left")}; own = np.unique(m["F"][leg]); back = []
    for k in np.flatnonzero(np.bincount(L) > 100):
        i = q[L == k]; h = {s: thigh[s][i].mean() for s in thigh}; n = np.isin(np.unique(m["F"][i]), own).sum()
        if n >= 50 and sum(h.values()) > .15: back.append(i); print("  dark patch of %d triangles at %s back to the trousers" % (len(i), m["P"][m["F"][i]].mean((0, 1)).round(2)))
    t = leg[tidy(m["F"][leg], m["W"][m["F"][leg]][:, :, skirt].sum(2).mean(1) > .5)]; robe = np.char.find(m["who"], "Robe") > -1
    for i in back: right = m["P"][m["F"][i]].mean(1)[:, 0] > 0; m["who"][i] = np.where(right, "Shen2_RightUpperLeg", "Shen2_LeftUpperLeg"); robe[i] = False; leg = np.union1d(leg, i)
    if len(t): kinds, n = np.unique(m["who"][robe], return_counts=True); m["who"][t] = kinds[n.argmin()]; robe[t] = True
    print("  %d triangles of the trousers' pieces are skirt" % len(t)); m = part(m, robe, ~robe & ~np.isin(bare(), ("UpperTorso", "LowerTorso"))); m = free(m, np.flatnonzero(robe), col("UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot", "Sleeve"), back=hip); m = free(m, np.setdiff1d(leg, t), skirt, back=hip)
    # what the welds leave open: two holes in the right thigh, and the hip cloth where his hand was joined to it
    m["fresh"] = np.zeros(len(m["F"]), bool); cen = m["P"][m["F"]].mean(1); is_leg = lambda: np.isin(bare(), ("RightUpperLeg", "RightLowerLeg")); blue = cen[(np.char.find(m["who"], "RobeRight") > -1) & (px[:, 2] > 95) & (px[:, 2] > 1.5 * px[:, 0])]; dark = cen[is_leg() & (px.max(1) < 75) & (cen[:, 1] > -2)]; near = lambda S: (lambda k: lambda c: S[k.query(c)[1]])(cKDTree(S))
    for at in ((1.15, -1.69, -.05), (1.08, -1.6, -.03)):
        if any(len(l) > 5 and np.linalg.norm(m["P"][l] - at, axis=1).min() < .12 for l in rims(m["F"][is_leg()])): m = patch(m, at, 1, near(dark), only=is_leg())
    return (d, *hang_ribbon(close_arm(close_sleeve(close_hip(m, names))), names, d["rest"]))


if __name__ == "__main__":
    src, out = sys.argv[1:3]; d, m, go = cut(src); before = len(np.unique(np.asarray(d["chunk"]))); most = write.MOST
    while len(A := write.pieces(m)) < before: write.MOST -= 500      # the file keeps as many pieces as it had; the biggest are halved
    J = [dict(name=n, parent=d["names"][p] if p >= 0 else None, rest=d["rest"][i]) for i, (n, p) in enumerate(zip(d["names"], d["parent"]))]; own = [i for i, j in enumerate(J) if RIBBON in j["name"]]
    for i in own: J[i]["rest"] = J[i]["rest"].copy(); J[i]["rest"][:3, 3] = go(J[i]["rest"][:3, 3])
    write_all(src, out, J, [(n, *a) for n, a in A.items()], own[0])
    c = json.load(open("C:/Users/disha/AsurasPath/work/shen_import/cloth_p2.json"))      # the game's cloth table for this body: only the ribbon differs
    for b in c["bones"] + c["particles"]:
        if RIBBON not in b.get("name", b.get("sheet", "")): continue
        b["at"] = [round(float(x), 4) for x in go(b["at"])]; x = np.array(b["at"])
        for h in b.get("hit", []):      # .3 further off hip and thighs, where the robe lies over them; never more than it has at rest, or it would leave its place standing still
            v = c["colliders"][h[0]]; p, q = np.array(v["a"], float), np.array(v["b"], float); u = np.clip((x - p) @ (q - p) / max((q - p) @ (q - p), 1e-9), 0, 1); d = np.linalg.norm(x - p - u * (q - p)); most = d - v["r"] - (v["rb"] - v["r"]) * u if h[2] else d * .96
            h[1] = round(float(min(h[1] + .3 * (v["limb"] in ("LowerTorso", "RightUpperLeg")), max(most, 0))), 4)
    json.dump(c, open(out[:-4] + "_cloth.json", "w"))
