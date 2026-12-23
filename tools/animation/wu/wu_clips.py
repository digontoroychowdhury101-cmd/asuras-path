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
  BloodflameRitual 2.5; Transform 2.8, cut at the reveal, REVEAL = 1.5 s (AIService: RevealAt = now + Reveal, in
  seconds; Combat 20 Dec: at most 1.55, the end of the player's lock; the transition wave lands at 2.45), where P1's clip
  ends and P2's begins).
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
                 **{"CrownString_%02d" % i: (0.12, 0.9, 0.7) for i in range(1, 6)},
                 # P2's blood orbs hang off the Root bone: when a clip banks or tips the Root they lurch late behind it
                 # (orchestrator, 18 Dec). Clips that never turn the Root leave them as they were.
                 **{"BloodOrb_%02d" % i: (0.09, 1.0, 0.0) for i in range(1, 6)})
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


def tremor(out, bones, t0, t1, amp, step=0.06):
    """A shiver laid on top of the sampled tracks between t0 and t1: alternating turns of `amp` degrees (X and a little Y) on
    each bone, one per `step`, a link later per bone so it ripples up the chain. Starts and ends on the track itself."""
    for j, b in enumerate(bones):
        tr = out[b]
        end = tr[-1][0]
        keys, t, s = [], t0 + j * step * 0.4, 1.0
        while t < t1 - step:
            keys.append((t, (s * amp, s * amp * 0.4, 0)))
            t, s = t + step, -s
        keys.append((t1, (0, 0, 0)))
        add = [(t, tuple(float(v) for v in sample(tr, t, end, False) + np.array(o)), "io") for t, o in keys]
        out[b] = sorted([k for k in tr if all(abs(k[0] - a[0]) > 1e-6 for a in add)] + add, key=lambda k: k[0])
    return out


def broken_idle_tracks():
    """Phase 2 idle (final revision, 20 Dec): her composure is broken, and this idle is the look of the whole phase. Her weight
    leans onto the staff (spine and hips rolled to her right, a sideways roll the player reads from in front of her), the head
    hangs to that side and the free arm hangs forward. One large event a loop (orchestrator 20 Dec): 1.3-2.3 s she sags onto the
    staff, 2.3-2.45 the staff arm skids out and her body drops and lurches over it, 2.45-2.6 she catches herself (the free arm
    flings out, the head snaps up), 2.6-3.4 she rises back into the lean, her chest and head shuddering in two damped swings (10 then 5
    degrees) while the crown rattles; nothing else shudders. The lean onto the staff holds through the whole loop. The staff swings from her shoulder and elbow; the wrist stays near its grip. Every track
    closes on its first key."""
    L = 4.0
    out = {
        "Hips": T((0, 2, -9, -4), (1.3, 1, -9, -4), (2.3, 4, -11, -5), (2.45, 5, -13, -6, "i"), (2.6, 3, -10, -4, "o"),
                  (3.4, 2, -9, -4, "io"), (L, 2, -9, -4)),
        "Spine1": T((0, 5, -11, 3), (1.3, 2, -10, 3), (2.3, 8, -13, 3), (2.45, 11, -17, 4, "i"), (2.6, 3, -10, 3, "o"),
                    (3.4, 5, -11, 3, "io"), (L, 5, -11, 3)),
        "Spine2": T((0, 8, -13, 2), (1.3, 4, -12, 2), (2.3, 11, -15, 2), (2.45, 15, -19, 3, "i"), (2.6, 4, -10, 2, "o"),
                    (3.4, 8, -13, 2, "io"), (L, 8, -13, 2)),
        "Neck": T((0, 6, -6, 0), (1.3, 5, -6, 0), (2.3, 9, -8, 0), (2.45, 12, -10, 0, "i"), (2.6, -3, -2, 0, "o"), (3.0, 8, -7, 0),
                  (3.4, 6, -6, 0, "io"), (L, 6, -6, 0)),
        "Head": T((0, 12, -16, -6), (1.3, 10, -15, -5), (2.3, 16, -19, -7), (2.45, 18, -20, -7, "i"), (2.6, -4, -6, -2, "o"),
                  (2.9, 14, -18, -7, "i"), (3.4, 12, -16, -6, "io"), (L, 12, -16, -6)),
        "L_Clavicle": T((0, 0, 12, 0), (1.3, 0, 10, 2), (2.45, 0, 4, 8, "i"), (2.6, 0, -4, 0, "o"), (3.2, 0, 13, 0),
                        (L, 0, 12, 0)),
        "L_UpperArm": T((0, -10, 4, 0), (1.3, -11, 5, 1), (2.45, -18, -6, 0, "i"), (2.58, -14, -30, 0, "o"), (3.0, -11, 5, 0),
                        (L, -10, 4, 0)),
        "L_Forearm": T((0, -12, 0, 0), (1.3, -14, 0, 0), (2.58, -30, 0, 0, "o"), (3.1, -12, 0, 0), (L, -12, 0, 0)),
        "L_Hand": T((0, 6, 0, 3), (1.3, 4, 0, 5), (2.58, 14, 0, 0, "o"), (3.2, 6, 0, 3), (L, 6, 0, 3)),
        "R_Clavicle": T((0, 0, 4, 0), (2.3, 0, 6, 0), (2.45, 0, 9, 0, "i"), (2.6, 0, 5, 0, "o"), (3.4, 0, 4, 0, "io"), (L, 0, 4, 0)),
        "R_UpperArm": T((0, -3, 5, 0), (1.3, -4, 6, 0), (2.3, -6, 8, 0), (2.45, -16, 16, 0, "i"), (2.6, -10, 12, 0, "o"),
                        (3.4, -3, 5, 0, "io"), (L, -3, 5, 0)),
        "R_Forearm": T((0, 0, 0, 0), (2.3, -6, 0, 0), (2.45, -18, 0, 0, "i"), (2.6, -10, 0, 0, "o"), (3.4, 0, 0, 0, "io"),
                       (L, 0, 0, 0)),
        "R_Hand": T((0, 3, 0, 0), (2.3, 5, 0, 1), (2.45, 10, 0, 4, "i"), (2.6, 6, 0, 2, "o"), (3.4, 3, 0, 0, "io"), (L, 3, 0, 0)),
        "HaloRoot": T((0, 6, -9, -6), (1.3, 5, -8, -6), (2.3, 9, -12, -7), (2.45, 13, -16, -8, "i"), (2.6, 0, -2, -2, "o"),
                      (3.0, 8, -11, -6), (3.4, 6, -9, -6, "io"), (L, 6, -9, -6)),
        "RobeFront1": T((0, 1, 0, 0), (1.8, -1.5, 0, 0), (L, 1, 0, 0)),
        "RobeBack1": T((0, -1, 0, 0), (1.8, 1.5, 0, 0), (L, -1, 0, 0)),
        "RobeLeft1": T((0, 0, 1.5, 0), (1.8, 0, -1, 0), (2.5, 0, 4, 0, "o"), (L, 0, 1.5, 0)),
        "RobeRight1": T((0, 0, -1.5, 0), (1.8, 0, 1, 0), (2.5, 0, -4, 0, "o"), (L, 0, -1.5, 0)),
    }
    tremor(out, ("HaloRoot",), 2.62, 3.15, 16.0, step=0.09)
    return swings(out, ("Spine2", "Head"), 2.62, (10.0, -5.0), step=0.15)


def swings(out, bones, t0, amps, step):
    """Damped swings laid on the sampled tracks: one turn per `step` about X, of each amplitude in turn, then back on the track."""
    for b in bones:
        tr = out[b]
        end = tr[-1][0]
        keys = [(t0 + (i + 1) * step, (a, 0, 0)) for i, a in enumerate(amps)] + [(t0 + (len(amps) + 1) * step, (0, 0, 0))]
        add = [(t, tuple(float(v) for v in sample(tr, t, end, False) + np.array(o)), "io") for t, o in keys]
        out[b] = sorted([k for k in tr if all(abs(k[0] - a[0]) > 1e-6 for a in add)] + add, key=lambda k: k[0])
    return out


