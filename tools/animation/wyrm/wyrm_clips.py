"""Skarn's (the Azure Wyrm's) authored clips, keyed on his 46 skin bones (pure Python and numpy; no Blender).

    python tools/animation/wyrm/wyrm_clips.py bake                 # every clip -> work/wyrm_anim/bake/<Clip>.json, with checks
    python tools/animation/wyrm/wyrm_clips.py bake --clips Hover,Glide

Rig: AsuraBoss_AzureWyrm_P1 (tools/blender/boss_import/rig_quadruped.py), rest frames dumped by tools/animation/wu/wu_rest.py
into data/rest.json. Its Studio template has Wu's layout: MeshPart "model" -> modelMotor6D -> RootPart -> Bone Root -> Hips ...
(Studio Edit read, 8 Dec 19:30). One Blender unit is 5.0 studs at scale 1 (Head to Tail9: 1.6975 units, 8.4878 studs).

How a pose is written (Blender axes: +X his left, -Y his front, +Z up):
- Each bone's turn (x, y, z degrees) is about the body's own axes as its parent carries them, so a wing's beat follows the
  chest when he pitches or banks. +X bows a forward-pointing bone down and lifts a back-pointing one (the tail); +Z turns to
  his left; on the left wing a negative Y lifts it, on the right a positive one. Wing bones spread (Z) before they beat (Y):
  at rest the wings lie swept back along his body, where a beat about the long axis barely shows.
  The bone's Roblox Bone.Transform is then rest^T . turn . rest (the glTF export keeps Blender's bone frames:
  work/wu_anim/axis_check.py).
- Only the Root bone translates (tools/test_animation_rigidity.py): the beat's heave, a crouch, a collapse.
- Planted paws: two-bone IK on the upper leg and the forearm or shin puts each paw head on its target and keeps the leg's
  bend plane, so a foot on the ground stays put while the body heaves, rears or sinks. The paw keeps its rest attitude.
  (The Titan's baker solves a biped the same way in world-frame turns; this rig needs body-frame wing turns and four legs.)

Motion reference: outputs/research/skarn-placidusax/STUDY.md section 8 (function and feel only, no likeness): rows 1-4 the
beat (2.4 s, sin(p - 0.45 sin p), humerus +50/-38 from level, tip +-30 a radian behind, folding on the upstroke), 5-6 the
heave (0.45 studs, 3.0 rad behind), 7-8 chest pitch and the neck holding aim, 9-10 the grounded threat V, 11 the wing sweep,
12 the landing flare, 13 the dive glide, 14 the launch downstroke, 15 the tail ripple aloft.

The 12 principles, as applied here: every attack winds the other way first and holds the read for at least 0.15 s before
the release, which lands on the server's contact (BossAttackCatalog windups); keys ease in and out, releases ease in;
the head, neck and tail trail the body (overlap) and the wing tip trails the humerus (follow-through); paws stay planted
on the ground (no slide or sink); arcs come from turning whole chains at once.
"""
import argparse
import json
import math
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[3]
HERE = Path(__file__).resolve().parent
FPS = 30
STUDS = 5.0  # studs per Blender unit at scale 1
OUT = ROOT / "work" / "wyrm_anim" / "bake"
TAU = 2 * math.pi


# ------------------------------------------------------------------------------------------------ math
def rot(axis, deg):
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    if axis == 0:
        return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
    if axis == 1:
        return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])


WING = {"L_Wing1", "L_Wing2", "L_Wing3", "Sec_L_Membrane", "R_Wing1", "R_Wing2", "R_Wing3", "Sec_R_Membrane"}


def E(b, v):
    """A bone's own turn: X, then Y, then Z; a wing spreads (Z) before it beats (Y)."""
    if b in WING:
        return rot(1, v[1]) @ rot(2, v[2]) @ rot(0, v[0])
    return rot(2, v[2]) @ rot(1, v[1]) @ rot(0, v[0])


def quat(m):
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


def qmat(q):
    w, x, y, z = q
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def mslerp(a, b, u):
    """Slerp between two rotation matrices."""
    if u <= 0:
        return a
    if u >= 1:
        return b
    qa, qb = quat(a), quat(b)
    d = float(np.dot(qa, qb))
    if d < 0:
        qb, d = -qb, -d
    if d > 0.9995:
        q = qa + (qb - qa) * u
    else:
        th = math.acos(d)
        q = (math.sin((1 - u) * th) * qa + math.sin(u * th) * qb) / math.sin(th)
    return qmat(q / np.linalg.norm(q))


def angle_of(m):
    return math.degrees(math.acos(max(-1.0, min(1.0, (np.trace(m) - 1) / 2))))


def unit(v):
    n = np.linalg.norm(v)
    return v / n if n > 1e-12 else v


def frame(a, n):
    a = unit(a)
    n = unit(n - np.dot(n, a) * a)
    return np.column_stack([a, n, np.cross(a, n)])


def smooth(x):
    x = min(1.0, max(0.0, x))
    return x * x * (3 - 2 * x)


def seg(t, t0, t1):
    return smooth((t - t0) / (t1 - t0)) if t1 > t0 else float(t >= t1)


def lerp(a, b, k):
    return a + (b - a) * k


EASE = {"l": lambda u: u, "io": lambda u: u * u * (3 - 2 * u), "i": lambda u: u * u, "o": lambda u: 1 - (1 - u) * (1 - u)}


def kv(t, keys):
    """Scalar track from (t, value[, ease into this key]) keys."""
    if t <= keys[0][0]:
        return keys[0][1]
    for k0, k1 in zip(keys, keys[1:]):
        if t <= k1[0]:
            u = 0.0 if k1[0] <= k0[0] else (t - k0[0]) / (k1[0] - k0[0])
            return k0[1] + (k1[1] - k0[1]) * EASE[k1[2] if len(k1) > 2 else "io"](u)
    return keys[-1][1]


# ------------------------------------------------------------------------------------------------ rig
def load_rig():
    data = json.loads((HERE / "data" / "rest.json").read_text())
    bones = data["bones"]
    rw = {}
    for b in bones:
        m = np.array(b["matrix_local"])[:3, :3]
        u, _, vt = np.linalg.svd(m)  # the dump rounds to 7 places: snap back to a proper rotation
        rw[b["name"]] = u @ vt
    return {"order": [b["name"] for b in bones], "parent": {b["name"]: b["parent"] for b in bones}, "rw": rw,
            "head": {b["name"]: np.array(b["matrix_local"])[:3, 3] for b in bones}}


RIG = load_rig()
HEAD = RIG["head"]
# paw -> (upper bone, lower bone): the two bones the IK turns
LEGS = {"L_ForePaw": ("L_UpperArm", "L_Forearm"), "R_ForePaw": ("R_UpperArm", "R_Forearm"),
        "L_HindPaw": ("L_Thigh", "L_Shin"), "R_HindPaw": ("R_Thigh", "R_Shin")}
PAWS = tuple(LEGS)
FORE, HIND = ("L_ForePaw", "R_ForePaw"), ("L_HindPaw", "R_HindPaw")
UPPER = {v[0]: k for k, v in LEGS.items()}
LOWER = {v[1]: k for k, v in LEGS.items()}
# Where each paw stands: on its rest ground height, drawn 70% of the way in under its shoulder or hip, at a chosen distance
# fore or aft. The sculpt's left foreleg is a third shorter than the right (0.173 against 0.272 units) and stands at 97%
# of its reach, so planting it on its rest spot leaves it no room to move; under the shoulder it has 0.08 units either way.
# The right forepaw keeps some of the sculpt's forward reach.
STANCE_DY = {"L_ForePaw": 0.0, "R_ForePaw": -0.16, "L_HindPaw": 0.02, "R_HindPaw": -0.01}
STANCE = {}
for _paw, (_a, _k) in LEGS.items():
    _s, _p = HEAD[_a], HEAD[_paw]
    STANCE[_paw] = np.array([_s[0] + 0.3 * (_p[0] - _s[0]), _s[1] + STANCE_DY[_paw], _p[2]])


# ------------------------------------------------------------------------------------------------ pose building
class Pose:
    def __init__(self):
        self.turn = {}  # bone -> [x, y, z]
        self.root = np.zeros(3)  # Root translation, Blender units, armature axes
        self.feet = {}  # paw -> (target armature-space point, weight 0..1)
        self.world = {}  # bone -> world turn laid over its FK result (the follow-through pass), rotation only

    def add(self, b, v):
        cur = self.turn.setdefault(b, [0.0, 0.0, 0.0])
        for i in range(3):
            cur[i] += v[i]

    def both(self, b, v):
        """Turn the left bone by v and the right one by its mirror (x kept, y and z flipped)."""
        self.add("L_" + b, v)
        self.add("R_" + b, (v[0], -v[1], -v[2]))


DOWN_SHAPE = 0.7  # downstroke shape: s -> (1-k) s + k s^3 (slope 1-k through level, 1+2k at the bottom)
HEAVE = 2.0  # body heave against the stroke, times the study's (review, 10 Dec: read as on a rail)


def beat_phase(t, period):
    p = TAU * t / period
    return p - 0.45 * math.sin(p)


def beat_e(phi):  # humerus elevation from level, degrees (rows 2-3)
    s = math.sin(phi)
    return s * (50 if s > 0 else 38)


def beat_tip(phi):  # tip turn on the humerus, up positive (row 4); at 1.0 rad the hand's lower peak lagged 15.3 % (Codex, 11 Dec)
    return 30 * math.sin(phi - 0.9)


def wings(P, e, spread=-50.0, elbow=-25.0, tip=0.0, droop=0.0, tipz=-10.0, e_r=None, tip_r=None):
    """Both wings from the left side's values. e: humerus elevation from level (the rest wing rises 25 degrees);
    spread: humerus swing out of the swept-back rest (negative opens); elbow: the forearm's opening (negative opens);
    tip: the tip's beat on the humerus (up positive), shared by the elbow and the wrist; droop: the wrist hanging (down
    positive); e_r, tip_r: the right wing's, when they differ."""
    for s, ee, tt in ((1, e, tip), (-1, e if e_r is None else e_r, tip if tip_r is None else tip_r)):
        side = "L" if s > 0 else "R"
        P.add(side + "_Wing1", (0, s * (25 - ee), s * spread))
        P.add(side + "_Wing2", (0, -s * 0.45 * tt, s * elbow))
        P.add(side + "_Wing3", (0, s * (droop - 0.55 * tt), s * tipz))
        P.add("Sec_%s_Membrane" % side, (0, -s * 0.22 * tt, s * 0.5 * elbow))


def tuck(P, k=1.0, dangle=0.0):
    """Legs drawn up aloft: forepaws folded forward under the chest, hind legs trailing."""
    P.both("UpperArm", (25 * k, 0, 0))
    P.both("Forearm", (-45 * k + dangle, 0, 0))
    P.both("ForePaw", (-20 * k, 0, 0))
    P.both("Thigh", (40 * k, 0, 0))
    P.both("Shin", (25 * k + dangle, 0, 0))
    P.both("HindPaw", (35 * k, 0, 0))


def plant(P, w=1.0, paws=PAWS, about=None):
    """Paws on their stance spots. about: a Root turn (matrix) they ride with, for a spin."""
    for p in paws:
        target = STANCE[p].copy()
        if about is not None:
            target = HEAD["Root"] + about @ (target - HEAD["Root"])
        P.feet[p] = (target, w)


def settle(u, amp=5.0, period=0.45, decay=0.18):
    """A tail's rebound after it lands, u seconds after this bone touches: up first, damped to nothing in about 0.4 s."""
    return amp * math.sin(TAU * u / period) * math.exp(-u / decay) if u > 0 else 0.0


def tail(P, x=0.0, z=0.0, wave=None):
    for k in range(1, 10):
        P.add("Tail%d" % k, (x if k == 1 else 0.0, 0, z if k == 1 else 0.0))
        if wave:
            P.add("Tail%d" % k, wave(k))


