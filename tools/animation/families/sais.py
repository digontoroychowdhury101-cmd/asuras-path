"""The Twin Shadow Sai moves, one builder each, drawn for the locked-on fight camera. Both blades work in every one.

The right blade's place on the server's hit frames is fixed (PATH, the published clips' own path, which the server's hits are
baked from), so each move is told apart by what surrounds it: the left blade, the height of the body and where the cut ends.
The hand may still roll about the blade there; the hilt and the point do not move.
"""
import numpy as np

from fists import body, turned

# Move -> the right hand on each server tick of the active frames: (grip, blade direction, thumb side).
PATH = {
    "Light1": [
        ((-0.5726, -0.1316, -0.9547), (-0.6756, -0, -0.7373), (0.7373, -0, -0.6756)),
        ((-0.0968, -0.1352, -1.35), (-0.2592, -0.0038, -0.9658), (0.9652, -0.037, -0.2589)),
        ((0.6188, -0.1478, -1.373), (0.268, -0, -0.9634), (0.9634, -0, 0.268)),
        ((1.201, -0.15, -1.005), (0.6756, 0, -0.7373), (0.7373, -0, 0.6756)),
    ],
    "Light2": [
        ((-0.5149, -0.303, -0.9204), (-0.6555, -0.2419, -0.7154), (0.7373, -0, -0.6756)),
        ((-0.0968, -0.2207, -1.35), (-0.2519, -0.0761, -0.9648), (0.9676, -0.0368, -0.2497)),
        ((0.6188, -0.07, -1.373), (0.2598, 0.1278, -0.9572), (0.965, 0.0008, 0.2621)),
        ((1.201, 0.06, -1.005), (0.6526, 0.2588, -0.7121), (0.7373, -0, 0.6756)),
    ],
    "Light3": [
        ((-0.5216, -0.3186, -0.8944), (-0.6593, -0.2181, -0.7195), (0.7373, -0, -0.6756)),
        ((-0.0713, -0.2122, -1.254), (-0.2532, -0.069, -0.9649), (0.9672, -0.037, -0.2512)),
        ((0.5954, -0.0778, -1.278), (0.2614, 0.1152, -0.9583), (0.9647, 0.0006, 0.2632)),
        ((1.137, 0.039, -0.9356), (0.6569, 0.2334, -0.7169), (0.7373, -0, 0.6756)),
    ],
    "Light4": [
        ((-0.6212, 0.436, -0.9835), (-0.6246, 0.3811, -0.6816), (0.7373, -0, -0.6756)),
        ((-0.0968, 0.261, -1.35), (-0.2407, 0.1101, -0.9643), (0.9685, -0.0376, -0.2461)),
        ((0.6188, -0.0222, -1.373), (0.2473, -0.202, -0.9477), (0.9674, -0.0032, 0.2531)),
        ((1.201, -0.236, -1.005), (0.6172, -0.4067, -0.6735), (0.7373, 0, 0.6756)),
    ],
    "Heavy": [
        ((-0.7137, -0.4764, -0.4134), (-0.8297, -0.4695, -0.302), (0.342, -0, -0.9397)),
        ((-0.5115, -0.438, -0.8335), (-0.618, -0.3186, -0.7187), (0.7555, 0.0119, -0.655)),
        ((0.0267, -0.242, -1.248), (-0.1534, -0.0323, -0.9876), (0.9882, 0.0008, -0.1535)),
        ((0.5337, -0.0583, -1.249), (0.2112, 0.1825, -0.9602), (0.9765, 0.0045, 0.2157)),
        ((1.078, 0.1366, -0.8375), (0.6058, 0.4076, -0.6832), (0.7429, 0.0175, 0.6692)),
        ((1.446, 0.27, -0.4244), (0.8138, 0.5, -0.2962), (0.342, -0, 0.9397)),
    ],
    "Running": [
        ((-0.8032, -0.0861, -0.4518), (-0.9397, -0, -0.342), (0.342, -0, -0.9397)),
        ((-0.6194, -0.1558, -0.9472), (-0.6819, -0.0111, -0.7314), (0.7315, -0, -0.6819)),
        ((-0.0078, -0.1513, -1.418), (-0.1768, -0.0023, -0.9842), (0.9843, -0, -0.1768)),
        ((0.5683, -0.149, -1.419), (0.2393, -0, -0.971), (0.971, 0, 0.2393)),
        ((1.187, -0.1457, -0.9517), (0.6979, -0, -0.7162), (0.7162, -0, 0.6979)),
        ((1.605, -0.15, -0.4822), (0.9397, -0, -0.342), (0.342, -0, 0.9397)),
    ],
    "WeaponArt": [
        ((-0.9259, -0.1203, -0.4698), (-0.9397, -0, -0.342), (0.342, 0, -0.9397)),
        ((-0.6194, -0.1558, -0.9472), (-0.6819, -0.0111, -0.7314), (0.7315, -0, -0.6819)),
        ((-0.0078, -0.1513, -1.418), (-0.1768, -0.0023, -0.9842), (0.9843, -0, -0.1768)),
        ((0.5683, -0.149, -1.419), (0.2393, -0, -0.971), (0.971, -0, 0.2393)),
        ((1.187, -0.1457, -0.9517), (0.6979, -0, -0.7162), (0.7162, -0, 0.6979)),
        ((1.605, -0.15, -0.4822), (0.9397, -0, -0.342), (0.342, -0, 0.9397)),
    ],
}
FORWARD = (0, 0, -1)


