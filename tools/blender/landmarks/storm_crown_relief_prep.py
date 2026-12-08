"""Storm Crown gate: the relief height maps the gate builder carves from, cut and cleaned from the scan height fields.

  work/.venv/Scripts/python -I tools/blender/landmarks/storm_crown_relief_prep.py IN_DIR OUT_DIR
  IN_DIR  work/storm-crown/relief (written by work/storm-crown/scan_heightfield.py: float32 depth toward the viewer,
          NaN where empty, row 0 = top, column 0 = the viewer's left)
  OUT_DIR assets/source/landmarks/storm_crown_kit/relief

Each map is float16, 0 (the wall) to 1 (the most proud point), row 0 = top, column 0 = the viewer's left, sampled at
about 0.06 studs over the rectangle parts.json gives it on the gate. Three sources, all CC-BY-4.0 (assets/CREDITS.md):
  serpent  nguyengiss "Dragon Relief", whole: the pier panels (13.8 x 20.4)
  wing     Shahriar Shahrabi "Farvahar Highpoly", the left wing only (tip at the left): the lintel, mirrored for the
           right wing (31.8 x 10.4). The scan's photogrammetry speckle is cleaned first: stray points in sparse
           neighbourhoods dropped, then a 7-pixel max (fills the gaps between samples) and a 3-pixel mean.
  head     DTA DESIGN STUDIO "DRAGON RELIEF", the head cropped from its frame and coils under a soft superellipse
           mask: the keystone (9.0 x 15.2)
Each also gets a _low twin, blurred to the LOW mesh's 0.24-stud grid, so the LOW mass matches the HIGH it is baked from.
"""
import json
import sys
from pathlib import Path

import numpy as np
from numpy.lib.stride_tricks import sliding_window_view as sw

SPECS = {
    "serpent": dict(src="serpent", crop=(0.0, 1.0, 0.0, 1.0), floor=0.0, hi_p=99.7, size=(13.8, 20.4)),
    "wing": dict(src="farvahar", crop=(0.062, 0.430, 0.462, 0.694), floor=0.0, hi_p=99.9, size=(31.8, 10.4), clean=True,
                 post=dict(bar=(0.55, 0.5, 0.5, 0.02, 6), fill_rim=0.3, min_blob=60, renorm=99.5,
                           denoise=(0.012, 4), notch_rows=0.3)),
    "head": dict(src="dta", crop=(0.17, 0.83, 0.035, 0.70), floor=0.30, hi_p=99.95, size=(9.0, 15.2),
                 mask=(0.5, 0.47, 0.5, 0.53, 3.0, 0.12), cut_top=0.03),
}
STEP = 0.06  # studs per sample of the stored map
LOW_STEP = 0.24


def win(a, k, fn):
    p = k // 2
    return fn(sw(np.pad(a, p, mode="edge"), (k, k)), axis=(2, 3))


def resample(h, rows, cols):
    """Bilinear resample to rows x cols."""
    r = np.linspace(0, h.shape[0] - 1, rows)
    c = np.linspace(0, h.shape[1] - 1, cols)
    r0 = np.clip(np.floor(r).astype(int), 0, h.shape[0] - 2)
    c0 = np.clip(np.floor(c).astype(int), 0, h.shape[1] - 2)
    fr, fc = (r - r0)[:, None], (c - c0)[None, :]
    a, b = h[r0][:, c0], h[r0][:, c0 + 1]
    d, e = h[r0 + 1][:, c0], h[r0 + 1][:, c0 + 1]
    return (a * (1 - fc) + b * fc) * (1 - fr) + (d * (1 - fc) + e * fc) * fr


def blur(h, sigma_px):
    """Separable Gaussian blur."""
    if sigma_px < 0.5:
        return h
    k = int(3 * sigma_px) * 2 + 1
    x = np.arange(k) - k // 2
    g = np.exp(-0.5 * (x / sigma_px) ** 2)
    g /= g.sum()
    p = k // 2
    h = np.pad(h, ((p, p), (0, 0)), mode="edge")
    h = sum(g[i] * h[i:i + h.shape[0] - 2 * p] for i in range(k))
    h = np.pad(h, ((0, 0), (p, p)), mode="edge")
    return sum(g[i] * h[:, i:i + h.shape[1] - 2 * p] for i in range(k))


def prep(D, crop, floor, hi_p, clean=False, mask=None, cut_top=0.0, **_):
    H, W = D.shape
    u0, u1, v0, v1 = crop
    D = D[int(v0 * H):int(v1 * H), int(u0 * W):int(u1 * W)].astype(np.float64)
    valid = np.isfinite(D)
    if clean:
        dens = win(valid.astype(np.float64), 9, np.mean)
        valid &= dens > 0.35  # a lone sample in an empty neighbourhood is speckle, not stone
        M = win(np.where(valid, D, -1e9), 7, np.max)
        valid = M > -1e8
        D = win(np.where(valid, M, np.nanmin(D)), 3, np.mean)
    lo, hi = np.percentile(D[valid], [2.0, hi_p])
    h = np.clip((D - lo) / (hi - lo), 0, 1)
    h = np.clip((h - floor) / (1 - floor), 0, 1)
    h[~valid] = 0
    if mask:
        cx, cy, rx, ry, pw, feather = mask
        yy, xx = np.mgrid[0:h.shape[0], 0:h.shape[1]]
        r = (np.abs((xx / h.shape[1] - cx) / rx) ** pw + np.abs((yy / h.shape[0] - cy) / ry) ** pw) ** (1 / pw)
        h *= np.clip((1.0 - r) / feather, 0, 1)
    h[:int(cut_top * h.shape[0])] = 0  # the head scan's frame moulding runs along the top
    return h


