"""The left hand holds a bead of the larger necklace: thumb, index and middle finger open just so far that they lie on the bead instead of in it. The hand, the beads and everything else stay as posed.
python bead_fingers.py POSED.npz OUT.npz BODY.npz HANDS.npz 6.9-11.5      BODY: the finished body (skin, holds, beads); HANDS: hands_form1_thumb.npz (the way each finger bends)
python bead_fingers.py rest POSED.npz OUT.npz BODY.npz HANDS.npz [6.9-11.5]      the free hand stops looking like a claw: ring and little finger closer to the palm and to each other; without a time the whole clip"""
import sys
import numpy as np
from scipy.spatial.transform import Rotation as R
FPS, IN, MOST = 30, .006, 16.      # the skin of a finger's end may press this far into the bead; no finger opens further than MOST degrees: a hand with one finger stuck out looks worse than a fingertip in a bead for a moment


def main(posed, out, body, hands, span):
    f = dict(np.load(posed)); D = f["D"].astype(float); b, z = np.load(body), np.load(hands); al = [str(x) for x in b["names"]] + [str(x) for x in b["order"]]; W, P = b["W"], b["P"].astype(float); col = lambda n: al.index("Sk_" + n) if "Sk_" + n in al else al.index(n); i0, i1 = (int(round(float(v) * FPS)) for v in span.split("-")); beads = []
    for n in range(1, 18): c = al.index("Bead%02d" % n); v = P[W[:, c] > .9]; m = (v.min(0) + v.max(0)) / 2; beads.append((c, m, np.median(np.linalg.norm(v - m, axis=1))))
    names = [str(x) for x in z["names"]]
    for k, name in enumerate(("Thumb", "Index", "Middle", "Ring", "Little")):
        c = [col("Left%s%d" % (name, j)) for j in (1, 2, 3)]; chain = [col("LeftHand"), *c]; at = [z["Left_heads"][names.index("%s%d" % (name, j))] for j in (1, 2, 3)]; ax = z["Left_axes"][k] / np.linalg.norm(z["Left_axes"][k]); skins = [(q, P[W[:, q] > .7][::3]) for q in c[1:]]
        def turn(i, x):
            G = D[i].copy(); p = chain[0]
            for q, a, share in zip(c, at, (1, .5, .3)): T = G[p, :, :3] @ R.from_rotvec(ax * np.radians(x * share)).as_matrix() @ D[i, p, :, :3].T @ D[i, q, :, :3]; G[q, :, 3] = G[p, :, :3] @ a + G[p, :, 3] - T @ a; G[q, :, :3] = T; p = q
            return G
        def gap(i, x): G = turn(i, x); Y = np.vstack([v @ G[q, :, :3].T + G[q, :, 3] for q, v in skins]); return min(np.linalg.norm(Y - (D[i, h, :, :3] @ m + D[i, h, :, 3]), axis=1).min() - r for h, m, r in beads)
        rest = turn(i0, 0.0); assert np.abs(rest[c] - D[i0, c]).max() < 2e-3, "other joint places than the clip's: %.4f" % np.abs(rest[c] - D[i0, c]).max()
        tries = np.arange(0, 62, 2.0); need = np.zeros((i1 - i0, 2)); before = np.array([gap(i, 0) for i in range(i0, i1)])
        for w, sign in enumerate((1, -1)):
            for i in range(i0, i1): need[i - i0, w] = next((x for x in tries if gap(i, sign * x) >= -IN), 99.) if before[i - i0] < -IN else 0
        w = need.sum(0).argmin(); sign = (1, -1)[w]; x = need[:, w]; x = np.minimum(x, MOST)
        wide = np.array([x[max(j - 3, 0):j + 4].max() for j in range(len(x))]); g = np.exp(-.5 * (np.arange(-6, 7) / 2.5) ** 2); g /= g.sum(); x = np.convolve(np.pad(wide, 6, mode="edge"), g, "valid"); e = np.clip(np.minimum(np.arange(len(x)), np.arange(len(x))[::-1]) / 6, 0, 1); x *= e * e * (3 - 2 * e); after = np.array([gap(i, sign * v) for i, v in zip(range(i0, i1), x)])
        for i, v in zip(range(i0, i1), x): D[i] = turn(i, sign * v)
        print("%-6s opens by at most %2.0f degrees; in the bead before %.3f, now %.3f; off the bead while it holds (typical) %.3f" % (name, x.max(), max(-before.min(), 0), max(-after.min(), 0), np.median(after[(before < -IN)]) if (before < -IN).any() else np.nan), flush=True)
    f["D"] = D.astype("f4"); np.savez_compressed(out, **f); print("written", out)


# how a resting hand closes, first joint to last, in degrees on top of the sculpted hand (three viewers, 26 Dec: stiff, spread fingers read as a claw); sideways each lies beside its neighbour, the tips a little nearer than the knuckles
REST = {"Middle": (15., 12., 8.), "Index": (9., 6., 4.), "Ring": (21., 18., 11.), "Little": (27., 22., 13.)}; WIDE = .056; BESIDE = {"Index": "Middle", "Ring": "Middle", "Little": "Ring"}
HELD = ("Index", "Middle")      # with the thumb they hold the bead: where a bead lies at them they stay as posed


