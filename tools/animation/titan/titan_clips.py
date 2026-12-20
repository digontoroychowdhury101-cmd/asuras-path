"""The Slumbering Titan's authored clips, keyed on his skin bones (pure Python and numpy; no Blender).

    python tools/animation/titan/titan_clips.py bake                      # every clip -> work/titan_anim/bake/<Clip>.json
    python tools/animation/titan/titan_clips.py bake --clips WalkForward  # one clip

Why: until 8 Dec 2026 his body only had BossBones' procedural stand-in, which rests while an attack flag is set. The
creator saw a statue carried across the field ("a hunk of mass that glides") and asked for real animation on every body
part, as Shen has. This file is that set: Idle, WalkForward, RunForward, TurnLeft, TurnRight, WorldTremor, CryptHand,
MagmaWake, PostureBreak (the stance-break kneel) and Death; and since 20 Dec his rock magic, SlabSweep, CairnMaul and
HeaveStone, which carry the sfx session's KeyframeMarkers (RockGrow1-3, Impact, Crumble, Release) and generic "Sfx" markers whose
Value names the uploaded sound to play at the root.

Rig: tools/animation/titan/data/rest.json (wu_rest.py on work/boss_import/titan/rig/SlumberingTitan_rig.blend). Blender
axes: +X his left, -Y his front, +Z up, rig units (STUDS_PER_UNIT scale-1 studs each). A bone's own turn is applied
about world axes at its joint after its parents have posed (as Wu's clips and BossBones do); each frame's turn becomes
the bone's basis rotation, the Roblox Bone.Transform.

The joint rule (creator, 5 Dec 2026): every limb bone only rotates. Root is the one bone that translates (the bob, the
crouch, the kneel and the fall; tools/test_animation_rigidity.py lets Root move), so nothing stretches or leaves its socket.

Planted feet: legs are solved per frame by two-bone IK (hip, knee, ankle), with the knee kept on the side it bends to at
rest. A planted foot holds its ball still against the ground; in a gait the ground runs back under him at the clip's
own speed (WalkForward, RunForward) or turns under him (TurnLeft, TurnRight), and the planted ball rides exactly with it.
check() measures every planted frame's slip against that ground and fails a clip past SLIP_MAX.

The 12 principles, as applied:
- anticipation and staging: every attack winds the other way first (the spine arches before the slam, the arm draws back
  before the grab) and holds that read before the release, which lands on the server's contact time;
- squash and stretch within the joint rule: Root dips on each foot contact (the weight lands), and rises off the stance;
- slow in, slow out: keys ease in and out; a release eases in (accelerates) into contact, the follow-through eases out;
- follow-through and overlapping action: the head and the forearms trail their parents (LAG); the column on his back
  and the antler trail the chest and head;
- arcs: hands travel on solved arcs from raised to contact, never on lines through the body;
- secondary action: fingers curl and open, the head looks, the chest breathes;
- timing: contacts match BossAttackCatalog (WorldTremor 1.5 then 1.15 later, CryptHand 1.6, MagmaWake 2.0; TitanRock
  SlabSweep 2.3, CairnMaul 2.6, HeaveStone 3.0, authored at those times, so no RETIME rows);
- exaggeration: big, slow, heavy; a colossus' moves are long windups and short, hard contacts;
- solid drawing and appeal: the pose gate (titan_review.py) is read from three-quarter and side views before upload.
"""
import argparse
import json
import math
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[3]
HERE = Path(__file__).resolve().parent
FPS = 30
OUT = ROOT / "work" / "titan_anim" / "bake"
STUDS_PER_UNIT = 3.2      # scale-1 studs per rig unit (tools/blender/boss_import/titan_landmarks.json)
GROUND = -0.90            # rig z of the ground under his rest feet (the toe tips' landmark height)
HAND_PLANT = GROUND + 0.27  # wrist height of a fist set on the ground (hand IK targets): its knuckles then touch (FIST_DEPTH)
MAGMA_LIFT = 0.12          # MagmaWake drives its fists in pitched forward, knuckles lower than a flat plant
DEATH_SAG, DEATH_LIFT = 0.05, 0.04 # Death: how far the hands sag as he sinks, and where they come to rest
SLIP_MAX = 0.004          # rig units a planted ball may drift from its ground point (0.013 scale-1 studs)
SINK_MAX = 0.004          # rig units a ball may sit below the ground
HAND_SLACK = 0.02         # rig units an outstretched hand may fall short of its target (0.19 studs on the scale-3 boss)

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


def minrot(u, v):
    """The smallest rotation taking direction u onto direction v."""
    u = u / np.linalg.norm(u)
    v = v / np.linalg.norm(v)
    c = float(np.dot(u, v))
    w = np.cross(u, v)
    s = float(np.linalg.norm(w))
    if s < 1e-9:
        return np.eye(3)  # the chain never folds back on itself, so u and v are never opposite
    k = w / s
    K = np.array([[0, -k[2], k[1]], [k[2], 0, -k[0]], [-k[1], k[0], 0]])
    return np.eye(3) + s * K + (1 - c) * (K @ K)


def smooth(u):
    return u * u * (3 - 2 * u)


EASE = {"l": lambda u: u, "io": smooth, "i": lambda u: u * u, "o": lambda u: 1 - (1 - u) * (1 - u),
        "h": lambda u: 0.0}


def T(*keys):
    """Track from (t, a, b, c[, ease]) keys: degrees for turns, rig units for positions."""
    return [(k[0], (k[1], k[2], k[3]), k[4] if len(k) > 4 else "io") for k in keys]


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


# ------------------------------------------------------------------------------------------------ rig
def load_rig():
    data = json.loads((HERE / "data" / "rest.json").read_text())
    bones = data["bones"]
    by = {b["name"]: b for b in bones}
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
    return {"order": order, "parent": parent, "rel": rel, "wrest": wrest, "head": head, "off": off, "children": children,
            "by": by}


RIG = None


def rig():
    global RIG
    if RIG is None:
        RIG = load_rig()
    return RIG


def fk(own, root_d):
    """World rotations and head positions from each bone's own turn (world axes, at its joint) and Root's offset."""
    R = rig()
    world, pos = {}, {}
    for b in R["order"]:
        p = R["parent"][b]
        pw = world[p] if p else np.eye(3)
        world[b] = own[b] @ pw @ R["rel"][b]
        pos[b] = (R["head"][b] + root_d) if not p else pos[p] + world[p] @ R["off"][b]
    return world, pos


def set_world(own, world, b, want):
    """The own turn that gives bone b the world rotation `want`, under its parent's current pose."""
    R = rig()
    p = R["parent"][b]
    pre = (world[p] if p else np.eye(3)) @ R["rel"][b]
    own[b] = want @ pre.T


def rest_bend(upper, mid, end):
    """The chain's rest reach direction and the side its middle joint bends to, both in its parent's rest frame."""
    R = rig()
    A, B, C = R["head"][upper], R["head"][mid], R["head"][end]
    e0 = (C - A) / np.linalg.norm(C - A)
    n0 = (B - A) - np.dot(B - A, e0) * e0
    n0 /= np.linalg.norm(n0)
    par = R["wrest"][R["parent"][upper]]
    return par.T @ e0, par.T @ n0


def two_bone(own, root_d, upper, mid, end, target, end_world=None, twist=0.0):
    """Turn upper and mid so end's head reaches target. The knee or elbow bends to the side it bends to at rest,
    carried round by the limb's swing (an arm raised overhead bends its elbow forward, as a real one does), plus
    `twist` degrees about the reach line (elbows out, knees in). end_world: end's wanted world rotation (a planted
    foot), else the end follows the chain rigidly."""
    R = rig()
    world, pos = fk(own, root_d)
    A, B, C = pos[upper], pos[mid], pos[end]
    l1, l2 = np.linalg.norm(B - A), np.linalg.norm(C - B)
    v = target - A
    d = float(np.linalg.norm(v))
    reach = l1 + l2
    short = max(0.0, d - (reach - 1e-4))
    d = min(max(d, abs(l1 - l2) + 1e-4), reach - 1e-4)
    e = v / np.linalg.norm(v)
    p = R["parent"][upper]
    e0, n0 = rest_bend(upper, mid, end)
    e0, n0 = world[p] @ e0, world[p] @ n0
    n = minrot(e0, e) @ n0
    if twist:
        k = e
        K = np.array([[0, -k[2], k[1]], [k[2], 0, -k[0]], [-k[1], k[0], 0]])
        a_ = math.radians(twist)
        n = (np.eye(3) + math.sin(a_) * K + (1 - math.cos(a_)) * (K @ K)) @ n
    n = n - np.dot(n, e) * e
    n /= np.linalg.norm(n)
    ca = (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d)
    a = math.acos(max(-1.0, min(1.0, ca)))
    B2 = A + l1 * (math.cos(a) * e + math.sin(a) * n)
    C2 = A + d * e
    R1 = minrot(B - A, B2 - A)
    R2 = minrot(R1 @ (C - B), C2 - B2)
    Wu_, Wm_, We_ = R1 @ world[upper], R2 @ R1 @ world[mid], R2 @ R1 @ world[end]
    set_world(own, world, upper, Wu_)
    world[upper] = Wu_
    set_world(own, world, mid, Wm_)
    world[mid] = Wm_
    set_world(own, world, end, end_world if end_world is not None else We_)
    return short


# ------------------------------------------------------------------------------------------------ feet
LEGS = {"L": ("L_Thigh", "L_Shin", "L_Foot", "L_Toes"), "R": ("R_Thigh", "R_Shin", "R_Foot", "R_Toes")}
ARMS = {"L": ("L_UpperArm", "L_Forearm", "L_Hand"), "R": ("R_UpperArm", "R_Forearm", "R_Hand")}
# His stance: the walk's mid-stance footing, so Idle, every attack and the gaits share one footing and a blend between
# them never slides a foot. The right leg is nearly straight at bind (hip to ankle 0.622 of 0.63), so the right foot
# sits a little behind its bind spot; with STANCE_CROUCH that leaves every planted knee some slack.
STANCE = {"L": (0.0, -0.02, 0.0), "R": (0.0, 0.10, 0.0)}
STANCE_CROUCH = 0.035


def foot_pose(side, ball, yaw_deg=0.0, pitch_deg=0.0):
    """Ankle target, foot and toes world rotations for a foot whose ball sits at `ball`, turned yaw about the vertical
    and pitched (heel up positive) about the ball. The toes stay flat on the ground whatever the heel does."""
    R = rig()
    _, _, foot, toes = LEGS[side]
    Q = rot(2, yaw_deg) @ rot(0, pitch_deg)
    ankle = ball + Q @ (R["head"][foot] - R["head"][toes])
    return ankle, Q @ R["wrest"][foot], rot(2, yaw_deg) @ R["wrest"][toes]


def plant(own, root_d, side, ball, yaw_deg=0.0, pitch_deg=0.0, twist=0.0):
    thigh, shin, foot, toes = LEGS[side]
    ankle, fw, tw = foot_pose(side, ball, yaw_deg, pitch_deg)
    short = two_bone(own, root_d, thigh, shin, foot, ankle, fw, twist)
    world, _ = fk(own, root_d)
    set_world(own, world, toes, tw)
    return short


def rest_ball(side):
    return rig()["head"][LEGS[side][3]].copy()


# ------------------------------------------------------------------------------------------------ gaits
def ground_vel(g):
    """The ground's velocity under him in his frame, rig units a second: +y for a forward walk (it runs back)."""
    return g.get("vel", (0.0, g.get("speed", 0.0)))


def gait_feet(t, g):
    """Each foot's ball, yaw, pitch and planted flag for a stepping gait at time t.
    g: length, duty, speed (rig units a second, the ground running back under him: +Y), yaw_rate (degrees a second,
    the ground turning under him), lift, heel (heel-off pitch at lift-off), phase per side, shift (neutral offsets)."""
    out = {}
    L = g["length"]
    pivot = rig()["head"]["Root"][:2]
    for side in ("L", "R"):
        u = ((t / L) + g["phase"][side]) % 1.0
        n = rest_ball(side) + np.array(g["shift"][side])
        half = g["duty"] * L / 2

        def ground(tau):  # where a point under the neutral ball is tau seconds after mid-stance, in his frame
            p = n.copy()
            if g.get("yaw_rate"):
                a = math.radians(-g["yaw_rate"] * tau)
                xy = p[:2] - pivot
                p[:2] = pivot + np.array([xy[0] * math.cos(a) - xy[1] * math.sin(a), xy[0] * math.sin(a) + xy[1] * math.cos(a)])
            p[:2] += np.array(ground_vel(g)) * tau
            return p

        def yaw_at(tau):
            return -g.get("yaw_rate", 0.0) * tau

        if u < g["duty"]:
            tau = u * L - half
            roll = g["heel"] * smooth(max(0.0, (u - (g["duty"] - g["roll"])) / g["roll"])) if g["roll"] > 0 else 0.0
            out[side] = (ground(tau), yaw_at(tau), roll, True)
        else:
            s = (u - g["duty"]) / (1 - g["duty"])
            swing = (1 - g["duty"]) * L
            a, b = ground(half), ground(-half)
            va = (ground(half + 1e-3) - a) / 1e-3
            # Hermite from lift-off to touch-down; the ends move with the ground, so the foot leaves and lands without a jerk
            h00, h10, h01, h11 = 2 * s ** 3 - 3 * s ** 2 + 1, s ** 3 - 2 * s ** 2 + s, -2 * s ** 3 + 3 * s ** 2, s ** 3 - s ** 2
            p = h00 * a + h10 * swing * va + h01 * b + h11 * swing * va
            p[2] = n[2] + g["lift"] * math.sin(math.pi * s ** 0.8) ** 1.2  # it drops faster than it rose: a heavy footfall
            yaw = yaw_at(half) + (yaw_at(-half) - yaw_at(half)) * smooth(s)
            pitch = g["heel"] * (1 - smooth(min(1.0, s / 0.45))) - g["toe_up"] * math.sin(math.pi * min(1.0, max(0.0, (s - 0.35) / 0.6)))
            out[side] = (p, yaw, pitch, False)
    return out


