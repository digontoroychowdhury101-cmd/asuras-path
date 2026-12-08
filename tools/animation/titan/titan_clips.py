"""The Slumbering Titan's authored clips, keyed on his skin bones (pure Python and numpy; no Blender).

    python tools/animation/titan/titan_clips.py bake                      # every clip -> work/titan_anim/bake/<Clip>.json
    python tools/animation/titan/titan_clips.py bake --clips WalkForward  # one clip

Why: until 8 Dec 2026 his body only had BossBones' procedural stand-in, which rests while an attack flag is set. The
creator saw a statue carried across the field ("a hunk of mass that glides") and asked for real animation on every body
part, as Shen has. This file is that set: Idle, WalkForward, RunForward, TurnLeft, TurnRight, WorldTremor, CryptHand,
MagmaWake, PostureBreak (the stance-break kneel) and Death.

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
- timing: contacts match BossAttackCatalog (WorldTremor 1.5 then 1.15 later, CryptHand 1.6, MagmaWake 2.0);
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


def gait_upper(L, k, side_first="L", arm=14.0):
    """The upper body over one stride: the pelvis yaws its leading hip forward and rolls onto the stance side, the
    chest counters, the arms swing with their own leg (a pace: his left fist hangs ahead of his left knee, so an
    opposite swing would drive the knee through it; tools/blender/boss_import/phase_check.py), the head stays level.
    k scales the whole sway (the run swings harder)."""
    yaw, roll = 7 * k, 3.5 * k

    def cyc(fn):
        return loop_track(L, [(p, *fn(p)) for p in (0.0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875)])

    c = lambda p: math.cos(2 * math.pi * p)
    s2 = lambda p: math.sin(4 * math.pi * p)
    return {
        "Hips": cyc(lambda p: (1.5 * k * s2(p + 0.1), roll * math.sin(2 * math.pi * p), -yaw * c(p))),
        "Spine1": cyc(lambda p: (1.0 * k * s2(p + 0.15), -roll * 0.4 * math.sin(2 * math.pi * p), yaw * 0.45 * c(p))),
        "Spine2": cyc(lambda p: (1.2 * k * s2(p + 0.2), -roll * 0.3 * math.sin(2 * math.pi * p), yaw * 0.35 * c(p))),
        "Chest": cyc(lambda p: (0.8 * k * s2(p + 0.25), -roll * 0.3 * math.sin(2 * math.pi * p), yaw * 0.3 * c(p))),
        "Neck": cyc(lambda p: (-1.5 * k * s2(p + 0.2), 0, -yaw * 0.3 * c(p))),
        "Head": cyc(lambda p: (-1.8 * k * s2(p + 0.25), roll * 0.3 * math.sin(2 * math.pi * p), -yaw * 0.25 * c(p))),
        "L_Clavicle": cyc(lambda p: (0, 0, -2 * k * c(p))),
        "R_Clavicle": cyc(lambda p: (0, 0, -2 * k * c(p))),
        "L_UpperArm": cyc(lambda p: (-arm * c(p), 0, 0)),
        "R_UpperArm": cyc(lambda p: (arm * c(p), 0, 0)),
        "L_Forearm": cyc(lambda p: (-arm * 0.45 * c(p) - 4 * k, 0, 0)),
        "R_Forearm": cyc(lambda p: (arm * 0.45 * c(p) - 4 * k, 0, 0)),
        "Column": cyc(lambda p: (1.5 * k * s2(p + 0.35), 0, 0)),
    }


WALK = {"length": 1.3, "duty": 0.62, "speed": 0.53, "lift": 0.085, "heel": 18.0, "roll": 0.18, "toe_up": 8.0,
        "phase": {"L": 0.0, "R": 0.5}, "crouch": 0.055, "dip": 0.022, "dip_at": 0.08, "dip_w": 0.07,
        "shift": STANCE}
RUN = {"length": 0.92, "duty": 0.54, "speed": 0.94, "lift": 0.12, "heel": 24.0, "roll": 0.2, "toe_up": 10.0,
       "phase": {"L": 0.0, "R": 0.5}, "crouch": 0.10, "dip": 0.035, "dip_at": 0.07, "dip_w": 0.07,
       "shift": STANCE}
BACK = dict(WALK, length=1.4, vel=(0.0, -0.40), lift=0.07, heel=10.0, toe_up=4.0)  # he backs off, heavier
STRAFE_SPEED = 0.38
STRAFE = dict(WALK, length=1.3, duty=0.64, lift=0.07, heel=8.0, toe_up=3.0, crouch=0.06, phase={"L": 0.0, "R": 0.5})
TURN_RATE = 75.0  # degrees a second at playback 1 (BossRigs.TurnRates.SlumberingTitan)
TURN = {"length": 1.1, "duty": 0.56, "yaw_rate": TURN_RATE, "lift": 0.07, "heel": 8.0, "roll": 0.15, "toe_up": 4.0,
        "phase": {"L": 0.0, "R": 0.5}, "crouch": 0.04, "dip": 0.014, "dip_at": 0.08, "dip_w": 0.07,
        "shift": STANCE}


def strafe_spec(sign):
    # Side-steps (StrafeLeft sign +1: he travels to his left, +x). The lead foot reaches out, the trail foot follows,
    # and the feet never cross; he leans a little into the travel and looks where he is going.
    g = dict(STRAFE, vel=(-STRAFE_SPEED * sign, 0.0))
    L = g["length"]
    tracks = gait_upper(L, 0.5, arm=4.0)
    for b, f in (("Hips", 1.0), ("Spine2", 0.6), ("Chest", 0.4)):
        tracks[b] = [(t, (v[0], v[1] - 3 * f * sign, v[2]), e) for t, v, e in tracks[b]]
    for b, f in (("Neck", 0.5), ("Head", 0.8)):
        tracks[b] = [(t, (v[0], v[1], v[2] + 8 * f * sign), e) for t, v, e in tracks[b]]
    return {"length": L, "loop": True, "priority": "Movement", "contacts": [], "tracks": tracks, "gait": g,
            "root": lambda t: np.array([0.0, 0.0, contact_dip(t, g)])}


def walk_spec(g, k, arm, lean):
    tracks = gait_upper(g["length"], k, arm=arm)
    tracks["Spine1"] = [(t, (v[0] + lean * 0.4, v[1], v[2]), e) for t, v, e in tracks["Spine1"]]
    tracks["Spine2"] = [(t, (v[0] + lean * 0.4, v[1], v[2]), e) for t, v, e in tracks["Spine2"]]
    tracks["Head"] = [(t, (v[0] - lean * 0.6, v[1], v[2]), e) for t, v, e in tracks["Head"]]
    return {"length": g["length"], "loop": True, "priority": "Movement", "contacts": [], "tracks": tracks,
            "gait": g, "root": lambda t: np.array([0.0, 0.0, contact_dip(t, g)])}


def turn_spec(sign):
    g = dict(TURN, yaw_rate=TURN_RATE * sign)
    L = g["length"]
    tracks = gait_upper(L, 0.6, arm=6.0)
    lead = 6 * sign  # the chest and head lead into the turn: he looks where he is going
    for b, f in (("Spine2", 0.5), ("Chest", 0.6), ("Neck", 0.8), ("Head", 1.2)):
        tracks[b] = [(t, (v[0], v[1], v[2] + lead * f), e) for t, v, e in tracks[b]]
    return {"length": L, "loop": True, "priority": "Movement", "contacts": [], "tracks": tracks, "gait": g,
            "root": lambda t: np.array([0.0, 0.0, contact_dip(t, g)])}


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
                "Column": T((0, *Z3), (1.3, -3, 0, 0), (1.6, 8, 0, 0, "o"), (2.45, -3, 0, 0), (2.75, 8, 0, 0, "o"), (3.7, *Z3)),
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
CARRY = {"WalkForward": 32.0, "WalkBackward": 32.0, "RunForward": 44.0, "StrafeLeft": 34.0, "StrafeRight": 34.0,
         "TurnLeft": 26.0, "TurnRight": 26.0, "WorldTremor": 26.0}


def clip_specs():
    specs = {
        "Idle": idle_spec(),
        "WalkForward": walk_spec(WALK, 1.0, 13.0, 2.0),
        "RunForward": walk_spec(RUN, 1.5, 22.0, 9.0),
        "WalkBackward": walk_spec(BACK, 0.8, 8.0, -3.0),
        "StrafeLeft": strafe_spec(1),
        "StrafeRight": strafe_spec(-1),
        "TurnLeft": turn_spec(1),
        "TurnRight": turn_spec(-1),
        "Strike": strike_spec(),
        "WorldTremor": world_tremor_spec(),
        "CryptHand": crypt_hand_spec(),
        "MagmaWake": magma_wake_spec(),
        "PostureBreak": posture_break_spec(),
        "Death": death_spec(),
    }
    for name, spec in specs.items():
        spec.setdefault("carry", CARRY.get(name, CARRY_DEFAULT))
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
    for c in spec["contacts"]:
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
            "contacts": spec["contacts"], "fps": FPS, "bones": moving, "studs_per_unit": STUDS_PER_UNIT,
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