def right(hand, point, thumb=(0, 1, 0.1), elbow=(1, -0.5, 0.4)):
    return {"grip": tuple(hand), "dir": tuple(point), "edge": tuple(thumb), "relb": elbow}


def left(hand, point, thumb=(0, 1, 0.1), elbow=(-1, -0.5, 0.4)):
    """Left sai: hand centred at `hand`, blade toward `point`."""
    d, up = np.asarray(point, float), np.asarray(thumb, float)
    d = d / np.linalg.norm(d)
    up = up - d * np.dot(up, d)
    up = up / np.linalg.norm(up)
    return {"lh": tuple(hand), "lfing": tuple(-up), "lpalm": tuple(np.cross(up, d)), "lelb": elbow}


def on_path(key, m, keys):
    s, n = m["startup"], len(PATH[key]) - 1
    ticks = [s + m["active"] * i / n for i in range(n + 1)]
    fixed = ("grip", "dir", "edge")
    keys = [(t, {k: v for k, v in c.items() if not (k in fixed and s - 1e-6 <= t <= ticks[-1] + 1e-6)}, e) for t, c, e in keys]
    return keys + [(t, dict(zip(fixed, p)), "linear" if i else "in2") for i, (t, p) in enumerate(zip(ticks, PATH[key]))]


def ends(key):
    """Where a string's last cut leaves the right hand."""
    return dict(zip(("grip", "dir", "edge"), PATH[key][-1]))


STEP = {"rf": (0.45, -1.35, 0, -10, 0)}


def fang(ready, m):
    s, a, total = m["startup"], m["active"], m["total"]
    e = s + a
    return on_path("Light1", m, [
        (0, ready, "linear"),
        # Drops under the guard with the left blade trailing low behind like a wing.
        (0.045, {**right((-0.45, -0.3, -0.75), (-0.9, 0.05, -0.4)), **left((-1.35, -0.25, -0.1), (-0.7, 0.1, -0.7)), **body(42, 6, 0.6, 0.05)}, "inout"),
        (s, {**left((-1.75, -0.15, 0.25), (-0.8, 0.25, 0.6)), **body(36, 16, 0.88, 0.25, 0.1), "rf": (0.35, -1.7, 0, -10, 0)}, "snap"),
        (e, {**left((-1.85, 0.1, -0.1), (-0.9, 0.3, -0.2)), **body(-14, 18, 0.95, 0.4, 0.15), "rf": (0.35, -1.7, 0, -10, 0), "lf": (-0.75, 0.75, 0, 50, 0)}, "linear"),
        (e + 0.055, {**right((1.8, 0.0, -0.4), (0.95, 0.12, -0.3)), **left((-1.75, 0.15, -0.45), (-0.8, 0.2, -0.6)), **body(-34, 14, 0.85, 0.5, 0.15)}, "out"),
        (total, ready, "inout")])


