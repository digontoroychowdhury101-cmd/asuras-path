"""Skeleton sheets of the Titan's clips: a quick pose read without Blender (pure Python and Pillow).

    python tools/animation/titan/titan_skeleton_sheet.py [Clip,...]   # -> work/titan_anim/skeleton/<Clip>.png

Each sheet shows one row per review time: his bones as lines from the side (his front to the left) and from the
front, the ground line, and each planted foot's ball as a dot. It is a check on staging, silhouette and contacts
before the skinned pose gate (titan_review.py, a heavy.lock Blender job), not a substitute for it.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import titan_clips as tc  # noqa: E402

OUT = tc.ROOT / "work" / "titan_anim" / "skeleton"
CELL, PAD = 260, 10
SCALE = 105  # pixels per rig unit
LIMB = {"L": (200, 70, 60), "R": (50, 110, 200)}


def color(bone):
    for side, c in LIMB.items():
        if bone.startswith(side + "_"):
            return c
    return (40, 40, 40)


def draw_view(d, ox, pos, axes, planted):
    """axes: (horizontal index, sign) for the view; vertical is rig z."""
    R = tc.rig()
    hi, hs = axes
    ground = oy_ground = ox[1] + CELL - 30

    def px(p):
        return (ox[0] + CELL / 2 + hs * p[hi] * SCALE, oy_ground - (p[2] - tc.GROUND) * SCALE)

    d.line([(ox[0] + 6, ground), (ox[0] + CELL - 6, ground)], fill=(120, 100, 80), width=2)
    for b in R["order"]:
        p = R["parent"][b]
        if p and p != "Root":
            d.line([px(pos[p]), px(pos[b])], fill=color(b), width=3)
    for b in ("L_Fingers", "R_Fingers"):
        tip = pos[b] + (pos[b] - pos[b.replace("Fingers", "Hand")]) * 0.6
        d.line([px(pos[b]), px(tip)], fill=color(b), width=3)
    for b in ("L_Toes", "R_Toes"):
        tip = pos[b] + (pos[b] - pos[b.replace("Toes", "Foot")]) * 0.5
        d.line([px(pos[b]), px(tip)], fill=color(b), width=3)
    for side, (ball, down, _) in planted.items():
        if down:
            x, y = px(ball)
            d.ellipse([x - 4, y - 4, x + 4, y + 4], fill=(30, 160, 60))
    x, y = px(pos["Head"])
    d.ellipse([x - 7, y - 7, x + 7, y + 7], outline=(40, 40, 40), width=2)


def times_for(spec):
    L = spec["length"]
    ts = sorted(set([0.0] + list(spec["contacts"]) + [round(L * k / 5, 3) for k in range(1, 5)] + [L]))
    return ts[:8]


def sheet(name, spec):
    ts = times_for(spec)
    img = Image.new("RGB", (2 * CELL + PAD * 3 + 90, len(ts) * (CELL + PAD) + PAD), (236, 234, 228))
    d = ImageDraw.Draw(img)
    for row, t in enumerate(ts):
        own, root_d, _, planted = tc.frame_pose(spec, t)
        _, pos = tc.fk(own, root_d)
        oy = PAD + row * (CELL + PAD)
        d.rectangle([PAD, oy, PAD + CELL, oy + CELL], fill=(250, 249, 246))
        d.rectangle([2 * PAD + CELL, oy, 2 * PAD + 2 * CELL, oy + CELL], fill=(250, 249, 246))
        draw_view(d, (PAD, oy), pos, (1, 1), planted)           # side: his front (-y) to the left
        draw_view(d, (2 * PAD + CELL, oy), pos, (0, 1), planted)  # front: his left on the viewer's right
        mark = " contact" if any(abs(t - c) < 1e-6 for c in spec["contacts"]) else ""
        d.text((3 * PAD + 2 * CELL, oy + 8), "%s\nt %.2f%s" % (name, t, mark), fill=(20, 20, 20))
    OUT.mkdir(parents=True, exist_ok=True)
    path = OUT / (name + ".png")
    img.save(path)
    return path


def main():
    specs = tc.clip_specs()
    only = [c for c in (sys.argv[1].split(",") if len(sys.argv) > 1 else []) if c]
    for name, spec in specs.items():
        if only and name not in only:
            continue
        print(sheet(name, spec))


if __name__ == "__main__":
    main()
