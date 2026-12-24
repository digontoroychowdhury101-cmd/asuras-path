"""Corrupt Wandering Monk: the fallen temple brawler's own clip set.

Attacks are timed from the built WeaponSchema Unarmed moves (castlib.timing): clip length = the move's total and the
blow lands at startup + active/2, the time FighterAnimations phase-locks to the server's move clock. Strikes are
real ones: a planted support foot, the hips turning the shoulder through, the fist (vertical, kung-fu style) or elbow
or knee arriving on the facing, then a recovery back to the guard. Hit reactions, posture break and the death are his
too; Deflect, Backdash, Roll and Recover stay on the shared universal clips.
"""
import math

import castlib as C
from castlib import Clip, pose

UPPER = {"UpperTorso", "Head", "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperArm", "LeftLowerArm", "LeftHand"}
R, L = ("RightHand", "fist"), ("LeftHand", "fist")
ELBOW = ("RightUpperArm", (0.97, 0.03, 0.0))   # the visible point of the elbow at rest
KNEE = ("RightUpperLeg", (0.42, -1.84, 0.0))


def attack(name, move, keys, T, striker, **kw):
    m = T[move]
    s, a = m["startup"], m["active"]
    return Clip(name, m["total"], keys, priority="Action2", move=move, kind=m["kind"], contacts=[s + a * 0.5],
                active=(s, a, m["arc"], m["reach"]), striker=striker, slot="CorruptWanderingMonk." + kw.pop("key"), **kw)


def idle():
    # Coiled, restless guard: weight rocks between the feet, the lead fist hunts in small circles, a shoulder twitch.
    k = [(0.0, pose(), "inout")]
    for i, (dy, lx, ly, ch) in enumerate([(-0.04, 0.05, -0.03, 2), (0.0, 0.0, -0.06, 0), (-0.03, -0.05, -0.02, -2)]):
        k.append(((i + 1) * 0.6, {"pel": (0.0, -0.3 + dy, 0.08), "lh": (-0.24 + lx, 0.84 + ly, -1.16), "chest": (-6 + ch * 0.5, 10 + ch, 0),
                                  "rh": (0.36, 0.86 + dy * 0.8, -0.62)}, "inout"))
    return Clip("Monk_Idle", 2.4, k, loop=True, priority="Movement", slot="CorruptWanderingMonk.Idle",
                notes="Guard loop: orthodox, left lead, fists at the chin; legs keyed so it only plays standing.")


def move():
    # Arms-only stalking guard over the walk: fists stay up and bob with the steps.
    keys = [(0.0, pose(), "inout"), (0.35, {"rh": (0.36, 0.82, -0.6), "lh": (-0.24, 0.8, -1.12), "chest": (-8, 8, 0)}, "inout")]
    return Clip("Monk_Move", 0.7, keys, loop=True, priority="Movement", mask=UPPER, slot="CorruptWanderingMonk.Move",
                notes="Upper-body guard carried over Roblox's walk/run.")


WALK_SPEED = 6.4    # studs/s at scale 1: his patrol pace (about 8) plays this about 1.25 x
RUN_SPEED = 11.0    # his chase (about 12 studs/s) plays this about 1.1 x


def cycle(name, length, velocity, duty, lift, feet, body, slot, notes, pitch_off=-16.0):
    """A full-body in-place locomotion loop: castlib.gait feet with body(u) -> channels at each sample (u = 0..1)."""
    keys = [(t, pose(**dict(body(t / length), lf=lf, rf=rf)), "linear")
            for t, lf, rf in C.gait(length, velocity, duty, lift, feet, pitch_off=pitch_off)]
    return Clip(name, length, keys, loop=True, priority="Movement", slot="CorruptWanderingMonk." + slot, velocity=velocity,
                notes=notes)


def walk():
    # Prowling walk: guard up, lead fist hunting, the hips rolling over each stance leg and the shoulders countering.
    feet = {"lf": (-0.4, 0.05, 0, -8, 0), "rf": (0.4, -0.05, 0, 8, 0)}

    def body(u):
        c2, c1 = math.cos(4 * math.pi * u), math.cos(2 * math.pi * u)
        return dict(pel=(-0.045 * math.cos(2 * math.pi * (u - 0.3)), -0.46 - 0.05 * c2, 0.05),
                    pelR=(0, -10 - 9 * c1, 2 * math.sin(2 * math.pi * u)), chest=(-7 + 1.5 * c2, 6 + 8 * c1, 0),
                    rh=(0.36, 0.82 + 0.03 * c2, -0.62 - 0.06 * c1), lh=(-0.24, 0.8 + 0.03 * c2, -1.1 + 0.08 * c1),
                    neck=(5, -5 * c1, 0))

    return cycle("Monk_Walk", 0.7, (0.0, -WALK_SPEED), 0.55, 0.28, feet, body, "Walk",
                 "Prowling walk at %.1f studs/s (scale 1): guard up, planted feet, hip roll and counter-twist." % WALK_SPEED)


def run():
    # Brawler's charge: hunched and leaning in, both fists pumping close to the body, chin tucked.
    feet = {"lf": (-0.36, 0.05, 0, -4, 0), "rf": (0.36, -0.05, 0, 4, 0)}

    def body(u):
        c2, c1 = math.cos(4 * math.pi * u), math.cos(2 * math.pi * u)
        swing = c1                                     # +1 as the left foot lands: right fist forward, left back
        return dict(pel=(-0.05 * math.cos(2 * math.pi * (u - 0.2)), -0.47 + 0.08 * math.cos(4 * math.pi * (u - 0.18)), -0.1),
                    pelR=(-8, -10 * c1, 0), chest=(-16 + 2 * c2, 8 * c1, 0), neck=(12, -6 * c1, 0), lookW=0.7,
                    rh=(0.3, 0.05 + 0.25 * max(0.0, swing), -0.2 - 0.35 * swing), relb=(0.15, -1, 0.5),
                    lh=(-0.3, 0.05 + 0.25 * max(0.0, -swing), -0.2 + 0.35 * swing), lelb=(-0.15, -1, 0.5))

    return cycle("Monk_Run", 36 / 60, (0.0, -RUN_SPEED), 0.36, 0.5, feet, body, "Run",
                 "Brawler's charge at %.1f studs/s (scale 1): hunched lean, fists pumping." % RUN_SPEED, pitch_off=-26.0)