def idle_pose(P, t):
    """The grounded threat V (rows 9-10), breathing; loops every 5.2 s."""
    w = TAU / 5.2
    P.root += (0, 0, 0.003 * math.sin(w * t))
    P.add("Root", (-0.6 * math.sin(w * t), 0, 0))
    P.add("Spine2", (-1.0 * math.sin(w * t - 0.3), 0, 0))
    P.add("Spine3", (-1.2 * math.sin(w * t - 0.5), 0, 0))
    P.add("Neck1", (0, 0, 3 * math.sin(w * t)))
    P.add("Neck2", (0, 0, 2 * math.sin(w * t - 0.4)))
    P.add("Neck3", (1.5 * math.sin(2 * w * t), 0, 0))
    P.add("Head", (2 * math.sin(2 * w * t - 0.5), 0, 4 * math.sin(w * t - 0.8)))
    P.add("Jaw", (1.5 + 1.5 * math.sin(2 * w * t), 0, 0))
    # once a loop he mantles: the wings lift and open over 1.8 s (half again as big after w29n: "wings still" at fight distance), then fold back with a settling shake that runs out
    # to the tips (the tip a beat behind the elbow)
    m = 0.5 - 0.5 * math.cos(TAU * (t - 1.4) / 1.8) if 1.4 <= t <= 3.2 else 0.0
    shake = math.sin(TAU * (t - 3.2) / 0.55) * math.exp(-(t - 3.2) / 0.45) * seg(t, 3.2, 3.3) if t >= 3.2 else 0.0
    wings(P, 55 + 5 * math.sin(w * t) + 2.5 * math.sin(2 * w * t - 0.4) + 22 * m + 3 * shake, spread=-25 - 18 * m + 2 * math.sin(2 * w * t - 2.0),
          elbow=-10 - 20 * m + 4 * shake + 3 * math.sin(2 * w * t - 0.6),
          tip=6 * math.sin(2 * w * t - 1.2) + (5 * math.sin(TAU * (t - 3.35) / 0.55) * math.exp(-(t - 3.35) / 0.45) * seg(t, 3.35, 3.45) if t >= 3.35 else 0.0),
          droop=15 + 3 * math.sin(w * t - 0.75) - 14 * m, tipz=-4 - 9 * m)
    tail(P, wave=lambda k: (0.8 * math.sin(2 * w * t - 0.6 * k), 0, (1.2 + 0.4 * k) * math.sin(w * t - 0.5 * k)))
    plant(P)


def beat_wings(P, phi, amp=1.0, e_up=50.0, e_down=38.0, spread=-50.0, fold=1.0, e_r=None):
    """One wing-beat at phase phi (beat_phase), as a flying animal's wing works (creator, 10 Dec: natural, flying wings):
    the downstroke (cos(phi) < 0) is the power stroke, the wing fully open and reaching forward; on the upstroke
    (cos(phi) > 0) it is unloaded, so the elbow and the wrist fold in and the hand sweeps back, and the wing rises
    edge-first instead of as a paddle, then opens again over the top. The tip trails the shoulder (follow-through).
    fold scales the upstroke fold; e_r: the right humerus's extra elevation, for a correction or a bank."""
    up = max(0.0, math.cos(phi))  # 1 at mid-upstroke
    down = max(0.0, -math.cos(phi))  # 1 at mid-downstroke
    s = math.sin(phi)
    if s < 0:  # the downstroke eases through level and turns at the bottom at once: no snap, no hang (review, 10 Dec)
        s = (1 - DOWN_SHAPE) * s + DOWN_SHAPE * s ** 3
    e = s * (e_up if s > 0 else e_down) * amp
    wings(P, e, spread=spread - 8 * down * amp + 14 * up * fold * amp, elbow=-25 + 36 * up * fold * amp,
          tip=beat_tip(phi) * amp, droop=-6 * down * amp, tipz=-10 + 28 * up * fold * amp,
          e_r=None if e_r is None else e + e_r)


def hover_pose(P, t, period=2.4, amp=1.0, look=True):
    """Aloft on a slow, heavy beat: rows 1-8 and 15. Each downstroke lifts him (the heave peaks just after the wings bottom
    out) and pitches the chest up; the neck counters the chest so the head holds its aim; the tail ripples a beat behind."""
    phi = beat_phase(t, period)
    P.root += (0, 0, 0.10 * HEAVE * (1 + math.sin(phi - 3.0)) * amp)
    P.add("Root", (-8 - 3 * math.sin(phi - 2.7) * amp, 0, 0))  # nose up as the wings drive down
    chest = 5 * math.sin(phi - 2.7) * amp
    P.add("Spine1", (-chest, 0, 0))
    P.add("Spine2", (-2 * math.sin(phi - 3.0) * amp, 0, 0))
    P.add("Neck1", (-10 + 0.6 * chest + 3 * math.sin(phi - 2.7) * amp, 0, 0))  # and against the root's pitch
    P.add("Neck2", (4 + 0.25 * chest, 0, 0))
    P.add("Neck3", (6, 0, 0))
    P.add("Head", (4 + 0.25 * chest, 0, 6 * math.sin(TAU * t / (2 * period)) if look else 0))
    P.add("Jaw", (2, 0, 0))
    beat_wings(P, phi, amp)
    tail(P, x=-6, wave=lambda k: (0.35 * (3 + 2 * k) * math.sin(phi - 3.0 - 0.6 * k) * amp, 0,
                                  2 * math.sin(TAU * t / (2 * period) - 0.5 * k)))
    tuck(P, dangle=3 * math.sin(phi - 3.6))


def fly_pose(P, t, period=2.4, bank=0.0):
    """Powered forward flight: the body level and nose-down into the travel, a flatter beat than the hover (the air over
    the wing carries part of his weight) with a deep fold on the upstroke, the neck stretched out ahead, legs drawn in and
    the tail streaming straight behind, rippling a beat late. bank: degrees, + rolls him into a turn to his left; the turn
    starts at the head and runs back down the spine (BOSS_SHEETS 6: spine first, the tail answers late), the outer wing
    beats deeper than the inner one and the tail ruddered out against the turn."""
    phi = beat_phase(t, period)
    k = bank / 20.0
    P.root += (0, 0, 0.09 * HEAVE * (1 + math.sin(phi - 3.0)))  # read weak beside the hover at 0.05 (agy, 11 Dec)
    P.add("Root", (4 - 2.5 * math.sin(phi - 2.7), bank, 3 * k))
    chest = 3 * math.sin(phi - 2.7)
    P.add("Spine1", (-chest, 0, 2 * k))
    P.add("Spine2", (0, 0, 2.5 * k))
    P.add("Neck1", (-4 + 0.6 * chest, 0, 5 * k))
    P.add("Neck2", (2, 0, 4 * k))
    P.add("Neck3", (-2, 0, 0))
    P.add("Head", (-4 + 0.3 * chest, -0.5 * bank, 3 * math.sin(TAU * t / period - 0.8) + 8 * k))
    P.add("Jaw", (1.5, 0, 0))
    # + bank turns him left: the right wing is the outer one and beats deeper
    beat_wings(P, phi, 1.0, e_up=40 - 4 * k, e_down=34 - 4 * k, spread=-48, fold=1.15,
               e_r=8 * k * math.sin(phi) if bank else None)
    tail(P, x=-2, z=-4 * k, wave=lambda n: (0.25 * (3 + 2 * n) * math.sin(phi - 3.0 - 0.6 * n), 0,
                                            1.2 * math.sin(TAU * t / period - 0.5 * n) - 1.5 * k * (n / 9)))
    tuck(P, k=1.2, dangle=2 * math.sin(phi - 3.6))


GLIDE_W = TAU * 4 / 2.8  # the flutter: four cycles in the 2.8 s loop (row 13: rate about 9)


def glide_pose(P, t, bank=0.0):
    """The resting half of a flap-glide: a light, open beat on the shared 2.4 s period (creator, 11 Dec 12:58: "skarn's wings
    should always be flapping if he is midair", which retired the locked-out glide), the body trimming and rolling a little
    with it. bank: degrees, + leans into a turn to his left."""
    w = TAU / 2.4
    trim = math.sin(w * t) + 0.35 * math.sin(2 * w * t + 1.1)  # the left wing high, then the right
    # w38 (16 Dec): the cruise's heave and mean pitch, so a flap-glide switch steps neither his height nor his nose (the lap's jump)
    P.root += (0, 0, 0.09 * HEAVE * (1 + math.sin(beat_phase(t, 2.4) - 3.0)))
    P.add("Root", (4 + 2.5 * math.sin(w * t), bank + 1.6 * math.sin(w * t - 0.9), 4 * bank / 20))
    P.add("Spine2", (3.0 * math.sin(w * t - 0.4), 0, 0))  # breathing, one breath a loop: two stacked into a 20 deg nod (11 Dec)
    P.add("Neck1", (4 - 0.8 * (2.5 * math.sin(w * t) + 3.0 * math.sin(w * t - 0.4)), 0, 6 * bank / 20 - 3.0 * math.sin(w * t - 0.9)))
    P.add("Neck3", (-2, 0, 0))
    # the neck turns back 0.8 of the breath and the head 0.8 of what is left, so his head holds its height and gaze (w29n: 5.4 studs a loop)
    P.add("Head", (-6 - 0.16 * (2.5 * math.sin(w * t) + 3.0 * math.sin(w * t - 0.4)),
                   -1.6 * math.sin(w * t - 1.2), 3 * math.sin(w * t) + 12 * bank / 20))
    P.add("Jaw", (1, 0, 0))
    # w38: most of the cruise's stroke (was 0.6, 52 deg at Wing1: read as a still glide), the outer wing a little higher in a bank
    beat_wings(P, beat_phase(t, 2.4), 0.85, spread=-52, fold=0.8, e_r=0.15 * bank if bank else None)
    tail(P, z=-4 * bank / 20 + 3 * math.sin(w * t - 1.5), wave=lambda k: (-0.4 + 1.0 * math.sin(w * t - 0.5 * k), 0,
                                                                         1.5 * math.sin(w * t - 1.5 - 0.5 * k)))
    tuck(P, k=1.25)


# ------------------------------------------------------------------------------------------------ gaits on the ground
# (cycle seconds, stride units, duty): every paw shares one stride and duty, so all planted paws slide back at the one
# ground speed. The stride is what the short left foreleg reaches from under its shoulder.
WALK = (1.1, 0.15, 0.7)
LOPE = (0.7, 0.15, 0.42)


def step_targets(P, t, cycle, stride, lift, offsets, duty):
    """Paws walking in place: each slides back along the ground through its stance, then swings forward in an arc.
    offsets: paw -> phase (0..1) of its touchdown."""
    for paw, off in offsets.items():
        u = ((t / cycle) - off) % 1.0
        base = STANCE[paw].copy()
        if u < duty:  # stance: forward end to back end
            y = lerp(-stride / 2, stride / 2, u / duty)
            z = 0.0
        else:  # swing
            v = (u - duty) / (1 - duty)
            y = lerp(stride / 2, -stride / 2, smooth(v))
            z = lift * math.sin(math.pi * v)
            P.add(paw, (28 * math.sin(math.pi * v), 0, 0))  # the paw curls through its swing (toes trail, then reach)
        P.feet[paw] = (base + np.array([0.0, y, z]), 1.0)


def walk_pose(P, t):
    """A heavy lateral-sequence walk (hind left, fore left, hind right, fore right), 1.1 s a cycle."""
    c = WALK[0]
    w = TAU / c
    step_targets(P, t, c, WALK[1], 0.035, {"L_HindPaw": 0.0, "L_ForePaw": 0.25, "R_HindPaw": 0.5, "R_ForePaw": 0.75}, WALK[2])
    P.root += (0, 0, 0.006 * math.cos(2 * w * t))
    P.add("Root", (0, 2.0 * math.sin(w * t), 0))  # the body rolls over each planted side
    P.add("Spine2", (0, 0, 2.5 * math.sin(w * t + 0.8)))
    P.add("Spine3", (0, 0, -2.0 * math.sin(w * t + 0.8)))
    P.add("Neck1", (0, 0, 3 * math.sin(w * t + 1.6)))
    P.add("Head", (1.5 * math.sin(2 * w * t - 0.6), 0, -2 * math.sin(w * t + 1.6)))
    wings(P, 48 + 2 * math.sin(2 * w * t - 0.5), spread=-20, elbow=-8, droop=16 + 2 * math.sin(2 * w * t - 1.0), tipz=-4)
    tail(P, wave=lambda k: (0.6 * math.sin(2 * w * t - 0.6 * k), 0, (1.5 + 0.6 * k) * math.sin(w * t - 0.45 * k)))


def lope_pose(P, t):
    """A bounding lope, 0.7 s a cycle, the hind pair then the fore pair, with a moment of flight."""
    c = LOPE[0]
    w = TAU / c
    step_targets(P, t, c, LOPE[1], 0.05, {"L_HindPaw": 0.0, "R_HindPaw": 0.08, "L_ForePaw": 0.45, "R_ForePaw": 0.53}, LOPE[2])
    P.root += (0, 0, 0.012 * (1 + math.sin(w * t - 2.2)) / 2)
    P.add("Root", (2 * math.sin(w * t - 0.6), 0, 0))
    P.add("Spine2", (-4 * math.sin(w * t), 0, 0))
    P.add("Spine3", (-3 * math.sin(w * t - 0.4), 0, 0))
    P.add("Neck1", (4 * math.sin(w * t - 0.9), 0, 0))
    P.add("Head", (-3 * math.sin(w * t - 1.3), 0, 0))
    wings(P, 35 + 6 * math.sin(w * t - 1.0), spread=-15, elbow=-6, droop=10 + 4 * math.sin(w * t - 1.8), tipz=-2)
    tail(P, x=-2, wave=lambda k: (2 * math.sin(w * t - 0.7 * k), 0, 0.8 * math.sin(w * t - 0.5 * k)))


# ------------------------------------------------------------------------------------------------ clips
def c_idle(t):
    P = Pose()
    idle_pose(P, t)
    return P


