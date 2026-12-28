"""The right hand made from the left: mirrored, laid over today's right hand (its back and wrist), then every finger bent until its skin lies on the finger the sculptor closed round the shaft.
python right.py OUTDIR (reads hand_rig.npz, glaive.npz) -> right_rig.npz (rest shape = the half open sculpted hand in its place at the wrist; "closed" = the angles that grip), right.png"""
import sys
import numpy as np
sys.path.insert(0, "C:/Users/disha/AsurasPath/work/boss_rigs/lib")
from lab import load_skin, rot, pose, edges, stretch, draw, sheet
from scipy.optimize import least_squares
from scipy.spatial import cKDTree
from scipy.spatial.transform import Rotation
BODY = "C:/Users/disha/AsurasPath/work/boss_rigs/anselm/up/out/Anselm_P1_B.glb"; TIPS = ("Thumb", "Index", "Middle", "Ring", "Little"); SHAFT = .085
unit = lambda v: v / np.linalg.norm(v)


def normals(X, F): n = np.zeros_like(X); f = np.cross(X[F[:, 1]] - X[F[:, 0]], X[F[:, 2]] - X[F[:, 0]]); [np.add.at(n, F[:, k], f) for k in range(3)]; return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)


def off(P, line):
    """distance from the middle of the shaft"""
    a, b = line[:-1], line[1:]; d = b - a; t = np.clip(np.einsum("nsk,sk->ns", P[:, None] - a[None], d) / (d * d).sum(1), 0, 1); return np.linalg.norm(P[:, None] - a[None] - t[..., None] * d[None], axis=2).min(1)


def lay(X, N, Y, M):
    """turn and shift X onto Y (points and which way the skin looks), worst fifth left out"""
    R, t = np.eye(3), Y.mean(0) - X.mean(0); tree = cKDTree(np.c_[Y, .08 * M])
    for i in range(120):
        q, n = X @ R.T + t, N @ R.T; d, k = tree.query(np.c_[q, .08 * n]); keep = d < np.quantile(d, .8); a, b = q[keep], Y[k[keep]]; ca, cb = a.mean(0), b.mean(0); u, _, v = np.linalg.svd((a - ca).T @ (b - cb)); r = (u @ np.diag([1, 1, np.sign(np.linalg.det(u @ v))]) @ v).T; R, t = r @ R, r @ (t - ca) + cb
    q = X @ R.T + t; return R, t, np.linalg.norm(q - Y[k], axis=1)[keep]


def turns(a, ax, side):      # a[20] = the thumb rolling about its own first bone (its root joint is a saddle)
    out = {}
    for i, n in enumerate(TIPS):
        for k in range(3): out[n + str(k + 1)] = rot(ax[i], a[4 * i + k])
        out[n + "1"] = rot(side[i], a[4 * i + 3]) @ out[n + "1"]
    out["Thumb1"] = out["Thumb1"] @ rot(np.cross(side[0], ax[0]), a[20])
    return out


