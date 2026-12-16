"""Venerable Baize's authored clips, keyed on the skin bones of its quadruped rig (pure Python and numpy; no Blender).

    python tools/animation/baize/baize_clips.py bake                       # phase 1 -> work/baize_anim/bake_p1/<Clip>.json
    python tools/animation/baize/baize_clips.py bake --phase 2             # phase 2's own legs (gaits and Idle)
    python tools/animation/baize/baize_clips.py bake --clips WalkForward   # one clip

Why: until now Baize only had BossBones' procedural trot (CreatureBones quadruped()), whose legs swing against ground
speed with nothing planted, so the beast slides across its court as the Titan did before T11 (BAIZE_ANIM_AUDIT.md).

Rig: data/rest_p<n>.json, dumped by tools/animation/wu/wu_rest.py from work/boss_import/baize_p<n>/rig. Blender axes:
+X the beast's left, -Y its front, +Z up; rig units. The solver is the Titan's (titan_clips: fk, set_world, the turn
convention): a bone's own turn applies about world axes at its joint after its parents have posed, and each frame's turn
becomes the bone's basis rotation, the Roblox Bone.Transform.

The sculpt was skinned mid-stride: staggered paws, the right shoulder blade splayed out, the head turned 46 degrees to
its left. Every clip starts from BASE, which turns the neck forward and sets both shoulder joints on one symmetric
footing, so the gaits and attacks share one stance.

The joint rule (creator, 5 Dec 2026): limbs only rotate. Root alone translates (the bob, the crouch, the drop), so
nothing stretches or leaves its socket. Each leg is three segments; the paw segment (ForePaw, HindPaw) is set from the
planted ball, then upper and middle are solved as a two-bone chain whose elbow (back) or stifle (forward) follows POLE.

Gaits: a lateral-sequence walk (left hind, left fore, right hind, right fore, a quarter cycle apart), a rotary gallop
with a gathered and an extended suspension, a heavier back-walk, sidesteps and turns on the spot. A planted ball rides
exactly with the ground running back under the beast; check() fails any frame that slips past SLIP_MAX.

The 12 principles, as applied:
- anticipation and staging: every attack loads the other way first (the weight rocks back before the swipe, the head
  drops and the jaw gapes before the lunge, the haunches coil before the pounce) and holds that read briefly;
- squash and stretch within the joint rule: Root dips as weight lands and the spine flexes and extends in the gallop;
- slow in, slow out on all keys; releases ease in (accelerate) to contact, follow-throughs ease out;
- follow-through and overlap: the head trails the neck (LAG), the tail carries a wave that runs root to tip;
- arcs: paws travel on Hermite arcs, the claw sweep on a curve in front of the chest;
- secondary action: breathing, head turns, tail sway, the jaw's small chew;
- timing: contacts match BossAttackCatalog (FeralClaws 0.9, RidgeMaw 1.15, MeteorPounce 2.1);
- exaggeration: a predator's speed: short, explosive releases after held loads;
- solid drawing and appeal: pose stills from three-quarter and side views before upload (B2).
"""
import argparse
import json
import math
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.path.insert(0, str(ROOT / "tools" / "animation" / "titan"))
import titan_clips as tc  # noqa: E402  (the shared solver)
from titan_clips import T, angle_of, fk, minrot, quat, rot, sample, set_world, smooth, turn  # noqa: E402

FPS = 30
# Studs at scale 1 per rig unit. From the fitted P1 hitbox (BossBodies.BaizeP1Sculpt: forepaw capsule ends at x 2.1 and
# 1.63 against bone x 0.408 and 0.352): about 5. Provisional until B5 reads the skin's toe bones in Studio; only the
# gait rates depend on it.
STUDS_PER_UNIT = 5.0
# Measured in Studio (t8paw, 11 Dec: the four idle toes fitted to Idle's footing, residual 0.001 studs). Phase 1 is
# 5.5 studs per rig unit at scale 1, not 5.0, and the RootPart the server turns him about stands at rig (-0.012, -0.289),
# 0.43 units ahead of the Root bone the turn clips used to pivot on. Phase 2's template, read in Studio in template space
# (where BossSkin binds the actor root), also fits 5.5, with the root at rig (0.0074, -0.0434); the same read gives phase 1's
# probe values back to 0.001 studs.
MEASURED = {1: {"studs_per_unit": 5.5, "turn_pivot": (-0.012, -0.289)}, 2: {"studs_per_unit": 5.5, "turn_pivot": (0.0074, -0.0434)}}
SLIP_MAX = 0.003
SINK_MAX = 0.004
PHASE = 1
GROUND = 0.0
BALL_Z = {}


def load_rig(phase):
    data = json.loads((HERE / "data" / ("rest_p%d.json" % phase)).read_text())
    bones = data["bones"]
    rel, wrest, head = {}, {}, {}
    for b in bones:
        m = np.array(b["matrix_local"])[:3, :3]
        u, _, vt = np.linalg.svd(m)
        wrest[b["name"]] = u @ vt
        head[b["name"]] = np.array(b["matrix_local"])[:3, 3]
    for b in bones:
        p = b["parent"]
        rel[b["name"]] = (wrest[p].T if p else np.eye(3)) @ wrest[b["name"]]
    order = [b["name"] for b in bones]
    parent = {b["name"]: b["parent"] for b in bones}
    off = {n: (wrest[parent[n]].T @ (head[n] - head[parent[n]]) if parent[n] else np.zeros(3)) for n in order}
    children = {n: [c for c in order if parent[c] == n] for n in order}
    return {"order": order, "parent": parent, "rel": rel, "wrest": wrest, "head": head, "off": off,
            "children": children}


def rig():
    return tc.rig()


def use_phase(phase):
    global PHASE, GROUND, BALL_Z
    PHASE = phase
    tc.RIG = load_rig(phase)
    H = tc.RIG["head"]
    GROUND = float(H["Root"][2])
    BALL_Z = {"F": (H["L_ForeToes"][2] + H["R_ForeToes"][2]) / 2, "H": (H["L_HindToes"][2] + H["R_HindToes"][2]) / 2}


# ------------------------------------------------------------------------------------------------ legs
LEGS = {"LF": ("L_UpperArm", "L_Forearm", "L_ForePaw", "L_ForeToes"), "RF": ("R_UpperArm", "R_Forearm", "R_ForePaw", "R_ForeToes"),
        "LH": ("L_Thigh", "L_Shin", "L_HindPaw", "L_HindToes"), "RH": ("R_Thigh", "R_Shin", "R_HindPaw", "R_HindToes")}
ORDER = ("LH", "LF", "RH", "RF")
SIDE = {"LF": 1.0, "LH": 1.0, "RF": -1.0, "RH": -1.0}
# The elbow points back and a little out; the stifle forward and up (body frame, carried by Spine4 or Hips). Up, so a
# leg tucked forward in the gallop (its reach line pointing forward and down) never lies along its pole and flips.
POLE = {"F": (0.15, 1.0, 1.0), "H": (0.1, -1.0, 0.5)}  # the elbow bends back and up, never down under the wrist
CHAIN_PARENT = {"F": "Spine4", "H": "Hips"}
# Paw segment direction from the ball up to the wrist or hock at stance (body frame): the wrist stands almost over the
# ball, the hock well behind it (digitigrade hind foot).
CANON = {"F": (0.0, 0.12, 1.0), "H": (0.0, 0.45, 1.0)}
# Neutral footing (x mirrored by side, y, rig units): paws under the shoulders and hips with some slack in every leg.
# The sculpt's right shoulder blade is 0.38 long against the left's 0.29 and splays out, so the right forepaw stands wider.
NEUTRAL = {1: {"LF": (0.30, -0.56), "RF": (-0.34, -0.56), "LH": (0.13, 0.17), "RH": (-0.13, 0.17)},
           2: {"LF": (0.45, -0.66), "RF": (-0.44, -0.64), "LH": (0.22, 0.30), "RH": (-0.22, 0.30)}}  # phase 2 stands wide
def spu():
    return MEASURED.get(PHASE, {}).get("studs_per_unit", STUDS_PER_UNIT)


def kind(leg):
    return leg[1]


def neutral_ball(leg):
    x, y = NEUTRAL[PHASE][leg]
    return np.array([x, y, BALL_Z[kind(leg)]])


def body_frame(world, name):
    return world[name] @ rig()["wrest"][name].T