def c_hover(t):
    P = Pose()
    hover_pose(P, t)
    return P


def c_fly(t, bank=0.0):
    P = Pose()
    fly_pose(P, t, bank=bank)
    return P


def c_glide(t, bank=0.0):
    P = Pose()
    glide_pose(P, t, bank)
    return P


def c_walk(t):
    P = Pose()
    walk_pose(P, t)
    return P


def c_lope(t):
    P = Pose()
    lope_pose(P, t)
    return P


TAKEOFF_BEAT = 1.0  # seconds into the hover's beat where Takeoff hands over (just past the top, the second downstroke under way): BossFlight TakeoffBeat


def c_takeoff(t):
    """Row 14: he gathers and drives before he lifts. The gait starts this as the server anchors him for an aerial move, and
    Skarn's ground-to-air moves hold him on the ground 0.35 s first (BossAttackCatalog Crouch, 11 Dec 2026). Over 0.28 s he
    sinks about 3 studs and holds the load to 0.34 s (the left thigh is at its 75 deg limit there), the haunches loaded under a nose-up body, head and neck coiled down, while the wings wind up over the
    back to 82 deg; then they drive down to -55 by 0.70 s, passing level near 0.50 s as the paws leave, fore first, and the
    body keeps rising out of the drive to 0.74 s. The wings never hold (ruling of 11 Dec: they beat whenever he is midair):
    folded, they rise to the top by 1.06 s and start the second downstroke, and over the last 0.28 s the whole pose runs into
    the hover's beat, ending on the hover at TAKEOFF_BEAT, where the flight clip starts (BossAnimations carry, 20 Dec)."""
    P = Pose()
    # wind-up over the back, the drive down, then the folded upstroke to the top
    e = kv(t, [(0, 64), (0.22, 82, "io"), (0.32, 64, "i"), (0.58, -30, "l"), (0.70, -55, "o"), (1.06, 50, "io"), (1.30, 50)])
    spread = kv(t, [(0, -40), (0.12, -55), (0.62, -58), (0.88, -38), (1.06, -50), (1.30, -50)])
    elbow = kv(t, [(0, -18), (0.12, -25), (0.62, -25), (0.88, 11), (1.06, -25), (1.30, -25)])
    tip = kv(t, [(0, 6), (0.22, 14, "io"), (0.68, -40, "io"), (0.92, -20), (1.12, 18), (1.30, 18)])  # trails the humerus
    wings(P, e, spread=spread, elbow=elbow, tip=tip, droop=kv(t, [(0, 8), (0.12, 0), (0.40, -6), (0.65, 0)]),
          tipz=kv(t, [(0, -6), (0.12, -10), (0.62, -10), (0.88, 18), (1.06, -10), (1.30, -10)]))
    # the crouch loads under the wind-up; the chest drives up and out of it through the downstroke without a stall
    P.root += (0, 0, kv(t, [(0, 0), (0.28, -0.085, "io"), (0.34, -0.083, "l"), (0.42, -0.06), (0.58, 0.05), (0.74, 0.13, "o"), (1.30, 0.10)]))
    P.add("Root", (kv(t, [(0, 3), (0.28, -3, "io"), (0.34, -3.5, "l"), (0.42, -8), (0.58, -14), (0.72, -18), (1.30, -10)]), 0, 0))  # nose up: the haunches load, the forearms keep their room
    P.add("Neck1", (kv(t, [(0, 4), (0.26, 14, "io"), (0.60, -16), (1.30, -10)]), 0, 0))
    P.add("Neck2", (kv(t, [(0, 0), (1.3, 4)]), 0, 0))
    P.add("Neck3", (kv(t, [(0, 0), (1.3, 6)]), 0, 0))
    P.add("Head", (kv(t, [(0, -3), (0.26, -9, "io"), (0.62, 6), (1.3, 4)]), 0, 0))
    P.add("Jaw", (kv(t, [(0, 1.5), (0.50, 8), (1.3, 2)]), 0, 0))
    # the haunches take the crouch, then the spine extends hips to chest on the push (brief 19 Dec: peaks 7/9/11; minus lifts the chest)
    P.add("Spine1", (kv(t, [(0, 0), (0.28, -4, "io"), (0.54, -7, "io"), (0.85, -3), (1.3, -3)]), 0, 0))
    P.add("Spine2", (kv(t, [(0, 0), (0.28, -1, "io"), (0.58, -9, "io"), (0.90, -3), (1.3, -2)]), 0, 0))
    P.add("Spine3", (kv(t, [(0, 0), (0.28, 0, "io"), (0.62, -11, "io"), (0.95, -3), (1.3, 0)]), 0, 0))
    phi = beat_phase(0.0, 2.4)
    tail(P, x=kv(t, [(0, -4), (0.2, 6), (0.4, 12), (0.6, 12), (1.0, 4), (1.3, -6)]),  # lifted as a counterweight: the clip starts on the ground, so it must not drag (20 Dec)
         wave=lambda k: (0.35 * (3 + 2 * k) * math.sin(phi - 3.0 - 0.6 * k) * seg(t, 0.65, 1.3), 0, 0))
    legs = seg(t, 0.45, 0.85)
    tuck(P, k=legs, dangle=3 * math.sin(phi - 3.6) * legs)
    plant(P, w=1 - seg(t, 0.38, 0.48), paws=FORE)  # the forepaws leave first, once the wings have passed level
    plant(P, w=1 - seg(t, 0.42, 0.55), paws=HIND)
    # the last 0.28 s runs into the hover's own beat, so the flight clip takes over mid-stroke from a moving pose
    s = seg(t, 1.02, 1.30)
    if s > 0:
        H = Pose()
        hover_pose(H, t - 1.30 + TAKEOFF_BEAT)
        for b in set(H.turn) | set(P.turn):
            h, l = H.turn.get(b, [0.0, 0.0, 0.0]), P.turn.get(b, [0.0, 0.0, 0.0])
            P.turn[b] = [l[i] + s * (h[i] - l[i]) for i in range(3)]
        P.root = P.root + s * (H.root - P.root)
    return P


def c_land(t):
    """Row 12: he touches down with the wings flared and braking, takes the weight through the legs, then folds into the
    threat V over a second. Ends on the idle's first frame."""
    P = Pose()
    # the flare to 0.7 s, after the lead-in below; w38: it brakes with two strokes once the lead-in is done (creator: wings always beat)
    e = kv(t, [(0, 60), (0.7, 60), (1.5, 55)]) - 35 * math.sin(TAU * seg(t, 0.4, 1.0)) ** 2
    wings(P, e, spread=kv(t, [(0, -50), (0.7, -50), (1.5, -25)]), elbow=kv(t, [(0, -25), (0.7, -25), (1.5, -10)]),
          tip=kv(t, [(0, 10), (0.45, 14), (0.7, 10), (1.5, 0)]), droop=kv(t, [(0, 0), (0.7, 0), (1.5, 15 + 3 * math.sin(-0.75))]),
          tipz=kv(t, [(0, -10), (0.7, -10), (1.5, -4)]))
    P.root += (0, 0, kv(t, [(0, 0.01), (0.22, -0.03, "o"), (0.75, 0.0)]))
    P.add("Root", (kv(t, [(0, -14), (0.25, -2), (0.6, 0)]), 0, 0))
    P.add("Neck1", (kv(t, [(0, -6), (0.28, 9), (0.8, 0)]), 0, 0))
    P.add("Head", (kv(t, [(0, 4), (0.34, -6), (0.9, 0)]), 0, kv(t, [(0, 0), (1.5, 4 * math.sin(-0.8))])))
    P.add("Neck2", (0, 0, kv(t, [(0, 0), (1.5, 2 * math.sin(-0.4))])))
    P.add("Jaw", (kv(t, [(0, 4), (0.3, 6), (1.5, 1.5)]), 0, 0))
    P.add("Spine3", (kv(t, [(0, 0), (0.3, 3), (0.9, 0), (1.6, -1.2 * math.sin(-0.5))]), 0, 0))
    P.add("Spine2", (kv(t, [(0, 0), (1.6, -1.0 * math.sin(-0.3))]), 0, 0))
    tail(P, wave=lambda k: (kv(t, [(0, -4), (0.3 + 0.03 * k, -3 - 0.6 * k), (0.9 + 0.03 * k, 0.8), (1.6, 0.8 * math.sin(-0.6 * k))]),
                            0, kv(t, [(0, 0), (1.6, (1.2 + 0.4 * k) * math.sin(-0.5 * k))])))
    # the hind feet take him first; the forepaws come down as the nose drops. Over 0.28 s: in 0.14 s the whole foreleg (upper arm,
    # forearm, paw) swung 17-22 deg a frame (w29o); the plant spots are unchanged
    fore = seg(t, 0.10, 0.38)
    P.both("UpperArm", (-15 * (1 - fore), 0, 0))
    plant(P, w=fore, paws=FORE)
    plant(P, w=seg(t, 0.0, 0.08), paws=HIND)
    # it opens on the glide's wings, body and head and holds them through the 0.2 s fade, then rises into the flare by 0.6 s: it began in the flare, and the
    # 0.2 s fade from Glide turned Wing1 7 deg a frame (w29n). The legs, feet and Root/Hips keep the landing's own (the planted legs solve against the hips: blending them
    # took the forepaw pop from 44 to 60 deg a frame).
    s = seg(t, 0.2, 0.6)
    if s < 1:
        G = Pose()
        glide_pose(G, 0.0)
        for b in set(G.turn) | set(P.turn):
            if not any(k in b for k in ("Arm", "Forearm", "Paw", "Toes", "Thigh", "Shin", "Leg", "Root", "Hips")):
                g, l = G.turn.get(b, [0.0, 0.0, 0.0]), P.turn.get(b, [0.0, 0.0, 0.0])
                P.turn[b] = [g[i] + s * (l[i] - g[i]) for i in range(3)]
    return P


def c_wingsweep(t):
    """Row 11 (contact 1.15): the wings climb to 70 over most of the windup and hold the read, then one stroke down to -12
    through the contact (at -30 the hands went 2.6 studs into the court floor, Play 10 Dec); the body rears into the raise and drives forward with the stroke. A 3-stud server hop."""
    P = Pose()
    e = kv(t, [(0, 55), (0.80, 70), (0.90, 71), (1.36, -10, "io"), (1.6, -6), (2.6, 55)])  # stroke over 0.46 s: Wing1 under 10 deg a frame (Codex, 11 Dec: 15.8)
    tip = kv(t, [(0, 0), (0.80, 5), (0.90, 8), (1.36, -24, "io"), (1.6, 8), (2.6, 0)])
    wings(P, e, spread=kv(t, [(0, -25), (0.8, -45), (1.36, -50), (2.6, -25)]),
          elbow=kv(t, [(0, -10), (0.8, -22), (1.36, -25), (2.6, -10)]), tip=tip,
          droop=kv(t, [(0, 15), (0.6, 0), (1.6, 0), (2.6, 15)]), tipz=kv(t, [(0, -4), (0.8, -10), (2.6, -4)]))
    P.add("Root", (kv(t, [(0, 0), (0.8, -9), (1.03, -10), (1.2, 7, "i"), (1.5, 6), (2.6, 0)]), 0, 0))
    P.root += (0, 0, kv(t, [(0, 0), (0.8, -0.012), (1.2, 0.0), (1.4, -0.01), (2.0, 0)]))
    P.add("Neck1", (kv(t, [(0, 0), (0.8, -8), (1.03, -9), (1.2, 8, "i"), (1.4, 11, "o"), (2.6, 0)]), 0, 0))
    P.add("Head", (kv(t, [(0, 0), (0.85, -6), (1.2, 6, "i"), (1.45, 8, "o"), (2.6, 0)]), 0, 0))
    P.add("Jaw", (kv(t, [(0, 1.5), (0.9, 6), (1.2, 22), (1.6, 10), (2.6, 1.5)]), 0, 0))
    tail(P, wave=lambda k: (kv(t, [(0, 0), (0.8, 1.5), (1.3 + 0.03 * k, -2.5), (2.2, 0.5), (2.6, 0)]), 0, 0))
    # he rears into the raise: the forepaws come off the ground, then stamp down with the stroke
    lift = seg(t, 0.5, 0.8) * (1 - seg(t, 1.1, 1.22))
    P.both("UpperArm", (-12 * lift, 0, 0))
    P.both("Forearm", (-18 * lift, 0, 0))
    plant(P, w=1 - lift, paws=FORE)
    plant(P, paws=HIND)
    return P