def contact_dip(t, g):
    """Root's vertical offset over a gait: the crouch, a dip as each foot takes the weight, a rise over mid-stance."""
    L, z = g["length"], -g["crouch"]
    for side in ("L", "R"):
        u = ((t / L) + g["phase"][side]) % 1.0  # 0 at this foot's touch-down
        z -= g["dip"] * math.exp(-((u - g["dip_at"]) / g["dip_w"]) ** 2)
        z -= g["dip"] * math.exp(-((u - 1 - g["dip_at"]) / g["dip_w"]) ** 2)
    return z


# ------------------------------------------------------------------------------------------------ clips
Z3 = (0, 0, 0)
LAG = {"Neck": 0.05, "Head": 0.09, "L_Forearm": 0.07, "R_Forearm": 0.07, "L_Hand": 0.11, "R_Hand": 0.11,
       "Column": 0.12, "Antler": 0.06}


def loop_track(length, pairs):
    """A looping track from (phase 0..1, x, y, z) keys; the last key repeats the first."""
    keys = [(p * length, x, y, z) for p, x, y, z in pairs]
    keys.append((length, *pairs[0][1:]))
    return T(*keys)


def gait_upper(L, k, side_first="L", arm=14.0, abduct=0.0, lag=0.0):
    """The upper body over one stride (creator 10 Dec: slow, heavy, arms sized to his proportions). The pelvis yaws its
    leading hip forward and rolls down onto the stance side as the weight lands; the spine, then the chest, counter it a little later each (the
    torso lags the hips, lag in stride phase); each contact folds the spine forward as the weight lands and the head
    rides it level. The arms swing from the shoulder counter to the legs (the left arm back as the left foot lands),
    trailing the shoulders by lag, the forearm and hand later still (LAG). The left fist hangs ahead of the left knee,
    so the left arm swings `abduct` degrees out from the body and its fist passes outside the knee (fist to leg, joint
    distance: walk 0.355 at t 0.17, run 0.33; the right fist has always run closer, 0.22). k scales the body's sway; arm is the shoulder swing, degrees."""
    yaw, roll = 7 * k, 3.5 * k

    def cyc(fn):
        return loop_track(L, [(p, *fn(p)) for p in [i / 16 for i in range(16)]])

    c = lambda p: math.cos(2 * math.pi * p)
    sn = lambda p: math.sin(2 * math.pi * p)
    s2 = lambda p: math.sin(4 * math.pi * p)
    a = lag + 0.04  # the shoulder swing trails the hips
    return {
        "Hips": cyc(lambda p: (1.5 * k * s2(p + 0.1), roll * sn(p), -yaw * c(p))),
        "Spine1": cyc(lambda p: (1.4 * k * s2(p + 0.1 - lag * 0.5), -roll * 0.4 * sn(p - lag * 0.5), yaw * 0.45 * c(p - lag * 0.5))),
        "Spine2": cyc(lambda p: (1.6 * k * s2(p + 0.1 - lag), -roll * 0.3 * sn(p - lag), yaw * 0.4 * c(p - lag))),
        "Chest": cyc(lambda p: (1.0 * k * s2(p + 0.1 - lag * 1.4), -roll * 0.3 * sn(p - lag * 1.4), yaw * 0.35 * c(p - lag * 1.4))),
        "Neck": cyc(lambda p: (-1.8 * k * s2(p + 0.1 - lag * 1.6), 0, -yaw * 0.3 * c(p - lag * 1.6))),
        "Head": cyc(lambda p: (-2.2 * k * s2(p + 0.1 - lag * 1.8), roll * 0.3 * sn(p - lag * 1.8), -yaw * 0.25 * c(p - lag * 1.8))),
        "L_Clavicle": cyc(lambda p: (0, 0, 2 * k * c(p - a))),
        "R_Clavicle": cyc(lambda p: (0, 0, 2 * k * c(p - a))),
        "L_UpperArm": cyc(lambda p: (arm * c(p - a), -abduct - 0.25 * abduct * (1 + c(p - a)), 0)),
        "R_UpperArm": cyc(lambda p: (-arm * c(p - a), 0, 0)),
        "L_Forearm": cyc(lambda p: (arm * 0.4 * c(p - a - 0.05) - 4 * k, 0, 0)),
        "R_Forearm": cyc(lambda p: (-arm * 0.4 * c(p - a - 0.05) - 4 * k, 0, 0)),
        "Column": cyc(lambda p: (1.5 * k * s2(p + 0.35), 0, 0)),
    }


def body_sway(t, g):
    """Root's sideways shift over a gait: the weight moves over the foot about to stand alone before the other lifts
    (sway, rig units; lead, stride phase ahead of that foot's mid-stance). +x is his left."""
    if not g.get("sway"):
        return 0.0
    p = (t / g["length"]) + g["phase"]["L"]
    return g["sway"] * math.cos(2 * math.pi * (p - (g["duty"] / 2 - g.get("lead", 0.0))))


# Mass pass (creator 10 Dec: "move slow ... his steps should be heavy"). A stride now takes twice as long and reaches
# further: each foot stands 68% of a 2.6 s cycle, so both feet share the weight a long while; as a foot lands the hips
# drop and the knee folds into it (dip), and the body has already shifted over the other foot before one lifts (sway).
WALK = {"length": 2.6, "duty": 0.68, "speed": 0.33, "lift": 0.09, "heel": 16.0, "roll": 0.16, "toe_up": 6.0,
        "phase": {"L": 0.0, "R": 0.5}, "crouch": 0.07, "dip": 0.05, "dip_at": 0.07, "dip_w": 0.075,
        "sway": 0.035, "lead": 0.08, "shift": STANCE}
RUN = {"length": 1.6, "duty": 0.6, "speed": 0.62, "lift": 0.13, "heel": 19.0, "roll": 0.2, "toe_up": 9.0,
       "phase": {"L": 0.0, "R": 0.5}, "crouch": 0.11, "dip": 0.065, "dip_at": 0.07, "dip_w": 0.07,
       "sway": 0.03, "lead": 0.06, "shift": STANCE}
BACK = dict(WALK, length=2.8, vel=(0.0, -0.24), lift=0.075, heel=10.0, toe_up=4.0, dip=0.04)  # he backs off, heavier
STRAFE_SPEED = 0.2
STRAFE = dict(WALK, length=2.6, duty=0.7, lift=0.075, heel=8.0, toe_up=3.0, crouch=0.07, dip=0.04, sway=0.0,
              phase={"L": 0.0, "R": 0.5})
TURN_RATE = 45.0  # degrees a second at playback 1 (BossAnimationRules.TurnRates.SlumberingTitan)
TURN = {"length": 2.2, "duty": 0.62, "yaw_rate": TURN_RATE, "lift": 0.09, "heel": 10.0, "roll": 0.15, "toe_up": 4.0,
        "phase": {"L": 0.0, "R": 0.5}, "crouch": 0.06, "dip": 0.04, "dip_at": 0.07, "dip_w": 0.075,
        "sway": 0.03, "lead": 0.08, "shift": STANCE}


def strafe_spec(sign):
    # Side-steps (StrafeLeft sign +1: he travels to his left, +x). The lead foot reaches out, the trail foot follows,
    # and the feet never cross; he leans a little into the travel and looks where he is going.
    g = dict(STRAFE, vel=(-STRAFE_SPEED * sign, 0.0))
    L = g["length"]
    tracks = gait_upper(L, 0.5, arm=4.0, abduct=6.0, lag=0.05)
    for b, f in (("Hips", 1.0), ("Spine2", 0.6), ("Chest", 0.4)):
        tracks[b] = [(t, (v[0], v[1] - 3 * f * sign, v[2]), e) for t, v, e in tracks[b]]
    for b, f in (("Neck", 0.5), ("Head", 0.8)):
        tracks[b] = [(t, (v[0], v[1], v[2] + 8 * f * sign), e) for t, v, e in tracks[b]]
    return {"length": L, "loop": True, "priority": "Movement", "contacts": [], "tracks": tracks, "gait": g,
            "root": lambda t: np.array([body_sway(t, g), 0.0, contact_dip(t, g)])}


HEAD_HANG = 9.0  # degrees the sleepwalker's head hangs forward while he moves, shared by neck (0.4) and head (0.6)


def walk_spec(g, k, arm, lean, abduct=10.0):
    tracks = gait_upper(g["length"], k, arm=arm, abduct=abduct, lag=0.05)
    tracks["Spine1"] = [(t, (v[0] + lean * 0.4, v[1], v[2]), e) for t, v, e in tracks["Spine1"]]
    tracks["Spine2"] = [(t, (v[0] + lean * 0.4, v[1], v[2]), e) for t, v, e in tracks["Spine2"]]
    # the sleepwalker's lowered head (BOSS_SHEETS 4, kept by the orchestrator's 10 Dec ruling): neck and head hang forward
    tracks["Neck"] = [(t, (v[0] + HEAD_HANG * 0.4, v[1], v[2]), e) for t, v, e in tracks["Neck"]]
    tracks["Head"] = [(t, (v[0] - lean * 0.6 + HEAD_HANG * 0.6, v[1], v[2]), e) for t, v, e in tracks["Head"]]
    return {"length": g["length"], "loop": True, "priority": "Movement", "contacts": [], "tracks": tracks,
            "gait": g, "root": lambda t: np.array([body_sway(t, g), 0.0, contact_dip(t, g)])}


def turn_spec(sign):
    g = dict(TURN, yaw_rate=TURN_RATE * sign)
    L = g["length"]
    tracks = gait_upper(L, 0.6, arm=6.0, abduct=6.0, lag=0.05)
    lead = 6 * sign  # the chest and head lead into the turn: he looks where he is going
    for b, f in (("Spine2", 0.5), ("Chest", 0.6), ("Neck", 0.8), ("Head", 1.2)):
        hang = HEAD_HANG * {"Neck": 0.4, "Head": 0.6}.get(b, 0.0)
        tracks[b] = [(t, (v[0] + hang, v[1], v[2] + lead * f), e) for t, v, e in tracks[b]]
    return {"length": L, "loop": True, "priority": "Movement", "contacts": [], "tracks": tracks, "gait": g,
            "root": lambda t: np.array([body_sway(t, g), 0.0, contact_dip(t, g)])}


def idle_spec():
    L = 4.0
    breath = lambda a: loop_track(L, [(0.0, -a, 0, 0), (0.5, a, 0, 0)])
    return {"length": L, "loop": True, "priority": "Idle", "contacts": [],
            "root": lambda t: np.array([0.0, 0.0, -STANCE_CROUCH - 0.008 * (0.5 - 0.5 * math.cos(2 * math.pi * t / L))]),
            "plant": planted_rest(),
            "tracks": {
                "Hips": loop_track(L, [(0.0, 0, -1.2, 0), (0.5, 0, 1.2, 0)]),
                "Spine1": breath(0.8), "Spine2": breath(1.2), "Chest": breath(1.4),
                "Spine3": loop_track(L, [(0.0, 0, 0.6, 0), (0.5, 0, -0.6, 0)]),
                "Neck": loop_track(L, [(0.0, 1, 0, -2), (0.3, 0, 0, 5), (0.55, -1.5, 0, 4), (0.8, 0.5, 0, -4)]),
                "Head": loop_track(L, [(0.0, 1.5, 0, -3), (0.3, -1, 1.5, 6), (0.55, -2.5, 0, 5), (0.8, 1, -1, -5)]),
                "L_Clavicle": loop_track(L, [(0.0, 0, 0, 0), (0.5, 0, 1.5, 0)]),
                "R_Clavicle": loop_track(L, [(0.0, 0, 0, 0), (0.5, 0, -1.5, 0)]),
                "L_UpperArm": loop_track(L, [(0.0, -1, 0, 0), (0.5, 2.5, -1, 0)]),
                "R_UpperArm": loop_track(L, [(0.0, 1, 0, 0), (0.5, -2.5, 1, 0)]),
                "L_Forearm": loop_track(L, [(0.0, 0, 0, 0), (0.5, -2.5, 0, 0)]),
                "R_Forearm": loop_track(L, [(0.0, 0, 0, 0), (0.5, -2.5, 0, 0)]),
                "L_Fingers": loop_track(L, [(0.0, 0, 0, 0), (0.6, 5, 0, 0)]),
                "R_Fingers": loop_track(L, [(0.0, 0, 0, 0), (0.6, 5, 0, 0)]),
                "Column": loop_track(L, [(0.0, -0.8, 0, 0), (0.5, 0.8, 0, 0)]),
            }}


def planted_rest():
    return {s: (stance_ball(s), 0, 0) for s in ("L", "R")}


def stance_ball(side):
    return rest_ball(side) + np.array(STANCE[side])


