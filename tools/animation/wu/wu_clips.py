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
    """Owned props drift on their own: charms and blood orbs sway, the P2 halo breathes. A loop's sway period divides the
    loop (about 4 s: the idle's), so every looping clip closes its seam."""
    period = length / max(1, round(length / 4.0)) if loop else 4.0
    w = 2 * math.pi / period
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


# ------------------------------------------------------------------------------------------------ travel (10 Dec)
# Hester floats; she has no legs (rest_p<n>.json: the robe is her lower body). Her canon (docs/canon/BOSS_SHEETS.md 5):
# upright and nearly still, the hands lead, the head turns to sound and the veil follows it; phase one floats calm, phase two
# sharpens at the wrists. So travel reads in the drift of her root, the lean of her hips into the travel, and the hem, sleeves
# and crown strings trailing and fluttering behind her, not in big body motion. The gait layer plays these in the slots
# BossAnimationRules names (WalkForward is her slow drift, RunForward her fast glide); a walk never plays.
# Root offsets are rig units, Blender axes (+X her left, -Y her front, +Z up); about 1.6 units from hem to crown.
HEM = [("RobeFront", 1.0), ("RobeBack", 1.0), ("RobeLeft", 0.8), ("RobeRight", 0.8)]


def flutter(base, amp, period, length, phase=0.0, axis=0, step=None):
    """Loop keys: base plus a sine of `amp` degrees on one axis, every quarter period; period divides length."""
    step = step or period / 4
    keys, t = [], 0.0
    while t < length + 1e-6:
        v = list(base)
        v[axis] += amp * math.sin(2 * math.pi * (t / period + phase))
        keys.append((round(t, 4), *v, "io"))
        t += step
    return keys


def hem_trail(pitch, roll, amp, period, length, depth=(1.0, 0.55, 0.4)):
    """Every robe panel chain trails the travel (pitch: + swings back; roll: + swings to her right) and flutters, each
    link a little behind the one above (phase), so a ripple runs down the hem."""
    out = {}
    for i, (side, w) in enumerate(HEM):
        for k, d in enumerate(depth, start=1):
            base = (pitch * d * w, roll * d, 0)
            out["%s%d" % (side, k)] = T(*flutter(base, amp * d, period, length, phase=0.13 * k + 0.25 * i,
                                                axis=0 if abs(pitch) >= abs(roll) else 1))
    return out


def sleeves(pitch, amp, period, length):
    return {b: T(*flutter((pitch * w, 0, 0), amp * w, period, length, phase=ph)) for b, w, ph in
            (("L_Sleeve1", 1.0, 0.1), ("L_Sleeve2", 0.6, 0.3), ("R_Sleeve1", 1.0, 0.6), ("R_Sleeve2", 0.6, 0.8))}


def crown(pitch, amp, period, length):
    return {"CrownString_%02d" % i: T(*flutter((pitch, 0, 0), amp, period, length, phase=0.17 * i)) for i in range(1, 6)}


def bob(lift, length, sink=0.0):
    """Root keys for one slow rise and fall per loop (lift up, `sink` forward/back drift on Y)."""
    return T((0, 0, 0, 0), (length / 2, 0, sink, lift), (length, 0, 0, 0))


def held(pose, length):
    """A held pose for the whole loop (keys at 0 and length)."""
    return {b: T((0, *v), (length, *v)) for b, v in pose.items()}


def wrists(sharp):
    """Phase two gestures sharpen at the wrists (canon): the hand keys scale up and snap."""
    return 1.4 if sharp else 1.0