def c_azuretail(t):
    """Contact 1.15, arc 360: he coils to his left and draws the tail round to his right, holds the read, then spins a full
    turn to his right on a small hop, the tail whipping round behind him; paws ride the spin off the ground."""
    P = Pose()
    spin = kv(t, [(0, 0), (0.9, 22), (1.05, 22), (1.85, -360, "io")])
    R = rot(2, spin)
    P.add("Root", (0, 0, spin))
    P.root += (0, 0, kv(t, [(0, 0), (0.85, -0.02), (1.05, -0.02), (1.4, 0.035, "o"), (1.85, 0.0, "i"), (2.0, -0.012), (2.4, 0)]))
    coil = kv(t, [(0, 0), (0.9, 1.0), (1.05, 1.0), (1.5, -0.6, "i"), (2.0, 0.2), (2.4, 0)])
    P.add("Spine2", (0, 0, 6 * coil))
    P.add("Spine3", (0, 0, 5 * coil))
    P.add("Neck1", (kv(t, [(0, 0), (0.9, -4), (1.3, 4), (2.4, 0)]), 0, 8 * coil))
    P.add("Head", (0, 0, 10 * coil))
    P.add("Jaw", (kv(t, [(0, 1.5), (0.9, 10), (1.3, 4), (2.4, 1.5)]), 0, 0))
    hop = kv(t, [(1.0, 0), (1.15, 30), (1.5, -45, "io"), (1.85, 0, "io")])  # one beat carries the hop (wings never still aloft)
    wings(P, kv(t, [(0, 55), (0.9, 40), (1.5, 30), (2.4, 55)]) + hop, spread=kv(t, [(0, -25), (0.9, -8), (1.5, -5), (2.4, -25)]),
          elbow=kv(t, [(0, -10), (0.9, 2), (2.4, -10)]), droop=kv(t, [(0, 15), (0.9, 22), (2.4, 15)]), tipz=-4)
    tail(P, wave=lambda k: (kv(t, [(0, 0), (0.9, 2 + 0.2 * k), (1.3, -1), (2.4, 0)]), 0, -(3 + 0.9 * k) * coil))
    up = seg(t, 1.05, 1.18) * (1 - seg(t, 1.75, 1.9))
    plant(P, w=1 - up, about=R)
    P.both("Forearm", (-15 * up, 0, 0))
    P.both("Shin", (12 * up, 0, 0))
    return P


THUNDER = [round(1.2 + 0.24 * i, 2) for i in range(7)]


def c_thunder(t):
    """Contacts 1.2 + 0.24k (seven strikes): he rears on his hind legs, forepaws raised, wings high, and roars the bolts
    down; each strike jolts through the wings and head. Then he comes down onto his forepaws."""
    P = Pose()
    rear = kv(t, [(0, 0), (0.25, -0.15), (1.0, 1.0), (2.75, 1.0), (3.4, 0.0, "io")])
    P.add("Root", (-20 * rear, 0, 0))
    P.root += (0, 0, kv(t, [(0, 0), (0.25, -0.012), (1.0, 0.012), (2.75, 0.012), (3.35, -0.01), (3.8, 0)]))
    jolt = sum(math.exp(-((t - c) / 0.05) ** 2) for c in THUNDER)
    P.add("Spine3", (-4 * rear + 2 * jolt, 0, 0))
    P.add("Neck1", (-10 * rear - 2 * jolt, 0, 0))
    P.add("Neck3", (6 * rear, 0, 0))
    P.add("Head", (-8 * rear + 4 * jolt, 0, 0))
    P.add("Jaw", (kv(t, [(0, 1.5), (0.9, 6), (1.15, 30), (2.75, 26), (3.2, 4), (4.0, 1.5)]) + 4 * jolt, 0, 0))
    pump = math.sin(TAU * (t - 1.0) / 0.96) * seg(t, 0.9, 1.15) * (1 - seg(t, 2.6, 2.85))
    wings(P, kv(t, [(0, 55), (1.0, 68), (2.75, 66), (3.6, 55)]) - 8 * jolt + 7 * pump,
          spread=kv(t, [(0, -25), (1.0, -50), (2.75, -50), (3.6, -25)]), elbow=kv(t, [(0, -10), (1.0, -26), (2.75, -26), (3.6, -10)]),
          tip=kv(t, [(0, 0), (1.0, 8), (2.75, 8), (3.6, 0)]) - 10 * jolt + 6 * math.sin(TAU * (t - 1.0) / 0.96 - 1.0) * seg(t, 0.9, 1.15) * (1 - seg(t, 2.6, 2.85)),
          droop=kv(t, [(0, 15), (1.0, 0), (2.75, 0), (3.6, 15)]),
          tipz=kv(t, [(0, -4), (1.0, -10), (3.6, -4)]))
    tail(P, wave=lambda k: (kv(t, [(0, 0), (1.0, -1.2), (2.75, -1.2), (3.4 + 0.03 * k, 1.0), (4.0, 0)]) + 0.6 * jolt, 0, 0))
    lift = seg(t, 0.35, 0.85) * (1 - seg(t, 2.9, 3.35))
    plant(P, w=1 - lift, paws=FORE)
    plant(P, paws=HIND)
    P.both("UpperArm", (-20 * lift, 0, 0))
    P.both("Forearm", (-35 * lift, 0, 0))
    P.both("ForePaw", (-25 * lift, 0, 0))
    return P


def c_orbit(t):
    """Contacts 1.0 (the dive starts: the server's orbit ends) and 2.3 (the strike, 1.3 s windup later). The lap before it
    is the flight gait's glide and bank. He pitches over and sweeps the wings back into the dive (row 13), locks them with a
    flutter, flares to brake at the last moment and lands the strike on all fours, then holds his heading through the
    2.5 s recovery (row 17), heaving."""
    P = Pose()
    # the wings beat from the launch to the flare (creator, 11 Dec: "always flapping if he is midair"; w36, 14 Dec: a swept
    # +-32 wobble with no fold read as held in game): one stroke over the pitch-over, then two quick, shallow, half-folded dive
    # strokes, each upstroke folding the elbow and the hand trailing; the phase tops out at 1.0 and 1.9, so each change of
    # pace and the flare start from a still top
    phi = TAU * kv(t, [(0, 0), (1.0, 1.25, "l"), (1.9, 3.25, "l")])
    # w37 (16 Dec, Play read as a flat hover-drop with no downstroke): full strokes, the tip well under the belly on every
    # beat, and a quick downstroke / slow upstroke (the warp keeps each top where it was, so the still tops at 1.0 and 1.9 hold)
    psi = phi - math.pi / 2
    phi = psi + 0.35 * (1 - math.cos(psi)) + math.pi / 2
    amp = kv(t, [(0, 30), (0.9, 30), (1.1, 38), (1.3, 18), (1.9, 18)]) * (1 - seg(t, 1.74, 1.96))
    up, down = max(0.0, math.cos(phi)) * amp / 22, max(0.0, -math.cos(phi)) * amp / 22
    e = kv(t, [(0, 8), (0.6, 20), (1.0, 6, "i"), (1.9, 6), (2.25, 60, "io"), (2.5, 58), (3.5, 55)]) + amp * math.sin(phi)
    dive = seg(t, 0.9, 1.15) * (1 - seg(t, 1.8, 1.95))  # the flare starts at 1.9: from 2.05 it stepped 17 deg a frame (11 Dec)
    held = seg(t, 2.6, 2.8)  # the recovery heave: the grounded wings breathe with it
    e += 4 * math.sin(TAU * (t - 2.3) / 1.25 - 0.6) * held * (1 - seg(t, 4.3, 4.8))
    wings(P, e, e_r=e + 6 * dive * math.sin(TAU * t / 1.4),
          spread=kv(t, [(0, -50), (0.6, -36), (1.0, -28), (1.3, -16), (1.75, -16), (1.9, -28), (2.12, -60, "io"), (2.6, -50), (3.6, -25)]) + 10 * up - 10 * down,
          elbow=kv(t, [(0, -26), (0.6, -16), (1.0, -10), (1.9, -10), (2.12, -32, "io"), (2.6, -25), (3.6, -10)]) + 16 * up - 6 * down,
          tip=kv(t, [(0, 0), (0.6, 6), (1.0, 0), (2.05, 0), (2.25, 12), (3.6, 0)]) + 0.8 * amp * math.sin(phi - 0.9),
          droop=kv(t, [(0, 0), (2.6, 0), (3.6, 15)]) - 5 * down, tipz=kv(t, [(0, -12), (1.0, -6), (2.05, -6), (2.22, -10), (3.6, -4)]) + 14 * up)
    heave = math.sin(TAU * (t - 2.3) / 1.25) * seg(t, 2.6, 3.0) * (1 - seg(t, 4.2, 4.8))
    # the recovery heaves with his whole chest: Root and Spine3 alone at 1.5 deg read as a held pose for 2.2 s (w29s, 11 Dec)
    # w37: a short rise with the wings gathered, then nose, neck and chest tip down along the path (the tail last), and a
    # harder nose-up flare to brake before the ground; w38 (agy blind): the flare opens wide by 2.12, the neck kinks less in the dive
    # w38b (orchestrator): head, neck, spine and tail one spear line in the dive (the neck 4 deg and the head 8 under the torso, not 35),
    # the wings swept back with short strokes on the fast part, the body pitching up behind the head's lift so the strike lands heavy;
    # w38c (agy blind): the neck's rest S (base up, Neck3-4 hooked down 25 deg under the chest) straightened along the dive, the upstroke lower
    P.add("Root", (kv(t, [(0, 8), (0.6, -12), (1.05, 42, "i"), (1.7, 38), (1.95, 16), (2.16, -14, "io"), (2.3, 4), (2.42, -1), (2.6, 0)]) - 2.5 * heave, 0, 0))
    P.root += (0, 0, kv(t, [(0, 0), (2.25, 0.0), (2.38, -0.035, "o"), (3.0, 0.0)]))
    P.add("Spine3", (kv(t, [(0, 0), (0.6, -4), (1.05, 6), (1.8, 6), (2.05, -4), (2.3, 4), (2.8, 0)]) - 1.5 * heave, 0, 0))
    P.add("Spine2", (-2.0 * heave, 0, 0))
    P.add("Neck1", (2.5 * math.sin(TAU * (t - 2.3) / 1.25 - 0.5) * seg(t, 2.6, 3.0) * (1 - seg(t, 4.2, 4.8)), 0, 0))
    P.add("Neck1", (kv(t, [(0, 4), (0.6, -14), (1.05, 9), (1.66, 8), (1.9, -8, "io"), (2.05, -2), (2.3, 12, "i"), (2.9, 4), (3.8, 0)]), 0, 0))
    P.add("Neck2", (kv(t, [(0, 0), (0.6, 0), (1.05, -11), (1.8, -11), (2.05, 0)]), 0, 0))
    P.add("Neck3", (kv(t, [(0, -2), (0.6, -6), (1.05, -16), (1.8, -16), (2.05, -4), (2.3, 4), (3.2, 0)]), 0, 0))
    P.add("Head", (kv(t, [(0, -6), (0.6, -4), (1.05, 13), (1.66, 14), (1.9, -10, "io"), (2.05, -8), (2.3, 8), (3.0, 0)]), 0, kv(t, [(0, 0), (3.2, 0), (3.6, 6), (4.0, -6), (4.4, 0)])))
    P.add("Jaw", (kv(t, [(0, 1), (2.0, 8), (2.3, 26, "i"), (2.6, 6), (3.2, 10), (4.8, 1.5)]), 0, 0))
    # W43 (20 Dec): the strike's tail slam went 6.9 studs through the floor (3.4 in Play); it now lands on it and lies there
    # (the bake's floor solve rebounds it as each bone lands)
    tail(P, wave=lambda k: (kv(t, [(0, -0.4), (1.0 + 0.04 * k, 1.5), (2.05, 1.5), (2.3 + 0.03 * k, 1.3), (3.0, 1.1), (4.8, 0.4)]), 0,
                            1.5 * math.sin(TAU * t / 2.8 - 0.5 * k) * (1 - seg(t, 1.6, 2.2))
                            + 2.0 * math.sin(TAU * (t - 2.3) / 2.5 - 0.5 * k) * seg(t, 2.6, 3.2) * (1 - seg(t, 4.3, 4.8))))
    legs = seg(t, 1.95, 2.25)
    tuck(P, k=1.25 * (1 - legs))
    P.both("UpperArm", (-28 * legs * (1 - seg(t, 2.25, 2.4)), 0, 0))  # w37: the forelegs reach for the landing only
    plant(P, w=seg(t, 2.22, 2.3), paws=HIND)
    plant(P, w=seg(t, 2.26, 2.36), paws=FORE)
    return P