# Vow Unmade's timing is Combat's (AIService): the phase cinematic lasts PHASE_LENGTH and the P2 body is revealed at
# REVEAL, where P1's clip ends and P2's begins (BossRoster Transition.Duration, BossEncounterRules.PhaseReveal).
REVEAL, PHASE_LENGTH = 1.5, 2.8


def transform_tracks(idle0, end_pose, reveal=None, length=None):
    """Vow Unmade, reworked 20 Dec after the stage 1 take (agy at fight distance: gather 2/10, lost under the flash; Vow Unmade
    4/10, a dead second). Staged for the player's camera (in front of her, about 25 studs, 70 degree field): every beat changes
    her outline. Authored on a 1.5 s reveal and a 2.8 s cinematic; other timings stretch each half.
    P1, the gather: 0-0.3 anticipation (she sinks, bows and draws both hands in); 0.3-1.0 she rises, the chest arches back, the
    staff is lifted aloft, upright, and the free arm sweeps out and up; 1.0-1.3 held at full stretch, shivering with the power; 1.3-1.5 the
    release accelerates into the reveal (the vow breaks; the flash belongs here).
    P2, unmade: the coil starts on the reveal frame and is deep by +0.32 (she folds over the staff and twists away, the free arm across her);
    a shivering hold to +0.55; +0.55-0.78 flung open (arms wide, head back); +0.78-1.3 she sinks into the broken idle's first
    pose. Root: rises 0.10 rig units through the gather and drops back by the end."""
    R, D = reveal or REVEAL, length or PHASE_LENGTH
    a, b = R / 1.5, (D - R) / 1.3
    def p1(t): return round(t * a, 4)
    def p2(t): return round(R + t * b, 4)
    pose = {   # beat -> bone -> (x, y, z); y raises an arm sideways (negative on the left arm, positive on the right)
        "sink": {"Hips": (6, 0, -5), "Spine1": (8, 0, -7), "Spine2": (10, 0, -9), "Neck": (5, 0, 0), "Head": (12, 0, 0),
                 "L_UpperArm": (-6, 6, 0), "L_Forearm": (-34, 0, 0), "R_Clavicle": (0, 0, 0), "R_UpperArm": (-15, -30, 0),
                 "R_Forearm": (-15, 0, 0), "R_Hand": (8, 0, 0)},
        "gather": {"Hips": (-4, 0, 2), "Spine1": (-8, 0, 4), "Spine2": (-12, 0, 5), "Neck": (-6, 0, 0), "Head": (-14, 0, 0),
                   "L_Clavicle": (0, 0, 0), "L_UpperArm": (0, 0, 30), "L_Forearm": (0, 20, 0), "L_Hand": (-10, 0, 0),
                   "R_Clavicle": (0, 10, 10), "R_UpperArm": (20, 10, 0), "R_Forearm": (-20, 0, 0), "R_Hand": (8, 0, 0),
                   "HaloRoot": (-8, 0, 0)},
        "throw": {"Hips": (-2, 0, 6), "Spine1": (-4, 0, 8), "Spine2": (-6, 0, 10), "Neck": (-2, 0, 0), "Head": (-8, 0, 0),
                  "L_Clavicle": (0, -10, 0), "L_UpperArm": (-6, -38, 0), "L_Forearm": (-2, 0, 0), "L_Hand": (-8, 0, 0),
                  "R_Clavicle": (0, 6, 0), "R_UpperArm": (-12, 26, -4), "R_Forearm": (-10, 0, 0), "R_Hand": (-5, 0, 0),
                  "HaloRoot": (-4, 0, 0)},
        "release": {"Hips": (-2, 0, 0), "Spine1": (-4, 0, 0), "Spine2": (-6, 0, 0), "Neck": (-2, 0, 0), "Head": (-8, 0, 0),
                    "L_Clavicle": (0, -6, 0), "L_UpperArm": (-10, -35, 0), "L_Forearm": (-6, 0, 0), "L_Hand": (-8, 0, 0),
                    "R_Clavicle": (0, 6, 0), "R_UpperArm": (-12, 30, 0), "R_Forearm": (-10, 0, 0), "R_Hand": (-5, 0, 0),
                    "HaloRoot": (-4, 0, 0)},
        "coil": {"Hips": (6, 0, 12), "Spine1": (14, 0, 10), "Spine2": (16, 0, 10), "Neck": (8, 0, 0), "Head": (18, 6, -8),
                 "L_Clavicle": (0, 8, 0), "L_UpperArm": (-22, 18, 0), "L_Forearm": (-39, 0, 0), "L_Hand": (12, 0, 0),
                 "R_UpperArm": (-14, -10, 0), "R_Forearm": (-30, 0, 0), "R_Hand": (20, 0, 0), "HaloRoot": (10, 0, 0)},
        "unmade": {"Hips": (-4, 0, -4), "Spine1": (-10, 0, -6), "Spine2": (-14, 0, -8), "Neck": (-6, 0, 0), "Head": (-16, -4, 6),
                   "L_Clavicle": (0, -8, 0), "L_UpperArm": (-8, -35, 0), "L_Forearm": (2, 0, 0), "L_Hand": (-12, 0, 0),
                   "R_Clavicle": (0, 6, 0), "R_UpperArm": (-6, 32, 0), "R_Forearm": (4, 0, 0), "R_Hand": (-10, 0, 0),
                   "HaloRoot": (-12, 8, 0)},
    }
    # the hold keeps growing: the chest swells further back and the crown tips with it (agy, rev 5-6: a static hold read dead)
    # the throw (just before the reveal) twists the torso into the release and flings the free arm wide; the reveal frame keeps
    # rev 8's release pose, so Vow Unmade from the reveal on is unchanged
    # final pass (20 Dec): the staff only climbs, low and out at the sink to aloft at the release, in her frontal plane, and the
    # torso turns into it; the swell carries it the last few degrees past upright
    pose["swell"] = dict(pose["gather"], Hips=(-4, 0, 3), Spine1=(-11, 0, 6), Spine2=(-15, 0, 8), Head=(-19, 0, 0),
                         HaloRoot=(-13, 0, 0), R_Clavicle=(0, 30, 20), R_UpperArm=(-35, 10, 0), R_Forearm=(0, 0, 0),
                         R_Hand=(28, 0, 0))  # the hand above her head by 1.27 s: the staff goes out and up
    for beat in ("swell", "throw", "release"):  # the raised arm drapes the sleeve down the shaft: swing it out and back, clear
        pose[beat] = dict(pose[beat], R_Sleeve1=(6, -16, 6), R_Sleeve2=(6, -16, 6))
    beats = [(p1(0.3), "sink", "io"), (p1(1.0), "gather", "o"), (p1(1.28), "swell", "io"), (p1(1.43), "throw", "i"), (R, "release", "l"),
             (p2(0.32), "coil", "o"), (p2(0.55), "coil", "io"), (p2(0.78), "unmade", "i")]
    bones = set(idle0) | set(end_pose) | {bn for v in pose.values() for bn in v}
    out = {}
    for bn in bones:
        keys = [(0, *idle0.get(bn, Z3))]
        keys += [(t, *pose[name].get(bn, Z3), e) for t, name, e in beats]
        keys.append((D, *end_pose.get(bn, Z3), "o"))
        out[bn] = T(*keys)
    # the hem: hangs as she rises, flares at each release, gathers in the coil, settles with the idle
    for side, w in HEM:
        bn = side + "1"
        fl = {"RobeFront": (-10, 0, 0), "RobeBack": (12, 0, 0), "RobeLeft": (0, -12, 0), "RobeRight": (0, 12, 0)}[side]
        out[bn] = T((0, *idle0.get(bn, Z3)), (p1(1.0), 4 * w, 0, 0, "io"), (R, *fl, "i"), (p2(0.32), *[-0.4 * v for v in fl], "o"),
                    (p2(0.78), *[1.15 * v for v in fl], "i"), (D, *end_pose.get(bn, Z3), "o"))
    tremor(out, ("Neck", "Head", "L_Clavicle", "HaloRoot"), p1(1.0), p1(1.28), 9.0, step=0.09)  # not the spine: the staff only climbs
    tremor(out, ("Spine2", "Neck", "Head", "L_Clavicle", "HaloRoot"), p2(0.32), p2(0.55), 7.0, step=0.09)
    root = T((0, 0, 0, 0), (p1(0.3), 0, 0, -0.08, "io"), (p1(1.0), 0, 0, 0.20, "o"), (p1(1.28), 0, 0, 0.26, "io"), (R, 0, 0, 0.12, "i"),
             (p2(0.32), 0, 0, -0.05, "o"), (p2(0.78), 0, 0, 0.06, "i"), (D, 0, 0, 0, "o"))
    return out, root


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


