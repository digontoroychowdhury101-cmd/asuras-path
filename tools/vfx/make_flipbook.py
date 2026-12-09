#!/usr/bin/env python3
"""Black/white double render -> straight-alpha cutout -> Roblox flipbook sheets + lint.

Method learned from yorusdevs' YouTube VFX pipeline; our own code.
"""
import argparse
import glob
import json
import math
import os
import re
import sys

import numpy as np
from PIL import Image

EPS = 1e-6
LAYOUTS = {2: "Grid2x2", 4: "Grid4x4", 8: "Grid8x8"}
ALPHA_VISIBLE = 8 / 255.0


class FlipbookError(Exception):
    pass


def load_png(path):
    with Image.open(path) as im:
        return np.asarray(im.convert("RGBA"), dtype=np.float32) / 255.0


def list_pngs(folder):
    files = sorted(glob.glob(os.path.join(folder, "*.png")))
    if not files:
        raise FlipbookError("no PNG files in " + folder)
    return files


def matte(black, white):
    """black, white: HxWx3 (or 4) floats 0..1. Returns straight RGBA floats."""
    b = black[..., :3].astype(np.float32)
    w = white[..., :3].astype(np.float32)
    alpha = np.clip(1.0 - np.mean(w - b, axis=-1), 0.0, 1.0)
    safe = np.maximum(alpha, EPS)
    rgb = np.where((alpha > 1.0 / 255.0)[..., None], b / safe[..., None], 0.0)
    rgb = np.clip(rgb, 0.0, 1.0)
    return np.concatenate([rgb, alpha[..., None]], axis=-1).astype(np.float32)


def load_frames(args):
    if args.rgba:
        return [load_png(p) for p in list_pngs(args.rgba)]
    bf, wf = list_pngs(args.black), list_pngs(args.white)
    if len(bf) != len(wf):
        raise FlipbookError("black has %d frames, white has %d" % (len(bf), len(wf)))
    out = []
    for pb, pw in zip(bf, wf):
        b, w = load_png(pb), load_png(pw)
        if b.shape != w.shape:
            raise FlipbookError("size differs: %s %s vs %s %s" % (
                os.path.basename(pb), b.shape[1::-1], os.path.basename(pw), w.shape[1::-1]))
        out.append(matte(b, w))
    sizes = {f.shape for f in out}
    if len(sizes) > 1:
        raise FlipbookError("frames have different sizes")
    return out


def _premul(f):
    return np.concatenate([f[..., :3] * f[..., 3:4], f[..., 3:4]], axis=-1)


def _unpremul(p):
    a = p[..., 3:4]
    rgb = np.where(a > 1.0 / 255.0, p[..., :3] / np.maximum(a, EPS), 0.0)
    return np.clip(np.concatenate([rgb, a], axis=-1), 0.0, 1.0)


def crossfade_loop(frames, k):
    n = len(frames)
    if k <= 0:
        return list(frames)
    if k >= n:
        raise FlipbookError("--loop %d needs more than %d frames" % (k, k))
    out = list(frames)
    for i in range(k):
        w = (i + 1) / (k + 1)
        mixed = (1 - w) * _premul(frames[n - k + i]) + w * _premul(frames[i])
        out[n - k + i] = _unpremul(mixed)
    return out[k:]


def fade_tail(frames, k, smooth=0.0):
    """Scale alpha down over the last K frames, (K-i)/(K+1) for the i-th of them, so a sim that
    does not thin out on its own fades softly. Colour and shape stay as rendered: no cut, no holes.
    `smooth` (px) blurs those frames, premultiplied, by up to that sigma on the last one, so a
    dissolving sim's grain and speckle melt into a smooth falloff instead of a stipple."""
    n = len(frames)
    if k <= 0:
        return list(frames)
    if k >= n:
        raise FlipbookError("--fade %d needs more than %d frames" % (k, k))
    if smooth < 0:
        raise FlipbookError("--fade-smooth must be 0 or more")
    out = list(frames)
    for i in range(k):
        f = frames[n - k + i].copy()
        sig = smooth * (i + 1) / k
        if sig > 0:
            pm = _premul(f)
            for c in range(4):
                pm[..., c] = gauss_blur(pm[..., c], sig)
            f = _unpremul(pm).astype(np.float32)
        f[..., 3] *= (k - i) / (k + 1)
        out[n - k + i] = f
    return out