def light1(T):
    # Flicker Jab: the lead fist snaps straight out on a short step, shoulder turned in to cover the chin.
    m = T["Unarmed_L1"]
    s, a = m["startup"], m["active"]
    keys = [
        (0, pose(), "linear"),
        (0.04, {"lh": (-0.26, 0.8, -1.02), "pelR": (0, -22, 0)}, "inout"),
        (s + a * 0.5, {"lh": (-0.08, 0.88, -2.3), "lelb": (-0.3, -1, 0.1), "pelR": (0, -44, 0), "chest": (-8, 6, 0),
                       "pel": (0.0, -0.33, -0.22), "lf": (-0.45, -0.85, 0, -14, 0), "rh": (0.32, 0.9, -0.52)}, "snap"),
        (s + a, {"lh": (-0.08, 0.88, -2.33)}, "linear"),
        (s + a + 0.05, {"lh": (-0.2, 0.84, -1.45), "pelR": (0, -34, 0), "pel": (0.0, -0.31, -0.08)}, "out"),
        (m["total"], pose(), "inout"),
    ]
    return attack("Monk_L1", "Unarmed_L1", keys, T, L, key="Light1", notes="Flicker Jab: lead-hand vertical fist, short step.")


def light2(T):
    # Snapping Cross: the rear heel turns out, the hips and shoulder drive the right fist down the centre line.
    m = T["Unarmed_L2"]
    s, a = m["startup"], m["active"]
    keys = [
        (0, pose(), "linear"),
        (0.045, {"rh": (0.44, 0.8, -0.42), "pelR": (0, -32, 0)}, "inout"),
        (s + a * 0.5, {"rh": (0.06, 0.9, -2.2), "relb": (0.3, -1, 0.1), "pelR": (0, 14, 0), "chest": (-10, 8, 0),
                       "pel": (0.0, -0.36, -0.36), "rf": (0.6, 0.5, 0, 30, -22), "lh": (-0.34, 0.88, -0.62)}, "snap"),
        (s + a, {"rh": (0.06, 0.9, -2.23)}, "linear"),
        (s + a + 0.06, {"rh": (0.3, 0.86, -1.3), "pelR": (0, -8, 0), "pel": (0.0, -0.33, -0.1)}, "out"),
        (m["total"], pose(), "inout"),
    ]
    return attack("Monk_L2", "Unarmed_L2", keys, T, R, key="Light2", notes="Snapping Cross: rear straight, heel turned, hips through.")


def light3(T):
    # Temple Hook: the lead arm locks into a horizontal hook and the whole body pivots on the lead foot, sweeping the
    # fist left to right across the facing at temple height.
    m = T["Unarmed_L3"]
    s, a = m["startup"], m["active"]
    keys = [
        (0, pose(), "linear"),
        (0.055, {"lh": (-0.95, 0.9, -0.95), "lelb": (-1, 0.4, 0.3), "pelR": (0, -46, 0), "chest": (-6, -4, 0)}, "inout"),
        (s, {"lh": (-0.7, 0.94, -1.5), "lelb": (-1, 0.25, 0.4), "pelR": (0, -30, 0)}, "snap"),
        (s + a * 0.5, {"lh": (-0.2, 0.95, -1.8), "lelb": (-0.8, 0.3, 0.6), "pelR": (0, -6, 0), "chest": (-8, 6, 0),
                       "pel": (0.0, -0.34, -0.18)}, "linear"),
        (s + a, {"lh": (0.15, 0.92, -1.45), "lelb": (-0.5, 0.4, 0.8), "pelR": (0, 8, 0), "chest": (-6, -6, 0)}, "linear"),
        (s + a + 0.06, {"lh": (0.3, 0.86, -1.1), "lelb": (-0.4, 0, 1), "pelR": (0, 4, 0)}, "out"),
        (m["total"], pose(), "inout"),
    ]
    return attack("Monk_L3", "Unarmed_L3", keys, T, L, key="Light3", notes="Temple Hook: horizontal lead hook, pivot on the lead foot.")


def light4(T):
    # Collapsing Palm: the right hand chambers at the hip while the left reaches out to measure, then a stomping step
    # drives the heel of the right hand forward as the left pulls back to the hip.
    m = T["Unarmed_L4"]
    s, a = m["startup"], m["active"]
    keys = [
        (0, pose(), "linear"),
        (0.06, {"rh": (0.5, 0.35, -0.05), "relb": (0.6, -0.4, 1), "rflex": -30, "pelR": (0, -40, 0), "pel": (0.0, -0.36, 0.14),
                "lh": (-0.12, 0.82, -1.55), "lelb": (-0.3, -1, 0)}, "inout"),
        (s + a * 0.5, {"rh": (0.1, 0.52, -2.35), "rflex": -58, "relb": (0.25, -1, 0.2), "pelR": (0, 16, 0), "chest": (-12, 6, 0),
                       "pel": (0.0, -0.5, -0.42), "lf": (-0.45, -1.02, 0, -10, 0), "rf": (0.6, 0.5, 0, 30, -16),
                       "lh": (-0.6, 0.22, 0.05), "lelb": (-0.6, -0.5, 1)}, "snap"),
        (s + a, {"rh": (0.1, 0.52, -2.38)}, "linear"),
        (s + a + 0.08, {"rh": (0.3, 0.6, -1.6), "rflex": -30, "pel": (0.0, -0.42, -0.25), "pelR": (0, 0, 0)}, "out"),
        (m["total"], pose(), "inout"),
    ]
    return attack("Monk_L4", "Unarmed_L4", keys, T, R, key="Light4", notes="Collapsing Palm: stomp step, palm-heel thrust, counter-pull.")


