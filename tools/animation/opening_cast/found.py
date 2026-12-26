"""A found movement laid on Anselm: what its body does from its first pose on, added to HIS stance, in his proportions and our timing. Gives struck.answer its path.

The movements are read from work/found/ (Mixamo, licence and limits in the SOURCE.md there); nothing of them is in this file, and neither they nor a clip that is still plainly
theirs may go on GitHub.
"""
import os
import sys
from pathlib import Path

import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.spatial.transform import Rotation

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "reference"))
import shen_answers as A  # noqa: E402
import shen_clips as S  # noqa: E402
import shen_lib as L  # noqa: E402
from fbx_motion import Motion  # noqa: E402
from struck import LEAD, STOOP  # noqa: E402

FOUND = Path(os.environ.get("FOUND", "C:/Users/disha/AsurasPath/work/bosses/found_mixamo"))
C = np.diag([-1.0, 1.0, -1.0])  # their figure looks along +z, ours along -z


def unit3(m):
    u, _, v = np.linalg.svd(m[:3, :3])
    return u @ v


def angles(R):
    """(pitch, yaw, roll) as shen_lib.euler takes them."""
    y, p, r = Rotation.from_matrix(R).as_euler("YXZ", degrees=True)
    return np.array([-p, y, r])


def part(R, gain):
    """gain times a turn."""
    return Rotation.from_rotvec(gain * Rotation.from_matrix(R).as_rotvec()).as_matrix()


def path(file, phase, end, when, hips=1.0, chest=1.0, head=1.0, arms=1.0, blade=.5, drive=1.0, home=(.7, 1.02), turn=0.0):
    """when: [(our second, their second)], the first pair is the contact. The gains stretch how far each part turns or goes.
    turn: degrees to his left by which the whole movement is turned about him: a blow from the front, turned by 60, is one from his left and front."""
    Y = L.ry(np.radians(turn))
    m, G, J = Motion(str(FOUND / file)), A.guard(phase), S.RIGS[phase].JOINT
    at = PchipInterpolator(*np.array(when, float).T)
    lost = PchipInterpolator([0, .1, end - .25, end], [0, 1, 1, 0] if phase == 2 else [0] * 4)
    here = PchipInterpolator([0, home[0], home[1], end], [1, 1, 0, 0])  # theirs does not end where it began: he goes home to his own stance
    real = lambda k: L.euler(np.add(G[k], STOOP[k] if phase == 2 else 0))  # noqa: E731
    hip0 = real("pelR")
    chest0 = hip0 @ real("chest")
    head0 = chest0 @ real("neck")
    p = lambda w, n: C @ w[n][:3, 3]  # noqa: E731
    far = lambda a, b: np.linalg.norm(np.subtract(a, b))  # noqa: E731
    r = m.world()
    leg = (far(J["LeftUpperLeg"], J["LeftLowerLeg"]) + far(J["LeftLowerLeg"], J["LeftFoot"])) / (far(p(r, "LeftUpLeg"), p(r, "LeftLeg")) + far(p(r, "LeftLeg"), p(r, "LeftFoot")))
    arm = (far(J["LeftUpperArm"], J["LeftLowerArm"]) + far(J["LeftLowerArm"], J["LeftHand"])) / (far(p(r, "LeftArm"), p(r, "LeftForeArm")) + far(p(r, "LeftForeArm"), p(r, "LeftHand")))
    w0 = m.world(float(at(0)))
    out = {k: [] for k in ("pel", "pelR", "chest", "neck", "lt", "drp", "aim")}
    for t in np.arange(1, round(end * 60)) / 60:
        w, on = m.world(float(at(t))), float(here(t))
        turned = lambda n, gain: part(Y @ C @ unit3(w[n]) @ unit3(w0[n]).T @ C @ Y.T, gain * on)  # noqa: E731
        reach = lambda s, x: (p(x, s + "Hand") - p(x, s + "Arm")) * arm  # noqa: E731
        hip, trunk, skull = turned("Hips", hips) @ hip0, turned("Spine2", chest) @ chest0, turned("Head", head) @ head0
        still = 1 - float(lost(t))  # shen_lib lays his stoop over the clip: leave that share out here
        now = {"pel": np.add(G["pel"], Y @ (p(w, "Hips") - p(w0, "Hips")) * leg * drive * on), "pelR": angles(hip), "chest": angles(hip.T @ trunk), "neck": angles(trunk.T @ skull)}
        if phase == 2:
            now["pel"] = now["pel"] + np.multiply(STOOP["pel"], 1 - still)
            now.update({k: now[k] - np.multiply(STOOP[k], still) for k in ("pelR", "chest", "neck")})
        now["lt"] = np.add(LEAD, Y @ (reach("Left", w) - reach("Left", w0)) * arms * on)
        now["drp"] = Y @ (reach("Right", w) - C @ unit3(w["Spine2"]) @ unit3(w0["Spine2"]).T @ C @ reach("Right", w0)) * arms * on
        d = turned("RightHand", blade) @ np.array(S.H(-14, -6))
        now["aim"] = np.array([np.degrees(np.arctan2(d[0], -d[2])), np.degrees(np.arcsin(np.clip(d[1], -1, 1)))])
        for k, v in now.items():
            out[k].append((t, tuple(v)))
    return out
