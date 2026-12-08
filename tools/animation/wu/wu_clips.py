"""Sovereign Wu's authored boss clips, keyed on her skin bones (pure Python and numpy; no Blender).

    python tools/animation/wu/wu_clips.py bake            # both phases -> work/wu_anim/bake/p<n>/<Clip>.json, with checks
    python tools/animation/wu/wu_clips.py bake --phase 2 --clips Transform

Why bones: Wu's visible body is a skinned template (AsuraBoss_SovereignWu_P1/P2) welded to the actor's HumanoidRootPart.
Her hidden R15 limbs show nothing, and BossBones (CreatureBones.sorceress) turns her bones procedurally until an authored
track plays (AsuraAuthoredMotion). So her clips key her bone names, and the Animator writes each Bone.Transform.

How a clip is written: each bone has a track of keys (time, turn about the world X, Y, Z axes in degrees, ease into the
key). A turn is applied at the bone's own joint after its parents have posed, as rig_sorceress.py's gate poses and
BossBones turn them (Blender axes: +X her left, -Y her front, +Z up; a hanging arm swings forward under a negative X
turn; +X bows the spine forward; +Z turns her to her left; on the left arm a negative Y turn raises it sideways, on the
right arm a positive one). Each frame's turn becomes the bone's basis rotation, which the glTF export keeps as the bone's
local delta (work/wu_anim/axis_check.py), so it is the Roblox Bone.Transform. Rotation only: no bone translates
(tools/test_animation_rigidity.py), so nothing stretches or leaves its socket.

The 12 principles (docs/animation/REFERENCE_MOTION_NOTES.md section D), as applied here:
- anticipation and staging: every cast winds the other way first (the spine coils, the arm draws back) and holds that
  read for at least 0.12 s before the release, which lands on the server's contact time (BossAttackCatalog windup);
- slow in, slow out: keys ease in and out; a release eases in (accelerates) into its contact, the follow-through eases out;
- follow-through, overlap and secondary action: the head and neck trail the spine; sleeves, robe panels, the collar and the
  crown strings trail their parents by a per-link lag and hang against an arm's raise (cloth under gravity);
- arcs: the arm chains turn at the shoulder, elbow and wrist together, so the hand travels on an arc, not a line;
- exaggeration within range: arm turns stay at or under about 35 degrees, where her sleeves still deform cleanly
  (rig_p1 pose_cast/pose_staff renders show the sleeve shear beyond that);
- timing: lengths and contacts below match the server (Strike 0.5; SoulSpears 1.25; StarlessSingularity 1.8;
  BloodflameRitual 2.5; Transform 2.8 with the chain break at the reveal, 0.55 x 2.8 = 1.54 s, where P1's clip ends
  and P2's begins).
She levitates: her robe has no feet, so the planted-foot rule has no contact to hold.
"""
import argparse
import json
import math
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[3]
HERE = Path(__file__).resolve().parent
FPS = 30
OUT = ROOT / "work" / "wu_anim" / "bake"

# ------------------------------------------------------------------------------------------------ math
def rot(axis, deg):
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    if axis == 0:
        return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
    if axis == 1:
        return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])


def turn(v):
    """World turn for (x, y, z) degrees: about X, then Y, then Z."""
    return rot(2, v[2]) @ rot(1, v[1]) @ rot(0, v[0])


def quat(m):
    """Rotation matrix -> (w, x, y, z), w >= 0."""
    t = m[0, 0] + m[1, 1] + m[2, 2]
    if t > 0:
        s = math.sqrt(t + 1) * 2
        q = (0.25 * s, (m[2, 1] - m[1, 2]) / s, (m[0, 2] - m[2, 0]) / s, (m[1, 0] - m[0, 1]) / s)
    elif m[0, 0] > m[1, 1] and m[0, 0] > m[2, 2]:
        s = math.sqrt(1 + m[0, 0] - m[1, 1] - m[2, 2]) * 2
        q = ((m[2, 1] - m[1, 2]) / s, 0.25 * s, (m[0, 1] + m[1, 0]) / s, (m[0, 2] + m[2, 0]) / s)
    elif m[1, 1] > m[2, 2]:
        s = math.sqrt(1 + m[1, 1] - m[0, 0] - m[2, 2]) * 2
        q = ((m[0, 2] - m[2, 0]) / s, (m[0, 1] + m[1, 0]) / s, 0.25 * s, (m[1, 2] + m[2, 1]) / s)
    else:
        s = math.sqrt(1 + m[2, 2] - m[0, 0] - m[1, 1]) * 2
        q = ((m[1, 0] - m[0, 1]) / s, (m[0, 2] + m[2, 0]) / s, (m[1, 2] + m[2, 1]) / s, 0.25 * s)
    q = np.array(q)
    q /= np.linalg.norm(q)
    return q if q[0] >= 0 else -q