def feather_edges(frames, frac):
    """Fade alpha to 0 towards the render border inside an ellipse that touches it: full alpha
    within (1 - 2*frac) of the half-size, 0 at the ellipse and beyond (smoothstep). Thin haze
    that a sim spreads to the camera edge then ends in an oval, not a straight cut or a soft
    rectangle (9 Dec review)."""
    if frac <= 0:
        return list(frames)
    if frac >= 0.5:
        raise FlipbookError("--feather must be below 0.5")
    h, w = frames[0].shape[:2]
    ys = (np.arange(h) + 0.5 - h / 2.0) / (h / 2.0)
    xs = (np.arange(w) + 0.5 - w / 2.0) / (w / 2.0)
    r = np.sqrt(ys[:, None] ** 2 + xs[None, :] ** 2)
    m = smoothstep(1.0, 1.0 - 2.0 * frac, r).astype(np.float32)
    out = []
    for f in frames:
        g = f.copy()
        g[..., 3] *= m
        out.append(g)
    return out


def soften_edges(frames, sigma):
    """Blur the thin edge band (premultiplied, by `sigma` px) and blend it in where alpha is low,
    so fibrous, hair-like sim edges read as round billows. The dense body keeps its detail:
    weight 1 below alpha 0.3, 0 above 0.8 (smoothstep)."""
    if sigma <= 0:
        return list(frames)
    out = []
    for f in frames:
        pm = _premul(f)
        bl = np.empty_like(pm)
        for c in range(4):
            bl[..., c] = gauss_blur(pm[..., c], sigma)
        w = (1.0 - smoothstep(0.3, 0.8, np.maximum(f[..., 3], bl[..., 3])))[..., None]
        out.append(_unpremul((1 - w) * pm + w * bl).astype(np.float32))
    return out


def parse_hex(h):
    h = h.strip().lstrip("#")
    if len(h) != 6:
        raise FlipbookError("colour %r is not #RRGGBB" % h)
    try:
        return np.array([int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)], np.float32)
    except ValueError:
        raise FlipbookError("colour %r is not #RRGGBB" % h)


def tone_map(frames, dark, light, start=0, ramp=2, soften=0.0):
    """Gradient-map the colour by luminance onto a continuous dark-to-light ramp (two #RRGGBB),
    so pale sim smoke reads as a mid, warm body with lighter lit tops. The luminance range is
    taken over all mapped frames (2nd to 98th percentile of visible pixels), so values hold
    steady across the sheet. Frames before `start` keep their colour, and the map blends in over
    `ramp` frames (an ember's fire stays fire). Continuous, not banded: no cel look.
    `soften` (px) blurs the luminance (alpha-weighted) before mapping, so render noise and fine
    streaks do not turn into hair-like stripes once the map stretches the contrast."""
    n = len(frames)
    if not 0 <= start < n:
        raise FlipbookError("--tone-from must be between 0 and the number of frames - 1")
    d, l = parse_hex(dark), parse_hex(light)
    def lum_of(f):
        lu = _lum(f[..., :3])
        if soften > 0:
            a = f[..., 3].astype(np.float64)
            lu = gauss_blur(lu * a, soften) / np.maximum(gauss_blur(a, soften), 1e-6)
        return lu
    lums = {i: lum_of(f) for i, f in enumerate(frames) if i >= start}
    vals = [lums[i][frames[i][..., 3] > 0.05] for i in lums]
    vals = np.concatenate(vals) if vals else np.zeros(0)
    if vals.size < 16:
        return list(frames), None
    lo, hi = np.percentile(vals, 2), np.percentile(vals, 98)
    if hi - lo < 1e-4:
        hi = lo + 1e-4
    out = []
    for i, f in enumerate(frames):
        if i < start:
            out.append(f)
            continue
        wgt = min(1.0, (i - start + 1) / float(ramp + 1)) if ramp > 0 else 1.0
        t = np.clip((lums[i] - lo) / (hi - lo), 0.0, 1.0)[..., None]
        mapped = d + (l - d) * t
        g = f.copy()
        g[..., :3] = (1 - wgt) * f[..., :3] + wgt * mapped
        out.append(g.astype(np.float32))
    return out, {"dark": "#" + dark.strip().lstrip("#"), "light": "#" + light.strip().lstrip("#"),
                 "from": start, "ramp": ramp, "soften": soften, "lum_range": [round(float(lo), 4), round(float(hi), 4)]}