def ik2(own, root_d, upper, mid, end, target, end_world, pole_world):
    """tc.two_bone with an explicit pole: the middle joint bends toward pole_world (the rest legs are nearly straight,
    so their own bend side is not to be trusted). Returns how far short it fell and the reach fraction used."""
    world, pos = fk(own, root_d)
    A, B, C = pos[upper], pos[mid], pos[end]
    l1, l2 = np.linalg.norm(B - A), np.linalg.norm(C - B)
    v = target - A
    dist = float(np.linalg.norm(v))
    reach = l1 + l2
    short = max(0.0, dist - (reach - 1e-4))
    d = min(max(dist, abs(l1 - l2) + 1e-4), reach - 1e-4)
    e = v / np.linalg.norm(v)
    n = np.array(pole_world, float)
    n = n - np.dot(n, e) * e
    n /= np.linalg.norm(n)
    ca = (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d)
    a = math.acos(max(-1.0, min(1.0, ca)))
    B2 = A + l1 * (math.cos(a) * e + math.sin(a) * n)
    C2 = A + d * e
    R1 = minrot(B - A, B2 - A)
    R2 = minrot(R1 @ (C - B), C2 - B2)
    Wu_, Wm_ = R1 @ world[upper], R2 @ R1 @ world[mid]
    set_world(own, world, upper, Wu_)
    world, _ = fk(own, root_d)  # a chain may skip a bone (the upper arm rides the scapula), so re-pose before mid
    set_world(own, world, mid, Wm_)
    world[mid] = Wm_
    set_world(own, world, end, end_world)
    return short, dist / reach


def paw_pose(leg, ball, yaw=0.0, roll=0.0, curl=0.0):
    """Wrist or hock target and the paw and toe world rotations for a ball at `ball`, turned `yaw` about the vertical
    and rolled `roll` degrees (the wrist or hock tips forward over the toes, the pad behind the ball lifts)."""
    R = rig()
    _, _, paw, toes = LEGS[leg]
    Q = rot(2, yaw) @ rot(0, roll)
    c = np.array(CANON[kind(leg)], float)
    c = Q @ (c / np.linalg.norm(c))
    seg = R["head"][paw] - R["head"][toes]
    joint = ball + c * float(np.linalg.norm(seg))
    pw = minrot(seg, c) @ R["wrest"][paw]
    tw = rot(2, yaw) @ rot(0, curl) @ R["wrest"][toes]
    return joint, pw, tw


# The foreleg's upper arm (0.11) is far shorter than its forearm (0.27): solved as a two-bone chain it flips through
# 170 degrees as the paw passes under the shoulder. So the foreleg is solved from the scapula to the elbow, the upper
# arm riding the blade at its rest angle: segments of about 0.33 and 0.27, and the blade slides as a cat's does.
CHAIN_UPPER = {"LF": "L_Scapula", "RF": "R_Scapula"}


def plant(own, root_d, leg, ball, yaw=0.0, roll=0.0, curl=0.0):
    upper, mid, paw, toes = LEGS[leg]
    upper = CHAIN_UPPER.get(leg, upper)
    world, _ = fk(own, root_d)
    joint, pw, tw = paw_pose(leg, ball, yaw, roll, curl)
    body = body_frame(world, CHAIN_PARENT[kind(leg)])
    p = np.array(POLE[kind(leg)], float)
    p[0] *= SIDE[leg]
    short, ext = ik2(own, root_d, upper, mid, paw, joint, pw, body @ p)
    world, _ = fk(own, root_d)
    set_world(own, world, toes, tw)
    return short, ext


# ------------------------------------------------------------------------------------------------ gaits
def gait_feet(t, g):
    """Each leg's ball, yaw, roll, curl and planted flag at time t (tc.gait_feet for four legs).
    g: length, duty (or per kind), vel (the ground's velocity under the beast, rig units/s: +y for a forward walk),
    yaw_rate, lift / roll (push-off) / tuck (swing fold) per kind, phase per leg, roll_at (stance fraction)."""
    out = {}
    L = g["length"]
    pivot = np.array(MEASURED.get(PHASE, {}).get("turn_pivot", rig()["head"]["Root"][:2]), float)
    vel = np.array(g.get("vel", (0.0, 0.0)), float)
    for leg in ORDER:
        k = kind(leg)
        duty = g["duty"][k] if isinstance(g["duty"], dict) else g["duty"]
        u = ((t / L) + g["phase"][leg]) % 1.0
        n = neutral_ball(leg)
        n[0] += math.copysign(g.get("widen", {}).get(k, 0.0), n[0])  # a wider stance, per kind, out from the midline
        half = duty * L / 2

        def ground(tau, n=n):
            p = n.copy()
            if g.get("yaw_rate"):
                a = math.radians(-g["yaw_rate"] * tau)
                xy = p[:2] - pivot
                p[:2] = pivot + np.array([xy[0] * math.cos(a) - xy[1] * math.sin(a), xy[0] * math.sin(a) + xy[1] * math.cos(a)])
            p[:2] += vel * tau
            return p

        def yaw_at(tau):
            return -g.get("yaw_rate", 0.0) * tau

        push = g["roll"][k]
        if u < duty:
            tau = u * L - half
            r0 = g.get("roll_at", 0.7)
            roll = push * smooth(max(0.0, (u / duty - r0) / (1 - r0)))
            out[leg] = (ground(tau), yaw_at(tau), roll, 0.0, True)
        else:
            s = (u - duty) / (1 - duty)
            swing = (1 - duty) * L
            a, b = ground(half), ground(-half)
            va = (ground(half + 1e-3) - a) / 1e-3
            h00, h10, h01, h11 = 2 * s ** 3 - 3 * s ** 2 + 1, s ** 3 - 2 * s ** 2 + s, -2 * s ** 3 + 3 * s ** 2, s ** 3 - s ** 2
            p = h00 * a + h10 * swing * va + h01 * b + h11 * swing * va
            p[2] = n[2] + g["lift"][k] * math.sin(math.pi * s ** 0.85)
            yaw = yaw_at(half) + (yaw_at(-half) - yaw_at(half)) * smooth(s)
            tuck = g["tuck"][k] * math.sin(math.pi * min(1.0, s / 0.8)) ** 0.8
            roll = push * (1 - smooth(min(1.0, s / 0.3))) + tuck
            curl = 25.0 * math.sin(math.pi * s)
            out[leg] = (p, yaw, roll, curl, False)
    return out


def touch_dip(t, g):
    """Root's vertical offset: the crouch, and a dip as each leg takes the weight."""
    L, z = g["length"], -g.get("crouch", 0.0)
    for leg in ORDER:
        u = ((t / L) + g["phase"][leg]) % 1.0
        for k in (0, 1):
            z -= g.get("dip", 0.0) * math.exp(-((u - k - 0.12) / 0.12) ** 2)
    return z


# ------------------------------------------------------------------------------------------------ body
Z3 = (0, 0, 0)
LAG = {"Neck2": 0.03, "Neck3": 0.05, "Head": 0.08, "Jaw": 0.1}
# BASE: the neck turned back to the front (the sculpt looks 46 degrees left), as own turns (x, y, z degrees).
BASE = {1: {"Neck1": (0, 0, -12), "Neck2": (0, 0, -10), "Neck3": (0, 0, -10), "Head": (0, 0, -14)},
        2: {"Neck1": (0, 0, -10), "Neck2": (0, 0, -9), "Neck3": (0, 0, -9), "Head": (0, 0, -12)}}
TAIL = ["Tail%d" % i for i in range(1, 9)]


def loop_track(length, pairs):
    keys = [(p * length, x, y, z) for p, x, y, z in pairs]
    keys.append((length, *pairs[0][1:]))
    return T(*keys)


def tail_wave(t, spec):
    """Overlapping action down the tail: a sway that runs root to tip, plus the clip's carriage (lift, side)."""
    w = spec.get("tail", {})
    period = w.get("period", spec["length"] if spec["loop"] else 2.0)
    amp, lag, lift = w.get("amp", 6.0), w.get("lag", 0.11), w.get("lift", 0.0)
    if spec["loop"]:
        lag = period / round(period / lag) if lag else 0.0  # whole steps keep the loop seamless
    side = w.get("side")
    out = {}
    for i, b in enumerate(TAIL):
        tt = t - lag * i
        f = 2 * math.pi * tt / period
        k = 0.5 + 0.12 * i  # the tip swings wider
        yaw = amp * k * math.sin(f)
        pitch = lift * (1.0 if i < 3 else 0.4)  # +X pitch raises the tail + 0.35 * amp * k * math.sin(2 * f)
        if side is not None:
            yaw += float(sample(side, max(tt, 0.0), spec["length"], spec["loop"])[2]) * (1.0 if i < 4 else 0.5)
        out[b] = (pitch, 0.0, yaw)
    return out


