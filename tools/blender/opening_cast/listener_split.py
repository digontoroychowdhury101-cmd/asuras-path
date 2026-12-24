"""Cut the Listener's one-piece sculpt into the 15 R15 pieces, keeping the sculpt's human proportions.

    python tools/blender/opening_cast/listener_split.py SCULPT.glb OUT.npz

Numbers only, no Blender: about half a minute. Axes are Roblox's (his right +X, up +Y, front -Z, studs, root at 0).
The stock rig's shoulders are 39% of a man's height apart, a man's are 23%, and its hips and knees sit too low. So the body is never
stretched to the rig: his own joints (listener_rig.py) go into src/shared/BossRigs.luau, which moves the pivots. The sash belongs to the chest and covers the waist hinge. The skirt stays one garment,
on LowerTorso, and listener_robe.py gives it cloth bones.
"""
import io
import json
import struct
import sys

import numpy as np
from PIL import Image
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

from listener_rig import ANKLE, ELBOW, HIP, KNEE, SHOULDER, WRIST, grow, rig
from listener_robe import ROWS, panels

HUMAN = {"shoulders": (0.26, 0.305), "hand": (0.10, 0.115), "head": (0.12, 0.14), "waist": (0.15, 0.225), "upper arm": (0.045, 0.075),
         "fingertips": (0.34, 0.40), "foot": (0.145, 0.17)}     # shares of an adult man's height; the waist allows for robe and sash
WAIST, YOKE, FREE = -0.03, -0.565, -1.25                    # heights in the sculpt
SKIN, WRAP = (95, 215), (25, 95)                            # red values that are skin, not robe; wrap, not its pale trim
HAND_BACK, HAND_IN, HAND = 10.0, 40.0, 0.88                 # degrees the open hand is bent back at rest and its palm turned toward the thigh; its size
SPREAD = np.array([[0.57, 0.99, 0.05], [1.199, -0.311, 0.057]])  # shoulder joint and wrist in the sculpt, whose arms stand out 28 degrees
DT = {5123: "<u2", 5125: "<u4", 5126: "<f4"}
smooth = lambda t: (lambda u: u * u * (3 - 2 * u))(np.clip(t, 0, 1))


def load(path):
    raw = open(path, "rb").read()
    n = struct.unpack("<I", raw[12:16])[0]
    g, b = json.loads(raw[20:20 + n]), raw[28 + n:]

    def arr(i, k):
        a = g["accessors"][i]
        v = g["bufferViews"][a["bufferView"]]
        assert "byteStride" not in v, "interleaved buffers are not handled"
        return np.frombuffer(b, DT[a["componentType"]], a["count"] * k, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, k)
    p = g["meshes"][0]["primitives"][0]
    V, uv, T = arr(p["attributes"]["POSITION"], 3).astype("f8"), arr(p["attributes"]["TEXCOORD_0"], 2), arr(p["indices"], 1).reshape(-1, 3).astype("i8")
    s = 5.0 / np.ptp(V[:, 1])
    V = np.c_[-V[:, 0] * s, (V[:, 1] - V[:, 1].min()) * s - 3.0, -V[:, 2] * s]   # half turn: his front to -Z
    _, first, inv = np.unique(np.round(V / 2e-5).astype("i8"), axis=0, return_index=True, return_inverse=True)
    img = lambda t: Image.open(io.BytesIO(b[(v := g["bufferViews"][g["images"][g["textures"][t]["source"]]["bufferView"]]).get("byteOffset", 0):][:v["byteLength"]]))
    m = g["materials"][0]
    tex = {"color": img(m["pbrMetallicRoughness"]["baseColorTexture"]["index"]), "orm": img(m["pbrMetallicRoughness"]["metallicRoughnessTexture"]["index"]),
           "normal": img(m["normalTexture"]["index"])}
    return Mesh(V[first], inv.reshape(-1)[T], uv[T].astype("f4")), tex