def drift_forward(fast, sharp):
    L = 2.0 if fast else 3.0
    lean = 14 if fast else 6
    k = wrists(sharp)
    body = {
        "Hips": (lean, 0, 0), "Spine1": (2, 0, 0), "Spine2": (1, 0, 0),
        "Neck": (-0.4 * lean, 0, 0), "Head": (-0.5 * lean, 0, 0),  # the head stays level: she listens ahead, she does not look down
        # the hands lead, low and forward, palms turned to the travel
        "L_UpperArm": (-12 if fast else -9, -6, 0), "L_Forearm": (-14, 0, 0), "L_Hand": (8 * k, 0, 4),
        "R_UpperArm": (-6 if fast else -4, 4, 0), "R_Forearm": (-8, 0, 0), "R_Hand": (4 * k, 0, 0),
    }
    out = held(body, L)
    period = L / 4  # cloth in the wind: four ripples a loop; faster travel plays the loop faster (gait rate)
    out.update(hem_trail(18 if fast else 11, 0, 4 if fast else 2.5, period, L))
    out.update(sleeves(16 if fast else 10, 5 if fast else 3, period, L))
    out.update(crown(22 if fast else 14, 6 if fast else 4, period, L))
    out["Collar"] = T(*flutter((4, 0, 0), 1.5, period, L))
    # the chest pitches with the float, once a loop, the head countering it so her gaze stays level (critique, 11 Dec: the
    # loop read as a held pose at fight distance)
    out["Spine2"] = T(*flutter(body["Spine2"], 4 if fast else 2.5, L, L, phase=0.25, step=L / 8))
    out["Head"] = T(*flutter(body["Head"], -3 if fast else -2, L, L, phase=0.3, step=L / 8))
    return out, bob(0.05 if fast else 0.03, L), L


def drift_side(left, sharp):
    L = 3.0
    s = 1 if left else -1
    k = wrists(sharp)
    body = {
        "Hips": (2, 4 * s, 0), "Spine1": (0, 1.5 * s, 0), "Spine2": (0, 1 * s, 0),
        "Neck": (0, -2 * s, 5 * s), "Head": (0, -2 * s, 7 * s),  # the head turns a little to where she is going, listening
        ("L_UpperArm" if left else "R_UpperArm"): (-6, -12 * s, 0),  # the leading hand reaches out a little to the side
        ("L_Forearm" if left else "R_Forearm"): (-10, 0, 0),
        ("L_Hand" if left else "R_Hand"): (6 * k, 0, 6 * s * k),
        ("R_UpperArm" if left else "L_UpperArm"): (-3, 3 * s, 0),
    }
    out = held(body, L)
    out.update(hem_trail(3, 12 * s, 2.5, L / 4, L))  # the hem trails away from the drift
    out.update(sleeves(4, 3, L / 4, L))
    out.update(crown(6, 4, L / 4, L))
    for b in ("CrownString_%02d" % i for i in range(1, 6)):
        out[b] = [(t, (v[0], 10 * s, v[2]), e) for t, v, e in out[b]]
    return out, bob(0.012, L), L


def drift_back(sharp):
    L = 3.0
    k = wrists(sharp)
    body = {
        "Hips": (-4, 0, 0), "Spine1": (-1, 0, 0), "Spine2": (0, 0, 0), "Neck": (2, 0, 0), "Head": (3, 0, 0),
        # withdrawing, she keeps both hands up between her and the sound, palms out
        "L_UpperArm": (-14, -4, 0), "L_Forearm": (-18, 0, 0), "L_Hand": (-8 * k, 0, 4),
        "R_UpperArm": (-6, 3, 0), "R_Forearm": (-10, 0, 0), "R_Hand": (-4 * k, 0, 0),
    }
    out = held(body, L)
    out.update(hem_trail(-10, 0, 2.5, L / 4, L))  # the hem swings ahead of her
    out.update(sleeves(-8, 3, L / 4, L))
    out.update(crown(-10, 4, L / 4, L))
    return out, bob(0.012, L), L


def turn_in_place(left, sharp):
    # The head leads the turn, the shoulders follow, the hips last; the hem swings out from the turn and lags its yaw
    # (YAW_GAIN). The server yaws her root at the clip's rate (Rules.TurnRate); this holds the lead through it.
    L = 2.4
    s = 1 if left else -1
    k = wrists(sharp)
    body = {"Head": (0, 0, 18 * s), "Neck": (0, 0, 7 * s), "Spine2": (0, 0, 4 * s), "Spine1": (0, 0, 1.5 * s), "Hips": (0, 0, 0),
            ("L_Hand" if left else "R_Hand"): (4 * k, 0, 6 * s * k), ("L_UpperArm" if left else "R_UpperArm"): (-6, -6 * s, 0)}
    out = {b: T((0, *v), (0.6, v[0], v[1], v[2] * 1.1), (1.2, *v), (1.8, v[0], v[1], v[2] * 1.1), (L, *v)) for b, v in body.items()}
    for side, w in HEM:
        for i, d in enumerate((1.0, 0.55, 0.4), start=1):
            out["%s%d" % (side, i)] = T((0, 0, -6 * s * d, -5 * s * d), (0.6, 0, -7 * s * d, -6 * s * d), (L, 0, -6 * s * d, -5 * s * d))
    return out, None, L