def frame_pose(spec, t, lagged=True):
    R = rig()
    L, loop = spec["length"], spec["loop"]
    own = {}
    base = BASE[PHASE]
    tail = tail_wave(t, spec)
    for b in R["order"]:
        tr = spec["tracks"].get(b)
        lag = LAG.get(b, 0.0) if lagged else 0.0
        tt = (t - lag) if loop else max(t - lag, 0.0)
        m = turn(sample(tr, tt, L, loop)) if tr else np.eye(3)
        if b in tail:
            m = m @ turn(tail[b])
        own[b] = m @ turn(base[b]) if b in base else m
    d = spec["root"](t) if "root" in spec else np.zeros(3)
    feet = gait_feet(t, spec["gait"]) if "gait" in spec else None
    shorts, planted = {}, {}
    for leg in ORDER:
        if feet:
            ball, yaw, roll, curl, down = feet[leg]
        elif leg in spec.get("paws", {}):
            btr, rtr = spec["paws"][leg]
            ball = sample(btr, t, L, loop)
            rr = sample(rtr, t, L, loop)
            roll, yaw, curl = float(rr[0]), 0.0, float(rr[1])
            near = sample(btr, min(t + 1 / 60, L), L, loop) - sample(btr, max(t - 1 / 60, 0), L, loop)
            down = float(np.linalg.norm(near)) < 1e-5 and abs(ball[2] - BALL_Z[kind(leg)]) < 1e-4
        else:
            ball, yaw, roll, curl, down = neutral_ball(leg), 0.0, 0.0, 0.0, True
        short, ext = plant(own, d, leg, np.array(ball, float), yaw, roll, curl)
        shorts[leg] = short
        planted[leg] = (np.array(ball, float), down, ext)
    return own, d, shorts, planted


def bake(spec):
    L = spec["length"]
    n = int(round(L * FPS)) + 1
    times = [min(i / FPS, L) for i in range(n)]
    for c in spec["contacts"]:
        if all(abs(c - x) > 1e-6 for x in times):
            times.append(c)
    times.sort()
    frames = []
    R = rig()
    for t in times:
        own, d, shorts, planted = frame_pose(spec, t)
        world, pos = fk(own, d)
        basis = {}
        for b in R["order"]:
            p = R["parent"][b]
            r0 = (world[p] if p else np.eye(3)) @ R["rel"][b]
            basis[b] = r0.T @ own[b] @ r0
        loc = R["wrest"]["Root"].T @ d
        frames.append({"t": round(t, 6), "basis": basis, "world": world, "pos": pos, "loc": loc, "shorts": shorts,
                       "planted": planted})
    return frames


# ------------------------------------------------------------------------------------------------ clip helpers
def root_track(keys, L, loop=False):
    tr = T(*keys)
    return lambda t: sample(tr, t, L, loop)


def still(leg, keys, scale=None):
    """A paw track from (t, dx, dy, dz, roll, curl[, ease]) keys, offsets from its neutral ball. scale (sx, sy, sz)
    multiplies the offsets: phase 2's sculpt has a right foreleg far shorter than its left (forearm 0.18 against 0.24)."""
    if scale:
        keys = [(k[0], k[1] * scale[0], k[2] * scale[1], k[3] * scale[2]) + tuple(k[4:]) for k in keys]
    n = neutral_ball(leg)
    ball = T(*[(k[0], n[0] + k[1], n[1] + k[2], n[2] + k[3]) + ((k[6],) if len(k) > 6 else ()) for k in keys])
    rr = T(*[(k[0], k[4], k[5], 0.0) + ((k[6],) if len(k) > 6 else ()) for k in keys])
    return ball, rr


def gait_body(L, kind_="walk", amp=1.0):
    """Spine, neck and head motion over a gait cycle. Walk: the spine sways toward each reaching hind leg and the
    shoulders roll; the head holds steady. Gallop: the spine flexes as the hinds swing under and extends as they
    drive; the neck counters it so the head stays level."""
    if kind_ == "walk":
        sway = lambda a: loop_track(L, [(0.0, 0, 0, a), (0.25, 0, 0, 0), (0.5, 0, 0, -a), (0.75, 0, 0, 0)])
        roll = lambda a: loop_track(L, [(0.0, 0, a, 0), (0.25, 0, 0, 0), (0.5, 0, -a, 0), (0.75, 0, 0, 0)])
        return {"Hips": roll(2.5 * amp), "Spine1": sway(2.0 * amp), "Spine2": sway(1.5 * amp), "Spine4": roll(-2.0 * amp),
                "Neck1": sway(-2.0 * amp),
                "Head": loop_track(L, [(0.0, 1.5 * amp, 0, 0), (0.25, -1.0 * amp, 0, 0), (0.5, 1.5 * amp, 0, 0), (0.75, -1.0 * amp, 0, 0)])}
    flex = lambda a: loop_track(L, [(0.0, -a, 0, 0), (0.3, a, 0, 0), (0.55, 0.4 * a, 0, 0), (0.8, -0.6 * a, 0, 0)])
    return {"Hips": flex(-6.0 * amp), "Spine1": flex(5.0 * amp), "Spine2": flex(5.0 * amp), "Spine3": flex(4.0 * amp),
            "Spine4": flex(-3.0 * amp), "Neck1": flex(-6.0 * amp), "Head": flex(4.0 * amp)}


# ------------------------------------------------------------------------------------------------ gait specs
WALK_PHASE = {"LH": 0.0, "LF": 0.75, "RH": 0.5, "RF": 0.25}
TROT_PHASE = {"LH": 0.0, "RF": 0.0, "RH": 0.5, "LF": 0.5}
# Rotary gallop: the hinds land close together, the lead fore follows after the gathered suspension.
GALLOP_PHASE = {"LH": 0.0, "RH": 0.88, "RF": 0.55, "LF": 0.45}
WALK = {"length": 1.3, "duty": 0.66, "vel": (0.0, 0.30), "lift": {"F": 0.075, "H": 0.06}, "roll": {"F": 22.0, "H": 30.0},
        "tuck": {"F": 55.0, "H": 25.0}, "phase": WALK_PHASE, "crouch": 0.012, "dip": 0.006}
RUN = {"length": 0.56, "duty": {"F": 0.34, "H": 0.36}, "vel": (0.0, 1.30), "lift": {"F": 0.12, "H": 0.10},
       "roll": {"F": 30.0, "H": 35.0}, "tuck": {"F": 80.0, "H": 25.0}, "phase": GALLOP_PHASE, "crouch": 0.03,
       "dip": 0.018, "roll_at": 0.55}
# Phase 2's longer hind legs fold too tight under the same swing: a lower, flatter hind recovery.
RUN2 = dict(RUN, duty={"F": 0.34, "H": 0.37}, lift={"F": 0.12, "H": 0.07}, tuck={"F": 80.0, "H": 12.0})
BACK = dict(WALK, length=1.45, vel=(0.0, -0.22), roll={"F": 12.0, "H": 14.0}, tuck={"F": 35.0, "H": 20.0}, crouch=0.025)
STRAFE = dict(WALK, length=1.2, duty=0.62, phase=TROT_PHASE, roll={"F": 10.0, "H": 12.0}, tuck={"F": 30.0, "H": 18.0},
              lift={"F": 0.06, "H": 0.05}, crouch=0.02)
TURN_RATE = 50.0  # covers 30-70 deg/s at playback 0.6-1.4 (Rules.TurnRates.VenerableBaize)
# Turning about the RootPart swings the hind paws across the midline (phase 1: 0.88 studs apart at 0.8 s): a 0.7 s cycle
# and, in phase 1, a slightly wider hind stance keep them at least 1.61 studs apart (idle stands at 2.15) with the legs
# short of locking. Phase 2 stands at 3.63 and turns at 2.79 or more unwidened; widening it would splay him past his idle
# stance. 0.6 s read as scurrying in both forms' blind body reads (agy, 11 Dec); 0.7 s kept the weight.
TURN = dict(WALK, length=0.7, duty=0.42, vel=(0.0, 0.0), yaw_rate=TURN_RATE, roll={"F": 10.0, "H": 12.0},
            tuck={"F": 30.0, "H": 18.0}, lift={"F": 0.06, "H": 0.05}, phase=TROT_PHASE, crouch=0.015)
