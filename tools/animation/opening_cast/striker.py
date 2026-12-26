"""An answer to a blow as the one who struck it sees it: his fight camera, he himself in front, every part of Anselm in its own tone, robe, hair and polearm on. No Blender, seconds a row.

    python tools/animation/opening_cast/striker.py OUT.jpg front|back|left|right[@STUDS] DRAFT.py ... [--times 0,.05,...]

Whoever strikes from his left stands at his left: a body thrown away from the blow goes away from that camera, and a side bend that is clear from in front is a lump there (film 746, 25 Dec).
"""
import os
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent)]
import black_strip as B  # noqa: E402
import blind_pair as P  # noqa: E402
import shen_lib as L  # noqa: E402

TURN = {"front": 0, "back": 180, "left": -90, "right": 90}
TIMES = (0, .05, .1, .15, .2, .27, .35, .45, .6, .75)
CUT = (120, 50, 400, 320)


def dress(part, mesh):
    """(part, its tone): white hair and beard, dark beads, pale face and hands, the two arms lighter than the robe, so that a face or an arm can be told from cloth."""
    name = mesh.split("_", 1)[-1]
    return part, ((232, 230, 224) if name[:4] in ("Hair", "Bear") else (30, 24, 22) if name == "Beads" else (222, 182, 150) if name == "Head" or "Hand" in name else (190, 96, 60) if part == "Glaive"
                  else (112, 146, 200) if "Arm" in part or "Hand" in part else (44, 62, 116) if "Torso" in part else (24, 26, 34))


def cell(clip, t, cloud, turn, distance, blow=True, hide=False):
    """blow: the cut's thin arc, its sparks and its light on the side that is struck, for the first tenth of a second, the same for every draft."""
    cam, w = B.camera(False, distance), clip.solve(clip.controls(t))[1]
    eye, R, _ = cam
    spin, pts, deep, own, all3 = L.ry(np.radians(turn)), [], [], [], []
    for (part, tone), X in cloud.items():
        v = (X @ w[part][:3, :3].T + w[part][:3, 3]) @ spin.T
        all3.append(v), pts.append(B.project(v, cam)), deep.append((v - eye) @ R[2]), own.append(np.tile(np.array(tone, float), (len(v), 1)))
    pts, deep, own, all3 = np.rint(np.vstack(pts)).astype(int), np.concatenate(deep), np.vstack(own), np.vstack(all3)
    hit = (w["UpperTorso"][:3, :3] @ clip.rig.JOINT["Head"] + w["UpperTorso"][:3, 3] + (0, -.55, 0)) @ spin.T + (0, 0, -.35)  # high on the chest, on the striker's side
    glow = np.clip(1 - t / .13, 0, 1) if blow else 0
    own += (np.array([255, 226, 170]) - own) * (.85 * glow * np.clip(1.25 - np.linalg.norm(all3 - hit, axis=1) / 1.3, 0, 1))[:, None]
    ok = (pts[:, 0] >= 0) & (pts[:, 0] < B.W) & (pts[:, 1] >= 0) & (pts[:, 1] < B.HI)
    first = np.argsort(-deep[ok])  # the nearest is painted last
    light = np.clip(1.25 - .11 * (deep[ok] - deep[ok].min()), .55, 1.2)[:, None]
    a, m = np.zeros((B.HI, B.W, 3), np.uint8), np.zeros((B.HI, B.W), np.uint8)
    x, y = pts[ok][first].T
    a[y, x], m[y, x] = np.clip(own[ok] * light, 0, 255).astype(np.uint8)[first], 255
    im = Image.new("RGB", (B.W, B.HI), (58, 74, 72))
    d = ImageDraw.Draw(im)
    for z in np.arange(-4, 5, 2.0):
        d.line([tuple(p) for p in B.project(np.array([[-9, 0, z], [9, 0, z]]) / B.SCALE + (0, B.SOLE, 0), cam)], fill=(150, 80, 60) if z == 0 else (76, 92, 90), width=2 if z == 0 else 1)
    im.paste(Image.fromarray(a).filter(ImageFilter.MedianFilter(3)), mask=Image.fromarray(m).filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.MinFilter(3)))
    d = ImageDraw.Draw(im)
    if not hide:
        B.player(d, cam, distance)
    if glow > 0:
        hx, hy = B.project(hit[None], cam)[0]
        for a0, far in zip(np.radians((-70, -48, -20, 8, 30, 160, 200)), (30, 46, 38, 50, 28, 18, 22)):
            r0, r1 = 5 + 300 * t, 8 + far * min(1, .45 + 9 * t)
            d.line([hx + r0 * np.cos(a0), hy + r0 * np.sin(a0), hx + r1 * np.cos(a0), hy + r1 * np.sin(a0)], fill=(255, 214, 130), width=2)
        d.line([(hx - 74 + k * 8.5, hy + 30 - 46 * np.sin(np.pi * (k + 1) / 20)) for k in range(19)], fill=(255, 250, 236), width=3 if t < .05 else 1)
    return im.crop(CUT)


def main(out, where, files, times):
    side, _, far = where.partition("@")
    w, h = CUT[2] - CUT[0], CUT[3] - CUT[1]
    im, font = Image.new("RGB", (w * len(times), (h + 20) * len(files)), (24, 24, 28)), ImageFont.truetype("C:/Windows/Fonts/segoeui.ttf", 15)
    d, clouds = ImageDraw.Draw(im), {}
    for k, f in enumerate(files):
        phase, clip = P.draft(f)
        phase = 2 if "_P2_" in clip.name else phase
        cloud = clouds[phase] = clouds.get(phase) or B.points(phase, dress)
        for i, t in enumerate(times):
            im.paste(cell(clip, t, cloud, TURN[side], float(far or 7)), (i * w, k * (h + 20) + 20))
            d.text((i * w + 4, k * (h + 20)), "%.2f s%s" % (t, "  " + os.path.basename(f) if i == 0 else ""), font=font, fill="white")
    im.save(out, quality=90)
    print("wrote", out, im.size)


if __name__ == "__main__":
    a = sys.argv[1:]
    ts = TIMES
    if "--times" in a:
        i = a.index("--times")
        ts = tuple(float(x) for x in a[i + 1].split(","))
        del a[i:i + 2]
    main(a[0], a[1], a[2:], ts)