class Mesh:
    def __init__(self, V, T, uv):
        self.V, self.T, self.uv = V, T, uv

    def take(self, faces):
        T = self.T[faces]
        used, inv = np.unique(T, return_inverse=True)
        return Mesh(self.V[used], inv.reshape(T.shape), self.uv[faces])

    def centres(self):
        return self.V[self.T].mean(1)

    def cut(self, f):
        """Split the triangles crossing f(V) = 0. Returns the mesh and, per face, whether it lies where f > 0."""
        s = f(self.V)
        s = np.where(np.abs(s) < 1e-7, 1e-7, s)
        up = s[self.T] > 0
        n = up.sum(1)
        cross = (n == 1) | (n == 2)
        T, uv, U = self.T[cross], self.uv[cross], up[cross]
        lone = np.argmax(U == (n[cross] == 1)[:, None], 1)          # the corner alone on its side
        r = np.arange(len(T))
        o = [(lone + k) % 3 for k in range(3)]
        A, B, C = (T[r, k] for k in o)
        ua, ub, uc = (uv[r, k] for k in o)
        side = U[r, lone]

        def edge(P, Q, up_, uq):
            w = s[P] / (s[P] - s[Q])
            return w, up_ + (uq - up_) * w[:, None]
        wab, uab = edge(A, B, ua, ub)
        wac, uac = edge(A, C, ua, uc)
        key = np.r_[np.minimum(A, B) * len(self.V) + np.maximum(A, B), np.minimum(A, C) * len(self.V) + np.maximum(A, C)]
        pos = np.r_[self.V[A] + (self.V[B] - self.V[A]) * wab[:, None], self.V[A] + (self.V[C] - self.V[A]) * wac[:, None]]
        _, first, inv = np.unique(key, return_index=True, return_inverse=True)
        new = inv.reshape(-1) + len(self.V)
        ab, ac = new[:len(T)], new[len(T):]
        T2 = np.r_[self.T[~cross], np.c_[A, ab, ac], np.c_[ab, B, C], np.c_[ab, C, ac]]
        uv2 = np.r_[self.uv[~cross], np.stack([ua, uab, uac], 1), np.stack([uab, ub, uc], 1), np.stack([uab, uc, uac], 1)]
        return Mesh(np.r_[self.V, pos[first]], T2, uv2.astype("f4")), np.r_[up[~cross].any(1), side, ~side, ~side]

    def parts(self, faces):
        """Connected part number of each chosen face (-1 elsewhere)."""
        T = self.T[faces]
        n = len(self.V)
        lab = connected_components(coo_matrix((np.ones(2 * len(T)), (np.r_[T[:, 0], T[:, 1]], np.r_[T[:, 1], T[:, 2]])), (n, n)), directed=False)[1]
        out = np.full(len(self.T), -1)
        out[faces] = lab[T[:, 0]]
        return out

    def holding(self, faces, point):
        """The connected part of the chosen faces that comes nearest the point."""
        lab = self.parts(faces)
        c = self.centres()
        d = np.where(faces, np.linalg.norm(c - point, axis=1), 1e9)
        return lab == lab[d.argmin()]

    def tidy(self, least=400):
        lab = self.parts(np.ones(len(self.T), bool))
        n = np.bincount(lab)
        return self.take(n[lab] >= least)

    def loops(self):
        E = np.r_[self.T[:, [0, 1]], self.T[:, [1, 2]], self.T[:, [2, 0]]]
        uv = np.r_[self.uv[:, 0], self.uv[:, 1], self.uv[:, 2]]
        n = len(self.V)
        have = np.isin(E[:, 0] * n + E[:, 1], E[:, 1] * n + E[:, 0])
        nxt = {}
        for (a, b), t in zip(E[~have], uv[~have]):
            nxt.setdefault(a, []).append((b, t))
        out = []
        while nxt:
            a = start = next(iter(nxt))
            loop = []
            while a in nxt:
                b, t = nxt[a].pop()
                if not nxt[a]:
                    del nxt[a]
                loop.append((a, t))
                a = b
                if a == start:
                    break
            if len(loop) >= 3:
                out.append(loop)
        return out

    def cap(self, bulge, rings=7, tone=lambda c: None):
        """Close every open edge. bulge(centre, size) gives the vector the cap swells along; its colour is the edge's,
        or the edge's middle tone within the red range tone(centre) gives (SKIN, WRAP)."""
        V, T, uv = [self.V], [self.T], [self.uv]
        at = len(self.V)
        for loop in self.loops():
            ids = np.array([a for a, _ in loop])
            t = np.array([t for _, t in loop], "f4")
            P = self.V[ids]
            c, m = P.mean(0), len(ids)
            size = np.median(np.linalg.norm(P - c, axis=1))
            span = tone(c)
            if span:
                rgb = Mesh.colour[(t[:, 1] % 1 * len(Mesh.colour)).astype(int), (t[:, 0] % 1 * len(Mesh.colour)).astype(int)].astype("f4")
                bare = np.flatnonzero((rgb[:, 0] > span[0]) & (rgb[:, 0] < span[1]))
                if len(bare):                                   # one even tone: a colour per edge point draws stripes
                    t = np.repeat(t[bare[np.linalg.norm(rgb[bare] - np.median(rgb[bare], 0), axis=1).argmin()]][None], m, 0)
            v = np.asarray(bulge(c, size), "f8")
            k = rings if m > 24 else 1
            prev = ids
            j = np.arange(m)
            for i in range(1, k):
                a = np.pi / 2 * i / k
                V.append(c + (P - c) * np.cos(a) + v * np.sin(a))
                ring = at + j
                at += m
                q = (j + 1) % m
                T += [np.c_[prev[q], prev, ring], np.c_[prev[q], ring, ring[q]]]
                uv += [np.repeat(t[:, None], 3, 1)] * 2
                prev = ring
            V.append((c + v)[None])
            T.append(np.c_[np.roll(prev, -1), prev, np.full(m, at)])
            uv.append(np.repeat(t[:, None], 3, 1))
            at += 1
        return Mesh(np.concatenate(V), np.concatenate(T), np.concatenate(uv))

    def moved(self, f):
        return Mesh(f(self.V), self.T, self.uv)

    def __add__(self, o):
        return Mesh(np.r_[self.V, o.V], np.r_[self.T, o.T + len(self.V)], np.r_[self.uv, o.uv])