def white_tint(frames):
    lums = [0.2126 * f[..., 0] + 0.7152 * f[..., 1] + 0.0722 * f[..., 2] for f in frames]
    peak = max(float(l.max()) for l in lums) if lums else 0.0
    out = []
    for f, l in zip(frames, lums):
        v = np.clip(l / peak, 0, 1) if peak > EPS else np.ones_like(l)
        out.append(np.stack([v, v, v, f[..., 3]], axis=-1).astype(np.float32))
    return out


INK = (0x25 / 255.0, 0x2B / 255.0, 0x30 / 255.0)   # the kit's sumi ink, #252B30


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def gauss_blur(arr, sigma):
    """Separable Gaussian blur of a 2-D array, edges padded with zeros."""
    if sigma <= 0:
        return np.asarray(arr, dtype=np.float64)
    r = max(1, int(math.ceil(3 * sigma)))
    k = np.exp(-0.5 * (np.arange(-r, r + 1) / sigma) ** 2)
    k /= k.sum()
    a = np.pad(np.asarray(arr, dtype=np.float64), r)
    h, w = arr.shape
    tmp = sum(k[i] * a[:, i:i + w] for i in range(2 * r + 1))
    return sum(k[i] * tmp[i:i + h, :] for i in range(2 * r + 1))


def _lum(rgb):
    return 0.2126 * rgb[..., 0] + 0.7152 * rgb[..., 1] + 0.0722 * rgb[..., 2]