def c_vanish(t):
    """Contact 2.7 (he arrives): a crouch and launch (row 14), two hard climbing beats to the 52-stud height, then the wings
    wrap shut as he goes to lightning; they flare open for the arrival, he lands crouched and rises into the threat V."""
    P = Pose()
    climb = beat_phase(max(0.0, t - 0.7), 0.6)
    if t < 0.70:
        e = kv(t, [(0, 55), (0.35, 70), (0.70, -40, "io")])
        tip = kv(t, [(0, 0), (0.35, 10), (0.70, -25, "io")])
    else:  # out of the launch stroke into two hard climbing beats, then the wrap, the arrival flare (0.2 s, eased both ends: it popped at 24 deg a frame) and the settle
        into = seg(t, 0.70, 0.85)
        later = seg(t, 1.2, 1.5)
        e = lerp(lerp(-40, beat_e(climb) * 1.1, into),
                 kv(t, [(1.2, -5), (2.48, -5), (2.68, 60), (3.0, 60), (4.3, 55)]), later)
        tip = lerp(lerp(-25, beat_tip(climb), into), kv(t, [(1.2, 0), (2.48, 0), (2.68, 12), (4.3, 0)]), later)
    wrap = seg(t, 1.45, 1.65) * (1 - seg(t, 2.5, 2.58))
    e += wrap * (3 * math.sin(17 * t) + 4 * seg(t, 1.6, 2.5))
    wings(P, e, spread=kv(t, [(0, -25), (0.35, -50), (1.2, -50), (1.6, 6), (2.48, 6), (2.68, -50), (3.1, -50), (4.3, -25)]) + 2.5 * wrap * math.sin(13 * t + 1),
          elbow=kv(t, [(0, -10), (0.35, -25), (1.2, -25), (1.6, 14), (2.48, 14), (2.68, -25), (3.1, -25), (4.3, -10)]),
          tip=tip,
          droop=kv(t, [(0, 15), (0.35, 0), (1.6, 10), (2.48, 10), (2.68, 0), (3.1, 0), (4.3, 15)]),
          tipz=kv(t, [(0, -4), (0.35, -10), (1.6, 6), (2.48, 6), (2.68, -10), (4.3, -4)]))
    P.root += (0, 0, kv(t, [(0, 0), (0.3, -0.025), (0.7, 0.10, "o"), (2.6, 0.10), (2.7, 0.0, "i"), (2.85, -0.035, "o"), (3.5, 0)]))
    P.add("Root", (kv(t, [(0, 0), (0.3, 4), (0.7, -14), (1.2, -12), (1.6, 10), (2.55, 10), (2.66, -8), (2.82, 2), (3.4, 0)]), 0, 0))
    P.add("Neck1", (kv(t, [(0, 0), (0.3, 6), (0.7, -16), (1.6, 4), (2.55, 4), (2.75, 10), (3.4, 0)]), 0, 0))
    P.add("Head", (kv(t, [(0, 0), (0.7, 6), (1.6, -6), (2.55, -6), (2.8, -8), (3.4, 0)]), 0, 0))
    P.add("Jaw", (kv(t, [(0, 1.5), (0.6, 8), (1.4, 4), (2.7, 14), (3.2, 4), (4.3, 1.5)]), 0, 0))
    tail(P, wave=lambda k: (kv(t, [(0, 0), (0.45, -1.4), (1.2, -0.6), (1.6, -0.2), (2.55, -0.2), (2.75 + 0.03 * k, -2.6),
                                   (3.4, 0.6), (4.3, 0)]), 0, 0))
    legs = seg(t, 0.40, 0.75) * (1 - seg(t, 2.5, 2.68))
    tuck(P, k=legs)
    fore = seg(t, 2.72, 2.86)
    P.both("UpperArm", (-15 * seg(t, 2.5, 2.68) * (1 - fore), 0, 0))
    plant(P, w=min(1.0, 1 - seg(t, 0.34, 0.48) + fore), paws=FORE)
    plant(P, w=min(1.0, 1 - seg(t, 0.45, 0.62) + seg(t, 2.66, 2.72)), paws=HIND)
    return P


def c_breath(t):
    """Contact 2.0 (the breath's impact; TIMING_CONTRACT 5.6, row 19): launch, climb to 30 studs on quick beats, rear back
    with the jaw shut until 0.8 s before the impact, then drive the head forward and open on the glow; hold the stream down
    across the 3 s sweep on slow, powerful beats; drop, flare and land."""
    P = Pose()
    T0, T1, T2, T3 = 0.7, 2.0, 5.0, 5.65
    if t < T0:
        e = kv(t, [(0, 55), (0.15, 70), (0.70, -40, "io")])  # the full stroke over 0.55 s, as Takeoff (11 Dec)
        tip = kv(t, [(0, 0), (0.15, 10), (0.70, -25, "io")])
        elb = kv(t, [(0, -10), (0.35, -25)])
    else:
        # one quick 1.3 s climbing beat from T0 to T1, then slow 2.4 s beats through the stream; each starts its cycle,
        # so the hand-over at T1 is seamless
        phi = beat_phase(t - T0, 1.3) if t < T1 else beat_phase(t - T1, 2.4)
        flare = seg(t, T2 + 0.2, T3 - 0.05)
        into = seg(t, T0, T0 + 0.7)  # at 0.15 s the hand-over into the climb stepped 19 deg a frame (11 Dec)
        e = lerp(lerp(-40, beat_e(phi), into), 60, flare)
        tip = lerp(lerp(-25, beat_tip(phi), into), 10, flare)
        elb = lerp(-25 + 30 * max(0.0, math.cos(phi)) * into, -25, flare)
        P.root += (0, 0, 0.09 * math.sin(phi - 3.0) * into * (1 - flare))  # each beat heaves him (rows 5-6)
    settle = seg(t, T3 + 0.2, 6.85)
    wings(P, lerp(e, 55, settle), spread=lerp(kv(t, [(0, -25), (0.35, -50)]), -25, settle), elbow=lerp(elb, -10, settle),
          tip=lerp(tip, 0, settle), droop=lerp(kv(t, [(0, 15), (0.35, 0)]), 15, settle), tipz=lerp(kv(t, [(0, -4), (0.35, -10)]), -4, settle))
    P.root += (0, 0, kv(t, [(0, 0), (0.3, -0.025), (0.7, 0.08, "o"), (T3 - 0.05, 0.08), (T3, 0.0, "i"), (T3 + 0.18, -0.03, "o"), (6.4, 0)]))
    rear = kv(t, [(0, 0), (0.7, 0.4), (T1 - 0.8, 1.0), (T1 - 0.55, -1.0, "i"), (T2, -1.0), (T2 + 0.5, -0.2), (6.85, 0)])
    P.add("Root", (kv(t, [(0, 0), (0.3, 4), (0.7, -10), (T1 - 0.8, -12), (T1 - 0.55, 4), (T2, 4), (T3 - 0.1, -12), (T3 + 0.2, 2), (6.4, 0)]), 0, 0))
    P.add("Neck1", (-16 * max(rear, 0) + 10 * max(-rear, 0), 0, 0))
    P.add("Neck2", (-4 * max(rear, 0) + 6 * max(-rear, 0), 0, 0))
    P.add("Head", (-6 * max(rear, 0) + 6 * max(-rear, 0), 0, 0))
    P.add("Jaw", (kv(t, [(0, 1.5), (T1 - 0.8, 1.0), (T1 - 0.6, 28, "i"), (T2, 28), (T2 + 0.25, 8), (6.85, 1.5)]), 0, 0))
    P.add("Spine1", (-3 * max(rear, 0), 0, 0))
    tail(P, x=kv(t, [(0, 0), (0.7, -8), (T2, -8), (T3, -2), (6.85, 0)]),
         wave=lambda k: (0.35 * (3 + 2 * k) * math.sin(beat_phase(max(0.0, t - T0), 2.4) - 3.0 - 0.6 * k) * seg(t, T0, T0 + 0.4)
                         * (1 - seg(t, T2, T3)), 0, 0))
    legs = seg(t, 0.40, 0.75) * (1 - seg(t, T3 - 0.3, T3))
    tuck(P, k=legs)
    fore = seg(t, T3 + 0.05, T3 + 0.2)
    P.both("UpperArm", (-15 * seg(t, T3 - 0.3, T3) * (1 - fore), 0, 0))
    plant(P, w=min(1.0, 1 - seg(t, 0.34, 0.48) + fore), paws=FORE)
    plant(P, w=min(1.0, 1 - seg(t, 0.45, 0.62) + seg(t, T3 - 0.03, T3 + 0.05)), paws=HIND)
    return P


def c_strike(t):
    """A bite (contact 0.5): the head draws back, then the neck snaps forward with the jaw shutting on the contact."""
    P = Pose()
    idle_pose(P, 0.0)
    P.add("Neck1", (kv(t, [(0, 0), (0.3, -10), (0.5, 12, "i"), (0.64, 15, "o"), (1.4, 0)]), 0, 0))
    P.add("Neck2", (kv(t, [(0, 0), (0.3, -4), (0.5, 5, "i"), (0.66, 7, "o"), (1.4, 0)]), 0, 0))
    P.add("Head", (kv(t, [(0, 0), (0.3, -8), (0.5, 5, "i"), (0.68, 7, "o"), (1.4, 0)]), 0, 0))
    P.add("Jaw", (kv(t, [(0, 0), (0.3, 6), (0.42, 30), (0.5, 0, "i"), (0.7, 2), (1.4, 0)]), 0, 0))
    P.add("Root", (kv(t, [(0, 0), (0.3, -1.5), (0.5, 2, "i"), (1.4, 0)]), 0, 0))
    wings(P, kv(t, [(0, 0), (0.3, 9), (0.55, -8), (0.85, 3), (1.4, 0)]) + 25, spread=kv(t, [(0, 0), (0.3, -6), (0.55, -16), (1.4, 0)]),
          elbow=kv(t, [(0, 0), (0.3, -5), (0.55, -14), (1.4, 0)]), tip=kv(t, [(0, 0), (0.35, 6), (0.62, -10), (0.95, 4), (1.4, 0)]),
          droop=kv(t, [(0, 0), (0.35, -6), (0.6, -10), (1.4, 0)]), tipz=0)
    return P


def c_hit(t, side):
    """A light hit (BossAnimationRules.hitAction picks the side the blow came from). He keys only the chest, neck, head, jaw and
    tail, so whatever flies or stands him underneath keeps going: aloft the wing-beat runs on under the flinch, and the wings,
    rooted on the chest, jolt with it (the twitch) and fall back into the stroke without a reset; on the ground the legs and
    paws stay with the idle. side: Front, Back, Left or Right (the blow's side). 0.7 s: the jolt in 0.08 s, the recovery
    eased out over the rest."""
    P = Pose()
    j = kv(t, [(0, 0), (0.08, 1.0, "o"), (0.22, 0.75), (0.7, 0.0, "io")])
    late = kv(t, [(0, 0), (0.14, 1.0, "o"), (0.32, 0.6), (0.7, 0.0, "io")])  # the head and the tail answer a beat late
    pitch, yaw, roll = {"Front": (-1, 0, 0), "Back": (1, 0, 0), "Left": (0, -1, 1), "Right": (0, 1, -1)}[side]
    P.add("Spine2", (2.0 * pitch * j, 1.0 * roll * j, 2.0 * yaw * j))
    P.add("Spine3", (3.0 * pitch * j, 3.0 * roll * j, 3.0 * yaw * j))
    P.add("Neck1", (8 * pitch * late - (4 if side == "Back" else 0) * j, 0, 9 * yaw * late))
    P.add("Neck2", (4 * pitch * late, 0, 5 * yaw * late))
    P.add("Neck3", (3 * pitch * late, 0, 0))
    P.add("Head", (6 * pitch * late + (-8 if side == "Back" else 0) * late, 0, 8 * yaw * late))
    P.add("Jaw", (1.5 + 14 * late, 0, 0))
    tail(P, wave=lambda k: (-2.0 * late * (1 if side != "Front" else 0.5) * math.sin(TAU * (t - 0.04 * k) / 0.7) * (k / 9),
                            0, 6 * yaw * late * (k / 9) + (2.5 * late * math.sin(TAU * (t - 0.05 * k) / 0.7) if side == "Back" else 0)))
    return P