def angle_of(m):
    return math.degrees(math.acos(max(-1.0, min(1.0, (np.trace(m) - 1) / 2))))


EASE = {
    "l": lambda u: u,
    "io": lambda u: u * u * (3 - 2 * u),
    "i": lambda u: u * u,
    "o": lambda u: 1 - (1 - u) * (1 - u),
    "h": lambda u: 0.0,  # hold the previous key until this one
}

# ------------------------------------------------------------------------------------------------ rig
def load_rig(phase):
    data = json.loads((HERE / "data" / ("rest_p%d.json" % phase)).read_text())
    bones = data["bones"]
    by = {b["name"]: b for b in bones}
    rel = {}
    for b in bones:
        m = np.array(b["matrix_local"])[:3, :3]
        p = np.array(by[b["parent"]]["matrix_local"])[:3, :3] if b["parent"] else np.eye(3)
        u, _, vt = np.linalg.svd(p.T @ m)  # the dump rounds to 7 places: snap back to a proper rotation
        rel[b["name"]] = u @ vt
    return {"order": [b["name"] for b in bones], "parent": {b["name"]: b["parent"] for b in bones}, "rel": rel,
            "head": {b["name"]: np.array(b["matrix_local"])[:3, 3] for b in bones}}


# ------------------------------------------------------------------------------------------------ secondary motion
# bone -> (lag seconds behind its parent's world turn, drag gain, hang: share of the parent's tilt it counters).
# Hanging cloth drags and hangs on the tilts (world X and Y) only: a turn about the vertical swings nothing under gravity.
# Robe panels also twist behind a turn of the hips, at YAW_GAIN of their tilt gain.
SLEEVE = {"L_Sleeve1": (0.10, 0.8, 0.5), "L_Sleeve2": (0.06, 0.8, 0.3), "R_Sleeve1": (0.10, 0.8, 0.5), "R_Sleeve2": (0.06, 0.8, 0.3)}
ROBE = {}
for side in ("Front", "Back", "Left", "Right"):
    ROBE["Robe%s1" % side] = (0.10, 0.9, 0.0)
    ROBE["Robe%s2" % side] = (0.06, 0.9, 0.0)
    ROBE["Robe%s3" % side] = (0.06, 0.9, 0.0)
SECONDARY = dict(SLEEVE, **ROBE, Collar=(0.08, 0.6, 0.0),
                 **{"CrownString_%02d" % i: (0.12, 0.9, 0.7) for i in range(1, 6)})
# the head and neck trail the spine a little (overlap); limbs are keyed explicitly
LAG = {"Neck": 0.04, "Head": 0.07}
YAW_GAIN = {b: 0.5 for b in ROBE}
SWING_CAP = 22.0  # degrees per axis for a link's own trailing swing


def ambient(name, t, length, loop):
    """Owned props drift on their own: charms and blood orbs sway, the P2 halo breathes. Periods divide the idle loop."""
    w = 2 * math.pi / 4.0
    if name.startswith("Charm_"):
        i = int(name[-2:])
        return (0, 6 * math.sin(w * t + i * 1.3), 4 * math.sin(2 * w * t + i))
    if name.startswith("BloodOrb_"):
        i = int(name[-2:])
        return (5 * math.sin(w * t + i), 0, 10 * math.sin(w * t + i * 0.9))
    if name == "HaloRoot":
        return (0, 3 * math.sin(w * t), 0)
    if name.startswith("Halo_"):
        i = int(name[-2:])
        return (3 * math.sin(2 * w * t + i * 0.8), 0, 0)
    return (0, 0, 0)


# ------------------------------------------------------------------------------------------------ clips
def T(*keys):
    """Track from (t, x, y, z[, ease]) keys."""
    return [(k[0], (k[1], k[2], k[3]), k[4] if len(k) > 4 else "io") for k in keys]


Z3 = (0, 0, 0)


