"""Is this body built like a person? Measures a cut body, its joints and the picked painting, all as shares of standing height.

    python tools/check_anatomy.py SPEC.json

SPEC: {"sex": "man" or "woman",
       "joints": an entry of src/shared/BossRigs.luau, or "stock",
       "model": points per piece, "<R15 part>/V" (npz, Roblox axes, arms hanging), "skull"/"chin": heights to use when hair or a hat hides them,
       "picture": {"file", "front": [left, top, right, bottom], "marks": pixels in the whole file; a missing mark is reported as hidden},
       "on_purpose": {row: [low, high, "why"]}}
Ranges and reasons: outputs/orchestration/evidence/characters/ANATOMY.md. Exit code 1 names every row that fails. Needs numpy and Pillow.
"""
import json
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools/animation/general_zhao"))
import rig  # noqa: E402

RANGE = {"shoulders": (0.26, 0.32), "shoulder joints apart": (0.19, 0.24), "shoulder joint height": (0.78, 0.84), "head": (0.115, 0.14),
         "hand": (0.095, 0.125), "arm": (0.29, 0.35), "upper arm": (0.045, 0.075), "hip height": (0.50, 0.56), "knee height": (0.27, 0.31),
         "foot": (0.14, 0.17)}
WOMAN = {"shoulders": (0.24, 0.29)}
OFF_LIMB, LIKE_PAINTING = 0.03, 0.02
LIMBS = [s + p for s in ("Right", "Left") for p in ("UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot")]
far = lambda a, b: float(np.linalg.norm(np.subtract(a, b)))


def find(path):
    """work/ and outputs/ live only in the main checkout, three folders above a worktree."""
    return next(p for p in (ROOT / path, ROOT.parents[2] / path) if p.exists())


def joints(entry):
    if entry == "stock":
        rest = rig.fk({})
        return {part: np.asarray(rig.joint_world(rest, part)) for part in rig.ORDER}
    lua = (ROOT / "src/shared/BossRigs.luau").read_text(encoding="utf-8")
    lua = re.search(re.escape(entry) + r" = \{(.*?)Helpers =", lua, re.S).group(1)
    return {b: np.array([float(x) for x in at.split(",")]) for b, at in re.findall(r'Bone = "(\w+)".*?At = V\(([^)]*)\)', lua)}


def of_model(spec):
    z, J = np.load(find(spec["model"])), joints(spec["joints"])
    P = {k[:-2]: z[k] for k in z.files if k.endswith("/V")}
    floor = min(P[s + "Foot"][:, 1].min() for s in ("Right", "Left"))
    face = P["Head"][np.abs(P["Head"][:, 0]) < 0.1]
    H = spec.get("skull", P["Head"][:, 1].max()) - floor
    chin = spec.get("chin", face[face[:, 2] < face[:, 2].min() + 0.022 * H][:, 1].min())   # below it the profile falls back to the neck
    top = np.concatenate([P[k] for k in ("UpperTorso", "RightUpperArm", "LeftUpperArm")])
    share = {"shoulders": max(np.ptp(top[np.abs(top[:, 1] - floor - y * H) < 0.005 * H][:, 0]) for y in np.arange(0.76, 0.825, 0.01)) / H,
             "shoulder joints apart": far(J["RightUpperArm"], J["LeftUpperArm"]) / H, "shoulder joint height": (J["RightUpperArm"][1] - floor) / H,
             "head": (floor + H - chin) / H, "hip height": (J["RightUpperLeg"][1] - floor) / H, "knee height": (J["RightLowerLeg"][1] - floor) / H}
    for row, one in (("hand", lambda s: np.linalg.norm(P[s + "Hand"] - J[s + "Hand"], axis=1).max()),
                     ("arm", lambda s: far(J[s + "UpperArm"], J[s + "LowerArm"]) + far(J[s + "LowerArm"], J[s + "Hand"])),
                     ("upper arm", lambda s: thick(P[s + "UpperArm"], J[s + "UpperArm"], J[s + "LowerArm"], H)), ("foot", lambda s: np.ptp(P[s + "Foot"][:, 2]))):
        share[row] = max(one("Right"), one("Left")) / H
    off = {}
    for k in LIMBS:
        near = P[k][np.abs(P[k][:, 1] - J[k][1]) < 0.01 * H]
        near = near if len(near) else P[k][np.argsort(np.abs(P[k][:, 1] - J[k][1]))[:50]]
        out = np.maximum(0, np.maximum(near.min(0) - J[k], J[k] - near.max(0)))
        off[k] = float(np.hypot(out[0], out[2])) / H
    return {k: float(v) for k, v in share.items()}, off