def c_deathblow(t):
    """The deathblow lands on him from his stance break (PostureBreak's sag): the blade drives into his chest, he rears with
    the wings thrown up and wide, then crashes onto his chest, wings slamming out across the ground, head last. 1.6 s
    (CombatSettings Stun.DeathblowVictim); the server then ends him (Death) or he gathers himself up (the idle's own blend)."""
    P = Pose()
    rear = kv(t, [(0, 0), (0.12, 1.0, "o"), (0.45, 0.9), (0.85, 0.0, "i")])
    crash = kv(t, [(0, 0), (0.55, 0), (0.95, 1.0, "i"), (1.1, 0.92), (1.3, 1.0), (1.6, 1.0)])
    P.root += (0, 0, -0.025 * kv(t, [(0, 1.0), (0.12, 0.4), (0.5, 0.6), (0.95, 1.15, "i"), (1.6, 1.05)]))
    P.add("Root", (-9 * rear + 4 * crash, 0, 0))
    P.add("Spine3", (-5 * rear + 4 * crash, 0, 0))
    P.add("Neck1", (-18 * rear + 20 * crash, 0, kv(t, [(0, 0), (1.0, 0), (1.5, -6)])))
    P.add("Neck2", (-6 * rear + 9 * crash, 0, 0))
    P.add("Head", (-12 * rear + 10 * crash, 0, kv(t, [(0, 0), (1.05, 0), (1.5, 8)])))
    P.add("Jaw", (kv(t, [(0, 14), (0.1, 32), (0.6, 24), (1.0, 10), (1.6, 8)]), 0, 0))
    wings(P, kv(t, [(0, -15), (0.15, 74, "o"), (0.5, 66), (0.95, -30, "i"), (1.1, -24), (1.3, -30), (1.6, -28)]),
          spread=kv(t, [(0, -38), (0.15, -50), (0.95, -50), (1.6, -46)]), elbow=kv(t, [(0, -20), (0.15, -28), (0.95, -30), (1.6, -28)]),
          tip=kv(t, [(0, -10), (0.15, 12), (0.5, 8), (0.95, -10), (1.12, 6), (1.3, -4), (1.6, -2)]),
          droop=kv(t, [(0, 22), (0.15, 0), (0.95, 8), (1.6, 12)]), tipz=-6)
    tail(P, wave=lambda k: (kv(t, [(0, -1.2), (0.15 + 0.03 * k, 1.8), (0.95 + 0.04 * k, -2.4), (1.3, -1.8), (1.6, -2.0)]), 0,
                            kv(t, [(0, 0), (1.0, 0), (1.6, 1.2 + 0.2 * k)])))
    # the forepaws come off the ground as he rears (the short left foreleg cannot reach while he is up) and slam back down
    # with the crash; the hind feet hold
    up = seg(t, 0.03, 0.12) * (1 - seg(t, 0.8, 0.95))
    P.both("UpperArm", (-18 * up, 0, 0))
    P.both("Forearm", (-30 * up, 0, 0))
    plant(P, w=1 - up, paws=FORE)
    plant(P, paws=HIND)
    return P


def c_posture(t):
    """Stance broken: a jolt through him, then he sags on buckling legs, wings sprawling and head hanging, heaves twice, and
    gathers himself back up by the end."""
    P = Pose()
    sag = kv(t, [(0, 0), (0.15, 0.2), (0.7, 1.0, "o"), (1.8, 1.0), (2.5, 0.0)])
    jolt = kv(t, [(0, 0), (0.08, 1.0), (0.4, 0.0)])
    P.root += (0, 0, -0.025 * sag)
    P.add("Root", (5 * sag, 5 * jolt - 3 * sag, 2 * jolt))
    heave = math.sin(TAU * (t - 0.7) / 0.55) * seg(t, 0.7, 0.9) * (1 - seg(t, 1.6, 1.8))
    P.add("Spine3", (3 * sag - 1.5 * heave, 0, 0))
    P.add("Neck1", (14 * sag - 6 * jolt, 0, -8 * jolt))
    P.add("Neck2", (6 * sag, 0, 0))
    P.add("Head", (8 * sag - 10 * jolt, 0, 10 * jolt))
    P.add("Jaw", (14 * sag + 10 * jolt, 0, 0))
    lag = math.sin(TAU * (t - 0.8) / 0.55) * seg(t, 0.8, 1.0) * (1 - seg(t, 1.7, 1.9))
    wings(P, kv(t, [(0, 55), (0.1, 66), (0.7, -15), (1.8, -15), (2.5, 55)]) + 6 * heave + 2 * math.sin(TAU * t / 1.1) * seg(t, 0.6, 0.8),
          spread=kv(t, [(0, -25), (0.7, -38), (1.8, -38), (2.5, -25)]) + 3 * lag,
          elbow=kv(t, [(0, -10), (0.7, -20), (1.8, -20), (2.5, -10)]), tip=kv(t, [(0, 0), (0.1, 10), (0.7, -10), (1.8, -10), (2.5, 0)]) + 8 * lag,
          droop=kv(t, [(0, 15), (0.7, 22), (1.8, 22), (2.5, 15)]), tipz=-4)
    tail(P, wave=lambda k: (kv(t, [(0, 0), (0.15 + 0.03 * k, 2.0), (0.8, -1.2), (1.8, -1.2), (2.5, 0)]), 0, 0))
    plant(P)
    return P


def c_death(t):
    """He rears in pain with the wings thrown up, then collapses: the legs fold under him, he rolls onto his left side, the
    wings sprawl to the ground and the head drops last. Still from 2.2 s (DeathFadeAt 2.6)."""
    P = Pose()
    fall = kv(t, [(0, 0), (0.35, -0.2), (1.5, 1.0, "i"), (1.75, 0.94), (2.0, 1.0)])
    rear = kv(t, [(0, 0), (0.35, 1.0), (0.7, 0.0)])
    P.root += (0, 0, -0.10 * max(fall, 0))
    P.add("Root", (-12 * rear + 4 * max(fall, 0), 16 * max(fall, 0), 0))
    P.add("Spine3", (-4 * rear, 0, 0))
    P.add("Neck1", (-16 * rear + kv(t, [(0, 0), (0.7, 0), (1.9, 22, "i"), (2.05, 20), (2.2, 22)]), 0, kv(t, [(0, 0), (1.9, -6)])))
    P.add("Neck2", (kv(t, [(0, 0), (1.2, 8), (2.0, 12)]), 0, 0))
    P.add("Head", (-8 * rear + kv(t, [(0, 0), (1.6, 6), (2.1, 12)]), 0, 0))
    P.add("Jaw", (kv(t, [(0, 1.5), (0.3, 30), (0.9, 14), (2.0, 8), (2.2, 6)]), 0, 0))
    wings(P, kv(t, [(0, 55), (0.35, 72), (1.6, -28, "i"), (1.8, -24), (2.1, -30)]),
          spread=kv(t, [(0, -25), (0.35, -45), (1.6, -45)]), elbow=kv(t, [(0, -10), (0.35, -25), (1.6, -30)]),
          tip=kv(t, [(0, 0), (0.35, 10), (1.6, -6), (1.8, 4), (2.1, -4)]), droop=kv(t, [(0, 15), (0.35, 0), (1.6, 10)]), tipz=-6)
    tail(P, wave=lambda k: (kv(t, [(0, 0), (0.4, 1.2), (1.6 + 0.04 * k, -2.2), (2.1, -1.8)]), 0,
                            kv(t, [(0, 0), (1.2, 0), (2.2, (2.0 + 0.3 * k))])))
    # the legs give way: the paws leave their spots and fold under him as he settles on his belly
    fold = seg(t, 0.55, 1.45)
    P.both("UpperArm", (30 * fold, 0, 0))
    P.both("Forearm", (-70 * fold, 0, 0))
    P.both("ForePaw", (-30 * fold, 0, 0))
    P.both("Thigh", (-20 * fold, 0, 0))
    P.both("Shin", (55 * fold, 0, 0))
    P.both("HindPaw", (35 * fold, 0, 0))
    plant(P, w=(1 - seg(t, 0.08, 0.28)) * (1 - seg(t, 0.45, 1.0)), paws=FORE)  # the forepaws lift as he rears
    plant(P, w=1 - seg(t, 0.45, 1.0), paws=HIND)
    return P


BANK = 35.0  # the glide banks' roll, degrees: at 20 his wings read edge-on side-on across the lap (agy w29r, 11 Dec)


def spec(fn, length, loop, priority, contacts=(), on_ground=False, hidden=(), overlay=False, held=False):
    """on_ground: the whole clip is on the floor (Death's legs fold unplanted); otherwise a frame is on the ground when two
    or more paws are planted. held: a pose the player stares at, where the chin's skin may not sink (CHIN_SLACK)."""
    return {"fn": fn, "length": length, "loop": loop, "priority": priority, "contacts": list(contacts), "on_ground": on_ground, "hidden": list(hidden), "overlay": overlay, "held": held}


def clip_specs():
    return {
        "Idle": spec(c_idle, 5.2, True, "Idle", held=True),
        "Hover": spec(c_hover, 4.8, True, "Movement"),
        "FlyForward": spec(c_fly, 2.4, True, "Movement"),
        "FlyBankLeft": spec(lambda t: c_fly(t, 20.0), 2.4, True, "Movement"),
        "FlyBankRight": spec(lambda t: c_fly(t, -20.0), 2.4, True, "Movement"),
        "Glide": spec(c_glide, 2.4, True, "Movement"),
        "GlideBankLeft": spec(lambda t: c_glide(t, BANK), 2.4, True, "Movement"),
        "GlideBankRight": spec(lambda t: c_glide(t, -BANK), 2.4, True, "Movement"),
        "WalkForward": spec(c_walk, WALK[0], True, "Movement"),
        "RunForward": spec(c_lope, LOPE[0], True, "Movement"),
        "Takeoff": spec(c_takeoff, 1.3, False, "Movement"),
        "Land": spec(c_land, 1.6, False, "Movement", held=True),
        "Strike": spec(c_strike, 1.4, False, "Action", [0.5]),
        "WingSweep": spec(c_wingsweep, 2.6, False, "Action", [1.15]),
        "AzureTail": spec(c_azuretail, 2.4, False, "Action", [1.15]),
        "DescendingThunder": spec(c_thunder, 4.0, False, "Action", THUNDER),
        "Orbit": spec(c_orbit, 4.8, False, "Action", [1.0, 2.3]),
        "StormVanish": spec(c_vanish, 4.3, False, "Action", [2.7], hidden=[(1.7, 2.7)]),  # gone as lightning (WyrmEffects VANISH_OUT + 0.4)
        "HeavenlyBreathRun": spec(c_breath, 6.85, False, "Action", [2.0]),
        "PostureBreak": spec(c_posture, 2.5, False, "Action", on_ground=True, held=True),
        "HitLightFront": spec(lambda t: c_hit(t, "Front"), 0.7, False, "Action", overlay=True),
        "HitLightBack": spec(lambda t: c_hit(t, "Back"), 0.7, False, "Action", overlay=True),
        "HitLightLeft": spec(lambda t: c_hit(t, "Left"), 0.7, False, "Action", overlay=True),
        "HitLightRight": spec(lambda t: c_hit(t, "Right"), 0.7, False, "Action", overlay=True),
        "DeathblowVictim": spec(c_deathblow, 1.6, False, "Action", on_ground=True, held=True),
        "Death": spec(c_death, 2.6, False, "Action", on_ground=True, held=True),
    }


# Walk and lope travel per second at scale 1 (studs): the stance slides a paw `stride` back over `duty` of a cycle.
TRAVEL = {"WalkForward": WALK[1] / (WALK[2] * WALK[0]) * STUDS, "RunForward": LOPE[1] / (LOPE[2] * LOPE[0]) * STUDS}


# ------------------------------------------------------------------------------------------------ bake
def solve_leg(paw, Ap, S, target):
    """Two-bone IK: rotations (armature axes) for the upper and lower leg bones, on top of the parent's carried rest, that
    put the paw head on the target and keep the leg's bend plane. An out-of-reach target straightens the leg toward it."""
    a, k = LEGS[paw]
    e0 = Ap @ (HEAD[k] - HEAD[a])
    w0 = Ap @ (HEAD[paw] - HEAD[k])
    L1, L2 = np.linalg.norm(e0), np.linalg.norm(w0)
    n0 = unit(np.cross(e0, w0))
    d0 = e0 + w0
    side = 1.0 if np.dot(np.cross(n0, unit(d0)), e0) >= 0 else -1.0
    d = target - S
    D = min(max(np.linalg.norm(d), abs(L1 - L2) + 1e-6), L1 + L2 - 1e-6)
    dh = unit(d)
    n1 = unit(n0 - np.dot(n0, dh) * dh)
    A = math.acos(max(-1.0, min(1.0, (L1 * L1 + D * D - L2 * L2) / (2 * L1 * D))))
    u = dh * math.cos(A) + side * np.cross(n1, dh) * math.sin(A)
    v = unit(dh * D - L1 * u)
    Ra = frame(u, n1) @ frame(e0, n0).T
    Rk = frame(v, n1) @ frame(Ra @ w0, n1).T
    return Ra, Rk


def fk(P, t):
    """One frame of forward kinematics with the leg IK blended in: world rotation and head position of every bone."""
    order, parent, rw = RIG["order"], RIG["parent"], RIG["rw"]
    A, pos, basis, ik = {}, {}, {}, {}
    for b in order:
        p = parent[b]
        Ap = A[p] if p else np.eye(3)
        pos[b] = (pos[p] + Ap @ (HEAD[b] - HEAD[p])) if p else HEAD[b] + P.root
        v = P.turn.get(b, (0.0, 0.0, 0.0))
        fk_ = Ap @ E(b, v)
        if b in UPPER and P.feet.get(UPPER[b], (None, 0.0))[1] > 1e-4:
            paw = UPPER[b]
            target, wgt = P.feet[paw]
            Ra, Rk = solve_leg(paw, Ap, pos[b], target)
            ik[paw] = (Rk, wgt)
            A[b] = mslerp(fk_ @ Ap.T, Ra, wgt) @ Ap
        elif b in LOWER and LOWER[b] in ik:
            Rk, wgt = ik[LOWER[b]]
            A[b] = mslerp(Ap @ E(b, v) @ Ap.T, Rk, wgt) @ Ap  # own turn on top of the upper bone, in armature axes
        elif b in ik:
            A[b] = mslerp(fk_, A["Root"] @ E(b, v), ik[b][1])  # a planted paw keeps its attitude to the ground
        else:
            A[b] = fk_
        if b in P.world:
            A[b] = P.world[b] @ A[b]
        basis[b] = rw[b].T @ (Ap.T @ A[b]) @ rw[b]
    return {"t": round(t, 6), "basis": basis, "pos": pos, "feet": dict(P.feet), "root": P.root.copy(), "A": A}