TURN_WIDEN = {1: {"H": 0.035}, 2: {}}


def gait_spec(g, body_kind, amp=1.0, tail=None, priority="Movement"):
    L = g["length"]
    return {"length": L, "loop": True, "priority": priority, "contacts": [], "gait": g, "markers": footfalls(g),
            "tracks": gait_body(L, body_kind, amp),
            "root": lambda t: np.array([0.0, 0.0, touch_dip(t, g)]),
            "tail": tail or {"amp": 5.0, "period": L, "lift": 6.0}}


def strafe_spec(sign):
    g = dict(STRAFE, vel=(-sign * 0.24, 0.0))  # sign +1: to its left (+X), so the ground runs to -X
    s = gait_spec(g, "walk", 0.6, {"amp": 4.0, "period": g["length"], "lift": 4.0})
    L = g["length"]
    s["tracks"]["Spine3"] = loop_track(L, [(0.0, 0, sign * 2.0, 0), (0.5, 0, sign * 2.0, 0)])
    s["tracks"]["Neck1"] = loop_track(L, [(0.0, 0, 0, -sign * 6.0), (0.5, 0, 0, -sign * 6.0)])
    return s


def footfalls(g):
    """Each paw's touch-down in a looping gait as (time, "Footfall", leg) markers, on whole frames: Footsteps plays
    SfxCues.BossStep at that paw's bone. A touch-down at 0 is marked one frame later (a marker at 0 may not fire on the wrap).
    Paws landing within FOOTFALL_MERGE of each other (a trot's diagonal pair) share one marker, at the fore paw: Footsteps
    plays one sound per marker, and two at once boom (agy, 11 Dec)."""
    L = g["length"]
    out = []
    for m in sorted((max(round(round(((-g["phase"][leg]) % 1.0) * L * FPS) / FPS, 6), round(1 / FPS, 6)), "Footfall", leg)
                    for leg in ORDER):
        if out and m[0] - out[-1][0] < FOOTFALL_MERGE:
            if m[2].endswith("F"): out[-1] = (out[-1][0], "Footfall", m[2])
        else:
            out.append(m)
    return out


FOOTFALL_MERGE = 0.03
# Pinned so a later change to footfalls() fails the bake: the walks and run land four paws apart, the trot gaits two pairs.
FOOTFALLS_PER_CYCLE = {"WalkForward": 4, "WalkBackward": 4, "RunForward": 4, "StrafeLeft": 2, "StrafeRight": 2, "TurnLeft": 2, "TurnRight": 2}


def turn_spec(sign):
    g = dict(TURN, yaw_rate=sign * TURN_RATE, widen=TURN.get("widen", TURN_WIDEN[PHASE]))  # sign +1 turns left
    s = gait_spec(g, "walk", 0.6, {"amp": 4.0, "period": g["length"], "lift": 4.0})
    L = g["length"]
    lead = lambda a: loop_track(L, [(0.0, 0, 0, a), (0.5, 0, 0, a)])
    s["tracks"].update({"Spine3": lead(sign * 3.0), "Spine4": lead(sign * 4.0), "Neck1": lead(sign * 6.0), "Head": lead(sign * 6.0)})
    return s


def idle_spec():
    if PHASE == 2:
        return idle2_spec()
    L = 4.0
    breathe = lambda a: loop_track(L, [(0.0, 0, 0, 0), (0.4, a, 0, 0), (0.75, 0, 0, 0)])
    return {"length": L, "loop": True, "priority": "Idle", "contacts": [],
            "tracks": {"Spine3": breathe(-1.2), "Spine4": breathe(-1.0),
                       "Neck1": loop_track(L, [(0.0, 0, 0, 0), (0.3, 2.0, 0, 6.0), (0.55, 1.0, 0, 5.0), (0.8, -1.0, 0, -4.0)]),
                       "Head": loop_track(L, [(0.0, 0, 0, 0), (0.32, 3.0, 2.0, 8.0), (0.6, 1.0, 0, 6.0), (0.82, -2.0, -2.0, -5.0)]),
                       "Jaw": loop_track(L, [(0.0, 0, 0, 0), (0.62, 0, 0, 0), (0.66, 5.0, 0, 0), (0.72, 0, 0, 0)])},
            "root": lambda t: np.array([0.0, 0.0, -0.01 - 0.004 * math.sin(2 * math.pi * t / L)]),
            "tail": {"amp": 7.0, "period": L, "lift": 4.0, "lag": 0.16}}


# Phase 2's stance (16 Dec): the body forward and down over the forepaws where they stand, the back rising to the
# shoulders, the head level on the player. Root (dy, dz) in rig units, pitches in degrees (+x tips the front down).
# Only the body moves against the shared stance, so every attack still starts and ends on the same planted paws.
STANCE2 = {"root": (-0.10, -0.04), "Hips": -5.0, "Spine4": 2.0, "Neck1": -10.0, "Neck3": -4.0, "Head": -6.0}


def idle2_spec():
    """Phase 2's idle, a loaded predator on STANCE2: the weight rolls slowly between the forelegs (Root sway, Spine4
    rolling against Hips), two unequal breaths a loop (a long draw, a short catch), the head level on the player with
    small scanning turns, a lip curl on the catch, a restless flicking tail. Frame 0 is STANCE2 (MeteorPounce ends there)."""
    L, S = 4.0, STANCE2
    breath = loop_track(L, [(0.0, 0, 0, 0), (0.22, 1.0, 0, 0), (0.48, 0, 0, 0), (0.58, 0.55, 0, 0), (0.7, 0.1, 0, 0)])
    rd = np.array([0.0, *S["root"]])

    def root(t):
        b = float(sample(breath, t, L, True)[0])
        return rd + np.array([0.014 * math.sin(2 * math.pi * t / L), 0.0, 0.006 * b - 0.002 * (1 - math.cos(2 * math.pi * t / L))])

    on = lambda b, pairs: [(t, (v[0] + S.get(b, 0.0), v[1], v[2]), e) for t, v, e in loop_track(L, pairs)]
    side = loop_track(L, [(0.0, 0, 0, 0), (0.18, 0, 0, 6.0), (0.24, 0, 0, -4.0), (0.4, 0, 0, 0), (0.66, 0, 0, 0),
                          (0.7, 0, 0, 8.0), (0.78, 0, 0, 0)])
    return {"length": L, "loop": True, "priority": "Idle", "contacts": [],
            "tracks": {"Hips": on("Hips", [(0.0, 0, 0, 0), (0.25, 0, -1.5, 0), (0.5, 0, 0, 0), (0.75, 0, 1.5, 0)]),
                       "Spine3": loop_track(L, [(0.0, 0, 0, 0), (0.22, -1.2, 0, 0), (0.48, 0, 0, 0), (0.58, -0.7, 0, 0), (0.7, 0, 0, 0)]),
                       "Spine4": on("Spine4", [(0.0, 0, 0, 0), (0.22, -1.0, 2.0, 0), (0.48, 0, 0, 0), (0.58, -0.6, 0, 0), (0.75, 0, -2.0, 0)]),
                       "Neck1": on("Neck1", [(0.0, 0, 0, 0), (0.3, 1.0, 0, 2.0), (0.55, 0, 0, 3.0), (0.62, 0, 0, 0), (0.8, -0.5, 0, -3.0)]),
                       "Neck3": on("Neck3", [(0.0, 0, 0, 0), (0.5, 0, 0, 0)]),
                       "Head": on("Head", [(0.0, 0, 0, 0), (0.3, 0.5, 0, 3.0), (0.55, 0, -2.0, 4.0), (0.6, 0, 0, 0), (0.82, -0.5, 0, -4.0)]),
                       "Jaw": loop_track(L, [(0.0, 0, 0, 0), (0.58, 0, 0, 0), (0.62, 7.0, 0, 0), (0.7, 2.0, 0, 0), (0.78, 0, 0, 0)])},
            "root": root, "tail": {"amp": 8.0, "period": 2.0, "lift": 5.0, "lag": 0.125, "side": side}}


