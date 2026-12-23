"""The bare-hand moves, one builder each, drawn for the locked-on fight camera (behind the right shoulder, 10 studs back).

Each move is the thing its name promises, and each is told apart by its outline: the jab goes out over the right shoulder,
the cross past the left ear, the hook leaves the body on the right, the palm turns the whole stance, the elbow leads with the
back, the knee leaves the ground, the art plants. A string hands over at the first frame of recovery, so a cut starts from
where the one before it ends. Contact is startup + active / 2, as in every other family; timing always comes from the move.
"""
import numpy as np

UP, FORWARD = (0, 1, 0), (0, 0, -1)


def fist(hand, along=FORWARD, thumb=UP, elbow=(1, -0.5, 0.3)):
    """Right fist centred at `hand`, knuckles `along`, thumb side toward `thumb`."""
    a = np.asarray(along, float)
    a = a / np.linalg.norm(a)
    return {"grip": tuple(np.asarray(hand, float) + 0.158 * a), "dir": tuple(thumb), "edge": tuple(-a), "relb": elbow}


def left(hand, along=FORWARD, back=(-1, 0, 0), elbow=(-1, -0.5, 0.3)):
    """Left hand centred at `hand`, fingers `along`, the back of the hand toward `back`."""
    return {"lh": tuple(hand), "lfing": tuple(along), "lpalm": tuple(back), "lelb": elbow}


def palm(hand, elbow=(1, -0.6, 0.2)):
    """Right palm heel: fingers up, palm to the front."""
    return fist(hand, (0, 0.85, -0.5), (-1, 0, 0), elbow)


def left_palm(hand, elbow=(-1, -0.6, 0.2)):
    return left(hand, (0, 0.85, -0.5), (0, 0.4, 1), elbow)


def body(yaw, lean, drop, forward=0.0, side=0.0, roll=0.0):
    """Hips lead and the chest follows; lean > 0 is into the blow, yaw > 0 brings the right shoulder forward."""
    return {"pelR": (-lean * 0.7, yaw * 0.6, 0), "chest": (-lean * 0.3, yaw * 0.4, roll), "pel": (side, -drop, -forward)}


def turned(yaw, point):
    """`point` of the unturned body (from between the hips, before the drop), carried round with a body turned by `yaw`."""
    a = np.radians(yaw)
    x, y, z = point
    return np.array([x * np.cos(a) + z * np.sin(a), y, -x * np.sin(a) + z * np.cos(a)])


def guard(yaw, drop=0.45, forward=0.0, side=0.0, hands="LR"):
    """Fists at the chin of a body turned by `yaw`, so a guard never sinks into the chest."""
    at = np.array([side, -drop, -forward])
    ahead = lambda x: tuple(turned(yaw, (x, 0.5, -1)))
    out = {}
    if "L" in hands:
        out.update(left(at + turned(yaw, (-0.38, 1.05, -1.0)), ahead(0.1), tuple(turned(yaw, (-1, 0, 0))), tuple(turned(yaw, (-1, -0.8, 0.2)))))
    if "R" in hands:
        out.update(fist(at + turned(yaw, (0.42, 1.05, -0.95)), ahead(-0.1), UP, tuple(turned(yaw, (1, -0.8, 0.2)))))
    return out


def jab(ready, m):
    s, a, total = m["startup"], m["active"], m["total"]
    return [(0, ready, "linear"),
            (0.035, {**fist((0.62, 0.2, -0.86), elbow=(1, -0.2, 0.7)), **body(-8, 0, 0.36, -0.1, 0.05), **guard(-8, 0.36, -0.1, 0.05, "L")}, "settle"),
            (s, {**fist((0.5, 0.78, -2.5)), **body(52, 12, 0.46, 0.5, -0.4, 8), "rf": (0.35, -1.3, 0, -10, 0), **guard(40, 0.46, 0.5, -0.4, "L")}, "snap"),
            (s + a + 0.017, {**fist((0.5, 0.78, -2.52)), "rf": (0.35, -1.3, 0, -10, 0)}, "linear"),
            (s + a + 0.07, {**fist((0.9, 0.45, -1.4), elbow=(1, -0.5, 0.3)), **body(24, 6, 0.42, 0.2, -0.15, 4)}, "out"),
            (total, ready, "inout")]


