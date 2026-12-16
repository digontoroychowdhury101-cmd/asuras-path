"""Regrade the Bellwood giant crown bronze colour map from verdigris green to aged dark bronze.

Keeps each pixel's luminance (all wear, edge and cavity detail) and replaces only its hue:
base dark bronze, worn high points lighter and warmer, cavities a duller brown; the old moss flecks are
softened in value so they read as rubbed wear.
Writes <map>_nogreen.png beside the source; never touches the source.
Run: work/.venv/Scripts/python tools/blender/landmarks/bellwood_bronze_nogreen.py
"""
from pathlib import Path

import numpy as np
from PIL import Image

SRC = Path("assets/source/landmarks/bellwood_face/maps/Vesp_Bellwood_GiantCrown__Bronze_Color.png")
DST = SRC.with_name(SRC.stem + "_nogreen.png")
W = np.array([0.2126, 0.7152, 0.0722], np.float32)

BASE = np.array([58, 44, 30], np.float32)   # aged dark bronze
WORN = np.array([74, 55, 34], np.float32)   # rubbed high points: lighter, a touch warmer, not orange
DULL = np.array([52, 43, 34], np.float32)   # cavities, duller brown
KNEE, SOFT = 60.0, 0.6                      # old moss flecks (lum 60-97) are compressed so they read as wear, not paint


def unit_lum(c):
    return c / float(c @ W)


def stats(rgb):
    f = rgb.reshape(-1, 3).astype(np.float32)
    return f.mean(0), float((f[:, 1] > f[:, 0]).mean()), float((f @ W).mean())


def smooth(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def grade(rgb):
    f = rgb.astype(np.float32)
    y = f @ W
    worn = smooth(y, 58, 80)
    dull = smooth(-y, -40, -20)
    tint = (unit_lum(BASE)[None, None] * (1 - worn - dull)[..., None]
            + unit_lum(WORN)[None, None] * worn[..., None]
            + unit_lum(DULL)[None, None] * dull[..., None])
    yy = np.where(y > KNEE, KNEE + (y - KNEE) * SOFT, y)
    out = np.clip(tint * yy[..., None], 0, 255)
    return np.round(out).astype(np.uint8)


def main():
    rgb = np.asarray(Image.open(SRC).convert("RGB"))
    new = grade(rgb)
    assert new.shape == rgb.shape == (2048, 2048, 3)
    m0, gr0, y0 = stats(rgb)
    m1, gr1, y1 = stats(new)
    assert gr1 < 0.02, gr1
    assert abs(y1 / y0 - 1) <= 0.10, (y0, y1)
    Image.fromarray(new).save(DST, optimize=True)
    print(f"before mean RGB {m0.round(1)} G>R {gr0:.4f} lum {y0:.2f}")
    print(f"after  mean RGB {m1.round(1)} G>R {gr1:.4f} lum {y1:.2f}")
    f = new.reshape(-1, 3).astype(int)
    print("B>G share", float((f[:, 2] > f[:, 1]).mean()), "R>=G>=B share", float(((f[:, 0] >= f[:, 1]) & (f[:, 1] >= f[:, 2])).mean()))
    print("wrote", DST)


if __name__ == "__main__":
    main()