def heavy(T):
    # Iron Mountain Elbow: coil back onto the rear leg, then a long stomp into a deep horse stance drives the folded
    # right elbow through the centre line like a battering ram.
    m = T["Unarmed_Heavy"]
    s, a = m["startup"], m["active"]
    keys = [
        (0, pose(), "linear"),
        (0.18, {"rh": (0.7, 0.92, 0.45), "relb": (1, 0.3, 0.6), "pelR": (0, -55, 0), "chest": (-2, -8, 0), "pel": (0.0, -0.28, 0.28),
                "lh": (-0.45, 0.8, -1.0)}, "inout"),
        (0.2, {"lh": (-0.75, 0.25, -0.75), "lspace": 1.0}, "inout"),
        (s + a * 0.5, {"rh": (-0.25, 0.55, -1.3), "relb": (0.1, 0.15, -1), "rflex": 20, "pelR": (0, 38, 0), "chest": (-14, 18, 0),
                       "pel": (0.0, -0.55, -0.6), "lf": (-0.5, -1.1, 0, -12, 0), "rf": (0.6, 0.5, 0, 30, -10),
                       "lh": (-0.95, -0.55, 0.15), "lelb": (-0.8, -0.6, 0.6)}, "snap"),
        (s + a, {"rh": (-0.26, 0.55, -1.33)}, "linear"),
        (s + a + 0.12, {"rh": (0.2, 0.75, -0.9), "lh": (-0.55, 0.45, -0.85), "lspace": 1.0, "pel": (0.0, -0.5, -0.4), "pelR": (0, 10, 0), "chest": (-10, 10, 0)}, "out"),
        (m["total"], pose(), "inout"),
    ]
    return attack("Monk_Heavy", "Unarmed_Heavy", keys, T, ELBOW, key="Heavy",
                  notes="Iron Mountain Elbow: rear-leg coil, stomp into horse stance, folded elbow through the centre.")


def running(T):
    # Flying Knee: launch off the rear foot, both hands dragging an imagined head down as the right knee drives up
    # and through; land on the left foot.
    m = T["Unarmed_Running"]
    s, a = m["startup"], m["active"]
    keys = [
        (0, pose(), "linear"),
        (0.09, {"pel": (0.0, -0.46, 0.05), "rf": (0.5, 0.7, 0, 20, -30), "rh": (0.35, 1.02, -1.2), "lh": (-0.35, 1.02, -1.2),
                "relb": (0.6, -0.6, 0.4), "lelb": (-0.6, -0.6, 0.4), "pelR": (0, -10, 0)}, "inout"),
        (s + a * 0.5, {"pel": (0.0, 0.1, -1.1), "pelR": (0, 8, 0), "chest": (6, 0, 0), "rf": (0.38, -1.3, 1.35, 0, 70),
                       "rknee": (0, 0.6, -1), "lf": (-0.45, 0.25, 0.45, 0, -25), "rh": (0.3, 0.35, -1.0), "lh": (-0.3, 0.35, -1.0),
                       "relb": (0.8, 0, 0.6), "lelb": (-0.8, 0, 0.6)}, "snap"),
        (s + a, {"rf": (0.38, -1.3, 1.3, 0, 68)}, "linear"),
        (s + a + 0.1, {"pel": (0.0, -0.45, -0.3), "lf": (-0.45, -0.55, 0, -14, 0), "rf": (0.55, -0.1, 0.25, 10, 0), "chest": (-8, 6, 0),
                       "rh": (0.36, 0.8, -0.7), "lh": (-0.26, 0.8, -1.1)}, "out"),
        (m["total"], pose(), "inout"),
    ]
    return attack("Monk_Running", "Unarmed_Running", keys, T, KNEE, key="Running", feet_free=[(0.03, m["total"] - 0.03)],
                  notes="Flying Knee: rear-foot launch, two-hand drag, right knee through, land on the left foot.")


def art(T):
    # Sundering Qi Palm: hands circle down and gather at the waist, he sinks and draws breath, then both palm-heels
    # drive out on a stomp as one wall of force.
    m = T["Unarmed_Art"]
    s, a = m["startup"], m["active"]
    keys = [
        (0, pose(), "linear"),
        (0.12, {"rh": (0.5, 0.2, 0.15), "lh": (-0.5, 0.2, 0.15), "relb": (1, -0.3, 1), "lelb": (-1, -0.3, 1), "rflex": -20, "lflex": -20,
                "pel": (0.0, -0.5, 0.2), "pelR": (0, -6, 0), "chest": (8, 0, 0), "lf": (-0.5, -0.4, 0, -10, 0), "rf": (0.6, 0.5, 0, 30, 0)},
         "inout"),
        (0.2, {"pel": (0.0, -0.56, 0.22), "chest": (10, 0, 0)}, "inout"),
        (s + a * 0.5, {"rh": (0.28, 0.6, -2.05), "lh": (-0.28, 0.6, -2.05), "rflex": -60, "lflex": -60, "relb": (0.5, -1, 0),
                       "lelb": (-0.5, -1, 0), "pel": (0.0, -0.6, -0.55), "pelR": (0, 0, 0), "chest": (-14, 0, 0),
                       "lf": (-0.5, -1.0, 0, -8, 0), "rf": (0.6, 0.5, 0, 30, -10)}, "snap"),
        (s + a, {"rh": (0.28, 0.6, -2.08), "lh": (-0.28, 0.6, -2.08)}, "linear"),
        (s + a + 0.14, {"rh": (0.35, 0.7, -1.6), "lh": (-0.3, 0.7, -1.7), "rflex": -25, "lflex": -25, "pel": (0.0, -0.45, -0.35),
                        "chest": (-8, 4, 0)}, "out"),
        (m["total"], pose(), "inout"),
    ]
    return attack("Monk_Art", "Unarmed_Art", keys, T, R, key="WeaponArt",
                  notes="Sundering Qi Palm: gather and sink, double palm-heel on a stomp (hyperarmour, unblockable).")


