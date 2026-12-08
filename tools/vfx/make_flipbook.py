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


def white_tint(frames):
    lums = [0.2126 * f[..., 0] + 0.7152 * f[..., 1] + 0.0722 * f[..., 2] for f in frames]
    peak = max(float(l.max()) for l in lums) if lums else 0.0
    out = []
    for f, l in zip(frames, lums):
        v = np.clip(l / peak, 0, 1) if peak > EPS else np.ones_like(l)
        out.append(np.stack([v, v, v, f[..., 3]], axis=-1).astype(np.float32))
    return out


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
        "loop_crossfade": args.loop, "crop_union": bool(args.crop),
    }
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