# Each travel loop's own beat, as (bone, degrees, phase in beats, axis 0 pitch / 1 roll / 2 yaw). The census (11 Dec) found
# ten loops a phase that never moved the hips or the free arm (her rest pose holds that hand by her face); one shared sway
# would clear it while every direction read the same (orchestrator), so each motion leads from its own part of the body.
# Forward: the hips drive, the chest and the free arm follow, the head counters last so her gaze stays level.
FORWARD_BEAT = (("Hips", 2.8, 0.0, 0), ("Spine1", 3, 0.06, 0), ("Spine2", 4, 0.12, 0), ("Neck", -2, 0.18, 0), ("Head", -4, 0.24, 0),
                ("L_UpperArm", 7, 0.2, 0), ("L_Forearm", 7, 0.26, 0), ("L_Hand", 8, 0.32, 0), ("R_Hand", 6, 0.28, 0))


def strafe_beat(s):
    # the hips shift and roll into the travel side, the chest after them, the head counter-rolls, the free arm trails
    return (("Root", 2 * s, 0.0, 1), ("Hips", 3 * s, 0.0, 1),("Spine1", 2 * s, 0.06, 1), ("Spine2", 3 * s, 0.12, 1), ("Neck", -2 * s, 0.2, 1),
            ("Head", -3 * s, 0.26, 1), ("L_UpperArm", 6 * s, 0.35, 1), ("L_Forearm", 6, 0.42, 0), ("L_Hand", 7, 0.5, 0),
            ("R_Hand", 5 * s, 0.4, 1))


def turn_beat(s):
    # on the yaw axis, the head first, then the chest, the hips last; the free arm swings out behind the turn
    return (("Head", 5 * s, 0.0, 2), ("Neck", 3 * s, 0.05, 2), ("Spine2", 3 * s, 0.1, 2), ("Spine1", 2 * s, 0.15, 2),
            ("Hips", 3 * s, 0.2, 2), ("L_UpperArm", 4, 0.3, 0), ("L_Forearm", 5, 0.36, 0), ("L_Hand", 5, 0.42, 0),
            ("R_Hand", 4, 0.3, 0))


# backward: the weight sinks back into the hips on each beat and the arms reach forward against it
BACK_BEAT = (("Hips", -3, 0.0, 0), ("Spine1", -2, 0.06, 0), ("Spine2", -3, 0.12, 0), ("Neck", 2, 0.2, 0), ("Head", 3, 0.26, 0),
             ("L_UpperArm", -6, 0.08, 0), ("L_Forearm", -6, 0.14, 0), ("L_Hand", -6, 0.2, 0), ("R_Hand", -4, 0.12, 0))
# the guard: one slow breath a loop; the chest lifts first, the warding arm steadies against it
GUARD_BREATH = (("Spine2", -3, 0.0, 0), ("Spine1", -2, 0.04, 0), ("Hips", -2, 0.08, 0), ("Neck", 1.5, 0.1, 0), ("Head", 2, 0.14, 0),
                ("L_UpperArm", -3, 0.1, 0), ("L_Forearm", -3, 0.14, 0), ("L_Hand", -3, 0.18, 0), ("R_Hand", 2, 0.2, 0))


def beat_overlay(out, body, L, beats, amp, rows=FORWARD_BEAT):
    """Lay a loop's beat (`rows`) over its held pose; `beats` per loop keeps the seam closed, `amp` scales the rows. The
    staff arm's shoulder and elbow stay put: they drag P2's fused robe past wu_split_staff's cut."""
    beat = L / beats
    for b, a, ph, axis in rows:
        out[b] = T(*flutter(body.get(b, Z3), a * amp, beat, L, phase=ph, axis=axis, step=beat / 8))
    return out


def drift_forward(fast, sharp):
    L = 2.0 if fast else 3.0
    lean = 14 if fast else 6
    k = wrists(sharp)
    # The run leans into the travel from the root as well as the hips (orchestrator, 20 Dec: it read as Idle at fight
    # distance). The root turn tips her whole figure, so the lean costs the folded cloth nothing; the hips stay inside 15.
    # (2026-12-24) and so does the walk: from the fight camera it was her idle. She is blind: she drifts behind an open hand that feels for you.
    tip = (12 if sharp else 9) if fast else 7
    body = {
        "Hips": (lean, 0, 0), "Spine1": (2, 0, 0), "Spine2": (1, 0, 0),
        # the head stays level: she listens ahead, she does not look down (the neck and head counter the root's tip too)
        "Neck": (-0.4 * lean - 0.3 * tip, 0, 0), "Head": (-0.5 * lean - 0.5 * tip, 0, 0),
        # the hands lead, low and forward, palms turned to the travel
        "L_UpperArm": (-12, -6, 0) if fast else (-27, -8, 0), "L_Forearm": (-14 if fast else -4, 0, 0), "L_Hand": (8 * k, 0, 4) if fast else (-8 * k, 0, 4),
        "R_UpperArm": (-6 if fast else -4, 4, 0), "R_Forearm": (-8, 0, 0), "R_Hand": (4 * k, 0, 0),
    }
    out = held(body, L)
    period = L / 4  # cloth in the wind: four ripples a loop; faster travel plays the loop faster (gait rate)
    # the run streams: hem, sleeves and crown strings trail far behind her (P2 harder than P1)
    out.update(hem_trail((34 if sharp else 30) if fast else 19, 0, (7 if sharp else 6) if fast else 4, period, L))
    out.update(sleeves(22 if fast else 16, 6 if fast else 4, period, L))  # 22 + 6 + the lag stays under 45
    out.update(crown((32 if sharp else 30) if fast else 20, 7 if fast else 5, period, L))
    out["Collar"] = T(*flutter((4, 0, 0), 1.5, period, L))
    # the chest pitches with the float, once a loop, the head countering it so her gaze stays level (critique, 11 Dec: the
    # loop read as a held pose at fight distance)
    if not fast:
        beat_overlay(out, body, L, 2, 0.9)
        w, ts = 2 * math.pi / L, [i * L / 16 for i in range(17)]
        out["Root"] = T(*[(round(t, 4), tip + 2 * math.sin(2 * w * t), 4 * math.sin(w * t), 0, "io") for t in ts])
        return out, T(*[(round(t, 4), 0.03 * math.sin(w * t), -0.02 * math.sin(2 * w * t), 0.02 * (1 - math.cos(2 * w * t)), "io") for t in ts]), L
    # The run gets a drive beat the eye can find, twice a loop (round 2 still read as one held lean, 11 Dec), and her float
    # rises and surges on each drive; the root's tip pulses with the drive.
    beat = L / 2
    body["Hips"] = (12, 0, 0)  # 12 +- 2.8 stays inside the hips' 15 degree limit
    beat_overlay(out, body, L, 2, 1.0)
    out["Root"] = T(*flutter((tip, 0, 0), 2.5, beat, L, phase=0.0, step=beat / 8))
    w = 2 * math.pi / beat
    root = T(*[(round(i * beat / 8, 4), 0, -0.03 * math.sin(w * i * beat / 8), 0.04 * (1 - math.cos(w * i * beat / 8)), "io")
               for i in range(17)])
    return out, root, L


