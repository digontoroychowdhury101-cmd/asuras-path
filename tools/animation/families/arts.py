"""Signature arts drawn one by one, for the locked-on fight camera: the glaive's full turn and the sabre's leap. (The daggers'
flurry is in sais.py, the open hand's planted palm in fists.py.) Their hits come from the move's own arc, so the blade has only
to sweep left to right through it while the move is live."""
import numpy as np

from fists import body, turned


def aimed(yaw, pitch=0.0):
    """Direction `yaw` degrees to the right of the facing."""
    y, p = np.radians(yaw), np.radians(pitch)
    return (np.sin(y) * np.cos(p), np.sin(p), -np.cos(y) * np.cos(p))


def stance(yaw, right=(0.6, -0.75), left=(-0.6, 0.6), lift=(0.0, 0.0), toes=(-8, 30)):
    """The feet of a body turned by `yaw`."""
    out = {}
    for name, (x, z), up, toe in (("rf", right, lift[0], toes[0]), ("lf", left, lift[1], toes[1])):
        p = turned(yaw, (x, 0, z))
        out[name] = (p[0], p[2], up, yaw + toe, 0)
    return out


def cyclone(ready, m):
    """Crescent Moon Cyclone: winds the glaive behind him, then turns right round with it at arm's length, blade high in
    front and low behind, and lets the weight carry him to face the enemy again."""
    s, a, total = m["startup"], m["active"], m["total"]
    e = s + a

    def whirl(yaw, tip, drop, lean=6, lift=(0.0, 0.0), out=0.95, high=0.2):
        """Body turned by `yaw`, blade `tip` degrees right of the facing."""
        rad = np.radians(tip)
        return {"grip": tuple(np.array([0, -drop, 0]) + turned(yaw, (0.2, high, -out))), "dir": aimed(tip, -3 + 9 * np.cos(rad)), "edge": aimed(tip + 90),
                "relb": tuple(turned(yaw, (1, -0.4, 0.3))), "lelb": tuple(turned(yaw, (-1, -0.4, 0.3))), "hold": 1.0,
                "pelR": (0, yaw * 1.0, 0), "chest": (-lean, 0, 0), "pel": (0, -drop, 0), "lookW": 0.0, **stance(yaw, lift=lift)}

    # He sinks and coils for a third of a second, turns once while the move is live, and the last quarter turn is the brake.
    beats = [(i / 8, 78 - 238 * i / 8, -148 + 320 * i / 8) for i in range(9)]
    back = {**ready, "pelR": (0, ready["pelR"][1] - 360, 0), "rf": (*ready["rf"][:3], ready["rf"][3] - 360, 0), "lf": (*ready["lf"][:3], ready["lf"][3] - 360, 0)}
    return [(0, ready, "linear"),
            (0.17, {**whirl(48, -70, 0.55, 4, out=0.75), "lookW": 0.9}, "inout"),
            (0.32, {**whirl(80, -148, 0.95, 10, out=0.95, high=-0.25), "lookW": 0.9}, "inout"),
            *[(s + a * f, whirl(yaw, tip, 0.9 - 0.45 * np.sin(np.pi * f), 4, (0.0, 0.18 * np.sin(np.pi * f)), 0.8 + 0.2 * np.sin(np.pi * f), min(0.2, -0.25 + 1.1 * f)), "linear") for f, yaw, tip in beats],
            (e + 0.07, whirl(-225, 172 + 62, 0.85, 8, out=0.85), "linear"),
            (e + 0.15, whirl(-292, 172 + 135, 1.0, 12, out=0.8), "linear"),
            (e + 0.23, {**whirl(-330, 172 + 205, 1.08, 14, out=0.75), "lookW": 0.7}, "out"),
            (e + 0.33, {**whirl(-334, 172 + 211, 1.04, 13, out=0.75), "lookW": 0.9}, "linear"),
            (total, back, "inout")]