def cross(ready, m):
    s, a, total = m["startup"], m["active"], m["total"]
    start = {**ready, **fist((0.5, 0.78, -2.5)), **body(45, 10, 0.45, 0.45, -0.35, 6), **guard(40, 0.45, 0.45, -0.35, "L"), "rf": (0.35, -1.3, 0, -10, 0)}
    return [(0, start, "linear"),
            (0.035, {**left((-0.95, 0.55, -0.2), elbow=(-1, -0.3, 0.7)), **fist((0.75, 0.6, -1.0)), **body(40, 4, 0.42, 0.3, -0.1)}, "settle"),
            (s - 0.035, left((-1.0, 0.62, -0.75), elbow=(-1, -0.3, 0.6)), "linear"),
            # He slips to the outside of his own blow; the right fist is pulled home to the ribs, so the left arm is the loud one.
            (s, {**left((-1.3, 0.98, -2.6)), **fist((1.25, -0.5, 0.35), (0.3, -0.1, -1), elbow=(0.3, 0.1, 1)), **body(-50, 14, 0.52, 0.62, 0.35, -6),
                   "lf": (-0.7, 0.45, 0, 12, -18)}, "linear"),
            (s + a + 0.017, {**left((-1.3, 0.98, -2.65)), "rf": (0.35, -1.3, 0, -10, 0)}, "linear"),
            (s + a + 0.07, {**left((-1.0, 0.8, -1.35)), **fist((1.3, 0.0, -0.35), elbow=(1, -0.3, 0.8)), **body(-30, 6, 0.46, 0.35, 0.2, -3)}, "out"),
            (total, ready, "inout")]


def hook(ready, m):
    s, a, total = m["startup"], m["active"], m["total"]
    hit = s + a * 0.5
    start = {**ready, **left((-1.3, 0.98, -2.6)), **fist((1.25, -0.47, 0.3), (0.3, -0.1, -1), elbow=(0.3, 0.1, 1)), **body(-47, 13, 0.51, 0.6, 0.33, -6), "rf": (0.35, -1.3, 0, -10, 0),
             "lf": (-0.7, 0.45, 0, 12, -18)}
    return [(0, start, "linear"),
            (0.03, left((-1.45, 0.85, -1.75), elbow=(-1, -0.6, 0.2)), "linear"),
            (0.055, {**fist((1.95, 0.6, -0.25), (0.4, 0.1, -1), elbow=(1, 0.5, 0.6)), **body(-42, 2, 0.6, 0.2, 0.2)}, "settle"),
            # Elbow level with the fist, the arm one bent bar that the hips swing round.
            (s, {**fist((1.75, 0.95, -0.95), (-0.3, 0, -1), elbow=(1, 0.6, 0.4)), **body(0, 8, 0.55, 0.4, 0.0, 6), **guard(0, 0.55, 0.4, 0.0, "L")}, "in2"),
            (hit, {**fist((1.35, 1.0, -1.55), (-0.8, 0, -0.7), elbow=(1, 0.6, 0.0)), **body(28, 10, 0.55, 0.45, -0.1, 8), **guard(24, 0.55, 0.45, -0.1, "L")}, "linear"),
            (s + a, {**fist((0.35, 1.0, -1.85), (-1, 0, -0.1), elbow=(1, 0.6, -0.4)), **body(50, 10, 0.55, 0.45, -0.15, 8), "rf": (0.35, -1.3, 0, -10, 0)}, "linear"),
            (s + a + 0.05, {**fist((-0.75, 0.85, -1.4), (-1, 0, 0.4), elbow=(0.8, 0.5, -0.8)), **body(72, 6, 0.55, 0.4, -0.2, 6), **left((-1.35, 0.35, 0.4), (-0.4, 0.2, -1))}, "out"),
            (total, ready, "inout")]


