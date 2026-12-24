"""The Chain Scythe moves, one builder each, drawn for the locked-on fight camera.

The sickle stays in the right fist and never leaves it. The left hand throws the chain: the client draws the chain from the
right fist through the left hand to the weight, and swings the weight along the server's own sweep (HeavyFx.luau, left to
right at chest height), so each move is told apart by how the body throws it and how it takes the weight on the way back:
a lash off the back foot, a slam from overhead, a hammer throw leaning away, a cast and a haul, a low skid, a full turn.
The body leans against the chain whenever the weight is far out. No blade path is checked: the server's scythe hits use a
reach and an arc, not the clip.
"""
import numpy as np

from fists import body, left, turned
from sais import right

STEP = {"rf": (0.45, -1.35, 0, -10, 0)}


def cast(hand, along, elbow=(-1, -0.5, 0.3)):
    """Left fist on the chain at `hand`, the chain running out of it toward `along`."""
    return left(hand, along, (0, 1, 0.2), elbow)


def slung(yaw, drop, out=1.15, up=-0.75, back=-0.35, point=(0.15, 0.25, -1), forward=0.0, side=0.0):
    """The sickle arm hanging long at his right side, carried round by the body as it turns."""
    at = turned(yaw, (out, up, back)) + np.array([side, -drop + 0.45, -forward])
    return right(tuple(at), tuple(turned(yaw, point)), (0, 1, 0.3), tuple(turned(yaw, (1, -0.3, 0.6))))


REAPED = {**cast((0.1, 0.62, -2.4), (0.6, 0, -0.8), (-1, 0.2, -0.2)), **right((1.3, -1.1, 0.3), (0.15, 0.1, -1)), **body(-38, -4, 0.74, 0.1, -0.1), "rf": (0.4, -1.32, 0, -8, 0), "lf": (-0.75, 0.6, 0, 50, 0)}
SLAMMED = {**cast((0.05, 0.15, -2.5), (0.35, -0.7, -0.6), (-1, 0.1, 0.0)), **right((1.6, 0.0, 0.0), (0.7, 0.4, -0.55)), **body(-34, 28, 0.95, 0.6, 0.08), "rf": (0.35, -1.85, 0, -8, 0), "lf": (-0.8, 0.7, 0, 55, 0)}


def reaping_arc(ready, m):
    s, a, total = m["startup"], m["active"], m["total"]
    e = s + a
    wide = {"rf": (0.4, -1.32, 0, -8, 0), "lf": (-0.75, 0.6, 0, 50, 0)}
    drag = {**cast((-1.5, -0.1, 0.35), (-0.6, -0.1, 0.8), (-1, -0.2, 0.8)), **slung(38, 0.45), **body(38, 2, 0.45, -0.1, 0.1)}
    return [(0, ready, "linear"),
            # He drags the weight back behind the left hip, then the whole left side goes round with it.
            (0.05, drag, "inout"), (0.08, {**drag, **body(42, 0, 0.48, -0.12, 0.12)}, "linear"),
            (s, {**cast((-1.6, 0.5, -1.1), (-0.7, 0.05, -0.7), (-1, 0.1, 0.4)), **right((1.15, -1.0, -0.15), (0.1, 0.15, -1)), **body(16, 4, 0.6, 0.15, 0.0), **wide}, "in2"),
            (e, REAPED, "linear"),
            (e + 0.075, {**cast((0.6, 0.5, -2.0), (0.9, -0.1, -0.4), (-0.9, 0.3, -0.5)), **right((1.3, -1.1, 0.45), (0.2, 0.1, -1)), **body(-52, -8, 0.8, 0.05, -0.1), **wide}, "out"),
            (total, ready, "inout")]