def flurry(ready, m):
    s, a, total = m["startup"], m["active"], m["total"]
    e = s + a
    return on_path("Light2", m, [
        (0, {**ready, **ends("Light1"), **left((-1.85, 0.1, -0.1), (-0.9, 0.3, -0.2)), **body(-14, 18, 0.95, 0.4, 0.15), "rf": (0.35, -1.7, 0, -10, 0), "lf": (-0.75, 0.75, 0, 50, 0)}, "linear"),
        # The left blade comes first, high and across; the right slips under it and opens.
        (0.045, {**right((0.35, -0.6, -0.8), (-0.35, -0.12, -1)), **left((-0.75, 0.95, -1.7), (0.0, 0.1, -1)), **body(-18, 8, 0.5, 0.45, 0.0)}, "linear"),
        (s, {**left((0.4, 0.75, -1.95), (0.95, 0.1, -0.3), (0, 0.3, 1), elbow=(-1, -0.2, -0.3)), **body(12, 6, 0.38, 0.35, -0.1, 6), "rf": (0.35, -1.1, 0, -10, 0)}, "snap"),
        (e, {**left((0.25, 0.85, -1.8), (0.9, 0.35, -0.1), (0, 0.3, 1), elbow=(-1, -0.2, -0.3)), **body(-22, 4, 0.3, 0.35, -0.3, 10), "rf": (0.35, -1.1, 0, -10, 0), "lf": (-0.75, 0.6, 0, 40, 0)}, "linear"),
        (e + 0.05, {**right((1.6, 0.45, -0.1), (0.8, 0.55, 0.1)), **left((-0.4, 0.55, -1.75), (0.6, 0.4, -0.6), elbow=(-1, -0.2, -0.3)), **body(-40, 2, 0.3, 0.25, -0.25, 6)}, "out"),
        (total, ready, "inout")])


def talon(ready, m):
    s, a, total = m["startup"], m["active"], m["total"]
    e = s + a
    return on_path("Light3", m, [
        (0, {**ready, **ends("Light2"), **left((0.25, 0.85, -1.8), (0.9, 0.35, -0.1), (0, 0.3, 1), elbow=(-1, -0.2, -0.3)), **body(-22, 4, 0.3, 0.35, -0.3, 10), "rf": (0.35, -1.1, 0, -10, 0)}, "linear"),
        # Both blades drop to the left hip, one behind the other, then tear apart and up.
        (0.045, {**right((0.35, -0.75, -0.8), (-0.5, -0.15, -0.9)), **left((-0.85, -0.2, -1.25), (-0.1, 0.1, -1)), **body(8, 12, 0.72, 0.2, -0.05)}, "inout"),
        (s, {**left((-1.25, -0.9, -0.9), (-0.5, -0.1, -0.9)), **body(24, 14, 0.8, 0.3, 0.0), **STEP}, "in2"),
        (e, {**left((-1.35, 1.3, -0.95), (-0.4, 1, -0.25), (0, 0.3, 1)), **body(-8, -2, 0.42, 0.25, 0.0), **STEP, "lf": (-0.7, 0.45, 0.1, 36, -22)}, "linear"),
        (e + 0.05, {**right((1.55, 1.45, -0.55), (0.55, 0.95, -0.1), elbow=(1, -0.3, 0.6)), **left((-1.5, 1.75, -0.55), (-0.45, 1, -0.05), (0, 0.1, 1), elbow=(-1, -0.3, 0.6)), **body(-8, -7, 0.24, 0.2), "rf": (0.45, -1.15, 0, -10, 0), "lf": (-0.7, 0.4, 0.14, 36, -28)}, "out"),
        (total, ready, "inout")])