def hand_rest(side):
    """Where the wrist hangs in his stance: at rest, carried by CARRY_DEFAULT (so a hand IK clip starts and ends where
    the idle holds it)."""
    R = rig()
    own = {b: np.eye(3) for b in R["order"]}
    carry_fists(own, {})
    return fk(own, np.zeros(3))[1][ARMS[side][2]].copy()


def stance_track(side, keys):
    """A foot's ball track from (t, dx, dy, dz[, ease]) offsets from its stance spot."""
    b = stance_ball(side)
    return T(*[(k[0], b[0] + k[1], b[1] + k[2], b[2] + k[3]) + tuple(k[4:]) for k in keys])


def root_track(keys, L):
    tr = T(*keys)
    return lambda t: sample(tr, t, L, False)


def strike_spec():
    # His slam (the Strike slot; BossAnimationRules.Contacts SlumberingTitan Strike 0.9): the long right arm climbs
    # overhead while the torso winds right and arches (0-0.62, held to 0.72 so it reads), then hammers down across
    # his body into the ground before his right foot at 0.9; he hangs on the blow, then hauls himself up by 2.0.
    L, c = 2.0, -STANCE_CROUCH
    r, l = hand_rest("R"), hand_rest("L")
    up, hit = (-0.27, 0.11, 0.95), (-0.24, -0.62, HAND_PLANT)
    return {"length": L, "loop": False, "priority": "Action", "contacts": [0.9], "plant": planted_rest(),
            "limits": {"R_UpperArm": 160},
            "root": root_track([(0, 0, 0, c), (0.62, 0, 0.03, c + 0.02), (0.72, 0, 0.035, c + 0.025, "o"), (0.9, 0, -0.05, c - 0.15, "i"),
                                (1.05, 0, -0.055, c - 0.165, "o"), (1.3, 0, -0.04, c - 0.13), (2.0, 0, 0, c)], L),
            "hands": {"R": T((0, *r), (0.32, -0.50, -0.30, 0.12), (0.62, *up), (0.72, up[0] + 0.02, up[1] + 0.04, up[2] + 0.03, "o"), (0.9, *hit, "i"),
                             (1.05, hit[0], hit[1] + 0.01, hit[2] + 0.01, "o"), (1.3, hit[0], hit[1] + 0.02, hit[2] + 0.05), (2.0, *r)),
                      "L": T((0, *l), (0.62, 0.45, -0.75, 0.05), (0.9, l[0] - 0.02, l[1] + 0.06, l[2] - 0.04, "i"),
                             (1.3, l[0] - 0.02, l[1] + 0.05, l[2] - 0.03), (2.0, *l))},
            "tracks": {
                "Hips": T((0, *Z3), (0.62, -3, 0, -6), (0.72, -4, 0, -7, "o"), (0.9, 10, 0, 6, "i"), (1.3, 9, 0, 5), (2.0, *Z3)),
                "Spine1": T((0, *Z3), (0.62, -4, 0, -7), (0.72, -5, 0, -8, "o"), (0.9, 10, 0, 7, "i"), (1.3, 9, 0, 6), (2.0, *Z3)),
                "Spine2": T((0, *Z3), (0.62, -4, 0, -6), (0.72, -5, 0, -7, "o"), (0.9, 11, 0, 7, "i"), (1.3, 10, 0, 6), (2.0, *Z3)),
                "Spine3": T((0, *Z3), (0.62, -3, 0, -4), (0.9, 9, 0, 5, "i"), (1.3, 8, 0, 4), (2.0, *Z3)),
                "Chest": T((0, *Z3), (0.62, -3, 2, -3), (0.9, 7, -3, 4, "i"), (1.3, 6, -2, 3), (2.0, *Z3)),
                "R_Clavicle": T((0, *Z3), (0.62, 0, 10, 0), (0.9, 0, -6, 6, "i"), (1.3, 0, -4, 4), (2.0, *Z3)),
                "Neck": T((0, *Z3), (0.62, 3, 0, -6), (0.9, -8, 0, 4, "i"), (1.3, -6, 0, 3), (2.0, *Z3)),
                "Head": T((0, *Z3), (0.62, 6, 0, -8), (0.72, 7, 0, -9, "o"), (0.9, -12, 0, 6, "i"), (1.05, -14, 0, 7, "o"), (2.0, *Z3)),
                "R_Fingers": T((0, *Z3), (0.5, 40, 0, 0), (1.5, 40, 0, 0), (2.0, *Z3)),
                "L_Fingers": T((0, *Z3), (0.6, 20, 0, 0), (1.6, 20, 0, 0), (2.0, *Z3)),
                "Column": T((0, *Z3), (0.72, -4, 0, 0), (0.95, 8, 0, 0, "o"), (1.4, 2, 0, 0), (2.0, *Z3)),
            }}


def world_tremor_spec():
    # Two stomps (WorldTremor, Shockwave: windup 1.5, Repeats 2, Interval 1.15, so contacts at 1.5 and 2.65). His
    # weight rolls onto the right foot while the left knee climbs (0-1.15) and hangs at the top (the read); the left
    # foot drives down flat and the whole body drops into it at 1.5. The weight rolls across, the right knee climbs
    # faster (anger builds) and slams at 2.65; he rises out of the crouch by 3.7. A stomp lands where it rose from,
    # so his footing never drifts.
    L, c = 3.7, -STANCE_CROUCH
    lift = 0.30
    return {"length": L, "loop": False, "priority": "Action", "contacts": [1.5, 2.65],
            "feet": {"L": (stance_track("L", [(0, 0, 0, 0), (0.35, 0, 0, 0), (1.15, 0.04, -0.06, lift), (1.3, 0.04, -0.07, lift + 0.03, "o"),
                                              (1.5, 0, 0, 0, "i"), (3.7, 0, 0, 0)]),
                           T((0, *Z3), (0.35, 0, 0, 0), (0.6, 12, 0, 0), (1.15, -10, 0, 0), (1.5, 0, 0, 0, "i"), (3.7, *Z3))),
                     "R": (stance_track("R", [(0, 0, 0, 0), (1.85, 0, 0, 0), (2.4, -0.03, -0.05, lift - 0.04), (2.48, -0.03, -0.06, lift - 0.02, "o"),
                                              (2.65, 0, 0, 0, "i"), (3.7, 0, 0, 0)]),
                           T((0, *Z3), (1.85, 0, 0, 0), (2.0, 12, 0, 0), (2.4, -10, 0, 0), (2.65, 0, 0, 0, "i"), (3.7, *Z3)))},
            "root": root_track([(0, 0, 0, c), (0.35, 0, 0, c - 0.01), (1.15, -0.09, 0.0, c + 0.0), (1.3, -0.095, 0.0, c + 0.005, "o"),
                                (1.5, -0.03, -0.02, c - 0.13, "i"), (1.62, -0.025, -0.02, c - 0.145, "o"), (1.85, 0.02, 0, c - 0.05),
                                (2.4, 0.11, 0.0, c - 0.01), (2.48, 0.115, 0.0, c - 0.005, "o"), (2.65, 0.04, -0.02, c - 0.14, "i"),
                                (2.78, 0.035, -0.02, c - 0.155, "o"), (3.7, 0, 0, c)], L),
            "tracks": {
                "Hips": T((0, *Z3), (1.15, 2, 6, 3), (1.5, 8, 0, 0, "i"), (1.85, 2, -2, 0), (2.4, 2, -6, -3), (2.65, 8, 0, 0, "i"), (3.7, *Z3)),
                "Spine1": T((0, *Z3), (1.15, -3, -3, -2), (1.5, 6, 0, 0, "i"), (2.4, -3, 3, 2), (2.65, 6, 0, 0, "i"), (3.7, *Z3)),
                "Spine2": T((0, *Z3), (1.15, -4, -3, -2), (1.5, 6, 0, 0, "i"), (2.4, -4, 3, 2), (2.65, 6, 0, 0, "i"), (3.7, *Z3)),
                "Chest": T((0, *Z3), (1.15, -3, -2, 0), (1.5, 4, 0, 0, "i"), (2.4, -3, 2, 0), (2.65, 4, 0, 0, "i"), (3.7, *Z3)),
                "L_Clavicle": T((0, *Z3), (1.15, 0, -10, 0), (1.5, 0, 5, 0, "i"), (2.4, 0, -6, 0), (2.65, 0, 5, 0, "i"), (3.7, *Z3)),
                "R_Clavicle": T((0, *Z3), (1.15, 0, 8, 0), (1.5, 0, -5, 0, "i"), (2.4, 0, 10, 0), (2.65, 0, -5, 0, "i"), (3.7, *Z3)),
                "L_UpperArm": T((0, *Z3), (1.15, -10, -35, 0), (1.5, -6, 5, 0, "i"), (2.4, -12, -30, 0), (2.65, -6, 5, 0, "i"), (3.7, *Z3)),
                "R_UpperArm": T((0, *Z3), (1.15, -10, 30, 0), (1.5, -6, -5, 0, "i"), (2.4, -12, 35, 0), (2.65, -6, -5, 0, "i"), (3.7, *Z3)),
                "L_Forearm": T((0, *Z3), (1.15, -25, 0, 0), (1.5, -30, 0, 0, "i"), (2.4, -25, 0, 0), (2.65, -30, 0, 0, "i"), (3.7, *Z3)),
                "R_Forearm": T((0, *Z3), (1.15, -25, 0, 0), (1.5, -30, 0, 0, "i"), (2.4, -25, 0, 0), (2.65, -30, 0, 0, "i"), (3.7, *Z3)),
                "Neck": T((0, *Z3), (1.15, 4, 0, 0), (1.5, -8, 0, 0, "i"), (2.4, 4, 0, 0), (2.65, -8, 0, 0, "i"), (3.7, *Z3)),
                "Head": T((0, *Z3), (1.15, 8, 0, 0), (1.5, -12, 0, 0, "i"), (1.62, -14, 0, 0, "o"), (2.4, 8, 0, 0), (2.65, -12, 0, 0, "i"),
                          (2.78, -14, 0, 0, "o"), (3.7, *Z3)),
                "L_Fingers": T((0, *Z3), (0.8, 40, 0, 0), (3.0, 40, 0, 0), (3.7, *Z3)),
                "R_Fingers": T((0, *Z3), (0.8, 40, 0, 0), (3.0, 40, 0, 0), (3.7, *Z3)),
                # the heavy column drags back while the chest drives each slam, then swings through and settles; keyed on the
                # chest's beats, LAG puts its peak 0.12 s after the chest's. The old +8 overshoot tipped its top over the bowed
                # head (agy, Combat's v572 take, 11 Dec)
                "Column": T((0, *Z3), (1.05, 1.5, 0, 0), (1.3, -4, 0, 0), (1.5, 3, 0, 0, "o"), (1.75, -1, 0, 0), (2.2, 1.5, 0, 0),
                            (2.45, -4, 0, 0), (2.65, 3, 0, 0, "o"), (2.9, -1, 0, 0), (3.7, *Z3)),
            }}


def crypt_hand_spec():
    # The grab (CryptHand, PerilousGrab, windup 1.6): his long right arm draws back past his hip while he turns away
    # (0-1.25, the read), then he lunges round and reaches low and far in front; the fingers close at 1.6, he hauls
    # the catch up to his chest (1.6-2.4) and settles by 3.2. The left fist braces out to the side.
    L, c = 3.2, -STANCE_CROUCH
    r, l = hand_rest("R"), hand_rest("L")
    back, reach, haul = (-0.62, 0.40, -0.18), (-0.20, -0.86, -0.46), (-0.22, -0.50, 0.12)
    return {"length": L, "loop": False, "priority": "Action", "contacts": [1.6], "plant": planted_rest(),
            "root": root_track([(0, 0, 0, c), (1.25, 0, 0.03, c - 0.02), (1.6, 0, -0.05, c - 0.12, "i"), (1.75, 0, -0.055, c - 0.125, "o"),
                                (2.4, 0, -0.02, c - 0.04), (3.2, 0, 0, c)], L),
            "hands": {"R": T((0, *r), (1.25, *back), (1.6, *reach, "i"), (1.75, reach[0], reach[1] + 0.02, reach[2] + 0.02, "o"), (2.4, *haul), (3.2, *r)),
                      "L": T((0, *l), (1.25, l[0] - 0.15, l[1] - 0.08, l[2] + 0.02), (1.6, l[0] + 0.04, l[1], l[2] - 0.08, "i"), (2.4, l[0] + 0.02, l[1] - 0.04, l[2]), (3.2, *l))},
            "tracks": {
                "Hips": T((0, *Z3), (1.25, 0, 0, -7), (1.6, 8, 0, 7, "i"), (2.4, 2, 0, 3), (3.2, *Z3)),
                "Spine1": T((0, *Z3), (1.25, -2, 0, -6), (1.6, 10, 0, 8, "i"), (2.4, 0, 0, 3), (3.2, *Z3)),
                "Spine2": T((0, *Z3), (1.25, -3, 0, -6), (1.6, 10, 0, 8, "i"), (2.4, -2, 0, 3), (3.2, *Z3)),
                "Spine3": T((0, *Z3), (1.25, -2, 0, -4), (1.6, 8, 0, 6, "i"), (2.4, -1, 0, 2), (3.2, *Z3)),
                "Chest": T((0, *Z3), (1.25, -2, 3, -5), (1.6, 6, -4, 6, "i"), (2.4, -3, 0, 2), (3.2, *Z3)),
                "R_Clavicle": T((0, *Z3), (1.25, 0, 0, -8), (1.6, 0, 0, 10, "i"), (2.4, 0, 0, 3), (3.2, *Z3)),
                "Neck": T((0, *Z3), (1.25, 2, 0, 8), (1.6, -6, 0, -6, "i"), (2.4, 3, 0, -2), (3.2, *Z3)),
                "Head": T((0, *Z3), (1.25, 4, 0, 10), (1.6, -8, 0, -8, "i"), (2.4, 6, 0, -3), (3.2, *Z3)),
                "R_Fingers": T((0, *Z3), (1.25, -15, 0, 0), (1.52, -20, 0, 0), (1.6, 45, 0, 0, "i"), (2.6, 45, 0, 0), (3.2, *Z3)),
                "L_Fingers": T((0, *Z3), (1.3, 25, 0, 0), (2.8, 25, 0, 0), (3.2, *Z3)),
                "Column": T((0, *Z3), (1.3, 0, 0, 4), (1.7, 0, 0, -6, "o"), (3.2, *Z3)),
            }}


