"""Depth guide for a reference plate (creator-videos 01_models.md, step 4).

Runs Depth Anything V2 Small (Apache-2.0, the only checkpoint we may use) on the plate and writes, beside the plate's
other analysis, at the plate's exact pixel size:

    plate_depth.png   8-bit, lighter = closer
    plate_depth.npy   float32 in 0..1, lighter = closer
    plate_depth.json  plate size and the edge offset

Edge offset: for every strong depth edge, the distance in pixels to the nearest strong plate edge. The median is the
figure checked against the 2 px pilot target; the 90th percentile shows the soft tail.

    work/.venv/Scripts/python tools/modeling/depth_guide.py PLATE OUT_DIR [--mask MASK.npy]

The checkpoint lives in work/models/depth-anything-v2-small-hf (creator's yes to download, 10 Dec 2026).
"""

import argparse
import json
import os

import numpy as np
import torch
from PIL import Image
from scipy import ndimage
from transformers import AutoImageProcessor, AutoModelForDepthEstimation

MODEL = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "work", "models",
                     "depth-anything-v2-small-hf")


def depth(plate):
    proc = AutoImageProcessor.from_pretrained(MODEL)
    model = AutoModelForDepthEstimation.from_pretrained(MODEL).eval()
    with torch.no_grad():
        pred = model(**proc(images=plate, return_tensors="pt")).predicted_depth  # relative inverse depth: bigger = closer
    d = torch.nn.functional.interpolate(pred[:, None], size=plate.size[::-1], mode="bicubic", align_corners=False)
    d = d[0, 0].numpy().astype(np.float32)
    return (d - d.min()) / max(float(d.max() - d.min()), 1e-6)


def edges(img, keep):
    """Strongest `keep` fraction of Sobel gradient magnitude, after a 1 px blur to drop noise."""
    g = ndimage.gaussian_filter(img.astype(np.float32), 1.0)
    mag = np.hypot(ndimage.sobel(g, 0), ndimage.sobel(g, 1))
    return mag >= np.quantile(mag, 1 - keep)


def edge_offset(plate, dmap, mask=None, keep=0.08):
    lum = np.asarray(plate.convert("L"), np.float32) / 255
    pe, de = edges(lum, keep), edges(dmap, keep)
    dist = ndimage.distance_transform_edt(~pe)  # distance of every pixel to the nearest plate edge
    sel = de if mask is None else de & ndimage.binary_dilation(mask, iterations=4)
    v = dist[sel]
    return {"median_px": round(float(np.median(v)), 2), "p90_px": round(float(np.quantile(v, 0.9)), 2),
            "edge_pixels": int(v.size)}


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("plate")
    ap.add_argument("out")
    ap.add_argument("--mask", help="optional boolean .npy at the plate's size; edges are scored inside it only")
    a = ap.parse_args()
    plate = Image.open(a.plate).convert("RGB")
    d = depth(plate)
    assert d.shape == (plate.height, plate.width), "guide must be at the plate's exact size"
    os.makedirs(a.out, exist_ok=True)
    np.save(os.path.join(a.out, "plate_depth.npy"), d)
    Image.fromarray((d * 255 + 0.5).astype(np.uint8)).save(os.path.join(a.out, "plate_depth.png"))
    mask = np.load(a.mask) if a.mask else None
    assert mask is None or mask.shape == (plate.height, plate.width), "mask must be at the plate's size"
    rep = {"plate": a.plate, "size": [plate.width, plate.height], "edge_offset": edge_offset(plate, d, mask)}
    with open(os.path.join(a.out, "plate_depth.json"), "w") as f:
        json.dump(rep, f, indent=1)
    print(json.dumps(rep))


if __name__ == "__main__":
    main()