def guard(sharp):
    # A ward: the left palm raised toward the sound, the right hand drawn back to the staff; she leans back a little.
    L = 2.0
    k = wrists(sharp)
    body = {"Hips": (-3, 0, 2), "Spine1": (-1, 0, 2), "Spine2": (0, 0, 3), "Neck": (1, 0, -2), "Head": (2, 0, -3),
            "L_Clavicle": (0, -4, 0), "L_UpperArm": (-28, -10, 0), "L_Forearm": (-24, 0, 0), "L_Hand": (-14 * k, 0, 0),
            "R_UpperArm": (-4, 6, 0), "R_Forearm": (-10, 0, 0), "R_Hand": (14, -6, 0)}  # the wrist keeps the staff upright
    out = {b: T((0, *v), (L / 2, v[0] * 1.04, v[1], v[2]), (L, *v)) for b, v in body.items()}
    out.update(hem_trail(-3, 0, 1.5, L / 2, L))
    return out, bob(0.008, L), L


def guard_hit(sharp):
    # The ward takes a blow: the palm is pushed back, the head snaps back and recovers; the hem flares forward.
    k = wrists(sharp)
    g, _, _ = guard(sharp)
    base = {b: tr[0][1] for b, tr in g.items() if not b.startswith("Robe")}
    out = {}
    for b, v in base.items():
        hit = {"L_Hand": (v[0] - 10 * k, v[1], v[2]), "L_Forearm": (v[0] + 10, v[1], v[2]), "L_UpperArm": (v[0] + 8, v[1], v[2]),
               "Spine2": (v[0] - 3, v[1], v[2]), "Neck": (v[0] - 3, v[1], v[2]), "Head": (v[0] - 5, v[1], v[2])}.get(b, v)
        out[b] = T((0, *v), (0.08, *hit, "o"), (0.4, *v))
    for side, w in HEM:
        out[side + "1"] = T((0, 0, 0, 0), (0.1, -8 * w if side != "RobeBack" else -6, 0, 0, "o"), (0.4, 0, 0, 0))
    return out, T((0, 0, 0, 0), (0.08, 0, 0.02, 0, "o"), (0.4, 0, 0, 0)), 0.4


def first(tracks):
    return {b: tr[0][1] for b, tr in tracks.items()}


def takeoff(sharp, idle0):
    # Anticipation, then a chest-led lift: she sinks a little and the hands draw in (0-0.2), then the chest leads her up and
    # forward into the drift (0.2-0.55); it ends on the drift's first pose, which the gait layer crossfades into.
    fwd, _, _ = drift_forward(False, sharp)
    end = first(fwd)
    out = {}
    # amplitudes raised 11 Dec (agy and Codex: no readable crouch or lift at fight distance)
    sink = {"Hips": (-7, 0, 0), "Spine1": (-6, 0, 0), "Spine2": (-8, 0, 0), "Neck": (4, 0, 0), "Head": (7, 0, 0),
            "L_UpperArm": (-8, -4, 0), "L_Forearm": (-30, 0, 0), "R_Forearm": (-20, 0, 0)}
    r = idle0.get("R_Hand", Z3)
    sink["R_Hand"] = (r[0] + 20, r[1], r[2])  # the wrist counters the forearm: the staff stays upright
    lead = {"Spine2": (14, 0, 0), "Spine1": (9, 0, 0), "Hips": (7, 0, 0)}  # the chest leads; the hips follow
    for b in set(end) | set(sink) | set(idle0):
        a = idle0.get(b, Z3)
        keys = [(0, *a), (0.2, *sink.get(b, a), "io")]
        if b in lead:
            keys.append((0.36, *lead[b], "i"))
        keys.append((0.55, *end.get(b, Z3), "o"))
        out[b] = T(*keys)
    for side, w in HEM:  # the hem hangs as she rises, then trails
        out[side + "1"] = T((0, 0, 0, 0), (0.2, 4 * w, 0, 0, "io"), (0.36, -9 * w, 0, 0, "i"), (0.55, *end.get(side + "1", Z3), "o"))
    return out, T((0, 0, 0, 0), (0.2, 0, 0, -0.08, "io"), (0.4, 0, -0.03, 0.06, "i"), (0.55, 0, 0, 0, "o")), 0.55


