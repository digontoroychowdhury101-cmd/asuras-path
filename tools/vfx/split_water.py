"""The four pictures of water that stands up as the split lake's furrows burst (and as a hunting light leaps out of it), cut out of our own liquid
simulation. python tools/vfx/split_water.py RENDERS OUT   (RENDERS: r_067_cold.png, r_133, r_233, r_367, 880 x 450, see-through, lit cold)"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image

for n, ms in enumerate((67, 133, 233, 367), 1):
    a = np.asarray(Image.open(Path(sys.argv[1], f"r_{ms:03d}_cold.png")).convert("RGBA").crop((400, 152, 704, 380)).resize((512, 384), Image.LANCZOS), float).copy()
    x, y = np.minimum(np.arange(512), np.arange(512)[::-1]) / 26, np.arange(384) / 26; soft = np.clip(np.minimum(x[None], y[:, None]), 0, 1)
    a[..., 3] *= soft * soft * (3 - 2 * soft); a[-2:, :, 3] = 0  # it thins out towards three sides; at the foot it stands in the lake
    Image.fromarray(a.astype(np.uint8), "RGBA").save(Path(sys.argv[2], f"VOW_SPLIT_{n}.png"))
