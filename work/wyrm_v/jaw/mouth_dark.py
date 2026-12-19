"""Skarn's mouth interior, step 2 (19 Dec): python mouth_dark.py OCC.json SRC.png OUT.png [MASK.png]
Multiplies the diffuse under the mouth's triangles by a darkening that follows occlusion (smoothstep 0.55..0.92 down to
0.22 of the colour), interpolated across each triangle, so the deep palate, tongue root and throat fall to dark and
the lips and front teeth keep their colour. Alpha is kept. Writes the multiplier as MASK for the proof."""
import json, sys
import numpy as np
from PIL import Image
occj, src, out = sys.argv[1:4]
im = np.asarray(Image.open(src)).astype(np.float64); H, W = im.shape[:2]
mul = np.ones((H, W)); hit = np.zeros((H, W), bool)
def k(o): t = np.clip((o - 0.55) / (0.92 - 0.55), 0, 1); return 1 - 0.78 * t * t * (3 - 2 * t)
for t in json.load(open(occj))["tris"]:
    uv = np.array(t["uv"]); px = np.stack([uv[:, 0] * W - 0.5, (1 - uv[:, 1]) * H - 0.5], 1); m = k(np.array(t["occ"]))
    x0, y0 = np.floor(px.min(0)).astype(int); x1, y1 = np.ceil(px.max(0)).astype(int)
    x0, y0 = max(x0 - 1, 0), max(y0 - 1, 0); x1, y1 = min(x1 + 1, W - 1), min(y1 + 1, H - 1)
    if x1 < x0 or y1 < y0: continue
    gx, gy = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
    a, b, c = px; d = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
    if abs(d) < 1e-9: continue
    l1 = ((b[1] - c[1]) * (gx - c[0]) + (c[0] - b[0]) * (gy - c[1])) / d
    l2 = ((c[1] - a[1]) * (gx - c[0]) + (a[0] - c[0]) * (gy - c[1])) / d
    l3 = 1 - l1 - l2; inside = (l1 >= -0.02) & (l2 >= -0.02) & (l3 >= -0.02)   # a hair over the edge closes seams
    v = l1 * m[0] + l2 * m[1] + l3 * m[2]
    sub = mul[y0:y1 + 1, x0:x1 + 1]; hs = hit[y0:y1 + 1, x0:x1 + 1]
    sub[inside] = np.where(hs[inside], np.minimum(sub[inside], v[inside]), v[inside]); hs[inside] = True
o = im.copy(); o[..., :3] *= mul[..., None]
Image.fromarray(np.clip(o, 0, 255).round().astype(np.uint8), Image.open(src).mode).save(out)
if len(sys.argv) > 4: Image.fromarray((mul * 255).round().astype(np.uint8)).save(sys.argv[4])
print("DARK texels %d darkened(<0.9) %d min %.2f" % (int(hit.sum()), int((mul < 0.9).sum()), mul.min()))