def drift_side(left, sharp):
    L = 3.0
    s = 1 if left else -1
    k = wrists(sharp)
    body = {
        # The whole body banks into the travel side from the Root bone, rigid, so the back cloth never reaches its flap point
        # (round 5, 18 Dec: the orchestrator saw almost no lean in 1.3 s; the spine-only bank was capped at 5/6/7 by that cloth).
        # The hips and chest add a little on top; the neck and head counter-roll so her head stays level (world roll ~0).
        "Root": (0, 12 * s, 0),
        "Hips": (2, 3 * s, 2 * s), "Spine1": (0, 3 * s, 2 * s), "Spine2": (0, 4 * s, 4 * s),
        "Neck": (0, -10 * s, 5 * s), "Head": (0, -12 * s, 12 * s),  # level, turned to where she is going
        ("L_UpperArm" if left else "R_UpperArm"): (-6, -12 * s, 0),  # the leading hand reaches out a little to the side
        ("L_Forearm" if left else "R_Forearm"): (-10, 0, 0),
        ("L_Hand" if left else "R_Hand"): (6 * k, 0, 6 * s * k),
        # the trailing arm drags back and out, away from the travel (the staff arm's shoulder never moves far)
        ("R_UpperArm" if left else "L_UpperArm"): (4, 5 * s, 0) if left else (8, 14 * s, 0),
    }
    if left:
        body["L_UpperArm"] = (-8, -20 * s, 0)  # the free arm leads a left drift, further out
    else:
        body["L_Forearm"] = (6, 0, 0)  # the trailing free forearm hangs back behind the elbow
    out = held(body, L)
    out.update(hem_trail(4, 24 * s, 3, L / 4, L))  # the hem trails away from the drift, past the bank
    out.update(sleeves(4, 3, L / 4, L))
    out.update(crown(6, 4, L / 4, L))
    for b in ("CrownString_%02d" % i for i in range(1, 6)):
        out[b] = [(t, (v[0], 10 * s, v[2]), e) for t, v, e in out[b]]
    return beat_overlay(out, body, L, 2, 1.0, strafe_beat(s)), bob(0.012, L), L


def drift_back(sharp):
    L = 3.0
    k = wrists(sharp)
    body = {
        # (2026-12-24) the lean is the root's (the walk's note above), and the free sleeve veils the mask; the head turns an ear to the sound
        "Root": (-8, 0, 0), "Hips": (-4, 0, 0), "Spine1": (-1, 0, 0), "Spine2": (0, 0, 3), "Neck": (4, 0, 5), "Head": (6, 0, 12),
        "L_UpperArm": (-26, 4, 0), "L_Forearm": (-28, 0, 0), "L_Hand": (-6 * k, 0, 4),
        "R_UpperArm": (-6, 3, 0), "R_Forearm": (-10, 0, 0), "R_Hand": (-4 * k, 0, 0),
    }
    out = held(body, L)
    out.update(hem_trail(-18, 0, 4, L / 4, L))  # the hem swings ahead of her
    out.update(sleeves(-13, 4, L / 4, L))
    out.update(crown(-10, 4, L / 4, L))
    return beat_overlay(out, body, L, 2, 1.0, BACK_BEAT), bob(0.03, L), L


def turn_in_place(left, sharp):
    # The head leads the turn, the shoulders follow, the hips last; the hem swings out from the turn and lags its yaw
    # (YAW_GAIN). The server yaws her root at the clip's rate (Rules.TurnRate); this holds the lead through it.
    L = 2.4
    s = 1 if left else -1
    k = wrists(sharp)
    # (2026-12-24) the whole figure banks and leads into the turn from the root, and the free arm sweeps out ahead of a left turn or trails a right one
    body = {"Root": (0, 6 * s, 9 * s), "Head": (0, -4 * s, 18 * s), "Neck": (0, -2 * s, 8 * s), "Spine2": (0, 0, 6 * s), "Spine1": (0, 0, 3 * s), "Hips": (0, 0, 0),
            "L_UpperArm": (-14, -24, 0) if left else (8, -20, 0), "L_Forearm": (-6, 0, 0), "L_Hand": (4 * k, 0, 6 * s * k),
            "R_Hand": (0, 0, 0) if left else (4 * k, 0, 6 * s * k)}
    out = {b: T((0, *v), (0.6, v[0], v[1], v[2] * 1.1), (1.2, *v), (1.8, v[0], v[1], v[2] * 1.1), (L, *v)) for b, v in body.items()}
    for side, w in HEM:
        for i, d in enumerate((1.0, 0.55, 0.4), start=1):
            out["%s%d" % (side, i)] = T((0, 0, -15 * s * d, -9 * s * d), (0.6, 0, -18 * s * d, -11 * s * d), (L, 0, -15 * s * d, -9 * s * d))
    return beat_overlay(out, body, L, 2, 1.0, turn_beat(s)), bob(0.02, L), L


def guard(sharp):
    # A ward: the left palm raised toward the sound, the right hand drawn back to the staff; she leans back a little.
    L = 2.0
    k = wrists(sharp)
    # (2026-12-24) side-on: her whole figure turns the warding shoulder to you from the root and leans off it, the palm further out, the mask still on you
    body = {"Root": (-5, 0, -20), "Hips": (-3, 0, 0), "Spine1": (-1, 0, 0), "Spine2": (0, 0, 1), "Neck": (2, 0, 6), "Head": (4, 0, 13),
            "L_Clavicle": (0, -4, 0), "L_UpperArm": (-31, -14, 0), "L_Forearm": (-12, 0, 0), "L_Hand": (-16 * k, 0, 0),
            "R_UpperArm": (-4, 6, 0), "R_Forearm": (-10, 0, 0), "R_Hand": (14, -6, 0)}  # the wrist keeps the staff upright
    out = {b: T((0, *v), (L / 2, v[0] * 1.04, v[1], v[2]), (L, *v)) for b, v in body.items()}
    out.update(hem_trail(-3, 0, 1.5, L / 2, L))
    return beat_overlay(out, body, L, 1, 1.0, GUARD_BREATH), bob(0.008, L), L


def guard_hit(sharp):
    # A recoil, not a flinch (orchestrator, 20 Dec: the old one read as GuardLoop): the blow lands on the ward at 0.05, her
    # whole float rocks back from the root and is shoved back, the staff jolts back in her hand, the warding arm is driven
    # in; she rocks forward past the guard (0.26) and recovers into the loop by 0.4. Phase two takes it harder.
    # 24 Dec: twice the rock and the shove, held to 0.13: at 0.05 and gone it still read as her guard from the fight camera.
    k = wrists(sharp)
    h = 1.35 if sharp else 1.0
    g, _, _ = guard(sharp)
    base = {b: tr[0][1] for b, tr in g.items() if not b.startswith("Robe")}
    add = {"Root": (-16 * h, 0, 7 * h), "Hips": (-3, 0, 0), "Spine1": (-2, 0, 0), "Spine2": (-4, 0, 0), "Neck": (-4, 0, 0),
           "Head": (-8 * h, 0, 0), "L_UpperArm": (10, 0, 0), "L_Forearm": (14 * h, 0, 0),
           "L_Hand": (-8 * k, 0, 0),  # 8: the breath already bends the wrist (P2 peaked 36 at 10, limit 35)
           "R_Forearm": (10, 0, 0), "R_Hand": (-10 * k, 0, 0),
           "Staff": (-10 * h, 0, 0)}  # the jolt in her grip; 13.5 at most, inside the staff's 15 off her hand
    out = {}
    for b in set(base) | set(add):
        v = base.get(b, Z3)
        a = add.get(b, Z3)
        hit = tuple(x + y for x, y in zip(v, a))
        back = tuple(x - 0.3 * y for x, y in zip(v, a))  # the rock forward past the guard
        out[b] = T((0, *v), (0.05, *hit, "o"), (0.13, *[x + 0.9 * y for x, y in zip(v, a)], "io"), (0.26, *back, "io"), (0.4, *v, "io"))
    for side, w in HEM:  # the hem is left behind as she rocks back: it flares forward, then swings through
        for i, d in enumerate((1.0, 0.55, 0.4), start=1):
            out["%s%d" % (side, i)] = T((0, 0, 0, 0), (0.1, -24 * h * w * d, 0, 0, "o"), (0.29, 9 * h * w * d, 0, 0, "io"),
                                        (0.4, 0, 0, 0, "io"))
    return out, T((0, 0, 0, 0), (0.05, 0, 0.12 * h, 0.02, "o"), (0.13, 0, 0.11 * h, 0.015, "io"), (0.26, 0, -0.02, 0, "io"), (0.4, 0, 0, 0, "io")), 0.4


