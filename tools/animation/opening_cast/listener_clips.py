"""The Listener's own clip set: monk_clips.py's keys and timing, solved for a man's joints (tools/blender/opening_cast/listener_rig.py).

    python tools/animation/opening_cast/listener_clips.py OUTDIR [clip ...]

Today's clips replayed on him press both hands under his chin and fold an arm behind his back, because they were solved for shoulders
that are 0.45 studs further out, and squat him on hips half a stud lower. Here the hands go where the keys say. Run, Running, Death, DeathblowVictim, StanceBroken
and Heavy have keys of their own. Last, HurtStance and HurtWalk are new.
Writes one KeyframeSequence and one root-space frame JSON per clip and prints each clip's checks. Uploads nothing."""
import math
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parents[1] / "blender/opening_cast")]
import castlib as C  # noqa: E402
import jianlib as J  # noqa: E402
import listener_rig as L  # noqa: E402
import monk_clips as M  # noqa: E402
import rig  # noqa: E402
from castlib import Clip, pose  # noqa: E402

PALM = L.grow(L.WRIST + [0.015, -0.18, -0.075])     # the middle of his open hand at rest (listener_split.py reports it)
SLOT, LEAN = "CorruptWanderingMonk_V1.", 0.26    # slots of his own: today's Monk keeps his clips and ids


def on_his_joints():
    for part, at in L.JOINTS.items():
        parent, _, _, name = rig.JOINTS[part]
        rig.JOINTS[part] = (parent, tuple(at - C.REST[parent][:3, 3]), tuple(at - C.REST[part][:3, 3]), name)
    assert all(abs(rig.fk({})[k] - C.REST[k]).max() < 1e-9 for k in C.REST)     # the limbs stay, only the pivots move
    C.MONK.fist = {"Right": PALM, "Left": PALM * [-1, 1, 1]}
    M.ELBOW = ("RightUpperArm", tuple(L.JOINTS["RightLowerArm"]))
    C.solve_arm = clear(bend)


def off_line(e, p):
    """Which way the elbow stands off the line from shoulder to palm."""
    return rig.unit(e - p * (e @ p) / (p @ p))


def bend(world, local, side, fist, target, pole, flex):
    """castlib.solve_arm, aimed by the elbow itself. That one aims the arm's back, which is no longer the elbow's side on a folded arm."""
    _, e, f = C.arm_chain(side, fist, flex)
    S = rig.joint_world(world, side + "UpperArm")
    D = float(np.linalg.norm(target - S))
    reach = lambda a: float(np.linalg.norm(C.fist_local(e, f, a)))
    lo, hi = 4.0, 150.0                                          # never quite straight: a locked elbow has no side
    excess = max(0.0, D - reach(lo), reach(hi) - D)
    if D < reach(lo):
        for _ in range(40):
            mid = (lo + hi) / 2
            lo, hi = (mid, hi) if reach(mid) > D else (lo, mid)
    theta = lo
    p = C.fist_local(e, f, theta)
    Ru = rig.align(p, off_line(e, p), target - S, np.asarray(pole, float))
    local[side + "UpperArm"] = rig.frame(world["UpperTorso"][:3, :3].T @ Ru)
    local[side + "LowerArm"] = rig.frame(rig.rx(theta))
    local[side + "Hand"] = rig.frame(rig.rx(flex))
    return excess


CHEST = np.array([0.55, 0.46])              # half width and depth of his chest, robe and rope, with half a forearm added
TURNS = np.arange(-180, 180, 6.0)           # where round the arm's line an elbow may point, from the way its key asks
BOTH_HANDS = {"Monk_Art"}
plan, log = {}, {"Right": [], "Left": []}