def toon(frames, bands=3, edge=(0.30, 0.42), rim=0.0, soften=1.5, ink=INK, erode=0, erode_amount=1.0):
    """Cel-shade the frames: flat tone bands, a crisp alpha edge and an optional ink rim.

    Tones: each frame's lit colour is smoothed by `soften` px (alpha-weighted, so the
    clear background does not darken the edge), then split into `bands` bands by
    luminance. The splits are weighted quantiles over ALL frames and each band's tone
    is its weighted mean luminance over all frames, so the tones hold steady across the
    sheet. Hue is kept: a pixel's colour is scaled to its band's luminance.
    Edge: alpha becomes smoothstep(edge[0], edge[1], alpha), so the thin fringe goes and
    the silhouette is a narrow ramp. As density thins late in a sim the cut eats inward,
    which reads as the puff eroding.
    Rim: with rim > 0 (px at the frames' resolution) an `ink` outline is added outside
    the silhouette, as in the kit's inked textures: the alpha is dilated by a blur and a
    narrow smoothstep, and the colour turns to ink outside the body.
    Erode: over the last `erode` frames the alpha is eaten by one smooth noise field (fixed
    seed, the same for every frame) before the edge cut, more each frame. Holes open where
    the field is high and widen, while clumps stay where it is low, so the coverage falls
    to a few clumps, as the kit's drawn smoke erodes. `erode_amount` scales it (1 leaves
    roughly a third of the shape on the last frame). A sim whose density never thins
    enough to fade on its own still ends cleanly.
    Returns (frames, info) where info lists the splits and tones used.
    """
    if bands not in (2, 3):
        raise FlipbookError("--toon takes 2 or 3 bands")
    lo, hi = edge
    if not 0.0 <= lo < hi <= 1.0:
        raise FlipbookError("--toon-edge needs 0 <= low < high <= 1")
    if erode < 0 or erode > len(frames):
        raise FlipbookError("--toon-erode must be between 0 and the number of frames")
    if erode and not 0.0 < erode_amount <= 3.0:
        raise FlipbookError("--toon-erode-amount must be above 0 and at most 3")
    n = len(frames)
    field = 0.0
    if erode:
        h, w = frames[0].shape[:2]
        rng = np.random.default_rng(7)
        # zero-mean noise, so the zero padding at the borders reads as mid-field
        field = gauss_blur(rng.random((h, w)) - 0.5, max(h, w) / 50.0)
        f_lo, f_hi = np.percentile(field, [2, 98])
        field = np.clip((field - f_lo) / max(f_hi - f_lo, EPS), 0.0, 1.0)
    cuts, cols, lums = [], [], []
    for idx, f in enumerate(frames):
        k = idx - (n - erode)          # 0 .. erode-1 inside the eroding tail
        t = (k + 1) / float(erode) if erode and k >= 0 else 0.0
        a0 = f[..., 3].astype(np.float64)
        a_s = gauss_blur(a0, soften)
        if t > 0:
            a_s = a_s * (1.0 - np.clip(t * erode_amount * (1.6 * field - 0.2), 0.0, 1.0))
        cut = smoothstep(lo, hi, a_s)
        wa = gauss_blur(a0, soften)
        rgb = np.stack([gauss_blur(f[..., c] * a0, soften) for c in range(3)], axis=-1)
        rgb = rgb / np.maximum(wa, EPS)[..., None]
        cuts.append(cut)
        cols.append(rgb)
        lums.append(_lum(rgb))
    w_all = np.concatenate([c.ravel() for c in cuts])
    l_all = np.concatenate([l.ravel() for l in lums])
    keep = w_all > 0.5
    if not keep.any():
        return [f.copy() for f in frames], {"splits": [], "tones": []}
    lk = np.sort(l_all[keep])
    splits = [float(lk[int(len(lk) * q / bands)]) for q in range(1, bands)]
    edges = [-np.inf] + splits + [np.inf]
    tones = []
    for i in range(bands):
        m = (lk >= edges[i]) & (lk < edges[i + 1])
        tones.append(float(lk[m].mean()) if m.any() else float(lk.mean()))
    out = []
    for cut, rgb, lum in zip(cuts, cols, lums):
        # band index with a 1 px-ish soft step between bands so the steps are not jagged
        t = np.full(lum.shape, tones[0])
        for i, s in enumerate(splits):
            span = max(0.01, 0.04 * (tones[i + 1] - tones[i]))
            t = t + (tones[i + 1] - tones[i]) * smoothstep(s - span, s + span, lum)
        body = np.clip(rgb * (t / np.maximum(lum, EPS))[..., None], 0.0, 1.0)
        alpha = cut
        if rim > 0:
            outer = np.maximum(smoothstep(0.08, 0.13, gauss_blur(cut, rim)), cut)
            inner = smoothstep(0.35, 0.65, cut)
            body = body * inner[..., None] + np.asarray(ink)[None, None, :] * (1 - inner[..., None])
            alpha = outer
        out.append(np.concatenate([body, alpha[..., None]], axis=-1).astype(np.float32))
    return out, {"bands": bands, "splits": [round(s, 4) for s in splits],
                 "tones": [round(t, 4) for t in tones], "edge": [lo, hi], "rim": rim,
                 "erode": erode, "erode_amount": erode_amount if erode else None}


def crop_union(frames, border=0.02, thresh=1.0 / 255.0):
    """Crop every frame to one square around the union of visible alpha.

    The same box for all frames keeps the effect's size and position steady across
    the sheet, while the cells hold the effect instead of empty render space.
    border is a fraction of the box side added on each edge. Parts of the square
    outside the frame are filled with clear pixels.
    """
    h, w = frames[0].shape[:2]
    seen = np.zeros((h, w), dtype=bool)
    for f in frames:
        seen |= f[..., 3] > thresh
    if not seen.any():
        return list(frames)
    ys, xs = np.nonzero(seen)
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    side = max(y1 - y0, x1 - x0)
    side = int(np.ceil(side * (1 + 2 * border)))
    cy, cx = (y0 + y1) / 2.0, (x0 + x1) / 2.0
    top, left = int(round(cy - side / 2.0)), int(round(cx - side / 2.0))
    out = []
    for f in frames:
        canvas = np.zeros((side, side, f.shape[2]), dtype=f.dtype)
        sy0, sx0 = max(top, 0), max(left, 0)
        sy1, sx1 = min(top + side, h), min(left + side, w)
        canvas[sy0 - top:sy1 - top, sx0 - left:sx1 - left] = f[sy0:sy1, sx0:sx1]
        out.append(canvas)
    return out


