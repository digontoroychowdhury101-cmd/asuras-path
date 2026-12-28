"""Fingers that do not flick. A posed clip whose fingers were closed on the wood picture by picture may close two different ways in turn. Here every finger gets one way through time: in each picture one of the closings the clip itself knows
(and steps between them), chosen so that it lies on the wood and turns as little as possible from picture to picture; then smoothed. Body, arms, hands and polearm stay as they are.
python calm_fingers.py POSED.npz OUT.npz [--left 17.3-19.9] [--slide 10.93-11.93] [--loop]   or   --ease Right=0.27-0.60
   --left: only there the left hand's fingers may change (elsewhere they hold a bead or hang).  --slide: there ring and little finger of the right hand give by a quarter while the wood runs through the hand
   --loop: a repeating clip, its last picture is its first again. Right hand only; the fingers meet at the seam
   --ease: nothing but this: the hand goes from its first to its last closing in that time in one movement (for a hand that lets go and was open from one picture to the next)"""
import argparse, json, os, sys
import numpy as np
from scipy.spatial.transform import Rotation as R, Slerp
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE); from grip_gate import T5, FPS, LOOSE, TIP, polar, runs
TURN, MOST = 5.0, 11.0      # degrees a finger joint may turn in a picture without cost; from here on it gets dear


def between(a, b, t):
    """each joint of a finger turned the share t of the way from a to b"""
    return np.array([(R.from_matrix(x) * R.from_rotvec(t * (R.from_matrix(x).inv() * R.from_matrix(y)).as_rotvec())).as_matrix() for x, y in zip(a, b)])


def apart(A, B): return np.degrees(np.arccos(np.clip((np.einsum("...ij,...ij->...", A, B) - 1) / 2, -1, 1)))


def path(cost, step):
    """the cheapest way: cost picture x choice, step choice x choice"""
    best, back = cost[0].copy(), []
    for c in cost[1:]: s = best[:, None] + step; k = s.argmin(0); back.append(k); best = s[k, np.arange(len(k))] + c
    way = [int(best.argmin())]
    for k in back[::-1]: way.append(int(k[way[-1]]))
    return np.array(way[::-1])


def whole(cost, step, loop):
    """the way through the clip, and the same with six pictures more at both ends: held at the ends, or, in a repeating clip, run on over the seam"""
    n = len(cost)
    if not loop: w = path(cost, step); return w, np.pad(w, 6, "edge")
    w = path(np.tile(cost, (3, 1)), step); return w[n:2 * n], w[n - 6:2 * n + 6]


def ease(rel, s0, s1):
    """from the closing at picture s0 to the one at s1, slow at both ends"""
    assert 0 <= s0 < s1 < len(rel), "outside the clip"; Y = rel.copy()
    for i in range(s0, s1): t = (i - s0) / (s1 - s0); Y[i] = between(rel[s0], rel[s1], t * t * (3 - 2 * t))
    return Y


def put(D, Y, chain, c, at, i0, i1):
    """one finger's closings into the clip, joint after joint from the hand outwards; a repeating clip's last picture takes the first"""
    for i in range(i0, i1):
        p = chain[0]
        for q, r, x in zip(c, Y[(i - i0) % len(Y)], at): T = D[i, p, :, :3] @ r; D[i, q, :, 3] = D[i, p, :, :3] @ x + D[i, p, :, 3] - T @ x; D[i, q, :, :3] = T; p = q


def told(side, name, M, w, rel, Y, i0, i1, loop):
    j = apart(np.concatenate([Y[1:], Y[:1]]) if loop else Y[1:], Y if loop else Y[:-1]).max(1); b = apart(rel[i0 + 1:i1], rel[i0:i1 - 1]).max(1); print("%-5s %-6s %2d closings known, %3d used | most turn in a picture: before %3.0f, now %3.0f at %.2f s" % (side, name, M, len(set(w)), b.max(), j.max(), (j.argmax() + i0 + 1) / FPS), flush=True)