def falling(ready, m):
    s, a, total = m["startup"], m["active"], m["total"]
    e = s + a
    deep = {"rf": (0.35, -1.85, 0, -8, 0), "lf": (-0.8, 0.7, 0, 55, 0)}
    return on_path("Light4", m, [
        (0, {**ready, **ends("Light3"), **left((-1.35, 1.3, -0.95), (-0.4, 1, -0.25), (0, 0.3, 1)), **body(-8, -2, 0.42, 0.25), **STEP, "lf": (-0.7, 0.45, 0.1, 36, -22)}, "linear"),
        # One blade, then the other, and the body drops with each: the left falls last, from over the head.
        (0.045, {**right((0.35, 0.9, -0.85), (-0.3, 0.75, -0.6)), **left((-1.0, 1.95, -0.45), (-0.1, 1, 0.25), (0, -0.25, 1), elbow=(-1, 0.2, 0.2)), **body(26, -4, 0.22, 0.2), "rf": (0.42, -1.0, 0.15, -8, 0), "lf": (-0.7, 0.4, 0.1, 40, -25)}, "inout"),
        (s, {**left((-0.95, 2.25, -0.4), (0.05, 0.9, 0.45), (0, -0.45, 0.9), elbow=(-1, 0.4, 0.1)), **body(38, 0, 0.35, 0.35), "rf": (0.4, -1.4, 0.1, -8, 0), "lf": (-0.75, 0.55, 0.05, 48, -12)}, "snap"),
        (s + a / 2, left((-0.95, 2.1, -0.8), (0.05, 1, -0.05), (0, 0.05, 1), elbow=(-1, 0.4, 0.1)), "linear"),
        (e, {**left((-1.0, 1.6, -1.45), (0.0, 0.7, -0.75), (0, 0.75, 0.7), elbow=(-1, 0.4, 0.1)), **body(-6, 16, 0.72, 0.55, 0.0), **deep}, "linear"),
        (e + 0.05, {**right((1.65, -0.55, 0.1), (0.9, -0.3, 0.3)), **left((-1.15, -0.3, -2.6), (-0.3, -0.5, -1)), **body(-32, 24, 1.0, 0.65, 0.1), **deep}, "snap"),
        (e + 0.085, {**right((1.65, -0.55, 0.15), (0.9, -0.3, 0.3)), **left((-1.1, -0.45, -2.6), (-0.28, -0.55, -1)), **body(-34, 24, 1.02, 0.65, 0.1), **deep}, "linear"),
        (total, ready, "inout")])


def launch(ready, m):
    s, a, total = m["startup"], m["active"], m["total"]
    e = s + a
    crouch = {"rf": (0.5, -1.0, 0, -10, 0), "lf": (-0.7, 0.5, 0, 45, 0)}
    return on_path("Heavy", m, [
        (0, ready, "linear"),
        # Sinks to the heels with both blades wound behind the left hip, then the legs throw everything upward.
        (0.17, {**right((-0.5, -0.52, -0.55), (-0.95, -0.1, -0.15)), **left((-1.5, -1.05, 0.3), (-0.6, 0.05, 0.8)), **body(46, 14, 1.0, 0.1, -0.05), **crouch}, "inout"),
        (0.25, {**right((-0.66, -0.5, -0.2), (-0.97, -0.3, 0.05)), **left((-1.35, -1.2, 0.35), (-0.6, 0.0, 0.8)), **body(54, 12, 1.05, 0.0, -0.05), **crouch}, "inout"),
        (s, {**left((-1.15, -1.35, -0.05), (-0.5, -0.05, -0.85)), **body(48, 8, 0.7, 0.15, -0.05), **crouch}, "in2"),
        (e, {**left((-0.6, 1.75, -1.15), (0.0, 0.9, -0.5), elbow=(-1, 0.1, -0.2)), **body(-14, -6, -0.35, 0.6, -0.05), "rf": (0.5, -0.8, 0.5, -8, -30), "lf": (-0.65, 0.2, 0.42, 30, -50)}, "linear"),
        (e + 0.035, right((1.72, 0.9, -0.12), (0.75, 0.75, 0.1), elbow=(1, -0.2, 0.5)), "linear"),
        (e + 0.08, {**right((1.35, 2.3, -0.55), (0.35, 1, 0.05), elbow=(1, 0.1, 0.4)), **left((-0.75, 2.75, -0.45), (-0.05, 1, 0.1), elbow=(-1, 0.2, 0.2)), **body(-20, -12, -0.75, 0.5, -0.05),
                    "rf": (0.55, -0.95, 1.8, -8, -45), "rknee": (0.3, 0.6, -1), "lf": (-0.65, 0.55, 0.9, 20, -70)}, "out"),
        (e + 0.15, {**right((1.45, 1.75, -0.6), (0.5, 0.9, -0.2)), **left((-1.1, 2.0, -0.6), (-0.3, 0.9, -0.3)), **body(-14, -4, -0.5, 0.4, 0.0), "rf": (0.5, -0.85, 1.15, -8, -30), "rknee": (0.2, 0.3, -1),
                    "lf": (-0.7, 0.5, 0.55, 30, -45)}, "in2"),
        (e + 0.23, {**right((1.05, -0.4, -0.8), (0.4, 0.1, -1)), **left((-0.95, -0.35, -0.8), (-0.3, 0.1, -1)), **body(-2, 14, 0.75, 0.2, 0.0), "rf": (0.45, -0.7, 0, -8, 0), "lf": (-0.75, 0.55, 0, 40, 0)}, "in2"),
        (total, ready, "inout")])


