"""Pose a boss from an exported .rbxmx clip: where every part is at any time, for old-against-new pictures and measurements.

    from clip_poses import Clip;  Clip(path).world(t) -> {part: 4x4}

For Voss a part's matrix is its place in root space. For Anselm and the Bulwark it is the move from the sculpt's rest pose
(their exporters' convention, which the skinned models and the cloth bake expect).
"""
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
TOOLS = HERE.parent


def _joints(name):
    """part -> (parent, joint place in the parent, joint place in the part)"""
    if name.startswith(("GeneralZhao", "Monk_", "Jian_", "Fighter_", "Player_", "Unarmed_", "TwinDaggers_", "Dao_", "Guandao_", "Odachi_",
                        "ChainScythe_", "WarFan_", "Catalyst_", "PrayerOf", "HeavenPiercing")):  # the R15 rig
        return _load(HERE / "general_zhao", "rig").JOINTS
    if name.startswith("IronBull"):
        rd = _load(TOOLS / "blender/bull_import", "rigdef")
        table = {**rd.JOINT, **rd.HELPER}
    else:
        rd = _load(TOOLS / "blender/shen_import", "rigdef")
        phase = int(name.split("_P")[1][0])
        table = {**rd.JOINT[phase], **rd.HELPER[phase]}
    return {k: (v[0], v[1], v[1]) for k, v in table.items()}


def _load(folder, module):
    """Two bosses each have a module called rigdef, so never leave one behind in sys.modules."""
    sys.path.insert(0, str(folder))
    for m in (module, "landmarks"):
        sys.modules.pop(m, None)
    try:
        return __import__(module)
    finally:
        sys.path.remove(str(folder))


def _shift(p):
    M = np.eye(4)
    M[:3, 3] = p
    return M


def _blend(a, b, u):
    M = a * (1 - u) + b * u
    U, _, Vt = np.linalg.svd(M[:3, :3])
    M[:3, :3] = U @ Vt
    return M


class Clip:
    def __init__(self, path):
        path = Path(path)
        self.name = path.stem
        self.joints = _joints(self.name)
        self.keys = {}  # part -> [(time, Transform)]
        for frame in ET.parse(path).iter("Item"):
            if frame.get("class") != "Keyframe":
                continue
            t = float(frame.findtext("Properties/float[@name='Time']"))
            for pose in frame.iter("Item"):
                if pose.get("class") != "Pose":
                    continue
                part = pose.findtext("Properties/*[@name='Name']")
                c = {e.tag: float(e.text) for e in pose.find("Properties/CoordinateFrame[@name='CFrame']")}
                M = np.eye(4)
                M[:3, :3] = [[c["R%d%d" % (i, j)] for j in range(3)] for i in range(3)]
                M[:3, 3] = c["X"], c["Y"], c["Z"]
                self.keys.setdefault(part, []).append((t, M))
        missing = set(self.keys) - set(self.joints) - {"HumanoidRootPart"}
        if missing:
            raise ValueError("%s poses parts its rig lacks: %s" % (self.name, sorted(missing)))
        self.length = max(k[-1][0] for k in self.keys.values())

    def local(self, part, t):
        keys = self.keys.get(part)
        if not keys:
            return np.eye(4)
        after = next((i for i, k in enumerate(keys) if k[0] >= t), len(keys) - 1)
        if after == 0 or keys[after][0] <= t:
            return keys[after][1]
        (t0, a), (t1, b) = keys[after - 1], keys[after]
        return _blend(a, b, (t - t0) / (t1 - t0))

    def world(self, t):
        W = {"HumanoidRootPart": np.eye(4)}
        for part, joint in self.joints.items():
            W[part] = W[joint[0]] @ _shift(joint[1]) @ self.local(part, t) @ _shift(-np.asarray(joint[2], float))
        return W

    def frames(self, fps=30):
        n = int(round(self.length * fps)) + 1
        return [{"t": i / fps, "parts": {k: M.ravel().tolist() for k, M in self.world(min(i / fps, self.length)).items()}}
                for i in range(n)]


if __name__ == "__main__":  # self-check: feet of the newest clips stand on the ground, and joints keep their distance
    root = HERE.parents[1]
    for folder, clip, foot, ground in (("general_zhao", "GeneralZhao_P1_Idle", "LeftFoot", -3.1924 + 0.156),
                                       ("opening_cast/shen", "GrandmasterShen_P1_Idle", None, 0),
                                       ("opening_cast/shen", "GrandmasterShen_P2_Idle", None, 0),
                                       ("opening_cast/bull", "IronBull_P1_Idle", None, 0)):
        c = Clip(root / "assets/animations" / folder / (clip + ".rbxmx"))
        W = c.world(0.5)
        elbow = c.joints["LeftLowerArm"]
        gap = (W["LeftLowerArm"] @ _shift(elbow[2]))[:3, 3] - (W["LeftUpperArm"] @ _shift(elbow[1]))[:3, 3]
        assert np.linalg.norm(gap) < 1e-6, clip
        if foot:
            assert abs(W[foot][1, 3] - ground) < 0.12, (clip, W[foot][1, 3])
        print("ok", clip, "%.2f s" % c.length, {k: np.round(W[k][:3, 3], 2).tolist() for k in ("LeftFoot", "RightHand")})