def fit_frame(frame, cell, pad):
    avail = cell - 2 * pad
    if avail < 1:
        raise FlipbookError("--pad %d leaves no room in a %d px cell" % (pad, cell))
    h, w = frame.shape[:2]
    s = min(avail / w, avail / h)
    tw, th = max(1, round(w * s)), max(1, round(h * s))
    p = _premul(frame)
    chans = []
    for c in range(4):
        im = Image.fromarray(np.ascontiguousarray(p[..., c]), mode="F")
        chans.append(np.asarray(im.resize((tw, th), Image.LANCZOS), dtype=np.float32))
    small = _unpremul(np.clip(np.stack(chans, axis=-1), 0, 1))
    cellimg = np.zeros((cell, cell, 4), dtype=np.float32)
    x0 = pad + (avail - tw) // 2
    y0 = pad + (avail - th) // 2
    cellimg[y0:y0 + th, x0:x0 + tw] = small
    return cellimg


def pack(frames, grid, size, pad):
    if size % grid:
        raise FlipbookError("size %d not divisible by grid %d" % (size, grid))
    cell = size // grid
    per = grid * grid
    sheets, counts = [], []
    for s in range(0, len(frames), per):
        chunk = frames[s:s + per]
        sheet = np.zeros((size, size, 4), dtype=np.float32)
        for i, f in enumerate(chunk):
            r, c = divmod(i, grid)
            sheet[r * cell:(r + 1) * cell, c * cell:(c + 1) * cell] = fit_frame(f, cell, pad)
        sheets.append(np.clip(np.rint(sheet * 255), 0, 255).astype(np.uint8))
        counts.append(len(chunk))
    return sheets, counts


def save_png(path, arr):
    Image.fromarray(arr, mode="RGBA").save(path)


def cell_view(sheet, grid, i):
    cell = sheet.shape[0] // grid
    r, c = divmod(i, grid)
    return sheet[r * cell:(r + 1) * cell, c * cell:(c + 1) * cell]


def _rec(check, ok, msg):
    return {"check": check, "status": "PASS" if ok else "WARN", "message": msg}


def taper_ok(alpha, bins=20, ratio=0.30):
    ys, xs = np.nonzero(alpha > ALPHA_VISIBLE)
    if len(xs) < 3:
        return True
    wts = alpha[ys, xs].astype(np.float64)
    pts = np.stack([xs, ys], axis=1).astype(np.float64)
    mean = (pts * wts[:, None]).sum(0) / wts.sum()
    d = pts - mean
    cov = (d * wts[:, None]).T @ d / wts.sum()
    vals, vecs = np.linalg.eigh(cov)
    t = d @ vecs[:, int(np.argmax(vals))]
    lo, hi = t.min(), t.max()
    if hi - lo < 1e-6:
        return True
    idx = np.minimum(((t - lo) / (hi - lo) * bins).astype(int), bins - 1)
    prof = np.bincount(idx, weights=wts, minlength=bins)
    peak = prof.max()
    return prof[0] <= ratio * peak and prof[-1] <= ratio * peak


