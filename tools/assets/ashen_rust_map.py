"""Rebuild the Ashen kit's Ash_Rusted_Iron_Color.png outside Blender, from the numpy fields of ashen_climb_kit.py.

    work/.venv/Scripts/python tools/assets/ashen_rust_map.py new OUT.png    win-134 umber rust (the generator's current tones)
    work/.venv/Scripts/python tools/assets/ashen_rust_map.py old OUT.png    the first upload's orange rust, for comparison

The old map rebuilds within 1/255 of the shipped one. Needs numpy and Pillow.
"""
import sys
import numpy as np
from PIL import Image

def field2k(n, beta, seed, stretch=1.0):
    r = np.random.default_rng(seed)
    white = r.standard_normal((n, n), dtype=np.float32)
    spec = np.fft.rfft2(white)
    fy = np.fft.fftfreq(n).astype(np.float32) * n
    fx = np.fft.rfftfreq(n).astype(np.float32) * n
    freq = np.sqrt(fx[None, :] ** 2 + (fy[:, None] * np.float32(stretch)) ** 2) + np.float32(1.0)
    spec /= freq ** np.float32(beta)
    out = np.fft.irfft2(spec, s=(n, n)).astype(np.float32)
    out -= out.mean()
    std = float(out.std())
    if std > 1e-6:
        out /= std
    return out

def colour(rust_c, rust_hi, n=2048):
    m1 = field2k(n, 1.35, 401)
    m2 = field2k(n, 0.75, 402)
    rust_m = np.clip((field2k(n, 1.25, 403) - 0.05) * 1.25 + 0.25 * m2, 0.0, 1.0)
    deep_rust = np.clip((rust_m - 0.45) * 2.0, 0.0, 1.0)
    iron_c = np.array([0.16, 0.165, 0.175], dtype=np.float32) * (0.86 + 0.16 * m1[..., None])
    rc = np.array(rust_c, dtype=np.float32) * (0.85 + 0.18 * m2[..., None])
    rh = np.array(rust_hi, dtype=np.float32)
    col = iron_c * (1.0 - rust_m[..., None]) + rc * rust_m[..., None]
    col = col * (1.0 - 0.45 * deep_rust[..., None]) + rh * (0.45 * deep_rust[..., None])
    return np.clip(col, 0.0, 1.0)

def to_img(col):
    # Blender writes image.pixels bottom row first; flip so row 0 is the top as PNG stores it
    return Image.fromarray(np.round(col[::-1] * 255.0).astype(np.uint8), "RGB")

if __name__ == "__main__":
    mode, out = sys.argv[1], sys.argv[2]
    if mode == "old":
        to_img(colour((0.42, 0.17, 0.075), (0.56, 0.25, 0.10))).save(out)
    else:
        to_img(colour((0.29, 0.18, 0.12), (0.38, 0.24, 0.15))).save(out)
