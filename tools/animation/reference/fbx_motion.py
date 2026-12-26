"""Reads one movement out of a binary FBX file (Mixamo's packs): every bone's world matrix at a time. Our own reader, numpy only; nothing in the file is run.

    python -I tools/animation/reference/fbx_motion.py FILE.fbx      length, bones, a check of its resting pose

The packs lie in work/found/ and never go on GitHub: this file reads them, it holds nothing of them.
"""
import struct
import sys
import zlib

import numpy as np
from scipy.spatial.transform import Rotation, Slerp

TICKS = 46186158000  # FBX time units in a second
ARRAY = {b"f": "<f4", b"d": "<f8", b"l": "<i8", b"i": "<i4", b"b": "<i1"}
PLAIN = {b"Y": "<h", b"C": "<b", b"I": "<i", b"F": "<f", b"D": "<d", b"L": "<q"}


def read(data):
    """The file as nested (name, properties, children)."""
    if data[:18] != b"Kaydara FBX Binary":
        raise ValueError("not a binary FBX file")
    big = struct.unpack_from("<I", data, 23)[0] >= 7500
    head = struct.Struct("<QQQB" if big else "<IIIB")

    def value(p):
        kind, p = data[p:p + 1], p + 1
        if kind in PLAIN:
            return struct.unpack_from(PLAIN[kind], data, p)[0], p + struct.calcsize(PLAIN[kind])
        if kind in ARRAY:
            n, packed, size = struct.unpack_from("<III", data, p)
            p += 12
            raw = zlib.decompress(data[p:p + size]) if packed else data[p:p + n * int(ARRAY[kind][2])]
            return np.frombuffer(raw, ARRAY[kind])[:n], p + (size if packed else n * int(ARRAY[kind][2]))
        n = struct.unpack_from("<I", data, p)[0]  # S or R
        return data[p + 4:p + 4 + n], p + 4 + n

    def nodes(p, stop):
        out = []
        while p + head.size <= stop:
            end, count, _, n = head.unpack_from(data, p)
            if end == 0:
                break
            if not p < end <= len(data):
                raise ValueError("broken FBX record at %d" % p)
            name, q, props = data[p + head.size:p + head.size + n].decode(), p + head.size + n, []
            for _ in range(count):
                v, q = value(q)
                props.append(v)
            out.append((name, props, nodes(q, end)))
            p = end
        return out

    return nodes(27, len(data))


class Motion:
    def __init__(self, path):
        top = {n: c for n, _, c in read(open(path, "rb").read())}
        named = {p[0]: (n, p, c) for n, p, c in top["Objects"] if p}
        links = [p for n, p, _ in top["Connections"] if n == "C"]
        self.name, self.up, self.still = {}, {}, {}
        for i, (kind, p, kids) in named.items():
            if kind != "Model":
                continue
            of = {q[0].decode(): q[4:] for n, _, c in kids if n == "Properties70" for m, q, _ in c if m == "P"}
            if of.get("RotationOrder", [0])[0] != 0 or any(np.any(np.abs(np.asarray(of.get(k, [0]), float)) > 1e-6) for k in ("PostRotation", "RotationPivot", "RotationOffset", "ScalingPivot", "ScalingOffset")):
                raise ValueError("a bone with pivots or another order of turns: this reader does not know them")
            self.name[i] = p[1].split(b"\0")[0].decode().split(":")[-1]
            self.still[i] = [np.array(of.get(k, d), float) for k, d in (("Lcl Translation", (0, 0, 0)), ("Lcl Rotation", (0, 0, 0)), ("Lcl Scaling", (1, 1, 1)), ("PreRotation", (0, 0, 0)))]
        curves, layer = {}, {}
        for c in links:
            kind, a, b = c[0], c[1], c[2]
            if kind == b"OO" and a in self.name and b in self.name:
                self.up[a] = b
            elif kind == b"OO" and a in named and named[a][0] == "AnimationCurveNode":
                layer.setdefault(b, []).append(a)
            elif kind == b"OP" and a in named and named[a][0] == "AnimationCurve":
                k = {n: p[0] for n, p, _ in named[a][2] if n in ("KeyTime", "KeyValueFloat")}
                curves.setdefault(b, {})["XYZ".index(c[3].decode()[-1])] = (k["KeyTime"] / TICKS, k["KeyValueFloat"].astype(float))
        most = set(max(layer.values(), key=lambda v: sum(len(t) for n in v for t, _ in curves.get(n, {}).values())))
        moved = {(c[2], c[3].decode()): curves[c[1]] for c in links if c[0] == b"OP" and c[1] in most and c[1] in curves and c[2] in self.name}
        self.start = min(t[0] for v in moved.values() for t, _ in v.values())
        self.length = max(t[-1] for v in moved.values() for t, _ in v.values()) - self.start
        self.T = np.linspace(0, self.length, max(2, round(self.length * 30) + 1))
        self.track = {}
        for i in self.name:
            part = []
            for k, n in enumerate(("Lcl Translation", "Lcl Rotation")):
                v = np.tile(self.still[i][k], (len(self.T), 1))
                for axis, (t, x) in moved.get((i, n), {}).items():
                    v[:, axis] = np.interp(self.T + self.start, t, x)
                part.append(v)
            self.track[i] = part[0], Slerp(self.T, self.turned(i, part[1]))
        self.at = {n: i for i, n in self.name.items()}

    def turned(self, i, euler):
        return Rotation.from_euler("xyz", self.still[i][3], degrees=True) * Rotation.from_euler("xyz", euler, degrees=True)  # small letters: X first, about fixed axes

    def world(self, t=None):
        """bone name -> 4x4 at t seconds; without t the resting pose (every bone's own turn at zero)."""
        g = {}

        def of(i):
            if i not in g:
                m = np.eye(4)
                move, turn = (self.still[i][0], self.turned(i, np.zeros(3))) if t is None else self.sample(i, t)
                m[:3, :3], m[:3, 3] = turn.as_matrix() * self.still[i][2], move
                g[i] = (of(self.up[i]) if i in self.up else np.eye(4)) @ m
            return g[i]

        return {n: of(i) for i, n in self.name.items()}

    def sample(self, i, t):
        t = float(np.clip(t, 0, self.length))
        move, turn = self.track[i]
        return np.array([np.interp(t, self.T, move[:, c]) for c in range(3)]), turn(t)


if __name__ == "__main__":
    for f in sys.argv[1:]:
        m = Motion(f)
        r = m.world()
        p = lambda n: r[n][:3, 3]  # noqa: E731
        arm, leg = p("LeftHand") - p("LeftArm"), p("LeftFoot") - p("LeftUpLeg")
        toe = p("LeftToeBase") - p("LeftFoot")
        print("%s: %.2f s, %d bones; at rest the left arm points %s, the leg %s, the toes %s" % (
            f.replace("\\", "/").split("/")[-1], m.length, len(m.name), *(np.round(v / np.linalg.norm(v), 2) for v in (arm, leg, toe))))
        a, b = m.world(0), m.world(m.length)
        print("   hips move %s cm at most; first to last pose: hips %.1f cm, right hand %.1f cm" % (np.round(np.ptp([m.world(t)["Hips"][:3, 3] for t in m.T], 0), 0), *(np.linalg.norm(a[n][:3, 3] - b[n][:3, 3]) for n in ("Hips", "RightHand"))))
