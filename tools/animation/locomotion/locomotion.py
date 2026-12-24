"""The player's own legs: walk, run, sprint, stop, jump, fall and land, and the Jian's low carry over them.

    python tools/animation/locomotion/locomotion.py [clip ...]

Joint rotations only, on the shared R15 template rig (general_zhao/rig.py); only LowerTorso moves. Original motion:
the timing relations (arms trailing the legs by about a fifth of a cycle, a quiet head over a turning chest, the body
lowest just after a foot lands) come from the CC0 study in docs/animation/REFERENCE_MOTION_NOTES.md.

A cycle is in place. The left foot lands at phase 0 and the right at 0.5, and a planted toe travels back at exactly
SPEED, so the game (FighterAnimations, ActorPose stride) plays it at ground speed / SPEED and the foot holds the ground.
Speeds are CombatSettings.Movement: the run is WalkSpeed 22.4, the sprint SprintSpeed 33.6; the walk is what a raised
guard or a light stick push gives. SPEED and DUTY are mirrored in AnimationCatalog.Strides (test_player_strides checks).
Body clips are Idle priority: above Roblox's stock walk (Core) and under a weapon's arms-only carry (Movement).
"""
import json
import math
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE.parent / "general_zhao"), str(HERE.parent / "jian")]
import rig  # noqa: E402
import jianlib as J  # noqa: E402

OUT = J.ROOT / "assets/animations/locomotion"
CYCLES = {  # speed (studs/s), cycle (s), share of the cycle a foot is planted, where the foot lands ahead of the hips
    "Walk": dict(speed=9.0, length=32 / 60, duty=0.47, land=-0.90),
    "Run": dict(speed=22.4, length=25 / 60, duty=0.25, land=-0.78),
    "Sprint": dict(speed=33.6, length=23 / 60, duty=0.18, land=-0.78),
}
# The swing as joint turns, so the leg folds and reaches like a leg: (share of the swing, thigh forward of straight down,
# knee fold, foot pitch against the shin); its two ends are whatever the plant's own leg is doing there.
SWING = {
    "Walk": [(0.14, -8, 76, 8), (0.34, 23, 118, 20), (0.60, 59, 134, 20), (0.82, 68, 92, 2), (0.93, 60, 58, 2)],
    "Run": [(0.18, -20, 74, -28), (0.4, 19, 121, -20), (0.62, 67, 124, -6), (0.82, 59, 67, 2)],
    "Sprint": [(0.17, -22, 82, -32), (0.38, 20, 130, -22), (0.61, 78, 130, -6), (0.81, 68, 76, 2)],
}
TOE_OFF = {"Walk": -40, "Run": -56, "Sprint": -60}
TAU = 2 * math.pi


def spline(rows, x):
    """Cubic Hermite through rows of (x, values...), finite-difference slopes: smooth, unevenly spaced."""
    r = np.asarray(rows, float)
    i = int(np.clip(np.searchsorted(r[:, 0], x, side="right") - 1, 0, len(r) - 2))
    slope = lambda k: (r[min(k + 1, len(r) - 1), 1:] - r[max(k - 1, 0), 1:]) / (r[min(k + 1, len(r) - 1), 0] - r[max(k - 1, 0), 0])
    h = r[i + 1, 0] - r[i, 0]
    u = min(max((x - r[i, 0]) / h, 0), 1)
    return ((2 * u**3 - 3 * u**2 + 1) * r[i, 1:] + (u**3 - 2 * u**2 + u) * h * slope(i)
            + (3 * u**2 - 2 * u**3) * r[i + 1, 1:] + (u**3 - u**2) * h * slope(i + 1))


L1 = float(np.hypot(*(np.subtract(rig.JOINTS["LeftLowerLeg"][1], rig.JOINTS["LeftUpperLeg"][2]))[1:]))
L2 = float(np.hypot(*(np.subtract(rig.JOINTS["LeftFoot"][1], rig.JOINTS["LeftLowerLeg"][2]))[1:]))
ANKLE = np.array(rig.JOINTS["LeftFoot"][2])                # the ankle above the foot's centre


def hip(kind, u, side):
    p = body(kind, u)
    world = rig.fk({"LowerTorso": rig.frame(rig.euler(p["pelR"]), p["pel"])})
    return rig.joint_world(world, ("Left" if side < 0 else "Right") + "UpperLeg")


