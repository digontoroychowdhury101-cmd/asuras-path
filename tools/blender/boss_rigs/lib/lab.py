"""Rig lab: read a skinned GLB, pose it, measure stretch, draw it. numpy only, no Blender, seconds not minutes.
    from lab import load_skin, pose, weld, stretch, draw
Frame: glTF world (x, y up, z towards the face), the same as skeleton.json."""
import json, struct, numpy as np
from PIL import Image

import ctypes, os; os.name == "nt" and ctypes.windll.kernel32.SetPriorityClass(ctypes.windll.kernel32.GetCurrentProcess(), 0x40)   # idle priority: films, renders and lag tests on this PC come first
def load_skin(path):
    f = open(path, "rb"); f.read(12); n, _ = struct.unpack("<II", f.read(8)); J = json.loads(f.read(n)); f.read(8); base = f.tell()
    def acc(i):
        a = J["accessors"][i]; v = J["bufferViews"][a["bufferView"]]
        dt = np.dtype({5126: "<f4", 5125: "<u4", 5123: "<u2", 5121: "u1"}[a["componentType"]]); k = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}[a["type"]]
        assert v.get("byteStride", 0) in (0, k * dt.itemsize), "interleaved buffer"
        f.seek(base + v.get("byteOffset", 0) + a.get("byteOffset", 0)); r = np.frombuffer(f.read(a["count"] * k * dt.itemsize), dt).reshape(-1, k)
        return r / float(np.iinfo(dt).max) if a.get("normalized") else r
    N = J["nodes"]; par = {c: i for i, x in enumerate(N) for c in x.get("children", [])}
    def local(x):
        if "matrix" in x: return np.array(x["matrix"], float).reshape(4, 4).T
        M = np.eye(4); q = np.array(x.get("rotation", [0, 0, 0, 1]), float); a, b, c, w = q
        M[:3, :3] = np.array([[1-2*(b*b+c*c), 2*(a*b-c*w), 2*(a*c+b*w)], [2*(a*b+c*w), 1-2*(a*a+c*c), 2*(b*c-a*w)], [2*(a*c-b*w), 2*(b*c+a*w), 1-2*(a*a+b*b)]]) * np.array(x.get("scale", [1, 1, 1]), float)
        M[:3, 3] = x.get("translation", [0, 0, 0]); return M
    def world(i): return (world(par[i]) if i in par else np.eye(4)) @ local(N[i])
    sk = J["skins"][0]; names = [N[j]["name"] for j in sk["joints"]]; idx = {j: k for k, j in enumerate(sk["joints"])}
    parent = [idx.get(par.get(j, -1), -1) for j in sk["joints"]]; rest = np.stack([world(j) for j in sk["joints"]])
    ibm = acc(sk["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1).astype(float)
    P, T, UV, W, ch, off, NR = [], [], [], [], [], 0, []
    for ni, x in enumerate(N):
        if "mesh" not in x: continue
        remap = [names.index(N[j]["name"]) for j in J["skins"][x.get("skin", 0)]["joints"]]
        for pr in J["meshes"][x["mesh"]]["primitives"]:
            a = pr["attributes"]; p = acc(a["POSITION"]).astype(float); w = np.zeros((len(p), len(names)), np.float32)
            for s in range(9):
                if "JOINTS_%d" % s in a: np.add.at(w, (np.arange(len(p))[:, None], np.array(remap)[acc(a["JOINTS_%d" % s]).astype(int)]), acc(a["WEIGHTS_%d" % s]))
            P.append(p); T.append(acc(pr["indices"]).reshape(-1, 3).astype(np.int64) + off); W.append(w); ch += [x["name"]] * len(p); off += len(p)
            NR.append(acc(a["NORMAL"]).astype(float) if "NORMAL" in a else np.zeros((len(p), 3)))
            UV.append(acc(a["TEXCOORD_0"]) if "TEXCOORD_0" in a else np.zeros((len(p), 2)))
    P = np.concatenate(P); W = np.concatenate(W)
    B = np.einsum("jab,jbc->jac", rest, ibm); P = np.einsum("nj,jab,nb->na", W, B, np.c_[P, np.ones(len(P))], optimize=True)[:, :3]  # rest in world space
    return dict(P=P, T=np.concatenate(T), UV=np.concatenate(UV), W=W, names=names, parent=parent, rest=rest, chunk=np.array(ch), N=np.concatenate(NR) @ B[0][:3, :3].T)

def rot(axis, deg):
    x, y, z = np.asarray(axis, float) / np.linalg.norm(axis); a = np.radians(deg); K = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]])
    return np.eye(3) + np.sin(a) * K + (1 - np.cos(a)) * K @ K

def pose(P, W, names, parent, heads, turns):
    """turns {bone: 3x3 world-space turn about its own head at rest}; children follow. Rotation only, so nothing can slide."""
    G = [None] * len(names)
    def g(j):
        if G[j] is None:
            R = turns.get(names[j], np.eye(3)); M = np.eye(4); M[:3, :3] = R; M[:3, 3] = heads[j] - R @ heads[j]
            G[j] = (g(parent[j]) if parent[j] >= 0 else np.eye(4)) @ M
        return G[j]
    M = np.stack([g(j) for j in range(len(names))]); H = np.c_[P, np.ones(len(P))]
    out = np.zeros((len(P), 3))
    for j in np.nonzero(W.max(0) > 0)[0]:
        s = W[:, j] > 0; out[s] += W[s, j, None] * (H[s] @ M[j].T)[:, :3]
    return out

def weld(P, tol=1e-5):
    _, first, inv = np.unique(np.round(P / tol).astype(np.int64), axis=0, return_index=True, return_inverse=True); return first, inv.ravel()