def clear(solve):
    """The arm solver, kept out of his own body: an open hand is taller than a fist, so near the body it sits a hand lower and his face
    shows; a hand inside the chest comes out in front of it; the elbow follows the path elbows() planned over the whole clip."""
    s = lambda t: (lambda u: u * u * (3 - 2 * u))(np.clip(t, 0.0, 1.0))
    rho = lambda q: np.hypot(q[..., 0] / CHEST[0], q[..., 2] / CHEST[1])         # 1 on the chest's outline
    level = lambda y: s((y + 0.25) / 0.2) * s((1.35 - y) / 0.2)                  # his chest's height, rest space

    def solved(world, local, side, fist, target, pole, flex):
        target = target - np.array([0, 0.26 * s((target[2] + 1.9) / 0.5) * s((target[1] - 0.2) / 0.5), 0])
        body = world["UpperTorso"] @ np.linalg.inv(C.REST["UpperTorso"])
        into = lambda p: (p - body[:3, 3]) @ body[:3, :3]                        # world to the chest's rest space
        q = into(target)
        r = max(float(rho(q)), 0.25)
        out = (r ** 8 + (1.12 * level(q[1])) ** 8) ** 0.125 / r                  # a smooth max: outside, it stays put
        target = body[:3, :3] @ (q * [out, 1, out]) + body[:3, 3]
        if side in plan:
            return solve(world, local, side, fist, *plan[side].pop(0), flex)
        S, E, W = (rig.joint_world(C.REST, side + k) for k in ("UpperArm", "LowerArm", "Hand"))
        axis = rig.unit(target - rig.joint_world(world, side + "UpperArm"))
        pole = np.asarray(pole, float)
        pole = rig.unit(pole - axis * (pole @ axis))
        poles, elbows_, hurt = [rig.axis_angle(axis, a) @ pole for a in TURNS], [], []
        for p in poles:
            solve(world, local, side, fist, target, p, flex)
            w = rig.fk(local)
            arm = [w[side + k] @ np.linalg.inv(C.REST[side + k]) for k in ("UpperArm", "LowerArm")]
            pts = np.array([(M @ np.append(a + (b - a) * u, 1))[:3] for M, a, b in ((arm[0], S, E), (arm[1], E, W)) for u in (0.55, 0.7, 0.85, 1.0)])
            q = into(pts)
            elbows_.append(q[3])
            hurt.append((np.maximum(0, 1 - rho(q)) * level(q[:, 1])).sum())
        log[side].append((np.array(poles), np.array(elbows_), np.array(hurt), target))
        return solve(world, local, side, fist, target, pole, flex)
    return solved


