"""Score our matched-camera depth against a plate's depth guide (creator-videos 01_models.md, step 4).

Inputs: the plate, its guide (depth_guide.py's plate_depth.npy, lighter = closer), our Z (zpass_raycast.py's .npy,
view-axis distance, NaN = no hit) and the plate's boolean silhouette mask. Our Z may be at a lower resolution; the
guide and mask are resampled to it.

Prints silhouette IoU and Spearman rho of closeness inside the shared mask (both read lighter = closer), and writes a
sheet laid out plate | guide | ours | rank difference (red = ours closer than the guide, blue = farther).
With --regions (JSON {name: [Y0, Y1, X0, X1]} in plate pixels, one box per carved relief), each region also gets a
relief call from the guide and from ours (raised / sunk / flat against a ring around its box), scored apart from the
whole-object rho so a narrow channel cannot vanish into it. A mismatch counts only where the guide calls raised or sunk;
a flat guide call is unscored. With --pairs (JSON {name: [region_a, region_b]}), the nearer region of each pair in the
guide must be the nearer in ours; a pair is reversed only where the guide separates it by at least PAIR_MARGIN of its
in-mask range.

    work/.venv/Scripts/python tools/modeling/compare_depth.py PLATE GUIDE.npy OURS_Z.npy MASK.npy OUT.jpg [--roi Y0,Y1,X0,X1]
"""

import argparse
import json

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import binary_dilation
from scipy.stats import rankdata, spearmanr


def resize(a, shape, nearest=False):
    im = Image.fromarray(a.astype(np.float32))
    return np.asarray(im.resize(shape[::-1], Image.NEAREST if nearest else Image.BILINEAR))


def norm(a, m):
    lo, hi = np.quantile(a[m], [0.02, 0.98])
    return np.clip((a - lo) / max(hi - lo, 1e-6), 0, 1)


def relief_call(close, ok, box, flat):
    """raised / sunk / flat: mean closeness in the box against a 6 px ring around it (both inside ok)."""
    inner = np.zeros_like(ok)
    inner[box[0]:box[1], box[2]:box[3]] = True
    ring = binary_dilation(inner, iterations=6) & ~inner & ok
    inner &= ok
    if inner.sum() < 10 or ring.sum() < 10:
        return "unscored"
    d = close[inner].mean() - close[ring].mean()
    return "flat" if abs(d) < flat else ("raised" if d > 0 else "sunk")


# Pilot, 10 Dec 2026: one pier face's top against bottom differs by 0.04-0.07 of the guide's range (its ground prior),
# Bellwood's near-symmetric guardians by 0.12; real separations ran 0.21 (gate stair-lintel) to 0.53 (Bellwood).
PAIR_MARGIN = 0.10


def box_mean(close, ok, box):
    inner = np.zeros_like(ok)
    inner[box[0]:box[1], box[2]:box[3]] = True
    inner &= ok
    return close[inner].mean() if inner.sum() >= 10 else np.nan