def plant(kind, u, side):
    """The planted foot `u` cycles after it lands: (x, z, lift, yaw, pitch)."""
    c = CYCLES[kind]
    travel, k = c["speed"] * c["length"], u / c["duty"]
    peel = max(0.0, (k - 0.55) / 0.45)                     # flat for the first half, then the heel peels up over the toe
    width = {"Walk": 0.34, "Run": 0.24, "Sprint": 0.18}[kind]   # a run narrows toward the line of travel
    return side * width, c["land"] + travel * u, 0.0, -side * 4, TOE_OFF[kind] * peel * peel


def turns(kind, phase, u, side):
    """(thigh, knee fold, foot against shin) of a planted leg, degrees."""
    H = hip(kind, phase, side)
    R, centre = rig.foot_frame(*plant(kind, u, side))
    A = centre + R @ ANKLE
    K, _ = rig.two_bone(H, A, L1, L2, np.array([0, 0, -1.0]))
    ahead = lambda v: math.degrees(math.atan2(-v[2], -v[1]))
    thigh, shin = ahead(K - H), ahead(A - K)
    return thigh, thigh - shin, plant(kind, u, side)[4] - shin


def leg(kind, phase, side):
    """This foot's frame and knee side at the cycle phase: planted on the ground, or swung from the hip and knee."""
    c = CYCLES[kind]
    u = (phase + (0.5 if side > 0 else 0.0)) % 1.0
    if u <= c["duty"]:
        f = plant(kind, u, side)
        return rig.foot_frame(*f) + (rig.ry(f[3]) @ np.array([0, 0, -1.0]),)
    since, span, d = phase - u, 1 - c["duty"], 0.03
    w = (u - c["duty"]) / span
    at = lambda v, near: (near,) + turns(kind, since + v, v % 1.0 if v < 1 else v - 1, side)
    rows = [at(c["duty"] - d, -d / span), at(c["duty"], 0.0)] + SWING[kind] + [at(1.0, 1.0), at(1.0 + d, 1 + d / span)]
    thigh, fold, against = spline(rows, w)
    H = hip(kind, phase, side)
    down = lambda a: np.array([0, -math.cos(math.radians(a)), -math.sin(math.radians(a))])
    K = H + L1 * down(thigh)
    A = K + L2 * down(thigh - fold)
    x = plant(kind, 0, side)[0]
    A[0] = K[0] = x + side * 0.05 * math.sin(math.pi * w)
    R = rig.ry(-side * 4) @ rig.rx(against + thigh - fold)
    return R, A - R @ ANKLE, K - (H + A) / 2


def arm(side, forward, elbow, out, turn=0.0):
    """Shoulder and elbow turns of a free arm: forward/back swing, how far the elbow folds, how far it stands off."""
    return {side + "UpperArm": rig.rx(forward) @ rig.rz((1 if side == "Right" else -1) * out) @ rig.ry(turn),
            side + "LowerArm": rig.rx(elbow), side + "Hand": rig.rx(6)}


def body(kind, u):
    c = CYCLES[kind]
    mid = c["duty"] * 0.55                                 # the body is lowest just after mid plant: the weight arriving
    c1, c2 = math.cos(TAU * u), math.cos(2 * TAU * (u - mid))
    over = math.cos(TAU * (u - mid))                       # +1 with the weight on the left leg, -1 on the right
    lag = math.cos(TAU * (u - 0.07))
    a = {
        "Walk": dict(y=-0.36, bob=0.055, lean=-3, chest=-3, hip=9, twist=15, list=4, shift=0.09, arm=(2, 24), elbow=(24, 12), out=9),
        "Run": dict(y=-0.27, bob=0.12, lean=-10, chest=-10, hip=14, twist=27, list=6, shift=0.07, arm=(-4, 46), elbow=(78, 24), out=12),
        "Sprint": dict(y=-0.29, bob=0.13, lean=-16, chest=-15, hip=17, twist=32, list=6, shift=0.05, arm=(-4, 60), elbow=(86, 26), out=11),
    }[kind]
    p = dict(pel=(-a["shift"] * over, a["y"] - a["bob"] * c2, -0.04),
             pelR=(a["lean"] - 2 * c2, -a["hip"] * c1, -a["list"] * over),
             chest=(a["chest"] - 2.5 * math.cos(2 * TAU * (u - mid - 0.06)), a["twist"] * lag, a["list"] * 0.8 * over),
             look=(0, 1.0, -30))
    mean, reach = a["arm"]
    p["arms"] = {}
    for side, sign in (("Right", 1), ("Left", -1)):        # the right arm is forward as the left foot lands
        swing = sign * math.cos(TAU * (u - 0.05))
        fold = sign * math.cos(TAU * (u - 0.13))           # the forearm trails the upper arm
        p["arms"].update(arm(side, mean + reach * swing, a["elbow"][0] + a["elbow"][1] * fold, a["out"], -sign * 8 * max(swing, 0)))
    return p