def first(tracks):
    return {b: tr[0][1] for b, tr in tracks.items()}


def takeoff(sharp, idle0):
    # Anticipation, then a chest-led lift: she sinks a little and the hands draw in (0-0.2), then the chest leads her up and
    # forward into the drift (0.2-0.55); it ends on the drift's first pose, which the gait layer crossfades into.
    fwd, _, _ = drift_forward(False, sharp)
    end = first(fwd)
    out = {}
    # amplitudes raised 11 Dec (agy and Codex: no readable crouch or lift at fight distance)
    # deeper again 12 Dec (agy: a weak rise, little commitment): she curls lower and draws the free hand in hard
    sink = {"Hips": (-9, 0, 0), "Spine1": (-8, 0, 0), "Spine2": (-11, 0, 0), "Neck": (5, 0, 0), "Head": (9, 0, 0),
            "L_UpperArm": (-8, -4, 0), "L_Forearm": (-38, 0, 0), "R_Forearm": (-20, 0, 0)}
    r = idle0.get("R_Hand", Z3)
    sink["R_Hand"] = (r[0] + 20, r[1], r[2])  # the wrist counters the forearm: the staff stays upright
    lead = {"Spine2": (17, 0, 0), "Spine1": (11, 0, 0), "Hips": (9, 0, 0),  # the chest leads; the hips follow
            "L_UpperArm": (-24, -10, 0), "L_Forearm": (-8, 0, 0)}  # the free arm sweeps up and forward with the lift
    for b in set(end) | set(sink) | set(idle0):
        a = idle0.get(b, Z3)
        keys = [(0, *a), (0.2, *sink.get(b, a), "io")]
        if b in lead:
            keys.append((0.36, *lead[b], "i"))
        keys.append((0.55, *end.get(b, Z3), "o"))
        out[b] = T(*keys)
    for side, w in HEM:  # the hem hangs as she rises, then trails
        out[side + "1"] = T((0, 0, 0, 0), (0.2, 4 * w, 0, 0, "io"), (0.36, -9 * w, 0, 0, "i"), (0.55, *end.get(side + "1", Z3), "o"))
    return out, T((0, 0, 0, 0), (0.2, 0, 0, -0.12, "io"), (0.4, 0, -0.04, 0.1, "i"), (0.55, 0, 0, 0, "o")), 0.55


def land(sharp, idle0):
    # She sets down from the drift (orchestrator, 20 Dec: the old one showed nothing at fight distance): the float gives
    # under her and she sinks (0-0.2), the hem billows up and out round her as the air under it is pushed out, she rises
    # back to her hover (0.42) and the hem settles in two smaller swings. Her momentum tips her forward from the root.
    h = 1.3 if sharp else 1.0
    fwd, _, _ = drift_forward(False, sharp)
    start = first(fwd)
    over = {"Root": (6 * h, 0, 0), "Hips": (8, 0, 0), "Spine1": (3, 0, 0), "Spine2": (2, 0, 0), "Neck": (-4, 0, 0), "Head": (-6, 0, 0)}
    back = {"Root": (-2 * h, 0, 0), "Hips": (-2, 0, 0), "Spine1": (-1, 0, 0), "Spine2": (-1, 0, 0), "Neck": (1, 0, 0), "Head": (2, 0, 0)}
    out = {}
    for b in set(start) | set(idle0) | set(over):
        a, z = start.get(b, Z3), idle0.get(b, Z3)
        out[b] = T((0, *a), (0.2, *over.get(b, a), "o"), (0.45, *back.get(b, z), "io"), (0.9, *z, "io"))
    flare = {"RobeFront": (-26, 0), "RobeBack": (22, 0), "RobeLeft": (0, -24), "RobeRight": (0, 24)}  # each panel outward
    for side, (x, y) in flare.items():
        for i, d in enumerate((1.0, 0.55, 0.4), start=1):
            b = "%s%d" % (side, i)
            a = start.get(b, Z3)
            f = (x * h * d, y * h * d, 0)
            out[b] = T((0, *a), (0.1, *[0.2 * c for c in f], "i"), (0.26, *f, "o"), (0.48, *[-0.35 * c for c in f], "io"),
                       (0.7, *[0.15 * c for c in f], "io"), (0.9, *idle0.get(b, Z3), "io"))
    for b, y in (("L_Sleeve1", -14), ("L_Sleeve2", -8), ("R_Sleeve1", 14), ("R_Sleeve2", 8)):  # the sleeves lift out with it
        out[b] = T((0, 0, 0, 0), (0.26, 0, y * h, 0, "o"), (0.5, 0, -0.3 * y * h, 0, "io"), (0.9, 0, 0, 0, "io"))
    root = T((0, 0, 0, 0), (0.2, 0, -0.015, -0.07 * h, "i"), (0.42, 0, 0.004, 0.012, "o"), (0.62, 0, 0, -0.006, "io"),
             (0.9, 0, 0, 0, "io"))
    return out, root, 0.9


# ------------------------------------------------------------------------------------------------ teleport (10 Dec)
# The blink (BossTactics, the cornered oracle): a gather, a clean vanish on a marked frame, and an arrival that carries her
# momentum and settles. The server holds her for the gather and moves her at the vanish mark; the arrive clip starts on the
# arrive cue. She blinks away from the sound she flees and keeps facing it, so she arrives travelling backward.
GATHER_VANISH = 0.5


def teleport_gather(sharp, idle0):
    k = wrists(sharp)
    V = GATHER_VANISH
    # the hands lead: they draw in to her chest (0-0.2), then open up and out, palms outward, as if parting a curtain
    # the free hand draws to her chest and opens out to the side at shoulder height, never up across her face (agy, 11 Dec:
    # it crossed her face and crown); poses solved for hand position (chest, then beside her at shoulder height)
    draw = {"L_Clavicle": (20, 12, 0), "L_UpperArm": (3, 15, -1), "L_Forearm": (-2, -3, -38), "L_Hand": (-10 * k, 0, 8 * k),
            "R_UpperArm": (-8, 2, 0), "R_Forearm": (-14, 0, 0), "R_Hand": (22, -2, -6 * k),  # the wrist keeps the staff upright
            # she curls in over the drawn hands (deeper 11 Dec: the gather read as a still pose)
            "Spine2": (9, 0, 0), "Spine1": (5, 0, 0), "Neck": (5, 0, 0), "Head": (10, 0, 0), "Hips": (4, 0, 0)}
    open_ = {"L_Clavicle": (0, 0, 0), "L_UpperArm": (0, 1, 17), "L_Forearm": (8, 38, -4), "L_Hand": (12 * k, 0, -10 * k),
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
              "L_UpperArm": (0, 1, 17), "L_Forearm": (8, 38, -4), "L_Hand": (10 * k, 0, -8 * k),  # the gather's open hand
              "R_UpperArm": (-12, 16, 0), "R_Forearm": (-8, 0, 0), "R_Hand": (20, -12 if sharp else -16, 6)}  # the wrist keeps the staff upright; P2 at 6 * 1.4 and -16 swung the staff foot through its robe (split_staff, 20 Dec)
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


# Round 5 (18 Dec): only P1 HitLightFront read at fight distance (orchestrator). The spine's roll stops at the back cloth's
# flap point, so the sideways and rear throws add a rigid tip of the whole body from the Root bone and a longer shove, and the
# head turns away from a side blow. P1 Front is kept exactly as it was. In P2 the orbs and the wide dress hide the torso, so
# what shows moves more: the head, the free arm and shoulder, and the halo, which whips late.
ROOT_TIP = {"Front": (-6, 0, 0), "Back": (10, 0, 0), "Left": (0, -9, 0), "Right": (0, 9, 0)}
SHOVE_GAIN = {"Front": 1.0, "Back": 1.5, "Left": 1.3, "Right": 1.3}