def pursuit(ready, m):
    s, a, total = m["startup"], m["active"], m["total"]
    e = s + a
    low = {"rf": (0.3, -1.85, 0, -8, 0), "lf": (-0.7, 1.0, 0.08, 40, -30)}
    return on_path("Running", m, [
        (0, ready, "linear"),
        # Runs in under the enemy's reach, both blades streaming behind, and cuts through at the knee-bend.
        (0.13, {**right((1.35, -0.6, 0.35), (0.45, -0.1, 1)), **left((-1.35, -0.6, 0.35), (-0.45, -0.1, 1)), **body(4, 22, 0.8, 0.3), "rf": (0.4, 0.5, 0.3, -5, -40), "lf": (-0.45, -1.1, 0.24, 5, 12)}, "inout"),
        (0.2, right((1.25, -0.55, -0.75), (0.2, 0.0, -1)), "linear"),
        (0.232, right((0.2, -0.45, -1.1), (-0.7, 0.0, -0.7)), "linear"),
        (0.275, {**right((-0.68, -0.08, -0.32), (-1, 0.0, -0.12)), **left((-1.45, 0.65, 0.7), (-0.6, 0.35, 0.8), elbow=(-1, 0.8, 0.5)), **body(58, 8, 0.85, 0.0), "rf": (0.35, -1.1, 0.5, -8, 15), "lf": (-0.6, 0.1, 0, 20, 0)}, "inout"),
        (s, {**left((-1.5, 0.6, 0.6), (-0.7, 0.4, 0.6), elbow=(-1, 0.8, 0.5)), **body(54, 14, 0.9, 0.2, 0.0), **low, "relb": (1, -0.8, 0.5)}, "snap"),
        (e, {**left((-1.6, 0.35, 0.2), (-0.8, 0.45, 0.3)), **body(-24, 24, 1.12, 0.5, 0.05), **low, "relb": (1, -0.8, 0.5)}, "linear"),
        # The left blade follows through the same opening.
        (e + 0.08, {**right((1.75, 0.15, 0.1), (0.9, 0.35, 0.4)), **left((-0.1, -0.2, -3.1), (0.5, 0.0, -0.9), (0, 0.5, 1)), **body(-50, 24, 1.12, 0.6, 0.05), **low}, "snap"),
        (e + 0.14, {**right((1.75, 0.2, 0.15), (0.9, 0.35, 0.4)), **left((0.45, -0.15, -2.8), (0.95, 0.05, -0.4), (0, 0.5, 1)), **body(-54, 22, 1.1, 0.58, 0.05), **low}, "out"),
        (total, ready, "inout")])


def spun(yaw, drop, reach, lift=0.0, lag=0.0, trail=-10.0, pivot=(0.45, -0.55, 0.0)):
    """One moment of the closing spin: the stance and both arms thrown wide, all carried round by `yaw`. `lag` is how
    far the right arm still trails the turn, `trail` how far the chest does, in degrees; `pivot` is the right foot, which
    the left whips round."""
    hand = lambda *p: tuple(turned(yaw + lag, p))
    at = lambda *p: tuple(turned(yaw, p))
    foot = lambda x, z, toe: (at(x, 0, z)[0], at(x, 0, z)[2], lift, yaw + toe, 0)
    down = np.array([0, -drop, 0])
    return {**right(down + hand(reach, 0.45, -0.35), hand(1, 0.05, -0.15), (0, 1, 0), at(1, -0.4, 0.5)),
            **left(down + turned(yaw, (-reach, 0.75, -0.35)), at(-1, 0.1, -0.15), (0, 1, 0), at(-1, -0.4, 0.5)),
            "pelR": (-8, yaw, 0), "chest": (-6, trail, 0), "pel": (0, -drop, -0.1), "lookW": 0.0,
            "rf": (*pivot, yaw - 8, 0), "lf": foot(-0.7, 0.55, 30)}