def weighted_crescent(ready, m):
    s, a, total = m["startup"], m["active"], m["total"]
    e = s + a
    high = {**cast((-1.3, 2.2, -0.65), (-0.4, 0.9, 0.2), (-1, 0.3, 0.1)), **slung(24, 0.3, 1.35, -0.45, -0.6, (0.5, 0.3, -0.85)), **body(24, -8, 0.2, 0.1, -0.05), "rf": (0.4, -1.2, 0.2, -8, 0), "lf": (-0.75, 0.55, 0, 48, 0)}
    return [(0, {**ready, **REAPED}, "linear"),
            # He rises under it and carries it over his head, then drops his whole weight with it, into the floor.
            (0.055, {**cast((-0.6, 1.8, -1.35), (0.2, 1, 0), (-1, 0.2, -0.3)), **right((1.45, -0.75, -0.25), (0.35, 0.2, -0.9)), **body(-8, -2, 0.42, 0.25, 0.0), "rf": (0.4, -1.3, 0.08, -8, 0), "lf": (-0.75, 0.6, 0, 50, 0)}, "inout"),
            (s - 0.03, high, "inout"),
            (s, {**cast((-1.0, 1.95, -1.25), (-0.2, 0.5, -0.8), (-1, 0.3, 0.0)), **body(10, 6, 0.42, 0.25, 0.0), "rf": (0.38, -1.55, 0.12, -8, 0)}, "linear"),
            (e, SLAMMED, "linear"),
            (e + 0.055, {**SLAMMED, **cast((0.15, -0.3, -2.45), (0.4, -0.8, -0.5), (-1, 0.1, 0.0)), **body(-40, 30, 1.02, 0.62, 0.1)}, "out"),
            (e + 0.09, {**SLAMMED, **cast((0.15, -0.33, -2.42), (0.4, -0.8, -0.5), (-1, 0.1, 0.0)), **body(-40, 30, 1.03, 0.62, 0.1)}, "linear"),
            (total, ready, "inout")]


def chain_reversal(ready, m):
    s, a, total = m["startup"], m["active"], m["total"]
    e = s + a
    # Feet wide and level: a hammer thrower's stance, hips low, the head and shoulders hung back off the chain.
    wide = {"rf": (0.95, -0.75, 0, -35, 0), "lf": (-1.05, 0.15, 0, 30, 0)}
    return [(0, {**ready, **SLAMMED}, "linear"),
            (0.03, right((1.5, -0.1, -0.5), (0.65, 0.3, -0.7)), "linear"),
            (0.065, {**cast((-0.85, -0.05, -1.25), (-0.8, -0.3, -0.2)), **right((1.3, -0.15, -0.95), (0.55, 0.15, -0.85)), **body(26, 12, 0.85, 0.2, 0.0), "rf": (0.8, -1.05, 0.12, -25, 0), "lf": (-0.95, 0.35, 0, 40, 0)}, "linear"),
            (s, {**cast((-1.4, 0.1, -0.7), (-0.9, 0.1, -0.2), (-0.8, -0.4, 0.7)), **right((0.15, -0.2, -1.5), (0.4, 0.65, -0.65)), **body(56, -2, 0.88, 0.0, 0.1), **wide}, "linear"),
            (e, {**cast((0.0, 0.5, -1.75), (0.4, 0.1, -0.9), (-0.9, -0.3, -0.2)), **right((0.75, 0.15, -1.35), (0.5, 0.65, -0.55)), **body(-2, -14, 0.92, -0.05, -0.1), **wide}, "linear"),
            # Both fists on it as it passes: the weight goes on, and drags him round after it.
            (e + 0.05, {**cast((0.75, 0.6, -1.35), (0.9, 0.15, -0.2), (-0.7, -0.4, -0.6)), **right((1.28, 0.1, -0.2), (0.7, 0.6, -0.4)), **body(-34, -18, 0.98, -0.2, -0.25, -6), **wide}, "out"),
            (e + 0.14, {**cast((1.0, 0.4, -0.85), (0.9, -0.1, 0.4), (-0.6, -0.5, -0.6)), **right((1.3, -0.15, 0.2), (0.7, 0.45, -0.4)), **body(-58, -14, 0.95, -0.1, -0.3, -8), **wide, "lf": (-1.05, 0.15, 0.05, 20, -20)}, "out"),
            (total, ready, "inout")]