def thick(V, shoulder, elbow, H):
    """Seen from the front, halfway down."""
    along = (elbow - shoulder)[:2] / np.linalg.norm((elbow - shoulder)[:2])
    d = V[:, :2] - (shoulder + elbow)[:2] / 2
    return np.ptp((d @ [-along[1], along[0]])[np.abs(d @ along) < 0.01 * H])


def of_picture(spec):
    left, top, right, bottom = spec["front"]
    a = np.asarray(Image.open(find(spec["file"])).convert("RGB")).astype(int)[top:bottom, left:right]
    him = np.abs(a - np.median(a[:max(4, len(a) // 40)].reshape(-1, 3), 0)).sum(2) > 45
    rows, m = np.where(him.sum(1) > 6)[0] + top, spec["marks"]
    skull, sole = m.get("skull", [0, rows[0]])[1], m.get("sole", [0, rows[-1]])[1]
    H, up = sole - skull, lambda k: (sole - m[k][1]) / (sole - skull)
    wide = lambda y: np.ptp(np.where(him[int(sole - y * H) - top])[0])
    share = {"shoulders": (far(*m["outer"]) if "outer" in m else max(wide(y) for y in np.arange(0.76, 0.825, 0.01))) / H}
    for row, needs, f in (("shoulder joints apart", ["shoulders"], lambda: far(*m["shoulders"]) / H),
                          ("shoulder joint height", ["shoulders"], lambda: (sole - np.mean(m["shoulders"], 0)[1]) / H), ("head", ["chin"], lambda: 1 - up("chin")),
                          ("hand", ["wrist", "fingertip"], lambda: far(m["wrist"], m["fingertip"]) / H),
                          ("arm", ["shoulders", "elbow", "wrist"], lambda: (min(far(s, m["elbow"]) for s in m["shoulders"]) + far(m["elbow"], m["wrist"])) / H),
                          ("upper arm", ["upper arm"], lambda: far(*m["upper arm"]) / H), ("hip height", ["hip"], lambda: up("hip")),
                          ("knee height", ["knee"], lambda: up("knee")), ("foot", ["foot"], lambda: far(*m["foot"]) / H)):
        share[row] = float(f()) if all(k in m for k in needs) else None
    return share


def check(spec):
    """Prints the table and returns what is wrong."""
    model, off = of_model(spec) if "model" in spec else ({}, {})
    paint = of_picture(spec["picture"]) if "picture" in spec else {}
    limits, bad = {**RANGE, **(WOMAN if spec["sex"] == "woman" else {})}, []
    show = lambda v: "hidden" if v is None else f"{v:.3f}"
    print(f"{'share of his height':24}{'allowed':14}{'painting':10}{'model':8}")
    for row, (lo, hi) in limits.items():
        why = ""
        if row in spec.get("on_purpose", {}):
            lo, hi, why = spec["on_purpose"][row]
            assert why, f"{row}: on purpose needs a reason"
        p, m = paint.get(row), model.get(row)
        print(f"{row:24}{f'{lo:.3f}-{hi:.3f}':14}{show(p) if paint else '-':10}{show(m) if model else '-':8}{why}")
        bad += [f"{who} {row} {v:.3f}, allowed {lo:.3f} to {hi:.3f}" for who, v in (("painting", p), ("model", m)) if v is not None and not lo <= round(v, 3) <= hi]
        if p is not None and m is not None and abs(p - m) > LIKE_PAINTING:
            bad.append(f"model {row} {m:.3f} against {p:.3f} in the painting, more than {LIKE_PAINTING} apart")
    if model and model["hand"] > model["head"]:
        bad.append(f"model hand {model['hand']:.3f} is longer than the head {model['head']:.3f}")
    bad += [f"{k}'s joint is {v:.3f} outside its own limb, allowed {OFF_LIMB}" for k, v in off.items() if v > OFF_LIMB]
    if off:
        print(f"joint furthest off its limb: {max(off, key=off.get)} {max(off.values()):.3f}, allowed {OFF_LIMB}")
    return bad


if __name__ == "__main__":
    wrong = check(json.loads(Path(sys.argv[1]).read_text(encoding="utf-8")))
    print("\n".join("FAIL " + w for w in wrong) or "PASS: built like a person")
    sys.exit(bool(wrong))