def lint_sheets(sheets, grid, counts=None, margin=4, slash=False,
                check_loop=False, seam_threshold=0.03):
    res = []
    size = sheets[0].shape[0]
    for s in sheets:
        if s.shape[0] != s.shape[1] or s.shape[0] > 1024 or s.shape[0] & (s.shape[0] - 1):
            res.append(_rec("sheet size", False, "sheet is %dx%d, need power-of-two square <= 1024"
                            % (s.shape[1], s.shape[0])))
            break
    else:
        res.append(_rec("sheet size", True, "%d px square, power of two" % size))

    per = grid * grid
    edge_bad, empty, taper_bad = [], [], []
    used = []
    for si, sh in enumerate(sheets):
        n = counts[si] if counts else per
        if not counts:
            non = [i for i in range(per) if (cell_view(sh, grid, i)[..., 3] > 0).any()]
            n = (max(non) + 1) if non else 0
        used.append(n)
        for i in range(n):
            a = cell_view(sh, grid, i)[..., 3] / 255.0
            tag = "sheet%d:cell%d" % (si, i)
            if not (a > 0).any():
                empty.append(tag)
                continue
            m = margin
            vis = a > ALPHA_VISIBLE
            if m > 0 and (vis[:m].any() or vis[-m:].any() or vis[:, :m].any() or vis[:, -m:].any()):
                edge_bad.append(tag)
            if slash and not taper_ok(a):
                taper_bad.append(tag)
    res.append(_rec("edge margin", not edge_bad,
                    "visible pixels within %d px of cell edge: %s" % (margin, ", ".join(edge_bad))
                    if edge_bad else "all cells keep %d px clear" % margin))
    res.append(_rec("empty cells", not empty,
                    "empty cells: " + ", ".join(empty) if empty else "no empty cells"))
    if slash:
        res.append(_rec("taper (slash)", not taper_bad,
                        "ends not tapered (>30%% of peak): %s" % ", ".join(taper_bad)
                        if taper_bad else "both ends taper below 30% of peak"))
    if check_loop:
        last_sheet = len(sheets) - 1
        if used[last_sheet] == 0 or (len(sheets) == 1 and used[0] < 2):
            res.append(_rec("loop seam", False, "not enough frames to check"))
        else:
            first = cell_view(sheets[0], grid, 0)[..., 3] / 255.0
            last = cell_view(sheets[last_sheet], grid, used[last_sheet] - 1)[..., 3] / 255.0
            d = float(np.abs(last - first).mean())
            res.append(_rec("loop seam", d <= seam_threshold,
                            "mean alpha difference last vs first = %.4f (limit %.4f)" % (d, seam_threshold)))
    return res


def print_lint(res):
    for r in res:
        print("  [%s] %s: %s" % (r["status"], r["check"], r["message"]))
    return sum(r["status"] == "WARN" for r in res)


def sheet_files(name, out, white=False):
    pat = "%s%s_*.png" % (name, "_white" if white else "")
    return sorted(f for f in glob.glob(os.path.join(out, pat))
                  if re.search(r"_\d\d\.png$", f))


