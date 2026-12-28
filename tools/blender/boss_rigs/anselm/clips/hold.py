"""Does a hand that is meant to hold really hold? Every picture, not every fifth: palm and five fingers against the wood where the hand is (rings and all), the four fingers' ends at least 75 degrees round it one way, the thumb's 45 the other way, and every finger's last joint by itself on the wood, not only the finger as a whole. The worst picture counts.
python hold.py SLIM.npz FILM.npz GLAIVE.npz [HANDS.jpg picture ...]   exit 1 if a picture fails"""
import os, sys
import numpy as np
z, f, g = (dict(np.load(p)) for p in sys.argv[1:4]); D, sh = f["D"].astype(float), f["shaft"].astype(float); cols = [str(c) for c in f["cols"]]; P, F, I, w = z["P"].astype(float), z["F"], z["I"].astype(int), z["w"].astype(float); fps = int(f["fps"]); T5 = ("Thumb", "Index", "Middle", "Ring", "Little")
# the pole: its middle line and its real thickness along it
L = g["line"].astype(float); L = np.vstack([L, L[-1] + (L[-1] - L[-2]) * .6]); seg = np.diff(L, axis=0); far = np.r_[0, np.cumsum(np.linalg.norm(seg, axis=1))]


def polar(Y):
    """along the pole, away from its middle, which way round"""
    t = np.clip(((Y[:, None] - L[:-1]) * seg).sum(2) / (seg ** 2).sum(1), 0, 1); q = Y[:, None] - L[:-1] - t[..., None] * seg; d = np.linalg.norm(q, axis=2); k = d.argmin(1); r = np.arange(len(Y)); u = seg[k] / np.linalg.norm(seg[k], axis=1)[:, None]; a = np.cross(u, (1.0, .3, 0)); a /= np.linalg.norm(a, axis=1)[:, None]; b = np.cross(u, a); v = q[r, k]
    return far[k] + t[r, k] * np.linalg.norm(seg[k], axis=1), d[r, k], np.degrees(np.arctan2((v * b).sum(1), (v * a).sum(1)))


s, d, _ = polar(g["P"].astype(float)); edges = np.arange(0, far[-1], .04); thick = np.array([np.percentile(d[(np.abs(s - e) < .04) & (d < .30)], 90) if ((np.abs(s - e) < .04) & (d < .30)).sum() > 5 else np.nan for e in edges]); thick = np.interp(edges, edges[~np.isnan(thick)], thick[~np.isnan(thick)]); wood = lambda s: np.interp(s, edges, thick)
if __name__ == "__main__": print("the pole's thickness (radius) from butt to blade:", " ".join("%.2f:%.3f" % (e, t) for e, t in zip(edges[::6], thick[::6])))
held = lambda n: (w * (I == cols.index(n))).sum(1); fail = 0
for j, side in enumerate(("Right", "Left")):
    N = {n: np.flatnonzero(sum(held("%s%s%d" % (side, n, k)) for k in (2, 3)) > .7) for n in T5}; tip = {n: np.flatnonzero(held("%s%s3" % (side, n)) > .8) for n in T5}; palm = np.flatnonzero(held("Sk_%sHand" % side) > .8); rows = []
    for i in np.flatnonzero(f["on"][:, j] > .98):
        S = sh[i]; at = lambda v: (sum(w[v, q, None] * np.einsum("nij,nj->ni", D[i][I[v, q]], np.c_[P[v], np.ones(len(v))]) for q in range(4)) - S[:, 3]) @ S[:, :3]; gap = []; ways = []; ends = []
        for n in T5: s, d, a = polar(at(N[n])); q = d - wood(s); gap.append(np.percentile(q, 3)); near = q < .05; e = at(tip[n]); se, de, ae = polar(e); ends.append(np.percentile(de - wood(se), 3)); ways.append(np.degrees(np.angle(np.exp(1j * np.radians(ae)).mean())) if near.any() else np.nan)
        s, d, a = polar(at(palm)); q = d - wood(s); k = q < np.percentile(q, 5); pw = np.degrees(np.angle(np.exp(1j * np.radians(a[k])).mean())); turn = [(x - pw + 180) % 360 - 180 for x in ways]; way = np.sign(np.nanmean(turn[1:])); turn = [way * x for x in turn]; A, B = at(tip["Thumb"]), at(np.r_[N["Index"], N["Middle"]]); over = min(np.linalg.norm(B - p, axis=1).min() for p in A[::9]); rows.append([i, np.percentile(q, 3), *gap, *turn, over, np.median(s[k]), *ends])
    if not rows: continue
    r = np.array(rows); os.environ.get("HOLD") and np.save(os.environ["HOLD"] + side + ".npy", r); names = ["palm", *T5]; bad = (np.abs(r[:, 1:7]) > .03).any(1) | np.isnan(r[:, 7:12]).any(1) | (r[:, 8:12] < 75).any(1) | (r[:, 7] > -45) | (np.abs(r[:, 14:19]) > .03).any(1); fail += bad.sum(); print("   why:", {"%s %s" % (n, w): int(c.sum()) for k, n in enumerate(names) for w, c in (("off", r[:, 1 + k] > .03), ("sunk in", r[:, 1 + k] < -.03)) if c.any()}, "a finger round under 75 degrees", int((r[:, 8:12] < 75).any(1).sum()), "thumb under 45", int((r[:, 7] > -45).sum()), {"end of the %s off or sunk in" % n: int((np.abs(r[:, 14 + k]) > .03).sum()) for k, n in enumerate(T5) if (np.abs(r[:, 14 + k]) > .03).any()}); print("%s: %d pictures meant to hold, %d fail" % (side, len(r), bad.sum()), "at", " ".join("%.1f" % (x / fps) for x in r[bad, 0][::5]))
    for k, n in enumerate(names): c = r[:, 1 + k]; print("   %-7s off the wood: typical %6.3f, farthest %6.3f at %.2f s, deepest %6.3f at %.2f s" % (n, np.median(c), c.max(), r[c.argmax(), 0] / fps, c.min(), r[c.argmin(), 0] / fps) + ("" if k == 0 else "; its end stands round from the palm by typically %4.0f degrees (%.0f to %.0f)" % (np.nanmedian(r[:, 6 + k]), np.nanmin(r[:, 6 + k]), np.nanmax(r[:, 6 + k]))))
    print("   last joints off the wood, farthest / deepest:", ", ".join("%s %.3f / %.3f" % (n, r[:, 14 + k].max(), r[:, 14 + k].min()) for k, n in enumerate(T5)))
    print("   thumb to index or middle finger: typical %.3f, most %.3f at %.2f s; hand between %.2f and %.2f along the pole" % (np.median(r[:, 12]), r[:, 12].max(), r[r[:, 12].argmax(), 0] / fps, r[:, 13].min(), r[:, 13].max()))