def collapsing_palm(ready, m):
    s, a, total = m["startup"], m["active"], m["total"]
    hit = s + a * 0.5
    start = {**ready, **fist((-0.65, 0.85, -1.4), (-1, 0, 0.3), elbow=(0.8, 0.5, -0.8)), **body(66, 6, 0.55, 0.4, -0.2, 6), **left((-1.3, 0.35, 0.35), (-0.4, 0.2, -1)),
             "rf": (0.35, -1.3, 0, -10, 0), "lf": (-0.7, 0.45, 0, 12, 0)}
    lunge = {"lf": (-0.6, -1.75, 0, 6, 0), "rf": (0.75, 0.55, 0, -48, 0)}
    return [(0, start, "linear"),
            (0.06, {**left_palm((-0.8, 0.05, -0.3), elbow=(-0.6, -0.3, 1)), **fist((0.15, 0.45, -1.3), (-0.6, 0.5, -0.6), elbow=(1, 0.3, -0.2)), **body(48, -4, 0.42, 0.1, 0.0)}, "settle"),
            # The stance changes feet under him: left foot stamps through, left palm drives, the right fist is pulled home to the hip.
            (hit - 0.035, fist((0.65, 0.05, -0.85), (0.2, 0.1, -1), elbow=(1, -0.3, 0.6)), "linear"),
            (hit, {**left_palm((0.45, 0.75, -3.05)), **fist((0.95, -0.55, -0.1), (0.5, 0, -0.85), elbow=(0.2, 0, 1)), **body(-48, 16, 0.8, 0.95, -0.3, -2), **lunge}, "snap"),
            (s + a, left_palm((0.45, 0.75, -3.09)), "linear"),
            (s + a + 0.08, {**left_palm((0.45, 0.71, -3.0)), **fist((0.95, -0.57, -0.12), (0.5, 0, -0.85), elbow=(0.2, 0, 1)), **body(-46, 14, 0.84, 0.92, -0.3, -2), **lunge}, "out"),
            (total - 0.055, {**fist((1.05, 0.02, -0.85), (0, 0.3, -1), elbow=(1, -0.7, 0.3)), **body(-8, 6, 0.55, 0.3, 0.05, -2)}, "linear"),
            (total, ready, "inout")]


def mountain_elbow(ready, m):
    s, a, total = m["startup"], m["active"], m["total"]
    hit = s + a * 0.5
    deep = {"rf": (-0.2, -1.9, 0, 24, 0), "lf": (-1.0, 0.6, 0, 58, 0)}
    return [(0, ready, "linear"),
            (0.11, {**fist((1.45, 0.95, 0.25), (-0.4, 1, -0.2), (0, 0.2, -1), elbow=(1, 0.3, 0.8)), **left_palm((-0.35, 0.75, -1.35)), **body(-42, -4, 0.35, -0.3, 0.15),
                    "rf": (0.55, 0.05, 0, -20, 0)}, "inout"),
            (0.2, {**fist((1.5, 1.15, 0.4), (-0.4, 1, -0.1), (0, 0.2, -1), elbow=(1, 0.4, 0.8)), **left_palm((-0.3, 0.72, -1.25)), **body(-56, -6, 0.48, -0.42, 0.2)}, "inout"),
            # The arm folds shut and stays shut: the stamp, the hips and the turned back do the hitting.
            (s - 0.035, {**fist((0.75, 0.2, -1.05), (-0.8, 0.5, -0.5), (0.2, 1, 0), elbow=(1, 0.5, -0.4)), **left((-1.25, -0.75, -0.1), (0, -0.7, -0.7), elbow=(-0.3, 0, 1))}, "in2"),
            (hit, {**fist((0.45, 0.36, -1.95), (-0.95, 0.1, -0.1), (0, 1, 0), elbow=(1, 0.7, -0.5)), **left((-1.65, -1.35, 0.55), (-0.2, -0.9, 0.3), (-1, 0, 0), elbow=(-0.3, 0, 1)),
                   **body(40, 14, 0.85, 0.85, -0.5, 4), **deep}, "snap"),
            (s + a, {**fist((0.45, 0.34, -2.0), (-0.95, 0.1, -0.1), (0, 1, 0), elbow=(1, 0.7, -0.5)), **body(42, 15, 0.87, 0.9, -0.5, 4)}, "linear"),
            (s + a + 0.1, {**fist((0.45, 0.33, -1.97), (-0.95, 0.1, -0.1), (0, 1, 0), elbow=(1, 0.7, -0.5)), **body(41, 14, 0.88, 0.87, -0.5, 4), **deep}, "out"),
            (s + a + 0.19, {**fist((0.35, 0.2, -1.6), (-0.3, 0.3, -1), elbow=(1, -0.2, 0)), **left((-1.2, -0.35, -0.7), (0, 0, -1), elbow=(-0.3, -0.8, 0.6)), **body(28, 8, 0.55, 0.4, -0.25, 2)}, "linear"),
            (total, ready, "inout")]