def idle_tracks():
    L = 4.0
    return {
        "Hips": T((0, 0, 0, -2), (2.0, 0, 0.8, 2), (L, 0, 0, -2)),
        "Spine1": T((0, 1, 0, 0), (2.0, -1.5, 0, 0.8), (L, 1, 0, 0)),
        "Spine2": T((0, 1, 0, -0.5), (2.1, -1.8, 0, 1), (L, 1, 0, -0.5)),
        "Neck": T((0, -0.5, 0, 0), (2.0, 1.5, 0, 0), (L, -0.5, 0, 0)),
        "Head": T((0, 0, 0, 2.5), (1.3, -1.5, 1, -1), (2.7, 0.5, -1, 1.5), (L, 0, 0, 2.5)),
        "L_UpperArm": T((0, -2, 0, 0), (2.0, -6, -2, 1), (L, -2, 0, 0)),
        "L_Forearm": T((0, 0, 0, 0), (2.15, -4, 0, 0), (L, 0, 0, 0)),
        "L_Hand": T((0, 0, 0, 3), (2.3, 4, 0, -5), (L, 0, 0, 3)),
        "R_UpperArm": T((0, 0, 0, 0), (2.0, -2, 1.5, 0), (L, 0, 0, 0)),
        "R_Hand": T((0, 0, 0, 0), (2.2, -1.5, 0, 1), (L, 0, 0, 0)),
        "RobeFront1": T((0, 1, 0, 0), (2.0, -2, 0, 0), (L, 1, 0, 0)),
        "RobeBack1": T((0, -1, 0, 0), (2.0, 2, 0, 0), (L, -1, 0, 0)),
        "RobeLeft1": T((0, 0, 1, 0), (2.0, 0, -2, 0), (L, 0, 1, 0)),
        "RobeRight1": T((0, 0, -1, 0), (2.0, 0, 2, 0), (L, 0, -1, 0)),
    }


def strike_tracks():
    # A staff blow: the orb swings from her right, across and down in front of her. Windup reads 0.0-0.32, contact 0.5.
    return {
        "Hips": T((0, 0, 0, 0), (0.32, 0, 0, -5), (0.5, 0, 0, 5, "i"), (0.68, 0, 0, 7, "o"), (1.2, 0, 0, 0)),
        "Spine1": T((0, 0, 0, 0), (0.32, -2, 0, -8), (0.5, 6, 0, 10, "i"), (0.68, 7, 0, 12, "o"), (1.2, 0, 0, 0)),
        "Spine2": T((0, 0, 0, 0), (0.32, -3, 0, -10), (0.5, 5, 0, 12, "i"), (0.68, 6, 0, 14, "o"), (1.2, 0, 0, 0)),
        "Neck": T((0, 0, 0, 0), (0.32, 0, 0, 5), (0.5, 3, 0, -6, "i"), (0.68, 3, 0, -7, "o"), (1.2, 0, 0, 0)),
        "Head": T((0, 0, 0, 0), (0.32, -2, 0, 6), (0.5, 4, 0, -5, "i"), (0.68, 4, 0, -6, "o"), (1.2, 0, 0, 0)),
        "R_Clavicle": T((0, 0, 0, 0), (0.32, 0, 6, 0), (0.5, 0, -2, 0, "i"), (1.2, 0, 0, 0)),
        "R_UpperArm": T((0, 0, 0, 0), (0.32, 12, 18, 0), (0.5, -26, 4, 10, "i"), (0.68, -30, 2, 13, "o"), (1.2, 0, 0, 0)),
        "R_Forearm": T((0, 0, 0, 0), (0.32, -15, 0, 0), (0.5, -5, 0, 0, "i"), (0.68, -4, 0, 0, "o"), (1.2, 0, 0, 0)),
        "R_Hand": T((0, 0, 0, 0), (0.32, -10, 0, 0), (0.5, 12, 0, 0, "i"), (0.68, 16, 0, 0, "o"), (1.2, 0, 0, 0)),
        "L_UpperArm": T((0, 0, 0, 0), (0.32, -8, -6, 0), (0.5, 6, -10, 0, "i"), (0.68, 7, -11, 0, "o"), (1.2, 0, 0, 0)),
        "L_Forearm": T((0, 0, 0, 0), (0.32, -6, 0, 0), (0.5, 2, 0, 0, "i"), (1.2, 0, 0, 0)),
        "L_Hand": T((0, 0, 0, 0), (0.32, 0, 0, 8), (0.5, 0, 0, -6, "i"), (1.2, 0, 0, 0)),
    }