def cycle_pose(kind, u):
    return dict(body(kind, u), lf=leg(kind, u, -1), rf=leg(kind, u, 1))


def solve(p):
    """Controls to joint transforms (jianlib's scheme with free arms). Returns local, world and how far a leg fell short."""
    local = {"LowerTorso": rig.frame(rig.euler(p["pelR"]), p["pel"]), "UpperTorso": rig.frame(rig.euler(p["chest"]))}
    world = rig.fk(local)
    Rc = world["UpperTorso"][:3, :3]
    fwd = rig.unit(np.asarray(p.get("look", (0, 1.0, -30)), float) - rig.joint_world(world, "Head"))
    Rl = rig.align(np.array([0, 0, -1.0]), np.array([0, 1.0, 0]), fwd, np.array([0, 1.0, 0]))
    local["Head"] = rig.frame(rig.mat(rig.slerp(rig.quat(np.eye(3)), rig.quat(Rc.T @ Rl), 0.88)))
    for part, R in p["arms"].items():
        local[part] = rig.frame(R)
    world = rig.fk(local)
    short = 0.0
    for side, key in (("Left", "lf"), ("Right", "rf")):
        RF, pF, pole = p[key] if len(p[key]) == 3 else rig.foot_frame(*p[key]) + (rig.ry(p[key][3]) @ np.array([0.0, 0, -1]),)
        short = max(short, rig.solve_limb(world, local, side + "UpperLeg", side + "LowerLeg", side + "Foot", RF, pF, pole, 1))
    return local, rig.fk(local), short


class Body:
    """A clip whose pose is a function of time; the fields jianlib's writer reads."""
    mask, contacts, move, active, kind = None, (), None, None, ""

    def __init__(self, name, length, pose, loop, notes, priority="Idle"):
        self.name, self.length, self.pose, self.loop, self.notes, self.priority = name, length, pose, loop, notes, priority
        self.slot = "Player." + name.split("_")[1]

    def bake(self):
        n = int(round(self.length * 60))
        return [(i / 60,) + solve(self.pose(i / 60)) + ({},) for i in range(n + 1)]


def keyed(rows):
    """A one-shot: rows of (time, {channel: value}); every channel eases through the rows that set it."""
    names = {n for _, row in rows for n in row}

    def at(t):
        out = {}
        for n in names:
            pts = [(rt, *np.ravel(row[n])) for rt, row in rows if n in row]
            out[n] = np.asarray(pts[0][1:]) if len(pts) == 1 or t <= pts[0][0] else np.asarray(pts[-1][1:]) if t >= pts[-1][0] else spline(pts, t)
        arms = {}
        for side in ("Right", "Left"):
            arms.update(arm(side, *out.pop(side)))
        for f in ("lf", "rf"):
            out[f] = tuple(out[f][:2]) + (max(0.0, out[f][2]),) + tuple(out[f][3:])
        return dict(out, arms=arms)

    return at


def stop():
    # The front foot takes the weight ahead of the body, the hips sink and the chest rocks back, then the body comes
    # forward over the foot, dips, and rises into the ready stance's footing.
    return keyed([
        (0.00, dict(pel=(0, -0.30, 0.02), pelR=(-3, 12, 0), chest=(-5, -10, 0), lf=(-0.36, 0.95, 0.06, 14, -30), rf=(0.32, -1.02, 0.18, -6, 10), Right=(-20, 62, 16), Left=(28, 70, 20))),
        (0.10, dict(pel=(0.06, -0.60, 0.22), pelR=(9, 20, 2), chest=(4, -14, -2), lf=(-0.46, 0.98, 0, 22, -26), rf=(0.36, -1.12, 0, -6, 0), Right=(-6, 48, 26), Left=(46, 52, 34))),
        (0.22, dict(pel=(0.07, -0.56, -0.02), pelR=(-3, 24, 1), chest=(-9, -14, 0), lf=(-0.56, 0.92, 0, 30, -16), rf=(0.38, -1.12, 0, -6, 0), Right=(6, 44, 20), Left=(12, 40, 22))),
        (0.36, dict(pel=(0.05, -0.38, 0.06), pelR=(1, 24, 0), chest=(-1, -12, 0), lf=(-0.70, 0.66, 0.0, 38, 0), rf=(0.42, -0.90, 0.10, -8, -8), Right=(2, 40, 15), Left=(4, 34, 16))),
        (0.50, dict(pel=(0.05, -0.32, 0.05), pelR=(0, 24, 0), chest=(1, -12, 0), lf=(-0.75, 0.60, 0, 40, 0), rf=(0.45, -0.60, 0, -8, 0), Right=(4, 38, 14), Left=(4, 34, 14))),
    ])


