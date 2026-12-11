"""Fail any exported Hester (Sovereign Wu) clip whose hips or free arm never move.

Her sculpt rests with the free hand beside her face, so a clip that leaves the free arm unkeyed plays that one frozen
gesture; round 2's Death and RunForward did, and ten loops a phase held the hips and arm still (census, 11 Dec). A bone
whose rotation never ranges past MIN_DEG across the clip's keyframes counts as still. A Pose with Weight 0, or no Pose,
is unkeyed: still. STILL_BY_INTENT lists the clip and bone pairs that are meant to be still, each with its reason.
"""

import math
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

FOLDER = Path(__file__).resolve().parents[1] / "assets" / "animations" / "sovereign_wu"
REQUIRED = ("Hips", "L_UpperArm", "L_Forearm")
MIN_DEG = 3.0
_CLOTH = "any shoulder or elbow drop tears her back-left robe (arm-drop sweep, 11 Dec); Death drops the wrist only"
STILL_BY_INTENT = {("SovereignWu_P%d_Death" % p, b): _CLOTH for p in (1, 2) for b in ("L_UpperArm", "L_Forearm")}


def rotations(path):
    """Pose name -> list of 3x3 rotations, one per keyframe where the pose is keyed (Weight > 0)."""
    out = {}
    for keyframe in ET.parse(path).iter("Item"):
        if keyframe.get("class") != "Keyframe":
            continue
        for pose in keyframe.iter("Item"):
            if pose.get("class") != "Pose":
                continue
            props = pose.find("Properties")
            weight = props.find("*[@name='Weight']")
            if weight is not None and float(weight.text) == 0:
                continue
            frame = props.find("CoordinateFrame[@name='CFrame']")
            c = {e.tag: float(e.text) for e in frame}
            out.setdefault(props.findtext("*[@name='Name']"), []).append(
                [[c["R%d%d" % (r, k)] for k in range(3)] for r in range(3)])
    return out


def angle(a, b):
    trace = sum(a[i][k] * b[i][k] for i in range(3) for k in range(3))  # trace(a^T b)
    return math.degrees(math.acos(max(-1.0, min(1.0, (trace - 1) / 2))))


def spread(mats):
    return max((angle(a, b) for i, a in enumerate(mats) for b in mats[i + 1:]), default=0.0)


def main():
    paths = sorted(FOLDER.glob("SovereignWu_P*_*.rbxmx"))
    failures = 0
    for path in paths:
        rot = rotations(path)
        still = [b for b in REQUIRED if spread(rot.get(b, [])) < MIN_DEG and (path.stem, b) not in STILL_BY_INTENT]
        if still:
            failures += 1
            print("FAIL %s: still %s" % (path.stem, ", ".join(still)))
    assert spread([[[1, 0, 0], [0, 1, 0], [0, 0, 1]], [[1, 0, 0], [0, 0, -1], [0, 1, 0]]]) > 89.9  # self-check: 90 deg about X
    print("Total: clips=%d failures=%d" % (len(paths), failures))
    return 1 if failures or not paths else 0


if __name__ == "__main__":
    sys.exit(main())