def pair_order(ga, gb, oa, ob, margin):
    """reversed / agrees / unscored for one near-far pair (closeness: bigger = nearer)."""
    if not np.isfinite([ga, gb, oa, ob]).all() or abs(ga - gb) < margin:
        return "unscored"
    return "agrees" if (ga > gb) == (oa > ob) else "reversed"


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    for k in ("plate", "guide", "ours", "mask", "out"):
        ap.add_argument(k)
    ap.add_argument("--regions", help="JSON {name: [Y0, Y1, X0, X1]} in plate pixels, one box per relief")
    ap.add_argument("--pairs", help="JSON {name: [region_a, region_b]} naming --regions boxes to order near-far")
    ap.add_argument("--roi", help="Y0,Y1,X0,X1 in plate pixels; everything outside is left out of both scores")
    a = ap.parse_args()
    z = np.load(a.ours)
    shp = z.shape
    pm = np.load(a.mask)
    if a.roi:
        y0, y1, x0, x1 = map(int, a.roi.split(","))
        keep = np.zeros_like(pm)
        keep[y0:y1, x0:x1] = True
        pm = pm & keep
    mask = resize(pm.astype(np.float32), shp, nearest=True) > 0.5
    g0 = np.load(a.guide)  # resample inside the mask only, so background never bleeds into edge pixels
    guide = resize(g0 * pm, shp) / np.maximum(resize(pm.astype(np.float32), shp), 1e-6)
    ours_hit = np.isfinite(z)
    roi = resize(np.ones_like(pm, np.float32) if not a.roi else keep.astype(np.float32), shp, nearest=True) > 0.5
    iou = float((mask & ours_hit & roi).sum() / max(((mask | ours_hit) & roi).sum(), 1))
    both = mask & ours_hit
    close = np.where(ours_hit, -z, np.nan)  # nearer = larger, the guide's convention
    rho = float(spearmanr(guide[both], close[both]).statistic)
    assert -1.0 <= rho <= 1.0 and both.sum() > 100, "need a shared mask to score"

    rg = np.zeros(shp)
    ro = np.zeros(shp)
    rg[both] = rankdata(guide[both]) / both.sum()
    ro[both] = rankdata(close[both]) / both.sum()
    diff = np.zeros(shp + (3,), np.uint8)
    e = np.clip((ro - rg) * 3, -1, 1)
    diff[..., 0] = np.where(both, 128 + 127 * np.maximum(e, 0), 0)
    diff[..., 2] = np.where(both, 128 + 127 * np.maximum(-e, 0), 0)
    diff[..., 1] = np.where(both, 128 - 64 * np.abs(e), 0)
    panels = [Image.open(a.plate).convert("RGB").resize(shp[::-1]),
              Image.fromarray((norm(guide, mask) * 255).astype(np.uint8)).convert("RGB"),
              Image.fromarray((norm(np.where(ours_hit, close, np.nanmin(close)), ours_hit) * 255 * ours_hit)
                              .astype(np.uint8)).convert("RGB"),
              Image.fromarray(diff)]
    w, h = shp[1], shp[0]
    sheet = Image.new("RGB", (w * 4, h + 34), (20, 20, 20))
    for i, p in enumerate(panels):
        sheet.paste(p, (i * w, 34))
    rep = {"iou": round(iou, 4), "spearman_rho": round(rho, 4), "shared_px": int(both.sum())}
    if a.regions:
        sy, sx = shp[0] / pm.shape[0], shp[1] / pm.shape[1]
        gq, oq = np.quantile(guide[both], [0.02, 0.98]), np.quantile(close[both], [0.02, 0.98])
        calls = {}
        for name, (y0, y1, x0, x1) in json.load(open(a.regions)).items():
            box = (int(y0 * sy), int(y1 * sy), int(x0 * sx), int(x1 * sx))
            # flat band: 1% of each map's in-mask range, so the two maps' units never meet
            calls[name] = [relief_call(guide, both, box, 0.01 * (gq[1] - gq[0])),
                           relief_call(close, both, box, 0.01 * (oq[1] - oq[0]))]
        rep["relief"] = {k: {"guide": g, "ours": o} for k, (g, o) in calls.items()}
        rep["relief_mismatches"] = sum(g in ("raised", "sunk") and g != o for g, o in calls.values())
        if a.pairs:
            boxes = {k: (int(y0 * sy), int(y1 * sy), int(x0 * sx), int(x1 * sx))
                     for k, (y0, y1, x0, x1) in json.load(open(a.regions)).items()}
            mq = np.quantile(guide[mask], [0.02, 0.98])  # guide side on the plate mask alone: the gap is the plate's
            gm = {k: box_mean(guide, mask, b) / (mq[1] - mq[0]) for k, b in boxes.items()}
            om = {k: box_mean(close, both, b) for k, b in boxes.items()}
            rep["pairs"] = {n: {"guide_gap": round(float(gm[x] - gm[y]), 4),
                                "call": pair_order(gm[x], gm[y], om[x], om[y], PAIR_MARGIN)}
                            for n, (x, y) in json.load(open(a.pairs)).items()}
            rep["reversed_pairs"] = sum(v["call"] == "reversed" for v in rep["pairs"].values())
    ImageDraw.Draw(sheet).text((8, 10), "plate | guide (lighter = closer) | ours | rank difference (red = ours closer)"
                               f"   IoU {iou:.3f}   rho {rho:.3f}", fill=(255, 255, 255))
    sheet.save(a.out, quality=90)
    print(json.dumps(rep))


if __name__ == "__main__":
    main()