def build_parser():
    p = argparse.ArgumentParser(
        description="Turn black-bg and white-bg renders of an effect into a straight-alpha "
                    "cutout, pack Roblox ParticleEmitter flipbook sheets, and lint them.")
    src = p.add_argument_group("input (pick one)")
    src.add_argument("--black", metavar="DIR", help="PNG frames rendered on pure black")
    src.add_argument("--white", metavar="DIR", help="PNG frames rendered on pure white")
    src.add_argument("--rgba", metavar="DIR", help="PNG frames that already have alpha (skips matte)")
    p.add_argument("--start", type=int, default=0, metavar="N",
                   help="drop the first N frames (default 0; one-shots usually use 1, the first frame is warm-up)")
    p.add_argument("--out", metavar="DIR", help="output folder for sheets and sidecar")
    p.add_argument("--name", default="flipbook", help="output base name (default flipbook)")
    p.add_argument("--grid", type=int, choices=(2, 4, 8), default=4, help="cells per side (default 4)")
    p.add_argument("--size", type=int, choices=(256, 512, 1024), default=1024,
                   help="sheet size in px (default 1024, the Roblox maximum)")
    p.add_argument("--pad", type=int, default=4, help="px kept clear inside each cell (default 4)")
    p.add_argument("--fps", type=int, default=24, help="suggested FlipbookFramerate (default 24)")
    p.add_argument("--loop", type=int, default=0, metavar="K",
                   help="crossfade the last K frames into the first K, then drop the first K")
    p.add_argument("--tint-white", dest="tint_white", action="store_true",
                   help="also write NAME_white_NN.png: RGB = luminance scaled so max is 1, alpha kept, so the game can tint it")
    p.add_argument("--crop", action="store_true",
                   help="crop all frames to one square around the union of their visible alpha before packing")
    p.add_argument("--fade", type=int, default=0, metavar="K",
                   help="soft fade: scale alpha down over the last K frames (default 0, off)")
    p.add_argument("--fade-smooth", dest="fade_smooth", type=float, default=0.0, metavar="PX",
                   help="blur the --fade frames by up to PX (render px) on the last, to melt dissolve grain (default 0)")
    p.add_argument("--soften", type=float, default=0.0, metavar="PX",
                   help="blur the thin edge band by PX render px so fibrous sim edges read round (default 0)")
    p.add_argument("--feather", type=float, default=0.0, metavar="F",
                   help="fade alpha to 0 inside an oval touching the render border, over F of its size, e.g. 0.12 (default 0, off)")
    p.add_argument("--tone", metavar="DARK,LIGHT",
                   help="gradient-map colour by luminance onto #DARK..#LIGHT, e.g. #4A3B30,#B49C82")
    p.add_argument("--tone-soften", dest="tone_soften", type=float, default=0.0, metavar="PX",
                   help="blur the luminance by PX render px before --tone maps it, so noise does not streak (default 0)")
    p.add_argument("--tone-from", dest="tone_from", type=int, default=0, metavar="N",
                   help="first frame (after --start) that --tone maps; earlier frames keep their colour (default 0)")
    p.add_argument("--toon", type=int, nargs="?", const=3, default=0, metavar="BANDS",
                   help="cel-shade before packing: BANDS flat tones (2 or 3, default 3) from the lit "
                        "renders, a crisp alpha edge, and an ink rim with --toon-rim")
    p.add_argument("--toon-edge", dest="toon_edge", default="0.30,0.42", metavar="LO,HI",
                   help="alpha ramp kept by --toon: below LO is cut, above HI is solid (default 0.30,0.42)")
    p.add_argument("--toon-rim", dest="toon_rim", type=float, default=0.0, metavar="PX",
                   help="ink outline width in px at the render's resolution (default 0, none)")
    p.add_argument("--toon-erode", dest="toon_erode", type=int, default=0, metavar="K",
                   help="over the last K frames raise the edge cut so the shape erodes away (default 0)")
    p.add_argument("--toon-erode-amount", dest="toon_erode_amount", type=float, default=1.0, metavar="A",
                   help="how hard --toon-erode eats the shape; 1 leaves about a third on the last frame (default 1)")
    p.add_argument("--toon-soften", dest="toon_soften", type=float, default=1.5, metavar="PX",
                   help="blur before banding, to keep render noise out of the band edges (default 1.5)")
    p.add_argument("--lint", nargs="+", metavar="PNG", help="lint existing sheets and exit (uses the .json sidecar if found)")
    p.add_argument("--margin", type=int, default=4, help="edge margin in px for lint (default 4)")
    p.add_argument("--slash", action="store_true", help="also check that elongated shapes taper at both ends")
    p.add_argument("--check-loop", action="store_true", help="check the last frame matches the first (implied by --loop)")
    p.add_argument("--seam-threshold", type=float, default=0.03,
                   help="max mean alpha difference for the loop seam check (default 0.03)")
    p.add_argument("--strict", action="store_true", help="exit 1 if any lint check warns")
    return p


def run_lint_only(args):
    paths = sorted(args.lint)
    sheets = [np.asarray(Image.open(p).convert("RGBA")) for p in paths]
    grid, counts = args.grid, None
    m = re.match(r"(.*)_\d\d\.png$", paths[0])
    if m and os.path.exists(m.group(1) + ".json"):
        side = json.load(open(m.group(1) + ".json", encoding="utf-8"))
        grid = side["grid"]
        counts = side["frames_per_sheet"]
        if len(counts) != len(sheets):
            counts = None
    print("lint: %d sheet(s), grid %d" % (len(sheets), grid))
    warns = print_lint(lint_sheets(sheets, grid, counts, args.margin, args.slash,
                                   args.check_loop, args.seam_threshold))
    return 1 if (warns and args.strict) else 0