def gale(ready, m):
    """Crimson Gale Massacre: off the ground with the sabre behind the left shoulder, down through a cut as wide as his arms,
    into a landing on one knee."""
    s, a, total = m["startup"], m["active"], m["total"]
    e = s + a

    def cut(tip, yaw, height, drop, lean, reach=1.45, pitch=0.0, **more):
        """Sabre `tip` degrees right of the facing at the end of a long arm; the left arm is thrown out behind the turn."""
        x, _, z = aimed(tip)
        at = turned(yaw, (0.55, 0, -0.3))
        return {"grip": (at[0] + x * reach * 0.8, height, at[2] + z * reach * 0.8), "dir": aimed(tip, pitch), "edge": aimed(tip + 90), "relb": tuple(turned(yaw, (1, -0.3, 0.4))),
                "lh": tuple(np.array([0, -drop, 0]) + turned(yaw, (-1.95, 1.0, 0.25))), "lfing": tuple(turned(yaw, (-1, 0.25, 0.2))), "lpalm": (0, 1, 0), "lelb": tuple(turned(yaw, (-1, -0.4, 0.3))),
                **body(yaw, lean, drop), **more}

    over = {"grip": (-0.5, 1.95, -0.35), "dir": (-0.6, 0.5, 0.65), "edge": (-0.6, 0.5, -0.6), "relb": (0.6, 0.9, -0.4)}
    knee = {"rf": (0.55, -1.6, 0, -8, 0), "lf": (-0.75, 0.8, 0, 25, -50), "lknee": (-0.2, -0.4, -1)}
    return [(0, ready, "linear"),
            (0.09, {"grip": (-0.55, -0.55, -1.0), "dir": aimed(-105, -15), "edge": (0, 1, 0), "lh": (-1.2, -0.5, 0.35), "lfing": (-0.3, -0.7, 0.6), "lpalm": (-1, 0, 0), **body(42, 16, 1.0, 0.1),
                    "rf": (0.5, -0.7, 0, -8, 0), "lf": (-0.7, 0.5, 0, 40, 0)}, "inout"),
            (0.135, {"grip": (-0.6, 0.7, -1.2), "dir": (-0.75, 0.6, -0.1), "edge": (-0.4, 0.6, -0.6)}, "linear"),
            # Off both feet: knees up under him, the blade out of sight behind his shoulder.
            (0.19, {**over, "lh": (-1.35, -0.1, 1.15), "lfing": (-0.4, -0.5, 0.7), "lpalm": (-1, 0, 0), "lelb": (-1, 0.2, -0.2), **body(62, -4, -0.95, 0.25), "rf": (0.55, -0.85, 1.7, -8, -25), "lf": (-0.55, 0.45, 1.25, 30, -55)}, "out"),
            (s, {**cut(-88, 58, 1.0, -0.8, 4, 1.35, 18), "rf": (0.5, -1.2, 1.35, -8, -12), "lf": (-0.65, 0.55, 1.05, 30, -50)}, "in2"),
            (s + a * 0.3, {**cut(-36, 28, 0.62, -0.25, 12, 1.6, 4), "rf": (0.52, -1.3, 0.8, -8, 6), "lf": (-0.7, 0.7, 0.5, 28, -48)}, "linear"),
            (s + a * 0.6, {**cut(24, -8, 0.05, 0.75, 22, 1.7, -8, pel=(0, -0.75, -0.2)), **knee}, "linear"),
            (e, {**cut(88, -36, -0.4, 1.15, 22, 1.6, -6, pel=(0, -1.15, -0.3)), **knee}, "linear"),
            (e + 0.07, {**cut(124, -46, -0.35, 1.28, 20, 1.45, 8, pel=(0, -1.28, -0.34)), **knee}, "out"),
            (e + 0.17, {**cut(128, -44, -0.3, 1.26, 18, 1.45, 10, pel=(0, -1.26, -0.34)), **knee}, "linear"),
            (e + 0.26, {"lh": (-1.3, 0.35, -0.35), "lfing": (-0.4, 0.2, -0.9), "lpalm": (0, 1, 0), "lelb": (-1, -0.4, 0.3)}, "inout"),
            (total, ready, "inout")]