def edges(T, count=False):
    e = np.sort(np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]), 1); e = e[e[:, 0] != e[:, 1]]
    return np.unique(e, axis=0, return_counts=True) if count else np.unique(e, axis=0)

def stretch(P0, P1, E, floor=1e-5):
    a, b = (np.linalg.norm(p[E[:, 0]] - p[E[:, 1]], axis=1) for p in (P0, P1)); return b / np.maximum(a, floor)

def draw(P, T, eye, up=(0, 1, 0), size=700, span=None, centre=None, col=None, tex=None, UVc=None, bg=0.55, light=(0.35, 0.7, 0.6), cull=False):
    """Orthographic z-buffer picture seen from direction eye. col = per-triangle or per-vertex RGB 0..1; tex + UVc(T,3,2) draws a texture. cull hides back faces like the game."""
    d = np.asarray(eye, float); d /= np.linalg.norm(d); r = np.cross(up, d); r /= np.linalg.norm(r); u = np.cross(d, r)
    c = P.mean(0) if centre is None else np.asarray(centre, float); Q = np.stack([(P - c) @ r, (P - c) @ u, (P - c) @ d], 1)
    span = span or np.ptp(Q[:, :2], axis=0).max() * 1.05; s = size / span; X = Q[:, 0] * s + size / 2; Y = size / 2 - Q[:, 1] * s; Zd = Q[:, 2]
    fn = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]); fn /= np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-15)
    facing = fn @ d; L = np.asarray(light[0] * r + light[1] * u + light[2] * d); L /= np.linalg.norm(L)
    x, y = X[T], Y[T]; vis = (x.max(1) > 0) & (x.min(1) < size) & (y.max(1) > 0) & (y.min(1) < size)
    if cull: vis &= facing > 0
    n = np.clip(np.ceil(np.maximum(np.ptp(x, axis=1), np.ptp(y, axis=1)) * 1.5), 1, 400).astype(int)
    pix, dep, tri, bar = [], [], [], []
    for k in np.unique(n[vis]):
        t = np.nonzero(vis & (n == k))[0]; i, j = np.meshgrid(np.arange(k + 1), np.arange(k + 1)); m = i + j <= k
        b = np.stack([i[m], j[m], k - i[m] - j[m]], 1) / k
        for part in np.array_split(t, max(1, len(t) * len(b) // 4000000)):
            px = (x[part] @ b.T).round().astype(int); py = (y[part] @ b.T).round().astype(int); z = Zd[T[part]] @ b.T
            ok = (px >= 0) & (px < size) & (py >= 0) & (py < size); ti, bi = np.nonzero(ok)
            pix.append((py * size + px)[ok]); dep.append(z[ok]); tri.append(part[ti]); bar.append(b[bi])
    img = np.full((size * size, 3), bg, float)
    if pix:
        pix, dep, tri, bar = map(np.concatenate, (pix, dep, tri, bar)); o = np.lexsort((dep, pix)); last = np.r_[pix[o][1:] != pix[o][:-1], True]; o = o[last]
        pix, tri, bar = pix[o], tri[o], bar[o]
        if tex is not None:
            uv = (UVc[tri] * bar[:, :, None]).sum(1); h, w = tex.shape[:2]; c_ = tex[(uv[:, 1] % 1 * (h - 1)).astype(int), (uv[:, 0] % 1 * (w - 1)).astype(int), :3]
        elif col is None: c_ = np.full((len(tri), 3), 0.8)
        elif len(col) == len(P) and len(P) != len(T): c_ = (col[T[tri]] * bar[:, :, None]).sum(1)
        else: c_ = col[tri]
        sg = np.sign(facing[tri]); img[pix] = c_ * (0.28 + 0.8 * np.clip((fn[tri] @ L) * np.where(sg == 0, 1, sg), 0, 1))[:, None]
    return (np.clip(img, 0, 1).reshape(size, size, 3) * 255).astype(np.uint8)

def sheet(rows, path, labels=None, pad=6):
    from PIL import ImageDraw
    h = 22 if labels else 0; H = max(i.shape[0] for r in rows for i in r) + h; Wd = max(i.shape[1] for r in rows for i in r)
    out = Image.new("RGB", (max(len(r) for r in rows) * (Wd + pad), len(rows) * (H + pad)), (18, 18, 20)); dr = ImageDraw.Draw(out)
    for a, r in enumerate(rows):
        for b, i in enumerate(r):
            out.paste(Image.fromarray(i), (b * (Wd + pad), a * (H + pad) + h))
            if labels: dr.text((b * (Wd + pad) + 4, a * (H + pad) + 4), labels[a][b], fill="white")
    out.save(path)

if __name__ == "__main__":  # self-check: a two-bone strip bends, the far end moves right, the near end stays, and no edge grows past the bend
    P = np.array([[x, y, 0.0] for x in np.linspace(0, 2, 21) for y in (0, .05)]); T = np.array([[2*i, 2*i+2, 2*i+1] for i in range(20)] + [[2*i+1, 2*i+2, 2*i+3] for i in range(20)])
    w = np.clip((P[:, 0] - .8) / .4, 0, 1); W = np.stack([1 - w, w], 1); q = pose(P, W, ["a", "b"], [-1, 0], np.array([[0, 0, 0], [1, 0, 0.]]), {"b": rot((0, 0, 1), 90)})
    assert np.allclose(q[0], P[0]) and np.allclose(q[-2], [1, 1, 0]); assert stretch(P, q, edges(T))[:5].max() < 1.01; t = np.array([[0, 0, 0], [1, 0, 0], [0, 1, 0.]]); i = draw(t, np.array([[0, 1, 2]]), (0, 0, 1), size=64); assert abs(int(i[45, 15, 0]) - 140) > 10 and i[2, 61, 0] == 140; print("lab ok")