def land(sharp, idle0):
    # She stops: the travel's momentum carries her body on a little, the hem swings past her and the root settles down and
    # back over several frames (her settle "through the knees" is in the hem and hips, which she has instead of legs).
    fwd, _, _ = drift_forward(False, sharp)
    start = first(fwd)
    over = {"Hips": (8, 0, 0), "Spine1": (3, 0, 0), "Spine2": (2, 0, 0), "Neck": (-2, 0, 0), "Head": (-3, 0, 0)}
    back = {"Hips": (-2, 0, 0), "Spine1": (-1, 0, 0), "Spine2": (-1, 0, 0), "Neck": (1, 0, 0), "Head": (1, 0, 0)}
    out = {}
    for b in set(start) | set(idle0):
        a, z = start.get(b, Z3), idle0.get(b, Z3)
        out[b] = T((0, *a), (0.18, *over.get(b, a), "o"), (0.5, *back.get(b, z), "io"), (0.9, *z, "io"))
    for side, w in HEM:  # the hem swings forward past her, back, and hangs
        for i, d in enumerate((1.0, 0.55, 0.4), start=1):
            b = "%s%d" % (side, i)
            a = start.get(b, Z3)
            out[b] = T((0, *a), (0.22, -18 * w * d, 0, 0, "o"), (0.5, 5 * w * d, 0, 0, "io"), (0.72, -2 * w * d, 0, 0, "io"),
                       (0.9, *idle0.get(b, Z3), "io"))
    return out, T((0, 0, 0, 0), (0.18, 0, -0.012, -0.022, "o"), (0.5, 0, 0.004, 0.006, "io"), (0.9, 0, 0, 0, "io")), 0.9


# ------------------------------------------------------------------------------------------------ teleport (10 Dec)
# The blink (BossTactics, the cornered oracle): a gather, a clean vanish on a marked frame, and an arrival that carries her
# momentum and settles. The server holds her for the gather and moves her at the vanish mark; the arrive clip starts on the
# arrive cue. She blinks away from the sound she flees and keeps facing it, so she arrives travelling backward.
GATHER_VANISH = 0.5


def teleport_gather(sharp, idle0):
    k = wrists(sharp)
    V = GATHER_VANISH
    # the hands lead: they draw in to her chest (0-0.2), then open up and out, palms outward, as if parting a curtain
    draw = {"L_UpperArm": (-16, -4, 0), "L_Forearm": (-34, 0, 0), "L_Hand": (-10 * k, 0, 8 * k),
            "R_UpperArm": (-8, 2, 0), "R_Forearm": (-14, 0, 0), "R_Hand": (22, -2, -6 * k),  # the wrist keeps the staff upright
            # she curls in over the drawn hands (deeper 11 Dec: the gather read as a still pose)
            "Spine2": (9, 0, 0), "Spine1": (5, 0, 0), "Neck": (5, 0, 0), "Head": (10, 0, 0), "Hips": (4, 0, 0)}
    open_ = {"L_UpperArm": (-20, -26, 0), "L_Forearm": (-8, 0, 0), "L_Hand": (12 * k, 0, -10 * k),
             "R_UpperArm": (-8, 14, 0), "R_Forearm": (-4, 0, 0), "R_Hand": (12, -14, 8 * k),
             "Spine2": (-12, 0, 0), "Spine1": (-6, 0, 0), "Neck": (-6, 0, 0), "Head": (-14, 0, 0), "Hips": (-5, 0, 0)}
    out = {}
    for b in set(draw) | set(open_) | set(idle0):
        a = idle0.get(b, Z3)
        d, o = draw.get(b, a), open_.get(b, a)
        out[b] = T((0, *a), (0.2, *d, "io"), (V, *o, "i"), (0.6, *o))
    # the hem and the crown strings lift outward as she draws the dark in (they rise toward the vanish)
    for side, (x, y) in {"RobeFront": (-10, 0), "RobeBack": (10, 0), "RobeLeft": (0, -10), "RobeRight": (0, 10)}.items():
        for i, d in enumerate((1.0, 0.5, 0.35), start=1):
            out["%s%d" % (side, i)] = T((0, 0, 0, 0), (0.2, -x * 0.15 * d, -y * 0.15 * d, 0), (V, x * d, y * d, 0, "i"), (0.6, x * d, y * d, 0))
    for i in range(1, 6):
        out["CrownString_%02d" % i] = T((0, 0, 0, 0), (0.2, 3, 0, 0), (V, -16, 0, 0, "i"), (0.6, -16, 0, 0))
    root = T((0, 0, 0, 0), (0.2, 0, 0, -0.035, "io"), (V, 0, 0, 0.09, "i"), (0.6, 0, 0, 0.09))
    return out, root, 0.6


