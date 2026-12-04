"""Iron Bull texture pass: the supplied sculpt's beige armour becomes battered dark iron, rusted in its hollows and worn
bright at its edges; hide, leather and skin keep their colour; the eyes and the shield's sigil turn amber and glow.

    python tools/blender/bull_import/retexture.py SRC_DIR OUT_DIR

SRC_DIR holds the maps pulled from Iron-Bull-PBR.glb (texture_diffuse.png, texture_metallic-texture_roughness.png).
The UVs and geometry are untouched, so each map is edited texel by texel at its own 2048 size. Writes into OUT_DIR:
T_IronBull_diffuse.png, _metalness.png, _roughness.png, _emissive.png (the glow mask), and
_metallicRoughness.png (glTF packing: G roughness, B metalness) for the before/after renders.
"""
import os
import sys

import numpy as np
from PIL import Image, ImageFilter

SRC, OUT = sys.argv[1], sys.argv[2]
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(7)

d = np.asarray(Image.open(os.path.join(SRC, "texture_diffuse.png")).convert("RGB")).astype(np.float32) / 255
mr = np.asarray(Image.open(os.path.join(SRC, "texture_metallic-texture_roughness.png")).convert("RGB")).astype(np.float32) / 255
H, W = d.shape[:2]
rough0 = mr[..., 1]


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def blur(a, r):
    im = Image.fromarray(np.clip(a * 255, 0, 255).astype(np.uint8))
    return np.asarray(im.filter(ImageFilter.GaussianBlur(r))).astype(np.float32) / 255


def fbm(octaves=5, base=8):
    """Value noise in UV space, 0..1: rust gathers in patches rather than evenly."""
    acc, amp, tot = np.zeros((H, W), np.float32), 1.0, 0.0
    for k in range(octaves):
        n = base * 2 ** k
        g = Image.fromarray((rng.random((n, n)) * 255).astype(np.uint8)).resize((W, H), Image.BICUBIC)
        acc += amp * np.asarray(g).astype(np.float32) / 255
        tot += amp
        amp *= 0.55
    acc /= tot
    return (acc - acc.min()) / (acc.max() - acc.min())


L = d @ np.array([0.3, 0.59, 0.11], np.float32)
mx, mn = d.max(2), d.min(2)
sat = (mx - mn) / np.maximum(mx, 1e-3)
skin = smooth(0.0, 0.03, d[..., 2] - d[..., 0])  # the blue-grey hide reads bluer than red
# Glow: the eyes' and the sigil's saturated red, grown by two texels so the amber has no dark rim
# (a looser red test catches the sigil's whole painted triangle, not only its brightest edge, so it is kept to the UV
# boxes that hold the sigil and the two eyes, in 128-texel cells: rows 12-14 x cols 4-6, row 0 x cols 4-5, row 4 x col 2)
red = (d[..., 0] > 0.35) & (d[..., 0] > d[..., 1] * 1.8) & (sat > 0.4)
loose = (d[..., 0] > 0.28) & (d[..., 0] > d[..., 1] * 1.5) & (sat > 0.3)
cells = np.zeros((H, W), bool)
for r0, r1, c0, c1 in ((12, 15, 4, 7), (0, 1, 4, 6), (4, 5, 2, 3)):
    cells[r0 * 128:r1 * 128, c0 * 128:c1 * 128] = True
red |= loose & cells
glow = smooth(0.15, 0.5, blur(red.astype(np.float32), 1.5))

# Armour: the light, low-saturation plates and straps
metal = smooth(0.16, 0.34, L) * (1 - smooth(0.24, 0.32, sat)) * (1 - skin) * (1 - glow)
noise = fbm()
cavity = np.clip((blur(L, 6) - L) * 6, 0, 1)  # darker than its surroundings: a hollow, a seam, a rivet's ring
edge = np.clip((L - blur(L, 4)) * 8, 0, 1)    # lighter than its surroundings: a raised edge or a rivet head
rust = smooth(0.42, 0.72, 0.75 * noise + 0.8 * cavity) * metal
wear = edge * (1 - rust) * metal

iron_l = 0.035 + 0.30 * L
iron = iron_l[..., None] * np.array([1.0, 0.97, 0.93], np.float32) / 0.97
steel = iron + 0.11 * wear[..., None]
rust_col = np.array([0.30, 0.135, 0.06], np.float32) * (0.55 + 0.9 * L[..., None]) * (0.8 + 0.4 * noise[..., None])
armour = steel * (1 - 0.85 * rust[..., None]) + rust_col * 0.85 * rust[..., None]
other = d * 0.88  # hide and leather a shade darker so the iron does not float above them
out = other * (1 - metal[..., None]) + armour * metal[..., None]
amber = np.array([1.0, 0.56, 0.13], np.float32)
out = out * (1 - glow[..., None]) + amber * glow[..., None]

metalness = 0.9 * metal * (1 - rust)
roughness = rough0 * (1 - metal) + (0.40 + 0.22 * noise - 0.1 * wear) * metal
roughness = roughness * (1 - rust) + 0.88 * rust
roughness = roughness * (1 - glow) + 0.35 * glow


def save(a, name, mode="L"):
    Image.fromarray(np.clip(a * 255 + 0.5, 0, 255).astype(np.uint8), mode).save(os.path.join(OUT, name), optimize=True)


save(out, "T_IronBull_diffuse.png", "RGB")
save(metalness, "T_IronBull_metalness.png")
save(roughness, "T_IronBull_roughness.png")
save(glow, "T_IronBull_emissive.png")
save(np.stack([np.ones_like(L), roughness, metalness], -1), "T_IronBull_metallicRoughness.png", "RGB")
print("RETEXTURE metal %.3f rust %.3f of metal, glow texels %d" % (metal.mean(), rust.sum() / max(metal.sum(), 1),
                                                                  int((glow > 0.5).sum())))