def magma_wake_spec():
    # The ritual (MagmaWake, Ritual, windup 2.0): he rises, spreads his arms wide and high and throws his head back
    # (0-1.55, a long read), then folds into a deep crouch and drives both fists into the ground at his sides at 2.0,
    # holds them there trembling while the magma wakes (2.0-2.9), and heaves himself up by 3.8.
    L, c = 3.8, -STANCE_CROUCH
    def hand(side):
        s = 1 if side == "L" else -1
        r = hand_rest(side)
        wide = (0.89, -0.20, 0.82) if side == "L" else (-1.00, 0.03, 0.68)
        down = (0.62, -0.50, HAND_PLANT + MAGMA_LIFT) if side == "L" else (-0.54, -0.38, HAND_PLANT + MAGMA_LIFT)
        trem = [(2.0 + 0.12 * i, down[0], down[1], down[2] + (0.012 if i % 2 else 0.0)) for i in range(1, 8)]
        side_out = (1.0, -0.35, 0.05) if side == "L" else (-1.05, -0.25, 0.0)
        return T((0, *r), (0.8, r[0] + 0.25 * s, r[1] - 0.05, r[2] + 0.30), (1.55, *wide), (1.72, wide[0], wide[1] - 0.03, wide[2], "o"),
                 (1.88, *side_out, "i"), (2.0, *down, "l"), *trem, (3.8, *r))
    trem = lambda base, amp: [(2.0 + 0.12 * i, base + (amp if i % 2 else -amp), 0, 0, "io") for i in range(1, 8)]
    return {"length": L, "loop": False, "priority": "Action", "contacts": [2.0], "plant": planted_rest(),
            "limits": {"L_UpperArm": 160, "R_UpperArm": 160, "L_Forearm": 125, "R_Forearm": 125},
            "root": root_track([(0, 0, 0, c), (1.55, 0, 0.02, c + 0.02), (2.0, 0, -0.04, c - 0.26, "i"), (2.9, 0, -0.04, c - 0.25), (3.8, 0, 0, c)], L),
            "hands": {"L": hand("L"), "R": hand("R")},
            "tracks": {
                "Hips": T((0, *Z3), (1.55, -4, 0, 0), (2.0, 14, 0, 0, "i"), (2.9, 13, 0, 0), (3.8, *Z3)),
                "Spine1": T((0, *Z3), (1.55, -6, 0, 0), (2.0, 13, 0, 0, "i"), *trem(13, 0.6), (3.8, *Z3)),
                "Spine2": T((0, *Z3), (1.55, -7, 0, 0), (2.0, 13, 0, 0, "i"), *trem(13, 0.8), (3.8, *Z3)),
                "Spine3": T((0, *Z3), (1.55, -5, 0, 0), (2.0, 10, 0, 0, "i"), (2.9, 10, 0, 0), (3.8, *Z3)),
                "Chest": T((0, *Z3), (1.55, -6, 0, 0), (2.0, 8, 0, 0, "i"), *trem(8, 0.8), (3.8, *Z3)),
                "L_Clavicle": T((0, *Z3), (1.55, 0, -8, 0), (2.0, 0, 4, 0, "i"), (2.9, 0, 4, 0), (3.8, *Z3)),
                "R_Clavicle": T((0, *Z3), (1.55, 0, 8, 0), (2.0, 0, -4, 0, "i"), (2.9, 0, -4, 0), (3.8, *Z3)),
                "Neck": T((0, *Z3), (1.55, -10, 0, 0), (1.75, -12, 0, 0, "o"), (2.0, 4, 0, 0, "i"), (2.9, 2, 0, 0), (3.8, *Z3)),
                "Head": T((0, *Z3), (1.55, -18, 0, 0), (1.75, -20, 0, 0, "o"), (2.0, 8, 0, 0, "i"), *trem(8, 1.5), (3.8, *Z3)),
                "L_Fingers": T((0, *Z3), (1.55, -20, 0, 0), (1.9, 40, 0, 0, "i"), (2.9, 40, 0, 0), (3.8, *Z3)),
                "R_Fingers": T((0, *Z3), (1.55, -20, 0, 0), (1.9, 40, 0, 0, "i"), (2.9, 40, 0, 0), (3.8, *Z3)),
                "Column": T((0, *Z3), (1.55, -6, 0, 0), (2.1, 8, 0, 0, "o"), (2.9, 4, 0, 0), (3.8, *Z3)),
            }}


def path(t0, t1, fn):
    """Per-frame (t, x, y, z) keys of fn(t) over (t0, t1]: a hand on an arc, never a chord through his body."""
    n = max(2, int(round((t1 - t0) * FPS)))
    return [(t0 + (t1 - t0) * i / n, *fn(t0 + (t1 - t0) * i / n), "l") for i in range(1, n + 1)]


def lerp_ease(t, t0, t1, a, b, ease="io"):
    u = EASE[ease](min(1.0, max(0.0, (t - t0) / (t1 - t0))))
    return a + (b - a) * u


RockGrow = (0.2, 0.55, 0.9)  # the stone lands on his arm on these beats (KeyframeMarkers RockGrow1-3)


def rock_hand(a, b, reach, sag, beats=False):
    """Per-frame keys over (0, 1.02] for a hand that reaches from a to b (slow in and out, arriving at `reach`) while
    the stone claims it: on each RockGrow beat the arm drops a notch under the new weight (fast out, "o", over 0.12 s),
    then gives 40% of it back before the next. He makes no gesture; he reaches, and the rock is there. With `beats`,
    a long reach comes in steps instead, slowing almost to rest on each beat so no sag is lost in it, and arrives on
    the last (`reach` unused)."""
    a, b = np.array(a, float), np.array(b, float)

    def sag_at(t):
        z = 0.0
        for i, beat in enumerate(RockGrow):
            z -= sag * EASE["o"](min(1.0, max(0.0, (t - beat) / 0.12)))
            if i + 1 < len(RockGrow):
                z += 0.4 * sag * smooth(min(1.0, max(0.0, (t - beat - 0.12) / 0.16)))
        return z
    def stepped(t):  # slow in and out between beats, covering ground in proportion to the time between them
        ks = (0.0,) + RockGrow
        for t0, t1 in zip(ks, ks[1:]):
            if t <= t1:
                return (t0 + (t1 - t0) * smooth((t - t0) / (t1 - t0))) / ks[-1]
        return 1.0
    if beats:
        go = lambda t: 0.75 * stepped(t) + 0.25 * smooth(min(1.0, t / RockGrow[-1]))
    else:
        go = lambda t: smooth(min(1.0, t / reach))
    return path(0.0, 1.02, lambda t: tuple(a + (b - a) * go(t) + np.array([0.0, 0.0, sag_at(t)])))


def rock_steps(total, axis=0):
    """A track's keys from rest that step to `total` degrees about `axis` in three jolts, one on each RockGrow beat."""
    keys, prev = [(0, *Z3)], 0.0
    for i, b in enumerate(RockGrow):
        v = [0.0, 0.0, 0.0]
        v[axis] = prev
        keys.append((b, *v))
        prev = total * (i + 1) / len(RockGrow)
        v[axis] = prev
        keys.append((b + 0.12, *v, "o"))
    return keys


ROCK_BEATS = [(t, "RockGrow%d" % (i + 1), "") for i, t in enumerate(RockGrow)]


def slab_sweep_spec():
    # Clear the Board (SlabSweep, PerilousSweep, windup 2.3, Arc 150). He lets his long right arm hang out to his right
    # and the stone climbs it in three beats (RockGrow1-3, 0.2-0.9): each time the arm sags a notch under the new weight
    # and the fist closes tighter. He winds the other way: the hips, then the spine, coil right, the knees load and the
    # bladed arm swings back past his right hip, low (0.9-1.95, held and still creeping back so it reads). Then the
    # whole mass turns over the hips: the blade runs at shin height round the front, crossing it on the contact (2.3),
    # and on round to his left, where the turn spends itself (2.75). He hangs there, and as he straightens the stone
    # falls off the arm (Crumble 3.6): the lightened arm rises a little and the fingers open. He settles by 4.4.
    L, c = 4.4, -STANCE_CROUCH
    r, l = hand_rest("R"), hand_rest("L")
    P = rig()["head"]["Hips"][:2]
    def H(phi, rad, z):  # a point `rad` out from his hips, `phi` degrees round from his front toward his left
        a = math.radians(phi)
        return (P[0] + rad * math.sin(a), P[1] - rad * math.cos(a), z)
    # past the front the arm wraps in across him and rises a little as the turn spends itself (+66 at 2.9), then hangs
    phi = monotone([1.8, 1.95, 2.05, 2.3, 2.5, 2.75, 2.9, 2.95], [-114.0, -121.0, -119.0, 0.0, 44.0, 61.0, 66.0, 66.0])
    rad = monotone([1.8, 1.95, 2.17, 2.3, 2.75, 2.9, 2.95], [0.68, 0.72, 0.74, 0.51, 0.49, 0.48, 0.48])
    rise = lambda t: 0.05 * smooth(min(1.0, max(0.0, (t - 2.4) / 0.5)))
    sweep = lambda t: H(phi(t), rad(t),
                        GROUND + 0.46 - 0.04 * math.sin(math.pi * min(1.0, max(0.0, t - 1.8) / 0.85)) + rise(t))
    # the way back runs round the front again (not through his legs), slow; the arm rises a little as the stone falls
    # off it (Crumble), then hangs at rest
    rest_az = math.degrees(math.atan2(r[0] - P[0], -(r[1] - P[1])))
    rest_rad = float(np.hypot(r[0] - P[0], r[1] - P[1]))
    def back(t):  # slow in and out from the hang to rest, a little nearer him round the front (a shorter, slower way);
        # the lightened arm floats up on Crumble and sinks again
        lift = 0.07 * smooth(min(1.0, max(0.0, (t - 3.6) / 0.25))) * (1 - smooth(min(1.0, max(0.0, (t - 3.85) / 0.5))))
        u = smooth(min(1.0, max(0.0, (t - 2.95) / (L - 2.95))))
        return H(66.0 + (rest_az - 66.0) * u, 0.48 + (rest_rad - 0.48) * u - 0.06 * math.sin(math.pi * u ** 0.7),
                 lerp_ease(t, 2.95, L, GROUND + 0.51, r[2]) + 0.04 * math.sin(math.pi * u) + lift)
    reach = (r[0] - 0.08, r[1] - 0.10, r[2] + 0.04)
    return {"length": L, "loop": False, "priority": "Action", "contacts": [2.3], "plant": planted_rest(),
            "markers": ROCK_BEATS + [(0.2, "Sfx", "Cairn_RockGrow"), (2.3, "Impact", ""), (3.6, "Crumble", "")],
            "root": root_track([(0, 0, 0, c), (0.9, -0.01, 0, c - 0.02), (1.8, -0.06, 0.02, c - 0.16), (1.95, -0.065, 0.02, c - 0.17, "o"),
                                (2.3, 0, -0.02, c - 0.2, "i"), (2.55, 0.05, -0.02, c - 0.19, "o"), (2.8, 0.055, -0.01, c - 0.18),
                                (3.6, 0.02, 0, c - 0.08), (L, 0, 0, c)], L),
            "hands": {"R": T((0, *r), *rock_hand(r, reach, 0.2, 0.045), (1.8, *sweep(1.8)), *path(1.8, 2.95, sweep),
                             *path(2.95, L, back))},
            "tracks": {
                "Hips": T((0, *Z3), (0.9, 1, 0, -2), (1.8, 6, 0, -19), (1.95, 6.5, 0, -20), (2.3, 8, 0, -1, "i"), (2.55, 8, 0, 18, "o"),
                          (2.8, 8, 0, 19, "o"), (3.55, 4, 0, 10), (L, *Z3)),
                # the left arm is not in the blow: it hangs with the body, carried forward in the coil, swung back by the turn
                "L_UpperArm": T((0, *Z3), (1.8, 6, -22, 0), (2.3, 16, -26, 0, "i"), (2.6, 26, -30, 0, "o"), (2.85, 24, -28, 0), (3.6, 8, -10, 0), (L, *Z3)),
                "L_Forearm": T((0, *Z3), (1.8, -60, 0, 0), (2.6, -75, 0, 0), (2.85, -72, 0, 0), (3.6, -25, 0, 0), (L, *Z3)),
                "Spine1": T((0, *Z3), (0.9, 1, 0, -1), (1.8, 6, 0, -8), (1.98, 6.5, 0, -9, "o"), (2.33, 8, 0, 0, "i"),
                            (2.58, 8, 0, 8, "o"), (2.83, 8, 0, 9, "o"), (3.55, 4, 0, 5), (L, *Z3)),
                "Spine2": T((0, *Z3), (0.9, 1, 0, -1), (1.8, 6, 0, -8), (2.01, 6.5, 0, -9, "o"), (2.36, 8, 0, 0, "i"), (2.61, 8, 0, 8, "o"),
                            (2.86, 8, 0, 9, "o"), (3.55, 4, 0, 5), (L, *Z3)),
                "Spine3": T((0, *Z3), (1.8, 4, 0, -6), (2.04, 4.5, 0, -7, "o"), (2.39, 5, 0, 0, "i"), (2.64, 5, 0, 6, "o"), (2.89, 5, 0, 7, "o"),
                            (3.55, 2, 0, 3), (L, *Z3)),
                "Chest": T((0, *Z3), (1.8, 3, 0, -5), (2.07, 3.5, 0, -6, "o"), (2.42, 4, 0, 0, "i"), (2.67, 4, 0, 5, "o"), (2.92, 4, 0, 6, "o"),
                           (3.55, 2, 0, 3), (L, *Z3)),
                "R_Clavicle": T(*rock_steps(-6, 1), (1.8, 0, -4, -6), (2.3, 0, -6, 4, "i"),
                                (2.6, 0, -4, 10, "o"), (3.6, 0, -2, 4), (3.85, 0, 1, 3), (L, *Z3)),
                "L_Clavicle": T((0, *Z3), (1.8, 0, 0, 6), (2.6, 0, -3, -6), (3.6, 0, 0, -2), (L, *Z3)),
                "Neck": T((0, *Z3), (0.9, 3, 0, 0), (1.8, 6, 0, 8), (2.3, 4, 0, 0, "i"), (2.6, 5, 0, -8, "o"), (3.55, 3, 0, -3), (L, *Z3)),
                "Head": T((0, *Z3), (0.9, 4, 0, 0), (1.8, 8, 0, 10), (2.3, 6, 0, 0, "i"), (2.6, 8, 0, -10, "o"), (3.55, 4, 0, -4), (L, *Z3)),
                "R_Fingers": T(*rock_steps(45), (3.6, 45, 0, 0), (3.9, -10, 0, 0), (L, *Z3)),
                "L_Fingers": T((0, *Z3), (1.8, 25, 0, 0), (3.6, 25, 0, 0), (L, *Z3)),
                "Column": T((0, *Z3), (1.8, 0, 0, 3), (2.4, 0, 0, -6, "o"), (2.9, 0, 0, 2), (L, *Z3)),
            }}