def spears_tracks():
    # Summon the spears above her, coil, then hurl them with the left hand at 1.25.
    return {
        "Hips": T((0, 0, 0, 0), (0.9, 0, 0, 3), (1.12, 0, 0, -3), (1.25, 0, 0, 4, "i"), (1.45, 0, 0, 5, "o"), (2.3, 0, 0, 0)),
        "Spine1": T((0, 0, 0, 0), (0.9, -5, 0, 0), (1.12, -4, 0, -5), (1.25, 4, 0, 6, "i"), (1.45, 5, 0, 7, "o"), (2.3, 0, 0, 0)),
        "Spine2": T((0, 0, 0, 0), (0.9, -6, 0, 0), (1.12, -5, 0, -8), (1.25, 6, 0, 10, "i"), (1.45, 8, 0, 13, "o"), (2.3, 0, 0, 0)),
        "Neck": T((0, 0, 0, 0), (0.9, -4, 0, 0), (1.12, -2, 0, 4), (1.25, 3, 0, -4, "i"), (2.3, 0, 0, 0)),
        "Head": T((0, 0, 0, 0), (0.9, -8, 0, 0), (1.12, -3, 0, 5), (1.25, 6, 0, -5, "i"), (1.45, 6, 0, -6, "o"), (2.3, 0, 0, 0)),
        "L_Clavicle": T((0, 0, 0, 0), (0.9, 0, -6, 0), (1.12, 0, -8, 0), (1.25, 0, -3, 0, "i"), (2.3, 0, 0, 0)),
        "L_UpperArm": T((0, 0, 0, 0), (0.9, -20, -22, 0), (1.12, 2, -28, 0), (1.25, -30, -10, 0, "i"), (1.45, -33, -6, 0, "o"), (2.3, 0, 0, 0)),
        "L_Forearm": T((0, 0, 0, 0), (0.9, -18, 0, 0), (1.12, -28, 0, 0), (1.25, -4, 0, 0, "i"), (1.45, -2, 0, 0, "o"), (2.3, 0, 0, 0)),
        "L_Hand": T((0, 0, 0, 0), (0.9, -10, 0, 10), (1.12, 10, 0, 4), (1.25, 8, 0, -6, "i"), (1.45, 12, 0, -6, "o"), (2.3, 0, 0, 0)),
        "R_UpperArm": T((0, 0, 0, 0), (0.9, -4, 8, 0), (1.12, -2, 10, 0), (1.25, 2, 6, 0, "i"), (2.3, 0, 0, 0)),
        "R_Hand": T((0, 0, 0, 0), (0.9, -6, 0, 0), (1.25, 4, 0, 0), (2.3, 0, 0, 0)),
    }


def singularity_tracks():
    # Open wide, gather the void between her hands, then push it out at 1.8 and hold it while it pulls (tremble).
    def tremble(base, amp):
        return [(2.0, base[0] + amp, base[1], base[2], "o"), (2.2, base[0] - amp, base[1], base[2], "io"),
                (2.4, base[0] + amp * 0.6, base[1], base[2], "io")]
    lh = (-12, 0, 0)
    return {
        "Hips": T((0, 0, 0, 0), (1.0, -2, 0, 0), (1.55, 2, 0, 0), (1.8, -1, 0, 0, "i"), (3.0, 0, 0, 0)),
        "Spine1": T((0, 0, 0, 0), (1.0, -5, 0, 0), (1.55, 4, 0, 0), (1.8, 2, 0, 0, "i"), *tremble((2, 0, 0), 0.8), (3.0, 0, 0, 0)),
        "Spine2": T((0, 0, 0, 0), (1.0, -6, 0, 0), (1.55, 5, 0, 0), (1.8, -3, 0, 0, "i"), *tremble((-3, 0, 0), 1.0), (3.0, 0, 0, 0)),
        "Neck": T((0, 0, 0, 0), (1.0, -3, 0, 0), (1.55, 3, 0, 0), (1.8, 0, 0, 0, "i"), (3.0, 0, 0, 0)),
        "Head": T((0, 0, 0, 0), (1.0, -6, 0, 0), (1.55, 6, 0, 0), (1.8, 2, 0, 0, "i"), (3.0, 0, 0, 0)),
        "L_UpperArm": T((0, 0, 0, 0), (1.0, -10, -25, 0), (1.55, -22, -8, -10), (1.8, -32, -12, -4, "i"),
                        *tremble((-32, -12, -4), 1.2), (3.0, 0, 0, 0)),
        "L_Forearm": T((0, 0, 0, 0), (1.0, -10, 0, 0), (1.55, -30, 0, 0), (1.8, -2, 0, 0, "i"), (3.0, 0, 0, 0)),
        "L_Hand": T((0, 0, 0, 0), (1.0, 0, 0, 15), (1.55, 6, 0, 0), (1.8, *lh, "i"), *tremble(lh, 2.0), (3.0, 0, 0, 0)),
        "R_UpperArm": T((0, 0, 0, 0), (1.0, -8, 20, 0), (1.55, -20, 6, 10), (1.8, -26, 10, 4, "i"),
                        *tremble((-26, 10, 4), 1.2), (3.0, 0, 0, 0)),
        "R_Forearm": T((0, 0, 0, 0), (1.0, -6, 0, 0), (1.55, -15, 0, 0), (1.8, -6, 0, 0, "i"), (3.0, 0, 0, 0)),
        "R_Hand": T((0, 0, 0, 0), (1.0, -8, 0, 0), (1.55, 0, 0, 0), (1.8, 10, 0, 0, "i"), (3.0, 0, 0, 0)),
    }