SKULL = ("Neck3", "Neck4", "Head", "Jaw")


def on_ground(spec_, frame):
    return spec_.get("on_ground") or sum(1 for _, w in frame["feet"].values() if w >= 0.5) >= 2


def clearance(frame):
    return min(float(frame["pos"][b][2] - GROUND) for b in SKULL)


def head_clear(spec_, frame):
    """The skull's bones HEAD_CLEAR over the floor and, in a held pose, the chin's skin within CHIN_SLACK of it."""
    return clearance(frame) >= HEAD_CLEAR and (not spec_["held"] or over_floor(frame, "Jaw") >= -CHIN_SLACK)


def lifted(P, a):
    """The neck carries the head clear of the floor: nose up through Neck1 and Neck2 (negative X lifts), the head levelled."""
    P.add("Neck1", (-0.55 * a, 0, 0))
    P.add("Neck2", (-0.3 * a, 0, 0))
    P.add("Head", (-0.15 * a, 0, 0))
    return P


# The follow-through pass (creator reference, 10 Dec: a shark rig whose spine and tail bones each damped-track the bone ahead,
# so the head drags the body behind it). Baked as rotation only: each chain bone takes its driver's world turn from a
# moment earlier (later, for a leading chain), one more step per bone, so a turn of the body runs down the chain.
# chain: (driver bone, bones in order out from it, seconds per bone (negative leads), influence at the first and last bone
# (the shark video ramps it down the chain), which clips: "all", or "travel" = Movement clips that travel (not Hover: a
# hovering head holds its aim))
REST_SKEW = 3.7  # degrees of humerus turn that level the rig's two wings
FOLLOW = (
    ("Hips", ["Tail%d" % k for k in range(1, 10)], 0.05, (0.35, 0.95), "all"),  # the tail answers late, more so to the tip
    ("Spine3", ["Neck1", "Neck2", "Neck3", "Neck4", "Head"], -0.04, (0.6, 0.6), "travel"),  # in flight the head turns first
    ("L_Wing1", ["L_Wing2", "L_Wing3"], 0.07, (0.5, 0.7), "all"),  # the hand trails the arm's beat, under 15 % (Codex, 11 Dec)
    ("R_Wing1", ["R_Wing2", "R_Wing3"], 0.07, (0.5, 0.7), "all"),
)


def posed(spec_, t, cache):
    """The clip's pose at t with the follow-through turns laid on."""
    P = spec_["fn"](t)
    # the rig's rest pose holds the left wing 7 deg lower than the right (11 Dec): -3.7 on both humeri lifts the left and
    # lowers the right, in every clip
    P.add("L_Wing1", (0, -REST_SKEW, 0)); P.add("R_Wing1", (0, -REST_SKEW, 0))
    L = spec_["length"]

    def driver(b, tt):
        tt = tt % L if spec_["loop"] else min(max(tt, 0.0), L)
        key = round(tt, 5)
        if key not in cache:
            cache[key] = fk(spec_["fn"](tt), tt)["A"]
        return cache[key][b]

    for drv, chain, step, (w0, w1), which in FOLLOW:
        if which == "travel" and (spec_["priority"] != "Movement" or spec_["fn"] is c_hover):
            continue
        now = driver(drv, t)
        prev = np.eye(3)
        for n, b in enumerate(chain, 1):
            c = driver(drv, t - n * step) @ now.T  # the driver's turn over this bone's delay, in world axes
            P.world[b] = mslerp(np.eye(3), c @ prev.T, w0 + (w1 - w0) * (n - 1) / max(1, len(chain) - 1))
            prev = c
    return P


def over_floor(frame, b):
    """How far bone b's skin underside is over the floor (rig units): its skin points (rest offsets from the head) turned with
    the bone; the bone's head itself where there are none."""
    if b in TAIL[2:]:  # the tail lies on one depth: per-bone skin is too uneven (fins, rump) to lay a smooth line on
        return float(frame["pos"][b][2] - GROUND) + SOLE - TAIL_DEPTH
    pts = UNDERSIDE.get(b)
    low = float(np.min((frame["A"][b] @ pts.T)[2])) if pts is not None else 0.0
    return float(frame["pos"][b][2] - GROUND) + SOLE + low


def tail_clear(frame):
    return min(over_floor(frame, b) for b in TAIL)


def tail_up(P, lifts):
    """Turns each tail joint up by its lift (+X lifts)."""
    for b, a in zip(TAIL, lifts):
        P.add(b, (a, 0, 0))
    return P


def tail_solve(spec_, t, cache):
    """Base to tip, the lift at each tail joint that sets the next bone's skin on the floor: the tail bends where it meets the
    floor and lies along it. A bone under the floor in the clip's pose is laid on it (raised, or lowered back after a lift
    above it); a bone over it is left alone."""
    lifts = [0.0] * len(TAIL)
    height = lambda k: over_floor(fk(tail_up(posed(spec_, t, cache), lifts), t), TAIL[k])
    clear = lambda k: height(k) >= 0.0
    touching = [height(k) < 0.0 for k in range(len(TAIL))]
    for k in range(1, len(TAIL)):
        if touching[k] and height(k) > 0.0:  # floated up by a lift above it: lower it back onto the floor
            j, base, lo, hi = k - 1, lifts[k - 1], -TAIL_CAP, 0.0
            for _ in range(14):
                mid = 0.5 * (lo + hi)
                lifts[j] = base + mid
                lo, hi = (lo, mid) if clear(k) else (mid, hi)
            lifts[j] = base + hi
            continue
        for j in (k - 1, k - 2, k - 3):  # the joint above the bone first; what it cannot give, the joints above it
            if j < 0 or clear(k):
                break
            base, lo, hi = lifts[j], 0.0, TAIL_CAP - lifts[j]
            lifts[j] = base + hi
            if not clear(k):
                continue
            for _ in range(14):
                mid = 0.5 * (lo + hi)
                lifts[j] = base + mid
                lo, hi = (lo, mid) if clear(k) else (mid, hi)
            lifts[j] = base + hi
    return lifts


def turned(P, turns):
    for b, v in turns.items():
        P.add(b, tuple(v))
    return P


def wing_solve(spec_, t, cache):
    """Per side, Wing2's and Wing3's skin on or over the floor: each folds first at its own joint, then at the joints above
    it, each turned along the direction that raises it fastest (found by trial), as far as the floor needs and the joint's
    LIMIT allows. Returns {joint: turn in degrees}."""
    turns = {}
    frame = lambda: fk(turned(posed(spec_, t, cache), turns), t)
    for side in "LR":
        chain = [side + "_Wing1", side + "_Wing2", side + "_Wing3"]
        for k in (1, 2):
            for joint in chain[k::-1]:
                f = frame()
                if over_floor(f, chain[k]) >= 0.0:
                    break
                base, g = np.array(turns.get(joint, (0.0, 0.0, 0.0))), np.zeros(3)
                for ax in range(3):
                    for sg in (1.0, -1.0):
                        turns[joint] = base + sg * 2.0 * np.eye(3)[ax]
                        g[ax] += sg * over_floor(frame(), chain[k])
                d = unit(g)
                cap = max(0.0, min(WING_CAP, LIMIT[joint] - 2.0 - angle_of(f["basis"][joint])))
                turns[joint] = base + cap * d
                if over_floor(frame(), chain[k]) < 0.0:
                    continue
                lo, hi = 0.0, cap
                for _ in range(14):
                    mid = 0.5 * (lo + hi)
                    turns[joint] = base + mid * d
                    lo, hi = (lo, mid) if over_floor(frame(), chain[k]) >= 0.0 else (mid, hi)
                turns[joint] = base + hi * d
    return turns


def eased(raw, span):
    """A per-frame need widened and smoothed over span frames a side, never below the need itself."""
    if not any(raw):
        return list(raw)
    wide = [max(raw[max(0, i - span):i + span + 1]) for i in range(len(raw))]
    out = [sum(wide[max(0, i - span):i + span + 1]) / len(wide[max(0, i - span):i + span + 1]) for i in range(len(wide))]
    return [max(a, b) for a, b in zip(out, raw)]


def bake(spec_):
    """Pass 1 finds, per frame on the ground, the neck lift that keeps the skull HEAD_CLEAR over the floor (the ground is a
    contact, like a planted paw), widened and smoothed so it eases in before the dip and out after; and the tail lifts
    (tail_solve) that lay the tail along the floor, with a rebound as each bone lands. Pass 2 bakes with both."""
    length = spec_["length"]
    n = int(round(length * FPS)) + 1
    times = [min(i / FPS, length) for i in range(n)]
    for c in spec_["contacts"]:
        if all(abs(c - t) > 1e-6 for t in times):
            times.append(c)
    times.sort()
    raw, raw_tail, raw_wing, cache, landed, aloft = [], [], [], {}, {}, set()
    for t in times:
        f = fk(posed(spec_, t, cache), t)
        raw_tail.append(tail_solve(spec_, t, cache) if on_ground(spec_, f) and tail_clear(f) < 0.0 else [0.0] * len(TAIL))
        raw_wing.append(wing_solve(spec_, t, cache) if on_ground(spec_, f) and min(over_floor(f, b) for b in WINGS) < 0.0 else {})
        for k in list(range(1, len(TAIL))) + list(WINGS):  # when each tail and wing bone first comes down onto the floor
            if over_floor(f, TAIL[k] if isinstance(k, int) else k) >= 0.0:
                aloft.add(k)
            elif k in aloft and k not in landed and on_ground(spec_, f) and not spec_["loop"]:
                landed[k] = t
        need = 0.0
        if on_ground(spec_, f) and not head_clear(spec_, f):
            lo, hi = 0.0, 80.0
            for _ in range(24):
                mid = 0.5 * (lo + hi)
                if not head_clear(spec_, fk(lifted(posed(spec_, t, cache), mid), t)):
                    lo = mid
                else:
                    hi = mid
            need = hi
        raw.append(need)
    lift = eased(raw, int(round(LIFT_EASE * FPS)))
    # the floor solve is smooth in time as it stands (no per-joint easing: mixing raised and lowered joints across frames
    # arches the tail); each bone rebounds off the floor once as it lands and settles in about 0.4 s
    lagged = [[r[k] + (max(0.0, settle(t - landed[k + 1])) if k + 1 in landed else 0.0) for k in range(len(TAIL))]
              for r, t in zip(raw_tail, times)]
    for turns, t in zip(raw_wing, times):  # a wing that lands rebounds once along its own fold
        for b in WINGS:
            if b in landed and b in turns and np.any(turns[b]):
                turns[b] = np.array(turns[b]) + max(0.0, settle(t - landed[b])) * unit(np.array(turns[b]))
    frames = []
    for i, (t, a) in enumerate(zip(times, lift)):
        P = turned(posed(spec_, t, cache), raw_wing[i])
        if a > 0:
            lifted(P, a)
        lag = lagged[i]
        if any(lag):
            tail_up(P, lag)
        frames.append(fk(P, t))
    return frames


GROUND = min(HEAD[p][2] for p in PAWS)
BODY_UP = {b: m.T @ np.array([0.0, 0.0, 1.0]) for b, m in fk(Pose(), 0.0)["A"].items()}  # each bone's frame: the rig's up at rest
LIFT_EASE = 0.15  # seconds the neck's ground-clearing lift leads and trails the dip
HEAD_CLEAR = 0.04  # rig units (0.2 studs at scale 1): a working allowance for the skull's underside below the jaw bone, to
# confirm on the review renders (no mesh in this numpy bake)
TAIL = ["Tail%d" % k for k in range(1, 10)]
TAIL_CAP = 30.0  # degrees of lift one tail joint may take
WING_CAP = 60.0  # degrees one wing joint may fold toward the floor's surface
WINGS = ("L_Wing2", "L_Wing3", "R_Wing2", "R_Wing3")  # s a bone out from the base: a tail let up from the floor settles tip last (0.36 s behind at Tail9)
GAME_SCALE = 5.8  # BossRoster: Skarn's scale in game
UNDERSIDE = {b: np.array(v) for b, v in json.loads((HERE / "data" / "underside.json").read_text()).items()} if (HERE / "data" / "underside.json").exists() else {}  # wyrm_underside.py
TAIL_DEPTH = float(np.median([-v[:, 2].min() for b, v in UNDERSIDE.items() if b in TAIL])) if UNDERSIDE else 0.0
CHIN_SLACK = 1.0 / (STUDS * GAME_SCALE)  # whiskers may brush 1 stud into the floor (orchestrator, 20 Dec)
SOLE = 0.035  # the soles sit this far under the paw bones: the floor the skin rests on (wyrm_review draws its plane here too)
FLOOR_SINK = 0.1 / (STUDS * GAME_SCALE)  # rig units: no tail bone more than 0.1 studs under the floor in game (orchestrator, 20 Dec)
LIMIT = {"Root": 400, "L_Wing1": 105, "R_Wing1": 105, "L_Wing2": 70, "R_Wing2": 70, "L_Wing3": 60, "R_Wing3": 60,
         "L_UpperArm": 75, "R_UpperArm": 75, "L_Forearm": 100, "R_Forearm": 100, "L_Thigh": 75, "R_Thigh": 75,
         "L_Shin": 90, "R_Shin": 90, "L_ForePaw": 75, "R_ForePaw": 75, "L_HindPaw": 75, "R_HindPaw": 75}