def over(C, rad, a):
    """A point `rad` from C = (x, y, z), `a` degrees round from straight up toward his front, in his sagittal plane: the
    overhead arcs of the hammer and the boulder run on these, round his head rather than through it."""
    k = math.radians(a)
    return np.array([C[0], C[1] - rad * math.sin(k), C[2] + rad * math.cos(k)])


def cairn_maul_spec():
    # The Lid Comes Down (CairnMaul, Leap, windup 2.6; Travel is the hammer's reach, his feet stay where they stand).
    # Both hands reach in and meet before his belly and the stone grows between them into a hammer in three beats
    # (RockGrow1-3, 0.2-0.9), the hands sagging a notch with each. He winds the other way first: the knees load and the
    # hammer dips (1.25); then it climbs on an arc up his front, over his head, while he rises and arches back (2.0),
    # and hangs there, still creeping back (the read, 2.0-2.3). It comes down over the arc ahead of him, accelerating,
    # the spine folding and the whole body dropping onto it (Root), and strikes the ground at 2.6. He hangs on the blow,
    # hauls himself half up, and the hammer crumbles out of his hands (Crumble 4.0): they part and lift a little,
    # lightened. He settles by 4.8.
    L, c = 4.8, -STANCE_CROUCH
    r, l = hand_rest("R"), hand_rest("L")
    C = (-0.12, -0.10, 0.15)  # the arc's centre, about his shoulders' mid-line through the raise and the blow
    grip = (-0.02, -0.48, -0.08)
    # up the front, slow in and out (1.25-2.0); a slow creep back at the top, stopping dead at 2.3, the far end of the
    # anticipation; then down ahead of him, accelerating from rest into the ground ("i"), the radius opening as he folds
    def ang(t):
        if t <= 2.0:
            return lerp_ease(t, 1.25, 2.0, 132.0, 2.0)
        return lerp_ease(t, 2.0, 2.3, 2.0, -6.0) if t <= 2.3 else lerp_ease(t, 2.3, 2.6, -6.0, 130.0, "i")

    def rad(t):
        if t <= 2.3:
            return lerp_ease(t, 1.25, 2.0, 0.60, 0.66)
        u = min(1.0, (t - 2.3) / 0.3)  # it passes close over his head, then opens out as the hammer reaches for the ground
        return 0.66 - 0.16 * math.sin(math.pi * u ** 2.5) ** 2 + 0.12 * u ** 3
    blow = lambda t: over(C, rad(t), ang(t))
    dip = blow(1.25)
    hit = blow(2.6)
    haul = hit + np.array([0.0, 0.08, 0.18])

    def hand(side):
        s = 1 if side == "L" else -1
        rest = l if side == "L" else r
        # the two hands on the haft: the left above the right, a hand's width apart across him
        off = lambda t: np.array([0.09 * s, 0.0, 0.05 * s])
        at = lambda fn: (lambda t: tuple(fn(t) + off(t)))
        o = off(0)
        part = np.array([0.10 * s, -0.02, 0.06])

        def home(t):  # one slow way home: the hands part and lift a little as the hammer crumbles (to 4.3), then sink
            u = smooth((t - 4.0) / (L - 4.0))
            bump = smooth(min(1.0, (t - 4.0) / 0.3)) - smooth(min(1.0, max(0.0, (t - 4.3) / (L - 4.3))))
            return tuple((haul + o) * (1 - u) + np.array(rest) * u + part * bump)
        # the hands come together before his belly through the first two beats (the long right arm has far to come);
        # they come in steps, slowing as each stone lands, so every beat reads
        return T((0, *rest), *rock_hand(rest, np.array(grip) + o, None, 0.045, beats=True),
                 (1.25, *(np.array(dip) + o)), *path(1.25, 2.6, at(blow)),
                 (2.75, *(hit + o + np.array([0.0, 0.0, 0.015])), "o"), (3.0, *(hit + o + np.array([0.0, 0.02, 0.03]))),
                 (4.0, *(haul + o)), *path(4.0, L, home))
    return {"length": L, "loop": False, "priority": "Action", "contacts": [2.6], "plant": planted_rest(),
            "markers": ROCK_BEATS + [(0.2, "Sfx", "Cairn_RockGrow"), (2.6, "Impact", ""), (2.6, "Sfx", "Cairn_HammerBite"), (4.0, "Crumble", "")],
            "root": root_track([(0, 0, 0, c), (0.9, 0, -0.01, c - 0.03), (1.25, 0, -0.02, c - 0.11), (2.0, 0, 0.03, c + 0.02),
                                (2.3, 0, 0.04, c + 0.03, "o"), (2.6, 0, -0.05, c - 0.22, "i"), (2.75, 0, -0.055, c - 0.235, "o"),
                                (3.0, 0, -0.05, c - 0.22), (4.0, 0, -0.02, c - 0.10), (L, 0, 0, c)], L),
            "hands": {"L": hand("L"), "R": hand("R")},
            "tracks": {
                "Hips": T((0, *Z3), (0.9, 2, 0, 0), (1.25, 6, 0, 0), (2.0, -3, 0, 0), (2.3, -4, 0, 0, "o"), (2.6, 11, 0, 0, "i"),
                          (3.0, 10, 0, 0), (4.0, 5, 0, 0), (L, *Z3)),
                "Spine1": T((0, *Z3), (0.9, 2, 0, 0), (1.25, 5, 0, 0), (2.0, -5, 0, 0), (2.3, -6, 0, 0, "o"), (2.6, 9, 0, 0, "i"),
                            (3.0, 8, 0, 0), (4.0, 4, 0, 0), (L, *Z3)),
                "Spine2": T((0, *Z3), (0.9, 2, 0, 0), (1.25, 5, 0, 0), (2.0, -6, 0, 0), (2.3, -7, 0, 0, "o"), (2.6, 9, 0, 0, "i"),
                            (3.0, 8, 0, 0), (4.0, 4, 0, 0), (L, *Z3)),
                "Spine3": T((0, *Z3), (1.25, 4, 0, 0), (2.0, -4, 0, 0), (2.3, -5, 0, 0, "o"), (2.6, 9, 0, 0, "i"), (3.0, 8, 0, 0),
                            (4.0, 3, 0, 0), (L, *Z3)),
                "Chest": T((0, *Z3), (1.25, 3, 0, 0), (2.0, -4, 0, 0), (2.3, -5, 0, 0, "o"), (2.6, 7, 0, 0, "i"), (3.0, 6, 0, 0),
                           (4.0, 2, 0, 0), (L, *Z3)),
                "L_Clavicle": T((0, *Z3), (1.25, 0, 3, 0), (2.0, 0, -10, 0), (2.3, 0, -11, 0, "o"), (2.6, 0, 4, 0, "i"), (4.0, 0, 2, 0), (L, *Z3)),
                # the right shoulder sits further back than the left: it comes forward to put both hands on the haft
                "R_Clavicle": T((0, *Z3), (0.2, 0, 0, 4), (1.25, 0, -3, 6), (2.0, 0, 10, 2), (2.3, 0, 11, 2, "o"), (2.6, 0, -4, 14, "i"), (3.0, 0, -4, 13),
                                (4.0, 0, -2, 8), (L, *Z3)),
                "Neck": T((0, *Z3), (0.9, 3, 0, 0), (1.25, 5, 0, 0), (2.0, -2, 0, 0), (2.3, -3, 0, 0, "o"), (2.6, -2, 0, 0, "i"),
                          (3.0, 0, 0, 0), (4.0, 2, 0, 0), (L, *Z3)),
                "Head": T((0, *Z3), (0.9, 4, 0, 0), (1.25, 6, 0, 0), (2.0, -4, 0, 0), (2.3, -5, 0, 0, "o"), (2.6, -4, 0, 0, "i"),
                          (2.72, -1, 0, 0, "o"), (3.0, 1, 0, 0), (4.0, 3, 0, 0), (L, *Z3)),
                "L_Fingers": T(*rock_steps(45), (4.0, 45, 0, 0), (4.3, -10, 0, 0), (L, *Z3)),
                "R_Fingers": T(*rock_steps(45), (4.0, 45, 0, 0), (4.3, -10, 0, 0), (L, *Z3)),
                "Column": T((0, *Z3), (2.0, -3, 0, 0), (2.4, -5, 0, 0, "o"), (2.75, 8, 0, 0, "o"), (3.2, 3, 0, 0), (L, *Z3)),
            }}


