"""Draws the skeleton test in grey: three quarters from the front, from the side, and close on the hands. Movement only, no colour.
python draw.py slim BODY.npz SLIM.npz, then python draw.py SLIM.npz FILM.npz GLAIVE.npz OUTDIR [first last step] -> OUTDIR/0000.jpg ...   (film.py ... cloth writes FILM.npz; needs lab.py beside it or in work/boss_rigs/lib)"""
import os, sys
from multiprocessing import Pool
import numpy as np
from PIL import Image, ImageDraw
sys.path[:0] = [os.path.dirname(os.path.abspath(__file__)), "C:/Users/disha/AsurasPath/work/boss_rigs/lib"]
from lab import draw
SIZE = 560
SHOW = [(0, "open hand, closes finger by finger"), (2.7, "takes the pole with the other hand"), (4.6, "one hand holds alone"), (6.4, "and gives it back"), (7.7, "the pole turns and slides through the fist"), (10.4, "shrug"), (11.3, "looks round"), (12.8, "deep lunge"), (16.3, "kneels and rises")]


def slim(body, out):
    """what drawing needs of BODY.npz: the four joints of a point instead of a column for each of 178"""
    z = np.load(body); W = z["W"]; I = np.argsort(-W, axis=1)[:, :4]; np.savez_compressed(out, P=z["P"].astype("f4"), F=z["F"].astype("i4"), who=z["who"], I=I.astype("i2"), w=np.take_along_axis(W, I, 1))


def start(body, film, glaive):
    global b, f, g, K, col, I, weights, hips, near
    b = dict(np.load(body)); z = np.load(film); f = {k: z[k] for k in ("D", "shaft", "on", "cols", "fps")}; g = dict(np.load(glaive)); cols = [str(x) for x in f["cols"]]
    more = int(b["I"].max()) + 1 - len(cols)      # a clip from before the jaw and the lids: they ride on the skull
    if more > 0: assert more == 5, "%d joints missing in the clip" % more; f["D"] = np.concatenate([f["D"], f["D"][:, [cols.index("Skull")] * more]], 1); cols += ["Jaw", "RightUpperLid", "LeftUpperLid", "RightLowerLid", "LeftLowerLid"]
    I, weights, P = b["I"], b["w"], b["P"]; held = lambda n: (weights * (I == cols.index(n))).sum(1); at = {n: P[held(n) > .5].mean(0) for n in ("Sk_LeftHand", "Sk_RightHand", "Sk_LowerTorso")}
    k = {n: cols.index(n) for n in at}; go = lambda n: np.einsum("fij,j->fi", f["D"][:, k[n], :, :3], at[n]) + f["D"][:, k[n], :, 3]; soft = lambda x, w: np.stack([np.convolve(np.pad(c, w, "edge"), np.hanning(2 * w + 3)[1:-1] / np.hanning(2 * w + 3)[1:-1].sum(), "valid") for c in x.T], 1)
    hips = soft(go("Sk_LowerTorso"), 20); hips[:, 1] = hips[0, 1]; t = np.arange(len(hips)) / f["fps"]; left = np.clip(np.minimum((7.6 - t) / .5, 1), 0, 1)[:, None]; left[t < 0] = 1; near = soft(left * go("Sk_LeftHand") + (1 - left) * go("Sk_RightHand"), 5)
    who = np.char.lower(b["who"].astype(str)); hand = (weights * np.isin(I, [i for i, n in enumerate(cols) if any(x in n for x in ("Hand", "Thumb", "Index", "Middle", "Ring", "Little")) and not n.startswith("Cl")])).sum(1)[b["F"]].mean(1) > .5; pale = np.char.find(who, "head") >= 0; hair = (np.char.find(who, "hair") >= 0) | (np.char.find(who, "beard") >= 0); bead = np.char.find(who, "bead") >= 0; v = np.full(len(b["F"]), .50); v[pale] = .74; v[hair] = .86; v[bead] = .26; v[hand] = .82; col = np.repeat(np.r_[v, np.full(len(g["T"]), .33)][:, None], 3, 1)


def one(a):
    i, path = a; D = f["D"][i]; P = b["P"]; Q = np.zeros_like(P)
    for j in range(4): M = D[I[:, j]]; Q += weights[:, j, None] * (np.einsum("nij,nj->ni", M[:, :, :3], P) + M[:, :, 3])
    S = f["shaft"][i]; A = np.vstack([Q, g["P"] @ S[:3, :3].T + S[:3, 3]]); T = np.vstack([b["F"], g["T"] + len(Q)]); c = hips[i] + (0, .55, 0); out = Image.new("RGB", (SIZE * 3, SIZE), "white"); t = i / float(f["fps"])
    for k, (eye, span, mid) in enumerate((((-.45, .12, -1), 9.6, c), ((-1, .08, .05), 9.6, c), ((-.35, .15, -1) if t < 2.9 else (-.7, .25, -1), 2.3, near[i]))):
        im = np.asarray(draw(A, T, eye, size=SIZE, span=span, centre=mid, col=col, cull=False)); im = im * 255 if im.dtype.kind == "f" and im.max() <= 1.01 else im; out.paste(Image.fromarray(im.astype("u1")[..., :3]), (SIZE * k, 0))
    d = ImageDraw.Draw(out); y = SIZE / 2 + (hips[i][1] + .55 + 3.24) / 9.6 * SIZE; d.text((8, 8), "%.1f s   %s" % (t, [w for s, w in SHOW if s <= t][-1]), fill=(20, 20, 20))
    for k in (0, 1): d.line((SIZE * k + 4, y, SIZE * (k + 1) - 4, y), fill=(120, 120, 120))
    out.save(path, quality=90); return i


if __name__ == "__main__":
    a = sys.argv
    if a[1] == "slim": slim(*a[2:4]); sys.exit()
    start(*a[1:4]); os.makedirs(a[4], exist_ok=True); n = len(f["D"]); r = range(*map(int, a[5:8])) if len(a) > 5 else range(n); r = [i for i in r if i < n]; cores = int(os.environ.get("CORES", 1))
    if cores > 1:
        with Pool(cores, start, a[1:4]) as p: done = sum(1 for _ in p.imap_unordered(one, [(i, "%s/%04d.jpg" % (a[4], i)) for i in r], 4))
    else: done = len([one((i, "%s/%04d.jpg" % (a[4], i))) for i in r])
    assert done == len(r); print("%d pictures" % done)