def jump():
    # Already leaving the ground on frame one (the press is instant): the push leg is long behind, the lead knee drives
    # up, the arms throw, and the body hangs folded at the top (0.27 s at JumpHeight 7.2).
    return keyed([
        (0.00, dict(pel=(0, -0.06, -0.06), pelR=(-10, -8, 0), chest=(-2, 14, 0), lf=(-0.30, 0.70, 0.02, 4, -58), rf=(0.30, -0.20, 0.55, -4, -40), Right=(-30, 40, 18), Left=(64, 66, 20))),
        (0.09, dict(pel=(0, 0.02, -0.08), pelR=(-9, -12, 0), chest=(0, 20, 0), lf=(-0.32, 1.10, 0.35, 4, -72), rf=(0.30, -0.78, 1.15, -4, -34), Right=(-40, 48, 30), Left=(98, 60, 26))),
        (0.27, dict(pel=(0, 0.0, 0.0), pelR=(-6, -10, 0), chest=(-10, 16, 0), lf=(-0.34, 1.00, 0.95, 4, -66), rf=(0.32, -0.70, 1.20, -4, -24), Right=(-24, 58, 44), Left=(70, 58, 42))),
    ])


FALL = dict(pel=(0, 0.0, 0.02), pelR=(-3, -8, 0), chest=(-7, 12, 0), lf=(-0.42, 0.55, 0.42, 6, -40), rf=(0.40, -0.55, 0.46, -6, -14), Right=(-8, 52, 62), Left=(38, 48, 58))


def fall():
    # Falling: legs reach for the ground, arms out and wide for balance; a slow drift keeps it alive on a long drop.
    def at(t):
        s, c = math.sin(TAU * t / 0.8), math.cos(TAU * t / 0.8)
        row = {k: np.asarray(v, float) for k, v in FALL.items()}
        row["Right"] = row["Right"] + (4 * s, 4 * c, 5 * c)
        row["Left"] = row["Left"] + (-5 * c, 4 * s, 5 * s)
        row["lf"] = row["lf"] + (0, 0.05 * s, 0.05 * c, 0, 3 * s)
        row["rf"] = row["rf"] + (0, -0.05 * c, 0.05 * s, 0, 3 * c)
        row["chest"] = row["chest"] + (1.5 * s, 0, 1.5 * c)
        return keyed([(0.0, row)])(0.0)
    return at


def land():
    # Both feet take it, the hips drop under the weight, the chest folds over the knees and the arms swing down past
    # them; the rise is slower than the drop.
    return keyed([
        (0.00, dict(pel=(0, -0.16, 0.02), pelR=(-3, 6, 0), chest=(-8, 0, 0), lf=(-0.62, 0.45, 0, 24, -14), rf=(0.46, -0.52, 0, -8, 0), Right=(-4, 46, 48), Left=(30, 44, 44))),
        (0.09, dict(pel=(0, -0.92, 0.16), pelR=(-13, 14, 0), chest=(-20, -4, 0), lf=(-0.66, 0.52, 0, 30, -24), rf=(0.46, -0.56, 0, -8, 0), Right=(16, 26, 26), Left=(34, 26, 28))),
        (0.20, dict(pel=(0.02, -0.80, 0.12), pelR=(-10, 20, 0), chest=(-15, -8, 0), lf=(-0.71, 0.58, 0, 36, -14), rf=(0.45, -0.60, 0, -8, 0), Right=(14, 30, 18), Left=(20, 28, 20))),
        (0.44, dict(pel=(0.05, -0.32, 0.05), pelR=(0, 24, 0), chest=(1, -12, 0), lf=(-0.75, 0.60, 0, 40, 0), rf=(0.45, -0.60, 0, -8, 0), Right=(4, 38, 14), Left=(4, 34, 14))),
    ])