def teleport_arrive(sharp, idle0):
    k = wrists(sharp)
    # frame 0 is the arrival: her body still travelling backward, hands still open from the gather, the hem and the strings
    # swung forward; the momentum runs out by 0.25, she overshoots a little forward, and settles into her idle by 1.0
    arrive = {"Hips": (-12, 0, 0), "Spine1": (-7, 0, 0), "Spine2": (-8, 0, 0), "Neck": (6, 0, 0), "Head": (10, 0, 0),
              "L_UpperArm": (-16, -20, 0), "L_Forearm": (-10, 0, 0), "L_Hand": (10 * k, 0, -8 * k),
              "R_UpperArm": (-12, 16, 0), "R_Forearm": (-8, 0, 0), "R_Hand": (20, -16, 6 * k)}  # the wrist keeps the staff upright
    over = {"Hips": (5, 0, 0), "Spine1": (3, 0, 0), "Spine2": (4, 0, 0), "Neck": (-3, 0, 0), "Head": (-5, 0, 0),
            "L_UpperArm": (-8, -6, 0), "L_Forearm": (-10, 0, 0), "L_Hand": (-4 * k, 0, 4 * k),
            "R_UpperArm": (-5, 5, 0), "R_Forearm": (-6, 0, 0), "R_Hand": (-3 * k, 0, -2 * k)}
    out = {}
    for b in set(arrive) | set(over) | set(idle0):
        z = idle0.get(b, Z3)
        a, o = arrive.get(b, z), over.get(b, z)
        mid = tuple(0.6 * a[i] + 0.4 * z[i] for i in range(3))
        out[b] = T((0, *a), (0.25, *mid, "o"), (0.5, *o, "io"), (0.8, *z, "io"), (1.0, *z))
    for side, w in HEM:
        for i, d in enumerate((1.0, 0.55, 0.4), start=1):
            b = "%s%d" % (side, i)
            out[b] = T((0, -14 * w * d, 0, 0), (0.28, 6 * w * d, 0, 0, "o"), (0.55, -3 * w * d, 0, 0, "io"), (0.8, 1 * w * d, 0, 0, "io"),
                       (1.0, *idle0.get(b, Z3), "io"))
    for i in range(1, 6):
        out["CrownString_%02d" % i] = T((0, -18, 0, 0), (0.3, 8, 0, 0, "o"), (0.6, -3, 0, 0, "io"), (1.0, 0, 0, 0, "io"))
    # her root carries on backward (+Y) and down a touch, then returns to the server's point and settles
    root = T((0, 0, 0, 0), (0.22, 0, 0.10, -0.035, "o"), (0.55, 0, -0.018, 0.012, "io"), (0.8, 0, 0.006, -0.004, "io"), (1.0, 0, 0, 0, "io"))
    return out, root, 1.0


# ------------------------------------------------------------------------------------------------ reactions (10 Dec)
# Struck, she is knocked in the air, not staggered on feet she does not have: the blow shoves her root, the body tips with
# it, the hem and sleeves lag the shove, and the float recovers. Lengths and priorities match the other bosses' reaction
# sets (Zhao: hits 0.4 s, posture break 1.0, deathblow 2.2, death 3.0).
HIT_DIR = {  # blow from: root shove (rig units), body tip (x pitch, y roll), hem lag
    "Front": ((0, 0.075, 0.015), (-1, 0), (-1, 0)),   # shoves raised 11 Dec: 0.03 read as no flinch at fight distance
    "Back": ((0, -0.075, 0.015), (1, 0), (1, 0)),
    "Left": ((-0.075, 0, 0.015), (0, -1), (0, -1)),
    "Right": ((0.075, 0, 0.015), (0, 1), (0, 1)),
}