def post(h, bar=None, fill_rim=None, min_blob=0, renorm=None, denoise=None, notch_rows=0.0):
    """Clean a stored map (round 3, wings): bar = (col_min, row_max, h_min, sd_max, grow_px) drops the Farvahar's ring
    arc, the smooth plateau at the wing root's top that read as a plank; fill_rim fills scan dropouts (holes enclosed by
    stone whose rim averages above it) harmonically, leaving the dark gaps between feather tips; min_blob drops stray
    specks smaller than that many samples; denoise = (thr, grow): where the scan's sample noise (the local residual from a
    3 x 3 median) passes thr, the patch (grown by grow samples) takes a smoothed median; notch_rows closes the small dark
    notches in that top fraction of rows (the speckle at the tips' top edge), never the gaps between the lower tips;
    renorm rescales so that percentile of the carving reaches 1 again."""
    from scipy import ndimage as ndi
    h = h.copy()
    R, C = h.shape
    yy, xx = np.mgrid[0:R, 0:C]
    if bar:
        cmin, rmax, hmin, sdmax, grow = bar
        g = ndi.gaussian_filter(h, 1.0)
        sd = ndi.generic_filter(g, np.std, size=9)
        cand = (h > hmin) & (sd < sdmax) & (xx > cmin * C) & (yy < rmax * R)
        lab, n = ndi.label(cand)
        if n:
            big = lab == 1 + int(np.argmax(ndi.sum(cand, lab, range(1, n + 1))))
            h[ndi.binary_dilation(big, iterations=grow)] = 0.0
    on = ndi.binary_opening(h > 0.02, iterations=1)  # thin strips (under 3 samples, 0.18 studs) are scan residue
    h[~on] = 0.0
    if min_blob:
        lab, n = ndi.label(on)
        if n:
            sizes = ndi.sum(on, lab, range(1, n + 1))
            h[np.isin(lab, 1 + np.flatnonzero(sizes < min_blob))] = 0.0
            on = h > 0.02
    if fill_rim is not None:
        holes = ~on & ndi.binary_fill_holes(on)
        lab, n = ndi.label(holes)
        fill = np.zeros_like(holes)
        for k in range(1, n + 1):
            comp = lab == k
            rim = ndi.binary_dilation(comp, iterations=2) & ~comp
            if h[rim].mean() > fill_rim:
                fill |= comp
        if fill.any():
            known = ~fill
            f = np.where(known, h, ndi.gaussian_filter(ndi.grey_closing(h, size=(7, 7)), 1.0))
            for _ in range(1500):  # harmonic fill from the rim inward
                f = np.where(known, h, 0.25 * (np.roll(f, 1, 0) + np.roll(f, -1, 0) + np.roll(f, 1, 1) + np.roll(f, -1, 1)))
            h = f
    if denoise:
        thr, grow = denoise
        res = ndi.gaussian_filter(np.abs(h - ndi.median_filter(h, 3)), 2.0)
        bad = ndi.binary_dilation(ndi.binary_closing(res > thr, iterations=3), iterations=grow) & (h > 0.02)
        wgt = ndi.gaussian_filter(bad.astype(float), 2.0)
        sm = ndi.gaussian_filter(ndi.median_filter(ndi.median_filter(h, 5), 5), 1.2)
        h = h * (1 - wgt) + sm * wgt
    if notch_rows:
        on = h > 0.02
        new = ndi.binary_closing(on, iterations=2) & ~on & (yy < notch_rows * R)
        h[new] = ndi.gaussian_filter(ndi.grey_closing(h, size=(7, 7)), 1.0)[new]
    if renorm:
        h = np.clip(h / max(1e-6, np.percentile(h[h > 0.02], renorm)), 0, 1)
    return h


def main():
    src, dst = Path(sys.argv[1]), Path(sys.argv[2])
    dst.mkdir(parents=True, exist_ok=True)
    info = {}
    for name, sp in SPECS.items():
        D = np.load(src / f"{sp['src']}.npy", allow_pickle=False)
        h = prep(D, **sp)
        w, ht = sp["size"]
        cols, rows = round(w / STEP) + 1, round(ht / STEP) + 1
        hi = np.clip(resample(h, rows, cols), 0, 1)
        if sp.get("post"):
            hi = post(hi, **sp["post"])
        lo = np.clip(blur(hi, 0.5 * LOW_STEP / STEP), 0, 1)
        np.save(dst / f"{name}.npy", hi.astype(np.float16), allow_pickle=False)
        np.save(dst / f"{name}_low.npy", lo.astype(np.float16), allow_pickle=False)
        info[name] = {"source": f"{sp['src']}.npy", "crop_uv": sp["crop"], "size_studs": [w, ht], "shape": [rows, cols],
                      "coverage": round(float((hi > 0.02).mean()), 3), "mean": round(float(hi.mean()), 3)}
        print(name, info[name])
    (dst / "relief.json").write_text(json.dumps(info, indent=1))


if __name__ == "__main__":
    main()
