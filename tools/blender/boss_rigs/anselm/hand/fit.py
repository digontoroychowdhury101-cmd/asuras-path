"""Both new hands made ready for the body: left on its own bracer, right on the mirrored bracer of arm.py, whose edges are drawn onto hand and sleeve.
python fit.py OUTDIR (reads hand.npz, hand_rig.npz, right_rig.npz, bracer.npz) -> hands_form1.npz, fit.png"""
import sys
import numpy as np
sys.path.insert(0, "C:/Users/disha/AsurasPath/work/boss_rigs/lib")
from lab import load_skin, pose, rot, edges, stretch, draw, sheet
from right import normals, turns, off, SHAFT
from trace import joined, rim, graph, dijkstra
from arm import loops
from scipy.sparse import coo_matrix, diags
from scipy.sparse.linalg import splu
UP = "C:/Users/disha/AsurasPath/work/boss_rigs/anselm/up/out/Anselm_P1_%s.glb"; REACH = .16


def edge_line(P, F):
    """the wrist's open edge as pieces of line"""
    e, c = np.unique(np.sort(np.r_[F[:, :2], F[:, 1:], F[:, [2, 0]]], 1), axis=0, return_counts=True); e = e[c == 1]; return e[P[e].mean(1)[:, 1] > np.quantile(P[:, 1], .8)]


def soften(X, F, held, value, zero):
    """values given on some points, nought on others, smooth between"""
    e = edges(F); w = 1 / np.maximum(np.linalg.norm(X[e[:, 0]] - X[e[:, 1]], axis=1), 1e-4); A = coo_matrix((w, e.T), (len(X),) * 2); A = (A + A.T).tocsr(); L = diags(np.asarray(A.sum(1)).ravel()) - A; K = (L @ diags(1 / np.asarray(A.sum(1)).ravel()) @ L).tocsr()
    out = np.zeros((len(X), value.shape[1])); out[held] = value; fix = zero.copy(); fix[held] = True; out[~fix] = splu(K[~fix][:, ~fix].tocsc()).solve(np.asarray(-K[~fix][:, fix] @ out[fix])); return out


def to_bracer(X, F, side, d):
    k = np.flatnonzero(d["chunk"] == "Shen1_%sHand" % side); inv = joined(d["P"][k]); f = np.unique(inv, return_index=True)[1]; P, N, W = d["P"][k][f], d["N"][k][f], d["W"][k][f]; T = d["T"][np.isin(d["T"][:, 0], k)] - k[0]; T = inv[T]; T = T[(T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 0] != T[:, 2])]
    e = edge_line(P, T); mine = np.unique(edge_line(X, F)); q = X[mine]; a, b = P[e[:, 0]], P[e[:, 1]]; mid = P[np.unique(e)].mean(0); _, _, v = np.linalg.svd(P[np.unique(e)] - mid); up = v[2]
    flat = lambda p: (p - p.mean(0)) - ((p - p.mean(0)) @ up)[:, None] * up      # matched by direction round the wrist, so nothing slides along the edge
    Q, A, C = flat(q), a - mid, b - mid; A, C = A - (A @ up)[:, None] * up, C - (C @ up)[:, None] * up; t = np.linspace(0, 1, 9); along = A[:, None] + t[None, :, None] * (C - A)[:, None]; u = along / np.linalg.norm(along, axis=2, keepdims=True); Qn = Q / np.linalg.norm(Q, axis=1, keepdims=True); best = np.array([np.unravel_index((u @ n).argmax(), u.shape[:2]) for n in Qn])
    s, tt = e[best[:, 0]], t[best[:, 1]][:, None]; to = P[s[:, 0]] * (1 - tt) + P[s[:, 1]] * tt; n = N[s[:, 0]] * (1 - tt) + N[s[:, 1]] * tt; arm = list(d["names"]).index("Sk_%sLowerArm" % side); share = W[s[:, 0], arm][:, None] * (1 - tt) + W[s[:, 1], arm][:, None] * tt
    G, _ = graph(X, F); far = dijkstra(G, directed=False, indices=mine, min_only=True) > REACH; print("%-5s wrist: edge moved %.3f in the middle, %.3f at most; the bracer holds %.2f of it" % (side, np.median(np.linalg.norm(to - q, axis=1)), np.linalg.norm(to - q, axis=1).max(), share.mean()))
    X2 = X + soften(X, F, mine, to - q, far); low = np.clip(soften(X, F, mine, share, far), 0, 1)[:, 0]; N2 = normals(X2, F); N2[mine] = n; return X2, N2 / np.linalg.norm(N2, axis=1, keepdims=True), low


