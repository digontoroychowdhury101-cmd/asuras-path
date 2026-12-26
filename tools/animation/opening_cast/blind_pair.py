"""Two movements as the same plain grey figure, side by side and unnamed, for a blind rater: Anselm's draft beside a professional study clip (CC0).

    python tools/animation/opening_cast/blind_pair.py OUT.png STUDY.glb CLIP [answer] [--npz baked.npz] [--ours 1|2]

Each keeps its own joints and proportions, scaled to one height; no robe, no weapon (what the weapon does is judged on clip_compare's pictures).
Sixteen moments from 0 to the end, seen from the player's fight camera and square from his right. Study clips are looked at, never copied into the game.
"""
import argparse
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent / "reference")]
import black_strip as B  # noqa: E402

W, HI, N, ZOOM = 300, 330, 16, 1.5
SIDES = (("Right", "r"), ("Left", "l"))
BONES = [("pelvis", "waist", .80), ("waist", "neck", .88), ("neck", "head", .34)]
for s in "lr":
    BONES += [("neck", "shoulder_" + s, .5), ("shoulder_" + s, "elbow_" + s, .36), ("elbow_" + s, "wrist_" + s, .29), ("wrist_" + s, "hand_" + s, .27),
              ("pelvis", "hip_" + s, .62), ("hip_" + s, "knee_" + s, .5), ("knee_" + s, "ankle_" + s, .37), ("ankle_" + s, "toe_" + s, .29)]


def draft(name):
    """A draft by its name in shen_answers.DRAFTS, or a file whose clip() returns one (form 1)."""
    import shen_answers as A
    if not name.endswith(".py"):
        return A.DRAFTS[name][0], A.DRAFTS[name][1]()
    import importlib.util
    spec = importlib.util.spec_from_file_location("variant", name)
    m = importlib.util.module_from_spec(spec)
    sys.path.insert(0, str(Path(name).resolve().parent))  # a draft may build on another one
    spec.loader.exec_module(m)
    return getattr(m, "PHASE", 1), m.clip()


def ours(name, npz=None):
    phase, clip = draft(name)
    return ours_of(clip, phase, npz), clip.keys[-1][0]


def ours_of(clip, phase, npz=None):
    """The plain figure's joints at a time, from the raw keys or from a finished bake."""
    J, cloud, end = clip.rig.JOINT, B.points(phase), clip.keys[-1][0]
    far = lambda part, w: cloud[part][np.argmax((cloud[part] - J[part]) @ np.array(w))]  # noqa: E731
    rest = {"pelvis": ("LowerTorso", J["LowerTorso"]), "waist": ("UpperTorso", J["UpperTorso"]), "neck": ("Head", J["Head"]), "head": ("Head", J["Head"] + (0, .62, -.08))}
    for S, s in SIDES:
        for key, part in (("shoulder", "UpperArm"), ("elbow", "LowerArm"), ("wrist", "Hand"), ("hip", "UpperLeg"), ("knee", "LowerLeg"), ("ankle", "Foot")):
            rest["%s_%s" % (key, s)] = (S + part, J[S + part])
        arm = J[S + "Hand"] - J[S + "LowerArm"]
        rest["hand_" + s] = (S + "Hand", J[S + "Hand"] + .38 * arm / np.linalg.norm(arm))
        toe = far(S + "Foot", (0, 0, -1))
        rest["toe_" + s] = (S + "Foot", np.array([toe[0], J[S + "Foot"][1] * .6 + toe[1] * .4, toe[2]]))
    if npz:
        z = np.load(npz)
        order, times = [str(p) for p in z["parts"]], np.asarray(z["t"], float)

        def world(t):
            i = int(np.abs(times - t).argmin())
            return {p: z_world[i][k] for k, p in enumerate(order)}
        z_world = z["world"]
    else:
        def world(t):
            return clip.solve(clip.controls(t))[1]

    def pose(t):
        w = world(min(t, end))
        return {k: w[p][:3, :3] @ np.asarray(v, float) + w[p][:3, 3] for k, (p, v) in rest.items()}
    return pose


def study(glb, name):
    from gltf_motion import Motion
    m = Motion(glb)
    anim = next(a for a in m.animations if a["name"] == name)
    tracks, at = m.tracks(anim), {n: i for i, n in enumerate(m.names)}
    end = max(float(np.max(m.accessor(s["input"]))) for s in anim["samplers"])
    node = {"pelvis": "pelvis", "waist": "spine_02", "neck": "neck_01", "head": "Head"}
    for s in "lr":
        node.update({k + "_" + s: v + "_" + s for k, v in (("shoulder", "upperarm"), ("elbow", "lowerarm"), ("wrist", "hand"), ("hand", "middle_02"), ("hip", "thigh"),
                                                          ("knee", "calf"), ("ankle", "foot"), ("toe", "ball"))})

    def pose(t):
        w = m.world(m.local_trs(tracks, np.array([min(t, end)])))
        p = {k: np.asarray(w)[0][at[n]][:3, 3] * (-1, 1, -1) if np.asarray(w).ndim == 4 else np.asarray(w[at[n]])[0][:3, 3] * (-1, 1, -1) for k, n in node.items()}
        p["head"] = p["head"] + .55 * (p["head"] - p["neck"])
        return p
    return pose, end