def slide():
    # The ground slide: weight back on a folded rear leg, the lead leg long and low in front, one hand trailing for
    # balance; it shudders a little so it never looks frozen. HipHeight drops 0.6 under it (SlideHipDrop).
    def at(t):
        s, c = math.sin(TAU * t / 0.4), math.cos(TAU * t / 0.4)
        return keyed([(0.0, dict(pel=(0.03, -0.72 + 0.02 * s, 0.30), pelR=(20 + s, 26, 4), chest=(-4 + 1.5 * c, -14, -4 + s),
                                 lf=(-0.42, 0.62, 0.66, 20, -38), rf=(0.30, -1.30, 0.62 + 0.02 * c, -4, 14),
                                 Right=(-26 + 2 * c, 34, 34), Left=(58, 40 + 3 * s, 42)))])(0.0)
    return at


class Carry(Body):
    """The Jian's arms over the run: solved on the run's own body, so the blade's line is true at the speed it is seen."""
    mask = J.ARMS

    def __init__(self):
        c = CYCLES["Run"]
        super().__init__("Jian_Move", c["length"], None, True, "Low trailing carry over the player's run, in step with it.", "Movement")
        self.slot = "Jian.Move"

    def bake(self):
        out, n = [], int(round(self.length * 60))
        for i in range(n + 1):
            u = i / n
            p = cycle_pose("Run", u)
            local, world, short = solve(p)
            swing, step = math.cos(TAU * (u - 0.08)), math.cos(2 * TAU * (u - 0.2))
            # The sword arm hangs long and low behind the hip and only breathes with the stride; the free arm pumps. The blade
            # trails close to level: any lower and its tip runs through the floor in the walk (film 204).
            S = rig.joint_world(world, "RightUpperArm")
            wrist = S + 1.44 * rig.unit(np.array([0.24, -1.0 + 0.03 * step, 0.30 - 0.20 * swing]))
            RH, _ = rig.hand_frame((0, 0, 0), rig.unit(np.array([0.34 + 0.05 * swing, -0.06 - 0.03 * step, 0.88])), 0, np.array([0.25, 1.0, 0.3]))
            grip = wrist - RH @ J.HAND_UP
            world_, loc = dict(world), dict(local)
            over = rig.solve_limb(world_, loc, "RightUpperArm", "RightLowerArm", "RightHand", RH, grip, np.array([0.6, -0.3, 1.0]), -1)
            out.append((i / 60, loc, rig.fk(loc), max(short, over), {}))
        return out


def library():
    out = []
    for kind, c in CYCLES.items():
        note = "%.1f studs/s, planted %.0f%% of a %.3f s cycle." % (c["speed"], c["duty"] * 100, c["length"])
        out.append(Body("Player_" + kind, c["length"], lambda t, k=kind, n=c["length"]: cycle_pose(k, t / n), True, note))
    return out + [
        Body("Player_Stop", 0.50, stop(), False, "Brake from a run: weight onto the lead foot, sink, settle."),
        Body("Player_Jump", 0.27, jump(), False, "Take-off to the top of the jump."),
        Body("Player_Fall", 0.80, fall(), True, "Reaching for the ground."),
        Body("Player_Land", 0.44, land(), False, "Landing on the spot: drop, fold, rise."),
        Body("Player_Slide", 0.40, slide(), True, "Low slide, lead leg long, weight back."),
        Carry(),
    ]