def hit_light(side, sharp, idle0):
    shove, (px, py), (hx, hy) = HIT_DIR[side]
    k = wrists(sharp)
    jolt = {"Hips": (11 * px, 10 * py, 0), "Spine1": (6 * px, 5 * py, 0), "Spine2": (11 * px, 8 * py, 0),
            "Neck": (7 * px, 5 * py, 0), "Head": (17 * px, 10 * py, 0),
            # the hands fly up and out from the blow, wrists last
            "L_UpperArm": (-16 if side != "Back" else 8, -10, 0), "R_UpperArm": (-10 if side != "Back" else 5, 8, 0),
            "L_Hand": (14 * k, 0, 0), "R_Hand": (8 * k, 0, 0)}
    out = {}
    for b in set(jolt) | set(idle0):
        z = idle0.get(b, Z3)
        j = tuple(z[i] + jolt.get(b, Z3)[i] for i in range(3))
        out[b] = T((0, *z), (0.07, *j, "o"), (0.2, *[z[i] + 0.35 * (j[i] - z[i]) for i in range(3)], "io"), (0.4, *z, "io"))
    for hs, w in HEM:
        for i, d in enumerate((1.0, 0.55, 0.4), start=1):
            b = "%s%d" % (hs, i)
            out[b] = T((0, 0, 0, 0), (0.1, 15 * hx * w * d, 15 * hy * d, 0, "o"), (0.26, -5 * hx * w * d, -5 * hy * d, 0, "io"), (0.4, 0, 0, 0, "io"))
    root = T((0, 0, 0, 0), (0.07, *shove, "o"), (0.2, *[x * 0.4 for x in shove], "io"), (0.4, 0, 0, 0, "io"))
    return out, root, 0.4


def posture_break(sharp, idle0):
    # Her float falters: a jolt back and down (0-0.12), the body folds, head bowed and arms hanging (0.12-0.6), then she
    # draws herself up again (0.6-1.0). The wrists go slack, then come back last.
    k = wrists(sharp)
    jolt = {"Hips": (-6, 0, 0), "Spine1": (-3, 0, 0), "Spine2": (-5, 0, 0), "Neck": (-4, 0, 0), "Head": (-8, 0, 0),
            "L_UpperArm": (-10, -14, 0), "R_UpperArm": (-8, 12, 0), "L_Hand": (10 * k, 0, 0), "R_Hand": (8 * k, 0, 0)}
    slump = {"Hips": (6, 0, 2), "Spine1": (5, 0, 0), "Spine2": (7, 0, -2), "Neck": (6, 0, 0), "Head": (12, 0, 4),
             "L_UpperArm": (4, 3, 0), "L_Forearm": (-4, 0, 0), "L_Hand": (14, 0, 0),
             "R_UpperArm": (3, -2, 0), "R_Forearm": (-6, 0, 0), "R_Hand": (10, 0, 0)}
    out = {}
    for b in set(jolt) | set(slump) | set(idle0):
        z = idle0.get(b, Z3)
        out[b] = T((0, *z), (0.12, *jolt.get(b, z), "o"), (0.45, *slump.get(b, z), "io"), (0.62, *slump.get(b, z)),
                   (1.0, *z, "io"))
    for hs, w in HEM:
        for i, d in enumerate((1.0, 0.55, 0.4), start=1):
            b = "%s%d" % (hs, i)
            out[b] = T((0, 0, 0, 0), (0.14, -12 * w * d, 0, 0, "o"), (0.45, 4 * w * d, 0, 0, "io"), (0.75, -2 * w * d, 0, 0, "io"), (1.0, 0, 0, 0, "io"))
    root = T((0, 0, 0, 0), (0.12, 0, 0.03, -0.04, "o"), (0.5, 0, 0.01, -0.06, "io"), (0.62, 0, 0.01, -0.06), (1.0, 0, 0, 0, "io"))
    return out, root, 1.0