# ------------------------------------------------------------------------------------------------ attack specs
def strike_spec():
    """A plain right-forepaw swat (the fallback Strike slot): rock back, rise, bat down at 0.5."""
    L, c = 1.1, 0.5
    paw = {"RF": still("RF", [(0.0, 0, 0, 0, 0, 0), (0.18, 0.0, 0.0, 0.0, 0, 0), (0.34, -0.04, 0.05, 0.17, 60, 20),
                              (c, 0.01, -0.18, 0.0, 0, 0, "i"), (0.7, 0.01, -0.18, 0.0, 0, 0), (1.0, 0, 0, 0, 0, 0)])}
    return {"length": L, "loop": False, "priority": "Action", "contacts": [c], "accents": [0.33],  # the swipe snaps out of its wind-up
            "tracks": {"Spine4": T((0.0, *Z3), (0.34, -4.0, -4.0, 4.0), (c, 5.0, 2.0, -3.0, "i"), (L, *Z3)),
                       "Neck1": T((0.0, *Z3), (0.34, -3.0, 0, 5.0), (c, 6.0, 0, -3.0, "i"), (L, *Z3)),
                       "Head": T((0.0, *Z3), (0.34, -4.0, 0, 4.0), (c, 6.0, 0, 0, "i"), (L, *Z3)),
                       "Jaw": T((0.0, *Z3), (0.4, 18.0, 0, 0), (0.62, 0, 0, 0), (L, *Z3))},
            "paws": paw, "root": root_track([(0.0, *Z3), (0.34, 0.0, 0.03, -0.01), (c, 0.0, -0.03, -0.025, "i"), (L, *Z3)], L),
            "tail": {"amp": 6.0, "period": 1.6, "lift": 8.0}}


def feral_claws_spec():
    """FeralClaws (PerilousSweep, contact 0.9): the weight rocks back onto the haunches, the right forepaw rises and draws
    out to the right, then rakes across in front of the chest to the left; the spine whips with it."""
    L, c = 1.8, 0.9
    paw = {"RF": still("RF", [(0.0, 0, 0, 0, 0, 0), (0.2, 0, 0, 0, 0, 0), (0.45, -0.12, 0.06, 0.20, 70, 30),
                              (0.72, -0.18, 0.02, 0.18, 50, 10), (c, 0.20, -0.20, 0.05, 10, 0, "i"),
                              (1.05, 0.30, -0.10, 0.07, 30, 10, "o"), (1.4, 0.10, 0.0, 0.06, 40, 15), (1.65, 0, 0, 0, 0, 0)])}
    return {"length": L, "loop": False, "priority": "Action", "contacts": [c],
            "tracks": {"Hips": T((0.0, *Z3), (0.6, 3.0, 0, 0), (c, -2.0, 0, 0, "i"), (L, *Z3)),
                       "Spine2": T((0.0, *Z3), (0.72, -3.0, 2.0, -8.0), (c, 2.0, -2.0, 9.0, "i"), (1.2, 1.0, -1.0, 5.0), (L, *Z3)),
                       "Spine4": T((0.0, *Z3), (0.72, -5.0, 4.0, -10.0), (c, 3.0, -3.0, 12.0, "i"), (1.2, 2.0, -2.0, 6.0), (L, *Z3)),
                       "Neck1": T((0.0, *Z3), (0.72, -6.0, 0, -8.0), (c, 8.0, 0, 10.0, "i"), (1.3, 3.0, 0, 3.0), (L, *Z3)),
                       "Head": T((0.0, *Z3), (0.72, -6.0, 0, -6.0), (c, 6.0, 0, 8.0, "i"), (1.3, 0, 0, 0), (L, *Z3)),
                       "Jaw": T((0.0, *Z3), (0.6, 10.0, 0, 0), (c, 24.0, 0, 0), (1.25, 4.0, 0, 0), (L, *Z3))},
            "paws": paw, "accents": [0.72],
            "root": root_track([(0.0, *Z3), (0.6, 0.0, 0.06, -0.03), (0.72, 0.0, 0.07, -0.035), (c, 0.0, -0.04, -0.02, "i"),
                                (1.3, 0.0, -0.01, -0.01), (L, *Z3)], L),
            "tail": {"amp": 8.0, "period": 1.8, "lift": 10.0,
                     "side": T((0.0, *Z3), (0.72, 0, 0, 12.0), (c, 0, 0, -16.0, "i"), (L, *Z3))}}


def ridge_maw_spec():
    """RidgeMaw (PerilousGrab, contact 1.15): the head sinks and the shoulders drop, the jaw gapes, a held beat, then the
    whole body lunges and the jaw slams shut on the contact; the head wrenches up and back with the catch."""
    L, c = 2.3, 1.15
    return {"length": L, "loop": False, "priority": "Action", "contacts": [c],
            "tracks": {"Hips": T((0.0, *Z3), (0.8, 2.0, 0, 0), (c, -3.0, 0, 0, "i"), (1.6, 2.0, 0, 0), (L, *Z3)),
                       "Spine3": T((0.0, *Z3), (0.8, 4.0, 0, 0), (c, -3.0, 0, 0, "i"), (1.6, -2.0, 0, 0), (L, *Z3)),
                       "Spine4": T((0.0, *Z3), (0.8, 2.0, 0, 0), (c, -4.0, 0, 0, "i"), (1.6, -6.0, 0, 0), (L, *Z3)),
                       "Neck1": T((0.0, *Z3), (0.8, -6.0, 0, 0), (0.95, -6.0, 0, 0), (c, -10.0, 0, 0, "i"), (1.45, -16.0, 0, 6.0, "o"),
                                  (1.8, -10.0, 0, -4.0), (L, *Z3)),
                       "Neck2": T((0.0, *Z3), (0.8, -4.0, 0, 0), (c, -6.0, 0, 0, "i"), (1.45, -10.0, 0, 4.0), (L, *Z3)),
                       "Head": T((0.0, *Z3), (0.8, -8.0, 0, 0), (c, 4.0, 0, 0, "i"), (1.45, -10.0, 6.0, 0), (1.8, -4.0, -4.0, 0), (L, *Z3)),
                       "Jaw": T((0.0, *Z3), (0.55, 8.0, 0, 0), (0.85, 34.0, 0, 0), (1.05, 36.0, 0, 0), (c, 0, 0, 0, "i"), (L, *Z3))},
            "root": root_track([(0.0, *Z3), (0.8, 0.0, 0.06, -0.045), (0.95, 0.0, 0.065, -0.05), (c, 0.0, -0.10, -0.02, "i"),
                                (1.6, 0.0, -0.03, -0.01), (L, *Z3)], L),
            "tail": {"amp": 6.0, "period": 2.2, "lift": 12.0}}