def distant_snare(ready, m):
    s, a, total = m["startup"], m["active"], m["total"]
    go = s - 0.16  # HeavyFx throws the chain here (Heavy.Throw), and it is out at `s`
    back = {"rf": (0.45, -0.75, 0, -10, 0), "lf": (-0.7, 0.75, 0, 50, 0)}
    lunge = {"rf": (0.4, -1.75, 0, -6, 0), "lf": (-0.75, 0.65, 0, 55, 0)}
    whirl = lambda deg: cast((-1.2 + 0.22 * np.cos(np.radians(deg)), 2.3, -0.5 + 0.22 * np.sin(np.radians(deg))), (0, 1, 0), (-1, 0.1, 0.2))
    n = 4
    thrown = {**cast((-0.8, 1.15, -2.45), (0.05, 0, -1), (-1, -0.1, 0.0)), **right((1.3, -0.85, 0.15), (0.3, 0.4, -0.8)), **body(-40, 14, 0.8, 0.55, 0.05), **lunge}
    return [(0, ready, "linear"),
            # Two turns over the head, sitting back on the rear leg, then the arm goes with the chain.
            (0.08, {**whirl(180), **slung(22, 0.5), **body(22, -6, 0.5, -0.15, 0.05), **back}, "inout"),
            *[(0.08 + (go - 0.11) * i / n, {**whirl(180 + 135 * i), **slung(22 + 4 * i, 0.5), **body(22 + 4 * i, -6 - i, 0.5 + 0.03 * i, -0.15 - 0.03 * i, 0.05 + 0.03 * (-1) ** i), **back}, "linear") for i in range(1, n + 1)],
            (go, {**cast((-1.3, 1.45, 0.35), (-0.3, 0.5, 0.8), (-1, 0.2, 0.6)), **slung(46, 0.6), **body(46, -10, 0.62, -0.3, 0.1), "rf": (0.45, -1.1, 0.25, -8, 12), "lf": back["lf"]}, "inout"),
            (s - 0.09, thrown, "in2"),
            (s + 0.017, {**thrown, **cast((-0.78, 1.12, -2.6), (0.05, 0, -1), (-1, -0.1, 0.0)), **body(-46, 16, 0.84, 0.62, 0.05)}, "linear"),
            # Bitten. Everything goes backward: hips first, arm after, the front leg a brace. The hauling hand ends high and wide of
            # his left shoulder, so the taut line shows past him from behind.
            (s + 0.07, {**cast((-1.05, 1.0, -1.9), (0.1, 0.0, -1), (-1, -0.2, 0.2)), **right((1.2, -0.45, -0.5), (0.4, 0.6, -0.5)), **body(-14, -8, 0.95, 0.15, 0.0), **lunge}, "in2"),
            (s + 0.18, {**cast((-1.6, 0.7, -0.15), (0.2, 0.0, -1), (-1, 0.1, 0.8)), **right((0.8, 0.0, -1.0), (0.5, 0.75, -0.3)), **body(48, -24, 1.05, -0.2, 0.0, 4), **lunge}, "snap"),
            (s + 0.29, {**cast((-1.65, 0.6, 0.0), (0.2, 0.0, -1), (-1, 0.1, 0.8)), **right((0.8, -0.02, -0.98), (0.5, 0.75, -0.3)), **body(52, -21, 1.03, -0.2, 0.0, 4)}, "linear"),
            (total, ready, "inout")]


def pursuing_reap(ready, m):
    s, a, total = m["startup"], m["active"], m["total"]
    e = s + a
    skid = {"rf": (0.35, -1.45, 0, -6, 0), "lf": (-0.75, 0.95, 0.08, 45, -30)}
    trail = lambda y, z: cast((-1.45, y, z), (-0.35, -0.35, 0.9), (-1, -0.2, 0.7))
    return [(0, ready, "linear"),
            # Two running strides with the weight dragging along the floor behind him, then the skid throws it.
            (0.1, {**trail(-0.35, 0.35), **slung(10, 0.45), **body(10, 20, 0.45, 0.25), "rf": (0.4, 0.55, 0.35, -5, -45), "lf": (-0.45, -1.05, 0, 5, 0)}, "inout"),
            (0.2, {**trail(-0.45, 0.45), **slung(22, 0.55), **body(22, 18, 0.55, 0.25), "rf": (0.4, -0.35, 0.6, -5, -15), "lf": (-0.5, -0.25, 0, 12, 0)}, "linear"),
            (0.31, {**trail(-0.35, 0.55), **slung(38, 0.65), **body(38, 10, 0.65, 0.15), "rf": (0.4, -1.3, 0.3, -5, 14), "lf": (-0.6, 0.45, 0, 30, -8)}, "linear"),
            (s - 0.05, {**cast((-1.6, 0.1, 0.6), (-0.7, 0.0, 0.7), (-1, 0.0, 0.8)), **slung(56, 0.95), **body(56, 2, 0.95, -0.05, 0.05), **skid}, "inout"),
            (s, {**cast((-1.55, 0.05, -0.95), (-0.8, 0, -0.6), (-1, -0.1, 0.5)), **slung(30, 1.1), **body(30, 2, 1.1, 0.05, 0.0), **skid}, "in2"),
            (e, {**cast((0.45, 0.05, -2.0), (0.7, 0.05, -0.7), (-1, 0.1, -0.2)), **right((1.45, -0.75, 0.55), (0.4, 0.1, -0.9)), **body(-44, -10, 1.12, 0.05, -0.05), **skid}, "linear"),
            # He leans back off the weight and the front heel is the brake.
            (e + 0.09, {**cast((1.05, 0.1, -1.35), (0.95, 0.1, 0.0), (-0.8, 0.2, -0.6)), **right((1.4, -0.75, 0.75), (0.45, 0.1, -0.85)), **body(-64, -14, 1.12, 0.05, -0.1), **skid}, "out"),
            (e + 0.18, {**cast((0.85, 0.05, -1.25), (0.8, 0.1, -0.4), (-0.8, 0.0, -0.4)), **right((1.4, -0.75, 0.65), (0.4, 0.1, -0.9)), **body(-54, -10, 1.02, 0.05, -0.05), **skid}, "linear"),
            (total, ready, "inout")]