if __name__ == "__main__":
    O = sys.argv[1]; z = np.load(O + "/hand_rig.npz"); line = np.load(O + "/glaive.npz")["line"]; m = np.array([-1, 1, 1.0]); X, F, H, tips = z["X"] * m, z["F"][:, ::-1], z["heads"] * m, z["tips"] * m; B, names, par, rad = z["B"], [str(n) for n in z["names"]], list(z["parent"]), z["radius"]; ax = -z["axes"] * m      # a turn seen in a mirror runs the other way
    d = load_skin(BODY); k = np.flatnonzero(d["chunk"] == "Shen1_RightHand"); T = d["T"][np.isin(d["T"][:, 0], k)] - k[0]; Y, M = d["P"][k], d["N"][k]
    back = B[:, 0] + B[:, 1] > .7; R, t, gap = lay(X[back], normals(X, F)[back], Y, M); print("laid over the old hand: turn %.0f degrees, gap median %.3f worst %.3f" % (np.degrees(np.arccos((np.trace(R) - 1) / 2)), np.median(gap), gap.max()))
    X, H, tips, ax = X @ R.T + t, H @ R.T + t, tips @ R.T + t, ax @ R.T; print("palm in the wood before closing: %.3f" % (SHAFT - off(X[back], line).min()))
    side = np.array([unit(np.cross(ax[i], H[2 + 3 * i] - H[1 + 3 * i])) for i in range(5)]); joints = lambda p: np.array(p)
    def bones(a, move):
        r, s = Rotation.from_rotvec(move[:3]).as_matrix(), move[3:]; G = turns(a, ax, side); out = []
        for i, n in enumerate(TIPS):
            p, A = H[1 + 3 * i], np.eye(3); pts = [p]
            for c in range(3): A = A @ G[n + str(c + 1)]; nxt = H[2 + 3 * i + c] if c < 2 else tips[i]; p = p + A @ (nxt - H[1 + 3 * i + c]); pts.append(p)
            out.append(np.array(pts))
        return (np.array(out) - H[0]) @ r.T + H[0] + s, r, s
    low = np.array([[-40, -30, -20, -40]] + [[-20, -12, -6, -12]] * 4, float).ravel(); high = np.array([[50, 45, 55, 35]] + [[75, 65, 60, 12]] * 4, float).ravel(); u = np.linspace(0, 1, 6)[1:]
    ends = np.array(((.834, -.428, -.56), (.93, -.535, -.49), (.955, -.475, -.425), (.965, -.44, -.355), (.947, -.375, -.241)))      # fingertips and middle joints of today's hand, read off its pictures: only to begin on the right finger
    mids = np.array(((.863, -.33, -.53), (1.02, -.555, -.565), (1.01, -.55, -.455), (1.02, -.53, -.385), (1.03, -.495, -.29)))
    bnd = np.r_[low / 30, -1.5, [-.2] * 3, [-.03] * 3], np.r_[high / 30, 1.5, [.2] * 3, [.03] * 3]
    def calm(v): A = v[:20].reshape(5, 4) * 30; return np.concatenate([.0004 * (A[1:, 2] - .6 * A[1:, 1]), .0006 * A[:, 3], .0002 * A.ravel(), .0006 * A[0], [.012 * v[20]], .1 * v[21:24], .3 * v[24:]])
    def wood(J): return np.concatenate([np.minimum(off(J[i, c] + u[:, None] * (J[i, c + 1] - J[i, c]), line) - SHAFT - rad[i] * .95, 0) for i in range(5) for c in range(3)])
    def begin(v): J, _, _ = bones(v[:21] * 30, v[21:]); return np.concatenate([(J[:, 3] - ends).ravel(), (J[np.arange(5), (2, 1, 1, 1, 1)] - mids).ravel(), .5 * wood(J), calm(v)])
    v = min((least_squares(begin, np.clip(np.r_[np.tile(s, 5) / 30, np.zeros(7)], bnd[0] + .01, bnd[1] - .01), bounds=bnd) for s in ((10., 10, 10, 0), (40, 40, 20, 0), (30, 0, 0, 0))), key=lambda s: s.cost).x; J = bones(v[:21] * 30, v[21:])[0]; print("begin: tips off by", np.linalg.norm(J[:, 3] - ends, axis=1).round(3), "middle joints", np.linalg.norm(J[np.arange(5), (2, 1, 1, 1, 1)] - mids, axis=1).round(3))
    def skin(v, k=slice(None)):
        J, r, s = bones(v[:21] * 30, v[21:]); G = turns(v[:21] * 30, ax, side); A = {0: (np.eye(3), H[0])}
        for j in range(1, 16): pr, pp = A[par[j]]; A[j] = pr @ G[names[j]], pp + pr @ (H[j] - H[par[j]])
        q = sum(B[k, j, None] * ((X[k] - H[j]) @ A[j][0].T + A[j][1]) for j in range(16)); return (q - H[0]) @ r.T + H[0] + s, J
    own = np.argmax(B, 1); rest = off(X, line); kk = np.flatnonzero((own > 0) | (rest < SHAFT + .08)); kk = kk[::2]; o = own[kk]; ends_ = [np.flatnonzero((o == 3 + 3 * i)) for i in range(5)]; mid_ = [np.flatnonzero((o == 2 + 3 * i)) for i in range(5)]
    def fit(v):      # the sculptor's pose, no skin in the wood, every finger's end and middle on it
        p, J = skin(v, kk); g = off(p, line) - SHAFT; touch = [np.sort(g[e])[:6] for e in ends_] + [.6 * np.sort(g[e])[:4] for e in mid_[1:]]; near = [np.minimum(np.linalg.norm(J[i][:, None] - J[i + 1][None], axis=2).min(1) - rad[i] - rad[i + 1], 0) for i in range(1, 4)]
        return np.concatenate([.5 * (J[:, 3] - ends).ravel(), .5 * (J[np.arange(5), (2, 1, 1, 1, 1)] - mids).ravel(), 1.5 * np.minimum(g, 0), *[1.2 * np.maximum(x, 0) for x in touch], *near, 2 * calm(v)])
    best = least_squares(fit, v, bounds=bnd, max_nfev=40)
    a, move = best.x[:21] * 30, best.x[21:]; _, r, s = bones(a, move); G = turns(a, ax, side); Q = (pose(X, B, names, par, H, G) - H[0]) @ r.T + H[0] + s
    for i, n in enumerate(TIPS): print("%-6s knuckle %3.0f  middle %3.0f  end %3.0f  sideways %3.0f" % (n, *a[4 * i:4 * i + 4]))
    print("hand itself moved %.3f, turned %.0f degrees" % (np.linalg.norm(move[3:]), np.degrees(np.linalg.norm(move[:3])))); g = off(Q, line) - SHAFT
    for i, n in enumerate(TIPS): x = g[(own >= 1 + 3 * i) & (own <= 3 + 3 * i)]; print("%-6s nearest skin to the wood %.3f, points within .01: %d" % (n, x.min(), (np.abs(x) < .01).sum()))
    print("palm  nearest %.3f, points within .01: %d" % (g[own == 0].min(), (np.abs(g[own == 0]) < .01).sum())); E = edges(F); L = np.linalg.norm(X[E[:, 0]] - X[E[:, 1]], axis=1) > .004; x = stretch(X, Q, E)[L]; print("stretch worst %.2f shortest %.2f" % (x.max(), x.min()))
    place = lambda p: (p - H[0]) @ r.T + H[0] + s; rest, GH, AX, SI = place(X), place(H), ax @ r.T, side @ r.T; np.savez(O + "/right_rig.npz", X=rest, F=F, names=names, parent=par, heads=GH, B=B, axes=AX, side=SI, tips=place(tips), radius=rad, closed=a)
    assert np.abs(pose(rest, B, names, par, GH, turns(a, AX, SI)) - Q).max() < 1e-6      # the stored pose gives the same grip
    gl = np.load(O + "/glaive.npz"); near = np.linalg.norm(gl["P"][gl["T"]].mean(1) - GH[7], axis=1) < .5; blue = np.tile([.35, .45, .8], (near.sum(), 1)); rows, lab = [], []; D = ((0, 0, -1), (1, 0, 0), (-1, 0, 0), (0, 0, 1), (0, -1, .1))
    for what, P, f in (("today", Y, T), ("new", Q, F)):
        V = np.vstack([P, gl["P"]]); TT = np.vstack([f, gl["T"][near] + len(P)]); c = np.vstack([np.tile([.85, .8, .75], (len(f), 1)), blue]); rows.append([draw(V, TT, e, size=430, span=.75, centre=(1.0, -.36, -.42), col=c) for e in D]); lab.append([what] + [""] * 4)
    P = pose(rest, B, names, par, GH, turns(np.array([-10, -10, -15, 0] + [-15, -32, -18, 0] * 4 + [0.0]), AX, SI)); rows.append([draw(P, F, e, size=430, span=.75, centre=(1.0, -.36, -.42), col=np.tile([.85, .8, .75], (len(F), 1))) for e in D]); lab.append(["new, opened"] + [""] * 4)
    sheet(rows, O + "/right.png", lab)