def elbows(clip):
    """Plans each elbow over the whole clip: out of the ribs, near the way its keys ask, and never round in one frame. A blow's own arm
    keeps its snap; the free hand is eased over a few frames more."""
    plan.clear()
    for v in log.values():
        v.clear()
    clip.bake()
    want = 1 - np.cos(np.radians(TURNS))
    for side, seen in log.items():
        blow = side == "Right" and clip.striker == M.ELBOW       # there the elbow is the blow, so its keys count for more
        n = len(seen)
        seen = seen * 3 if clip.loop else seen
        best, back = np.zeros(len(TURNS)), []
        for i, (_, at, hurt, _) in enumerate(seen):
            if i:
                step = best[:, None] + 5 * ((seen[i - 1][1][:, None] - at[None]) ** 2).sum(2)
                back.append(step.argmin(0))
                best = step.min(0)
            best = best + (8 if blow else 0.5) * want + (0 if blow else 25) * hurt
        path = [int(best.argmin())]
        for b in reversed(back):
            path.append(int(b[path[-1]]))
        poles = np.array([seen[i][0][k] for i, k in enumerate(reversed(path))])
        hands = np.array([x[3] for x in seen])
        ease = lambda v, w: np.apply_along_axis(lambda c: np.convolve(np.pad(c, len(w) // 2, "edge"), np.array(w) / sum(w), "valid"), 0, v)
        if clip.striker and not clip.striker[0].startswith(side) and clip.name not in BOTH_HANDS:
            poles, hands = ease(poles, (1, 3, 5, 6, 5, 3, 1)), ease(hands, (1, 3, 5, 6, 5, 3, 1))
        poles = ease(poles, (1, 4, 6, 4, 1))                     # rounds off the 6 degree steps
        plan[side] = list(zip(hands, poles))[n:2 * n] if clip.loop else list(zip(hands, poles))
    baked = clip.bake()
    plan.clear()
    return baked


def hang(side, swing, out, fold, chest, pelR):
    """An arm by its angles (swing forward, out from the side, elbow bend) as castlib's hand target in chest space, and its elbow pole."""
    k = 1 if side == "Right" else -1
    S, e, f = C.arm_chain(side, C.MONK.fist[side], 0.0)
    R = rig.rz(out * k) @ rig.rx(swing)
    p = C.fist_local(e, f, fold)
    return tuple(S + R @ p - C.REST["UpperTorso"][:3, 3]), tuple(rig.euler(pelR) @ rig.euler(chest) @ R @ off_line(e, p))


def run():
    # His chase: hunched, the shoulders turning against the hips, bent arms pumping from the shoulder past the ribs, never across the back.
    feet = {"lf": (-0.36, 0.05, 0, -4, 0), "rf": (0.36, -0.05, 0, 4, 0)}

    def body(u):
        c2, c1 = math.cos(4 * math.pi * u), math.cos(2 * math.pi * (u - 0.02))       # c1 = +1 as the left foot lands: right arm forward
        chest, pelR = (-15 + 2 * c2, 22 * c1, 0), (-8, -10 * c1, 0)
        rh, relb = hang("Right", 14 + 40 * c1, 9 - 3 * c1, 88 + 18 * c1, chest, pelR)
        lh, lelb = hang("Left", 14 - 40 * c1, 9 + 3 * c1, 88 - 18 * c1, chest, pelR)
        return dict(pel=(-0.05 * math.cos(2 * math.pi * (u - 0.2)), -0.47 + 0.08 * math.cos(4 * math.pi * (u - 0.18)), -0.1), pelR=pelR,
                    chest=chest, neck=(10, -8 * c1, 0), lookW=0.7, rh=rh, relb=relb, rspace=1.0, lh=lh, lelb=lelb, lspace=1.0)

    return M.cycle("Monk_Run", 36 / 60, (0.0, -M.RUN_SPEED), 0.36, 0.5, feet, body, "Run",
                   "Charge at %.1f studs/s (scale 1): hunched lean, arms pumping against the legs." % M.RUN_SPEED, pitch_off=-26.0)


def knees():
    """On his knees the thigh turns about a knee that stays put: kneel(0) is upright, kneel(50) sits on his heels. Also his feet there."""
    toes, pitch, floor = 0.64, -74.0, rig.GROUND + 0.19         # floor: the middle of a knee that rests on the ground
    RF, foot = rig.foot_frame(0.4, toes, 0, 0, pitch)
    ankle = foot + RF @ np.asarray(rig.JOINTS["RightFoot"][2], float)
    hip, knee, heel = (rig.joint_world(C.REST, "Right" + k) for k in ("UpperLeg", "LowerLeg", "Foot"))
    thigh, shin = np.linalg.norm(knee - hip), np.linalg.norm(heel - knee)
    at = ankle[2] - math.sqrt(shin ** 2 - (ankle[1] - floor) ** 2)

    def kneel(deg):
        a = math.radians(deg)
        return (0.0, floor + thigh * math.cos(a) - hip[1], at + thigh * math.sin(a) - hip[2])
    return kneel, (-0.42, toes, 0, -4), (0.42, toes, 0, 4), pitch, {"lknee": (0, -1, -0.8), "rknee": (0, -1, -0.8)}


def death():
    # The blow rocks him back onto one catching step, his knees go, he lands on both and sinks onto his heels, head tipped as if
    # he still listened, hands open on his thighs. EnemyDissolve then topples the body forward.
    kneel, lf, rf, pitch, down = knees()
    keys = [(0.0, pose(), "linear"),
            (0.1, {"chest": (13, -6, 4), "neck": (-14, 0, -6), "pel": (0.0, -0.3, 0.26), "rh": (0.72, 0.1, -0.5), "lh": (-0.74, 0.05, -0.6),
                   "relb": (0.6, -0.8, 0.5), "lelb": (-0.6, -0.8, 0.5), "lookW": 0.3, "lf": (-0.45, -0.55, 0, -14, 0)}, "snap"),
            (0.26, {"chest": (2, 0, 3), "neck": (4, 0, 0), "pel": (0.0, -0.5, 0.2), "pelR": (0, -6, 0), "lf": lf + (-20,), "rf": rf + (-20,)}, "inout"),
            (0.46, {"chest": (-10, 0, 2), "neck": (8, 0, 4), "pel": kneel(3), "pelR": (0, 0, 0), "rh": (0.8, -1.7, -0.5), "lh": (-0.8, -1.75, -0.45),
                    "relb": (0.5, -0.1, 1), "lelb": (-0.5, -0.1, 1), "rflex": -8, "lflex": -8, "lookW": 0.0, "lf": lf + (pitch,), "rf": rf + (pitch,), **down}, "in"),
            (0.56, {"chest": (-32, 0, 4), "neck": (-12, 0, 8), "pel": kneel(14)}, "out"),
            (0.74, {"chest": (-20, 0, 6), "pel": kneel(38), "rh": (0.56, -1.9, -0.62), "lh": (-0.56, -1.94, -0.6)}, "inout"),
            (0.9, {"chest": (-24, 0, 7), "neck": (-18, 0, 16), "pel": kneel(50), "rh": (0.5, -2.1, -0.6), "lh": (-0.5, -2.14, -0.58)}, "settle")]
    return Clip("Monk_Death", 0.9, keys, priority="Action4", slot=SLOT + "Death", feet_free=[(0.0, 0.9)],
                notes="Rocked back a step, down on both knees, sinks onto his heels; held while the body topples and burns away.")


FALL, JOIN = 2.2, 0.54                      # how long the whole fall lasts, and the moment of death() it kneels in when the finish hands him over


def fall():
    # For the second upload: death() ends on his heels and stays there until he burns away at 2.6 s. The same fall to the knees, a breath in which
    # he still listens, then he goes down over his own thighs, forehead and forearms on the stone, as he bowed every morning of his life.
    # FighterAnimations joins a finished man at 60% of the clip, so at 0.6 * FALL he kneels exactly as death() does at JOIN, where
    # Deathblow_Victim already ends: that clip needs no second version.
    kneel, lf, rf, pitch, down = knees()
    old = death()
    joined = {n: old.channel(n, JOIN) for n in old.base}         # the very pose Deathblow_Victim ends in
    at = lambda t, c, e: (t, dict(c, lf=lf + (pitch,), rf=rf + (pitch,), **down), e)
    keys = [k for k in old.keys if k[0] <= 0.5] + [
        at(0.86, {"chest": (-19, 0, 5), "neck": (-2, -6, 14), "pel": kneel(11), "rh": (0.74, -1.72, -0.5), "lh": (-0.74, -1.77, -0.45)}, "inout"),
        (0.6 * FALL, joined, "inout"),
        at(1.6, {"chest": (-56, 0, 6), "neck": (6, 0, 6), "pel": kneel(32), "pelR": (-11, 0, 0), "rh": (0.92, -2.2, -1.65), "lh": (-0.94, -2.25, -1.5)}, "in"),
        at(1.98, {"chest": (-92, 0, 5), "neck": (-4, 0, 5), "pel": kneel(52), "pelR": (-22, 0, 0), "rh": (0.8, -2.88, -2.1), "lh": (-0.86, -2.9, -1.9)}, "inout"),
        at(FALL, {"chest": (-95, 0, 7), "neck": (-6, 0, 9), "pel": kneel(53), "pelR": (-23, 0, 0), "rh": (0.82, -2.9, -2.07), "lh": (-0.90, -2.92, -1.85)}, "settle")]
    return Clip("Monk_Fall", FALL, keys, priority="Action4", slot=SLOT + "Death", feet_free=[(0.0, FALL)],
                notes="Down on both knees, a breath, then over his thighs with his forehead on the stone; stays there while he burns away.")


def step_away():
    # Combat's StepAway (24 Dec): 0.22 s, straight back, 3.5 studs between exchanges or 14 when a heavy has hurt him. So no counted step: one push
    # off the front foot, low and flat, and he is there with his guard up and his weight on the back foot.
    lf, rf = (-0.45, -0.55, 0, -14, 0), (0.6, 0.5, 0, 30, 0)
    guard = {"rh": (0.14, 1.12, -0.72), "lh": (-0.16, 1.05, -0.86), "relb": (0.3, -1, -0.2), "lelb": (-0.3, -1, -0.2), "rflex": 10, "lflex": 10, "neck": (10, 0, 0)}
    keys = [(0.0, pose(lf=lf, rf=rf), "linear"),
            (0.05, {"pel": (0.0, -0.44, 0.03), "chest": (-16, 6, 0), "rh": (0.34, 0.92, -0.95), "lh": (-0.3, 0.92, -1.15), "lf": (-0.45, -0.85, 0, -14, -16), "rf": (0.6, 0.75, 0.08, 30, 0)}, "snap"),
            (0.12, dict(guard, pel=(0.0, -0.56, 0.22), chest=(-8, 2, 0), lf=(-0.42, -1.45, 0.07, -10, -14), rf=(0.6, 1.0, 0.06, 30, 4)), "linear"),
            (0.18, {"pel": (0.02, -0.63, 0.32), "chest": (-14, 4, 0), "lf": (-0.44, -0.95, 0.04, -14, -6), "rf": (0.6, 0.82, 0, 30, 0)}, "out"),
            (0.22, {"pel": (0.03, -0.66, 0.34), "chest": (-16, 4, 0), "lf": (-0.45, -0.7, 0, -14, 0), "rf": (0.6, 0.72, 0, 30, 0)}, "settle")]
    return Clip("Monk_StepAway", 0.22, keys, priority="Action2", slot=SLOT + "StepAway", feet_free=[(0.0, 0.22)],
                notes="One low push back off the front foot, guard up as he lands, weight behind. Same clip for 3.5 and 14 studs.")


def executed():
    # Finished: beaten down onto both knees, thrown back as the blow goes through his chest (the attacker's lands at 0.55 s), then
    # folding into the kneel where death() is at 0.54 s, because the game joins his fall there.
    kneel, lf, rf, pitch, down = knees()
    keys = [(0.0, stance_broken().keys[0][1], "linear"),
            (0.14, {"chest": (-6, 0, 4), "neck": (8, 0, 6), "pel": (0.0, -0.7, 0.2), "lf": lf + (-20,), "rf": rf + (-20,)}, "in"),
            (0.3, {"chest": (-22, 0, 2), "neck": (2, 0, 6), "pel": kneel(8), "pelR": (0, 0, 0), "rh": (0.8, -1.65, -0.7), "lh": (-0.8, -1.7, -0.65),
                   "relb": (0.5, -0.1, 1), "lelb": (-0.5, -0.1, 1), "rflex": -8, "lflex": -8, "lookW": 0.0, "lf": lf + (pitch,), "rf": rf + (pitch,), **down}, "in"),
            (0.52, {"chest": (-12, 0, 2), "neck": (6, 0, 10), "pel": kneel(5), "rh": (0.8, -1.85, -0.35), "lh": (-0.8, -1.9, -0.3)}, "inout"),
            (0.62, {"chest": (14, -5, -3), "neck": (-22, 0, -4), "pel": kneel(0), "rh": (0.95, -1.5, -0.6), "lh": (-0.95, -1.55, -0.55)}, "snap"),
            (0.84, {"chest": (8, -3, 0), "neck": (-10, 0, 2), "pel": kneel(3), "rh": (0.85, -1.8, -0.2), "lh": (-0.85, -1.85, -0.15)}, "out"),
            (1.6, {"chest": (-31, 0, 4), "neck": (-11, 0, 8), "pel": kneel(13), "rh": (0.75, -1.75, -0.53), "lh": (-0.75, -1.8, -0.48)}, "inout")]
    return Clip("Monk_DeathblowVictim", 1.6, keys, priority="Action4", slot=SLOT + "Deathblow_Victim", feet_free=[(0.0, 0.3)],
                notes="Beaten to his knees, struck through the chest, folds; the fall joins him there.")


def stance_broken():
    # Posture broken: the arms hang dead in front of him, the knees are soft, he sways and his head has lost the sound it followed.
    b = {"pel": (0.0, -0.55, 0.2), "pelR": (0, -10, 0), "chest": (-24, 0, 4), "neck": (4, 0, 8), "rh": (0.62, -1.02, -0.62),
         "lh": (-0.66, -1.06, -0.5), "relb": (0.5, 0, 1), "lelb": (-0.5, 0, 1), "rflex": -6, "lflex": -6, "lookW": 0.2,
         "lf": (-0.5, -0.3, 0, -10, 0), "rf": (0.55, 0.3, 0, 20, 0)}
    keys = [(0.0, pose(**b), "inout"),
            (0.8, pose(**dict(b, chest=(-20, 4, -4), neck=(0, 4, -10), pel=(0.04, -0.6, 0.2), rh=(0.7, -1.0, -0.5), lh=(-0.58, -1.06, -0.6))), "inout")]
    return Clip("Monk_StanceBroken", 1.6, keys, loop=True, priority="Action4", slot=SLOT + "StanceBroken",
                notes="Posture break: dazed sway, both arms hanging, the punish window.")


def heavy(T):
    # Iron Mountain Elbow at his own reach: the fist folds to the far collar, not to his throat, and the elbow leads at chest height.
    m = T["Unarmed_Heavy"]
    s, a = m["startup"], m["active"]
    hit = {"rh": (-0.25, 0.65, -1.55), "relb": (0.3, 0.0, -1), "rflex": 0, "pelR": (0, 38, 0), "chest": (-14, 18, 0), "pel": (0.0, -0.55, -0.8),
           "lf": (-0.5, -1.1, 0, -12, 0), "rf": (0.6, 0.38, 0, 30, -10), "lh": (-0.98, -0.72, 0.1), "lelb": (-0.4, -0.3, 1)}
    keys = [(0, pose(), "linear"),
            (0.18, {"rh": (0.66, 0.78, 0.42), "relb": (0.84, 0.1, 0.55), "pelR": (0, -55, 0), "chest": (-2, -8, 0), "pel": (0.0, -0.28, 0.28),
                    "lh": (-0.45, 0.7, -1.1)}, "inout"),
            (0.2, {"lh": (-0.5, 0.6, -1.1)}, "inout"),
            (s + a * 0.5, hit, "snap"),
            (s + a, dict(hit, rh=(-0.25, 0.65, -1.57)), "linear"),
            (s + a + 0.12, {"rh": (0.15, 0.6, -1.0), "relb": (0.5, -0.6, 0), "lh": (-0.55, 0.3, -0.85), "lelb": (-0.6, -1, 0.3), "pel": (0.0, -0.5, -0.4),
                            "pelR": (0, 10, 0), "chest": (-10, 10, 0)}, "out"),
            (m["total"], pose(), "inout")]
    return M.attack("Monk_Heavy", "Unarmed_Heavy", keys, T, M.ELBOW, key="Heavy",
                    notes="Iron Mountain Elbow: rear-leg coil, stomp into horse stance, folded elbow through the centre.")


def running(T):
    # Flying Knee: off the rear foot, both hands reach for a head, then the knee's own arm rips down past his hip as the knee drives up and
    # the other stays up before his face. On his longer legs the old key left the knee at mid thigh with the sole turned to the front, and
    # both hands ended on his belt; now the knee comes up to the belly, toes down.
    m = T["Unarmed_Running"]
    s, a = m["startup"], m["active"]
    keys = [(0, pose(), "linear"),
            (0.09, {"pel": (0.0, -0.46, 0.05), "rf": (0.5, 0.7, 0, 20, -30), "rh": (0.32, 0.95, -1.3), "lh": (-0.32, 0.95, -1.3),
                    "relb": (0.6, -0.8, 0.2), "lelb": (-0.6, -0.8, 0.2), "pelR": (0, -10, 0)}, "inout"),
            (s + a * 0.5, {"pel": (0.0, 0.12, -0.75), "pelR": (0, 14, 0), "chest": (5, -22, 0), "rf": (0.3, -1.0, 1.2, 0, -70), "rknee": (0, 0.6, -1),
                           "lf": (-0.4, 0.3, 0.45, 0, -40), "rh": (0.95, -0.35, 0.10), "lh": (-0.14, 1.45, -1.72), "relb": (0.5, 0.1, 1),
                           "lelb": (-0.7, -0.9, 0.2)}, "snap"),
            (s + a, {"rf": (0.3, -1.0, 1.17, 0, -68)}, "linear"),
            (s + a + 0.1, {"pel": (0.0, -0.45, -0.3), "lf": (-0.45, -0.55, 0, -14, 0), "rf": (0.55, -0.1, 0.25, 10, -20), "chest": (-8, 6, 0),
                           "rh": (0.72, 0.1, -1.05), "relb": (0.8, -0.6, 0.4), "lh": (-0.26, 0.8, -1.25)}, "out"),
            (m["total"], pose(), "inout")]
    return M.attack("Monk_Running", "Unarmed_Running", keys, T, M.KNEE, key="Running", feet_free=[(0.03, m["total"] - 0.03)],
                    notes="Flying Knee: rear-foot launch, both hands reach, the right arm rips back as the right knee drives up, land on the left foot.")


def last():
    # The last exchange (Combat: AsuraFoeStance "Last"): at 30% health he drops his guard once and gives the player his chest. Tall and square
    # where every other stance is folded or side-on, both palms low and wide, his bad shoulder down. The long hand rises out of it.
    # Arms and chest only, because he may still be walking in.
    b = {"chest": (13, 8, 5), "neck": (-9, -4, -4), "lookW": 0.7, "rh": (1.52, -0.12, -0.6), "relb": (0.6, -0.5, 0.9), "rflex": -38,
         "lh": (-1.48, -0.34, -0.52), "lelb": (-0.6, -0.5, 0.9), "lflex": -38}
    keys = [(0.0, pose(**b), "inout"),
            (0.7, pose(**dict(b, chest=(18, 8, 4), neck=(-13, -4, -4), rh=(1.57, -0.04, -0.56), lh=(-1.53, -0.28, -0.48))), "inout")]
    return Clip("Monk_Last", 1.6, keys, loop=True, priority="Action", mask=M.UPPER, slot=SLOT + "Last",
                notes="Last exchange: guard dropped, chest bare, both palms low and wide, one long breath.")


HURT = {"pelR": (0, -20, -4), "neck": (-6, 0, -12), "lookW": 0.55, "rh": (0.14, 0.36, -1.02), "relb": (0.6, -1, 0.1), "rflex": -8, "lspace": 1.0}


def slack(chest, pelR, swing=0.0):
    """His left arm hangs straight down whatever his chest does; `swing` is how far it lags."""
    lh, lelb = hang("Left", -chest[0] + swing, chest[2] - 5, 14, chest, pelR)     # at rest it already stands 12 degrees out
    return {"chest": chest, "lh": lh, "lelb": lelb}


def hurt():
    # Wounded (Combat: AsuraFoeHurt): his left side has gone. That arm hangs, the shoulder drops, the weight sits on the right leg and the
    # left foot only rests. The right hand still guards his face, so this one clip stands for both his guard and his idle.
    b = dict(HURT, pel=(0.16, -0.6, 0.2), lf=(-0.44, -0.5, 0, -22, 0), rf=(0.52, 0.42, 0, 26, 0))
    at = lambda chest, swing=0.0, **k: pose(**{**b, **slack(chest, b["pelR"], swing), **k})
    keys = [(0.0, at((-25, 6, 20)), "inout"),
            (0.75, at((-32, 6, 23), -5, pel=(0.17, -0.7, 0.2), rh=(0.14, 0.24, -1.04)), "inout"),
            (1.35, at((-23, 6, 19), 4, pel=(0.15, -0.56, 0.2), rh=(0.14, 0.41, -1.0)), "inout")]
    return Clip("Monk_HurtStance", 2.1, keys, loop=True, priority="Movement", slot=SLOT + "HurtStance",
                notes="Wounded: left arm dead, left shoulder down, weight on the right leg, heavy breath; the right hand still guards.")


def hurt_walk():
    # The same wound at his walking pace, because he never gets slower or faster: the left foot is off the ground again as soon as it can
    # be and drags forward low, the right takes a long step, and he lurches down over the bad leg.
    T, left, right, lands = 0.6, 16 / 36, 24 / 36, 0.4       # on whole frames, or a foot slides as it leaves
    V = (0.0, -M.WALK_SPEED)
    ln, rn = (-0.36, 0.0, 0, -14, 0), (0.42, -0.05, 0, 12, 0)
    A = C.gait(T, V, left, 0.1, {"lf": ln, "rf": rn}, pitch_off=-24.0)
    B = C.gait(T, V, right, 0.26, {"lf": rn, "rf": rn})
    n, late = len(A) - 1, round(lands * (len(A) - 1))
    keys = []
    for i, (t, lf, _) in enumerate(A):
        u = t / T
        c, s = math.cos(2 * math.pi * (u - 0.22)), math.sin(2 * math.pi * (u - 0.22))      # c = +1 while the bad leg bears him
        body = dict(HURT, pel=(0.1 - 0.12 * c, -0.52 - 0.06 * c, 0.02), pelR=(0, -8 - 8 * c, -4 * c))
        keys.append((t, pose(**dict(body, **slack((-25 - 6 * c, 4 + 6 * c, 18 + 5 * c), body["pelR"], 12 * s),
                                    rh=(0.14, 0.42 - 0.05 * c, -1.0), lf=lf, rf=B[(i - late) % n][1])), "linear"))
    return Clip("Monk_HurtWalk", T, keys, loop=True, priority="Movement", slot=SLOT + "HurtWalk", velocity=V,
                notes="Wounded walk at %.1f studs/s (scale 1): quick off the bad left leg, which drags; the left arm swings loose." % M.WALK_SPEED)


def meet(baked, other, at, over=0.3):
    """The end of one clip eased into the pose another has at `at`: the game joins his fall there, straight from this clip's last frame."""
    i = max(k for k, f in enumerate(other) if f[0] <= at)
    (t0, a), (t1, b) = other[i][:2], other[min(i + 1, len(other) - 1)][:2]
    mix = lambda A, B, w: rig.frame(rig.mat(rig.slerp(rig.quat(A[:3, :3]), rig.quat(B[:3, :3]), w)), A[:3, 3] * (1 - w) + B[:3, 3] * w)
    goal = {p: mix(a[p], b[p], (at - t0) / max(t1 - t0, 1e-6)) for p in a}
    end = baked[-1][0]
    for f in baked:
        w = float(np.clip((f[0] - end + over) / over, 0, 1))
        if w > 0:
            for p in goal:
                f[1][p] = mix(f[1][p], goal[p], w * w * (3 - 2 * w))
            f[2].update(rig.fk(f[1]))                            # where that puts each part
    return baked


def lean_in(clip):
    """His arm is a man's, so on a long blow the hips carry him the rest of the way: it lands where it lands today."""
    if not clip.contacts:
        return clip
    pel, keys = np.asarray(clip.base["pel"], float), []
    for t, c, ease in clip.keys:
        pel = np.asarray(c.get("pel", pel), float)
        far = max(0.0, -2.0 - min(np.asarray(c[k], float)[2] if k in c else 0.0 for k in ("rh", "lh")))
        keys.append((t, dict(c, pel=tuple(pel - [0, 0, LEAN * min(1.0, far / 0.05)])) if far else c, ease))
    clip.keys = keys
    return clip


def nudged(clip, start, end, **by):
    """The same clip with a hand moved a little between two times: his head and chest stand where the first Monk's do not."""
    add = lambda c: {k: tuple(np.asarray(c[k], float) + v) for k, v in by.items() if k in c}
    clip.keys = [(t, dict(c, **add(c)) if start <= t <= end else c, e) for t, c, e in clip.keys]
    return clip


def library():
    own = {c.name: c for c in (run(), death(), stance_broken(), heavy(C.timing()), running(C.timing()))}
    palm = M.light4(C.timing())                                  # the free hand pulls back to his ribs, not behind his hip
    palm.keys = [(t, dict(c, lh=(-0.80, 0.05, -0.62), lelb=(-1, -0.6, 0.5)) if "lh" in c and c["lh"][2] > 0 else c, e) for t, c, e in palm.keys]
    own[palm.name] = palm
    cross = M.light2(C.timing())                                 # the free hand guards below his chin, not against it
    cross.keys = [(t, dict(c, lh=(-0.44, 0.66, -0.80)) if "lh" in c and c["lh"][2] > -0.7 else c, e) for t, c, e in cross.keys]
    own[cross.name] = cross
    if hasattr(M, "bead_lead"):                                  # Player feel's tells
        own["Monk_BeadLead"] = nudged(M.bead_lead(), 0.15, 0.42, rh=(0.03, -0.10, -0.24), lh=(-0.03, -0.10, -0.22))
        own["Monk_OpenOver"] = nudged(M.open_over(), 0.10, 0.30, rh=(0.12, 0.0, -0.20))
    clips = [lean_in(own.get(c.name, c)) for c in M.library()] + [executed(), last(), hurt(), hurt_walk()] + [fall(), step_away()]     # the last two wait for a second upload yes
    for c in clips:
        c.slot = SLOT + c.slot.split(".")[1]
    return clips


def main(out, names):
    out = Path(out)
    out.mkdir(parents=True, exist_ok=True)
    on_his_joints()
    bad = 0
    for clip in library():
        if names and clip.name not in names:
            continue
        baked = elbows(clip)
        if clip.name == "Monk_DeathblowVictim":
            baked = meet(baked, elbows(death()), 0.6 * 0.9)      # EnemyDissolve joins Monk_Death at 60% of its length
        stats, problems = C.validate(clip, baked)
        J.write_rbxmx(clip, baked, out / (clip.name + ".rbxmx"))
        C.frames_json(clip, baked, out / (clip.name + ".json"))
        bad += bool(problems)
        print(clip.name.ljust(18), "; ".join(problems) or "ok", stats.get("strike", {}).get("contact", ""))
    return bad


if __name__ == "__main__":
    sys.exit(1 if main(sys.argv[1], sys.argv[2:]) else 0)