def ritual_tracks():
    # Raise the staff high, gather, rise to the top of the windup, then drive it down at 2.5: her robes flare.
    out = {
        "Hips": T((0, 0, 0, 0), (1.2, -2, 0, 0), (2.36, -3, 0, 0), (2.5, 4, 0, 0, "i"), (2.75, 5, 0, 0, "o"), (3.4, 0, 0, 0)),
        "Spine1": T((0, 0, 0, 0), (1.2, -6, 0, 0), (2.1, -8, 0, 0), (2.36, -10, 0, 0), (2.5, 10, 0, 0, "i"), (2.75, 11, 0, 0, "o"), (3.4, 0, 0, 0)),
        "Spine2": T((0, 0, 0, 0), (1.2, -6, 0, 0), (2.1, -8, 0, 0), (2.36, -10, 0, 0), (2.5, 12, 0, 0, "i"), (2.75, 13, 0, 0, "o"), (3.4, 0, 0, 0)),
        "Neck": T((0, 0, 0, 0), (1.2, -4, 0, 0), (2.36, -5, 0, 0), (2.5, 6, 0, 0, "i"), (3.4, 0, 0, 0)),
        "Head": T((0, 0, 0, 0), (1.2, -10, 0, 0), (2.1, -11, 0, 0), (2.36, -12, 0, 0), (2.5, 6, 0, 0, "i"), (2.75, 7, 0, 0, "o"), (3.4, 0, 0, 0)),
        "R_Clavicle": T((0, 0, 0, 0), (1.2, 0, 8, 0), (2.36, 0, 10, 0), (2.5, 0, 0, 0, "i"), (3.4, 0, 0, 0)),
        "R_UpperArm": T((0, 0, 0, 0), (1.2, -26, 20, 0), (2.1, -28, 22, 0), (2.36, -32, 24, 0), (2.5, -14, 4, 0, "i"), (2.75, -12, 3, 0, "o"), (3.4, 0, 0, 0)),
        "R_Forearm": T((0, 0, 0, 0), (1.2, -20, 0, 0), (2.36, -22, 0, 0), (2.5, -8, 0, 0, "i"), (3.4, 0, 0, 0)),
        "R_Hand": T((0, 0, 0, 0), (1.2, -10, 0, 0), (2.36, -12, 0, 0), (2.5, 18, 0, 0, "i"), (2.75, 20, 0, 0, "o"), (3.4, 0, 0, 0)),
        "L_UpperArm": T((0, 0, 0, 0), (1.2, -12, -18, 0), (2.36, -14, -20, 0), (2.5, 4, -26, 0, "i"), (2.75, 5, -28, 0, "o"), (3.4, 0, 0, 0)),
        "L_Forearm": T((0, 0, 0, 0), (1.2, -8, 0, 0), (2.5, -2, 0, 0, "i"), (3.4, 0, 0, 0)),
        "L_Hand": T((0, 0, 0, 0), (1.2, 0, 0, 20), (2.36, 0, 0, 22), (2.5, -10, 0, 0, "i"), (3.4, 0, 0, 0)),
    }
    for bone, v in {"RobeLeft1": (0, -12, 0), "RobeRight1": (0, 12, 0), "RobeFront1": (-9.6, 0, 0), "RobeBack1": (9.6, 0, 0)}.items():
        out[bone] = T((0, 0, 0, 0), (2.36, 0, 0, 0), (2.5, *v, "i"), (2.75, *[x * 1.15 for x in v], "o"), (3.4, 0, 0, 0))
    return out


