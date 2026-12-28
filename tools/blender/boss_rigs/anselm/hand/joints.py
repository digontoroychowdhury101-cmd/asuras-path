"""Fifteen joints in the five-fingered left hand and the skin's shares.   python joints.py OUTDIR (reads hand.npz) -> hand_rig.npz, hand.png, numbers on screen
Joint 1 = knuckle, 2 = middle, 3 = end. Places: distance from the tip along the finger's middle line (share of the finger's length, as in a real hand), moved to where the sculpted finger bends most.
Shares: the middle of every bone holds its skin fully, between them a harmonic blend over the surface, so nothing jumps."""
import sys
import numpy as np
from five import TIPS, lines
from trace import graph
from lab import rot, pose, edges, stretch, draw, sheet
from scipy.sparse import coo_matrix, diags
from scipy.sparse.linalg import splu
PALM = np.array([-1.15, -.26, -.28])      # Sk_LeftHand
unit = lambda v: v / np.linalg.norm(v)


def places(X, F):
    L = lines(X, F); out = {}
    for n, (l, ring, g) in L.items():
        s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(l, axis=0), axis=1))]; at = lambda u: np.array([np.interp(u, s, l[:, a]) for a in range(3)])
        web = min(s[-1], .165 if n == "Thumb" else s[-1]); d = unit(at(web) - at(web - .05)); reach = lambda u: at(u) if u <= web else at(web) + d * (u - web)
        bend = lambda u: np.degrees(np.arccos(np.clip(unit(at(u) - at(u - .03)) @ unit(at(u + .03) - at(u)), -1, 1)))
        full = web + (.10 if n == "Thumb" else .085); near = lambda u, w=.02: max(np.arange(u - w, u + w, .002), key=bend)
        third, second = (.105, None) if n == "Thumb" else (near(.27 * full), near(.55 * full)); r = np.median(ring[4:12]) / (2 * np.pi)
        if n == "Thumb": m = reach(.21); j = [m + .145 * unit(d + .8 * unit(PALM - m)), m, at(third)]      # the ball of the thumb belongs to the thumb: its root lies near the wrist
        else: j = [reach(full), at(second), at(third)]
        out[n] = dict(j=np.array(j + [l[0]]), r=r, g=g, web=web); print("%-6s radius %.3f  bones %s  bends %s" % (n, r, np.linalg.norm(np.diff(out[n]["j"], axis=0), axis=1).round(3), [round(float(np.degrees(np.arccos(np.clip(unit(a) @ unit(b), -1, 1))))) for a, b in zip(np.diff(out[n]["j"], axis=0), np.diff(out[n]["j"], axis=0)[1:])]))
    return out


def shares(X, F, J):
    names = ["Hand"] + [n + str(k) for n in TIPS for k in (1, 2, 3)]; fix = np.full(len(X), -1)
    far = np.stack([J[n]["g"] - J[n]["web"] for n in TIPS]); owner = np.array(list(TIPS))[np.argmin(far, 0)]; on, second = np.sort(far, 0)[:2]; web = second - on < .06      # skin that two fingers share belongs to neither
    for f, n in enumerate(TIPS):
        j, r = J[n]["j"], J[n]["r"]; mine = (owner == n) & (on < .02)
        for k in range(3):
            a, b = j[k], j[k + 1]; h = np.linalg.norm(b - a); t = (X - a) @ (b - a) / h; lo, hi = .8 * r, h - (.8 * r if k < 2 else -1)
            if lo > hi - .012: lo, hi = h / 2 - .006, h / 2 + .006
            away = np.linalg.norm(X - a - np.clip(t, 0, h)[:, None] * (b - a) / h, axis=1); fix[mine & (t > lo) & (t < hi) & (away < 2 * r) & (J[n]["g"] < J[n]["web"]) & ~web] = 1 + 3 * f + k
    j = J["Thumb"]["j"]; h = np.linalg.norm(j[1] - j[0]); t = (X - j[0]) @ (j[1] - j[0]) / h; fix[(t > .4 * h) & (t < .75 * h) & (np.linalg.norm(X - j[0] - t[:, None] * (j[1] - j[0]) / h, axis=1) < .062) & (owner == "Thumb")] = 1
    knuckles = np.array([J[n]["j"][0] for n in TIPS if n != "Thumb"]); up = unit(PALM - knuckles.mean(0)); deep = (X - knuckles.mean(0)) @ up; thumb = np.min([np.linalg.norm(X - J["Thumb"]["j"][0] - t * (J["Thumb"]["j"][1] - J["Thumb"]["j"][0]), axis=1) for t in np.linspace(0, 1, 9)], 0)
    fix[(deep > .06) & (on > .06) & (thumb > .10)] = 0
    e = np.unique(np.sort(np.r_[F[:, :2], F[:, 1:], F[:, [2, 0]]], 1), axis=0); w = 1 / np.maximum(np.linalg.norm(X[e[:, 0]] - X[e[:, 1]], axis=1), 1e-4); A = coo_matrix((w, e.T), (len(X),) * 2); A = (A + A.T).tocsr(); L = diags(np.asarray(A.sum(1)).ravel()) - A
    free = fix < 0; B = np.zeros((len(X), 16)); B[~free, fix[~free]] = 1; B[free] = splu(L[free][:, free].tocsc()).solve(np.asarray(-L[free][:, ~free] @ B[~free])); B = np.clip(B, 0, 1)
    print("held points", {names[k]: int((fix == k).sum()) for k in range(16)}); return names, B / B.sum(1, keepdims=True)


