"""Build a winged dragon's skeleton from measured landmarks (the Azure Wyrm, Skarn), for rig_quadruped.py.

    python3 tools/blender/boss_import/fit_dragon.py LANDMARKS.json GRIDDIR OUTDIR

The quadruped fitter traces each leg up from its paw, but the Wyrm crouches with its feet at four depths and its wings
folded over its back, so the joints are read by hand off grid_views.py's ortho renders instead (wyrm_landmarks.json).
Names follow fit_quadruped.py (Hips, Spine1..4, Neck1..4, Head, Jaw, L_/R_ legs, Tail1..N), so CreatureBones' quadruped
roles drive the body; each wing adds L_Wing1 (humerus), L_Wing2 (forearm), L_Wing3 (the leading finger to the tip) and
Sec_L_Membrane (elbow to the membrane's middle), which rig_quadruped.py keeps to the wing.
Writes OUTDIR/skeleton.json and OUTDIR/overlay_<view>.png: every bone drawn on GRIDDIR/grid_<view>.png.
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

LM, GRID, OUT = (os.path.abspath(a) for a in sys.argv[1:4])
os.makedirs(OUT, exist_ok=True)
lm = json.load(open(LM))
bones = []


def bone(name, parent, head, tail, **extra):
    b = {"name": name, "parent": parent, "head": [round(float(v), 5) for v in head],
         "tail": [round(float(v), 5) for v in tail]}
    b.update({k: [round(float(v), 5) for v in val] for k, val in extra.items()})
    bones.append(b)


spine = [np.array(p, float) for p in lm["spine"]]
pelvis = spine[0]
bone("Root", None, [0, lm["ground"], pelvis[2]], [0, lm["ground"], pelvis[2] + 0.1])
bone("Hips", "Root", spine[0], spine[1])
for i in range(1, len(spine) - 1):
    bone("Spine%d" % i, "Hips" if i == 1 else "Spine%d" % (i - 1), spine[i], spine[i + 1])
chest = "Spine%d" % (len(spine) - 2)
neck = lm["neck"]
for i in range(len(neck) - 1):
    bone("Neck%d" % (i + 1), chest if i == 0 else "Neck%d" % i, neck[i], neck[i + 1])
bone("Head", "Neck%d" % (len(neck) - 1), lm["skull"], lm["nose"])
bone("Jaw", "Head", lm["hinge"], lm["chin"], mouth=lm["mouth"])
for side in ("L", "R"):
    f = lm[side + "_Fore"]
    bone(side + "_Scapula", chest, [np.sign(f["shoulder"][0]) * 0.05, spine[-1][1], spine[-1][2]], f["shoulder"])
    bone(side + "_UpperArm", side + "_Scapula", f["shoulder"], f["elbow"])
    bone(side + "_Forearm", side + "_UpperArm", f["elbow"], f["carpus"])
    bone(side + "_ForePaw", side + "_Forearm", f["carpus"], f["paw"])
    bone(side + "_ForeToes", side + "_ForePaw", f["paw"], f["toe"])
    h = lm[side + "_Hind"]
    bone(side + "_Thigh", "Hips", h["hip"], h["stifle"])
    bone(side + "_Shin", side + "_Thigh", h["stifle"], h["hock"])
    bone(side + "_HindPaw", side + "_Shin", h["hock"], h["paw"])
    bone(side + "_HindToes", side + "_HindPaw", h["paw"], h["toe"])
    w = lm[side + "_Wing"]
    bone(side + "_Wing1", chest, w["root"], w["elbow"])
    bone(side + "_Wing2", side + "_Wing1", w["elbow"], w["wrist"])
    bone(side + "_Wing3", side + "_Wing2", w["wrist"], w["tip"])
    bone("Sec_%s_Membrane" % side, side + "_Wing1", w["elbow"], w["membrane"])
tail = lm["tail"]
for i in range(len(tail) - 1):
    bone("Tail%d" % (i + 1), "Hips" if i == 0 else "Tail%d" % i, tail[i], tail[i + 1])
names = [b["name"] for b in bones]
assert len(set(names)) == len(names) and all(n.isascii() for n in names)
json.dump({"source": lm.get("_note", "")[:60], "frame": "glTF: +Y up, +Z face, +X the beast's left", "bones": bones},
          open(os.path.join(OUT, "skeleton.json"), "w"), indent=1)

# glTF point -> pixel, per grid_views.py's ortho frame (2.0 units over 1000 px about the origin)
VIEWS = {"side": lambda p: (500 - p[2] / 0.002, 500 - p[1] / 0.002),
         "top": lambda p: (500 + p[0] / 0.002, 500 + p[2] / 0.002),
         "front": lambda p: (500 + p[0] / 0.002, 500 - p[1] / 0.002)}
for view, px in VIEWS.items():
    im = Image.open(os.path.join(GRID, "grid_%s.png" % view)).convert("RGB")
    d = ImageDraw.Draw(im)
    for b in bones:
        n = b["name"]
        col = (230, 40, 40) if "L_" in n else (40, 90, 240) if "R_" in n else (30, 170, 60)
        a, c = px(b["head"]), px(b["tail"])
        d.line([a, c], fill=col, width=3)
        d.ellipse([a[0] - 4, a[1] - 4, a[0] + 4, a[1] + 4], outline=(255, 255, 0), width=2)
    im.save(os.path.join(OUT, "overlay_%s.png" % view))
print("SKELETON %d bones -> %s" % (len(bones), os.path.join(OUT, "skeleton.json")))