def deathblow_victim(sharp, idle0):
    # The deathblow lands at 0.3: she is driven back, then the float gives way and she sinks, folded, head bowed and hands
    # open and hanging, and holds there for whatever follows (her transform or her death).
    jolt = {"Hips": (-8, 0, 0), "Spine1": (-4, 0, 0), "Spine2": (-7, 0, 0), "Neck": (-5, 0, 0), "Head": (-10, 0, 0),
            "L_UpperArm": (-14, -18, 0), "R_UpperArm": (-10, 14, 0), "L_Hand": (12, 0, 0), "R_Hand": (10, 0, 0)}
    fold = {"Hips": (9, 0, 0), "Spine1": (7, 0, 0), "Spine2": (10, 0, 0), "Neck": (8, 0, 0), "Head": (16, 0, 0),
            "L_UpperArm": (6, 4, 0), "L_Forearm": (-3, 0, 0), "L_Hand": (16, 0, 0),
            "R_UpperArm": (5, -3, 0), "R_Forearm": (-4, 0, 0), "R_Hand": (-24, 0, 0)}  # the wrist counters her fold: the staff hangs clear of the hem
    out = {}
    for b in set(jolt) | set(fold) | set(idle0):
        z = idle0.get(b, Z3)
        out[b] = T((0, *z), (0.24, *z), (0.36, *jolt.get(b, z), "o"), (1.4, *fold.get(b, z), "io"), (2.2, *fold.get(b, z)))
    for hs, w in HEM:
        for i, d in enumerate((1.0, 0.55, 0.4), start=1):
            b = "%s%d" % (hs, i)
            # the hem swings forward from the blow, then billows out as she sinks onto it
            out[b] = T((0, 0, 0, 0), (0.24, 0, 0, 0), (0.4, -14 * w * d, 0, 0, "o"), (0.9, 6 * w * d, 0, 0, "io"),
                       (1.5, -4 * w * d, 0, 0, "io"), (2.2, -4 * w * d, 0, 0))
    root = T((0, 0, 0, 0), (0.24, 0, 0, 0), (0.36, 0, 0.05, 0.01, "o"), (1.4, 0, 0.03, -0.12, "io"), (2.2, 0, 0.03, -0.12))
    return out, root, 2.2


def death(sharp, idle0):
    # "There. Do you see them?" She looks up, chin first, then the shoulders follow (as at "Still dark."); the float fails
    # slowly under her, the robe pools outward as she sinks, the staff hand lowers and the other stays raised. It burns away from
    # Rules.DeathFadeAt (2.6 s).
    look_up = {"Head": (-18, 0, 0), "Neck": (-8, 0, 0)}
    shoulders = {"Spine2": (-8, 0, 0), "Spine1": (-4, 0, 0), "Hips": (-2, 0, 0)}
    # then the life goes out of her (11 Dec, agy and Codex: "she never falls"): the head drops from the stars into a bow and
    # she falls low onto the pooled robe. The body stays as it is: any spine bend from these values, or a tip of the whole
    # body from the Root (the robe and sleeves hang against it), stretches P2's fused sleeve-to-robe triangles past
    # wu_split_staff's 1014 cut (11 Dec, measured 1018-1034)
    bow = {"Head": (22, 0, 4), "Neck": (12, 0, 0), "Spine2": (-8, 0, 0), "Spine1": (-4, 0, 0), "Hips": (-2, 0, 0)}
    # the staff hand lowers with the staff upright
    # (any lower and phase 2's sleeve drags fused robe triangles: wu_split_staff's P2 cut grows past 1014)
    # the left hand stays raised toward what she sees: lowering it at any angle tried folds that sleeve into shelves at her
    # back (Death variants V5, V7-V9, 11 Dec); only the staff hand comes down
    hands = {"R_UpperArm": (8, -22, 0), "R_Forearm": (8, 0, 0), "R_Hand": (-16, 22, 0)}
    out = {}
    for b in set(look_up) | set(shoulders) | set(hands) | set(idle0):
        z = idle0.get(b, Z3)
        if b in look_up:
            out[b] = T((0, *z), (0.5, *look_up[b], "io"), (1.15, *look_up[b]), (2.3, *bow[b], "i"), (3.0, *bow[b]))
        elif b in shoulders:
            out[b] = T((0, *z), (0.35, *z), (1.0, *shoulders[b], "io"), (1.3, *shoulders[b]), (2.4, *bow[b], "i"), (3.0, *bow[b]))
        elif b in hands:
            out[b] = T((0, *z), (0.8, *z), (1.8, *hands[b], "io"), (3.0, *hands[b]))
        else:
            out[b] = T((0, *z), (3.0, *z))
    # 14 per tier stacked the hem's layers into flat slabs in the side view (critique, 10 Dec); any back tilt folds the
    # back panel into shelves at her waist (side render, 10 Dec), so the back hangs and only front and sides pool
    for side, (x, y) in {"RobeFront": (-7, 0), "RobeLeft": (0, -7), "RobeRight": (0, 7)}.items():
        for i, d in enumerate((1.0, 0.55, 0.4), start=1):  # the hem pools outward as she settles onto it
            out["%s%d" % (side, i)] = T((0, 0, 0, 0), (1.0, 0, 0, 0), (2.6, x * d, y * d, 0, "io"), (3.0, x * d, y * d, 0))
    for i in range(1, 6):
        out["CrownString_%02d" % i] = T((0, 0, 0, 0), (0.6, 6, 0, 0, "io"), (3.0, 4, 0, 0))
    # a small lift as she sees them, then the drop, slow then heavy (ease in), low onto the pool before the burn at 2.6
    root = T((0, 0, 0, 0), (0.5, 0, 0, 0.02, "io"), (1.2, 0, 0, 0.02), (2.5, 0, -0.03, -0.6, "i"), (3.0, 0, -0.03, -0.6))
    return out, root, 3.0