def hit_light(side, sharp, idle0):
    shove, (px, py), (hx, hy) = HIT_DIR[side]
    k = wrists(sharp)
    jolt = {"Hips": (13 * px, 10 * py, 0), "Spine1": (8 * px, 5 * py, 0), "Spine2": (14 * px, 8 * py, 0),  # pitch harder 12 Dec; the
            "Neck": (9 * px, 5 * py, 0), "Head": (21 * px, 10 * py, 0),  # roll stays as it was, already at the back cloth's flap point
            # the hands fly out from the blow, wrists last; the free hand goes out and back at shoulder height, never up across
            # her face (agy, 11 Dec)
            "L_UpperArm": (3, 1, 15) if side != "Back" else (8, -10, 0), "R_UpperArm": (-10 if side != "Back" else 5, 8, 0),
            "L_Forearm": (2, 38, -4) if side != "Back" else (12, 0, 0),  # from behind, the elbow opens as the arm flies forward
            "L_Hand": (14 * k, 0, 0), "R_Hand": (8 * k, 0, 0)}
    if side != "Front" or sharp:
        jolt["Root"] = ROOT_TIP[side]
        shove = tuple(x * SHOVE_GAIN[side] for x in shove)
        if py:  # a side blow turns the head and chest away from it
            jolt["Head"] = (0, 10 * py, 18 * py)
            jolt["Neck"] = (0, 5 * py, 8 * py)
            jolt["Spine2"] = (0, 8 * py, 6 * py)
    if sharp and side == "Right":  # the staff forearm is fused to P2's Collar: swung out while the Collar lags the tip, it stretched 27 triangles (wu_split_staff --check)
        jolt["R_UpperArm"] = (-10, 0, 0)
    if sharp:
        hg = 1.3  # the head snaps further; Head stays under its 30 degree limit
        jolt["Head"] = tuple(round(v * hg, 2) for v in jolt["Head"])
        jolt["L_UpperArm"] = tuple(round(v * 1.4, 2) for v in jolt["L_UpperArm"])
        jolt["L_Clavicle"] = (0, -9, 0)  # the free shoulder hunches up with the flinch (a negative Y raises the left side)
    out = {}
    for b in set(jolt) | set(idle0):
        z = idle0.get(b, Z3)
        j = tuple(z[i] + jolt.get(b, Z3)[i] for i in range(3))
        out[b] = T((0, *z), (0.07, *j, "o"), (0.13, *[z[i] + 0.88 * (j[i] - z[i]) for i in range(3)], "io"),  # held a beat
                   (0.24, *[z[i] + 0.3 * (j[i] - z[i]) for i in range(3)], "io"), (0.4, *z, "io"))
    for hs, w in HEM:
        for i, d in enumerate((1.0, 0.55, 0.4), start=1):
            b = "%s%d" % (hs, i)
            out[b] = T((0, 0, 0, 0), (0.1, 15 * hx * w * d, 15 * hy * d, 0, "o"), (0.26, -5 * hx * w * d, -5 * hy * d, 0, "io"), (0.4, 0, 0, 0, "io"))
    if sharp:  # the halo hangs back as the body is thrown, then whips past and settles
        out["HaloRoot"] = T((0, 0, 0, 0), (0.07, -8 * px, -8 * py, 0, "o"), (0.2, 10 * px, 10 * py, 0, "io"), (0.4, 0, 0, 0, "io"))
    root = T((0, 0, 0, 0), (0.07, *[x * 1.4 for x in shove], "o"), (0.13, *[x * 1.3 for x in shove], "io"), (0.24, *[x * 0.4 for x in shove], "io"), (0.4, 0, 0, 0, "io"))
    return out, root, 0.4


def posture_break(sharp, idle0):
    # A stagger with the guard broken open (orchestrator, 20 Dec: the old head bow read the same as Death and the
    # deathblow). The blow throws her back from the root (0-0.1): the staff arm flies out wide, the free arm is flung open,
    # the head snaps back. She hangs off balance, rocking (0.1-0.55: the riposte window's look), then hauls herself upright
    # and closes her guard (0.55-1.0). DeathblowVictim stays the held-open sink. Phase two is thrown harder.
    k = wrists(sharp)
    h = 1.3 if sharp else 1.0
    throw = {"Root": (-11 * h, 4 * h, 0), "Hips": (-5, 0, 0), "Spine1": (-4, 0, 0), "Spine2": (-7, 0, 0), "Neck": (-6, 0, 0),
             "Head": (-12 * h, 0, 3),
             "R_Clavicle": (0, 12 * h, 8), "R_UpperArm": (-10, 26 * h, 0), "R_Forearm": (-8, 0, 0), "R_Hand": (6 * k, 0, 0),
             "L_Clavicle": (0, -10, 0), "L_UpperArm": (-14, -26 * h, 0), "L_Forearm": (-10, 0, 0), "L_Hand": (-12 * k, 0, 0)}
    rock = {b: (tuple(0.75 * c for c in v) if b != "Root" else (-7 * h, -3 * h, 0)) for b, v in throw.items()}
    out = {}
    for b in set(throw) | set(idle0):
        z = idle0.get(b, Z3)
        tv, rv = throw.get(b, z), rock.get(b, z)
        out[b] = T((0, *z), (0.1, *tv, "o"), (0.3, *rv, "io"), (0.48, *[0.9 * c for c in tv], "io"), (0.58, *[0.9 * c for c in tv]),
                   (1.0, *z, "io"))
    for hs, w in HEM:  # left behind as the root is thrown back: the hem flares forward, swings back, settles
        for i, d in enumerate((1.0, 0.55, 0.4), start=1):
            out["%s%d" % (hs, i)] = T((0, 0, 0, 0), (0.12, -16 * h * w * d, 0, 0, "o"), (0.4, 6 * w * d, 0, 0, "io"),
                                      (0.75, -3 * w * d, 0, 0, "io"), (1.0, 0, 0, 0, "io"))
    root = T((0, 0, 0, 0), (0.1, 0, 0.07 * h, 0.02, "o"), (0.3, 0, 0.05 * h, -0.01, "io"), (0.58, 0, 0.05 * h, 0, "io"),
             (1.0, 0, 0, 0, "io"))
    return out, root, 1.0