def meteor_pounce_spec():
    """MeteorPounce (Leap, Pillar motion, landing on 2.1): the server flies the root from the attack's start, so the clip
    springs at once (haunches coiled in the first beat), tucks through the climb, reaches with both forepaws on the dive
    and lands forepaws first on the contact, the haunches swinging under; then it rises out of the squash."""
    L, c = 2.9, 2.1
    fore = lambda s: [(0.0, 0, 0, 0, 0, 0), (0.12, 0, 0.03, 0, 30, 0), (0.24, 0, 0.12, 0.10, 70, 30, "o"),
                      (0.7, 0, 0.02, 0.16, 85, 35), (1.5, 0, 0.0, 0.16, 85, 35), (1.85, s * 0.02, -0.22, 0.10, 20, 0),
                      (c, s * 0.02, -0.16, 0.0, 0, 0, "i"), (STEP[s][0], s * 0.02, -0.16, 0.0, 0, 0),
                      (STEP[s][0] + 0.45 * (STEP[s][1] - STEP[s][0]), s * 0.012, -0.10, 0.05, 10, 8), (STEP[s][1], 0, 0, 0, 0, 0, "i"),
                      (L, 0, 0, 0, 0, 0)]
    # each forepaw stays planted where it lands, then steps home in one lifted step, left then right (lift, plant)
    STEP = {1: (2.30, 2.55), -1: (2.50, 2.75)}
    # Phase 2's hinds stand crouched (thigh near level): tucked forward in the flight they fold past the hip and the
    # stifle flips, so they trail, stretched, behind the leap instead.
    tuck = (-0.10, 0.12) if PHASE == 1 else (0.08, 0.10)
    land = 1.0 if PHASE == 1 else 0.0  # phase 2 lands without the squash: its chest mane reaches the floor
    hind = lambda s: [(0.0, 0, 0, 0, 0, 0), (0.18, 0, 0.0, 0, 45, 0), (0.3, 0, 0.14, 0.05, 50, 20, "o"),
                      (0.7, 0, tuck[0], tuck[1], 40, 25), (1.5, 0, tuck[0], tuck[1], 40, 25), (1.9, 0, 0.06, 0.08, 20, 10),
                      (2.2, 0, 0.0, 0.0, 0, 0, "i"), (2.8, 0, 0, 0, 0, 0)]
    sl, sr = (None, None) if PHASE == 1 else ((1.0, 0.8, 1.0), (1.0, 0.5, 1.7))  # phase 2's short right foreleg
    paws = {"LF": still("LF", fore(1), sl), "RF": still("RF", fore(-1), sr), "LH": still("LH", hind(1)), "RH": still("RH", hind(-1))}
    spec = {"length": L, "loop": False, "priority": "Action", "contacts": [c], "airborne": (0.22, 2.05),
            "tracks": {"Hips": T((0.0, *Z3), (0.15, 6.0, 0, 0), (0.32, -10.0, 0, 0), (0.7, 6.0, 0, 0), (1.5, 6.0, 0, 0),
                                 (1.9, -6.0, 0, 0), (c, 6.0, 0, 0, "i"), (2.5, 0, 0, 0), (L, *Z3)),
                       "Spine2": T((0.0, *Z3), (0.12, 4.0, 0, 0), (0.3, -6.0, 0, 0), (0.7, 6.0, 0, 0), (1.5, 6.0, 0, 0),
                                   (1.9, -5.0, 0, 0), (c, 4.0, 0, 0, "i"), (L, *Z3)),
                       "Spine4": T((0.0, *Z3), (0.12, 0.0, 0, 0), (0.3, -5.0, 0, 0), (0.7, 4.0, 0, 0), (1.5, 4.0, 0, 0),
                                   (1.9, -6.0, 0, 0), (c, 3.0 * land - 3.0 * (1 - land), 0, 0, "i"), (L, *Z3)),
                       "Neck1": T((0.0, *Z3), (0.12, -18.0, 0, 0), (0.3, -18.0, 0, 0), (1.5, -6.0, 0, 0), (1.9, -4.0, 0, 0),
                                  (c, -16.0, 0, 0, "i"), (2.5, -4.0, 0, 0), (L, *Z3)),
                       "Head": T((0.0, *Z3), (0.3, -6.0, 0, 0), (1.5, -2.0, 0, 0), (1.9, 2.0, 0, 0), (c, -4.0, 0, 0, "i"), (L, *Z3)),
                       "Jaw": T((0.0, *Z3), (0.3, 20.0, 0, 0), (0.6, 6.0, 0, 0), (1.85, 30.0, 0, 0), (c, 12.0, 0, 0), (2.5, 0, 0, 0), (L, *Z3))},
            "paws": paws,
            "root": root_track([(0.0, *Z3), (0.12, 0.0, 0.02, -0.06 * (0.3 + 0.7 * land)), (0.3, 0.0, -0.02, 0.03, "o"), (0.7, 0.0, 0.0, 0.0),
                                (1.9, 0.0, 0.0, 0.0), (c, 0.0, 0.0, -0.05 * land + 0.012 * (1 - land), "i"), (2.4, 0.0, 0.0, -0.015 * land), (L, *Z3)], L),
            "tail": {"amp": 5.0, "period": 2.9, "lift": -6.0, "lag": 0.14}, "body_floor": 0.06,
            "accents": [0.15, 0.32, 1.9, 2.2] + [x for lp in STEP.values() for x in lp],
            "limits": {"L_Scapula": 60, "R_Scapula": 60, "L_ForePaw": 125, "R_ForePaw": 125, "L_Thigh": 90, "R_Thigh": 90}}
    if PHASE == 2:
        absorb2(spec)
    return spec


def absorb2(spec):
    """Phase 2's landing into STANCE2: the forelegs take the load and the chest sinks, the hips arrive late, then he rises
    into the idle's first frame. The mane sits 0.03 above the floor at contact, so Neck1 lifts the head as the chest sinks."""
    c, L, S = 2.1, spec["length"], STANCE2
    g = lambda b: S.get(b, 0.0)
    after = {"Hips": [(2.24, 4.0), (2.42, 2.0), (2.62, g("Hips") - 2.0), (L, g("Hips"))],
             "Spine2": [(2.24, 1.5), (2.5, -1.0), (L, 0.0)],
             "Spine4": [(2.22, 3.0), (2.45, 1.0), (2.65, g("Spine4") + 1.5), (L, g("Spine4"))],
             "Neck1": [(2.2, -8.0), (2.42, g("Neck1") - 3.0), (2.7, g("Neck1") + 1.0), (L, g("Neck1"))],
             "Neck3": [(2.3, -2.0), (L, g("Neck3"))],
             "Head": [(2.24, -3.0), (2.5, g("Head") - 2.0), (L, g("Head"))]}
    for b, keys in after.items():
        pre = [k for k in spec["tracks"].get(b, [(0.0, Z3, "io")]) if k[0] <= c + 1e-9]
        spec["tracks"][b] = pre + [(t, (v, 0.0, 0.0), "io") for t, v in keys]
    dy, dz = S["root"]
    spec["root"] = root_track([(0.0, *Z3), (0.12, 0.0, 0.02, -0.018), (0.3, 0.0, -0.02, 0.03, "o"), (0.7, *Z3), (1.9, *Z3),
                               (c, 0.0, 0.0, 0.012, "i"), (2.24, 0.0, 0.3 * dy, -0.022), (2.5, 0.0, 0.8 * dy, dz - 0.012),
                               (2.72, 0.0, dy, dz + 0.004), (L, 0.0, dy, dz)], L)
    spec["accents"] = spec["accents"] + [2.22, 2.24]


def transform_spec():
    """Transform (the phase change): it rears on its haunches with a silent roar, forepaws pawing the air, then crashes
    back down on both forepaws; the skin swaps about 0.8 s in, so the rear carries the swap."""
    L = 2.5
    h = 1.0
    up = lambda s: [(0.0, 0, 0, 0, 0, 0), (0.3, 0, 0.02, 0, 20, 0), (0.6, s * 0.03, 0.10, 0.34 * h, 80, 30),
                    (0.95, s * 0.01, 0.02, 0.40 * h, 60, 20), (1.25, s * 0.03, 0.08, 0.38 * h, 85, 30), (1.55, 0, -0.08, 0.0, 0, 0, "i"),
                    (2.1, 0, -0.02, 0, 0, 0), (2.4, 0, 0, 0, 0, 0)]
    return {"length": L, "loop": False, "priority": "Action2", "contacts": [1.55], "limits": {"L_ForePaw": 118, "R_ForePaw": 118},  # wrists curl as it paws the air
            "tracks": {"Hips": T((0.0, *Z3), (0.3, 4.0, 0, 0), (0.7, -26.0, 0, 0), (1.25, -28.0, 0, 0), (1.55, 2.0, 0, 0, "i"), (2.1, 0, 0, 0), (L, *Z3)),
                       "Spine2": T((0.0, *Z3), (0.7, -6.0, 0, 0), (1.25, -8.0, 0, 0), (1.55, 3.0, 0, 0, "i"), (L, *Z3)),
                       "Spine4": T((0.0, *Z3), (0.7, -6.0, 0, 0), (1.25, -6.0, 0, 0), (1.55, 0.0, 0, 0, "i"), (L, *Z3)),
                       "Neck1": T((0.0, *Z3), (0.3, 6.0, 0, 0), (0.8, -18.0, 0, 0), (1.25, -14.0, 0, 0), (1.55, -6.0, 0, 0, "i"), (2.1, -2.0, 0, 0), (L, *Z3)),
                       "Head": T((0.0, *Z3), (0.8, -16.0, 0, 0), (1.25, -14.0, 0, 0), (1.55, -2.0, 0, 0, "i"), (L, *Z3)),
                       "Jaw": T((0.0, *Z3), (0.5, 10.0, 0, 0), (0.75, 38.0, 0, 0), (1.25, 34.0, 0, 0), (1.55, 14.0, 0, 0), (2.1, 0, 0, 0), (L, *Z3))},
            "paws": {"LF": still("LF", up(1), None if PHASE == 1 else (1.0, 1.0, 1.3)),
                     "RF": still("RF", up(-1), None if PHASE == 1 else (1.0, 1.0, 1.6))},  # phase 2's rear lifts the short right paw higher
            "root": root_track([(0.0, *Z3), (0.3, 0.0, 0.03, -0.04), (0.7, 0.0, 0.07, 0.01), (1.25, 0.0, 0.07, 0.015),
                                (1.55, 0.0, 0.0, -0.05, "i"), (2.1, 0.0, 0.0, -0.01), (L, *Z3)], L),
            "tail": {"amp": 9.0, "period": 1.2, "lift": 14.0}}