def flying_knee(ready, m):
    s, a, total = m["startup"], m["active"], m["total"]
    hit = s + a * 0.5
    return [(0, ready, "linear"),
            (0.08, {**fist((0.95, 1.35, -1.0), (-0.2, 0.7, -1), elbow=(1, 0, 0.2)), **left((-0.85, 1.2, -1.1), (0.1, 0.5, -1), elbow=(-1, -0.4, 0.5)), **body(-14, 14, 0.72, 0.15, 0.0),
                    "rf": (0.6, 0.75, 0.16, -10, -35), "lf": (-0.45, -0.35, 0, 10, 0)}, "inout"),
            (0.135, left((-1.45, 1.05, -0.9), (-0.2, 0.1, -1), elbow=(-1, -0.2, 0.6)), "linear"),
            # Off the ground: the right knee is the highest, furthest thing, the left leg trails, both hands rip down past the hips.
            (hit, {**fist((1.4, 0.85, -0.8), (0.5, -0.5, 0.5), (0, 0.3, -1), elbow=(0.6, 0.5, 0.8)), **left((-1.75, 0.35, -0.1), (-0.2, -0.8, 0.3), (-1, 0, 0.2), elbow=(-1, 0.3, 0.9)),
                   **body(38, -6, -0.6, 0.75, -0.75, 6), "rf": (1.05, -1.5, 2.25, -6, -40), "rknee": (0.8, 0.9, -1), "lf": (-0.95, 0.9, 0.75, 14, -60)}, "snap"),
            (s + a, {**body(40, -8, -0.58, 0.85, -0.75, 6), "rf": (1.05, -1.62, 2.25, -6, -40), "lf": (-0.95, 0.9, 0.72, 14, -60)}, "linear"),
            (s + a + 0.05, fist((1.6, 0.7, -0.6), (0.2, 0, -1), elbow=(1, 0, 0.6)), "linear"),
            (s + a + 0.1, {**guard(20, 0.75, 0.4, hands="L"), **fist((1.2, 0.5, -1.15), (0, 0.4, -1), elbow=(1, -0.6, 0.4)), **body(20, 10, 0.75, 0.4, 0.0), "rf": (0.5, -0.9, 0, -8, 0), "rknee": (0.1, 0, -1), "lf": (-0.75, 0.6, 0, 40, 0)}, "inout"),
            (total, ready, "inout")]


def qi_palm(ready, m):
    s, a, total = m["startup"], m["active"], m["total"]
    hit = s + a * 0.5
    planted = {"rf": (0.55, -1.95, 0, 0, 0), "lf": (-0.75, 0.7, 0, 55, 0)}
    return [(0, ready, "linear"),
            # Both arms open wide of the body and sweep down: the breath in.
            (0.09, {**palm((1.95, 0.95, -0.45), elbow=(0.5, -1, 0.3)), **left_palm((-1.8, 0.95, -0.45), elbow=(-0.5, -1, 0.3)), **body(-6, -8, 0.3, -0.15)}, "inout"),
            (0.16, {**palm((1.5, -0.12, -0.05), elbow=(0.7, -0.1, 1)), **left_palm((-0.15, -0.1, -0.75)), **body(-44, 4, 0.85, -0.2, 0.15), "rf": (0.55, -0.35, 0, -14, 0)}, "inout"),
            (0.2, {**palm((1.15, 0.0, -0.95), elbow=(0.8, -0.3, 1)), **left_palm((-1.25, -0.05, -1.15), elbow=(-0.8, -0.2, 0.6))}, "linear"),
            (hit, {**palm((0.62, 0.3, -3.2)), **left_palm((-1.75, 0.3, 0.3), elbow=(-0.4, 0.2, 1)), **body(50, 15, 0.98, 0.75, -0.2, 4), **planted}, "snap"),
            (s + a, {**palm((0.62, 0.3, -3.25)), **body(52, 16, 1.0, 0.78, -0.2, 4)}, "linear"),
            (s + a + 0.14, {**palm((0.62, 0.27, -3.18)), **left_palm((-1.75, 0.25, 0.3), elbow=(-0.4, 0.2, 1)), **body(50, 15, 1.03, 0.75, -0.2, 4), **planted}, "out"),
            (total, ready, "inout")]