def run_pack(args):
    if not args.out:
        raise FlipbookError("--out is required")
    if args.rgba:
        if args.black or args.white:
            raise FlipbookError("use --rgba or --black/--white, not both")
    elif not (args.black and args.white):
        raise FlipbookError("give --black and --white, or --rgba")
    frames = load_frames(args)
    if args.start:
        frames = frames[args.start:]
    if not frames:
        raise FlipbookError("no frames left after --start")
    n_in = len(frames)
    if args.loop:
        frames = crossfade_loop(frames, args.loop)
    if args.fade:
        frames = fade_tail(frames, args.fade, args.fade_smooth)
    tone_info = None
    if args.tone:
        parts = args.tone.split(",")
        if len(parts) != 2:
            raise FlipbookError("--tone takes two colours, DARK,LIGHT")
        frames, tone_info = tone_map(frames, parts[0], parts[1], args.tone_from, soften=args.tone_soften)
    if args.soften:
        frames = soften_edges(frames, args.soften)
    if args.feather:
        frames = feather_edges(frames, args.feather)
    toon_info = None
    if args.toon:
        try:
            edge = tuple(float(v) for v in args.toon_edge.split(","))
        except ValueError:
            edge = ()
        if len(edge) != 2:
            raise FlipbookError("--toon-edge takes two numbers, LO,HI")
        frames, toon_info = toon(frames, args.toon, edge, args.toon_rim, args.toon_soften,
                                 erode=args.toon_erode, erode_amount=args.toon_erode_amount)
    if args.crop:
        frames = crop_union(frames)
    os.makedirs(args.out, exist_ok=True)
    sheets, counts = pack(frames, args.grid, args.size, args.pad)
    written = []
    for i, sh in enumerate(sheets):
        f = "%s_%02d.png" % (args.name, i)
        save_png(os.path.join(args.out, f), sh)
        written.append(f)
    side = {
        "name": args.name, "grid": args.grid, "size": args.size,
        "cell": args.size // args.grid, "pad": args.pad,
        "frames_in": n_in, "frames_total": len(frames),
        "sheets": written, "frames_per_sheet": counts,
        "FlipbookLayout": LAYOUTS[args.grid], "FlipbookFramerate": args.fps,
        "loop_crossfade": args.loop, "crop_union": bool(args.crop), "fade_tail": args.fade, "fade_smooth": args.fade_smooth, "soften": args.soften, "feather": args.feather,
    }
    if toon_info is not None:
        side["toon"] = toon_info
    if tone_info is not None:
        side["tone"] = tone_info
    if args.tint_white:
        wsheets, _ = pack(white_tint(frames), args.grid, args.size, args.pad)
        side["white_sheets"] = []
        for i, sh in enumerate(wsheets):
            f = "%s_white_%02d.png" % (args.name, i)
            save_png(os.path.join(args.out, f), sh)
            side["white_sheets"].append(f)
    with open(os.path.join(args.out, args.name + ".json"), "w", encoding="utf-8") as fh:
        json.dump(side, fh, indent=2)
    print("wrote %d sheet(s), %d frames: %s" % (len(sheets), len(frames), ", ".join(written)))
    print("FlipbookLayout=%s FlipbookFramerate=%d" % (side["FlipbookLayout"], args.fps))
    warns = print_lint(lint_sheets(sheets, args.grid, counts, args.margin, args.slash,
                                   args.check_loop or args.loop > 0, args.seam_threshold))
    return 1 if (warns and args.strict) else 0


def main(argv=None):
    args = build_parser().parse_args(argv)
    try:
        return run_lint_only(args) if args.lint else run_pack(args)
    except FlipbookError as e:
        print("error: " + str(e), file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main())