def posture_break_spec():
    """PostureBreak (stance broken): the legs give, it drops onto its chest with the forelegs splayed, head swinging
    low, and holds there dazed (the last frame holds)."""
    L = 1.6
    k = 1.0 if PHASE == 1 else 0.45  # phase 2's long chest mane would plough the floor at the full drop
    splay = lambda s: [(0.0, 0, 0, 0, 0, 0), (0.25, s * 0.02, 0.0, 0.05, 30, 0, "o"), (0.55, s * 0.06, -0.10, 0.0, 0, 0, "i"),
                       (L, s * 0.06, -0.10, 0.0, 0, 0)]
    return {"length": L, "loop": False, "priority": "Action3", "contacts": [0.55],
            "tracks": {"Hips": T((0.0, *Z3), (0.55, 4.0, 0, 3.0, "i"), (L, 3.0, 0, 2.0)),
                       "Spine4": T((0.0, *Z3), (0.55, 2.0, 0, -3.0, "i"), (L, 1.0, 0, -2.0)),
                       "Neck1": T((0.0, *Z3), (0.3, -8.0, 0, 6.0), (0.7, -13.0, 0, -8.0, "i"), (1.1, -11.0, 0, -4.0), (L, -8.0, 0, -5.0)),
                       "Head": T((0.0, *Z3), (0.7, -4.0, 0, -6.0, "i"), (1.2, -6.0, 3.0, -2.0), (L, -4.0, 0, -3.0)),
                       "Jaw": T((0.0, *Z3), (0.3, 16.0, 0, 0), (0.7, 6.0, 0, 0), (L, 10.0, 0, 0))},
            "paws": {"LF": still("LF", splay(1)), "RF": still("RF", splay(-1))},
            "root": root_track([(0.0, *Z3), (0.25, 0.0, 0.0, 0.01), (0.55, 0.0, 0.02, -0.11 * k, "i"), (0.75, 0.0, 0.02, -0.10 * k),
                                (L, 0.0, 0.02, -0.105 * k)], L),
            "tail": {"amp": 3.0, "period": 2.4, "lift": 4.0}, "body_floor": 0.05}


def death_spec():
    """Death: a last snarl, the forelegs buckle, the chest drops, the haunches fold down after it, the head sinks to the
    floor and the tail settles; it lies still."""
    L = 3.2
    fold = lambda s: [(0.0, 0, 0, 0, 0, 0), (0.45, s * 0.02, 0.02, 0.04, 30, 0), (0.85, s * 0.06, -0.08, 0.0, 0, 0, "i"),
                      (L, s * 0.07, -0.09, 0.0, 0, 0)]
    hind = lambda s: [(0.0, 0, 0, 0, 0, 0), (1.2, 0, 0, 0, 0, 0), (1.7, s * 0.08, -0.06, 0.0, 10, 0, "i"), (L, s * 0.09, -0.07, 0.0, 10, 0)]
    k, hx = (1.0, 1.0) if PHASE == 1 else (0.5, -1.0)  # phase 2: a shallower sink, the haunches tipping forward
    return {"length": L, "loop": False, "priority": "Action4", "contacts": [0.85, 1.7],
            "tracks": {"Hips": T((0.0, *Z3), (1.2, -4.0, 0, 0), (1.7, 6.0 * hx, 6.0, 4.0, "i"), (L, 7.0 * hx, 7.0, 4.0)),
                       "Spine3": T((0.0, *Z3), (0.85, 4.0, 0, 0, "i"), (L, 3.0, 2.0, 0)),
                       "Spine4": T((0.0, *Z3), (0.3, -6.0, 0, 0), (0.85, 4.0, 0, 0, "i"), (L, 2.0, 0, 0)),
                       "Neck1": T((0.0, *Z3), (0.3, -12.0, 0, 0), (0.85, 4.0, 0, 6.0, "i"), (1.6, -30.0, 0, 10.0), (2.4, -32.0, 0, 14.0, "o"), (L, -32.0, 0, 14.0)),
                       "Head": T((0.0, *Z3), (0.3, -8.0, 0, 0), (0.85, 2.0, 0, 4.0), (2.4, -8.0, 8.0, 8.0), (L, -8.0, 8.0, 8.0)),
                       "Jaw": T((0.0, *Z3), (0.3, 28.0, 0, 0), (0.8, 8.0, 0, 0), (2.4, 4.0, 0, 0), (L, 4.0, 0, 0))},
            "paws": {"LF": still("LF", fold(1)), "RF": still("RF", fold(-1), None if PHASE == 1 else (0.0, 0.0, 1.0)),
                     "LH": still("LH", hind(1)), "RH": still("RH", hind(-1))},
            "root": root_track([(0.0, *Z3), (0.3, 0.0, 0.02, 0.005), (0.85, 0.0, 0.03, -0.10 * k, "i"), (1.2, 0.0, 0.03, -0.10 * k),
                                (1.7, 0.0, 0.05, -0.13 * k, "i"), (L, 0.0, 0.05, -0.135 * k)], L),
            "tail": {"amp": 2.0, "period": 3.2, "lift": 6.0}, "body_floor": 0.03, "head_floor": 0.10,
            "limits": {"L_Scapula": 75, "R_Scapula": 75}}


def clip_specs():
    specs = {
        "Idle": idle_spec(),
        "WalkForward": gait_spec(WALK, "walk", 1.0),
        "RunForward": gait_spec(RUN if PHASE == 1 else RUN2, "gallop", 1.0, {"amp": 4.0, "period": RUN["length"], "lift": 10.0, "lag": 0.07}),
        "WalkBackward": gait_spec(BACK, "walk", 0.7),
        "StrafeLeft": strafe_spec(1),
        "StrafeRight": strafe_spec(-1),
        "TurnLeft": turn_spec(1),
        "TurnRight": turn_spec(-1),
        "Strike": strike_spec(),
        "FeralClaws": feral_claws_spec(),
        "RidgeMaw": ridge_maw_spec(),
        "MeteorPounce": meteor_pounce_spec(),
        "Transform": transform_spec(),
        "PostureBreak": posture_break_spec(),
        "Death": death_spec(),
    }
    # Phase 2 bakes the full set on its own rig: Transform and Death play in phase 2 (Rules.slots, keys
    # VenerableBaize_P2_<Action>), and its attacks need its own legs' footing.
    return specs


# ------------------------------------------------------------------------------------------------ checks
LIMIT = {"Root": 40, "Hips": 32, "Spine1": 20, "Spine2": 20, "Spine3": 20, "Spine4": 25, "Neck1": 40, "Neck2": 35,
         "Neck3": 35, "Head": 45, "Jaw": 40, "L_Scapula": 50, "R_Scapula": 50,  # a cat's blade swings through about 50-60 deg at a gallop "L_UpperArm": 90, "R_UpperArm": 90,
         "L_Forearm": 110, "R_Forearm": 110, "L_ForePaw": 110, "R_ForePaw": 110, "L_ForeToes": 70, "R_ForeToes": 70,
         "L_Thigh": 80, "R_Thigh": 80, "L_Shin": 100, "R_Shin": 100, "L_HindPaw": 100, "R_HindPaw": 100,
         "L_HindToes": 70, "R_HindToes": 70}  # degrees from the stance
EXT_MAX = 0.97   # a leg past this fraction of its full reach reads locked straight
EXT_MIN = 0.25   # a leg folded tighter than this crushes the skin at the elbow or stifle


def in_air(spec, t):
    a = spec.get("airborne")
    return bool(a) and a[0] < t < a[1]


_STANCE = {}


def stance_basis():
    """Each bone's basis in the shared stance (Idle's first frame). The rest pose is the sculpt's mid-stride, so turns
    are judged from the stance, not from rest."""
    if PHASE not in _STANCE:
        _STANCE[PHASE] = bake({"length": 0.0, "loop": False, "contacts": [], "tracks": {}, "tail": {"amp": 0.0, "lift": 0.0}})[0]["basis"]
    return _STANCE[PHASE]


