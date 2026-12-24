"""The Listener's own joints, read off the chosen painting and his sculpt. The stock R15 shoulders are 39% of his height apart, a
man's are 23%; its hips sit at 42% of his height and its knees at 24, a man's at about 52 and 28. So the pivots move to him and his
body keeps its shape. src/shared/BossRigs.luau carries the same points; running this file compares them. Root space, scale 1, numpy only."""
import re
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "animation/general_zhao"))
import rig  # noqa: E402

# in the sculpt, which is 5 studs tall and stands on -3
SHOULDER, ELBOW, WRIST = np.array([0.54, 0.95, 0.05]), np.array([0.685, 0.12, 0.115]), np.array([0.85, -0.56, 0.02])
HIP, KNEE, ANKLE = np.array([0.36, -0.40, -0.03]), np.array([0.53, -1.62, 0.02]), np.array([0.565, -2.74, 0.04])
TALL = (2.0 - rig.GROUND) / 5.0


def grow(p):
    """Sculpt to game: the whole man a little larger, soles on the game's ground, the top of his head where it was."""
    return (np.asarray(p, float) + [0, 3.0, 0]) * TALL + [0, rig.GROUND, 0]


JOINTS = {"LowerTorso": grow(HIP * [0, 1, 1]), "UpperTorso": grow([0, 0.08, 0]), "Head": grow([0, 1.20, 0.02])}
for _s, _k in (("Right", 1), ("Left", -1)):
    for _part, _p in (("UpperArm", SHOULDER), ("LowerArm", ELBOW), ("Hand", WRIST), ("UpperLeg", HIP), ("LowerLeg", KNEE), ("Foot", ANKLE)):
        JOINTS[_s + _part] = grow(_p * [_k, 1, 1])
REST = rig.fk({})


def repose(parts):
    """A clip frame solved on the stock rig ({part: 4x4 world frame}), played on his joints: {part: 4x4 that moves the rest body}."""
    out = {"HumanoidRootPart": np.eye(4)}
    for part in rig.ORDER:
        parent = rig.JOINTS[part][0]
        carried = [np.asarray(parts[p], float).reshape(4, 4) @ np.linalg.inv(REST[p]) for p in (parent, part)]
        local = np.linalg.inv(carried[0]) @ carried[1]               # the joint's motion, in rest space
        stock = rig.joint_world(REST, part)
        X = rig.T(-stock) @ local @ rig.T(stock)
        at = JOINTS.get(part, stock)
        out[part] = out[parent] @ rig.T(at) @ X @ rig.T(-np.asarray(at, float))
    return out


if __name__ == "__main__":                                           # self-check: on stock joints nothing changes, on his own the joints hold
    a = rig.fk({"LowerTorso": rig.frame(rig.euler((5, 20, 0)), (0, -0.3, 0.1)), "UpperTorso": rig.frame(rig.euler((-20, 10, 0))), "RightUpperArm": rig.frame(rig.euler((70, 30, 10)))})
    b = repose(a)
    for part in rig.ORDER:
        p = np.append(JOINTS.get(part, rig.joint_world(REST, part)), 1)
        parent = rig.JOINTS[part][0]
        assert part == "LowerTorso" or np.allclose(b[parent] @ p, b[part] @ p), part
    lua = (Path(__file__).resolve().parents[3] / "src/shared/BossRigs.luau").read_text(encoding="utf-8")
    lua = lua[lua.index("AsuraBoss_CorruptWanderingMonk_V1 = {"):].split("Helpers =")[0]
    game = {b: np.array([float(x) for x in at.split(",")]) for b, at in re.findall(r'Bone = "(\w+)".*?At = V\(([^)]*)\)', lua)}
    assert set(game) == set(JOINTS)
    for part, at in game.items():
        assert np.allclose(at, JOINTS[part], atol=0.002), (part, at)
    JOINTS.clear()
    assert all(np.allclose(repose(a)[k], a[k] @ np.linalg.inv(REST[k])) for k in rig.ORDER)
    print("ok")