def deathblow_victim(sharp, idle0):
    # The deathblow lands at 0.3. It lifts her: the whole figure is thrown back off the root, the free arm flung wide, the
    # crown snapped up (0.3-0.42). She hangs there (to 0.7), then the float gives and she sinks onto her hem, tipped
    # forward off the root, and catches herself on the staff (1.35); the free hand comes in over the wound and the head
    # falls last. She holds there for whatever follows (her change of form or her death). 24 Dec: the old one only bowed
    # her head, and could not be told from standing at the fight camera. Phase two is thrown harder.
    k = wrists(sharp)
    h = 1.2 if sharp else 1.0
    jolt = {"Root": (-13 * h, 0, 5), "Hips": (-6, 0, 0), "Spine1": (-4, 0, 0), "Spine2": (-7, 0, 0), "Neck": (-6, 0, 0), "Head": (-14 * h, 0, 4),
            "L_Clavicle": (0, -10, 0), "L_UpperArm": (-16, -28, 0), "L_Forearm": (-10, 0, 0), "L_Hand": (14 * k, 0, 0),
            "R_UpperArm": (-10, 14, 0), "R_Hand": (10, 0, 0)}
    fold = {"Root": (15 * h, -5, 6), "Hips": (2, -4, 0), "Spine1": (2, -4, 0), "Spine2": (2.5, -5, 0), "Neck": (12, 0, 0), "Head": (20, 0, 5),
            "L_UpperArm": (-20, 10, 0), "L_Forearm": (-34, 0, 0), "L_Hand": (-8 * k, 0, 0),
            "R_UpperArm": (-6, 0, 0), "R_Forearm": (-6, 0, 0), "R_Hand": (-24, 6, 0)}  # the wrist counters her fold: the staff stays upright under her
    lands = {"Root": 1.3, "Hips": 1.3, "Spine1": 1.36, "Spine2": 1.42, "Neck": 1.55, "Head": 1.72}  # overlap: the head last
    out = {}
    for b in set(jolt) | set(fold) | set(idle0):
        z = idle0.get(b, Z3)
        jv, fv = jolt.get(b, z), fold.get(b, z)
        t = lands.get(b, 1.5)
        out[b] = T((0, *z), (0.26, *z), (0.38, *jv, "o"), (0.7, *[0.85 * c for c in jv], "io"), (t, *[1.06 * c for c in fv], "io"),
                   (t + 0.25, *fv, "io"), (2.2, *fv))
    for hs, w in HEM:
        for i, d in enumerate((1.0, 0.55, 0.4), start=1):
            # left behind as she is thrown back: the hem flares forward, trails up as she sinks, then pools under her
            out["%s%d" % (hs, i)] = T((0, 0, 0, 0), (0.26, 0, 0, 0), (0.42, -18 * h * w * d, 0, 0, "o"), (0.8, 8 * w * d, 0, 0, "io"),
                                      (1.35, -16 * w * d, 0, 0, "io"), (1.7, -11 * w * d, 0, 0, "io"), (2.2, -11 * w * d, 0, 0))
    for i in range(1, 6):
        out["CrownString_%02d" % i] = T((0, 0, 0, 0), (0.26, 0, 0, 0), (0.42, 16, 0, 0, "o"), (0.75, -8, 0, 0, "io"), (1.6, 12, 0, 0, "io"),
                                        (2.2, 8, 0, 0, "io"))
    root = T((0, 0, 0, 0), (0.26, 0, 0, 0), (0.38, 0, 0.08 * h, 0.05, "o"), (0.7, 0, 0.07 * h, 0.03, "io"), (1.3, 0, 0.02, -0.112, "i"),
             (1.42, 0, 0.02, -0.095, "o"), (1.56, 0, 0.02, -0.112, "i"), (2.2, 0, 0.02, -0.112))
    return out, root, 2.2


# Death D (orchestrator, 20 Dec): she floats, so dying is the lift failing. The hit (anticipation), then the float gives and
# she drops onto her hem (fall, a small bounce, a settle), the robe collapses and pools round her, and the staff, no longer
# held, topples out of her hand to the stone at her right. The fold limits of Death C still hold for the spine (below);
# the slump beyond them is the Root's own tip, which turns her whole figure and folds no cloth.
# DEATH_LEAN is the deepest torso lean whose back cloth stays whole, from the fold-limit sweep (11 Dec, rig renders at
# close range): forward pitch shards the upper-back cloth from about 4/4.5/5.5 (Hips/Spine1/Spine2), clean at 2/2.25/2.75;
# the roll toward her staff side stays clean to -6/-7/-8 and flaps from -9/-10.5/-12. Keys sit at 0.9 of those so the
# 2.2 s give (x1.12) stays inside. The neck and head carry the rest of the slump.
DEATH_FOLD = 0.9
DEATH_LEAN = {"Hips": (2, -6, 0), "Spine1": (2.25, -7, 0), "Spine2": (2.75, -8, 0)}
# The stone under her, rig units: her lowest hem point at rest (-0.95) less her hover (0.112, the skinned check of 11 Dec).
# shortcut: from the rest dump and the 11 Dec hover, not measured in Play; recheck against Studio's floor in her next take.
STONE = -1.06
# The staff's foot (its lowest vertex at rest), from the rest dumps (p1_rest.npz, w5b final.npz), Blender axes.
STAFF_FOOT = {1: (-0.255, -0.104, -0.821), 2: (-0.282, -0.207, -0.828)}
# Released at `at`, its foot meets the stone by `land`; it falls about `axis` (world), to her right and a little toward
# the camera, so it reads in her silhouette.
DEATH_DROP = {"bone": "Staff", "at": 1.0, "land": 1.12, "axis": (0.35, -1.0, 0.0)}
DEATH_STAFF_DOWN = 78  # degrees of fall that lay the shaft on the stone (tuned on the bake: shaft within 6 deg of level)


def death_staff_fall(sharp):
    # it tips slowly, then falls fast (gravity: ease in), strikes, kicks up once and lies still
    a, t1 = DEATH_STAFF_DOWN, (1.48 if sharp else 1.58)
    return T((1.0, 0, 0, 0), (1.1, 4, 0, 0, "i"), (t1, a, 0, 0, "i"), (t1 + 0.1, a - 6, 0, 0, "o"), (t1 + 0.2, a, 0, 0, "i"),
             (3.0, a, 0, 0))


def death(sharp, idle0):
    # 0-0.12 the hit: the body recoils and the head snaps back. 0.3-0.62 the lift fails: she drops the 0.112 of her hover
    # onto her hem, bounces once (0.72) and settles (0.86); the hem pools out round her. 1.0 the staff hand lets go and the
    # staff topples to the stone; with nothing to lean on she slumps further toward it from the root, the head last.
    k = wrists(sharp)
    h = 1.25 if sharp else 1.0
    drop0, drop1 = (0.26, 0.52) if sharp else (0.3, 0.62)
    recoil = {"Hips": (-4, 0, 0), "Spine1": (-4, 0, 0), "Spine2": (-5, 0, 0), "Neck": (-6, 0, 0), "Head": (-12 * h, 0, 0)}
    lean = {b: tuple(DEATH_FOLD * x for x in v) for b, v in DEATH_LEAN.items()}
    lean.update({"Neck": (12, -4, 0), "Head": (22, -12, -6)})
    start = {"Hips": 0.4, "Spine1": 0.48, "Spine2": 0.56, "Neck": 0.7, "Head": 0.95}  # overlap: hips, spine, then the head
    land = {"Hips": 1.15, "Spine1": 1.25, "Spine2": 1.35, "Neck": 1.55, "Head": 1.75}
    # Only the wrists fall: the arm-drop sweep (11 Dec, close back renders) found any shoulder or elbow drop drags the
    # back-left robe; the wrist alone stays clean in both phases.
    arm = {"L_Hand": (23 * k, 0, 0)}
    tot = [sum(lean[b][i] for b in DEATH_LEAN) for i in range(2)]
    hold = (-0.66 * tot[0], -0.66 * tot[1], 0)  # the staff wrist counters her lean while she still holds it upright
    out = {}
    for b in set(recoil) | set(arm) | set(idle0) | {"R_Hand", "Root"}:
        z = idle0.get(b, Z3)
        if b in arm:  # the free hand gives a little with the body, holds, then goes slack after the head lands
            a = arm[b]
            out[b] = T((0, *z), (0.35, *z), (1.0, *[0.35 * x for x in a], "io"), (1.95, *[0.35 * x for x in a]),
                       (2.2, *[1.05 * x for x in a], "i"), (2.4, *[0.97 * x for x in a], "o"), (2.6, *a, "io"), (3.0, *a))
        elif b == "R_Hand":  # holds the staff upright through the drop, lets go at 1.0, then hangs slack
            out[b] = T((0, *z), (0.4, *z), (0.95, *hold, "io"), (1.05, *hold), (1.45, 24 * k, -6, 0, "io"), (3.0, 24 * k, -6, 0))
        elif b == "Root":  # the slump past the spine's fold limits: her whole figure tips toward the fallen staff
            out[b] = T((0, 0, 0, 0), (drop1, 0, 0, 0), (1.3, 3 * h, -4 * h, 0, "io"), (1.9, 6 * h, -9 * h, 0, "io"),
                       (2.35, 7 * h, -10 * h, 0, "io"), (3.0, 7 * h, -10 * h, 0))
        elif b in recoil:
            r, l = recoil[b], lean[b]
            give = tuple(1.12 * x for x in l)
            out[b] = T((0, *z), (0.12, *r, "o"), (start[b], *z, "io"), (land[b], *l, "i"),
                       (land[b] + 0.2, *[0.93 * x for x in l], "o"), (land[b] + 0.4, *l, "io"),
                       (2.1, *l), (2.35, *give, "io"), (3.0, *give))
        else:
            out[b] = T((0, *z), (3.0, *z))
    # the robe collapses: as she lands on it every panel spreads out over the stone and stays pooled
    for side, (x, y) in {"RobeFront": (-24, 0), "RobeBack": (16, 0), "RobeLeft": (0, -22), "RobeRight": (0, 22)}.items():
        for i, d in enumerate((1.0, 0.55, 0.4), start=1):
            f = (x * h * d, y * h * d, 0)
            out["%s%d" % (side, i)] = T((0, 0, 0, 0), (drop0 + 0.1, 0, 0, 0), (drop1 + 0.12, *f, "o"),
                                        (drop1 + 0.35, *[0.7 * c for c in f], "io"), (3.0, *[0.75 * c for c in f], "io"))
    for i in range(1, 6):  # the crown strings follow the head last, toward the staff side
        out["CrownString_%02d" % i] = T((0, 0, 0, 0), (0.12, -6, 0, 0, "o"), (1.0, 0, 0, 0, "io"), (1.95, 8, -6, 0, "io"),
                                        (2.45, 10, -8, 0, "io"), (3.0, 9, -7, 0))
    root = T((0, 0, 0, 0), (0.12, 0, 0.01, 0.01, "o"), (drop0, 0, 0, 0.008, "io"), (drop1, 0, -0.02, -0.112, "i"),
             (drop1 + 0.1, 0, -0.02, -0.094, "o"), (drop1 + 0.24, 0, -0.02, -0.112, "i"), (3.0, 0, -0.02, -0.112))
    return out, root, 3.0