# (a planted paw keeps its attitude to the ground, so its turn on the shin or forearm grows with the leg's swing)


WING_STROKE = 40.0  # deg: the least Wing1 stroke over any airborne run (creator, 11 Dec 12:58: "skarn's wings should always
WING_WINDOW = 1.6  # s: two-thirds of the slowest (2.4 s) beat, so every window holds a whole down- or upstroke
WING_STILL = 0.15  # be flapping if he is midair"); s: the longest an airborne Wing1 may turn under 5 deg/s
# What the eye reads (w36, 14 Dec: the Orbit dive passed the two above yet read as held in game): the wrist's elevation seen
# from the shoulder, in the body's frame. Over any 1.2 s (half the gait's beat) it must stroke SEEN_STROKE (the Glide, the
# lightest beat, does 29; the held Orbit did 25), and it may never turn under SEEN_RATE for longer than SEEN_STILL.
SEEN_WINDOW, SEEN_STROKE, SEEN_RATE, SEEN_STILL = 1.2, 28.0, 15.0, 0.4


def wing_runs(spec_, frames):
    """The airborne runs (fewer than two paws planted, outside the clip's hidden spans) of at least 0.3 s, as frame lists."""
    runs, cur = [], []
    for f in frames:
        if not on_ground(spec_, f) and not any(a <= f["t"] <= b for a, b in spec_.get("hidden", ())):
            cur.append(f)
        else:
            runs.append(cur)
            cur = []
    runs.append(cur)
    return [r for r in runs if r and r[-1]["t"] - r[0]["t"] >= 0.3]


def seen_elevation(f, side):
    """The wrist's elevation from the shoulder, degrees, in the frame of the bone the wing hangs from (the body's up at rest)."""
    par = RIG["parent"][side + "_Wing1"]
    v = f["A"][par].T @ (f["pos"][side + "_Wing3"] - f["pos"][side + "_Wing1"])
    return math.degrees(math.asin(float(v @ BODY_UP[par]) / float(np.linalg.norm(v))))


def wing_check(spec_, frames):
    """Per airborne run and wing: (start, end, side, stroke deg, longest still s), and the problems among them."""
    rows, problems = [], []
    if spec_.get("overlay"):  # keys the chest only: the gait's beat runs on underneath
        return rows, problems
    for run in wing_runs(spec_, frames):
        for side in ("L", "R"):
            ms = [f["basis"][side + "_Wing1"] for f in run]
            # the weakest stretch: the least stroke in any WING_WINDOW of the run (a whole short run counts as one)
            n = max(1, min(len(ms), int(round(WING_WINDOW * FPS)) + 1))
            stroke = min(max(angle_of(ms[i].T @ ms[j]) for i in range(k, k + n) for j in range(i + 1, k + n))
                         for k in range(0, len(ms) - n + 1)) if n > 1 else 0.0
            longest = still = 0.0
            for a, b, fa, fb in zip(ms, ms[1:], run, run[1:]):
                dt = fb["t"] - fa["t"]
                still = still + dt if angle_of(a.T @ b) / dt < 5 else 0.0
                longest = max(longest, still)
            seen = [seen_elevation(f, side) for f in run]
            n = max(1, min(len(seen), int(round(SEEN_WINDOW * FPS)) + 1))
            sstroke = min(max(seen[k:k + n]) - min(seen[k:k + n]) for k in range(0, len(seen) - n + 1))
            sstill = held = 0.0
            for a, b, fa, fb in zip(seen, seen[1:], run, run[1:]):
                held = held + (fb["t"] - fa["t"]) if abs(b - a) / (fb["t"] - fa["t"]) < SEEN_RATE else 0.0
                sstill = max(sstill, held)
            if sstroke < SEEN_STROKE or sstill > SEEN_STILL + 1e-6:
                problems.append("airborne %.2f-%.2f %s wing reads still: wrist strokes %.0f deg a %.1f s, still %.2f s (needs %d, %.1f s)"
                                % (run[0]["t"], run[-1]["t"], side, sstroke, SEEN_WINDOW, sstill, SEEN_STROKE, SEEN_STILL))
            rows.append((run[0]["t"], run[-1]["t"], side, stroke, longest))
            if stroke < WING_STROKE or longest > WING_STILL + 1e-6:
                problems.append("airborne %.2f-%.2f %s wing strokes %.0f deg, still %.2f s (needs %d deg, %.2f s)"
                                % (run[0]["t"], run[-1]["t"], side, stroke, longest, WING_STROKE, WING_STILL))
    return rows, problems


def check(name, spec_, frames):
    problems, stats = [], {}
    problems += wing_check(spec_, frames)[1]
    for b in RIG["order"]:
        peak = max(angle_of(f["basis"][b]) for f in frames)
        stats[b] = round(peak, 2)
        if peak > LIMIT.get(b, 45):
            problems.append("%s peaks %.1f deg (limit %d)" % (b, peak, LIMIT.get(b, 45)))
        for f in frames:
            m = f["basis"][b]
            if abs(np.linalg.det(m) - 1) > 1e-6 or np.abs(m.T @ m - np.eye(3)).max() > 1e-6:
                problems.append("%s not a rotation at %.3f" % (b, f["t"]))
                break
    # the jaw turns on its hinge (local X, + opens) between rest, where the cut skin's lips meet, and the 40 deg it is built for
    jaw = [math.degrees(math.atan2(f["basis"]["Jaw"][2][1], f["basis"]["Jaw"][1][1])) for f in frames]
    stats["jaw_open_deg"] = [round(min(jaw), 2), round(max(jaw), 2)]
    if min(jaw) < -0.25 or max(jaw) > 40.25:
        problems.append("Jaw opens %.1f..%.1f deg (rest 0 to 40)" % (min(jaw), max(jaw)))
    # planted paws: how far each misses its target (an out-of-reach target straightens the leg)
    worst = (0.0, None, None)
    for f in frames:
        for paw, (target, w) in f["feet"].items():
            if w >= 0.999:
                miss = float(np.linalg.norm(f["pos"][paw] - target))
                if miss > worst[0]:
                    worst = (miss, paw, f["t"])
    stats["paw_miss_studs"] = [round(worst[0] * STUDS, 3), worst[1], worst[2]]
    if worst[0] * STUDS > 0.08:
        problems.append("%s misses its planted spot by %.3f studs at %.2f" % (worst[1], worst[0] * STUDS, worst[2]))
    # a still planted target must hold the paw still (no slide)
    slide = (0.0, None, None)
    for f0, f1 in zip(frames, frames[1:]):
        for paw in PAWS:
            a, b = f0["feet"].get(paw), f1["feet"].get(paw)
            if a and b and a[1] >= 0.999 and b[1] >= 0.999 and np.linalg.norm(a[0] - b[0]) < 1e-9:
                d = float(np.linalg.norm(f1["pos"][paw] - f0["pos"][paw]))
                if d > slide[0]:
                    slide = (d, paw, f1["t"])
    stats["paw_slide_studs"] = [round(slide[0] * STUDS, 4), slide[1], slide[2]]
    if slide[0] * STUDS > 0.02:
        problems.append("%s slides %.3f studs at %.2f" % (slide[1], slide[0] * STUDS, slide[2]))
    # pops: a path that kinks sharply between frames
    for b in ("Head", "L_Wing3", "R_Wing3", "Tail9"):
        worst_j, at = 0.0, None
        for i in range(1, len(frames) - 1):
            a, c, d = frames[i - 1]["pos"][b], frames[i]["pos"][b], frames[i + 1]["pos"][b]
            jerk = np.linalg.norm(a - 2 * c + d)
            speed = max(np.linalg.norm(c - a), np.linalg.norm(d - c))
            if jerk > 0.75 * speed and jerk > 0.006 and jerk > worst_j:
                worst_j, at = jerk, frames[i]["t"]
        stats["pop_" + b] = [round(float(worst_j), 4), at]
    # nothing sinks: the neck and skull stay above the ground he stands on (the rest paws' lowest height). HEAD_CLEAR is the
    # jaw bone's height over the bottom of the skull, so a head laid on the ground reads HEAD_CLEAR, not zero.
    grounded = [f for f in frames if on_ground(spec_, f)]  # aloft there is no ground to hit
    low = min(((float(f["pos"][b][2] - GROUND), f["t"], b) for f in grounded for b in ("Neck3", "Neck4", "Head", "Jaw")),
              default=(1.0, None, None))
    stats["head_clear_studs"] = [round(low[0] * STUDS, 3), low[2], low[1] and round(low[1], 3)]
    if low[0] < HEAD_CLEAR:
        problems.append("%s sinks to %.3f studs over the ground at %.2f (needs %.2f)" % (low[2], low[0] * STUDS, low[1], HEAD_CLEAR * STUDS))
    # the tail's skin lies on the floor, never through it (20 Dec: 15 clips put Tail9 up to 9 studs under); wings and jaw reported
    for key, bones in (("tail", TAIL), ("wing", ("L_Wing2", "L_Wing3", "R_Wing2", "R_Wing3")), ("jaw", ("Jaw",))):
        low = min(((over_floor(f, b), f["t"], b) for f in grounded for b in bones), default=(1.0, None, None))
        under = sum(1 for f in grounded if min(over_floor(f, b) for b in bones) < -FLOOR_SINK)
        stats[key + "_floor_studs"] = [round(low[0] * STUDS * GAME_SCALE, 2), low[2], low[1] and round(low[1], 3), under]
        if key == "tail" and under:
            problems.append("%s %.2f studs under the floor at %.2f (%d frames past 0.1)" % (low[2], -low[0] * STUDS * GAME_SCALE, low[1], under))
    if spec_["loop"]:
        seam = max(angle_of(frames[0]["basis"][b].T @ frames[-1]["basis"][b]) for b in RIG["order"])
        seam_root = float(np.linalg.norm(frames[0]["root"] - frames[-1]["root"])) * STUDS
        stats["seam"] = [round(seam, 4), round(seam_root, 5)]
        if seam > 0.05 or seam_root > 0.002:
            problems.append("loop seam %.3f deg, %.4f studs" % (seam, seam_root))
    return stats, problems


def write(name, spec_, frames):
    OUT.mkdir(parents=True, exist_ok=True)
    moving = [b for b in RIG["order"] if any(angle_of(f["basis"][b]) > 1e-4 for f in frames)]
    if "Root" not in moving and any(np.linalg.norm(f["root"]) > 1e-9 for f in frames):
        moving.insert(0, "Root")
    root_rw = RIG["rw"]["Root"]
    data = {"name": name, "phase": 1, "length": spec_["length"], "loop": spec_["loop"], "priority": spec_["priority"],
            "contacts": spec_["contacts"], "fps": FPS, "bones": moving, "travel": TRAVEL.get(name),
            "frames": [{"t": f["t"], "q": {b: [round(float(x), 6) for x in quat(f["basis"][b])] for b in moving},
                        "root": [round(float(x), 5) for x in (root_rw.T @ f["root"]) * STUDS]} for f in frames]}
    (OUT / (name + ".json")).write_text(json.dumps(data))
    return len(moving)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("mode", choices=["bake"])
    ap.add_argument("--clips", default="")
    a = ap.parse_args()
    specs = clip_specs()
    want = [c for c in a.clips.split(",") if c] or list(specs)
    bad = 0
    for name in want:
        s = specs[name]
        frames = bake(s)
        stats, problems = check(name, s, frames)
        moving = write(name, s, frames)
        bad += bool(problems)
        top = sorted(((v, k) for k, v in stats.items() if isinstance(v, float) and k != "Root"), reverse=True)[:4]
        extra = {k: v for k, v in stats.items() if not isinstance(v, float)}
        print("%s %-18s %5.2fs %2d bones  peak %s  %s  %s" % ("FIX" if problems else "OK ", name, s["length"], moving,
              ", ".join("%s %.0f" % (k, v) for v, k in top), json.dumps(extra), "; ".join(problems)))
    raise SystemExit(1 if bad else 0)


if __name__ == "__main__":
    main()