def transform_tracks(idle0):
    # Bound by her vow: she curls against the chains and strains (0-1.44), and the chains break at the reveal (1.54):
    # she arches, arms flung wide, robes flaring, then settles into her phase-two idle's first pose by 2.8.
    def strain(base, amp, t0=0.5, t1=1.2):
        keys, t, s = [], t0 + 0.12, 1
        while t < t1 - 0.05:
            keys.append((t, base[0] + amp * s, base[1], base[2], "io"))
            t, s = t + 0.13, -s
        return keys

    def end(b):
        return (2.8, *idle0.get(b, Z3))

    out = {
        "Spine1": T((0, 0, 0, 0), (0.5, 8, 0, 0, "o"), *strain((9, 0, 0), 1.2), (1.2, 10, 0, 0), (1.44, 13, 0, 0),
                    (1.54, -10, 0, 0, "i"), (1.9, -12, 0, 0, "o"), end("Spine1")),
        "Spine2": T((0, 0, 0, 0), (0.5, 10, 0, 0, "o"), *strain((11, 0, 0), 1.4), (1.2, 12, 0, 0), (1.44, 14, 0, 0),
                    (1.54, -12, 0, 0, "i"), (1.9, -14, 0, 0, "o"), end("Spine2")),
        "Neck": T((0, 0, 0, 0), (0.5, 6, 0, 0, "o"), (1.44, 8, 0, 0), (1.54, -6, 0, 0, "i"), (1.9, -7, 0, 0, "o"), end("Neck")),
        "Head": T((0, 0, 0, 0), (0.5, 12, 0, 0, "o"), *strain((13, 0, 3), 2.0), (1.44, 15, 0, 0), (1.54, -14, 0, 0, "i"),
                  (1.9, -15, 0, 0, "o"), end("Head")),
        "L_UpperArm": T((0, 0, 0, 0), (0.5, 10, 8, 0, "o"), *strain((11, 9, 0), 1.5), (1.44, 12, 10, 0),
                        (1.54, -10, -32, 0, "i"), (1.9, -12, -34, 0, "o"), end("L_UpperArm")),
        "R_UpperArm": T((0, 0, 0, 0), (0.5, 10, -6, 0, "o"), *strain((11, -7, 0), 1.5), (1.44, 12, -8, 0),
                        (1.54, -8, 28, 0, "i"), (1.9, -10, 30, 0, "o"), end("R_UpperArm")),
        "L_Forearm": T((0, 0, 0, 0), (0.5, -10, 0, 0, "o"), (1.44, -14, 0, 0), (1.54, 4, 0, 0, "i"), end("L_Forearm")),
        "R_Forearm": T((0, 0, 0, 0), (0.5, -10, 0, 0, "o"), (1.44, -14, 0, 0), (1.54, 4, 0, 0, "i"), end("R_Forearm")),
        "L_Hand": T((0, 0, 0, 0), (0.5, 15, 0, 0, "o"), (1.44, 18, 0, 0), (1.54, -12, 0, 0, "i"), (1.9, -14, 0, 0, "o"), end("L_Hand")),
        "R_Hand": T((0, 0, 0, 0), (0.5, 12, 0, 0, "o"), (1.44, 14, 0, 0), (1.54, -10, 0, 0, "i"), end("R_Hand")),
        "Hips": T((0, 0, 0, 0), (0.5, 3, 0, 0, "o"), (1.44, 4, 0, 0), (1.54, -4, 0, 0, "i"), (1.9, -5, 0, 0, "o"), end("Hips")),
        "HaloRoot": T((0, 0, 0, 0), (1.44, 6, 0, 0), (1.54, -8, 0, 0, "i"), (1.9, -9, 0, 0, "o"), end("HaloRoot")),
    }
    for bone, v in {"RobeLeft1": (0, -14, 0), "RobeRight1": (0, 14, 0), "RobeFront1": (-10, 0, 0), "RobeBack1": (10, 0, 0)}.items():
        out[bone] = T((0, 0, 0, 0), (1.44, *[-x * 0.3 for x in v]), (1.54, *v, "i"), (1.9, *[x * 1.15 for x in v], "o"), end(bone))
    return out