def main():
    a = argparse.ArgumentParser(); a.add_argument("posed"); a.add_argument("out"); a.add_argument("--left"); a.add_argument("--slide"); a.add_argument("--loop", action="store_true"); a.add_argument("--ease"); a = a.parse_args(); hand, when = a.ease.split("=") if a.ease else (None, None); assert hand in (None, "Right", "Left") and not (hand and (a.loop or a.left or a.slide)), "--ease Right=from-to, alone"; assert not (a.loop and (a.left or a.slide)), "--loop goes with neither --left nor --slide"; f = dict(np.load(a.posed)); D, K = f["D"].astype(float), f["K"].astype(float); z = dict(np.load(os.path.join(HERE, "gate_data.npz"))); N = len(D); cols = {str(c): i for i, c in enumerate(z["cols"])}; col = lambda n: cols.get("Sk_" + n, cols.get(n)); L = z["line"]; wood = lambda s: np.interp(s, z["edges"], z["thick"]); span = lambda t: tuple(int(round(float(v) * FPS)) for v in t.split("-")) if t else None
    for side in ("Right", "Left"):
        i0, i1 = (0, N) if side == "Right" else (span(a.left) or (0, 0)); i1 = min(i1, N - a.loop)
        if hand: i0, i1 = (0, N) if side == hand else (0, 0)
        if i1 <= i0: continue
        H = D[:, col(side + "Hand")]; palm = np.zeros(N); pw = np.zeros(N); into = lambda i, X: (X - K[i, :3, 3]) @ K[i, :3, :3]
        for i in range(i0, i1): s, d, w = polar(into(i, z[side + "_palm"] @ H[i, :, :3].T + H[i, :, 3]), L); palm[i] = np.median(d - wood(s)); pw[i] = np.angle(np.exp(1j * w).mean())
        ends = {}
        for k, name in enumerate(T5):
            c = [col("%s%s%d" % (side, name, j)) for j in (1, 2, 3)]; chain = [col(side + "Hand"), *c]; rel = np.stack([np.einsum("nji,njk->nik", D[:, p, :, :3], D[:, q, :, :3]) for p, q in zip(chain, c)], 1)
            at = []      # a joint's place at rest: the one point both neighbours carry alike
            for p, q in zip(chain, c): A = (D[:, p, :, :3] - D[:, q, :, :3]).reshape(-1, 3); b = (D[:, q, :, 3] - D[:, p, :, 3]).reshape(-1); at.append(np.linalg.lstsq(A, b, rcond=None)[0])
            if hand: Y, name, M, w = ease(rel, *span(when)), name, 0, []; put(D, Y, chain, c, at, 0, N); told(side, name, M, w, rel, Y, 0, N, False); continue
            pick = [rel[i0]]      # the closings this clip knows, each at least 8 degrees from the others
            for i in range(i0, i1, 2): m = min(apart(rel[i], p).max() for p in pick); m > 8 and len(pick) < 36 and pick.append(rel[i])
            pick = list(pick); more = [between(x, y, t) for n, x in enumerate(pick) for y in pick[:n] for t in (.33, .67)] if len(pick) < 9 else []; pick = np.array(pick + more[:60]); M = len(pick)
            def skin(tag):
                P, I, w = z[side + name + tag + "_P"], z[side + name + tag + "_I"].astype(int), z[side + name + tag + "_w"]; return np.c_[P, np.ones(len(P))], I, w
            S = {t: skin(t) for t in ("", "_end")}; cost = np.zeros((i1 - i0, M)); offs = np.zeros((i1 - i0, M)); sign = 1
            for i in range(i0, i1):
                far = palm[i] > .20; home = apart(pick, rel[i]).max(1)
                if far: cost[i - i0] = (home / 6) ** 2; continue
                for m in range(M):
                    G = D[i].copy(); p = chain[0]
                    for q, r, x in zip(c, pick[m], at): T = G[p, :, :3] @ r; G[q, :, 3] = G[p, :, :3] @ x + G[p, :, 3] - T @ x; G[q, :, :3] = T; p = q
                    Q = {t: into(i, sum(w[:, u, None] * np.einsum("nij,nj->ni", G[I[:, u]], P) for u in range(4))) for t, (P, I, w) in S.items()}; s, d, _ = polar(Q[""], L); s2, d2, w2 = polar(Q["_end"], L); off = np.percentile(d2 - wood(s2), 3); deep = np.percentile(d - wood(s), 3); way = np.degrees(np.angle(np.exp(1j * (np.angle(np.exp(1j * w2).mean()) - pw[i])))); offs[i - i0, m] = off
                    lim = (LOOSE if k > 2 else TIP) - .03; cost[i - i0, m] = (max(off - lim, 0) / .012) ** 2 + (max(-min(off, deep) - .03, 0) / .012) ** 2 + (max(off, 0) / .05) ** 2 * .3 + 1e-3 * m / M; ends[side, name, i, m] = way
            # which way round: as most pictures of the clip have it
            own = np.array([apart(pick, rel[i]).max(1).argmin() for i in range(i0, i1)]); W = np.array([[ends.get((side, name, i, m), np.nan) for m in range(M)] for i in range(i0, i1)]); ok = np.isfinite(W[:, 0]); want = np.degrees(np.angle(np.nanmean(np.exp(1j * np.radians(W[np.arange(len(W)), own][ok]))))) if ok.any() else 0; cost[ok] += np.maximum(np.abs((W[ok] - want + 180) % 360 - 180) - 55, 0) ** 2 / 100
            step = apart(pick[:, None], pick[None]).max(-1); step = (np.maximum(step - TURN, 0) / 4) ** 2 + (step / 12) ** 2 * .5; w, X = whole(cost, step, a.loop); X = pick[X]
            g = np.exp(-.5 * (np.arange(-6, 7) / 2.) ** 2); g /= g.sum(); Y = np.zeros_like(X[6:-6])      # smoothed over a fifth of a second
            for j in range(3):
                q = R.from_matrix(X[:, j]).as_quat(); [q.__setitem__(i, -q[i]) for i in range(1, len(q)) if q[i] @ q[i - 1] < 0]; Y[:, j] = R.from_quat(np.stack([np.convolve(q[:, u], g, "valid") for u in range(4)], 1)).as_matrix()
            if side == "Left": t = np.clip((np.arange(i0, i1) - i0) / 6, 0, 1); Y = np.array([between(rel[i], y, v) for i, y, v in zip(range(i0, i1), Y, t)])
            if a.slide and side == "Right" and k > 2:
                s0, s1 = span(a.slide); t = np.clip(np.minimum((np.arange(N) - s0) / 5, (s1 - np.arange(N)) / 5), 0, 1); Y = np.array([between(y, [np.eye(3)] * 3, .25 * v) if v else y for y, v in zip(Y, t)])
            put(D, Y, chain, c, at, i0, i1 + a.loop); told(side, name, M, w, rel, Y, i0, i1, a.loop)
    f["D"] = D.astype("f4"); np.savez_compressed(a.out, **f); print("written", a.out)


def test():
    c = np.full((20, 3), 5.0); c[:, 0] = 1; c[8, 0], c[8, 2] = 1.5, 0; s = np.array([[0, 9, 9], [9, 0, 9], [9, 9, 0.0]]); assert set(path(c, s)) == {0}; c[8:, 0] = 60; assert path(c, s)[-1] != 0; d = np.zeros((20, 3)); d[:10, 1:] = d[10:, 0] = 9; w, x = whole(d, s, True); assert w[0] == 0 and w[-1] != 0 and list(x) == list(w[-6:]) + list(w) + list(w[:6]); assert list(whole(d, s, False)[1][:7]) == [0] * 7; e = np.array([np.eye(3)] * 3); t = np.array([R.from_euler("x", 40, degrees=True).as_matrix()] * 3); assert np.allclose(apart(between(e, t, .25), e), 10); r = np.array([e] * 5 + [t] * 9); y = ease(r, 3, 11); assert np.allclose(y[3], e) and np.allclose(y[11:], t) and apart(y[1:], y[:-1]).max() < 40 * 1.6 / 8; print("ok")


if __name__ == "__main__": test() if len(sys.argv) < 2 else main()