def clip_specs(phase=1):
    idle = idle_tracks()
    idle0 = {b: k[0][1] for b, k in idle.items()}
    sharp = phase == 2
    travel = {}
    for name, (tracks, root, length), loop in [
            ("WalkForward", drift_forward(False, sharp), True), ("RunForward", drift_forward(True, sharp), True),
            ("StrafeLeft", drift_side(True, sharp), True), ("StrafeRight", drift_side(False, sharp), True),
            ("WalkBackward", drift_back(sharp), True), ("TurnLeft", turn_in_place(True, sharp), True),
            ("TurnRight", turn_in_place(False, sharp), True), ("GuardLoop", guard(sharp), True),
            ("GuardHit", guard_hit(sharp), False), ("Takeoff", takeoff(sharp, idle0), False), ("Land", land(sharp, idle0), False)]:
        travel[name] = {"length": length, "loop": loop, "priority": "Movement", "contacts": [], "tracks": tracks, "root": root}
    gather, groot, glen = teleport_gather(sharp, idle0)
    arrive, aroot, alen = teleport_arrive(sharp, idle0)
    travel["TeleportGather"] = {"length": glen, "loop": False, "priority": "Action", "contacts": [], "tracks": gather, "root": groot,
                                "marks": {"vanish": GATHER_VANISH}}
    travel["TeleportArrive"] = {"length": alen, "loop": False, "priority": "Action", "contacts": [], "tracks": arrive, "root": aroot,
                                "marks": {"settled": 0.8}}
    for name, (tracks, root, length), prio in [
            ("HitLightFront", hit_light("Front", sharp, idle0), "Action2"), ("HitLightBack", hit_light("Back", sharp, idle0), "Action2"),
            ("HitLightLeft", hit_light("Left", sharp, idle0), "Action2"), ("HitLightRight", hit_light("Right", sharp, idle0), "Action2"),
            ("PostureBreak", posture_break(sharp, idle0), "Action3"), ("DeathblowVictim", deathblow_victim(sharp, idle0), "Action4"),
            ("Death", death(sharp, idle0), "Action4")]:
        travel[name] = {"length": length, "loop": False, "priority": prio, "contacts": [], "tracks": tracks, "root": root}
    return dict(travel, **{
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
    })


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
    # Her root may move (the creator's joint rule: only the root, hips and held props translate). spec["root"] keys a world
    # offset in rig units (Blender axes, as the turns); the Root bone's Transform holds it in the bone's own rest axes.
    if spec.get("root"):
        r0 = rig["rel"]["Root"]
        for i, t in enumerate(times):
            w = sample(spec["root"], t, length, loop)
            frames[i]["root"] = r0.T @ w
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
    lifted = "root" in frames[0] and any(np.abs(f["root"]).max() > 1e-5 for f in frames)
    if lifted and "Root" not in moving:
        moving.insert(0, "Root")
    data = {"name": name, "phase": phase, "length": spec["length"], "loop": spec["loop"], "priority": spec["priority"],
            "contacts": spec["contacts"], "fps": FPS, "bones": moving, "marks": spec.get("marks", {}),
            "frames": [dict({"t": f["t"], "q": {b: [round(float(x), 6) for x in quat(f["basis"][b])] for b in moving}},
                            **({"p": [round(float(x), 5) for x in f["root"]]} if lifted else {})) for f in frames]}
    (out / (name + ".json")).write_text(json.dumps(data))
    return len(moving)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("mode", choices=["bake"])
    ap.add_argument("--phase", type=int, choices=[1, 2])
    ap.add_argument("--clips", default="")
    a = ap.parse_args()
    want = [c for c in a.clips.split(",") if c] or list(clip_specs())
    bad = 0
    for phase in ([a.phase] if a.phase else [1, 2]):
        rig = load_rig(phase)
        specs = clip_specs(phase)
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