def right_bracer(z, hand, HN, low, d):
    """the mirrored bracer between the hand's edge and the sleeve's edge -> points, normals, shares of the body's joints"""
    X, F, XR, FR = z["X"], z["F"], z["XR"], z["FR"]; names = list(d["names"]); arm, palm = names.index("Sk_RightLowerArm"), names.index("Sk_RightHand"); bottom, own = z["low"], z["own"]
    S, O = FR[z["sleeve"]], FR[z["old"]]; pair = lambda f: np.unique(np.sort(np.r_[f[:, :2], f[:, 1:], f[:, [2, 0]]], 1), axis=0); both = np.intersect1d(*(pair(f) @ (1, 10 ** 6) for f in (S, O))); e = np.c_[both % 10 ** 6, both // 10 ** 6]
    top = max((np.unique(l) for l in loops(F) if not np.isin(np.unique(l), bottom).any()), key=len); mid = XR[np.unique(e)].mean(0); up = np.linalg.svd(XR[np.unique(e)] - mid)[2][2]; flat = lambda p: p - (p @ up)[:, None] * up
    Q, A, C = flat(X[top] - X[top].mean(0)), flat(XR[e[:, 0]] - mid), flat(XR[e[:, 1]] - mid); t = np.linspace(0, 1, 9); u = A[:, None] + t[None, :, None] * (C - A)[:, None]; u /= np.linalg.norm(u, axis=2, keepdims=True); best = np.array([np.unravel_index((u @ n).argmax(), u.shape[:2]) for n in Q / np.linalg.norm(Q, axis=1, keepdims=True)]); s, tt = e[best[:, 0]], t[best[:, 1]][:, None]; to = XR[s[:, 0]] * (1 - tt) + XR[s[:, 1]] * tt
    held = np.r_[bottom, top]; move = np.r_[hand[own] - X[bottom], to - X[top]]; print("right bracer: lower edge moved %.3f, upper edge %.3f in the middle, %.3f at most" % (np.linalg.norm(move[:len(bottom)], axis=1).max(), np.median(np.linalg.norm(move[len(bottom):], axis=1)), np.linalg.norm(move[len(bottom):], axis=1).max()))
    none = np.zeros(len(X), bool); X2 = X + soften(X, F, held, move, none); N = normals(X2, F); N[bottom] = HN[own]
    k = np.flatnonzero(d["chunk"] == "Shen1_RightLowerArm"); f = np.unique(joined(d["P"][k]), return_index=True)[1]; WR = d["W"][k][f]; G, _ = graph(X2, F); up_ = dijkstra(G, directed=False, indices=top, min_only=True); down = dijkstra(G, directed=False, indices=bottom, min_only=True)
    share = lambda far, reach: np.clip(1 - far / reach, 0, 1) ** 2 * (3 - 2 * np.clip(1 - far / reach, 0, 1)); W = np.zeros((len(X), len(names))); a = share(down, .12); j = np.argmin(np.linalg.norm(X2[:, None] - X2[bottom][None], axis=2), 1); W[:, palm] = a * (1 - low[own][j]); b = share(up_, .12) * (a == 0); j = np.argmin(np.linalg.norm(X2[:, None] - X2[top][None], axis=2), 1); edge = WR[s[:, 0]] * (1 - tt) + WR[s[:, 1]] * tt; W = W * (1 - b)[:, None] + b[:, None] * edge[j]; W[:, arm] += 1 - W.sum(1); n = d["N"][k][f]; N[top] = n[s[:, 0]] * (1 - tt) + n[s[:, 1]] * tt
    return X2, N / np.linalg.norm(N, axis=1, keepdims=True), four(W)


def four(W): o = np.argsort(-W, 1)[:, 4:]; W = W.copy(); np.put_along_axis(W, o, 0, 1); return W / W.sum(1, keepdims=True)


if __name__ == "__main__":
    O = sys.argv[1]; raw = np.load(O + "/hand.npz"); body = {c: load_skin(UP % c) for c in "AB"}; out = {}
    for side, file in (("Left", "hand_rig"), ("Right", "right_rig")):
        z = np.load(O + "/%s.npz" % file); X, F = z["X"], z["F"]; 
        if side == "Left": X2, N2, low = to_bracer(X, F, side, body["B"])
        else: X2, N2 = X, normals(X, F); br = np.load(O + "/bracer.npz"); BP, BN, BW = right_bracer(br, X2, N2, low, body["A"]); out.update(Bracer_P=BP, Bracer_N=BN, Bracer_W=BW, Bracer_T=br["F"], Bracer_ids=br["ids"], Bracer_corners=br["T"])
        B = four(np.c_[z["B"] * (1 - low)[:, None], low]); w = raw["weld"]; T = raw["T"] if side == "Left" else raw["T"][:, ::-1]
        out.update({side + "_" + k: v for k, v in dict(P=X2[w], N=N2[w], UV=raw["UV"], T=T, W=B[w], X=X2, F=F, B=B, heads=z["heads"], axes=z["axes"], side=z["side"] if side == "Right" else np.array([np.cross(z["axes"][i], z["heads"][2 + 3 * i] - z["heads"][1 + 3 * i]) / np.linalg.norm(z["heads"][2 + 3 * i] - z["heads"][1 + 3 * i]) for i in range(5)]), tips=z["tips"], radius=z["radius"]).items()})
    z = np.load(O + "/right_rig.npz"); names = [str(n) for n in z["names"]]; par = list(z["parent"]); np.savez(O + "/hands_form1.npz", names=names, parent=par, closed=z["closed"], **out)
    # pictures: his own colours, bracers on, open and closed
    tex = np.load("C:/Users/disha/AsurasPath/work/shen_import/tex_p1_color.npy") / 255.0; gl = np.load(O + "/glaive.npz"); a = z["closed"]; opened = np.array([-10, -10, -15, 0] + [-15, -32, -18, 0] * 4 + [0.0]); rows, lab = [], []
    for side in ("Right", "Left"):
        X, F, B, H = (out[side + "_" + k] for k in ("X", "F", "B", "heads")); A = body["A"]; arm = A["chunk"][A["T"][:, 0]] == "Shen1_%sLowerArm" % side; c = H[0] + (0, -.12, -.03)
        near = arm & (np.linalg.norm(A["P"][A["T"]].mean(1) - H[0], axis=1) < .55); w = raw["weld"]; T = out[side + "_T"]; E = edges(F); L = np.linalg.norm(X[E[:, 0]] - X[E[:, 1]], axis=1) > .004
        for what, ang in (("open", opened), ("as sculpted", opened * 0), ("closed", a)):
            q = pose(X, np.c_[B[:, 0] + B[:, 16], B[:, 1:16]], names, par, H, turns(ang, out[side + "_axes"], out[side + "_side"])); r = stretch(X, q, E)[L]; print("%-5s %-11s stretch worst %.2f, over 1.5: %d of %d, shortest %.2f" % (side, what, r.max(), (r > 1.5).sum(), len(r), r.min()), "" if side == "Left" or what != "closed" else "| skin in the wood at most %.3f" % max(0, SHAFT - off(q, gl["line"]).min()))
            V, TT, uvc = [q[w]], [T], [raw["UV"][T]]
            if side == "Right": V.append(BP); TT.append(br["F"] + len(w)); uvc.append(A["UV"][br["T"]][:, ::-1]); near = np.zeros(len(near), bool); near[np.flatnonzero(arm)[:len(br["sleeve"])][br["sleeve"]]] = True
            V.append(A["P"]); TT.append(A["T"][near] + sum(map(len, V[:-1]))); uvc.append(A["UV"][A["T"][near]]); V, TT, uvc = map(np.vstack, (V, TT, uvc)); rows.append([draw(V, TT, e, size=430, span=.85, centre=c, tex=tex, UVc=uvc) for e in ((0, 0, -1), (1, 0, 0), (-1, 0, 0), (0, 0, 1), (0, -1, .1))]); lab.append([side + ", " + what] + [""] * 4)
    sheet(rows, O + "/fit.png", lab)