def shell(V):
    """> 0 in the hanging cloth, < 0 in the legs inside it. The gap between them widens downward."""
    a = np.clip(0.655 - 0.133 * (V[:, 1] + 1.2), 0.575, 0.68)
    b = np.where(V[:, 2] < 0, 0.32, 0.26)
    return (np.abs(V[:, 0]) / a) ** 3 + (np.abs(V[:, 2]) / b) ** 3 - 1


def strip(V):
    """> 0 in the robe's right side strip below FREE, which the sculpt has fused to his shin in one patch (the left one hangs clear)."""
    y, z = V[:, 1] + 1.7, V[:, 2]
    return V[:, 0] - (0.7297 - 0.0931 * y + 0.0653 * z - 0.7745 * z * z - 0.0213 * y * z - 0.0397 * y * y)


# The painted man is gaunt and past fifty; the sculpt gave him a smooth young face. Each line: how deep (+ in, - out), how wide, the path.
FACE = [(0.032, 0.042, [(0.125, 1.555, -0.300), (0.150, 1.470, -0.235)]),                          # the hollow under the cheekbone
        (-0.012, 0.025, [(0.105, 1.605, -0.325), (0.185, 1.590, -0.200)]),                         # cheekbone
        (-0.012, 0.018, [(0.168, 1.500, -0.170), (0.150, 1.440, -0.215), (0.085, 1.412, -0.320)]), # edge of the jaw
        (0.018, 0.012, [(0.054, 1.605, -0.355), (0.092, 1.525, -0.333), (0.090, 1.455, -0.325)]),  # nose to mouth to chin
        (0.008, 0.009, [(0.122, 1.545, -0.300), (0.128, 1.455, -0.275)]),
        (0.012, 0.013, [(0.076, 1.532, -0.345), (0.080, 1.520, -0.342)]),                          # corner of the mouth
        (0.007, 0.012, [(0.0, 1.478, -0.362), (0.045, 1.474, -0.355)]),                            # under the lip (both sides add up in the middle)
        (0.004, 0.007, [(0.0, 1.445, -0.378), (0.0, 1.412, -0.372)]),
        (-0.022, 0.021, [(0.186, 1.420, -0.010), (0.128, 1.320, -0.122), (0.055, 1.230, -0.152)]), # the cords of the neck
        (0.018, 0.028, [(0.078, 1.365, -0.195), (0.074, 1.270, -0.155)]),
        (-0.009, 0.026, [(0.0, 1.330, -0.208), (0.0, 1.300, -0.196)])]                             # throat