def heave_stone_spec():
    # Pass the Bowl (HeaveStone, Hurl, windup 3.0 = the release). He folds down into a crouch and reaches to the floor
    # before him (0.2-0.9), and the floor heaves a boulder up into his hands (0.9-1.1), its weight pressing him down a
    # little more (1.1-1.3, the read before the lift). He lifts it with his legs to his chest (1.3-2.3), both hands
    # cupping it, then winds the other way: he sinks into his knees and leans back, drawing it in and down to his belly
    # (2.3-2.62), and hangs there, still sinking a hair (the read, to 2.85). He drives up out of his knees and heaves it
    # forward and up; it leaves his hands at 3.0, rising, and the arms follow it out, open (3.25). He settles by 4.3.
    # Both hands sit on the boulder (BOULDER) the whole time he holds it. Its size and his build rule out the other
    # throws: from behind the head it meets the column on his back, and any release above his chin meets his face or
    # antler.
    L, c = 4.3, -STANCE_CROUCH
    r, l = hand_rest("R"), hand_rest("L")
    floor = np.array([-0.05, -0.81, -0.38])  # already half out of the floor when his hands find it
    risen = floor + np.array([0.0, -0.03, 0.06])  # the heave rises it into his hands and a little away from him
    loaded = risen + np.array([0.0, 0.0, -0.035])
    chest = np.array([-0.05, -0.84, 0.02])  # held out past his bowed head and antler
    gather = np.array([-0.05, -0.68, -0.18])
    drawn = gather + np.array([0.0, -0.012, 0.01])  # where the draw-in stops; it creeps on to gather through the hold
    release = np.array([-0.05, -0.84, 0.08])  # below his face and rising: any higher and it meets his face or antler
    bow = lambda a, b, t0, t1, out: (lambda t: tuple(a + (b - a) * smooth((t - t0) / (t1 - t0))
                                                  + np.array([0.0, -out, 0.0]) * math.sin(math.pi * (t - t0) / (t1 - t0))))
    lift = bow(loaded, chest, 1.3, 2.3, 0.02)  # it bows out in front of his knees on the way up

    def push(t):  # accelerating ("i") into the release; it bows out a little ahead of his face
        u = EASE["i"]((t - 2.85) / 0.15)
        return tuple(gather + (release - gather) * u + np.array([0.0, -0.05, 0.0]) * math.sin(math.pi * u))

    def hand(side):
        s = 1 if side == "L" else -1
        rest = l if side == "L" else r
        g = np.array([0.335 * s, 0.0, -0.10])  # cupping it a little below its middle: |g| = BOULDER
        on = lambda fn: (lambda t: tuple(np.array(fn(t)) + g))
        through = release + np.array([0.06 * s, -0.06, 0.12]) + g
        return T((0, *rest), (0.2, rest[0], rest[1] + 0.02, rest[2] + 0.03), (0.9, *(floor + g)),
                 (1.1, *(risen + g), "o"), (1.3, *(loaded + g)), *path(1.3, 2.3, on(lift)), (2.62, *(drawn + g)),
                 (2.85, *(gather + g)), *path(2.85, 3.0, on(push)), (3.25, *through, "o"),
                 (L, *rest))
    return {"length": L, "loop": False, "priority": "Action", "contacts": [3.0], "plant": planted_rest(),
            "markers": [(0.0, "Sfx", "Cairn_RipHeave"), (3.0, "Release", "")],
            "root": root_track([(0, 0, 0, c), (0.2, 0, 0.01, c + 0.005), (0.9, 0, -0.02, c - 0.27), (1.1, 0, -0.02, c - 0.28),
                                (1.3, 0, -0.02, c - 0.30), (2.3, 0, 0.0, c - 0.03), (2.62, 0, 0.03, c - 0.14),
                                (2.85, 0, 0.035, c - 0.15, "o"), (3.0, 0, -0.03, c + 0.01, "i"), (3.25, 0, -0.05, c - 0.02, "o"), (L, 0, 0, c)], L),
            "hands": {"L": hand("L"), "R": hand("R")},
            "tracks": {
                # the right shoulder sits well behind the left: it comes forward, and the body turns a little to his left,
                # so the long right arm can share the boulder with the left
                "Hips": T((0, *Z3), (0.2, -2, 0, 0), (0.9, 5, 0, 3), (1.3, 5, 0, 3), (2.3, 3, 0, 3), (2.62, 0, 0, 2),
                          (2.85, -0.5, 0, 2, "o"), (3.0, 2, 0, 4, "i"), (3.25, 5, 0, 4, "o"), (L, *Z3)),
                "Spine1": T((0, *Z3), (0.2, -2, 0, 0), (0.9, 3, 0, 1), (1.3, 3, 0, 2), (2.3, 1, 0, 2), (2.62, -1, 0, 2),
                            (2.85, -1.5, 0, 2, "o"), (3.0, 1, 0, 2, "i"), (3.25, 3, 0, 2, "o"), (L, *Z3)),
                "Spine2": T((0, *Z3), (0.2, -2, 0, 0), (0.9, 3, 0, 1), (1.3, 3, 0, 2), (2.3, 1, 0, 2), (2.62, -1.5, 0, 2),
                            (2.85, -2, 0, 2, "o"), (3.0, 1, 0, 2, "i"), (3.25, 3, 0, 2, "o"), (L, *Z3)),
                "Spine3": T((0, *Z3), (0.9, 1, 0, 0), (1.3, 1, 0, 0), (2.3, 0, 0, 0), (2.62, -4, 0, 0), (3.0, 1, 0, 0, "i"),
                            (3.25, 2, 0, 0, "o"), (L, *Z3)),
                "Chest": T((0, *Z3), (0.9, 2, 0, 1), (1.3, 2, 0, 1), (2.3, 0, 0, 1), (2.62, -4, 0, 1), (3.0, 1, 0, 1, "i"),
                           (3.25, 2, 0, 1, "o"), (L, *Z3)),
                "L_Clavicle": T((0, *Z3), (0.9, 0, 4, -6), (1.3, 0, 5, -6), (2.3, 0, -2, -6), (2.62, 0, -6, -4), (3.0, 0, -8, -12, "i"),
                                (3.25, 0, -8, -12, "o"), (L, *Z3)),
                "R_Clavicle": T((0, *Z3), (0.9, 0, -4, 15), (1.3, 0, -5, 15), (2.3, 0, 2, 15), (2.62, 0, 6, 13), (3.0, 0, 8, 16, "i"),
                                (3.25, 0, 8, 16, "o"), (L, *Z3)),
                # he is asleep, but the head lifts off the boulder: the neck tips back as he bends to it
                "Neck": T((0, *Z3), (0.9, -9, 0, 0), (1.3, -10, 0, 0), (2.3, -5, 0, 0), (2.62, -6, 0, 0), (3.0, -8, 0, 0, "i"),
                          (3.25, -2, 0, 0, "o"), (L, *Z3)),
                "Head": T((0, *Z3), (0.9, -10, 0, 0), (1.3, -12, 0, 0), (2.3, -6, 0, 0), (2.62, -8, 0, 0), (3.0, -11, 0, 0, "i"),
                          (3.25, -4, 0, 0, "o"), (L, *Z3)),
                "L_Fingers": T((0, *Z3), (0.9, 10, 0, 0), (1.1, 35, 0, 0, "o"), (2.9, 35, 0, 0), (3.0, 0, 0, 0, "i"),
                               (3.2, -15, 0, 0, "o"), (L, *Z3)),
                "R_Fingers": T((0, *Z3), (0.9, 10, 0, 0), (1.1, 35, 0, 0, "o"), (2.9, 35, 0, 0), (3.0, 0, 0, 0, "i"),
                               (3.2, -15, 0, 0, "o"), (L, *Z3)),
                "Column": T((0, *Z3), (1.3, 4, 0, 0), (2.3, 0, 0, 0), (2.85, -4, 0, 0), (3.1, 6, 0, 0, "o"), (3.6, 2, 0, 0), (L, *Z3)),
            }}


BOULDER = 0.35  # rig units: the boulder's radius, so both cupping hands sit on its surface


def hit_spec(side):
    # A light blow, taken the way a colossus takes it (orchestrator 10 Dec: a small flinch of the struck side, the head
    # turning toward the blow, no stagger and no foot movement; BOSS_SHEETS 4: the sleepwalker reacts late). Nothing
    # moves for 0.08 s; then the struck side jerks away (fast out, "o") by 0.3, the head comes round toward the blow a
    # beat behind it (0.45), the body sinks a hair onto its knees, rebounds a little past rest (0.6) and settles by 1.1.
    # side: where the blow came from (BossAnimationRules.hitAction): Front, Back, Left or Right. Positive yaw turns him
    # to his left; positive spine pitch folds him forward; positive head pitch drops the chin.
    L, c = 1.1, -STANCE_CROUCH
    # (spine pitch, spine yaw, head pitch, head yaw, L shrug, R shrug)
    pose = {"Front": (-3.0, 0.0, 6.0, 0.0, -3.0, 3.0), "Back": (3.5, 3.0, -2.0, 16.0, 0.0, 0.0),
            "Left": (0.5, 5.0, 2.0, 14.0, -7.0, 0.0), "Right": (0.5, -5.0, 2.0, -14.0, 0.0, 7.0)}[side]
    sp, sy, hp, hy, ls, rs = pose

    def flinch(p, y, r=0.0, peak=0.3):
        return T((0, *Z3), (0.08, *Z3), (peak, p, r, y, "o"), (0.6, -0.2 * p, -0.2 * r, -0.2 * y), (L, *Z3))

    def late(p, y):
        return T((0, *Z3), (0.14, *Z3), (0.45, p, 0, y, "o"), (0.75, p * 0.3, 0, y * 0.4), (L, *Z3))
    struck_arm = {"Left": "L_UpperArm", "Right": "R_UpperArm"}.get(side)
    tracks = {
        "Hips": flinch(sp * 0.3, sy * 0.3),
        "Spine1": flinch(sp * 0.5, sy * 0.4),
        "Spine2": flinch(sp * 0.7, sy * 0.5),
        "Chest": flinch(sp * 0.6, sy * 0.4),
        "Neck": late(hp * 0.4, hy * 0.4),
        "Head": late(hp * 0.6, hy * 0.6),
        "L_Clavicle": flinch(0, 0, ls),
        "R_Clavicle": flinch(0, 0, rs),
        "L_Forearm": flinch(-4.0 if side in ("Front", "Left") else -1.5, 0),
        "R_Forearm": flinch(-4.0 if side in ("Front", "Right") else -1.5, 0),
        "Column": T((0, *Z3), (0.2, *Z3), (0.5, 3, 0, 0, "o"), (0.8, -1, 0, 0), (L, *Z3)),
    }
    if struck_arm:  # the struck arm swings back from the shoulder, its forearm trailing
        tracks[struck_arm] = flinch(5.0, 0)
    return {"length": L, "loop": False, "priority": "Action2", "contacts": [], "plant": planted_rest(), "carry": CARRY_DEFAULT + 4,
            "root": root_track([(0, 0, 0, c), (0.08, 0, 0, c), (0.32, 0, 0, c - 0.018, "o"), (0.6, 0, 0, c + 0.004), (L, 0, 0, c)], L),
            "tracks": tracks}


def guard_hands():
    # fists up before his face, the long right forearm across the front (inside both arms' reach)
    return (0.12, -0.62, 0.42), (-0.20, -0.58, 0.28)


def guard_tracks(L, curl=1.0):
    breath = lambda a: loop_track(L, [(0.0, a * curl, 0, 0), (0.5, a * curl + 0.8, 0, 0)])
    return {"Hips": loop_track(L, [(0.0, 4, 0, 0), (0.5, 4.5, 0, 0)]), "Spine1": breath(5), "Spine2": breath(6), "Chest": breath(4),
            "Neck": loop_track(L, [(0.0, 8, 0, 0), (0.5, 9, 0, 0)]), "Head": loop_track(L, [(0.0, 10, 0, -3), (0.5, 11, 0, 3)]),
            "L_Fingers": loop_track(L, [(0.0, 40, 0, 0), (0.5, 40, 0, 0)]), "R_Fingers": loop_track(L, [(0.0, 40, 0, 0), (0.5, 40, 0, 0)])}


def guard_loop_spec():
    # His guard (Blocking): he hunches behind both fists raised before his face, the knees give a little more and the head
    # ducks; a slow breath moves the fists. A colossus does not dance in guard: the feet stay where they stood.
    L, c = 3.0, -STANCE_CROUCH - 0.05
    gl, gr = guard_hands()
    hand = lambda g, a: T((0, *g), (L * 0.5, g[0], g[1] + a, g[2] + a), (L, *g))
    return {"length": L, "loop": True, "priority": "Action", "contacts": [], "plant": planted_rest(),
            "root": lambda t: np.array([0.0, 0.0, c - 0.006 * (0.5 - 0.5 * math.cos(2 * math.pi * t / L))]),
            "hands": {"L": hand(gl, 0.008), "R": hand(gr, 0.01)}, "tracks": guard_tracks(L)}


def guard_hit_spec():
    # A blow on his guard (Blockstun or Deflecting): the fists are driven back toward his face, the chest rocks back and
    # the knees take it (late, as he reacts late), then he settles into the guard again by 0.7.
    L, c = 0.7, -STANCE_CROUCH - 0.05
    gl, gr = guard_hands()
    hit = lambda g: T((0, *g), (0.05, *g), (0.18, g[0], g[1] + 0.06, g[2] + 0.02, "o"), (0.4, g[0], g[1] - 0.01, g[2]), (L, *g))
    tr = guard_tracks(L)
    jolt = lambda base, d: T((0, base, 0, 0), (0.05, base, 0, 0), (0.18, base + d, 0, 0, "o"), (0.4, base - 0.25 * d, 0, 0), (L, base, 0, 0))
    tr.update({"Spine1": jolt(5, -3), "Spine2": jolt(6, -4), "Chest": jolt(4, -3), "Neck": jolt(8, -3), "Head": jolt(10, -5)})
    return {"length": L, "loop": False, "priority": "Action2", "contacts": [], "plant": planted_rest(),
            "root": root_track([(0, 0, 0, c), (0.05, 0, 0, c), (0.2, 0, 0, c - 0.025, "o"), (0.45, 0, 0, c + 0.004), (L, 0, 0, c)], L),
            "hands": {"L": hit(gl), "R": hit(gr)}, "tracks": tr}