# The Oath-Bound Monk's heavy in place of the elbow (Combat Systems batch 7, ecd28fee): Startup 92, Active 4 and
# Recovery 34 frames at the 1.4x tempo are 66, 3 and 24 ticks. The clip uses this row until the move reaches this
# branch's WeaponSchema; from then on timing.luau reports it, and the built timing must agree.
HANGING_PALM_ROW = {"kind": "Heavy", "startup": 66 / 60, "active": 3 / 60, "total": 93 / 60, "arc": 30, "reach": 4.2}


# The short hand (Combat's Unarmed_RaisedElbow, 46/4/50 frames at the 1.4x tempo): the same rise as the hanging palm, but it falls at once.
RAISED_ROW = {"kind": "Heavy", "startup": 33 / 60, "active": 3 / 60, "total": 72 / 60, "arc": 30, "reach": 4.2}
RISE = 0.3   # both hands rise alike until here (tools/test_monk_tells.py holds them to it)
# He leans to his left under it, so the right side stretches and the palm hangs half a head above his crown;
# the other hand presses down and wide, so from 25 studs he is one long diagonal.
UP = pose(pel=(0.06, -0.06, 0.16), pelR=(0, -34, 0), chest=(4, -6, 16), rh=(0.78, 2.4, 0.04), relb=(1, -0.25, 0.35), rflex=-28,
          lh=(-1.62, 0.02, -0.75), lelb=(-0.6, -0.6, 0.8), lflex=-30, look=(0, 0.9, -12), lookW=0.9)


def raised():
    """The first 0.3 s of both hands: a dip onto the rear leg, then one open hand goes up over the head, the other measures."""
    return [
        (0, pose(), "linear"),
        (0.09, {"pel": (0.02, -0.42, 0.14), "pelR": (0, -34, 0), "chest": (-9, -2, 0), "rh": (0.78, 0.28, -0.32), "relb": (1, -0.6, 0.5),
                "rflex": -10, "lh": (-0.75, 0.5, -1.35), "lflex": -25}, "inout"),
        (RISE - 0.05, dict(UP, rh=(0.78, 2.43, 0.07), pel=(0.06, -0.055, 0.17)), "out"),
        (RISE, UP, "settle"),
    ]


def falling(m, low):
    """The raised hand comes down in front of him as one weight: hips and lead foot first, the palm-heel arriving at full speed."""
    s, a = m["startup"], m["active"]
    down = {"pel": (0.0, low, -0.46), "pelR": (0, 20, 0), "chest": (-19, 6, 3), "lf": (-0.5, -1.08, 0, -10, 0), "rf": (0.6, 0.5, 0, 30, -12),
            "lh": (-1.2, -0.28, 0.2), "lelb": (-0.8, -0.5, 0.8), "lflex": 0, "look": (0, 0.4, -6)}
    hit = dict(down, rh=(0.08, 0.5, -2.3), relb=(0.5, -0.8, 0.3), rflex=-55)
    return [
        (s - 0.075, {"pel": (0.03, low * 0.55 - 0.1, -0.2), "pelR": (0, -14, 0), "chest": (0, 2, -2), "rh": (0.64, 1.78, -0.8), "relb": (1, -0.3, 0.2),
                     "lh": (-1.5, -0.2, -0.4), "lf": (-0.48, -0.95, 0, -12, 0)}, "in"),
        (s, hit, "in"),
        (s + a, dict(hit, rh=(0.08, 0.42, -2.3), pel=(0.0, low - 0.04, -0.48)), "linear"),
        (s + a + 0.1, dict(hit, rh=(0.12, 0.3, -2.12), rflex=-30, chest=(-21, 5, 3)), "settle"),
    ]


def short_hand(T):
    m = T.get("Unarmed_RaisedElbow", RAISED_ROW)
    for k in ("startup", "active", "total"):
        assert abs(m[k] - RAISED_ROW[k]) < 1e-5, "Unarmed_RaisedElbow %s is %.4f s: re-time the clip" % (k, m[k])
    s, a = m["startup"], m["active"]
    keys = raised() + [(RISE + 0.05, UP, "inout")] + falling(m, -0.5) + [
        (s + a + 0.22, {"lh": (-1.1, -0.4, -0.6)}, "inout"),
        (s + a + 0.34, {"rh": (0.42, 0.35, -1.25), "relb": (0.6, -1, 0.3), "rflex": 0, "lh": (-0.7, 0.05, -1.15), "pel": (0.0, -0.46, -0.2),
                        "pelR": (0, -8, 0), "chest": (-14, 8, 0)}, "inout"),
        (m["total"], pose(), "inout"),
    ]
    return Clip("Monk_ShortHand", m["total"], keys, priority="Action2", move="Unarmed_RaisedElbow", kind=m["kind"], contacts=[s],
                active=(s, a, m["arc"], m["reach"]), striker=R, slot="CorruptWanderingMonk.RaisedElbow",
                notes="Short hand: one hand rises over his head and falls at once. The first 0.3 s are the long hand's.")