def rest(posed, out, body, hands, span=None):
    f = dict(np.load(posed)); D = f["D"].astype(float); b, z = np.load(body), np.load(hands); al = [str(x) for x in b["names"]] + [str(x) for x in b["order"]]; W, P = b["W"], b["P"].astype(float); col = lambda n: al.index("Sk_" + n) if "Sk_" + n in al else al.index(n); names = [str(x) for x in z["names"]]; n = len(D); i0, i1 = (int(round(float(v) * FPS)) for v in span.split("-")) if span else (0, n)
    at = {(k, j): z["Left_heads"][names.index("%s%d" % (k, j))] for k in REST for j in (1, 2, 3)}; ax = {k: z["Left_axes"][1 + i] / np.linalg.norm(z["Left_axes"][1 + i]) for i, k in enumerate(("Index", "Middle", "Ring", "Little"))}; balls = []; way = at["Middle", 2] - at["Middle", 1]; hand = col("LeftHand")
    for q in range(1, 18): c = al.index("Bead%02d" % q); v = P[W[:, c] > .9]; m = (v.min(0) + v.max(0)) / 2; balls.append((c, m, np.median(np.linalg.norm(v - m, axis=1))))
    skin = {(k, j): P[W[:, col("Left%s%d" % (k, j))] > .7][::3] for k in REST for j in (1, 2, 3)}; flat = np.cross(way, ax["Middle"]); flat /= np.linalg.norm(flat); side = dict.fromkeys(REST, 0.)      # flat: straight out of the back of the hand
    def turn(i, k, share):      # share 0: as posed, 1: resting
        G, p, bend = {}, D[i, hand], REST[k]; prev = hand
        for j in (1, 2, 3):
            c = col("Left%s%d" % (k, j)); now = R.from_matrix(D[i, prev, :, :3].T @ D[i, c, :, :3]); want = R.from_rotvec(ax[k] * np.radians(bend[j - 1])); want = R.from_rotvec(flat * np.radians(side[k])) * want if j == 1 else want
            r = (R.from_rotvec((want * now.inv()).as_rotvec() * share) * now).as_matrix(); T = p[:, :3] @ r; G[c] = np.c_[T, p[:, :3] @ at[k, j] + p[:, 3] - T @ at[k, j]]; p, prev = G[c], c
        return G
    def gap(i, k, share): G = turn(i, k, share); Y = np.vstack([skin[k, j] @ G[col("Left%s%d" % (k, j))][:, :3].T + G[col("Left%s%d" % (k, j))][:, 3] for j in (1, 2, 3)]); return min(np.linalg.norm(Y - (D[i, h, :, :3] @ m + D[i, h, :, 3]), axis=1).min() - r for h, m, r in balls)
    end = lambda G, k: G[col("Left%s3" % k)][:, :3] @ skin[k, 3].mean(0) + G[col("Left%s3" % k)][:, 3]; new = D.copy(); mid = (i0 + i1) // 2; done = {}
    for k in REST:
        first = np.array([gap(i, k, 0.) for i in range(i0, i1)]); share = np.ones(i1 - i0)
        if k in HELD and first.min() < .03: print("%-6s holds a bead and stays" % k); done[k] = end(D[mid], k); continue
        if k in BESIDE:
            n_ = BESIDE[k]; across = D[mid, hand, :, :3] @ ax["Middle"]; want_ = np.sign((at[k, 1] - at[n_, 1]) @ ax["Middle"]) * WIDE; side[k] = min(np.arange(-14, 14.5, .5), key=lambda a: (side.__setitem__(k, a), abs((end(turn(mid, k, 1.), k) - done[n_]) @ across - want_) + .0002 * abs(a))[1]); print("%-6s goes %+.1f degrees sideways, its tip lies %.3f beside the %s finger's" % (k, side[k], abs((end(turn(mid, k, 1.), k) - done[n_]) @ across), n_.lower()))
        done[k] = end(turn(mid, k, 1.), k)
        for i in range(i0, i1): share[i - i0] = next((x for x in np.arange(1, -.01, -.1) if gap(i, k, x) >= min(-IN, first[i - i0])), 0.)
        low = np.array([share[max(j - 4, 0):j + 5].min() for j in range(len(share))]); g = np.hanning(11)[1:-1]; g /= g.sum(); share = np.convolve(np.pad(low, 4, mode="edge"), g, "valid"); share = np.minimum(share, 1)
        if span: e = np.clip(np.minimum(np.arange(len(share)), np.arange(len(share))[::-1]) / 8, 0, 1); share *= e * e * (3 - 2 * e)
        for i, x in zip(range(i0, i1), share):
            for c, M in turn(i, k, x).items(): new[i, c] = M
        print("%-6s rests by %.1f to %.1f of the way; nearest bead before %+.3f, now %+.3f" % (k, share.min(), share.max(), first.min(), min(gap(i, k, x) for i, x in zip(range(i0, i1), share))))
    tip = lambda M, k: skin[k, 3].mean(0) @ M[:, col("Left%s3" % k), :, :3].transpose(0, 2, 1) + M[:, col("Left%s3" % k), :, 3]; ks = ["Index", "Middle", "Ring", "Little"]; say = lambda M: " ".join("%s-%s %.3f" % (a, b_, np.median(np.linalg.norm(tip(M, a) - tip(M, b_), axis=1))) for a, b_ in zip(ks, ks[1:])); print("fingertips apart, before:", say(D[i0:i1]), "| now:", say(new[i0:i1]))
    assert np.abs(np.delete(new - D, [col("Left%s%d" % (k, j)) for k in REST for j in (1, 2, 3)], axis=1)).max() == 0 and np.abs(np.linalg.det(new[:, hand:, :, :3]) - 1).max() < 1e-3, "something else moved"
    f["D"] = new.astype("f4"); np.savez_compressed(out, **f); print("written", out)


if __name__ == "__main__": rest(*sys.argv[2:]) if sys.argv[1] == "rest" else main(*sys.argv[1:6])