def clip_specs(phase=1):
    idle = idle_tracks()
    idle0 = {b: k[0][1] for b, k in idle.items()}
    broken = broken_idle_tracks()
    broken0 = {b: k[0][1] for b, k in broken.items()}
    vow, vow_root = transform_tracks(idle0, broken0)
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
    travel["Death"]["drop"] = dict(DEATH_DROP, foot=STAFF_FOOT[phase], fall=death_staff_fall(sharp))
    return dict(travel, **{
        "Idle": {"length": 4.0, "loop": True, "priority": "Idle", "contacts": [], "tracks": idle},
        "Strike": {"length": 1.2, "loop": False, "priority": "Action", "contacts": [0.5], "tracks": strike_tracks()},
        "SoulSpears": {"length": 2.3, "loop": False, "priority": "Action", "contacts": [1.25], "tracks": spears_tracks()},
        "StarlessSingularity": {"length": 3.0, "loop": False, "priority": "Action", "contacts": [1.8], "tracks": singularity_tracks()},
        "BloodflameRitual": {"length": 3.4, "loop": False, "priority": "Action", "contacts": [2.5], "tracks": ritual_tracks()},
        # One 2.8 s performance cut at the reveal, as Shen's is: BossAnimations.syncPhase plays <Look>_P1_Transform from the
        # transition's start until the server reveals the new form, then <Look>_P2_Transform from the reveal. Each phase
        # bakes the whole performance on its own rig, so the cloth's lag carries across the cut.
        # Vow Unmade, cut at Combat's reveal (REVEAL above). Ends on the broken idle's first pose.
        "Transform": {"length": PHASE_LENGTH, "loop": False, "priority": "Action", "contacts": [], "tracks": vow,
                      "root": vow_root, "cuts": {1: (0.0, REVEAL), 2: (REVEAL, PHASE_LENGTH)}},
        "IdleBroken": {"length": 4.0, "loop": True, "priority": "Idle", "contacts": [], "tracks": broken, "phases": [2],
                       "root": T((0, 0, 0, 0), (1.3, 0, 0, 0.01, "io"), (2.3, -0.01, 0, -0.05, "io"), (2.45, -0.04, 0, -0.13, "i"),
                                 (2.6, -0.02, 0, -0.09, "o"), (3.4, 0, 0, 0, "io"), (4.0, 0, 0, 0, "io"))},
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
    if spec.get("drop"):
        drop_prop(frames, spec, rig, length, loop)
    # Her root may move (the creator's joint rule: only the root, hips and held props translate). spec["root"] keys a world
    # offset in rig units (Blender axes, as the turns); the Root bone's Transform holds it in the bone's own rest axes.
    if spec.get("root"):
        r0 = rig["rel"]["Root"]
        for i, t in enumerate(times):
            w = sample(spec["root"], t, length, loop)
            frames[i]["root"] = r0.T @ w
    return frames


def axrot(axis, deg):
    """Rotation of `deg` degrees about a unit world axis (Rodrigues)."""
    x, y, z = axis
    k = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]])
    a = math.radians(deg)
    return np.eye(3) + math.sin(a) * k + (1 - math.cos(a)) * (k @ k)


def drop_prop(frames, spec, rig, length, loop):
    """A held prop that leaves her hand (the staff in Death; creator's rule: held props may move). From d["at"] its world
    turn is the turn it had at the release times a fall about d["axis"] (d["fall"] keys the degrees), and it pivots on its
    foot, which comes down to STONE by d["land"]. Its world offset rides in the frame's "pp" in the bone's rest axes, as the
    Root's float rides in "root"; its children keep their own turns and follow it."""
    d = spec["drop"]
    b = d["bone"]
    w0, g0, f0 = rest_world(rig, b), rig["head"][b], np.array(d["foot"], float)
    axis = np.array(d["axis"], float)
    axis /= np.linalg.norm(axis)
    pos = heads(frames, rig)
    kids = [c for c in rig["order"] if c != b and b in chain_of(rig, c)]
    D_r = F_r = None
    for i, f in enumerate(frames):
        if f["t"] < d["at"] - 1e-9:
            continue
        rw = sample(spec["root"], f["t"], length, loop) if spec.get("root") else np.zeros(3)
        if D_r is None:  # the release: its world turn and its foot as she lets go
            D_r = f["world"][b] @ w0.T
            F_r = rw + pos[i][b] + D_r @ (f0 - g0)
        D = axrot(axis, float(sample(d["fall"], f["t"], length, False)[0])) @ D_r
        u = min(1.0, max(0.0, (f["t"] - d["at"]) / (d["land"] - d["at"])))
        F = F_r + np.array([0.0, 0.0, (STONE - F_r[2]) * u * u * (3 - 2 * u)])
        off = F - rw - pos[i][b] - D @ (f0 - g0)
        r0 = f["world"][rig["parent"][b]] @ rig["rel"][b]
        f["world"][b] = D @ w0
        f["basis"][b] = r0.T @ f["world"][b]
        f.setdefault("pp", {})[b] = r0.T @ off
        for c in kids:  # parents first: each child keeps its own turn under the prop's new one
            f["world"][c] = f["world"][rig["parent"][c]] @ rig["rel"][c] @ f["basis"][c]


def chain_of(rig, b):
    out = []
    while b:
        b = rig["parent"][b]
        out.append(b)
    return out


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
            if b in fr.get("pp", {}):  # a dropped prop carries its own offset, in its rest axes under its parent
                pos[b] = pos[b] + fr["world"][p] @ rig["rel"][b] @ fr["pp"][b]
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
    moving += sorted({b for f in frames for b in f.get("pp", {})} - set(moving))
    if lifted and "Root" not in moving:
        moving.insert(0, "Root")
    data = {"name": name, "phase": phase, "length": spec["length"], "loop": spec["loop"], "priority": spec["priority"],
            "contacts": spec["contacts"], "fps": FPS, "bones": moving, "marks": spec.get("marks", {}),
            "frames": [dict({"t": f["t"], "q": {b: [round(float(x), 6) for x in quat(f["basis"][b])] for b in moving}},
                            **({"p": [round(float(x), 5) for x in f["root"]]} if lifted else {}),
                            **({"pp": {b: [round(float(x), 5) for x in v] for b, v in f["pp"].items()}} if f.get("pp") else {}))
                       for f in frames]}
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