def hanging_palm(T):
    # Hanging Palm (boss-storytelling 4.8): he sinks onto the rear leg, draws the right palm back to the hip and raises
    # the left hand before the sternum in a one-handed prayer, eyes on the player's chest. Then the hang: for half a
    # second nothing moves but the right wrist cocking. Then, over 0.24 s (Hesitant Moon's fall takes 0.3), the hips
    # turn through, the lead foot stamps into a low bow stance and the heel of the right hand drives into the chest,
    # arriving at full speed. Contact is the startup itself (TIMING_CONTRACT 7).
    m = T.get("Unarmed_HangingPalm", HANGING_PALM_ROW)
    for k in ("startup", "active", "total"):
        assert abs(m[k] - HANGING_PALM_ROW[k]) < 1e-5, "Unarmed_HangingPalm %s is %.4f s: re-time the clip" % (k, m[k])
    s, a = m["startup"], m["active"]
    held = {"lh": (-0.08, 0.22, -0.78), "lelb": (-0.7, -1, 0.2), "lflex": 60, "lspace": 1.0,   # prayer hand, torso space
            "look": (0, 0.6, -5), "lookW": 0.95}                                              # eyes on the chest, head still
    coiled = pose(pel=(0.0, -0.4, 0.16), pelR=(0, -44, 0), chest=(-4, 12, 0), rh=(0.72, -0.4, 0.12), relb=(0.45, -0.35, 1),
                  rflex=-35, **held)
    bow = {"pel": (0.0, -0.52, -0.38), "pelR": (0, 16, 0), "chest": (-12, 6, 0), "lf": (-0.5, -1.05, 0, -10, 0), **held}
    keys = [
        (0, pose(), "linear"),
        (0.3, dict(coiled, pel=(0.0, -0.42, 0.18), rh=(0.73, -0.42, 0.15)), "inout"),   # the gather, a hair past the hold
        (0.36, coiled, "settle"),                                                       # the hang
        (0.86, dict(coiled, rflex=-42), "inout"),                                       # still; only the wrist loads
        (s - 0.02, bow, "in"),                                     # the hips turn through and the lead foot stamps first
        (s, dict(bow, rh=(0.12, 0.55, -2.3), relb=(0.25, -1, 0.2), rflex=-60), "in"),   # the palm arrives at full speed
        (s + a, dict(bow, rh=(0.12, 0.55, -2.3)), "linear"),                            # and presses, still, for 3 ticks
        (s + a + 0.05, {"rh": (0.17, 0.56, -2.12)}, "settle"),
        (s + a + 0.15, dict(bow, rh=(0.36, 0.62, -1.4), relb=(0.35, -1, 0.3), rflex=-25, pelR=(0, -6, 0), chest=(-8, 8, 0),
                            pel=(0.0, -0.44, -0.22)), "out"),
        (m["total"], pose(), "inout"),
    ]
    return Clip("Monk_HangingPalm", m["total"], keys, priority="Action2", move="Unarmed_HangingPalm", kind=m["kind"],
                contacts=[s], active=(s, a, m["arc"], m["reach"]), striker=R, slot="CorruptWanderingMonk.HangingPalm",
                notes="Hanging Palm: palm drawn to the hip and held dead still, then a low bow-stance palm-heel to the chest.")


def long_hand(T):
    # The new Monk's hanging palm (the old Monk keeps hanging_palm): the same rise, and then it stays up. While it hangs he only sinks and leans over the lead foot, the
    # open palm turning to face the player, so the shape grows until it falls. Contact is the startup itself (TIMING_CONTRACT 7).
    m = T.get("Unarmed_HangingPalm", HANGING_PALM_ROW)
    for k in ("startup", "active", "total"):
        assert abs(m[k] - HANGING_PALM_ROW[k]) < 1e-5, "Unarmed_HangingPalm %s is %.4f s: re-time the clip" % (k, m[k])
    s, a = m["startup"], m["active"]
    keys = raised() + [
        (0.42, UP, "inout"),   # and it does not fall
        (0.92, dict(UP, pel=(0.06, -0.16, 0.24), chest=(8, -10, 20), rh=(0.74, 2.3, 0.12), rflex=-55, lh=(-1.66, -0.12, -0.62)), "inout"),
    ] + falling(m, -0.62) + [
        (s + a + 0.22, {"rh": (0.3, 0.4, -1.6), "rflex": -10, "lh": (-1.1, -0.4, -0.6), "pel": (0.0, -0.5, -0.3), "pelR": (0, 0, 0),
                        "chest": (-15, 8, 0)}, "inout"),
        (m["total"], pose(), "inout"),
    ]
    return Clip("Monk_LongHand", m["total"], keys, priority="Action2", move="Unarmed_HangingPalm", kind=m["kind"],
                contacts=[s], active=(s, a, m["arc"], m["reach"]), striker=R, slot="CorruptWanderingMonk.LongHand",
                notes="Long hand: one hand rises over his head and hangs there, then the whole body brings it down.")


# --------------------------------------------------------------------------------------------- stances (AsuraFoeStance)
def listening():
    # The listening hand: he comes up tall out of the guard, turns his left ear to the player and cups a hand behind it, the other
    # arm long and level behind him. Never both arms wide: that is his open chest (OpenBack, Last), which says the opposite.
    # He is following a sound, so the head goes on turning a little after it.
    b = pose(pel=(0.08, -0.12, 0.22), pelR=(0, -34, 0), chest=(4, -6, -8), neck=(-2, -20, 26), lookW=0.75,
             lh=(-0.82, 1.47, -0.40), lelb=(-1, -0.95, 0.35), lflex=15, rh=(1.98, 0.5, 0.3), relb=(0.6, -0.5, 1), rflex=-35,
             lf=(-0.5, -0.72, 0, -18, 0), rf=(0.55, 0.52, 0, 40, 0))
    k = [(0.0, b, "inout"),
         (0.8, dict(b, pel=(0.10, -0.18, 0.18), chest=(1, -4, -9), neck=(-2, -9, 30), lh=(-0.80, 1.42, -0.46), rh=(1.96, 0.42, 0.33)), "inout")]
    return Clip("Monk_Listening", 1.6, k, loop=True, priority="Action", slot="CorruptWanderingMonk.Listening",
                notes="Listening hand: tall, side-on, an ear turned to the player and a hand cupped behind it, the other arm long. Lights are turned aside.")