def clip_specs():
    idle = idle_tracks()
    idle0 = {b: k[0][1] for b, k in idle.items()}
    return {
        "Idle": {"length": 4.0, "loop": True, "priority": "Idle", "contacts": [], "tracks": idle},
        "Strike": {"length": 1.2, "loop": False, "priority": "Action", "contacts": [0.5], "tracks": strike_tracks()},
        "SoulSpears": {"length": 2.3, "loop": False, "priority": "Action", "contacts": [1.25], "tracks": spears_tracks()},
        "StarlessSingularity": {"length": 3.0, "loop": False, "priority": "Action", "contacts": [1.8], "tracks": singularity_tracks()},
        "BloodflameRitual": {"length": 3.4, "loop": False, "priority": "Action", "contacts": [2.5], "tracks": ritual_tracks()},
        # One 2.8 s performance cut at the reveal, as Shen's is: BossAnimations.syncPhase plays <Look>_P1_Transform from the
        # transition's start until the server reveals the new form, then <Look>_P2_Transform from the reveal. Each phase
        # bakes the whole performance on its own rig, so the cloth's lag carries across the cut.
        "Transform": {"length": 2.8, "loop": False, "priority": "Action", "contacts": [], "tracks": transform_tracks(idle0),
                      "cuts": {1: (0.0, 1.54), 2: (1.54, 2.8)}},
    }


# ------------------------------------------------------------------------------------------------ bake
def sample(track, t, length, loop):
    if loop:
        t = t % length
    if t <= track[0][0]:
        return np.array(track[0][1], float)
    for (t0, v0, _), (t1, v1, ease) in zip(track, track[1:]):
        if t <= t1:
            u = 0.0 if t1 <= t0 else (t - t0) / (t1 - t0)
            u = EASE[ease](u)
            return np.array(v0, float) + (np.array(v1, float) - np.array(v0, float)) * u
    return np.array(track[-1][1], float)


def bake(spec, rig):
    length, loop = spec["length"], spec["loop"]
    n = int(round(length * FPS)) + 1
    times = [min(i / FPS, length) for i in range(n)]
    for extra in list(spec["contacts"]) + [c for cut in spec.get("cuts", {}).values() for c in cut]:
        if all(abs(extra - t) > 1e-6 for t in times):  # contacts and cut points get a frame of their own
            times.append(extra)
    times.sort()
    n = len(times)
    order, parent = rig["order"], rig["parent"]
    own = {b: np.zeros((n, 3)) for b in order}
    for b in order:
        tr = spec["tracks"].get(b)
        lag = LAG.get(b, 0.0)
        for i, t in enumerate(times):
            v = sample(tr, (t - lag) if loop else max(t - lag, 0.0), length, loop) if tr else np.zeros(3)
            own[b][i] = v + np.array(ambient(b, t, length, loop))
    acc = {}
    for b in order:  # parents first: secondary bones trail their parent's accumulated world turn
        p = parent[b]
        pacc = acc[p] if p else np.zeros((n, 3))
        if b in SECONDARY:
            lag, gain, hang = SECONDARY[b]
            back = np.array(times) - lag
            back = np.mod(back, length) if loop else np.clip(back, 0.0, length)
            delayed = np.stack([np.interp(back, times, pacc[:, k]) for k in range(3)], 1)
            tilt = np.array([1.0, 1.0, YAW_GAIN.get(b, 0.0)])
            hang_axes = np.array([1.0, 1.0, 0.0])
            follow = gain * tilt * (delayed - pacc) - hang * hang_axes * (pacc - pacc[0])
            own[b] = own[b] + SWING_CAP * np.tanh(follow / SWING_CAP)  # a soft limit: cloth swings, it never folds over
        acc[b] = pacc + own[b]
    frames = []
    for i, t in enumerate(times):
        world, basis = {}, {}
        for b in order:
            p = parent[b]
            r0 = (world[p] if p else np.eye(3)) @ rig["rel"][b]
            tw = turn(own[b][i])
            world[b] = tw @ r0
            basis[b] = r0.T @ tw @ r0
        frames.append({"t": round(t, 6), "basis": basis, "world": world})
    return frames


def rest_world(rig, b):
    m = np.eye(3)
    chain = []
    while b:
        chain.append(b)
        b = rig["parent"][b]
    for c in reversed(chain):
        m = m @ rig["rel"][c]
    return m


def heads(frames, rig):
    """World positions of each bone's head per frame (for path and pop checks)."""
    order, parent = rig["order"], rig["parent"]
    offset = {}
    for b in order:
        p = parent[b]
        if p:
            offset[b] = rest_world(rig, p).T @ (rig["head"][b] - rig["head"][p])
    out = []
    for fr in frames:
        pos = {}
        for b in order:
            p = parent[b]
            pos[b] = rig["head"][b] if not p else pos[p] + fr["world"][p] @ offset[b]
        out.append(pos)
    return out