def gaunt(V):
    move = np.zeros(len(V))
    for s in (1, -1):
        for deep, wide, path in FACE:
            q, d = np.array(path) * [s, 1, 1], np.full(len(V), 9.0)
            for a, b in zip(q, q[1:]):
                t = np.clip((V - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1)
                d = np.minimum(d, np.linalg.norm(V - a - np.outer(t, b - a), axis=1))
            move += deep * (1 + 0.12 * s) * np.exp(-(d / wide) ** 2)                               # no face is the same on both sides
    out = V * [1, 0, 1] + [0, 0, 0.02]
    return V - out / np.maximum(np.linalg.norm(out, axis=1), 1e-6)[:, None] * move[:, None]


def lined(m):
    """Close the skirt: a lid at the waist, and on each panel the patches where the sculpt had it fused to a leg. A patch is closed on its
    own panel, never across a slit, or a web would hold the panels together."""
    side = panels(grow(m.V), m.T)
    V, T, uv, at = [m.V], [m.T], [m.uv], len(m.V)
    for loop in m.loops():
        a, t = np.array([i for i, _ in loop]), np.array([t for _, t in loop], "f4")
        b, y = np.roll(a, -1), m.V[a, 1]
        name = np.where(y > -0.1, "lid", side[a]) if y.min() > -0.1 else np.where((y > YOKE - 1e-4) | (np.abs(y - ROWS[2]) < 1e-4), "", side[a])
        # nothing at the yoke, where the pelvis fills it, or along the top of the right front panel, which goes on above
        for k in set(name) - {""}:
            e = np.flatnonzero((name == k) & (np.roll(name, -1) == k))
            if len(e) > 2:
                V.append(m.V[a[e]].mean(0)[None])
                T.append(np.c_[b[e], a[e], np.full(len(e), at)])
                uv.append(np.repeat(np.median(t[e], 0)[None, None], 3, 1).repeat(len(e), 0))
                at += 1
    return Mesh(np.concatenate(V), np.concatenate(T), np.concatenate(uv))


def tucked(V):
    """A thigh drawn in where the skirt always hides it, or its top comes through the cloth when he steps."""
    hip, knee = HIP * [np.sign(V[:, 0].mean()), 1, 1], KNEE * [np.sign(V[:, 0].mean()), 1, 1]
    axis = hip + (knee - hip) * ((V[:, 1] - hip[1]) / (knee[1] - hip[1]))[:, None]
    return axis + (V - axis) * (1 - 0.28 * smooth((V[:, 1] + 1.15) / 0.45))[:, None]


def pelvis(m):
    """His hips under the skirt, in the colour of the trousers: without them a lifted panel shows straight through him."""
    c = m.centres()
    k = np.linalg.norm(c - [0.55, -1.45, -0.2], axis=1).argmin()
    n, r = 24, 12
    a, b = np.meshgrid(np.arange(n) / n * 2 * np.pi, (np.arange(r) + 0.5) / r * np.pi)
    V = np.array([0, -0.40, 0]) + np.stack([0.50 * np.sin(b) * np.cos(a), 0.34 * np.cos(b), 0.23 * np.sin(b) * np.sin(a)], -1).reshape(-1, 3)
    i = np.arange(n * r).reshape(r, n)
    q = [i[:-1], np.roll(i, -1, 1)[:-1], np.roll(i, -1, 1)[1:], i[1:]]
    T = np.concatenate([np.stack([q[0], q[1], q[2]], -1).reshape(-1, 3), np.stack([q[0], q[2], q[3]], -1).reshape(-1, 3)])
    p = Mesh(V, T, np.repeat(m.uv[k].mean(0)[None, None], 3, 1).repeat(len(T), 0).astype("f4")).cap(lambda c, s: (0, 0, 0))
    e = p.V[p.T]
    return p if (np.cross(e[:, 1] - e[:, 0], e[:, 2] - e[:, 0]) * (e.mean(1) - [0, -0.40, 0])).sum() > 0 else Mesh(p.V, p.T[:, ::-1], p.uv)


def turn(a, b):
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
    v, c = np.cross(a, b), a @ b
    K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + K + K @ K / (1 + c)


def lower(side):
    """Turns the sculpt's spread arm down to his side about the shoulder joint, as a real one turns: the muscle keeps its shape and
    the chest beside it gives way. The arm gains the length a man's has, below the muscle. Works on the chest's edge too."""
    flip = np.array([side, 1, 1.0])
    S, W, S2, W2 = SPREAD[0] * flip, SPREAD[1] * flip, SHOULDER * flip, WRIST * flip
    L, L2 = np.linalg.norm(W - S), np.linalg.norm(W2 - S2)
    u = (W - S) / L
    R = turn(u, W2 - S2)

    def f(V):
        x, y = V[:, 0] * side, V[:, 1]
        t = (V - S) @ u / L
        a = np.clip((t - 0.2) / 0.2, 0, 1)
        longer = (0.2 * (a ** 3 - a ** 4 / 2) + np.clip(t - 0.4, 0, 0.6)) * (L2 - L) / 0.7       # none at the muscle, none in the hand
        low = smooth((0.75 - y) / 0.2)                          # under the armpit the robe's side stays out of it
        k = smooth((x - 0.44 - 0.04 * low) / (0.14 - 0.08 * low))[:, None]
        d = V - S
        d = d - (d - np.outer(d @ u, u)) * (0.08 * smooth((0.45 - t) / 0.15))[:, None]         # a starved man's shoulder, not a boxer's
        return (S2 + (d + np.outer(longer, u)) @ R.T) * k + narrow(V) * (1 - k)
    return f


def narrow(V):
    """The chest, narrower at the shoulders and sloping down to them, as in the drawing."""
    k = 1 - (1 - SHOULDER[0] / SPREAD[0][0]) * smooth((V[:, 1] - 0.15) / 0.4) * (1 - smooth((V[:, 1] - 1.1) / 0.25))
    slope = (SPREAD[0][1] - SHOULDER[1]) * smooth((np.abs(V[:, 0]) - 0.26) / 0.28) * smooth((V[:, 1] - 0.3) / 0.35)
    return V * np.c_[k, np.ones((len(V), 2))] - np.c_[0 * k, slope, 0 * k]


def arm(m, side, out, report):
    name = "Right" if side > 0 else "Left"
    m = m.moved(lower(side))
    S2, E2, W2 = (p * [side, 1, 1] for p in (SHOULDER, ELBOW, WRIST))
    v = (W2 - S2) / np.linalg.norm(W2 - S2)
    along = lambda V, a, b: (V - a) @ (b - a) / ((b - a) @ (b - a))
    mid = lambda p, d: (lambda q: (q.min(0) + q.max(0)) / 2)(m.V[(np.abs((m.V - p) @ d) < 0.03) & (np.linalg.norm(m.V - p, axis=1) < 0.4)])
    for k, p in (("Elbow", E2), ("Wrist", W2)):                 # the joints in listener_rig.py lie inside this arm
        off = mid(p, v) - p
        report[name + k + "_off"] = off.round(3).tolist()
    m, low = m.cut(lambda V: along(V, S2, W2) - (E2 - S2) @ v / np.linalg.norm(W2 - S2))
    upper, rest = m.take(~low), m.take(low)
    rest, tip = rest.cut(lambda V: along(V, S2, W2) - 1.03)
    lower_, hand = rest.take(~tip), rest.take(tip)
    inward = np.array([-side, 0.0, 0.0])
    upper = upper.cap(lambda c, r: (v * r if (c - S2) @ v > 0.4 else inward * 0.20), tone=lambda c: SKIN if c[1] > 0.4 else WRAP)
    lower_ = lower_.cap(lambda c, r: (-v * r if c[1] > -0.4 else v * 0.05), tone=lambda c: WRAP)
    # the open hand: fingers down and bent back a little, palm to the rear, its middle on the clips' fist point
    H = hand.V
    d = H[np.argsort((H - W2) @ v)[-200:]].mean(0) - W2
    palm = H[((H - W2) @ v > 0.08) & ((H - W2) @ v < 0.26)]
    n = np.linalg.svd(palm - palm.mean(0), full_matrices=False)[2][2]
    n = n if n[2] > 0 else -n                                   # the palms face the rear in the sculpt
    d = d / np.linalg.norm(d)
    n = n - d * (n @ d)
    n /= np.linalg.norm(n)
    a = np.radians(HAND_BACK)
    d2, n2 = np.array([0, -np.cos(a), -np.sin(a)]), np.array([0, -np.sin(a), np.cos(a)])
    n2 = n2 * np.cos(np.radians(HAND_IN)) - side * np.cross(d2, n2) * np.sin(np.radians(HAND_IN)) * np.sign(np.cross(d2, n2)[0])
    M = np.c_[d2, n2, np.cross(d2, n2) * 0.94] @ np.c_[d, n, np.cross(d, n)].T      # the last is its breadth
    hand = hand.moved(lambda V: W2 + (V - W2) @ M.T * HAND).cap(lambda c, r: -v * 0.12)
    out[name + "UpperArm"], out[name + "LowerArm"], out[name + "Hand"] = upper, lower_, hand
    tips = hand.V[:, 1].min()
    report[name + "Hand"] = {"palm_was": n.round(2).tolist(), "lowest_fingertip_y": round(float(tips), 3), "middle": ((hand.V.min(0) + hand.V.max(0)) / 2).round(3).tolist()}


def body_shares(out):
    """His measures as shares of his height; a body outside a man's range stops the build."""
    whole = np.concatenate([p.V for p in out.values()])
    H, floor = np.ptp(whole[:, 1]), whole[:, 1].min()
    top = np.concatenate([out[k].V for k in ("UpperTorso", "RightUpperArm", "LeftUpperArm")])
    level = lambda V, y: V[np.abs(V[:, 1] - y) < 0.04]
    face = out["Head"].V[np.abs(out["Head"].V[:, 0]) < 0.12]
    chin = face[(face[:, 2] < -0.30) & (face[:, 1] > 1.25)][:, 1].min()
    arm = level(out["RightUpperArm"].V, 0.30)
    got = {"shoulders": max(np.ptp(level(top, y)[:, 0]) for y in np.arange(0.5, 1.0, 0.05)), "hand": max(np.linalg.norm(out[s + "Hand"].V - WRIST * [k, 1, 1], axis=1).max() for s, k in (("Right", 1), ("Left", -1))),
           "head": whole[:, 1].max() - chin, "waist": np.ptp(level(out["UpperTorso"].V, 0.10)[:, 0]), "upper arm": np.sqrt(np.ptp(arm[:, 0]) * np.ptp(arm[:, 2])),
           "fingertips": out["RightHand"].V[:, 1].min() - floor, "foot": np.ptp(out["RightFoot"].V[:, 2])}
    got = {k: round(float(v / H), 3) for k, v in got.items()}
    wrong = {k: (v, HUMAN[k]) for k, v in got.items() if not HUMAN[k][0] <= v <= HUMAN[k][1]}
    assert not wrong, f"not a man's body (share of height, allowed range): {wrong}"
    return got


def split(path):
    m, tex = load(path)
    Mesh.colour = np.asarray(tex["color"].convert("RGB"))
    out, report = {}, {"sculpt_triangles": len(m.T)}
    # arms
    # through the middle of the shoulder muscle, on the hinge: nearer the neck, the arm's inner end swings into view
    m, far = m.cut(lambda V: np.abs(V[:, 0]) - (0.60 - 0.075 * np.clip((0.95 - V[:, 1]) / 0.4, 0, 1)))
    c = m.centres()
    is_arm = np.zeros(len(m.T), bool)
    for s in (1, -1):
        a = m.holding(far & (c[:, 0] * s > 0), np.array([s * 1.3, -0.64, 0.02]))
        arm(m.take(a), s, out, report)
        is_arm |= a
    m = m.take(~is_arm)
    # head and neck: the cut runs between chin and rope in front and climbs over the rope toward the back
    neck = lambda V: V[:, 1] - (1.21 + 0.55 * np.clip(V[:, 2] + 0.1, 0, 9) + 0.4 * np.clip(np.abs(V[:, 0]) - 0.15, 0, 9))
    m, _ = m.cut(neck)
    head = m.holding(neck(m.centres()) > 0, np.array([0, 1.7, 0]))
    H, m = m.take(head), m.take(~head)
    a = np.radians
    roll, pitch = a(7), a(5)                                    # he listens: head tipped to one side, chin a little up
    Rz = np.array([[np.cos(roll), -np.sin(roll), 0], [np.sin(roll), np.cos(roll), 0], [0, 0, 1]])
    Rx = np.array([[1, 0, 0], [0, np.cos(pitch), -np.sin(pitch)], [0, np.sin(pitch), np.cos(pitch)]])
    base = np.array([0, 1.22, 0.0])
    out["Head"] = H.moved(gaunt).moved(lambda V: base + np.array([0, -0.06, -0.05]) + (V - base) @ (Rz @ Rx).T * 1.06).cap(lambda c, r: (0, -0.20, 0.0), tone=lambda c: SKIN)
    # the rope tail: a free tube behind him whose tassel touches the robe, so it is sliced off the robe there
    for f in (lambda V: 0.90 - V[:, 1], lambda V: V[:, 2] - 0.418, lambda V: 0.10 - np.abs(V[:, 0] - 0.012)):
        m, _ = m.cut(f)
    c = m.centres()
    rope = m.holding((c[:, 1] < 0.90) & (c[:, 2] > 0.418) & (np.abs(c[:, 0] - 0.012) < 0.10), np.array([0.0, 0.0, 0.46]))
    R, m = m.take(rope), m.take(~rope)
    report["rope"] = {"triangles": len(R.T), "from_to_y": [round(float(R.V[:, 1].min()), 2), round(float(R.V[:, 1].max()), 2)]}

    def tuck(V):
        V = V.copy()
        V[:, 2] -= 0.23 * np.exp(-((V[:, 1] - 0.13) / 0.21) ** 2)
        return V
    R, up = R.cut(lambda V: V[:, 1] - 0.13)
    chest_rope, tail = R.take(up).moved(tuck).cap(lambda c, r: (0, 0, 0)), R.take(~up).moved(tuck).cap(lambda c, r: (0, 0, 0))
    # chest and sash above, skirt below
    m, up = m.cut(lambda V: V[:, 1] - WAIST)
    chest, m = m.take(up).tidy(), m.take(~up)

    def body(V):
        V2 = narrow(V)
        for s in (1, -1):                                       # the stump meets the arm exactly
            stump = (V[:, 0] * s > 0.44) & (V[:, 1] > 0.45)
            V2[stump] = lower(s)(V[stump])
        return V2
    chest = chest.moved(body).cap(lambda c, r: ((np.sign(c[0]) * 0.09, -0.02, 0) if abs(c[0]) > 0.3 and c[1] > 0.3 else (0, -0.22, 0) if c[1] < 0.1 else (0, 0.02, 0)), tone=lambda c: SKIN if c[1] > 0.3 else None)
    out["UpperTorso"] = chest + chest_rope
    # the skirt is one garment, whole as sculpted: listener_robe.py hangs it from the sash on cloth bones. Only the legs come out of it
    slit = ROWS[2]                                              # the two front panels part here, or a rising knee tears them
    for f in (lambda V: V[:, 1] - YOKE, shell, lambda V: V[:, 0], lambda V: V[:, 1] - FREE, strip, lambda V: V[:, 1] - slit):
        m, _ = m.cut(f)
    c = m.centres()
    # below FREE the sheets hang clear of the legs, so what is joined to a foot is leg and nothing else
    free = c[:, 1] < FREE
    legs = np.zeros(len(m.T), bool)
    for s in (1, -1):
        legs |= m.holding(free & ~((strip(c) > 0) & (c[:, 2] > -0.2) & (c[:, 1] > -2.3)), np.array([s * 0.55, -2.4, 0.0]))
    cloth = np.where(free, ~legs, (shell(c) > 0) | (c[:, 1] > YOKE))
    robe = m.take(cloth).tidy()
    c2 = robe.centres()
    right = robe.holding((c2[:, 0] > 0) & (c2[:, 1] < slit), np.array([0.25, -1.4, -0.45]))      # the right front panel, out to its own slits
    both = np.intersect1d(robe.T[right], robe.T[~right])
    hidden = (np.abs(robe.V[both, 1] - slit) > 1e-5) & ((np.abs(robe.V[both, 0]) > 1e-5) | (robe.V[both, 2] > 0))
    assert not hidden.any(), f"freeing the front panel would cut the skirt somewhere else ({hidden.sum()} points)"
    robe = robe.take(~right).tidy() + robe.take(right).tidy()   # no shared points: a panel of its own
    top = np.flatnonzero(np.abs(robe.V[:, 1] - slit) < 1e-5)    # except along its top, where it hangs from the cloth above: unjoined, the reduction pulls a crack open there
    _, first, same = np.unique(np.round(robe.V[top] / 1e-5).astype(int), axis=0, return_index=True, return_inverse=True)
    to = np.arange(len(robe.V))
    to[top] = top[first][same.ravel()]
    robe = Mesh(robe.V, to[robe.T], robe.uv).tidy()
    out["LowerTorso"] = lined(robe) + pelvis(m) + tail
    for s, name in ((1, "Right"), (-1, "Left")):
        mine = np.where(s > 0, c[:, 0] > 0, c[:, 0] < 0)
        core, wide = m.take(~cloth & mine).cut(lambda V: np.abs(V[:, 0]) - 0.17)
        core = core.take(wide)
        core = core.take(core.holding(np.ones(len(core.T), bool), np.array([s * 0.55, -2.4, 0.0])))
        leg, above = core.cut(lambda V: V[:, 1] - KNEE[1])
        thigh, shin = leg.take(above), leg.take(~above)
        shin, above = shin.cut(lambda V: V[:, 1] - ANKLE[1])
        foot, shin = shin.take(~above), shin.take(above)
        out[name + "UpperLeg"] = thigh.moved(tucked).cap(lambda c, r: ((0, -r, 0) if c[1] < -1.3 else (0, 0.28, 0)), tone=lambda c: WRAP)
        out[name + "LowerLeg"] = shin.cap(lambda c, r: ((0, r, 0) if c[1] > -1.7 else (0, 0, 0) if c[1] > -2.3 else (0, -0.10, 0)), tone=lambda c: WRAP)      # past the ankle joint, inside the foot
        slim = lambda V: V * [0.92, 1, 1] + [s * 0.55 * 0.08, 0, 0]
        out[name + "Foot"] = foot.moved(slim).cap(lambda c, r: (0, 0.10, 0))
    report["body"] = body_shares(out)
    out = {k: p.moved(grow) for k, p in out.items()}
    for k, p in out.items():
        e = p.V[p.T]
        report[k] = {**report.get(k, {}), "triangles": len(p.T), "open_loops": len(p.loops()), "low": p.V.min(0).round(3).tolist(), "high": p.V.max(0).round(3).tolist()}
        assert np.isfinite(e).all() and (k == "LowerTorso" or not report[k]["open_loops"]), f"{k} is broken or left open"
    assert len(out) == 15, sorted(out)
    assert all(abs(out[s + "Foot"].V[:, 1].min() - rig.GROUND) < 0.01 for s in ("Right", "Left")), "he floats or sinks"
    return out, tex, report


if __name__ == "__main__":
    out, tex, report = split(sys.argv[1])
    np.savez(sys.argv[2], **{f"{k}/{a}": getattr(m, n) for k, m in out.items() for a, n in (("V", "V"), ("T", "T"), ("uv", "uv"))})
    for k, im in tex.items():
        im.save(sys.argv[2].replace(".npz", f"_{k}.png"))
    print(json.dumps(report, indent=1))