def reach():
    # He goes for the heavy he has heard: a long lunge, both open hands out to catch it at face height. Held on the last frame.
    k = [(0.0, pose(pel=(0.06, -0.26, 0.1), pelR=(0, -26, 0), chest=(-4, 0, 0), lh=(-1.2, 1.0, -1.55), rh=(1.2, 0.5, -0.7)), "linear"),
         (0.12, pose(pel=(0.0, -0.52, -0.5), pelR=(0, -4, 0), chest=(-20, 2, 0), neck=(12, 0, 0), lh=(-0.46, 1.26, -2.22), rh=(0.5, 0.92, -2.2),
                     lelb=(-1, -0.4, 0.2), relb=(1, -0.4, 0.2), lflex=-45, rflex=-45, lf=(-0.5, -1.08, 0, -10, 0), rf=(0.6, 0.5, 0, 30, -20)), "snap"),
         (0.5, {"lh": (-0.42, 1.22, -2.28), "rh": (0.46, 0.88, -2.24), "pel": (0.0, -0.55, -0.56)}, "settle")]
    return Clip("Monk_Reach", 0.5, k, loop=False, priority="Action2", slot="CorruptWanderingMonk.Reach",
                notes="Reach: lunges with both hands out to catch a heavy.")


def open_back():
    # A heavy has gone through his guard: arms thrown wide, chest open to the sky, two catching steps back, then a sag.
    front, rear = (-0.45, -0.55, 0, -14, 0), (0.6, 0.5, 0, 30, 0)
    lf, rf = (-0.5, 0.05, 0, -14, 0), (0.66, 1.2, 0, 34, 0)
    k = [(0.0, pose(rh=(0.14, 1.12, -0.72), lh=(-0.16, 1.05, -0.86), chest=(-12, 4, 0), neck=(10, 0, 0)), "linear"),
         (0.09, {"pel": (0.0, -0.24, 0.4), "pelR": (4, -14, 0), "chest": (24, -6, 6), "neck": (-24, 0, -8), "rh": (1.8, 0.75, 0.55), "lh": (-1.88, 0.8, 0.05),
                 "relb": (0.4, -1, 0.5), "lelb": (-0.4, -1, 0.5), "rflex": -30, "lflex": -30, "lookW": 0.3, "lf": front}, "snap"),
         (0.15, {"rf": rf, "lf": front}, "inout"),
         (0.24, {"pel": (0.1, -0.36, 0.72), "chest": (16, 8, -8), "neck": (-10, 8, 10), "rh": (1.7, 0.55, 0.3), "lh": (-1.68, 1.08, 0.1)}, "out"),
         (0.29, {"lf": lf}, "inout"),
         (0.42, {"pel": (-0.05, -0.62, 0.6), "pelR": (0, -18, 0), "chest": (-20, 4, 7), "neck": (12, 0, -6), "rh": (1.1, -0.55, -0.35),
                 "lh": (-1.25, -0.4, -0.3), "rflex": 0, "lflex": 0, "relb": (1, -0.2, 0.6), "lelb": (-1, -0.2, 0.6), "lf": lf, "rf": rf}, "inout"),
         (0.56, {"lf": front, "rf": rf}, "inout"),
         (0.58, {"pel": (0.0, -0.48, 0.3), "chest": (-13, 8, 0), "neck": (8, 0, 0), "rh": (0.6, 0.2, -0.5), "lh": (-0.55, 0.15, -0.8), "lookW": 0.8}, "inout"),
         (0.68, {"rf": rear}, "inout"),
         (0.7, pose(), "inout")]
    return Clip("Monk_OpenBack", 0.7, k, priority="Action3", slot="CorruptWanderingMonk.OpenBack",
                notes="Broken by a heavy: thrown open backwards, sags, recovers. Stretched over the opening (0.5 s).")


def open_over():
    # His blow, or his catch, met air: he falls past his own front foot, one arm swinging through, the back of his neck bare.
    lead, near, rear = (-0.5, -1.05, 0, -10, 0), (-0.45, -0.55, 0, -14, 0), (0.6, 0.5, 0, 30, 0)
    far = (0.72, -1.45, 0, 16, 0)
    k = [(0.0, pose(rh=(0.08, 0.42, -2.2), lh=(-0.95, -0.15, 0.1), pel=(0.0, -0.5, -0.48), chest=(-18, 6, 0), pelR=(0, 16, 0), lf=lead, rf=rear),
          "linear"),
         (0.12, {"pel": (-0.1, -0.62, -0.85), "pelR": (-12, 34, 0), "chest": (-34, 18, 6), "neck": (22, 0, 8), "rh": (-0.9, -0.62, -1.8), "relb": (0.6, 0.3, 1),
                 "lh": (-1.8, 0.45, 0.2), "lelb": (-0.6, 0.6, 0.6), "lflex": -30, "lookW": 0.15}, "out"),
         (0.2, {"rf": far}, "inout"),
         (0.28, {"pel": (0.12, -0.82, -1.05), "pelR": (-14, 30, 0), "chest": (-40, 14, -6), "neck": (26, 0, -6), "rh": (-0.35, -1.35, -1.7),
                 "lh": (-1.5, 0.1, -0.35)}, "inout"),
         (0.4, {"rf": far}, "inout"),
         (0.46, {"pel": (0.06, -0.7, -0.75), "chest": (-30, 6, 4), "neck": (16, 0, 4), "rh": (0.55, -0.85, -1.35), "lh": (-0.95, -0.75, -1.35)}, "inout"),
         (0.55, {"rf": rear, "lf": lead}, "inout"),
         (0.6, {"pel": (0.0, -0.46, -0.2), "pelR": (0, -6, 0), "chest": (-14, 8, 0), "neck": (8, 0, 0), "rh": (0.5, 0.2, -0.85), "lh": (-0.55, 0.15, -1.3),
                "lookW": 0.8}, "inout"),
         (0.69, {"lf": near}, "inout"),
         (0.7, pose(), "inout")]
    return Clip("Monk_OpenOver", 0.7, k, priority="Action3", slot="CorruptWanderingMonk.OpenOver",
                notes="Dodged or baited: topples past his front foot, neck bare, scrambles up. Stretched over the opening (0.7 to 0.9 s).")


