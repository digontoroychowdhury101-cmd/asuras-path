"""Dirt on the Listener's baked colour map, as his painting has it: the blindfold is soiled linen, and the back of the skirt is dusty at the hem.

    python tools/blender/opening_cast/listener_grime.py GAME.glb COLOR_2048.png BACK_PAINTING.png OUT.png

The hem's dust is the painting's own: the sculpt was made from it, so a point of his back and its pixel there are the same place. The
blindfold's folds do not line up that well, so it keeps its own and gets the painting's colour, deeper folds and uneven dirt. Nothing
else is touched. Numpy and Pillow, a few seconds."""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent / "bull_import"), str(HERE.parent / "shen_import")]
import listener_skin as skin  # noqa: E402
from listener_rig import TALL, rig  # noqa: E402

FEET, MAN, MIDDLE = 1473, 1411, 512                              # pixels: his soles, his height and his middle in the painting
LINEN, DIRT = np.array([164, 151, 141.0]), np.array([104, 84, 66.0])      # the painting's blindfold: its middle colour, and its stains
ease = lambda t: (lambda u: u * u * (3 - 2 * u))(np.clip(t, 0, 1))


def texels(P, N, uv, F, n):
    """Every map texel these triangles cover: (row, column, point, normal)."""
    out = []
    t = uv[F] * n - 0.5
    lo, hi = np.floor(t.min(1)).astype(int) - 1, np.ceil(t.max(1)).astype(int) + 1
    for k in range(len(F)):
        (a, b, c), (x0, y0), (x1, y1) = t[k], lo[k], hi[k]
        det = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if abs(det) < 1e-9:
            continue
        x, y = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
        v = ((x - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (y - a[1])) / det
        w = ((b[0] - a[0]) * (y - a[1]) - (x - a[0]) * (b[1] - a[1])) / det
        m = (v > -0.35) & (w > -0.35) & (v + w < 1.35) & (x >= 0) & (y >= 0) & (x < n) & (y < n)      # a little over the edge, for the margin
        q = np.c_[1 - v[m] - w[m], v[m], w[m]]
        out.append(np.c_[y[m], x[m], q @ P[F[k]], q @ N[F[k]]])
    o = np.concatenate(out)
    return o[:, 0].astype(int), o[:, 1].astype(int), o[:, 2:5], o[:, 5:8]


def at(im, x, y):
    """The painting's colour at pixel places, between pixels."""
    h, w = im.shape[:2]
    x, y = np.clip(x, 0, w - 1.001), np.clip(y, 0, h - 1.001)
    i, j = x.astype(int), y.astype(int)
    fx, fy = (x - i)[:, None], (y - j)[:, None]
    return (im[j, i] * (1 - fx) + im[j, i + 1] * fx) * (1 - fy) + (im[j + 1, i] * (1 - fx) + im[j + 1, i + 1] * fx) * fy


def patches(p, seed=5):
    """Uneven dirt, 0 to 1, by place on the body, so no seam of the map shows in it."""
    rng, out, total = np.random.default_rng(seed), 0, 0
    for per_stud, weight in ((5, 1.0), (12, 0.6), (30, 0.35)):
        q = p * per_stud + 50 * rng.random(3)
        i, f = np.floor(q).astype(int), None
        f = q - i
        f = f * f * (3 - 2 * f)
        grid = rng.random((64, 64, 64))
        v = 0
        for k in range(8):
            d = np.array([k & 1, k >> 1 & 1, k >> 2])
            j = (i + d) % 64
            v = v + grid[j[:, 0], j[:, 1], j[:, 2]] * np.prod(np.where(d, f, 1 - f), axis=1)
        out, total = out + weight * v, total + weight
    return ease((out / total - 0.36) / 0.28)


def main(game, colour, painting, out):
    piece, _ = skin.meshes(game)
    A = np.asarray(Image.open(colour).convert("RGB"), float).copy()
    n = len(A)
    back = np.asarray(Image.open(painting).convert("RGB"), float)
    px = MAN / (5 * TALL)                                         # pixels a stud
    # the blindfold: the pale, hardly coloured texels of the head at its height
    y, x, p, _ = texels(*piece["Listener_Head"], n)
    c = A[y, x]
    linen = ease((c.min(1) - 100) / 25) * ease((36 - (c.max(1) - c.min(1))) / 9) * (p[:, 1] > 1.40) * (p[:, 1] < 1.95)
    grey = Image.fromarray(A.mean(2).clip(0, 255).astype("u1"))
    fold = (A.mean(2) / np.maximum(np.asarray(grey.filter(ImageFilter.GaussianBlur(n / 150)), float), 1))[y, x]
    tone = c * (LINEN / np.median(c[linen > 0.6], 0)) * np.clip(fold, 0.6, 1.15)[:, None] ** 1.1
    dirt = np.clip(0.42 * patches(p) + 0.9 * np.clip(1 - fold, 0, 0.3), 0, 0.6)
    A[y, x] = c + (tone + (DIRT - tone) * dirt[:, None] - c) * linen[:, None]
    stats = {"blindfold before": np.median(c[linen > 0.6], 0).round().tolist(), "after": np.median(A[y, x][linen > 0.6], 0).round().tolist()}
    # the back of the skirt: the painting's dust, below the rope's end and to either side of it
    y, x, p, N = texels(*piece["Listener_LowerTorso"], n)
    N = N / (np.linalg.norm(N, axis=1)[:, None] + 1e-9)
    c, row, col = A[y, x], FEET - (p[:, 1] - rig.GROUND) / (5 * TALL) * MAN, MIDDLE + p[:, 0] * px
    rope = (c[:, 0] - c[:, 2] > 26) & (np.abs(p[:, 0]) < 0.3) & (p[:, 2] > 0.4) & (c.mean(1) > 95)
    s = at(back, col, row)
    w = ease((row - 930) / 130) * ease((N[:, 2] - 0.15) / 0.4) * (p[:, 2] > 0.1) * ~rope
    w *= np.where((np.abs(col - MIDDLE) < 34) & (row < 1062), 0, 1) * ease((140 - np.abs(col - MIDDLE)) / 14) * ease((np.abs(s - back[4, 4]).max(1) - 45) / 35)      # the back panel itself: beside it the painting shows his leg
    A[y, x] = c + (s - c) * (0.85 * w)[:, None]
    hem = (w > 0.5) & (row > 1120)
    stats.update({"hem before": np.median(c[hem], 0).round().tolist(), "hem after": np.median(A[y, x][hem], 0).round().tolist()})
    Image.fromarray(A.round().clip(0, 255).astype("u1")).save(out)
    print(stats)


if __name__ == "__main__":
    main(*sys.argv[1:])