def spun(yaw, drop, lean, u, pivot=(0.12, -0.25)):
    """One moment of the orbit: he turns on a planted right foot, the chain arm straight out, the sickle folded in behind it, and
    the whole body tipped away from the weight."""
    at = lambda *p: tuple(turned(yaw, p))
    down = np.array([0, -drop, 0])
    lx, _, lz = at(-0.95, 0, 0.35)
    return {**cast(tuple(down + turned(yaw, (-1.95, 0.95, -0.45))), at(-1, 0.05, -0.1), at(-0.3, -0.6, 0.8)),
            **right(tuple(down + turned(yaw, (0.95, 0.0, -0.75))), at(0.2, 0.6, -0.8), at(0, 0.3, 1), at(1, -0.5, 0.2)),
            "pelR": (0, yaw, -lean * 0.6), "chest": (2, -8, -lean * 0.4), "pel": (0, -drop, 0), "lookW": 0.0,
            "rf": (*pivot, 0, yaw - 8, 0), "lf": (lx, lz, 0.42 * np.sin(np.pi * min(1, max(0, (u - 0.1) / 0.85))) ** 0.7, yaw + 30, 0)}


def reapers_orbit(ready, m):
    s, a, total = m["startup"], m["active"], m["total"]
    e = s + a
    first, last = s - 0.1, e + 0.2
    n = max(8, round((last - first) * 60))
    turn = lambda u: 34 - 394 * (u - 0.55 * np.sin(2 * np.pi * u) / (2 * np.pi))
    round_ = {**ready, "pelR": (ready["pelR"][0], ready["pelR"][1] - 360, 0), "rf": (*ready["rf"][:3], ready["rf"][3] - 360, 0), "lf": (*ready["lf"][:3], ready["lf"][3] - 360, 0)}
    return [(0, ready, "linear"),
            # No whirl: he sinks and coils, and the weight is drawn low round his left to lie behind him.
            (0.1, {**cast((-1.5, -0.1, -0.7), (-0.8, -0.4, -0.3)), **slung(18, 0.5), **body(18, 4, 0.5, 0.0, 0.05)}, "inout"),
            (0.2, {**cast((-1.7, 0.0, -0.3), (-0.8, -0.35, 0.2)), **slung(28, 0.62), **body(28, 0, 0.62, -0.03, 0.05), "rf": (0.3, -0.4, 0.14, -10, 0)}, "linear"),
            (0.28, {**cast((-1.8, 0.1, -0.1), (-0.8, -0.3, 0.5)), **slung(36, 0.72), **body(36, -4, 0.72, -0.05, 0.05), "rf": (0.12, -0.25, 0, 20, 0)}, "inout"),
            *[(first + (last - first) * i / n, spun(turn(i / n), 0.66 + 0.18 * np.sin(np.pi * i / n), 15 * np.sin(np.pi * i / n), i / n), "linear") for i in range(1, n + 1)],
            (last + 0.1, {"rf": (0.3, -0.45, 0.14, -368, 0)}, "linear"),
            (total, round_, "inout")]