# --------------------------------------------------------------------------- what he does while a warned blow is still coming
def bead_lead():
    # Beads: he drops low and steps in behind both palms, pressed together before the face. The jab opens out of it.
    k = [(0.0, pose(), "linear"),
         (0.1, {"pel": (0.0, -0.5, 0.06), "pelR": (0, -24, 0), "chest": (-6, 6, 0), "neck": (6, 0, 0), "rh": (0.42, 0.42, -0.95), "lh": (-0.42, 0.5, -1.1),
                "rflex": -20, "lflex": -20, "lf": (-0.45, -0.75, 0.3, -10, 14)}, "linear"),    # weight onto the rear leg, lead foot up
         (0.2, {"pel": (0.0, -0.68, -0.14), "pelR": (0, -14, 0), "chest": (-16, 4, 0), "neck": (12, 0, 0), "rh": (0.14, 0.74, -0.98), "lh": (-0.12, 0.76, -1.06),
                "relb": (1, -0.25, 0.1), "lelb": (-1, -0.25, 0.1), "rflex": -35, "lflex": -35, "lf": (-0.44, -0.95, 0, -10, 0), "rf": (0.6, 0.5, 0, 30, 0)}, "in"),
         (0.27, {"pel": (0.0, -0.75, -0.24), "rf": (0.57, 0.42, 0.16, 28, -18)}, "linear"),   # the rear foot follows, off the ground
         (0.33, {"pel": (0.0, -0.8, -0.3), "chest": (-21, 0, 0), "rf": (0.55, 0.3, 0, 26, -16)}, "out"),
         (0.417, {"pel": (0.0, -0.76, -0.3), "chest": (-19, -3, 0), "rh": (0.16, 0.62, -0.84), "lh": (-0.12, 0.66, -0.96)}, "inout")]
    return Clip("Monk_BeadLead", 0.417, k, priority="Action", slot="CorruptWanderingMonk.LightLead",
                notes="Beads: a low step in, palms together, in the 0.417 s before each palm.")


def knee_lead():
    # Flying knee: he dives into the run with both arms swept back, head down. Arms and chest only; the run carries the legs.
    k = [(0.0, pose(), "linear"),
         (0.06, {"rh": (0.7, 0.0, -0.95), "lh": (-0.62, 0.0, -1.25), "rspace": 0.0, "lspace": 0.0}, "in"),   # down past the hips, not through the shoulders
         (0.13, {"rh": (1.25, -0.6, -0.2), "lh": (-1.25, -0.6, -0.3), "rspace": 0.0, "lspace": 0.0}, "linear"),
         (0.22, {"chest": (-34, 0, 0), "neck": (26, 0, 0), "rh": (1.3, -0.3, 0.72), "lh": (-1.3, -0.3, 0.72), "relb": (0.8, 0.5, 0.5), "lelb": (-0.8, 0.5, 0.5),
                 "rflex": -25, "lflex": -25, "rspace": 1.0, "lspace": 1.0, "pel": (0, -0.4, -0.1), "pelR": (-6, 0, 0)}, "out"),
         (0.283, {"chest": (-38, 0, 0), "rh": (1.24, -0.18, 0.88), "lh": (-1.24, -0.18, 0.88)}, "inout")]
    return Clip("Monk_KneeLead", 0.283, k, priority="Action", mask=UPPER, slot="CorruptWanderingMonk.RunningLead",
                notes="Flying knee: head down, both arms swept back, while the run carries him in.")


def art_lead():
    # Sundering palm: both arms sweep out and up in one wide ring before the gather, so the red warning has a body behind it.
    k = [(0.0, pose(), "linear"),
         (0.2, {"pel": (0.0, -0.18, 0.12), "pelR": (0, -4, 0), "chest": (10, 0, 0), "rh": (1.35, 2.12, -0.15), "lh": (-1.35, 2.12, -0.15), "relb": (0.6, -1, 0.4),
                "lelb": (-0.6, -1, 0.4), "rflex": -30, "lflex": -30}, "out"),
         (0.367, {"pel": (0.0, -0.4, 0.18), "chest": (8, 0, 0), "rh": (1.35, 0.7, -0.1), "lh": (-1.35, 0.7, -0.1)}, "in")]
    return Clip("Monk_ArtLead", 0.367, k, priority="Action", slot="CorruptWanderingMonk.WeaponArtLead",
                notes="Sundering palm: a wide ring of the arms before he gathers.")


def guard():
    # Forearms stacked in front of the face, chin tucked, hunched: upper body only so he can still step.
    g = {"rh": (0.14, 1.12, -0.72), "lh": (-0.16, 1.05, -0.86), "relb": (0.3, -1, -0.2), "lelb": (-0.3, -1, -0.2),
         "chest": (-12, 4, 0), "neck": (10, 0, 0), "rflex": 10, "lflex": 10}
    keys = [(0.0, pose(**g), "inout"), (0.8, pose(**dict(g, chest=(-13, 5, 0), rh=(0.14, 1.1, -0.7))), "inout")]
    return Clip("Monk_Guard", 1.6, keys, loop=True, priority="Action", mask=UPPER, slot="CorruptWanderingMonk.Guard",
                notes="Forearm guard, upper body only.")