def length(p):
    d = lambda a, b: np.linalg.norm(p[a] - p[b])  # noqa: E731
    return d("ankle_l", "knee_l") + d("knee_l", "hip_l") + d("pelvis", "waist") + d("waist", "neck")


def middle(pose, end):
    """Where the pictures are centred (studs of the rig: sideways, forward and back), so that a long step stays inside them."""
    way = np.array([pose(end * i / 15)["pelvis"] for i in range(16)])
    return ((way.max(0) + way.min(0)) / 2)[[0, 2]]


def draw(p, side, at=(0.0, 0.0)):
    eye, R, k = B.camera(side)
    k = k * ZOOM * (0.76 if side else 1.0)
    q = {n: (v - eye) @ R.T for n, v in p.items()}
    mid = (np.array([0 if side else at[0], B.SOLE + 2.9, at[1] if side else 0]) - eye) @ R.T
    px = lambda v: (W / 2 + k * (v[0] / v[2] - mid[0] / mid[2]), HI / 2 - k * (v[1] / v[2] - mid[1] / mid[2]))  # noqa: E731
    im = Image.new("RGB", (W, HI), (205, 207, 211))
    d = ImageDraw.Draw(im)
    for z in (-2, 0, 2):
        ends = np.array([[-9, B.SOLE, z], [9, B.SOLE, z]]) if not side else np.array([[0, B.SOLE, z], [0, B.SOLE - .25, z]])
        d.line([px(v) for v in (ends - eye) @ R.T], fill=(150, 80, 60) if z == 0 else (180, 182, 186), width=2)
    for a, b, w in sorted(BONES, key=lambda x: -(q[x[0]][2] + q[x[1]][2])):
        g = 62 if a.endswith("_l") or b.endswith("_l") else 122 if a.endswith("_r") or b.endswith("_r") else 92
        for grow, tone in ((3, (28, 29, 32)), (0, (g, g + 2, g + 6))):
            u, v, r = px(q[a]), px(q[b]), w * k / q[a][2] / 2 + grow / 2
            d.line([u, v], fill=tone, width=max(2, int(2 * r)))
            for c in (u, v):
                d.ellipse([c[0] - r, c[1] - r, c[0] + r, c[1] + r], fill=tone)
        if b == "head":
            r = .43 * k / q[b][2]
            c, f = px(q[b]), None
            d.ellipse([c[0] - r, c[1] - 1.2 * r, c[0] + r, c[1] + 1.2 * r], fill=(104, 106, 112), outline=(28, 29, 32), width=2)
    return im


def main():
    a = argparse.ArgumentParser()
    a.add_argument("out"), a.add_argument("glb"), a.add_argument("clip"), a.add_argument("answer", nargs="?", default="HitHeavyFront")
    a.add_argument("--npz"), a.add_argument("--ours", type=int, default=1)
    o = a.parse_args()
    (mine, end), (pro, end2) = ours(o.answer, o.npz), study(o.glb, o.clip)
    k = length(mine(0)) / length(pro(0))
    foot = min(pro(0)["toe_l"][1], pro(0)["toe_r"][1]) * k - min(mine(0)["toe_l"][1], mine(0)["toe_r"][1])
    off = np.array([pro(0)["pelvis"][0] * k, foot, pro(0)["pelvis"][2] * k])
    scaled = lambda t: {n: v * k - off for n, v in pro(t).items()}  # noqa: E731
    pair = [(mine, end), (scaled, end2)]
    if o.ours == 2:
        pair.reverse()
    font, rows, im = ImageFont.truetype("C:/Windows/Fonts/segoeui.ttf", 20), 4, None
    im = Image.new("RGB", (W * N // 2, (HI + 28) * rows * 2), (24, 24, 28))
    d = ImageDraw.Draw(im)
    for m, (pose, stop) in enumerate(pair):
        z = middle(pose, stop)
        for v, side in enumerate((False, True)):
            for i in range(N):
                t, y = stop * i / (N - 1), (m * 4 + v * 2 + i // (N // 2)) * (HI + 28)
                im.paste(draw(pose(t), side, z), (i % (N // 2) * W, y + 28))
                d.text((i % (N // 2) * W + 6, y), "%.2f s%s" % (t, "  %d, %s" % (m + 1, "from his right" if side else "from the front") if i % (N // 2) == 0 else ""), font=font, fill="white")
    im.save(o.out)
    print("wrote", o.out, im.size, "ours is", o.ours, "ends", end, round(end2, 3), "scale", round(k, 3))


if __name__ == "__main__":
    main()