def whirl(u, home):
    """The closing turn at `u` of its length: it gathers, whips and brakes over a planted right foot, hips first, chest after."""
    yaw = -34 - 318 * (u - 0.62 * np.sin(2 * np.pi * u) / (2 * np.pi))
    step = lambda a, b, v: a + (b - a) * v * v * (3 - 2 * v)
    centre, inward, out = (0.12, -0.25), min(1, u / 0.25), max(0, (u - 0.75) / 0.25)
    place = [step(step(STEP["rf"][i], centre[i], inward), home[i], out) for i in (0, 1)]
    hop = 0.3 * np.sin(np.pi * inward) + 0.15 * np.sin(np.pi * out)
    return spun(yaw, 0.68, 1.5, 0.35 * np.sin(np.pi * u) ** 0.7, 52 * (1 - u), step(-13, 13, min(1, u * 1.6)), (*place, hop))


def nightfall(ready, m):
    s, a, total = m["startup"], m["active"], m["total"]
    e = s + a
    round_ = {**ready, "pelR": (ready["pelR"][0], ready["pelR"][1] - 360, 0), "rf": (*ready["rf"][:3], ready["rf"][3] - 360, 0), "lf": (*ready["lf"][:3], ready["lf"][3] - 360, 0)}
    return on_path("WeaponArt", m, [
        (0, ready, "linear"),
        (0.07, {**right((0.45, -0.75, -0.85), (-0.3, -0.1, -0.9)), **left((-1.75, 0.75, -0.2), (-0.9, 0.35, 0.2)), **body(34, 4, 0.45, 0.05)}, "inout"),
        # Left across, right out and up, left out and up: three cuts before the one that lands.
        (0.12, {**right((0.45, -0.8, -1.0), (-0.45, -0.1, -0.9)), **left((0.45, 0.65, -1.6), (0.9, -0.1, -0.5), (0, 0.3, 1), elbow=(-0.6, 0.6, -0.6)), **body(-30, 10, 0.5, 0.35, 0.05), **STEP}, "snap"),
        (0.15, {**right((1.05, -0.35, -1.25), (0.1, 0.0, -1)), **left((0.3, 0.85, -1.5), (0.9, 0.2, -0.4), (0, 0.3, 1), elbow=(-0.6, 0.6, -0.6))}, "linear"),
        (0.18, right((1.6, 0.4, -0.95), (0.7, 0.4, -0.5)), "linear"),
        (0.192, {**right((1.65, 0.7, -0.8), (0.8, 0.55, -0.3)), **left((-0.1, 0.4, -1.5), (0.7, 0.0, -0.7)), **body(-32, 2, 0.5, 0.25, 0.1, -8)}, "linear"),
        (0.21, right((1.5, 0.95, -0.85), (0.6, 0.65, -0.5)), "linear"),
        (0.23, right((1.1, 0.85, -1.05), (0.1, 0.5, -0.8)), "linear"),
        (0.255, {**right((0.4, 0.3, -1.15), (-0.45, 0.2, -0.9)), **left((-1.65, 1.2, -0.5), (-0.8, 0.65, -0.1), elbow=(-1, 0.5, 0.4)), **body(32, 4, 0.45, 0.35, -0.1, 8)}, "snap"),
        (0.29, {**right((-0.84, -0.08, -0.43), (-1, 0.0, -0.22)), **body(60, 6, 0.65, 0.0)}, "inout"),
        (s, {**left((-1.5, 1.15, 0.25), (-0.85, 0.3, 0.4), elbow=(-1, 0.8, 0.5)), **body(52, 8, 0.72, 0.1, 0.0), **STEP}, "in2"),
        (e, {**{k: v for k, v in spun(-40, 0.6, 1.5).items() if k in ("lh", "lfing", "lpalm", "lelb")}, **body(-34, 12, 0.78, 0.3, 0.05), **STEP}, "linear"),
        # The cut that lands carries him all the way round, blades out, once.
        # The cutting hand flies on for two frames before the turn catches it up, and brakes ahead of the body at the end.
        *[(e + i / 60, {**whirl(i / 15, ready["rf"]), **{1: right((1.72, -0.2, -0.15), (1, 0.03, 0)), 2: right((1.66, -0.22, 0.12), (1, 0.05, 0.2)),
                                                            14: right((1.22, -0.25, -0.93), (0.72, 0, -0.7)), 15: right((1.24, -0.29, -0.82), (0.7, 0.02, -0.7))}.get(i, {})}, "linear") for i in range(1, 16)],
        (total, round_, "inout")])