def deathblow_spec():
    # The deathblow (DeathblowVictim, 1.6 s on the server; it lands while he kneels in PostureBreak's hold, from the
    # front): the blow throws his head and chest up (0.15), then he slumps lower than the break, the propping fist
    # buckling, and hangs there (0.6-1.6). If he lives he hauls himself up by 2.4; if not, Death takes over.
    L, c = 2.4, -STANCE_CROUCH
    r, l = hand_rest("R"), hand_rest("L")
    prop = (-0.46, -0.42, HAND_PLANT)
    lk = (l[0] - 0.02, l[1] - 0.12, l[2] - 0.26)
    heel = T((0, 34, 0, 0), (1.6, 34, 0, 0), (2.4, *Z3))
    knee = lambda d0, d1, d2: T((0, d0, 0, 0), (0.15, d1, 0, 0, "o"), (0.6, d2, 0, 0), (1.6, d2, 0, 0), (2.4, *Z3))
    return {"length": L, "loop": False, "priority": "Action4", "contacts": [], "limits": {"L_Thigh": 95, "R_Thigh": 95},
            "feet": {"L": (stance_track("L", [(0, 0, 0, 0)]), heel), "R": (stance_track("R", [(0, 0, 0, 0)]), heel)},
            "root": root_track([(0, 0, -0.03, c - 0.26), (0.15, 0, 0.0, c - 0.24, "o"), (0.6, 0, -0.035, c - 0.30), (1.6, 0, -0.035, c - 0.30),
                                (2.4, 0, 0, c)], L),
            "hands": {"R": T((0, *prop), (0.15, prop[0], prop[1] + 0.02, prop[2] + 0.02, "o"), (0.6, prop[0], prop[1] - 0.02, prop[2]),
                             (1.6, prop[0], prop[1] - 0.02, prop[2]), (2.4, *r)),
                      "L": T((0, *lk), (0.15, lk[0], lk[1] + 0.06, lk[2] + 0.06, "o"), (0.6, lk[0], lk[1] - 0.02, lk[2] - 0.04), (1.6, lk[0], lk[1] - 0.02, lk[2] - 0.04), (2.4, *l))},
            "tracks": {
                "Hips": knee(13, 8, 16), "Spine1": knee(10, 4, 14), "Spine2": knee(10, 3, 14), "Chest": T((0, 6, 0, -3), (0.15, 0, 0, 0, "o"), (0.6, 9, 0, -2), (1.6, 9, 0, -2), (2.4, *Z3)),
                "Neck": knee(12, 2, 18), "Head": T((0, 16, 0, 0), (0.15, 0, 0, 2, "o"), (0.6, 24, 0, -3), (1.1, 23, 0, 3), (1.6, 24, 0, 0), (2.4, *Z3)),
                "R_Fingers": T((0, 40, 0, 0), (1.8, 40, 0, 0), (2.4, *Z3)),
                "Column": T((0, 5, 0, 0), (0.2, -4, 0, 0, "o"), (0.7, 7, 0, 0), (2.4, *Z3)),
            }}


TUCK = 62.0  # heel-up pitch of a kneeling foot: the toes stay flat on the ground, the heel stands over them


def posture_break_spec():
    # The stance break (PostureBreak; BossTactics holds AsuraKneeling 2.5 s or more): his legs buckle, he drops into a
    # crouch on the balls of his feet with his long right fist planted on the ground to hold himself, head low (the
    # deathblow reads from the front), and labours back up from 2.6.
    L, c = 3.4, -STANCE_CROUCH
    r, l = hand_rest("R"), hand_rest("L")
    prop = (-0.46, -0.42, HAND_PLANT)
    heel = T((0, *Z3), (0.2, 0, 0, 0), (0.55, 34, 0, 0, "i"), (2.6, 34, 0, 0), (3.4, *Z3))
    return {"length": L, "loop": False, "priority": "Action3", "contacts": [], "limits": {"L_Thigh": 95, "R_Thigh": 95},
            "feet": {"L": (stance_track("L", [(0, 0, 0, 0)]), heel), "R": (stance_track("R", [(0, 0, 0, 0)]), heel)},
            "root": root_track([(0, 0, 0, c), (0.15, 0, 0.02, c + 0.01), (0.55, 0, -0.03, c - 0.27, "i"), (0.7, 0, -0.03, c - 0.25, "o"),
                                (1.6, 0, -0.03, c - 0.265), (2.6, 0, -0.03, c - 0.26), (3.4, 0, 0, c)], L),
            "hands": {"R": T((0, *r), (0.15, r[0], r[1] + 0.05, r[2] + 0.05), (0.55, *prop, "i"), (2.6, *prop), (3.4, *r)),
                      "L": T((0, *l), (0.15, l[0], l[1] + 0.02, l[2] + 0.04), (0.55, l[0] - 0.02, l[1] - 0.12, l[2] - 0.26, "i"), (2.6, l[0] - 0.02, l[1] - 0.12, l[2] - 0.26), (3.4, *l))},
            "tracks": {
                "Hips": T((0, *Z3), (0.15, -4, 0, 0), (0.55, 14, 0, 3, "i"), (2.6, 13, 0, 3), (3.4, *Z3)),
                "Spine1": T((0, *Z3), (0.15, -3, 0, 0), (0.55, 10, 0, 0, "i"), (1.5, 11, 0, 0), (2.6, 10, 0, 0), (3.4, *Z3)),
                "Spine2": T((0, *Z3), (0.15, -3, 0, 0), (0.55, 10, 0, 0, "i"), (1.5, 11, 0, 0), (2.6, 10, 0, 0), (3.4, *Z3)),
                "Chest": T((0, *Z3), (0.55, 6, 0, -3, "i"), (2.6, 6, 0, -3), (3.4, *Z3)),
                "Neck": T((0, *Z3), (0.15, -6, 0, 0), (0.55, 12, 0, 0, "i"), (2.6, 12, 0, 0), (3.4, *Z3)),
                "Head": T((0, *Z3), (0.15, -10, 0, 0), (0.6, 18, 0, 0, "i"), (1.2, 16, 0, 4), (2.0, 17, 0, -3), (2.6, 16, 0, 0), (3.4, *Z3)),
                "R_Fingers": T((0, *Z3), (0.5, 40, 0, 0), (2.7, 40, 0, 0), (3.4, *Z3)),
                "Column": T((0, *Z3), (0.6, 8, 0, 0, "o"), (0.9, 5, 0, 0), (3.4, *Z3)),
            }}


def death_spec():
    # KO, "he returns to his slumber": the blow rocks him back (0-0.35), his knees give and he sinks onto the balls of
    # his feet (0.35-1.2), keeps sinking until he kneels on tucked toes with his knees at the ground and his arms
    # hanging to it (1.2-2.0), and his head falls last (2.0-2.3); he is still for the dissolve
    # (BossAnimationRules.DeathFadeAt 2.6). The feet never leave their spots.
    L, c = 2.6, -STANCE_CROUCH
    drop = DEATH_DROP
    r, l = hand_rest("R"), hand_rest("L")
    heel = T((0, *Z3), (0.35, 0, 0, 0), (1.2, 30, 0, 0), (2.0, TUCK, 0, 0, "io"), (2.6, TUCK, 0, 0))
    return {"length": L, "loop": False, "priority": "Action3", "contacts": [], "body_floor": 0.2,
            "limits": {"L_Foot": 88, "R_Foot": 88, "L_Toes": TUCK + 4, "R_Toes": TUCK + 4, "L_Thigh": 95, "R_Thigh": 95,
                       "L_Shin": 150, "R_Shin": 150, "L_Forearm": 120, "R_Forearm": 120},
            "feet": {"L": (stance_track("L", [(0, 0, 0, 0)]), heel), "R": (stance_track("R", [(0, 0, 0, 0)]), heel)},
            "knee_twist": {"L": T((0, *Z3), (0.35, 0, 0, 0), (2.0, KNEEL_TWIST, 0, 0)), "R": T((0, *Z3), (0.35, 0, 0, 0), (2.0, -KNEEL_TWIST, 0, 0))},
            "root": root_track([(0, 0, 0, c), (0.35, 0, 0.04, c + 0.01), (1.2, 0, DEATH_FWD * 0.3, c - drop * 0.45), (2.0, 0, DEATH_FWD, c - drop, "io"),
                                (2.15, 0, DEATH_FWD, c - drop + 0.01, "o"), (2.6, 0, DEATH_FWD, c - drop)], L),
            "hands": {"R": T((0, *r), (0.35, r[0] - 0.04, r[1] + 0.06, r[2] + 0.06), (1.2, r[0], r[1] - 0.02, r[2] - DEATH_SAG), (2.0, -0.42, -1.05, HAND_PLANT + DEATH_LIFT, "io"), (2.6, -0.42, -1.05, HAND_PLANT + DEATH_LIFT)),
                      "L": T((0, *l), (0.35, l[0] + 0.03, l[1] + 0.08, l[2] + 0.10), (1.2, l[0], l[1] - 0.02, l[2] - DEATH_SAG), (2.0, 0.48, -1.05, HAND_PLANT + DEATH_LIFT, "io"), (2.6, 0.48, -1.05, HAND_PLANT + DEATH_LIFT))},
            "tracks": {
                "Hips": T((0, *Z3), (0.35, -6, 0, 0), (1.2, 6, 0, 0), (2.0, 16, 0, 0, "io"), (2.6, 16, 0, 0)),
                "Spine1": T((0, *Z3), (0.35, -5, 0, 0), (1.2, 6, 0, 0), (2.0, 12, 0, 0, "io"), (2.6, 12, 0, 0)),
                "Spine2": T((0, *Z3), (0.35, -5, 0, 0), (1.2, 6, 0, 0), (2.0, 12, 0, 0, "io"), (2.6, 12, 0, 0)),
                "Spine3": T((0, *Z3), (1.2, 4, 0, 0), (2.0, 8, 0, 0, "io"), (2.6, 8, 0, 0)),
                "Chest": T((0, *Z3), (0.35, -4, 0, 0), (2.0, 6, 0, 2, "io"), (2.6, 6, 0, 2)),
                "Neck": T((0, *Z3), (0.35, -12, 0, 0), (1.2, 4, 0, 0), (2.0, 8, 0, 0), (2.3, 22, 0, 4, "i"), (2.6, 22, 0, 4)),
                "Head": T((0, *Z3), (0.35, -16, 0, 0), (1.2, 6, 0, 0), (2.0, 10, 0, 3), (2.3, 28, 0, 8, "i"), (2.42, 26, 0, 8, "o"), (2.6, 26, 0, 8)),
                "L_Fingers": T((0, *Z3), (0.35, -15, 0, 0), (1.6, 15, 0, 0), (2.6, 15, 0, 0)),
                "R_Fingers": T((0, *Z3), (0.35, -15, 0, 0), (1.6, 15, 0, 0), (2.6, 15, 0, 0)),
                "Antler": T((0, *Z3), (2.6, *Z3)),
                "Column": T((0, *Z3), (0.35, -5, 0, 0), (2.05, 6, 0, 0, "o"), (2.6, 4, 0, 0)),
            }}


DEATH_DROP = 0.38
DEATH_FWD = -0.42
KNEEL_TWIST = 22.0  # degrees the knees turn in about the hip-to-ankle line, so they kneel forward, not splay out


# Clips whose arm swing, lean or shoulder drop takes a fist lower than the idle's carry it (degrees of elbow flex; the
# smallest that leaves the knuckles 0.02 clear, matched in pairs so a strafe or turn either way looks the same).
CARRY = {"WalkForward": 42.0, "WalkBackward": 34.0, "RunForward": 54.0, "StrafeLeft": 38.0, "StrafeRight": 38.0,
         "TurnLeft": 34.0, "TurnRight": 34.0, "WorldTremor": 26.0}


def footfalls(g):
    """Each foot's touch-down in a looping gait, as (time, "Footfall", side) markers: the client's cue for a heavy step
    sound, dust and a small camera shake (creator 10 Dec)."""
    L = g["length"]
    # a marker at time 0 may not fire on a loop's wrap, so a touch-down at 0 is marked one frame later
    return sorted((max(round(((-g["phase"][s]) % 1.0) * L, 6), round(1 / FPS, 6)), "Footfall", s) for s in ("L", "R"))


def monotone(xs, ys):
    """A smooth increasing map through (xs, ys) (Fritsch-Carlson monotone cubic), extended linearly past the ends."""
    xs, ys = np.array(xs, float), np.array(ys, float)
    d = np.diff(ys) / np.diff(xs)
    m = np.concatenate([[d[0]], (d[:-1] + d[1:]) / 2, [d[-1]]])
    for i in range(len(d)):
        if d[i] == 0:
            m[i] = m[i + 1] = 0.0
        else:
            a, b = m[i] / d[i], m[i + 1] / d[i]
            if a * a + b * b > 9:
                k = 3 / math.sqrt(a * a + b * b)
                m[i], m[i + 1] = k * a * d[i], k * b * d[i]

    def f(x):
        if x <= xs[0]:
            return float(ys[0] + m[0] * (x - xs[0]))
        if x >= xs[-1]:
            return float(ys[-1] + m[-1] * (x - xs[-1]))
        i = int(np.searchsorted(xs, x) - 1)
        h = xs[i + 1] - xs[i]
        u = (x - xs[i]) / h
        h00, h10, h01, h11 = 2 * u ** 3 - 3 * u ** 2 + 1, u ** 3 - 2 * u ** 2 + u, -2 * u ** 3 + 3 * u ** 2, u ** 3 - u ** 2
        return float(h00 * ys[i] + h10 * h * m[i] + h01 * ys[i + 1] + h11 * h * m[i + 1])
    return f


# Mass pass on the attacks (creator 10 Dec: slow, heavy, nothing snaps). Each attack keeps its poses and is retimed:
# old clip times -> new, the windup and its held read stretched, the blow itself near its old speed, the recovery
# slowed. Contacts move with it, so Combat's windups move too (BossAnimationRules.Contacts, Attacks.Titan).
RETIME = {
    "Strike": ([0, 0.62, 0.72, 0.9, 1.3, 2.0], [0, 1.05, 1.27, 1.47, 2.05, 3.0]),
    "WorldTremor": ([0, 1.15, 1.3, 1.5, 1.85, 2.4, 2.48, 2.65, 3.7], [0, 1.7, 1.95, 2.15, 2.75, 3.4, 3.55, 3.75, 5.1]),
    "CryptHand": ([0, 1.25, 1.6, 2.4, 3.2], [0, 1.85, 2.25, 3.25, 4.3]),
    "MagmaWake": ([0, 1.55, 1.72, 2.0, 2.9, 3.8], [0, 2.1, 2.35, 2.65, 3.75, 5.0]),
}