if len(sys.argv) > 4:
    sys.path[:0] = ["C:/Users/disha/AsurasPath/work/boss_rigs/lib"]; from lab import draw; from PIL import Image, ImageDraw
    side = "Right"; v = np.flatnonzero(sum(held(c) for c in cols if c.startswith(side) and c[len(side):-1] in T5 or c == "Sk_RightHand") > .5); new = np.full(len(P), -1); new[v] = np.arange(len(v)); t = F[np.isin(F, v).all(1)]; Z = 330; pics = [int(x) for x in sys.argv[5:]]; o = Image.new("RGB", (Z * 5, Z * len(pics)))
    for r, i in enumerate(pics):
        S = sh[i]; X = (sum(w[v, q, None] * np.einsum("nij,nj->ni", D[i][I[v, q]], np.c_[P[v], np.ones(len(v))]) for q in range(4)) - S[:, 3]) @ S[:, :3]; m = X.mean(0); G = g["P"].astype(float); T = np.vstack([new[t], g["T"] + len(v)]); c = np.r_[np.full(len(t), .85), np.full(len(g["T"]), .3)][:, None].repeat(3, 1); s_, _, _ = polar(m[None]); u = L[np.searchsorted(far, s_[0]) - 1]; ax = seg[min(np.searchsorted(far, s_[0]) - 1, len(seg) - 1)]; ax = ax / np.linalg.norm(ax); a = np.cross(ax, (1, .3, 0)); a /= np.linalg.norm(a); b = np.cross(ax, a)
        for k, e in enumerate((a, b, -a, -b, a + ax)): im = np.asarray(draw(np.vstack([X, G]), T, e, size=Z, span=.9, centre=m, col=c, cull=False)); im = im * 255 if im.dtype.kind == "f" and im.max() <= 1.01 else im; o.paste(Image.fromarray(im.astype("u1")[..., :3]), (k * Z, r * Z))
        ImageDraw.Draw(o).text((5, r * Z + 5), "%.2f s" % (i / fps), fill=(0, 0, 0))
    o.save(sys.argv[4], quality=90)
sys.exit(1 if fail else 0)
