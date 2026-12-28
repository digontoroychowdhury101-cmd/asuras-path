"""A clip file (binary FBX, one skeleton, one move) read without Blender: every joint's place and turn in the world at any time. Only numbers are read, nothing in the file is run.
python fbx.py PACK.zip "standing idle.fbx" """
import io, struct, sys, zipfile, zlib
import numpy as np
KIND = dict(f="<f4", d="<f8", i="<i4", l="<i8", b="u1"); ONE = dict(Y=("<h", 2), C=("<?", 1), I=("<i", 4), F=("<f", 4), D=("<d", 8), L=("<q", 8)); SECOND = 46186158000


def tree(b):
    assert b[:18] == b"Kaydara FBX Binary", "not a binary FBX"; big = struct.unpack("<I", b[23:27])[0] >= 7500; head, size = ("<QQQB", 25) if big else ("<IIIB", 13)
    def node(o):
        end, n, _, k = struct.unpack(head, b[o:o + size]); 
        if not end: return None, o + size
        name = b[o + size:o + size + k].decode(); o += size + k; props, kids = [], []
        for _ in range(n):
            t = chr(b[o]); o += 1
            if t in ONE: f, s = ONE[t]; props.append(struct.unpack(f, b[o:o + s])[0]); o += s
            elif t in "SR": s = struct.unpack("<I", b[o:o + 4])[0]; v = b[o + 4:o + 4 + s]; props.append(v.decode("utf8", "replace") if t == "S" else v); o += 4 + s
            else: c, z, s = struct.unpack("<III", b[o:o + 12]); raw = b[o + 12:o + 12 + s]; props.append(np.frombuffer(zlib.decompress(raw) if z else raw, KIND[t])); o += 12 + s
        while o < end: kid, o = node(o); kids += [kid] if kid else []
        return (name, props, kids), end
    out, o = [], 27
    while o < len(b) - size:
        n, o = node(o)
        if not n: break
        out.append(n)
    return out


def euler(d):
    """FBX order XYZ: X first, then Y, then Z"""
    a = np.radians(np.asarray(d, float)); c, s = np.cos(a), np.sin(a); x, y, z = range(3); cx, cy, cz, sx, sy, sz = c[..., 0], c[..., 1], c[..., 2], s[..., 0], s[..., 1], s[..., 2]
    return np.stack([np.stack([cz * cy, cz * sy * sx - sz * cx, cz * sy * cx + sz * sx], -1), np.stack([sz * cy, sz * sy * sx + cz * cx, sz * sy * cx - cz * sx], -1), np.stack([-sy, cy * sx, cy * cx], -1)], -2)


class Clip:
    def __init__(self, data):
        T = {n: k for n, _, k in tree(data)}; kid = lambda k, n: [x for x in k if x[0] == n]; ob, prop = {}, {}
        for kind, p, k in T["Objects"]: ob[p[0]] = (kind, p[1].split("\0")[0], k); prop[p[0]] = {q[1][0]: q[1][4:] for x in kid(k, "Properties70") for q in x[2]}
        joints = {i: o[1].split(":")[-1] for i, o in ob.items() if o[0] == "Model"}; self.up, curve, knob = {}, {}, {}
        for _, p, _ in T["Connections"]:
            a, b = p[1], p[2]
            if a in joints and b in joints: self.up[joints[a]] = joints[b]
            elif a in ob and ob[a][0] == "AnimationCurveNode" and b in joints: knob[a] = (joints[b], p[3])
            elif a in ob and ob[a][0] == "AnimationCurve": curve[a] = (b, "XYZ".index(p[3][-1]))
        get = lambda i, k, d: np.array(prop[i].get(k, d)[:3], float); self.rest = {n: dict(t=get(i, "Lcl Translation", (0, 0, 0)), r=get(i, "Lcl Rotation", (0, 0, 0)), pre=euler(get(i, "PreRotation", (0, 0, 0))), post=euler(get(i, "PostRotation", (0, 0, 0)))) for i, n in joints.items()}; self.track = {}
        for i, (b, axis) in curve.items():
            if b in knob: k = ob[i][2]; self.track[(*knob[b], axis)] = kid(k, "KeyTime")[0][1][0] / SECOND, kid(k, "KeyValueFloat")[0][1][0].astype(float)
        self.order = []; todo = list(joints.values())
        while todo: n = next(n for n in todo if self.up.get(n) not in todo); self.order.append(n); todo.remove(n)
        self.start = min((t[0] for t, _ in self.track.values()), default=0); self.length = max((t[-1] for t, _ in self.track.values()), default=0) - self.start
        self.bind = {}      # the pose the figure was skinned in: arms out, palms down
        for kind, _, k in T["Objects"]:
            if kind == "Pose":
                for x in kid(k, "PoseNode"):
                    i, mat = kid(x[2], "Node")[0][1][0], kid(x[2], "Matrix")[0][1][0]
                    if i in joints: self.bind[joints[i]] = mat.reshape(4, 4).T

    def at(self, t):
        """joint -> 4x4 in the file's own space (centimetres, y up, facing +z), one a time if t is a row of times; t=None: the figure as the file holds it without its move"""
        G, shape = {}, () if t is None or np.ndim(t) == 0 else (len(t),)
        for n in self.order:
            r = self.rest[n]; v = {k: np.broadcast_to(r[k], (*shape, 3)).copy() for k in "tr"}
            if t is not None:
                for k, key in (("t", "Lcl Translation"), ("r", "Lcl Rotation")):
                    for a in range(3):
                        if (n, key, a) in self.track: x, y = self.track[n, key, a]; v[k][..., a] = np.interp(np.asarray(t) + self.start, x, y)
            m = np.broadcast_to(np.eye(4), (*shape, 4, 4)).copy(); m[..., :3, :3] = r["pre"] @ euler(v["r"]) @ r["post"].T; m[..., :3, 3] = v["t"]; G[n] = G[self.up[n]] @ m if self.up.get(n) in G else m
        return G


def load(pack, name): return Clip(zipfile.ZipFile(pack).read(name))


if __name__ == "__main__":
    c = load(*sys.argv[1:3]); g = c.at(0); r = c.at(None); print("%.2f s, %d joints, %d curves, %d in the skinned pose" % (c.length, len(c.order), len(c.track), len(c.bind)))
    for n in ("Hips", "Spine2", "Head", "LeftArm", "LeftForeArm", "LeftHand", "LeftHandMiddle1", "LeftUpLeg", "LeftFoot", "LeftToeBase", "RightFoot"): print("%-16s" % n, g[n][:3, 3].round(1), "file", r[n][:3, 3].round(1), "skinned", c.bind[n][:3, 3].round(1) if n in c.bind else "-")
    s = [np.linalg.norm(c.at(t)["LeftForeArm"][:3, 3] - c.at(t)["LeftArm"][:3, 3]) for t in np.linspace(0, c.length, 5)]; assert np.ptp(s) < 1e-3, "limb changes length"; assert g["Head"][1, 3] > g["Hips"][1, 3] > g["LeftFoot"][1, 3], "not upright"