def retime(spec, old, new):
    assert abs(old[-1] - spec["length"]) < 1e-9, "a RETIME row must end at the clip's authored length"
    back = monotone(new, old)  # the warp runs new time -> old clip time
    spec = dict(spec, length=new[-1], warp=back)
    fwd = monotone(old, new)
    spec["contacts"] = [round(fwd(c), 4) for c in spec["contacts"]]
    if "airborne" in spec:
        spec["airborne"] = tuple(round(fwd(c), 4) for c in spec["airborne"])
    return spec


def clip_specs():
    specs = {
        "Idle": idle_spec(),
        "WalkForward": walk_spec(WALK, 1.3, 16.0, 3.0),
        "RunForward": walk_spec(RUN, 1.7, 24.0, 9.0, abduct=14.0),
        "WalkBackward": walk_spec(BACK, 1.0, 9.0, -3.0),
        "StrafeLeft": strafe_spec(1),
        "StrafeRight": strafe_spec(-1),
        "TurnLeft": turn_spec(1),
        "TurnRight": turn_spec(-1),
        "Strike": strike_spec(),
        "WorldTremor": world_tremor_spec(),
        "CryptHand": crypt_hand_spec(),
        "MagmaWake": magma_wake_spec(),
        "SlabSweep": slab_sweep_spec(),
        "CairnMaul": cairn_maul_spec(),
        "HeaveStone": heave_stone_spec(),
        "PostureBreak": posture_break_spec(),
        "Death": death_spec(),
        "HitLightFront": hit_spec("Front"),
        "HitLightBack": hit_spec("Back"),
        "HitLightLeft": hit_spec("Left"),
        "HitLightRight": hit_spec("Right"),
        "GuardLoop": guard_loop_spec(),
        "GuardHit": guard_hit_spec(),
        "DeathblowVictim": deathblow_spec(),
    }
    for name, (old, new) in RETIME.items():
        specs[name] = retime(specs[name], old, new)
    specs["RunForward"]["limits"] = {"R_Foot": 66}  # his long right leg rolls the heel high off a heavy plant
    for name, spec in specs.items():
        spec.setdefault("carry", CARRY.get(name, CARRY_DEFAULT))
        if "gait" in spec:
            spec.setdefault("markers", footfalls(spec["gait"]))
    return specs


# ------------------------------------------------------------------------------------------------ bake
# Fist carry (9 Dec 2026). His fists hang almost to the floor: at rest the finger joint is 0.16 above GROUND, and the
# skinned knuckles reach 0.20 to 0.245 below that joint (measured against the skinned mesh in every clip by
# titan_review.py's floor gate, work/titan_anim/review/floor.json). Every clip so carries the fists: the elbow flexes
# `carry` degrees and the wrist curls CARRY_WRIST of that, both about the joint's own flex axis (rotation only, joint
# chain). Clips whose sway or lean drops a shoulder carry more. A side a clip drives by hand IK keeps its solve.
FIST_DEPTH = 0.245  # how far the skinned knuckles reach below the finger joint (worst clip)
CARRY_WRIST = 0.5
CARRY_DEFAULT = 22.0


def carry_fists(own, spec):
    carry = spec.get("carry", CARRY_DEFAULT)
    if not carry:
        return
    for side in ("L", "R"):
        if side not in spec.get("hands", {}):  # the IK solve sets an IK side's elbow; its wrist still curls
            own[side + "_Forearm"] = own[side + "_Forearm"] @ rot(0, -carry)
        own[side + "_Hand"] = own[side + "_Hand"] @ rot(0, -carry * CARRY_WRIST)


def frame_pose(spec, t, lagged=True):
    """Every bone's own turn and Root's offset at time t, legs and hands solved."""
    R = rig()
    if "warp" in spec:  # a retimed clip samples its authored poses at the warped time
        t = spec["warp"](t)
        spec = dict(spec, length=spec["warp"](spec["length"]))
        spec.pop("warp")
    L, loop = spec["length"], spec["loop"]
    own = {}
    for b in R["order"]:
        tr = spec["tracks"].get(b)
        lag = LAG.get(b, 0.0) if lagged else 0.0
        tt = (t - lag) if loop else max(t - lag, 0.0)
        own[b] = turn(sample(tr, tt, L, loop)) if tr else np.eye(3)
    carry_fists(own, spec)
    if "root_turn" in spec:
        own["Root"] = turn(sample(spec["root_turn"], t, L, loop))
    d = spec["root"](t) if "root" in spec else np.zeros(3)
    shorts, planted = {}, {}
    feet = gait_feet(t, spec["gait"]) if "gait" in spec else None
    for side in ("L", "R"):
        if feet:
            ball, yaw, pitch, down = feet[side]
        elif side in spec.get("feet", {}):
            btr, ptr = spec["feet"][side]
            ball, yaw, pitch = sample(btr, t, L, loop), 0.0, float(sample(ptr, t, L, loop)[0])
            near = sample(btr, min(t + 1 / 60, L), L, loop) - sample(btr, max(t - 1 / 60, 0), L, loop)
            down = float(np.linalg.norm(near)) < 1e-5
        elif "plant" in spec and t < spec.get("release_feet", 1e9):
            ball, yaw, pitch = spec["plant"][side]
            down = True
        else:
            continue
        kt = spec.get("knee_twist", {}).get(side)
        shorts[side] = plant(own, d, side, np.array(ball, float), yaw, pitch, float(sample(kt, t, L, loop)[0]) if kt else 0.0)
        planted[side] = (np.array(ball, float), down, pitch)
    for side, track in spec.get("hands", {}).items():
        upper, mid, end = ARMS[side]
        shorts["hand_" + side] = two_bone(own, d, upper, mid, end, sample(track, t, L, loop))
    return own, d, shorts, planted


def bake(spec):
    L, loop = spec["length"], spec["loop"]
    n = int(round(L * FPS)) + 1
    times = [min(i / FPS, L) for i in range(n)]
    for c in list(spec["contacts"]) + [m[0] for m in spec.get("markers", [])]:
        if all(abs(c - x) > 1e-6 for x in times):
            times.append(c)
    times.sort()
    frames = []
    for t in times:
        own, d, shorts, planted = frame_pose(spec, t)
        world, pos = fk(own, d)
        R = rig()
        basis = {}
        for b in R["order"]:
            p = R["parent"][b]
            r0 = (world[p] if p else np.eye(3)) @ R["rel"][b]
            basis[b] = r0.T @ own[b] @ r0
        loc = R["wrest"]["Root"].T @ d  # Root's offset in its own rest frame (a pose bone's location)
        frames.append({"t": round(t, 6), "basis": basis, "world": world, "pos": pos, "loc": loc, "shorts": shorts,
                       "planted": planted})
    return frames


# ------------------------------------------------------------------------------------------------ checks
LIMIT = {"Hips": 22, "Spine1": 25, "Spine2": 25, "Spine3": 25, "Chest": 25, "Neck": 30, "Head": 35, "Column": 15,
         "Antler": 1, "L_Clavicle": 20, "R_Clavicle": 20, "L_UpperArm": 130, "R_UpperArm": 130, "L_Forearm": 110,
         "R_Forearm": 110, "L_Hand": 45, "R_Hand": 45, "L_Fingers": 50, "R_Fingers": 50, "L_Thigh": 75, "R_Thigh": 75,
         "L_Shin": 110, "R_Shin": 110, "L_Foot": 60, "R_Foot": 60, "L_Toes": 40, "R_Toes": 40, "Root": 70}


def check(name, spec, frames):
    R = rig()
    problems, stats = [], {}
    for b in R["order"]:
        peak = max(angle_of(f["basis"][b]) for f in frames)
        stats[b] = round(peak, 1)
        lim = spec.get("limits", {}).get(b, LIMIT.get(b, 45))
        if peak > lim:
            problems.append("%s peaks %.1f deg (limit %d)" % (b, peak, lim))
    # A leg must land its foot exactly; an arm that ends straight a hair short of its target is still a whole arm
    # (nothing stretches), so hands get HAND_SLACK.
    reach, worst = 0.0, None
    for f in frames:
        for k, v in f["shorts"].items():
            if v / (HAND_SLACK if k.startswith("hand_") else 0.002) > reach / (HAND_SLACK if (worst or "").startswith("hand_") else 0.002):
                reach, worst = v, "%s@%.2f" % (k, f["t"])
    stats["short_of_reach"] = [round(reach, 4), worst]
    if reach > (HAND_SLACK if (worst or "").startswith("hand_") else 0.002):
        problems.append("%s fell %.3f short of its target" % (worst, reach))
    # planted feet: the ball holds its ground point (the ground itself moves under a gait), and nothing sinks
    slip = sink = 0.0
    for f in frames:
        for side, (ball, down, pitch) in f["planted"].items():
            got = f["pos"][LEGS[side][3]]
            if down:
                slip = max(slip, float(np.linalg.norm(got - ball)))
            sink = max(sink, float(rest_ball(side)[2] - got[2]))
    stats["planted_slip"] = round(slip, 5)
    stats["ball_sink"] = round(sink, 5)
    if slip > SLIP_MAX:
        problems.append("a planted foot slips %.4f" % slip)
    if sink > SINK_MAX:
        problems.append("a ball sinks %.4f below the ground" % sink)
    # hands and the body stay above the ground; the skinned knuckles reach FIST_DEPTH below the finger joint
    low = min(min(f["pos"][b][2] for b in ("L_Fingers", "R_Fingers", "L_Hand", "R_Hand")) for f in frames)
    stats["lowest_fist"] = round(low - FIST_DEPTH - GROUND, 3)
    if low - FIST_DEPTH < GROUND - 0.01:
        problems.append("a fist goes %.3f into the ground" % (GROUND - (low - FIST_DEPTH)))
    body = min(min(f["pos"][b][2] for b in ("Hips", "Spine2", "Chest", "Head")) for f in frames)
    stats["lowest_body"] = round(body - GROUND, 3)
    knee = min(min(f["pos"][b][2] for b in ("L_Shin", "R_Shin")) for f in frames)
    stats["lowest_knee"] = round(knee - GROUND, 3)
    if knee < GROUND + 0.06:
        problems.append("a knee goes to %.3f above the ground" % (knee - GROUND))
    if body < GROUND + spec.get("body_floor", 0.08):
        problems.append("the body sinks to %.3f above the ground" % (body - GROUND))
    if spec["loop"]:
        a, z = frames[0], frames[-1]
        seam = max(angle_of(a["basis"][b].T @ z["basis"][b]) for b in R["order"])
        seam_d = float(np.linalg.norm(a["loc"] - z["loc"]))
        stats["seam_deg"], stats["seam_root"] = round(seam, 4), round(seam_d, 5)
        if seam > 0.05 or seam_d > 1e-4:
            problems.append("loop seam %.3f deg, %.5f root" % (seam, seam_d))
    # pops: a hand or head path that kinks sharply between frames
    for b in ("L_Hand", "R_Hand", "Head", "L_Foot", "R_Foot"):
        worst, at = 0.0, None
        for i in range(1, len(frames) - 1):
            a, c, d = frames[i - 1]["pos"][b], frames[i]["pos"][b], frames[i + 1]["pos"][b]
            jerk = np.linalg.norm(a - 2 * c + d)
            speed = max(np.linalg.norm(c - a), np.linalg.norm(d - c))
            if any(abs(frames[i]["t"] - c) < 1.6 / FPS for c in spec["contacts"]):
                continue  # a contact is meant to stop dead
            if jerk > 0.9 * speed and jerk > 0.006 and jerk > worst:
                worst, at = float(jerk), frames[i]["t"]
        stats["pop_" + b] = [round(worst, 4), at]
    return stats, problems


def write(name, spec, frames, out):
    out.mkdir(parents=True, exist_ok=True)
    moving = [b for b in frames[0]["basis"] if any(angle_of(f["basis"][b]) > 1e-4 for f in frames)]
    moves_root = any(np.linalg.norm(f["loc"]) > 1e-6 for f in frames)
    if moves_root and "Root" not in moving:
        moving.insert(0, "Root")
    data = {"name": name, "length": spec["length"], "loop": spec["loop"], "priority": spec["priority"],
            "contacts": spec["contacts"], "markers": [{"t": m[0], "name": m[1], "value": m[2]} for m in spec.get("markers", [])], "fps": FPS, "bones": moving, "studs_per_unit": STUDS_PER_UNIT,
            "rate": round(float(np.linalg.norm(ground_vel(spec["gait"]))) * STUDS_PER_UNIT, 4) if "gait" in spec else None,
            "turn_rate": spec["gait"].get("yaw_rate") if "gait" in spec else None,
            "frames": [{"t": f["t"], "q": {b: [round(float(x), 6) for x in quat(f["basis"][b])] for b in moving},
                        "loc": [round(float(x), 6) for x in f["loc"]]} for f in frames]}
    (out / (name + ".json")).write_text(json.dumps(data))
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
        spec = specs[name]
        frames = bake(spec)
        stats, problems = check(name, spec, frames)
        moving = write(name, spec, frames, OUT)
        bad += bool(problems)
        top = sorted(((v, k) for k, v in stats.items() if isinstance(v, float) and k in rig()["order"]), reverse=True)[:4]
        extra = {k: v for k, v in stats.items() if k not in rig()["order"]}
        print("%s %-13s %4.2fs %2d bones  peak %s  %s  %s" % ("FIX" if problems else "OK ", name, spec["length"], moving,
              ", ".join("%s %.0f" % (k, v) for v, k in top), json.dumps(extra), "; ".join(problems)))
    raise SystemExit(1 if bad else 0)


if __name__ == "__main__":
    main()