def axes(J, X):
    """for each joint the line it turns about (+ = closing) and how far it is bent in the sculpt"""
    out = {}; kn = np.array([J[n]["j"][0] for n in ("Index", "Middle", "Ring", "Little")]); across = unit(kn[0] - kn[-1])
    for n in TIPS:
        j = J[n]["j"]; b = [unit(v) for v in np.diff(j, axis=0)]; ax = unit(np.cross(b[0], b[2])); out[n] = ax
        print("%-6s axis %s  along the knuckles %.2f" % (n, ax.round(2), ax @ across))
    return out


if __name__ == "__main__":
    z = np.load(sys.argv[1] + "/hand.npz"); X = z["X"]; F = z["weld"][z["T"]]; F = F[(F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])]
    J = places(X, F); names, B = shares(X, F, J); ax = axes(J, X); parent = [-1] + [0 if k == 1 else 3 * f + k - 1 for f in range(5) for k in (1, 2, 3)]; heads = np.array([PALM] + [J[n]["j"][k] for n in TIPS for k in range(3)])
    np.savez(sys.argv[1] + "/hand_rig.npz", X=X, F=F, names=names, parent=parent, heads=heads, B=B, axes=np.array([ax[n] for n in TIPS]), tips=np.array([J[n]["j"][3] for n in TIPS]), radius=np.array([J[n]["r"] for n in TIPS]))
    E = edges(F); long = np.linalg.norm(X[E[:, 0]] - X[E[:, 1]], axis=1) > .004; col = np.array([[.8, .8, .8]] + [np.array(c) * s for c in ((1, .35, .35), (1, .8, .3), (.35, .9, .4), (.35, .65, 1), (.85, .45, 1)) for s in (1, .7, .45)]); pics, lab = [], []
    turn = lambda a: {n + str(k): rot(ax[n], a[n][k - 1]) for n in TIPS for k in (1, 2, 3)}
    show = {"as sculpted": {n: (0, 0, 0) for n in TIPS}, "open": {n: (-18, -38, -20) for n in TIPS} | {"Thumb": (-10, -10, -15)}, "closed": {n: (62, 48, 40) for n in TIPS} | {"Thumb": (30, 20, 25)}, "one by one": {"Thumb": (-10, -10, -15), "Index": (-18, -38, -20), "Middle": (5, 5, 5), "Ring": (35, 30, 25), "Little": (62, 48, 40)}}
    for s, a in show.items():
        Q = pose(X, B, names, parent, heads, turn(a)); r = stretch(X, Q, E)[long]; print("%-12s stretch: worst %.2f, shortest %.2f, over 1.5: %d of %d" % (s, r.max(), r.min(), (r > 1.5).sum(), len(r)))
        pics.append([draw(Q, F, d, size=430, span=.72, centre=(-1.08, -.56, -.45), col=B @ col if s == "as sculpted" else None) for d in ((0, 0, -1), (0, 0, 1), (1, 0, .3), (-1, 0, -.3), (0, -1, .05))]); lab.append([s] + [""] * 4)
    sheet(pics, sys.argv[1] + "/hand.png", lab)