def measure(clip, baked):
    """What would show: a leg short of its foot, a sole under the floor, a planted toe that slides, a joint that pops,
    a loop that does not close, a blade in the body or the floor."""
    kind = clip.name.split("_")[1]
    w = dict(short=max(b[3] for b in baked), sunk=0.0, skim=0.0, slide=0.0, pop=0.0, seam=0.0, blade=0.0)
    toes = {s: [] for s in ("Left", "Right")}
    for t, local, world, _, _ in baked:
        for s in toes:
            pts = rig.obb_points(world, s + "Foot")
            low = min(pts, key=lambda q: q[1])
            w["sunk"] = max(w["sunk"], rig.GROUND - low[1])
            toe = (world[s + "Foot"] @ np.array([0, -rig.FOOT_HALF, -rig.FOOT_LEN / 2, 1]))[:3]
            toes[s].append((low[1] - rig.GROUND < 0.01, toe))
    if kind in CYCLES:
        for side, sign in (("Left", -1), ("Right", 1)):    # how far short of 0.1 studs the swinging sole clears the floor
            for t, _, world, _, _ in baked:
                u = (t / clip.length + (0.5 if sign > 0 else 0)) % 1.0
                if CYCLES[kind]["duty"] + 0.1 < u < 0.93:
                    w["skim"] = max(w["skim"], 0.1 - min(q[1] for q in rig.obb_points(world, side + "Foot")) + rig.GROUND)
        for rows in toes.values():
            for (a, p), (b, q) in zip(rows, rows[1:]):
                if a and b:
                    w["slide"] = max(w["slide"], abs((q[2] - p[2]) * 60 - CYCLES[kind]["speed"]) + abs(q[0] - p[0]) * 60)
    frames = [b[1] for b in baked]
    if clip.loop:
        w["seam"] = max(rig.angle_of(frames[0][p][:3, :3].T @ frames[-1][p][:3, :3]) for p in frames[0])
        frames = frames + frames[1:2]
    for a, b, c in zip(frames, frames[1:], frames[2:]):
        for p in a:                                        # change of a joint's turn between frames, degrees
            w["pop"] = max(w["pop"], rig.angle_of((a[p][:3, :3].T @ b[p][:3, :3]).T @ (b[p][:3, :3].T @ c[p][:3, :3])))
    if clip.slot.startswith("Jian"):
        for _, _, world, _, _ in baked:
            _, guard, tip = J.blade(world)
            w["blade"] = max(w["blade"], rig.GROUND + 0.35 - tip[1], *(-rig.segment_obb_distance(world, part, guard, tip, inflate=0.0) - 0.03 for part in J.BODY))
        for kind in ("Walk", "Sprint"):  # the game lays these arms over the other cycles too, in step
            for i, b in enumerate(baked):
                over = dict(solve(cycle_pose(kind, i / (len(baked) - 1)))[0], **{part: b[1][part] for part in J.ARMS})
                over = rig.fk(over)
                _, guard, tip = J.blade(over)
                w["blade"] = max(w["blade"], rig.GROUND + 0.35 - tip[1], *(-rig.segment_obb_distance(over, part, guard, tip, inflate=0.0) - 0.03 for part in J.BODY))
    w = {k: round(float(v), 3) for k, v in w.items()}
    limit = dict(short=0.03, sunk=0.03, skim=0.03, slide=0.6, pop=36, seam=0.5, blade=0.0)
    return w, ["%s %.3f" % (k, w[k]) for k in limit if w[k] > limit[k]]


def write_keys():
    """The cycles' joint turns for tools/test_player_strides.luau, which plays them through the game's own pose code."""
    rows = ["-- Written by locomotion.py: joint turns (axis times angle, radians) and the hips' offset, 60 a second.", "return {"]
    for clip in library():
        if clip.loop and clip.name != "Jian_Move":
            rows.append("\t%s = { Length = %.6f, Frames = {" % (clip.name.split("_")[1], clip.length))
            for _, local, _, _, _ in clip.bake():
                cells = []
                for part in rig.ORDER:
                    q = rig.quat(local[part][:3, :3])
                    q = -q if q[0] < 0 else q
                    n = np.linalg.norm(q[1:])
                    v = q[1:] * (2 * math.atan2(n, q[0]) / n if n > 1e-9 else 0)
                    cells.append("%s={%.4f,%.4f,%.4f}" % (rig.JOINTS[part][3], *v))
                rows.append("\t\t{ P={%.4f,%.4f,%.4f}, %s }," % (*local["LowerTorso"][:3, 3], ", ".join(cells)))
            rows.append("\t} },")
    (HERE / "keys.luau").write_text("\n".join(rows + ["}", ""]), encoding="utf-8")


def main(names):
    OUT.mkdir(parents=True, exist_ok=True)
    path = OUT / "manifest.json"
    manifest = json.loads(path.read_text()) if path.exists() else {"clips": {}}
    failed = 0
    for clip in library():
        if names and clip.name not in names:
            continue
        baked = clip.bake()
        stats, problems = measure(clip, baked)
        target = OUT / (clip.name + ".rbxmx")
        J.write_rbxmx(clip, baked, target)
        manifest["clips"][clip.name] = dict(slot=clip.slot, length=round(clip.length, 4), loop=clip.loop, priority=clip.priority,
                                            notes=clip.notes, validation=stats, problems=problems, uploaded=False, asset_id=None)
        failed += bool(problems)
        print("FIX" if problems else "OK ", clip.name, stats)
    path.write_text(json.dumps(manifest, indent=1))
    write_keys()
    return failed


if __name__ == "__main__":
    sys.exit(1 if main(sys.argv[1:]) else 0)
