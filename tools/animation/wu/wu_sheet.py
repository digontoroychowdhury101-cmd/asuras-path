"""Lay wu_review.py's renders out as one contact sheet per clip: work/wu_anim/review/p<phase>/sheet_<Clip>.png.

    python tools/animation/wu/wu_sheet.py 1"""
import re
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[3]
phase = int(sys.argv[1])
d = ROOT / "work" / "wu_anim" / "review" / ("p%d" % phase)
clips = {}
for p in d.glob("*_*_*.png"):
    m = re.match(r"(.+)_(q1|front|side)_([\d.]+)\.png$", p.name)
    if m:
        clips.setdefault(m.group(1), []).append(({"q1": 0, "side": 1, "front": 2}[m.group(2)], float(m.group(3)), p))
for name, shots in clips.items():
    shots.sort()
    ims = [Image.open(p).convert("RGB") for _, _, p in shots]
    w, h = ims[0].size
    sheet = Image.new("RGB", (w * len(ims), h + 24), (40, 40, 44))
    draw = ImageDraw.Draw(sheet)
    for i, ((front, t, _), im) in enumerate(zip(shots, ims)):
        sheet.paste(im, (i * w, 24))
        draw.text((i * w + 6, 5), "%s %s %.2fs" % (name, ("q1", "side", "front")[front], t), fill=(235, 235, 235))
    sheet.save(d / ("sheet_%s.png" % name))
    print("sheet", name, len(ims))