# Joint floors from the skinned-mesh floor gate (baize_review.py, 9 Dec): the fur and flesh hang below the joints. The
# tail's tuft reaches about 0.23 below its joints, the chin about 0.11 below Jaw, an elbow's fur about 0.08 below it.
TAIL_FLOOR = 0.25
HEAD_FLOOR = 0.11
JOINT_FLOOR = 0.075
NECK_FLOOR = {2: 0.395}  # phase 2's chest mane hangs about 0.385 below Neck2 (skinned gate, 9 Dec 12:58)


def check(name, spec, frames):
    R = rig()
    problems, stats = [], {}
    st = stance_basis()
    for b in R["order"]:
        peak = max(angle_of(st[b].T @ f["basis"][b]) for f in frames)
        stats[b] = round(peak, 1)
        lim = spec.get("limits", {}).get(b, LIMIT.get(b, 30))
        if peak > lim:
            problems.append("%s peaks %.1f deg (limit %d)" % (b, peak, lim))
    reach = max((v, "%s@%.2f" % (k, f["t"])) for f in frames for k, v in f["shorts"].items())
    stats["short_of_reach"] = [round(reach[0], 4), reach[1]]
    if reach[0] > 0.002:
        problems.append("%s fell %.3f short" % (reach[1], reach[0]))
    ext_hi = max((e, "%s@%.2f" % (k, f["t"])) for f in frames for k, (_, _, e) in f["planted"].items())
    ext_lo = min((e, "%s@%.2f" % (k, f["t"])) for f in frames for k, (_, _, e) in f["planted"].items())
    stats["leg_ext"] = [round(ext_lo[0], 3), ext_lo[1], round(ext_hi[0], 3), ext_hi[1]]
    if ext_hi[0] > EXT_MAX:
        problems.append("leg locked straight %s (%.3f)" % (ext_hi[1], ext_hi[0]))
    if ext_lo[0] < EXT_MIN:
        problems.append("leg folded tight %s (%.3f)" % (ext_lo[1], ext_lo[0]))
    slip = sink = 0.0
    for f in frames:
        for leg, (ball, down, _) in f["planted"].items():
            got = f["pos"][LEGS[leg][3]]
            if down:
                slip = max(slip, float(np.linalg.norm(got - ball)))
            if not in_air(spec, f["t"]):
                sink = max(sink, float(BALL_Z[kind(leg)] - got[2]))
    stats["planted_slip"], stats["ball_sink"] = round(slip, 5), round(sink, 5)
    if slip > SLIP_MAX:
        problems.append("a planted paw slips %.4f" % slip)
    if sink > SINK_MAX:
        problems.append("a paw sinks %.4f" % sink)
    ground = [f for f in frames if not in_air(spec, f["t"])]
    body = min(min(f["pos"][b][2] for b in ("Hips", "Spine2", "Spine4", "Neck3")) for f in ground)
    head = min(min(f["pos"][b][2] for b in ("Head", "Jaw")) for f in ground)
    joints = min(min(f["pos"][b][2] for b in ("L_Forearm", "R_Forearm", "L_Shin", "R_Shin", "L_HindPaw", "R_HindPaw")) for f in ground)
    tail = min(min(f["pos"]["Tail%d" % i][2] for i in range(1, 9)) for f in ground)
    stats["lowest_body"], stats["lowest_head"], stats["lowest_joint"] = round(body - GROUND, 3), round(head - GROUND, 3), round(joints - GROUND, 3)
    stats["lowest_tail"] = round(tail - GROUND, 3)
    neck = min(f["pos"]["Neck2"][2] for f in ground)
    stats["lowest_neck2"] = round(neck - GROUND, 3)
    if neck < GROUND + NECK_FLOOR.get(PHASE, 0.0):
        problems.append("the mane reaches the floor (Neck2 at %.3f)" % (neck - GROUND))
    if tail < GROUND + spec.get("tail_floor", TAIL_FLOOR):
        problems.append("the tail goes to %.3f" % (tail - GROUND))
    if body < GROUND + spec.get("body_floor", 0.12):
        problems.append("the body sinks to %.3f" % (body - GROUND))
    if head < GROUND + spec.get("head_floor", HEAD_FLOOR):
        problems.append("the head goes to %.3f" % (head - GROUND))
    if joints < GROUND + JOINT_FLOOR:
        problems.append("an elbow or knee goes to %.3f" % (joints - GROUND))
    if spec["loop"]:
        a, z = frames[0], frames[-1]
        seam = max(angle_of(a["basis"][b].T @ z["basis"][b]) for b in R["order"])
        seam_d = float(np.linalg.norm(a["loc"] - z["loc"]))
        stats["seam_deg"], stats["seam_root"] = round(seam, 4), round(seam_d, 5)
        if seam > 0.05 or seam_d > 1e-4:
            problems.append("loop seam %.3f deg, %.5f root" % (seam, seam_d))
    if "gait" in spec and len(spec.get("markers", [])) != FOOTFALLS_PER_CYCLE.get(name):
        problems.append("%d Footfall markers, %s expected" % (len(spec.get("markers", [])), FOOTFALLS_PER_CYCLE.get(name)))
    for b in ("Head", "L_ForePaw", "R_ForePaw", "L_HindPaw", "R_HindPaw", "Tail8"):
        worst, at = 0.0, None
        for i in range(1, len(frames) - 1):
            a, c, d = frames[i - 1]["pos"][b], frames[i]["pos"][b], frames[i + 1]["pos"][b]
            jerk = np.linalg.norm(a - 2 * c + d)
            speed = max(np.linalg.norm(c - a), np.linalg.norm(d - c))
            if any(abs(frames[i]["t"] - x) < 1.6 / FPS for x in list(spec["contacts"]) + spec.get("accents", [])):
                continue
            if jerk > 0.9 * speed and jerk > 0.006 and jerk > worst:
                worst, at = float(jerk), frames[i]["t"]
        stats["pop_" + b] = [round(worst, 4), at]
        if worst > (0.045 if spec["loop"] else 0.02):
            problems.append("%s pops %.3f at %s" % (b, worst, at))
    return stats, problems


def write(name, spec, frames, out):
    out.mkdir(parents=True, exist_ok=True)
    moving = [b for b in frames[0]["basis"] if any(angle_of(f["basis"][b]) > 1e-4 for f in frames)]
    if any(np.linalg.norm(f["loc"]) > 1e-6 for f in frames) and "Root" not in moving:
        moving.insert(0, "Root")
    g = spec.get("gait")
    data = {"name": name, "phase": PHASE, "length": spec["length"], "loop": spec["loop"], "priority": spec["priority"],
            "contacts": spec["contacts"], "markers": [{"t": m[0], "name": m[1], "value": m[2]} for m in spec.get("markers", [])],
            "fps": FPS, "bones": moving, "studs_per_unit": spu(),
            "rate": round(float(np.linalg.norm(g.get("vel", (0, 0)))) * spu(), 4) if g else None,
            "turn_rate": g.get("yaw_rate") if g else None,
            "frames": [{"t": f["t"], "q": {b: [round(float(x), 6) for x in quat(f["basis"][b])] for b in moving},
                        "loc": [round(float(x), 6) for x in f["loc"]]} for f in frames]}
    (out / (name + ".json")).write_text(json.dumps(data))
    return len(moving)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("mode", choices=["bake"])
    ap.add_argument("--phase", type=int, default=1)
    ap.add_argument("--clips", default="")
    a = ap.parse_args()
    use_phase(a.phase)
    out = ROOT / "work" / "baize_anim" / ("bake_p%d" % a.phase)
    specs = clip_specs()
    want = [c for c in a.clips.split(",") if c] or list(specs)
    bad = 0
    for name in want:
        spec = specs[name]
        frames = bake(spec)
        stats, problems = check(name, spec, frames)
        moving = write(name, spec, frames, out)
        bad += bool(problems)
        top = sorted(((v, k) for k, v in stats.items() if isinstance(v, float) and k in rig()["order"]), reverse=True)[:4]
        extra = {k: v for k, v in stats.items() if k not in rig()["order"] and not k.startswith("pop_")}
        print("%s %-13s %4.2fs %2d bones  peak %s  %s  %s" % ("FIX" if problems else "OK ", name, spec["length"], moving,
              ", ".join("%s %.0f" % (k, v) for v, k in top), json.dumps(extra), "; ".join(problems)))
    raise SystemExit(1 if bad else 0)


if __name__ == "__main__":
    main()