def guard_impact():
    g = {"rh": (0.14, 1.12, -0.72), "lh": (-0.16, 1.05, -0.86), "relb": (0.3, -1, -0.2), "lelb": (-0.3, -1, -0.2),
         "chest": (-12, 4, 0), "neck": (10, 0, 0), "rflex": 10, "lflex": 10}
    keys = [(0.0, pose(**g), "linear"),
            (0.06, pose(**dict(g, chest=(4, 0, 0), neck=(-6, 0, 0), rh=(0.16, 1.2, -0.45), lh=(-0.18, 1.12, -0.55))), "snap"),
            (0.32, pose(**g), "settle")]
    return Clip("Monk_GuardImpact", 0.32, keys, priority="Action2", mask=UPPER, slot="CorruptWanderingMonk.GuardImpact",
                notes="Blocked blow drives the forearms back into the face, then he re-settles.")


def hit_light():
    keys = [(0.0, pose(), "linear"),
            (0.06, {"chest": (10, -14, 6), "neck": (-14, -18, 0), "pel": (0.0, -0.3, 0.2), "rh": (0.45, 0.7, -0.4),
                    "lh": (-0.45, 0.66, -0.7)}, "snap"),
            (0.18, {"chest": (2, 2, 2), "neck": (-4, -6, 0)}, "out"),
            (0.36, pose(), "inout")]
    return Clip("Monk_Hit_Light", 0.36, keys, priority="Action3", slot="CorruptWanderingMonk.Hitstun_Light",
                notes="Head snaps back and away, guard knocked open, back in the guard.")


def hit_heavy():
    keys = [(0.0, pose(), "linear"),
            (0.08, {"chest": (18, -8, 0), "neck": (-18, 0, 0), "pel": (0.0, -0.3, 0.45), "rh": (0.55, 0.45, -0.3), "lh": (-0.55, 0.45, -0.35),
                    "relb": (1, -0.5, 0.3), "lelb": (-1, -0.5, 0.3), "lf": (-0.45, -0.2, 0, -14, 0)}, "snap"),
            (0.3, {"chest": (-22, 6, 0), "neck": (12, 0, 0), "pel": (0.0, -0.55, 0.5), "rh": (0.5, -0.2, -0.8), "lh": (-0.55, -0.25, -0.75),
                   "rf": (0.6, 0.85, 0, 30, 0)}, "inout"),
            (0.5, {"chest": (-10, 8, 0), "neck": (6, 0, 0), "pel": (0.0, -0.4, 0.25)}, "out"),
            (0.7, pose(), "inout")]
    return Clip("Monk_Hit_Heavy", 0.7, keys, priority="Action3", slot="CorruptWanderingMonk.Hitstun_Heavy", feet_free=[(0.0, 0.7)],
                notes="Rocked back off the lead foot, doubles over, a step back, recovers the guard.")


def stance_broken():
    # Posture broken: dazed, guard dropped, knees soft, swaying, head lolling.
    b = {"pel": (0.0, -0.55, 0.2), "pelR": (0, -10, 0), "chest": (-24, 0, 4), "neck": (18, 0, 6), "rh": (0.55, -0.25, -0.35),
         "lh": (-0.55, -0.3, -0.25), "relb": (1, 0, 0.5), "lelb": (-1, 0, 0.5), "rflex": -10, "lflex": -10, "lookW": 0.2,
         "lf": (-0.5, -0.3, 0, -10, 0), "rf": (0.55, 0.3, 0, 20, 0)}
    keys = [(0.0, pose(**b), "inout"),
            (0.8, pose(**dict(b, chest=(-20, 4, -4), neck=(14, 4, -8), pel=(0.04, -0.6, 0.2))), "inout")]
    return Clip("Monk_StanceBroken", 1.6, keys, loop=True, priority="Action4", slot="CorruptWanderingMonk.StanceBroken",
                notes="Posture break: dazed sway with the guard dropped, the punish window.")


def death():
    # Knees give out under him while the arms go slack and the head drops; EnemyDissolve then topples the body forward.
    keys = [(0.0, pose(), "linear"),
            (0.12, {"chest": (14, 0, 0), "neck": (-16, 0, 0), "pel": (0.0, -0.3, 0.2), "rh": (0.6, 0.4, -0.3), "lh": (-0.6, 0.4, -0.4),
                    "lookW": 0.3}, "snap"),
            (0.55, {"chest": (-30, 0, 6), "neck": (30, 0, 10), "pel": (0.0, -1.05, 0.1), "rh": (0.55, -0.9, -0.3),
                    "lh": (-0.55, -0.95, -0.2), "relb": (1, 0, 0.3), "lelb": (-1, 0, 0.3), "rflex": -20, "lflex": -20, "lookW": 0.0,
                    "lf": (-0.45, -0.55, 0, -14, -40), "rf": (0.55, 0.5, 0, 25, -60), "lknee": (0, -0.3, -1), "rknee": (0, -0.3, -1)},
             "inout"),
            (0.9, {"chest": (-40, 0, 8), "neck": (35, 0, 12), "pel": (0.0, -1.2, 0.05)}, "settle")]
    return Clip("Monk_Death", 0.9, keys, priority="Action4", slot="CorruptWanderingMonk.Death", feet_free=[(0.0, 0.9)],
                notes="Knees buckle and the head drops; held on its last frame while the body topples and burns away.")


def library():
    T = C.timing()
    return [idle(), move(), walk(), run(), light1(T), light2(T), light3(T), light4(T), heavy(T), running(T), art(T), hanging_palm(T), guard(),
            guard_impact(), hit_light(), hit_heavy(), stance_broken(), death(), long_hand(T), short_hand(T), listening(), reach(), open_back(), open_over(),
            bead_lead(), knee_lead(), art_lead()]