LIMIT = {"Spine1": 25, "Spine2": 25, "Neck": 25, "Head": 30, "Hips": 15, "L_UpperArm": 40, "R_UpperArm": 40,
         "L_Forearm": 40, "R_Forearm": 40, "L_Hand": 35, "R_Hand": 35}


def check(name, spec, frames, rig):
    problems, stats = [], {}
    for b in rig["order"]:
        peak = max(angle_of(f["basis"][b]) for f in frames)
        stats[b] = round(peak, 2)
        lim = LIMIT.get(b, 45)
        if peak > lim:
            problems.append("%s peaks %.1f deg (limit %d)" % (b, peak, lim))
        for f in frames:
            m = f["basis"][b]
            if abs(np.linalg.det(m) - 1) > 1e-6 or np.abs(m.T @ m - np.eye(3)).max() > 1e-6:
                problems.append("%s not a rotation at %.3f" % (b, f["t"]))
                break
    pos = heads(frames, rig)
    # pops: a hand, staff orb or head path that kinks sharply between frames
    for b in ("L_Hand", "R_Hand", "StaffOrb", "Head"):
        if b not in rig["order"]:
            continue
        worst, at = 0.0, None
        for i in range(1, len(pos) - 1):
            a, c, d = pos[i - 1][b], pos[i][b], pos[i + 1][b]
            jerk = np.linalg.norm(a - 2 * c + d)
            speed = max(np.linalg.norm(c - a), np.linalg.norm(d - c))
            if jerk > 0.75 * speed and jerk > 0.004:
                if jerk > worst:
                    worst, at = jerk, frames[i]["t"]
        stats["pop_" + b] = [round(float(worst), 4), at]
    if spec["loop"]:
        seam = max(angle_of(frames[0]["basis"][b].T @ frames[-1]["basis"][b]) for b in rig["order"])
        stats["seam_deg"] = round(seam, 4)
        if seam > 0.05:
            problems.append("loop seam %.3f deg" % seam)
    return stats, problems


def write(name, spec, frames, phase, out):
    out.mkdir(parents=True, exist_ok=True)
    moving = [b for b in frames[0]["basis"] if any(angle_of(f["basis"][b]) > 1e-4 for f in frames)]
    data = {"name": name, "phase": phase, "length": spec["length"], "loop": spec["loop"], "priority": spec["priority"],
            "contacts": spec["contacts"], "fps": FPS, "bones": moving,
            "frames": [{"t": f["t"], "q": {b: [round(float(x), 6) for x in quat(f["basis"][b])] for b in moving}} for f in frames]}
    (out / (name + ".json")).write_text(json.dumps(data))
    return len(moving)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("mode", choices=["bake"])
    ap.add_argument("--phase", type=int, choices=[1, 2])
    ap.add_argument("--clips", default="")
    a = ap.parse_args()
    specs = clip_specs()
    want = [c for c in a.clips.split(",") if c] or list(specs)
    bad = 0
    for phase in ([a.phase] if a.phase else [1, 2]):
        rig = load_rig(phase)
        for name in want:
            spec = specs[name]
            if phase not in spec.get("phases", [1, 2]):
                continue
            frames = bake(spec, rig)
            stats, problems = check(name, spec, frames, rig)
            cut = spec.get("cuts", {}).get(phase)
            if cut:
                frames = [dict(f, t=round(f["t"] - cut[0], 6)) for f in frames if cut[0] - 1e-6 <= f["t"] <= cut[1] + 1e-6]
                spec = dict(spec, length=round(cut[1] - cut[0], 6))
            moving = write(name, spec, frames, phase, OUT / ("p%d" % phase))
            bad += bool(problems)
            top = sorted(((v, k) for k, v in stats.items() if not k.startswith(("pop_", "seam"))), reverse=True)[:4]
            extra = {k: v for k, v in stats.items() if k.startswith(("pop_", "seam"))}
            print("%s P%d %-20s %4.2fs %2d bones  peak %s  %s  %s" % ("FIX" if problems else "OK ", phase, name, spec["length"],
                  moving, ", ".join("%s %.0f" % (k, v) for v, k in top), json.dumps(extra), "; ".join(problems)))
    raise SystemExit(1 if bad else 0)


if __name__ == "__main__":
    main()
