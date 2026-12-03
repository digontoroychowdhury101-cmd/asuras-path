"""Fit a biped colossus skeleton to an unrigged boss sculpt (the Slumbering Titan), so it can be fully animated: legs,
arms, hands, head, plus its back-carried column and antler branch as secondary bones.

    python3 tools/blender/boss_import/fit_colossus.py GLB LANDMARKS.json [OUTDIR]

Frame: glTF, +Y up, the face toward +Z, so +X is the Titan's LEFT. Writes OUTDIR/skeleton.json (bones: name, parent,
head, tail, in glTF units; the same schema fit_quadruped.py writes, read by rig_colossus.py) and overlay views: the
point cloud (skeleton_side/top/front.png) and, when grid_views.py has rendered OUTDIR/grid, the skeleton drawn on those
exact orthographic renders (skeleton_grid_<view>.png).

The Titan is hunched: its hands hang to the knee and to the ground, and the head is sunk under the shoulder slab, so a
midline guess finds neither. LANDMARKS.json holds a seed for every joint, measured on the grid renders. Below the torso
each limb is then fitted to the point cloud: it is traced upward from its foot or fingertips through horizontal
cross-sections (8-connected blobs on a 12 mm grid, fit_quadruped.blobs), always taking the blob nearest the last centre,
until it widens into the torso; every joint of that limb inside the traced height range moves to the trace centre at
its own height. A snap further than MAX_SNAP from the seed is refused and reported, so a trace that jumped onto another
limb never moves a joint. Joints above the torso merge (shoulders, spine, neck, head) keep their measured seeds.
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "../../.."))
sys.path.insert(0, os.path.join(ROOT, "tools/blender/bull_import"))
sys.path.insert(0, HERE)
import glb  # noqa: E402
from fit_quadruped import LIMB_CELLS, TORSO_CELLS, blobs, overlay  # noqa: E402

MAX_SNAP = 0.12   # glTF units a traced joint may move from its seed
STEP = 0.01       # trace slice spacing
# Bottom-up joints each trace may snap; it starts under the first. The feet lie flat, so toe and ball keep their seeds
# and a leg is traced from under its ankle.
LIMBS = {
    "L_leg": ("ankle", "knee", "hip"), "R_leg": ("ankle", "knee", "hip"),
    "L_arm": ("tips", "knuckles", "wrist", "elbow", "shoulder", "clavicle"),
    "R_arm": ("tips", "knuckles", "wrist", "elbow", "shoulder", "clavicle"),
}


def trace(pos, seed_xz, start, top):
    """Centreline of one limb from its lowest cross-section upward: (height, x, z) rows."""
    track, last, miss = [], np.array(seed_xz), 0
    for h in np.arange(start, top, STEP):
        band = pos[np.abs(pos[:, 1] - h) < 0.006]
        bs = [b for b in blobs(band[:, [0, 2]]) if b[1] >= LIMB_CELLS and np.linalg.norm(b[0] - last) < 0.15]
        if not bs:
            miss += 1
            if miss > 3:
                break
            continue
        c, area, _ = min(bs, key=lambda b: np.linalg.norm(b[0] - last))
        if area > TORSO_CELLS:
            break
        miss = 0
        track.append((h, c[0], c[1]))
        last = c
    return np.array(track).reshape(-1, 3)


def fit(path, lm):
    pos = glb.Glb(path).pos
    ground = pos[:, 1].min()
    P = {k: np.array(v, float) for k, v in lm.items() if not k.startswith("_") and not isinstance(v, dict)}
    report = []
    for limb, order in LIMBS.items():
        seeds = {k: np.array(v, float) for k, v in lm[limb].items()}
        for j in set(seeds) - set(order):
            P["%s_%s" % (limb, j)] = seeds[j]
        low = seeds[order[0]]
        start = ground + 0.004 if limb.endswith("leg") else max(ground + 0.004, low[1] - 0.03)
        t = trace(pos, low[[0, 2]], start, seeds[order[-1]][1])
        top = t[-1, 0] if len(t) else start
        for j in order:
            s = seeds[j]
            P["%s_%s" % (limb, j)] = s
            if len(t) == 0 or not (t[0, 0] - 0.02 <= s[1] <= top):
                report.append("%s %s seed kept (above the trace top %.2f)" % (limb, j, top))
                continue
            i = int(np.argmin(np.abs(t[:, 0] - s[1])))
            snapped = np.array([t[i, 1], s[1], t[i, 2]])
            d = np.linalg.norm(snapped - s)
            if d > MAX_SNAP:
                report.append("%s %s snap refused (%.3f from seed)" % (limb, j, d))
                continue
            P["%s_%s" % (limb, j)] = snapped
            report.append("%s %s snapped %.3f" % (limb, j, d))
        report.append("%s trace %.2f..%.2f (%d slices)" % (limb, t[0, 0] if len(t) else 0, top, len(t)))
    bones = []

    def bone(name, parent, head, tail):
        bones.append({"name": name, "parent": parent, "head": [round(float(v), 5) for v in head],
                      "tail": [round(float(v), 5) for v in tail]})

    pelvis = P["pelvis"]
    bone("Root", None, [pelvis[0], ground, pelvis[2]], [pelvis[0], ground, pelvis[2] + 0.1])
    bone("Hips", "Root", pelvis, P["spine1"])
    bone("Spine1", "Hips", P["spine1"], P["spine2"])
    bone("Spine2", "Spine1", P["spine2"], P["spine3"])
    bone("Spine3", "Spine2", P["spine3"], P["chest"])
    bone("Chest", "Spine3", P["chest"], P["neck"])
    bone("Neck", "Chest", P["neck"], P["head"])
    bone("Head", "Neck", P["head"], P["face"])
    bone("Antler", "Head", P["antler_base"], P["antler_tip"])
    bone("Column", "Chest", P["column_base"], P["column_top"])
    for side in ("L", "R"):
        a = lambda j: P["%s_arm_%s" % (side, j)]  # noqa: E731
        bone(side + "_Clavicle", "Chest", a("clavicle"), a("shoulder"))
        bone(side + "_UpperArm", side + "_Clavicle", a("shoulder"), a("elbow"))
        bone(side + "_Forearm", side + "_UpperArm", a("elbow"), a("wrist"))
        bone(side + "_Hand", side + "_Forearm", a("wrist"), a("knuckles"))
        bone(side + "_Fingers", side + "_Hand", a("knuckles"), a("tips"))
        g = lambda j: P["%s_leg_%s" % (side, j)]  # noqa: E731
        bone(side + "_Thigh", "Hips", g("hip"), g("knee"))
        bone(side + "_Shin", side + "_Thigh", g("knee"), g("ankle"))
        bone(side + "_Foot", side + "_Shin", g("ankle"), g("ball"))
        bone(side + "_Toes", side + "_Foot", g("ball"), g("toe"))
    for line in report:
        print("FIT", line)
    return pos, bones


def grid_overlay(bones, out):
    """The skeleton on grid_views.py's renders: ortho scale 2.0 about the origin, 1000 px, so 500 px per unit."""
    gdir = os.path.join(out, "grid")
    views = {"front": lambda p: (500 + p[0] * 500, 500 - p[1] * 500), "side": lambda p: (500 - p[2] * 500, 500 - p[1] * 500),
             "back": lambda p: (500 - p[0] * 500, 500 - p[1] * 500), "top": lambda p: (500 + p[0] * 500, 500 + p[2] * 500)}
    for name, px in views.items():
        src = os.path.join(gdir, "grid_%s.png" % name)
        if not os.path.exists(src):
            continue
        im = Image.open(src).convert("RGB")
        d = ImageDraw.Draw(im)
        for bn in bones:
            h, t = px(bn["head"]), px(bn["tail"])
            col = (220, 30, 30) if bn["name"].startswith("L_") else (30, 70, 230) if bn["name"].startswith("R_") else (20, 170, 50)
            d.line([h, t], fill=col, width=4)
            d.ellipse([h[0] - 5, h[1] - 5, h[0] + 5, h[1] + 5], fill=col)
        im.save(os.path.join(out, "skeleton_grid_%s.png" % name))


def main():
    path = os.path.abspath(sys.argv[1])
    lm = json.load(open(sys.argv[2]))
    stem = os.path.splitext(os.path.basename(path))[0]
    out = sys.argv[3] if len(sys.argv) > 3 else os.path.join(ROOT, "work/boss_import", stem)
    os.makedirs(out, exist_ok=True)
    pos, bones = fit(path, lm)
    with open(os.path.join(out, "skeleton.json"), "w") as f:
        json.dump({"source": os.path.basename(path), "frame": "glTF: +Y up, +Z face, +X the Titan's left",
                   "bones": bones}, f, indent=1)
    overlay(pos, bones, out)
    grid_overlay(bones, out)
    print("BONES", len(bones), "->", out)


if __name__ == "__main__":
    main()
