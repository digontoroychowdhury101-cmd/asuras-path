"""Route marker kit: waystones, way-pillars and Colossus fragments (headless, procedural).

Run from the repo root:
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --python-exit-code 1 -P tools/blender/overworld/route_markers.py

Units: 1 Blender unit = 1 stud. Z is up and Z=0 is grade. Pivot is the centre of the
base footprint (the pillar stump for the broken pillar). Local -Y is the carved front
(GLB is Y up, front +Z). Buried parts of the fragments, drums and burial plinths continue
below Z=0. No text, no alpha, nothing animated.

One GLB per piece in work/vesperhold-claude/route-markers/, one shared 2048 px atlas
(albedo, normal, roughness), every sub-mesh under 18,000 triangles.

Atlas: 16 cells of 512 px. Each cell holds a 384 px tile that repeats seamlessly and is
padded 64 px with wrapped texels, so UVs are tile units shifted per face.

Environment switches: ROUTE_ONLY=Name1,Name2  ROUTE_NO_RENDER=1  ROUTE_ENGINE=BLENDER_EEVEE
"""
import json
import os
import random
from math import atan2, ceil, cos, exp, floor, hypot, pi, radians, sin, sqrt
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector, noise
from mathutils.kdtree import KDTree

ROOT = Path(__file__).resolve().parents[3]
WORK = ROOT / "work/vesperhold-claude/route-markers"
RENDERS = ROOT / "outputs/claude-open-world-2026-11-14/kit/routes"
LIMIT = 18_000
SIZE, CELL, PAD, CONTENT = 2048, 512, 64, 384
CELLS = ("granite", "slate", "sandstone", "basalt", "limestone", "fracture", "pillar", "moss",
         "snow", "salt", "bronze", "rope", "clothA", "clothB", "clothC", "dark")
ZI = {n: i for i, n in enumerate(CELLS)}
FR, CARVE, CRACK = 1, 2, 4          # vertex flags


# --------------------------------------------------------------------------- maths
def clamp(x, a=0.0, b=1.0):
    return a if x < a else b if x > b else x


def sstep(a, b, x):
    if a == b:
        return 1.0 if x >= a else 0.0
    t = clamp((x - a) / (b - a))
    return t * t * (3 - 2 * t)


def lerp(a, b, t):
    return a + (b - a) * t


def n3(p, f, s):
    return noise.noise(Vector((p[0] * f + s * 13.17, p[1] * f + s * 7.31, p[2] * f + s * 3.77)))


def fbm(p, f, octs=3, s=0):
    tot = norm = 0.0
    a = 1.0
    for o in range(octs):
        tot += a * n3(p, f, s + o * 5)
        norm += a
        a *= .5
        f *= 2.02
    return tot / norm


def rows(a, b, sp):
    out, z = [a], a
    while True:
        z += sp(z) if callable(sp) else sp
        if z >= b - 1e-6:
            break
        out.append(z)
    out.append(b)
    return out


# --------------------------------------------------------------------------- textures
def pn(rng, n, slope=1.0, lo=1.0, hi=None, ax=1.0, ay=1.0):
    """Periodic filtered noise, zero mean, unit deviation."""
    spec = np.fft.fft2(rng.normal(size=(n, n)))
    fx = np.fft.fftfreq(n)[None, :] * n * ax
    fy = np.fft.fftfreq(n)[:, None] * n * ay
    r = np.maximum(np.sqrt(fx * fx + fy * fy), .5)
    amp = r ** (-slope) * (r >= lo)
    if hi:
        amp = amp / (1 + (r / hi) ** 6)
    out = np.fft.ifft2(spec * amp).real
    return (out - out.mean()) / out.std()


def ns(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def zone_tex(zone, seed):
    n = CONTENT
    rng = np.random.default_rng(seed)
    big = pn(rng, n, 1.6, 1, 8)
    mid = pn(rng, n, 1.2, 4, 40)
    fine = pn(rng, n, .6, 20, 160)
    grit = rng.normal(size=(n, n))
    x = np.tile((np.arange(n) / n)[None, :], (n, 1))
    y = np.tile((np.arange(n) / n)[:, None], (1, n))

    def mix(c, m, col):
        return c * (1 - m[..., None]) + np.array(col) * m[..., None]

    rough = np.full((n, n), .85)
    hs = 1.0
    if zone == "granite":
        col = np.array((.47, .47, .45)) * (1 + .15 * big + .10 * mid + .07 * fine)[..., None]
        col = mix(col, (grit > 1.7) * .7, (.17, .17, .18))
        col = mix(col, (grit < -1.8) * .6, (.72, .62, .57))
        col = mix(col, ns(.7, 1.5, big + .7 * mid) * .38, (.52, .56, .33))
        h = .6 * big + .5 * mid + .35 * fine
        rough = .84 + .05 * fine
    elif zone == "slate":
        lam = pn(rng, n, 1.3, 3, 90, ax=4.0, ay=1.0)
        col = np.array((.27, .30, .35)) * (1 + .13 * lam + .08 * mid + .05 * fine)[..., None]
        col = mix(col, ns(1.3, 2.0, fine + .4 * mid) * .55, (.80, .86, .93))
        col = mix(col, ns(1.2, 2.0, lam) * .3, (.46, .50, .55))
        h = .5 * lam + .35 * mid + .25 * fine
        rough = .62 + .08 * fine + .06 * lam
    elif zone == "sandstone":
        st = pn(rng, n, 1.4, 3, 40, ax=5.0, ay=1.0)
        band = .5 + .5 * np.sin(2 * pi * (5 * y + .25 * big + .12 * st))
        col = mix(np.ones((n, n, 3)) * np.array((.78, .64, .47)), band * .5, (.66, .50, .36))
        col *= (1 + .11 * mid + .06 * fine + .05 * st)[..., None]
        col = mix(col, ns(1.1, 1.9, pn(rng, n, 1.0, 2, 30, ax=1.0, ay=5.0)) * .45, (.33, .22, .16))
        col = mix(col, (grit > 2.0) * .4, (.22, .15, .10))
        h = .8 * st + .4 * mid + .25 * fine - .5 * band
        rough = .88 + .05 * fine
    elif zone == "basalt":
        col = np.array((.16, .16, .17)) * (1 + .26 * mid + .12 * fine)[..., None]
        ves = pn(rng, n, .5, 50, 170)
        col = mix(col, (ves > 1.75) * .8, (.05, .05, .055))
        col = mix(col, ns(.7, 1.6, big) * .55, (.27, .22, .18))
        col = mix(col, ((grit > 2.7) & (mid > .4)) * .8, (.72, .43, .14))
        h = .5 * big + .45 * mid + .3 * fine - .8 * (ves > 1.75)
        rough = .78 + .1 * fine
    elif zone == "limestone":
        vert = pn(rng, n, 1.1, 2, 36, ax=1.0, ay=5.0)
        col = np.array((.85, .75, .61)) * (1 + .08 * big + .06 * mid + .05 * fine)[..., None]
        col = mix(col, ns(.9, 2.0, vert) * .32, (.68, .54, .40))
        col = mix(col, ns(1.1, 2.0, mid + .5 * vert) * .26, (.80, .46, .26))
        col = mix(col, ns(1.0, 1.9, big) * .38, (.90, .84, .73))
        col = mix(col, (pn(rng, n, .5, 40, 170) > 1.55) * .5, (.42, .31, .22))
        h = .8 * big + .5 * mid + .35 * fine + .2 * vert
        rough = .88 + .05 * fine
    elif zone == "fracture":
        r = np.hypot(x - .5, y - .5)
        ring = np.sin(2 * pi * (6 * r + .35 * big))
        col = np.array((.90, .85, .75)) * (1 + .045 * mid + .06 * fine + .025 * ring)[..., None]
        col = mix(col, (grit > 2.1) * .5, (.99, .97, .92))
        h = .4 * ring + .3 * mid + .45 * fine
        rough = .74 + .1 * fine
        hs = 1.2
    elif zone == "pillar":
        vert = pn(rng, n, 1.1, 2, 36, ax=1.0, ay=4.0)
        col = np.array((.66, .62, .54)) * (1 + .09 * big + .08 * mid + .05 * fine)[..., None]
        col = mix(col, ns(.9, 1.9, vert) * .5, (.39, .35, .29))
        col = mix(col, ns(1.1, 1.8, big) * .45, (.74, .73, .60))
        col = mix(col, ((grit > 2.3) & (big > 0)) * .8, (.17, .16, .15))
        h = .6 * big + .5 * mid + .4 * fine
        rough = .87 + .06 * fine
    elif zone == "moss":
        col = np.array((.19, .25, .11)) * (1 + .30 * mid + .15 * fine)[..., None]
        col = mix(col, ns(.7, 1.6, fine + .5 * mid) * .6, (.31, .37, .16))
        col = mix(col, ns(.9, 1.7, big) * .35, (.10, .13, .07))
        h = .8 * mid + .8 * fine
        rough = .96 + .02 * fine
        hs = 1.4
    elif zone == "snow":
        shade = .035 * big + .02 * mid
        col = np.array((.93, .95, .98))[None, None, :] * (1 - np.abs(shade) * 2)[..., None]
        col = mix(col, ns(-.5, 1.4, mid) * .22, (.78, .86, .97))
        col = mix(col, (grit > 2.5) * .6, (1.0, 1.0, 1.0))
        sas = pn(rng, n, 1.0, 3, 50, ax=4.0, ay=1.0)
        h = .5 * big + .5 * sas + .15 * fine
        rough = .58 + .07 * fine
    elif zone == "salt":
        cau = pn(rng, n, .9, 6, 70)
        col = np.array((.89, .87, .81)) * (1 + .05 * mid + .04 * fine)[..., None]
        col = mix(col, ns(-.2, 1.2, -cau) * .45, (.78, .67, .54))
        col = mix(col, (grit > 2.1) * .7, (1.0, .99, .97))
        h = 1.2 * np.abs(cau) + .3 * fine
        rough = .62 + .15 * fine
        hs = 1.5
    elif zone == "bronze":
        m = ns(-.2, 1.0, big + .6 * mid)
        col = mix(np.ones((n, n, 3)) * np.array((.40, .26, .12)), m, (.19, .40, .33))
        col *= (1 + .16 * fine + .08 * mid)[..., None]
        col = mix(col, (grit > 2.3) * .6, (.08, .06, .04))
        h = .5 * mid + .4 * fine
        rough = .42 + .3 * m + .05 * fine
    elif zone == "rope":
        val = np.sin(2 * pi * (6 * y + 2 * x))
        col = np.array((.62, .50, .33)) * (1 + .17 * val + .09 * fine + .05 * mid)[..., None]
        col = mix(col, ns(.4, 1.4, big) * .35, (.50, .46, .39))
        h = .9 * val + .3 * fine
        rough = .92
        hs = 1.2
    elif zone in ("clothA", "clothB", "clothC"):
        base = {"clothA": (.52, .20, .16), "clothB": (.70, .52, .22), "clothC": (.20, .28, .42)}[zone]
        weave = np.sin(2 * pi * 70 * x) * np.sin(2 * pi * 70 * y)
        col = np.array(base)[None, None, :] * (1 + .06 * weave + .07 * mid)[..., None]
        col = mix(col, ns(-.3, 1.4, big + .4 * mid) * .42, (.74, .69, .58))
        col = mix(col, ((np.abs(x - .22) < .012) | (np.abs(x - .78) < .012)) * .6, (.80, .73, .55))
        col = mix(col, (np.abs(x - .5) < .5) * ns(.42, .5, np.abs(x - .5)) * .55, (.80, .76, .66))
        h = .3 * weave + .2 * fine
        rough = .92
    else:  # dark
        col = np.array((.27, .20, .14)) * (1 + .3 * mid + .2 * fine)[..., None]
        col = mix(col, (grit > 1.9) * .5, (.40, .34, .27))
        h = .8 * mid + .6 * fine + .4 * grit * .3
        rough = .98
    cav = np.clip(.8 + .2 * (h - h.min()) / max(np.ptp(h), 1e-6), 0, 1.1)
    col = np.clip(col * cav[..., None], 0, 1)
    h = h * hs
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * .5
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * .5
    nx, ny = -dx * 1.3, -dy * 1.3
    ln = np.sqrt(nx * nx + ny * ny + 1)
    nrm = np.stack((.5 + .5 * nx / ln, .5 + .5 * ny / ln, .5 + .5 / ln), -1)
    return col, nrm, np.clip(np.broadcast_to(rough, (n, n)), .2, 1)


def atlas_images():
    base = np.ones((SIZE, SIZE, 4), dtype=np.float32)
    normal = np.ones_like(base)
    rough = np.ones_like(base)
    for idx, zone in enumerate(CELLS):
        col, nrm, rgh = zone_tex(zone, 4100 + idx * 31)
        x0, y0 = (idx % 4) * CELL, (idx // 4) * CELL
        for dest, px in ((base, col), (normal, nrm), (rough, np.repeat(rgh[..., None], 3, -1))):
            dest[y0:y0 + CELL, x0:x0 + CELL, :3] = np.pad(px, ((PAD, PAD), (PAD, PAD), (0, 0)), mode="wrap")
    images = {}
    for name, data in (("Albedo", base), ("Normal", normal), ("Roughness", rough)):
        im = bpy.data.images.new(f"Route_{name}_2048", width=SIZE, height=SIZE, alpha=False)
        im.colorspace_settings.name = "sRGB" if name == "Albedo" else "Non-Color"
        im.pixels.foreach_set(data.ravel())
        im.filepath_raw = str(WORK / f"Route_{name}_2048.png")
        im.file_format = "PNG"
        im.save()
        im.pack()
        images[name] = im
    return images


def make_material():
    mat = bpy.data.materials.new("MAT_Route_Atlas")
    mat.use_nodes = True
    tree = mat.node_tree
    sh = next(nd for nd in tree.nodes if nd.type == "BSDF_PRINCIPLED")
    sh.inputs["Metallic"].default_value = 0
    nm = tree.nodes.new("ShaderNodeNormalMap")
    nm.inputs["Strength"].default_value = .8
    for name, im in atlas_images().items():
        node = tree.nodes.new("ShaderNodeTexImage")
        node.label, node.image = name, im
        sock = {"Albedo": sh.inputs["Base Color"], "Roughness": sh.inputs["Roughness"],
                "Normal": nm.inputs["Color"]}[name]
        tree.links.new(node.outputs["Color"], sock)
    tree.links.new(nm.outputs["Normal"], sh.inputs["Normal"])
    return mat


# --------------------------------------------------------------------------- mesh part
class Part:
    def __init__(self, name, T=5.0, seed=1):
        self.name, self.T, self.seed = name, T, seed
        self.V, self.flag, self.F, self.UV, self.fz = [], [], [], [], []
        self.N = None

    def addv(self, p):
        self.V.append(Vector(p))
        self.flag.append(0)
        self.N = None
        return len(self.V) - 1

    def addf(self, ids, uv=None, zone=None):
        self.F.append(list(ids))
        self.UV.append(uv)
        self.fz.append(zone)

    def loft(self, rings, zone=None, T=None, planar_lo=0, planar_hi=None):
        """Rings run bottom to top and are CCW about +Z. A bare Vector is a pole."""
        T = T or self.T
        ids = [self.addv(r) if isinstance(r, Vector) else [self.addv(p) for p in r] for r in rings]
        ref = next(r for r in rings if not isinstance(r, Vector))
        N = len(ref)
        per = sum((ref[(i + 1) % N] - ref[i]).length for i in range(N))
        K = max(1, round(per / T))
        vs = [0.0]
        for j in range(1, len(rings)):
            a, b = rings[j - 1], rings[j]
            if isinstance(a, Vector) and isinstance(b, Vector):
                d = (a - b).length
            elif isinstance(a, Vector):
                d = sum((a - q).length for q in b) / N
            elif isinstance(b, Vector):
                d = sum((b - q).length for q in a) / N
            else:
                d = sum((p - q).length for p, q in zip(a, b)) / N
            vs.append(vs[-1] + d / T)
        hi = len(rings) - 1 if planar_hi is None else planar_hi
        for j in range(len(rings) - 1):
            a, b = ids[j], ids[j + 1]
            planar = j < planar_lo or j >= hi
            for i in range(N):
                i2 = (i + 1) % N
                u0, u1, um = K * i / N, K * (i + 1) / N, K * (i + .5) / N
                if isinstance(a, int):
                    self.addf([a, b[i2], b[i]], None if planar else [(um, vs[j]), (u1, vs[j + 1]), (u0, vs[j + 1])], zone)
                elif isinstance(b, int):
                    self.addf([b, a[i], a[i2]], None if planar else [(um, vs[j + 1]), (u0, vs[j]), (u1, vs[j])], zone)
                else:
                    self.addf([a[i], a[i2], b[i2], b[i]], None if planar else
                              [(u0, vs[j]), (u1, vs[j]), (u1, vs[j + 1]), (u0, vs[j + 1])], zone)

    def absorb(self, o):
        base = len(self.V)
        self.V += o.V
        self.flag += o.flag
        for f, uv, z in zip(o.F, o.UV, o.fz):
            self.addf([i + base for i in f], uv, z)
        self.N = None

    def xform(self, M):
        self.V = [M @ v for v in self.V]
        self.N = None

    def calc_normals(self):
        N = [Vector() for _ in self.V]
        for f in self.F:
            ps = [self.V[i] for i in f]
            n = Vector()
            for k in range(len(ps)):
                n += ps[k].cross(ps[(k + 1) % len(ps)])
            for i in f:
                N[i] += n
        self.N = [n.normalized() if n.length > 1e-12 else Vector((0, 0, 1)) for n in N]

    def nbrs(self):
        nb = [set() for _ in self.V]
        for f in self.F:
            for k, i in enumerate(f):
                nb[i].add(f[(k + 1) % len(f)])
                nb[i].add(f[k - 1])
        return nb

    def map(self, fn, lo=0, hi=None):
        if self.N is None:
            self.calc_normals()
        hi = len(self.V) if hi is None else hi
        self.V = [Vector(fn(i, v, self.N[i])) if lo <= i < hi else v for i, v in enumerate(self.V)]
        self.N = None

    def cnt(self, fi, bit):
        return sum(1 for i in self.F[fi] if self.flag[i] & bit)

    def fract(self, fi):
        return all(self.flag[i] & FR for i in self.F[fi])

    def to_object(self, mat, coll, zone_fn, sharp=38, cull_below=None):
        self.calc_normals()
        T = self.T
        keep = []
        for fi, f in enumerate(self.F):
            if len(set(f)) < len(f):
                continue
            ps = [self.V[i] for i in f]
            n = Vector()
            for k in range(len(ps)):
                n += ps[k].cross(ps[(k + 1) % len(ps)])
            if n.length < 2e-6:
                continue
            if cull_below is not None and max(p.z for p in ps) < cull_below:
                continue
            keep.append((fi, n.normalized(), sum(ps, Vector()) / len(ps)))
        used = sorted({i for fi, _, _ in keep for i in self.F[fi]})
        remap = {o: k for k, o in enumerate(used)}
        faces, uvs = [], []
        offs = ((.0, .0), (.37, .21), (.61, .73))
        for fi, n, c in keep:
            f = self.F[fi]
            zone = self.fz[fi] or zone_fn(self, fi, n, c)
            cx, cy = (ZI[zone] % 4) * CELL, (ZI[zone] // 4) * CELL
            uv = self.UV[fi]
            if uv is None:
                ax = max(range(3), key=lambda k: abs(n[k]))
                a, b = ((1, 2), (0, 2), (0, 1))[ax]
                uv = [(self.V[i][a] / T + offs[ax][0], self.V[i][b] / T + offs[ax][1]) for i in f]
            mu = sum(u for u, _ in uv) / len(uv)
            mv = sum(v for _, v in uv) / len(uv)
            du, dv = floor(mu), floor(mv)
            faces.append([remap[i] for i in f])
            uvs.append([((u - du) * CONTENT + PAD + cx) / SIZE for u, v in uv] +
                       [((v - dv) * CONTENT + PAD + cy) / SIZE for u, v in uv])
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata([tuple(self.V[i]) for i in used], [], faces)
        if mesh.validate(verbose=False):
            raise ValueError(f"{self.name}: invalid mesh data")
        mesh.update()
        layer = mesh.uv_layers.new(name="Route atlas")
        for poly, co in zip(mesh.polygons, uvs):
            k = len(poly.loop_indices)
            for q, li in enumerate(poly.loop_indices):
                layer.uv[li].vector = (co[q], co[k + q])
        bm = bmesh.new()
        bm.from_mesh(mesh)
        for f in bm.faces:
            f.smooth = True
        lim = radians(sharp)
        for e in bm.edges:
            if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > lim:
                e.smooth = False
        bm.to_mesh(mesh)
        bm.free()
        mesh.materials.append(mat)
        obj = bpy.data.objects.new(self.name, mesh)
        coll.objects.link(obj)
        return obj


# --------------------------------------------------------------------------- shape helpers
def super_poly(w, d, e, steps=480):
    th = np.linspace(0, 2 * pi, steps, endpoint=False)
    c, s = np.cos(th), np.sin(th)
    return np.stack([w / 2 * np.sign(c) * np.abs(c) ** (2 / e), d / 2 * np.sign(s) * np.abs(s) ** (2 / e)], 1)


def poly_resample(P, F):
    Q = np.vstack([P, P[:1]])
    seg = np.hypot(*np.diff(Q, axis=0).T)
    cum = np.concatenate([[0], np.cumsum(seg)])
    t = cum[-1] * np.asarray(F)
    return np.stack([np.interp(t, cum, Q[:, 0]), np.interp(t, cum, Q[:, 1])], 1)


def fractions(N, dens=None):
    g = np.linspace(0, 1, 4001)
    wts = np.ones(4000) if dens is None else dens(g[:-1])
    cum = np.concatenate([[0], np.cumsum(wts)])
    cum /= cum[-1]
    return np.interp(np.arange(N) / N, cum, g)


def front_dens(half, ratio, centre=.75):
    def fn(f):
        return 1 + (ratio - 1) * (1 - np.clip((np.abs(f - centre) - half * .7) / (half * .3), 0, 1))
    return fn


def ring_pts(F, w, d, e, cx, cy, z):
    P = poly_resample(super_poly(w, d, e), F)
    return [Vector((x + cx, y + cy, z)) for x, y in P]


def circle_ring(N, r, z, cx=0.0, cy=0.0):
    return [Vector((cx + r * cos(2 * pi * i / N), cy + r * sin(2 * pi * i / N), z)) for i in range(N)]


def block(part, w, d, z0, z1, e=10, sp=.45, bevel=.08, cx=0.0, cy=0.0, yaw=0.0, tilt=(0.0, 0.0), zone=None, cap=True):
    N = max(16, int(2 * (w + d) * .93 / sp) + 1)
    F = fractions(N)
    h = z1 - z0
    b = min(bevel, h / 3)
    lay = [(0, b * .85), (b * .35, b * .30), (b, 0)]
    lay += [(z, 0) for z in rows(b, h - b, sp)[1:-1]]
    lay += [(h - b, 0), (h - b * .35, b * .30), (h, b * .85)]
    M = (Matrix.Translation((cx, cy, z0)) @ Matrix.Rotation(yaw, 4, "Z") @
         Matrix.Rotation(tilt[0], 4, "X") @ Matrix.Rotation(tilt[1], 4, "Y"))
    rings = [[M @ p for p in ring_pts(F, w - 2 * ins, d - 2 * ins, e, 0, 0, z)] for z, ins in lay]
    n_side = len(rings)
    if cap:
        k = max(2, ceil(min(w, d) / 2 / sp))
        for j in range(1, k):
            s = 1 - j / k
            rings.append([M @ p for p in ring_pts(F, (w - 2 * b * .85) * s, (d - 2 * b * .85) * s, e, 0, 0, h)])
        rings.append(M @ Vector((0, 0, h)))
    part.loft(rings, zone=zone, planar_hi=n_side - 1 if cap else None)


def erode(part, amp, f, amp2, f2, seed, mask=None, lo=0, hi=None):
    def fn(i, p, n):
        k = 1.0 if mask is None else mask(p, n)
        return p + n * k * (amp * fbm(p, f, 3, seed) * 1.7 + amp2 * fbm(p, f2, 2, seed + 9) * 1.7)
    part.map(fn, lo, hi)


def chips(part, rng, count, depth=(.12, .4), radius=(.5, 1.3), ok=None, top=.3):
    part.calc_normals()
    nb = part.nbrs()
    cand = []
    for i, p in enumerate(part.V):
        if nb[i]:
            cand.append((sum((part.V[j] - p).dot(part.N[i]) for j in nb[i]) / len(nb[i]), i))
    cand.sort()
    cand = [i for _, i in cand[:max(10, int(len(cand) * top))] if ok is None or ok(part.V[i], part.N[i])]
    for _ in range(count):
        if not cand:
            break
        i = rng.choice(cand)
        p, n = part.V[i], part.N[i]
        rv = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1)))
        nrm = (n * rng.uniform(.6, 1.1) + rv.normalized() * rng.uniform(.35, .8)).normalized()
        c = p - n * rng.uniform(*depth)
        rad = rng.uniform(*radius)
        for k, q in enumerate(part.V):
            if (q - p).length < rad:
                s = (q - c).dot(nrm)
                if s > 0:
                    part.V[k] = q - nrm * s
                    part.flag[k] |= FR
        part.calc_normals()


def facet_cuts(part, rng, count, depth=(.08, .22), bias=None):
    c = sum(part.V, Vector()) / len(part.V)
    size = max((v - c).length for v in part.V)
    for _ in range(count):
        d = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1))).normalized()
        if bias:
            d = (d + bias).normalized()
        sup = max((v - c).dot(d) for v in part.V)
        h = sup - size * rng.uniform(*depth)
        for k, v in enumerate(part.V):
            s = (v - c).dot(d)
            if s > h:
                part.V[k] = v - d * (s - h)
                part.flag[k] |= FR
    part.N = None


def clamp_top(part, zfun):
    for k, v in enumerate(part.V):
        zc = zfun(v.x, v.y, v)
        if v.z > zc:
            part.V[k] = Vector((v.x, v.y, zc))
            part.flag[k] |= FR
    part.N = None


def clamp_bottom(part, zfun):
    for k, v in enumerate(part.V):
        zc = zfun(v.x, v.y, v)
        if v.z < zc:
            part.V[k] = Vector((v.x, v.y, zc))
            part.flag[k] |= FR
    part.N = None


def tube(part, pts, rad, N=8, zone=None, T=None, caps=True):
    L = len(pts)
    rings = []
    u = None
    for i in range(L):
        t = (pts[min(i + 1, L - 1)] - pts[max(i - 1, 0)]).normalized()
        if u is None:
            u = t.cross(Vector((0, 0, 1)) if abs(t.z) < .9 else Vector((1, 0, 0))).normalized()
        else:
            u = (u - t * u.dot(t)).normalized()
        v = t.cross(u)
        r = rad(i / (L - 1)) if callable(rad) else rad
        rings.append([pts[i] + (u * cos(2 * pi * k / N) + v * sin(2 * pi * k / N)) * r for k in range(N)])
    if caps:
        t0 = (pts[1] - pts[0]).normalized()
        t1 = (pts[-1] - pts[-2]).normalized()
        r0 = rad(0) if callable(rad) else rad
        r1 = rad(1) if callable(rad) else rad
        rings = [pts[0] - t0 * r0 * .6] + rings + [pts[-1] + t1 * r1 * .6]
    part.loft(rings, zone=zone, T=T)


def wheel_depth(x, z, cx, cz, R):
    dx, dz = x - cx, z - cz
    r = hypot(dx, dz)
    d = .12 * (1 - sstep(0, .09, abs(r - (R - .12)) - .08))
    d = max(d, .11 * (1 - sstep(0, .08, abs(r - .36) - .06)))
    if .36 < r < R - .15:
        a = (atan2(dz, dx) * 8 / (2 * pi)) % 1
        arc = min(a, 1 - a) * (2 * pi / 8) * r
        d = max(d, .10 * (1 - sstep(0, .07, arc - .06)))
    return max(d, .10 * (1 - sstep(0, .08, r - .13)))


def stele(name, seed, T, z0, zs_end, prof, e, F, lean=0.0, top=None, arch=None, cap_sp=.45,
          sp=.42, dense=None):
    """Tapered stele. prof(z)->(w,d). dense=(zlo,zhi,spacing) adds fine rows for relief."""
    p = Part(name, T, seed)
    if dense:
        bands = dense if isinstance(dense, list) else [dense]
        zl, cur = [], z0
        for lo, hi, dsp in bands:
            hi = min(hi, zs_end)
            if lo > cur + 1e-6:
                zl += rows(cur, lo, sp)[:-1]
            zl += rows(lo, hi, dsp)[:-1]
            cur = hi
        zl += rows(cur, zs_end, sp) if zs_end > cur + 1e-6 else [zs_end]
    else:
        zl = rows(z0, zs_end, sp)
    rings = []
    for z in zl:
        w, d = prof(z)
        rings.append(ring_pts(F, w, d, e, lean * z, 0, z))
    n_side = len(rings)
    if arch:
        za, R = arch
        w, d = prof(za)
        K = 14
        for k in range(1, K + 1):
            ph = radians(84) * k / K
            rings.append(ring_pts(F, w * cos(ph) ** .9, d * (1 - .45 * sin(ph) ** 2), e, lean * za, 0, za + R * sin(ph)))
        rings.append(Vector((lean * za, 0, za + R)))
        p.loft(rings)
    else:
        w, d = prof(zs_end)
        k = max(2, ceil(min(w, d) / 2 / cap_sp))
        for j in range(1, k):
            s = 1 - j / k
            rings.append(ring_pts(F, w * s, d * s, e, lean * zs_end, 0, zs_end))
        rings.append(Vector((lean * zs_end, 0, zs_end)))
        p.loft(rings, planar_hi=n_side - 1)
    return p


def stone_rock(rng, name, size, sides, round_, h, seed, rows_n=9):
    """Unique irregular stacked stone: rounded polygon prism, rounded top and bottom, then cleaved."""
    p = Part(name, 3.0, seed)
    N = 28
    phase = rng.uniform(0, 2 * pi)
    yaw = rng.uniform(0, 2 * pi)
    rx, ry = size * rng.uniform(.85, 1.15), size * rng.uniform(.75, 1.05)
    top_k = rng.uniform(.8, 1.2)
    a = 2 * pi / sides
    wob = [rng.uniform(.9, 1.1) for _ in range(5)]
    rings = [Vector((0, 0, 0))]
    for k in range(rows_n):
        t = (k + .5) / rows_n
        s = (1 - abs(2 * t - 1) ** 4) ** .25
        taper = lerp(1.0, top_k, t)
        ring = []
        for i in range(N):
            th = 2 * pi * i / N
            tt = ((th - phase) % a) - a / 2
            r = lerp(cos(a / 2) / cos(tt), 1.0, round_) * (1 + .06 * sin(3 * th + wob[0] * 6) + .04 * sin(5 * th + wob[1] * 6))
            x, y = rx * r * cos(th) * s * taper, ry * r * sin(th) * s * taper
            ring.append(Vector((x * cos(yaw) - y * sin(yaw), x * sin(yaw) + y * cos(yaw), t * h)))
        rings.append(ring)
    rings.append(Vector((0, 0, h)))
    p.loft(rings, T=3.0)
    return p


# --------------------------------------------------------------------------- zone rules
def zone_forest_stele(part, fi, n, c):
    if part.cnt(fi, CARVE) >= 3:
        return "dark"
    if part.fract(fi):
        return "pillar"
    m = .55 * fbm(c, .6, 3, 2) + .5 * (1 - sstep(1.4, 6.5, c.z)) + .4 * max(n.z, 0) - .06
    return "moss" if m > .42 else "granite"


def zone_plinth(part, fi, n, c):
    if part.fract(fi):
        return "pillar"
    m = .6 * fbm(c, .5, 3, 3) + .5 * max(n.z, 0) + .3 * (1 - sstep(0, 1.2, c.z)) - .2
    return "moss" if m > .35 else "granite"


# =========================================================================== PIECES
def build_forest(mat, coll):
    rng = random.Random(101)
    out = []
    p1 = Part("Route_Waystone_Forest__Plinth_Low", 5, 11)
    block(p1, 7.3, 6.3, 0, .85, e=12, sp=.24, bevel=.1)
    erode(p1, .06, .5, .03, 2.4, 3)
    chips(p1, rng, 8, (.08, .2), (.6, 1.1))
    out.append(p1.to_object(mat, coll, zone_plinth))
    p2 = Part("Route_Waystone_Forest__Plinth_Up", 5, 12)
    block(p2, 5.6, 4.6, .85, 1.6, e=12, sp=.24, bevel=.09, yaw=radians(1.6), cx=.06)
    erode(p2, .05, .6, .03, 2.4, 4)
    chips(p2, rng, 5, (.07, .18), (.5, 1.0))
    out.append(p2.to_object(mat, coll, zone_plinth))

    z0, zA, R = 1.45, 8.35, 1.75
    prof = lambda z: (lerp(3.9, 3.5, clamp((z - z0) / (zA - z0))), lerp(2.3, 1.9, clamp((z - z0) / (zA - z0))))
    F = fractions(84, front_dens(.115, 6.5))
    st = stele("Route_Waystone_Forest__Stele", 13, 5, z0, zA, prof, 8, F, lean=.012, arch=(zA, R), sp=.25, dense=[(3.3, 5.4, .09), (6.0, 8.35, .05)])
    NR_R = 7.35

    def carve(i, p, n):
        front = n.y < -.5 and abs(p.x) < 1.5 and 3.2 < p.z < 8.8
        amp = .035 if front else .075
        q = p + n * (amp * fbm(p, .55, 3, 5) * 1.7 + .03 * fbm(p, 2.6, 2, 9) * 1.7)
        if n.y < -.5:
            d = wheel_depth(p.x, p.z, 0, NR_R, 1.15)
            m = min(.62 - abs(p.x), p.z - 3.5, 4.6 + sqrt(max(.62 ** 2 - p.x ** 2, 0)) - p.z)
            dn = .72 * sstep(0, .07, m)
            if d > .068 or dn > .1:
                st.flag[i] |= CARVE
            q.y += max(d, dn)
        return q
    st.map(carve)
    chips(st, rng, 7, (.08, .2), (.7, 1.3),
          ok=lambda p, n: not (abs(p.x) < 1.5 and 3.2 < p.z < 8.8 and n.y < -.4))
    out.append(st.to_object(mat, coll, zone_forest_stele, sharp=62))

    ld = Part("Route_Waystone_Forest__Ledge", 5, 14)
    block(ld, 1.7, .95, 3.18, 3.5, e=8, sp=.25, bevel=.07, cy=-1.15)
    erode(ld, .03, 1.2, .02, 3, 5)
    chips(ld, rng, 2, (.05, .12), (.3, .6))
    out.append(ld.to_object(mat, coll, zone_plinth))

    br = Part("Route_Waystone_Forest__Bell_Hook", 1.0, 15)
    tube(br, [Vector(p) for p in [(0, -.82, 5.7), (0, -1.3, 5.72), (0, -1.65, 5.68), (0, -1.78, 5.55), (0, -1.74, 5.4)]], .07, 8, "bronze", .5)
    tube(br, [Vector((0, -.95, 5.7)), Vector((0, -1.05, 5.7))], .4, 14, "bronze", 1.0)
    prof_b = [(.36, -.62), (.34, -.58), (.28, -.4), (.21, -.2), (.15, -.07), (.08, -.01)]
    bc = Vector((0, -1.74, 5.4))
    rings = [bc + Vector((0, 0, -.66))] + [[bc + v for v in circle_ring(14, r, z)] for r, z in prof_b] + [bc + Vector((0, 0, .0))]
    br.loft(rings, zone="bronze", T=1.0)
    tube(br, [bc + Vector((0, 0, -.5)), bc + Vector((0, 0, -.7))], .07, 6, "bronze", .5)
    out.append(br.to_object(mat, coll, lambda *a: "bronze"))
    return out


def build_snow(mat, coll):
    rng = random.Random(202)
    out = []
    ca = Part("Route_Waystone_Snow__Cairn_Base", 4, 21)
    layers = [(0.0, 5, 2.3), (.5, 4, 1.45), (1.0, 3, .85)]
    for zl, cnt, rad in layers:
        for k in range(cnt):
            th = 2 * pi * k / cnt + rng.uniform(-.4, .4) + zl
            w, d = rng.uniform(2.4, 3.4), rng.uniform(1.6, 2.3)
            q = Part("tmp", 4, 0)
            block(q, w, d, 0, rng.uniform(.5, .62), e=5, sp=.3, bevel=.1,
                  cx=rad * cos(th), cy=rad * sin(th), yaw=rng.uniform(0, pi),
                  tilt=(rng.uniform(-.1, .1), rng.uniform(-.1, .1)))
            q.xform(Matrix.Translation((0, 0, zl)))
            ca.absorb(q)
    erode(ca, .08, .7, .04, 2.4, 6)
    chips(ca, rng, 14, (.1, .26), (.6, 1.2))

    def snow_m(p, n):
        m = max(n.z, 0) ** .7 * (.55 + .5 * fbm(p, .55, 3, 31)) * (1 - sstep(1.2, 2.1, p.z) * 0)
        return m if p.z > .35 else 0.0

    ca.map(lambda i, p, n: p + n * .16 * snow_m(p, n))

    def zone_ca(part, fi, n, c):
        if snow_m(c, n) > .42:
            return "snow"
        return "slate"
    out.append(ca.to_object(mat, coll, zone_ca))

    F = fractions(44)
    zt = 9.8
    prof = lambda z: (lerp(3.5, 2.7, clamp((z - .3) / (zt - .3))), lerp(1.35, .95, clamp((z - .3) / (zt - .3))))
    st = stele("Route_Waystone_Snow__Stele", 22, 5, .3, zt, prof, 8, F, lean=.035, sp=.22)

    def snow_top(p, n):
        wind = sstep(-.1, -.6, n.x)
        up = max(n.z, 0)
        m = (up * sstep(6.4, 8.2, p.z) + wind * sstep(5.2, 8.0, p.z) * .9) * (.6 + .5 * fbm(p, .9, 3, 41))
        return clamp(m, 0, 1.2)

    def slate_fn(i, p, n):
        nh = Vector((n.x, n.y, 0))
        nh = nh.normalized() if nh.length > .1 else nh
        saw = ((p.z * 1.35 + .7 * fbm(p, .5, 2, 7)) % 1)
        q = p + nh * (.08 * saw) + n * (.1 * fbm(p, .6, 3, 8) * 1.7 + .03 * fbm(p, 2.4, 2, 9) * 1.7)
        w = sstep(-.2, -.7, n.x)
        pit = max(0, fbm(p, 1.15, 2, 23) - .22)
        q += n * (-.14 * w * (.5 + .5 * sin(p.z * 5.5 + 2 * fbm(p, .5, 2, 3))) - .9 * pit * w)
        return q + n * .5 * snow_top(p, n)
    st.map(slate_fn)
    cut = lambda x, y, v: 9.0 + .45 * x / 1.3 + .3 * y + .22 * fbm(Vector((x, y, 0)), .8, 2, 61)
    clamp_top(st, cut)
    chips(st, rng, 10, (.12, .3), (.7, 1.4))

    def zone_st(part, fi, n, c):
        if snow_top(c, n) > .38:
            return "snow"
        return "slate"
    out.append(st.to_object(mat, coll, zone_st))
    st.calc_normals()

    # rope loops and prayer cloth, snapped to the finished slate face
    kd = KDTree(len(st.V))
    for i, v in enumerate(st.V):
        kd.insert(v, i)
    kd.balance()
    rp = Part("Route_Waystone_Snow__Rope_Cloth", 1.0, 23)
    W = Vector((1, .15, 0)).normalized()
    attach = []
    for zc, th0, turns in ((5.55, 2.2, 1.18), (7.15, .9, 1.12)):
        wd = prof(zc)
        P = super_poly(wd[0] + .14, wd[1] + .14, 5)
        M = 90
        pts = []
        for t in range(M + 1):
            th = th0 + 2 * pi * turns * t / M
            q = P[int(((th / (2 * pi)) % 1) * len(P)) % len(P)]
            nom = Vector((q[0] + .035 * (zc - .3), q[1], zc + .2 * t / M))
            _, idx, _ = kd.find(nom)
            pts.append(st.V[idx] + st.N[idx] * .1 + Vector((0, 0, .2 * t / M)))
        for _ in range(3):
            pts = [pts[0]] + [(pts[i - 1] + pts[i] * 2 + pts[i + 1]) / 4 for i in range(1, len(pts) - 1)] + [pts[-1]]
        tail1 = [pts[-1] + Vector((.04 * k, .02 * k, -.35 * k)) + W * .02 * k * k for k in range(1, 6)]
        tail0 = [pts[0] + Vector((.03 * k, -.05 * k, -.3 * k)) for k in range(5, 0, -1)]
        tube(rp, tail0 + pts + tail1, .1, 6, "rope", .45)
        for t in range(6, M - 4, 9):
            a = pts[t]
            idx = kd.find(a)[1]
            nn = st.N[idx]
            if nn.y < -.2 and nn.x > -.6 and len(attach) < 14:
                attach.append((a, Vector((nn.x, nn.y, 0)).normalized(), zc))
    zones = ["clothA", "clothB", "clothC"]
    for k, (a, nn, zc) in enumerate(attach[::2][:8]):
        L = rng.uniform(1.7, 2.5)
        Wd = rng.uniform(.34, .5)
        across = nn.cross(Vector((0, 0, 1))).normalized()
        RR, CC = 14, 4
        grid = []
        for r in range(RR):
            s = r / (RR - 1)
            sway = sin(s * 5 + k * 1.7) * .08 * s
            c = a + Vector((0, 0, -L * s)) + W * (.1 + .75 * s ** 1.3) + nn * (.1 + .12 * s) + across * sway
            rowv = []
            for cidx in range(CC):
                u = cidx / (CC - 1)
                notch = .3 * s ** 6 * (1 - abs(2 * u - 1)) if r == RR - 1 else 0
                rowv.append(c + across * Wd * (u - .5) * (1 - .15 * s) + Vector((0, 0, notch)))
            grid.append(rowv)
        z = zones[k % 3]
        off = Vector((0, 0, 0))
        for side in (0, 1):
            ids = [[rp.addv(v + (nn * (.014 if side else -.014))) for v in rw] for rw in grid]
            for r in range(RR - 1):
                for c_ in range(CC - 1):
                    f = [ids[r][c_], ids[r][c_ + 1], ids[r + 1][c_ + 1], ids[r + 1][c_]]
                    uv = [(.1 + .8 * c_ / (CC - 1), r * L / (RR - 1) / .9), (.1 + .8 * (c_ + 1) / (CC - 1), r * L / (RR - 1) / .9),
                          (.1 + .8 * (c_ + 1) / (CC - 1), (r + 1) * L / (RR - 1) / .9), (.1 + .8 * c_ / (CC - 1), (r + 1) * L / (RR - 1) / .9)]
                    if side:
                        f = f[::-1]
                        uv = uv[::-1]
                    rp.addf(f, uv, z)
    out.append(rp.to_object(mat, coll, lambda *a: "rope", sharp=60))
    return out


def build_basin(mat, coll):
    rng = random.Random(303)
    out = []
    zt = 9.3
    prof = lambda z: (lerp(3.7, 2.5, clamp(z / zt)), lerp(2.7, 1.8, clamp(z / zt)))
    F = fractions(88, front_dens(.11, 4.6))
    st = stele("Route_Waystone_Basin__Stele", 33, 5, 0.0, zt, prof, 7, F, lean=.03, sp=.17, dense=(3.2, 6.7, .055))

    def chev(x, z):
        d = 0
        for zc in (6.3, 5.6, 4.9):
            dist = abs(abs(x) - (zc - z)) / 1.4142 if abs(x) < 1.05 and z < zc + .05 else 9
            d = max(d, .14 * (1 - sstep(0, .09, dist - .09)))
        return d

    def fn(i, p, n):
        wind = .35 + .65 * sstep(.1, -.7, n.x)
        band = .5 + .5 * sin(2 * pi * p.z / .95 + 2.2 * fbm(p, .5, 2, 5))
        horiz = Vector((n.x, n.y, 0))
        q = p + n * (.07 * fbm(p, .5, 3, 5) * 1.7 + .03 * fbm(p, 2.2, 2, 9) * 1.7)
        q += (horiz.normalized() if horiz.length > .1 else horiz) * (-.1 * wind * band ** 2)
        if n.y < -.5 and abs(p.x) < 1.3 and 3.1 < p.z < 6.6:
            d = chev(p.x, p.z)
            if d > .075:
                st.flag[i] |= CARVE
            q.y += d
        return q
    st.map(fn)
    cut = lambda x, y, v: 8.7 + .55 * x / 1.2 - .25 * y + .25 * fbm(Vector((x, y, 0)), .9, 2, 61)
    clamp_top(st, cut)
    chips(st, rng, 6, (.08, .2), (.6, 1.1), ok=lambda p, n: not (abs(p.x) < 1.3 and 3.1 < p.z < 6.7 and n.y < -.4) and p.z > 1.8)

    def zone_st(part, fi, n, c):
        if part.cnt(fi, CARVE) >= 3:
            return "dark"
        if c.z < 1.1 + .6 * fbm(c, .8, 2, 3):
            return "salt"
        return "sandstone"
    out.append(st.to_object(mat, coll, zone_st, sharp=62))

    sc = Part("Route_Waystone_Basin__Salt_Crust", 4, 34)
    N = 64
    Fs = fractions(N)
    lay = [(-.25, 1.0), (.2, .97), (.5, .9), (.8, .76), (1.05, .6)]
    rings = [ring_pts(Fs, 7.2 * s, 5.9 * s, 3, 0, 0, z) for z, s in lay]
    for j in range(1, 6):
        s = .6 * (1 - j / 6)
        rings.append(ring_pts(Fs, 7.2 * s, 5.9 * s, 3, 0, 0, 1.05))
    rings.append(Vector((0, 0, 1.05)))
    sc.loft(rings, planar_hi=len(lay) - 1)
    sc.map(lambda i, p, n: p + n * (.3 * abs(fbm(p, 1.2, 3, 8)) * 1.7 + .08 * fbm(p, 4, 2, 9) * 1.7 - .05) if p.z > -.1 else p)
    out.append(sc.to_object(mat, coll, lambda *a: "salt"))

    rb = Part("Route_Waystone_Basin__Rubble", 3, 35)
    for k, (x, y, w, d, h) in enumerate([(3.8, -2.2, 2.0, 1.4, .55), (-3.6, -1.8, 1.7, 1.2, .45), (3.1, 2.6, 1.4, 1.0, .4)]):
        q = Part("tmp", 3, 0)
        block(q, w, d, -.1, h, e=3, sp=.25, bevel=.1, cx=x, cy=y, yaw=rng.uniform(0, pi), tilt=(rng.uniform(-.2, .2), rng.uniform(-.2, .2)))
        rb.absorb(q)
    erode(rb, .05, 1.0, .03, 3.0, 12)
    chips(rb, rng, 6, (.08, .2), (.4, .8))
    out.append(rb.to_object(mat, coll, lambda part, fi, n, c: "sandstone"))
    return out


def build_mountain(mat, coll):
    rng = random.Random(404)
    out = []
    cairn = Part("Route_Waystone_Mountain__Cairn", 3, 41)
    spec = []
    for k in range(3):
        a = 90 + 120 * k + rng.uniform(-12, 12)
        spec.append((1.15 * cos(radians(a)), 1.15 * sin(radians(a)), 0.0, 1.45, 2.3))
    for k in range(2):
        a = 30 + 150 * k + rng.uniform(-15, 15)
        spec.append((.8 * cos(radians(a)), .8 * sin(radians(a)), 1.85, 1.3, 1.7))
    for k in range(2):
        a = 120 + 180 * k + rng.uniform(-20, 20)
        spec.append((.5 * cos(radians(a)), .5 * sin(radians(a)), 3.4, 1.1, 1.55))
    for k in range(2):
        a = 60 + 180 * k + rng.uniform(-20, 20)
        spec.append((.35 * cos(radians(a)), .35 * sin(radians(a)), 4.9, .95, 1.4))
    spec.append((.1, 0, 6.2, .85, 1.25))
    spec.append((-2.6, -1.4, 0, .85, 1.0))
    spec.append((2.5, -1.0, 0, .65, .8))
    for k, (x, y, z, sz, h) in enumerate(spec):
        r = random.Random(500 + k * 17)
        s = stone_rock(r, f"s{k}", sz, r.choice([5, 5, 6, 7]), r.uniform(.15, .45), h, 41 + k)
        facet_cuts(s, r, r.randint(4, 7), (.12, .3))
        erode(s, .05, 1.3, .03, 3.2, 41 + k)
        tilt = Matrix.Rotation(r.uniform(-.2, .2), 4, "X") @ Matrix.Rotation(r.uniform(-.2, .2), 4, "Y")
        s.xform(Matrix.Translation((x, y, z - .12)) @ Matrix.Rotation(r.uniform(0, 2 * pi), 4, "Z") @ tilt)
        cairn.absorb(s)
    out.append(cairn.to_object(mat, coll, lambda *a: "basalt", sharp=34))

    F = fractions(72, front_dens(.17, 4.5))
    prof = lambda z: (lerp(3.5, 3.1, clamp((z) / 3.1)), lerp(1.0, .85, clamp(z / 3.1)))
    cap = stele("Route_Waystone_Mountain__Capstone", 49, 3, 0.0, 3.1, prof, 5, F, sp=.3, dense=(.3, 2.9, .06))

    def cfn(i, p, n):
        q = p + n * (.05 * fbm(p, .9, 3, 5) * 1.7 + .02 * fbm(p, 3, 2, 9) * 1.7)
        if n.y < -.5:
            d = wheel_depth(p.x, p.z, 0, 1.6, 1.25)
            if d > .068:
                cap.flag[i] |= CARVE
            q.y += d * .95
        return q
    cap.map(cfn)
    clamp_top(cap, lambda x, y, v: 2.85 + .22 * x / 1.5 + .1 * fbm(Vector((x, y, 0)), 1.1, 2, 7))
    chips(cap, rng, 5, (.08, .2), (.5, 1.0), ok=lambda p, n: not (n.y < -.4 and abs(p.x) < 1.2 and .3 < p.z < 2.4))
    cap.xform(Matrix.Translation((.1, .05, 6.85)) @ Matrix.Rotation(radians(5), 4, "Y") @ Matrix.Rotation(radians(-4), 4, "X"))
    out.append(cap.to_object(mat, coll, lambda part, fi, n, c: "dark" if part.cnt(fi, CARVE) >= 3 else "basalt", sharp=60))
    return out


# ---- pillars
def fluted_shaft(name, seed, z0, z1, R0, R1, joints, capped=False, flutes=16, fine_from=None):
    p = Part(name, 5, seed)
    N = flutes * 6
    rr = random.Random(seed)
    edges = [z0] + joints + [z1]
    jit = [(rr.uniform(-.03, .03), rr.uniform(-.03, .03), rr.uniform(-.02, .02)) for _ in edges]
    sp = (lambda z: .17 if z > fine_from else .5) if fine_from else .5
    seq = []
    for k in range(len(edges) - 1):
        a, b = edges[k], edges[k + 1]
        lo = a + (0 if k == 0 else .2)
        hi = b - (0 if k == len(edges) - 2 else .2)
        for z in rows(lo, hi, sp):
            seq.append((z, k, 0.0))
        if k < len(edges) - 2:
            seq += [(b - .07, k, .012), (b, k, .03), (b, k + 1, .03), (b + .07, k + 1, .012)]
    rings = []
    for z, k, ins in seq:
        t = (z - z0) / (z1 - z0)
        R = lerp(R0, R1, t) * (1 + .028 * sin(pi * t)) * (1 - ins) + jit[k][2]
        fd = .13 * sstep(z0, z0 + .9, z) * (1 - sstep(z1 - .9, z1 - .2, z))
        ring = []
        for i in range(N):
            th = 2 * pi * i / N
            r = R - fd * abs(sin(flutes * th / 2)) ** .8
            ring.append(Vector((jit[k][0] + r * cos(th), jit[k][1] + r * sin(th), z)))
        rings.append(ring)
    n_side = len(rings)
    if capped:
        top = rings[-1]
        for j in range(1, 8):
            s_ = 1 - j / 8
            rings.append([Vector((q.x * s_, q.y * s_, q.z)) for q in top])
        rings.append(Vector((0, 0, z1)))
        p.loft(rings, planar_hi=n_side - 1)
    else:
        p.loft(rings)
    return p


def pillar_core(mat, coll, rng, tag, z_top_shaft, joints, cutfn):
    out = []
    base = Part(f"{tag}__Base", 5, 51)
    block(base, 5.8, 5.8, 0, .9, e=14, sp=.42, bevel=.1)
    N = 96
    mold = [(2.55, .9), (2.5, 1.0), (2.2, 1.15), (1.95, 1.3), (1.75, 1.45), (1.68, 1.55)]
    base.loft([circle_ring(N, r, z) for r, z in mold])
    erode(base, .06, .5, .03, 2.4, 51)
    chips(base, rng, 8, (.12, .3), (.8, 1.6))

    def zb(part, fi, n, c):
        if part.fract(fi):
            return "fracture"
        m = .6 * fbm(c, .5, 3, 3) + .5 * max(n.z, 0) + .3 * (1 - sstep(0, 1.2, c.z)) - .15
        return "moss" if m > .5 else "pillar"
    out.append(base.to_object(mat, coll, zb))
    return out, zb


def crack_fn(shaft, cracks, R=1.55):
    def fn(i, p, n):
        th = atan2(p.y, p.x)
        rr = hypot(p.x, p.y)
        for th0, za, zb, amp in cracks:
            if za < p.z < zb:
                c = th0 + .09 * fbm(Vector((p.z, 0, 0)), .6, 2, int(th0 * 10) % 9 + 3) * 2
                dth = (th - c + pi) % (2 * pi) - pi
                dist = abs(dth) * rr
                edge = sstep(za, za + .8, p.z) * (1 - sstep(zb - .8, zb, p.z))
                if dist < .07:
                    k = (1 - dist / .07) * edge
                    shaft.flag[i] |= CRACK
                    s = (rr - .08 * amp * k) / max(rr, 1e-6)
                    return Vector((p.x * s, p.y * s, p.z))
        return p
    return fn


def build_pillar_standing(mat, coll):
    rng = random.Random(505)
    out, zb = pillar_core(mat, coll, rng, "Route_Pillar_Standing", 18.7, [], None)
    joints = [4.9, 8.3, 11.7, 15.1]
    sh = fluted_shaft("Route_Pillar_Standing__Shaft", 52, 1.5, 18.75, 1.62, 1.38, joints)
    erode(sh, .05, .5, .03, 2.0, 52)
    sh.map(crack_fn(sh, [(.9, 1.6, 9.5, 1.0), (3.7, 7.0, 15.5, 1.0), (5.2, 2.5, 6.3, .9), (2.4, 11.0, 18.0, 1.1)]))
    chips(sh, rng, 10, (.1, .24), (.5, 1.0))
    sh.xform(Matrix.Translation((0, 0, 1.5)) @ Matrix.Rotation(radians(1.5), 4, "Y") @ Matrix.Translation((0, 0, -1.5)))

    def zs(part, fi, n, c):
        if part.cnt(fi, CRACK) >= 3:
            return "dark"
        if part.fract(fi):
            return "fracture"
        m = .6 * fbm(c, .5, 3, 3) + .5 * (1 - sstep(1.5, 4.5, c.z)) - .05
        return "moss" if m > .62 else "pillar"
    out.append(sh.to_object(mat, coll, zs))

    cp = Part("Route_Pillar_Standing__Capital", 5, 53)
    echin = [(1.40, 18.55), (1.43, 18.7), (1.6, 18.85), (1.85, 19.1), (2.08, 19.4), (2.2, 19.7), (2.22, 19.85)]
    cp.loft([circle_ring(96, r, z) for r, z in echin])
    block(cp, 4.7, 4.7, 19.8, 20.6, e=14, sp=.4, bevel=.1)
    erode(cp, .08, .6, .04, 2.2, 53)
    chips(cp, rng, 12, (.12, .34), (.7, 1.5), top=.2)
    chips(cp, rng, 1, (.6, .8), (1.7, 2.2), ok=lambda p, n: p.z > 19.9 and p.x > 1.5 and p.y < -1.5)
    cp.xform(Matrix.Translation((0, 0, 1.5)) @ Matrix.Rotation(radians(1.5), 4, "Y") @ Matrix.Translation((0, 0, -1.5)))
    out.append(cp.to_object(mat, coll, zs))
    return out


def build_pillar_broken(mat, coll):
    rng = random.Random(606)
    out, zb = pillar_core(mat, coll, rng, "Route_Pillar_Broken", 8.4, [], None)
    joints = [4.9]
    sh = fluted_shaft("Route_Pillar_Broken__Stump", 52, 1.5, 8.5, 1.62, 1.55, joints, capped=True, fine_from=5.2)
    erode(sh, .05, .5, .03, 2.0, 52)
    sh.map(crack_fn(sh, [(.9, 1.6, 7.0, 1.0), (3.7, 3.0, 7.0, 1.0), (5.2, 2.5, 5.9, .9)]))
    cut = lambda x, y, v: 7.0 + .6 * x / 1.6 + .2 * y / 1.6 + .28 * fbm(Vector((x, y, 0)), 1.7, 2, 17)
    clamp_top(sh, cut)
    chips(sh, rng, 8, (.1, .24), (.5, 1.0))

    def zs(part, fi, n, c):
        if part.cnt(fi, CRACK) >= 3:
            return "dark"
        if part.fract(fi):
            return "fracture"
        m = .6 * fbm(c, .5, 3, 3) + .5 * (1 - sstep(1.5, 4.5, c.z)) - .05
        return "moss" if m > .62 else "pillar"
    out.append(sh.to_object(mat, coll, zs))
    drums = [("A", 3.4, (4.4, -3.6), 22, 0.0, 12, -.1), ("B", 3.0, (6.8, 2.2), -38, 6.0, 40, -.35), ("C", 2.7, (-4.7, -4.6), 74, -12.0, 80, -.55)]
    for tag, L, (x, y), yaw, pitch, roll, zc in drums:
        d = Part(f"Route_Pillar_Broken__Drum_{tag}", 5, 70 + ord(tag))
        N = 96
        rr = random.Random(ord(tag))
        rs = rows(0, L, .5)
        wall = []
        for z in rs:
            R = 1.55 - .05 * z / L
            ring = []
            for i in range(N):
                th = 2 * pi * i / N
                r = R - .12 * abs(sin(8 * th)) ** .8
                ring.append(Vector((r * cos(th), r * sin(th), z)))
            wall.append(ring)
        rings = [Vector((0, 0, 0))]
        rings += [[Vector((q.x * k / 8, q.y * k / 8, 0)) for q in wall[0]] for k in range(1, 8)]
        rings += wall
        rings += [[Vector((q.x * (1 - k / 8), q.y * (1 - k / 8), L)) for q in wall[-1]] for k in range(1, 8)]
        rings.append(Vector((0, 0, L)))
        d.loft(rings, planar_lo=8, planar_hi=len(rs) + 7)
        erode(d, .05, .6, .03, 2.2, d.seed)
        chips(d, rr, 4, (.08, .22), (.5, 1.0))
        d.map(crack_fn(d, [(rr.uniform(0, 6), .4, L - .3, .8)]))
        M = (Matrix.Translation((x, y, zc + 1.0)) @ Matrix.Rotation(radians(yaw), 4, "Z") @
             Matrix.Rotation(radians(90 + pitch), 4, "X") @ Matrix.Rotation(radians(roll), 4, "Z") @
             Matrix.Translation((0, 0, -L / 2)))
        d.xform(M)
        out.append(d.to_object(mat, coll, zs))
    return out


# ---- colossus fragments
def zone_colossus(part, fi, n, c):
    if part.cnt(fi, CRACK) >= 3:
        return "dark"
    if part.fract(fi):
        return "fracture"
    if c.z < 1.5 and n.z > .1 and fbm(c, .4, 2, 8) > -.05:
        return "salt"
    return "limestone"


def build_shoulder(mat, coll):
    rng = random.Random(707)
    p = Part("Colossus_Fragment_Shoulder__Skin", 9, 71)
    rx, ry, L = 13.4, 10.6, 15.5
    N = 140
    F = fractions(N)
    zb = -1.4
    rings = [Vector((0, 0, zb))]
    k = 15
    for j in range(1, k):
        s = j / k
        rings.append(ring_pts(F, 2 * rx * s, 2 * ry * s, 2.3, 0, 0, zb))
    zs = rows(zb, L * .985, lambda z: .62 if z < 7 else .5)
    for z in zs:
        s = sqrt(max(1 - (max(z, 0) / L) ** 2, 0))
        rings.append(ring_pts(F, 2 * rx * s, 2 * ry * s, 2.3, 0, 0, z))
    rings.append(Vector((0, 0, L)))
    p.loft(rings, planar_lo=k, planar_hi=None)

    def skin(i, v, n):
        z = max(v.z, 0)
        lame = ((z / 3.6) % 1) ** 3.0 * (z > 1.0)
        th = atan2(v.y / ry, v.x / rx)
        strap = sstep(.16, .04, abs((th - 1.2 + pi) % (2 * pi) - pi)) * sstep(2.5, 4.0, z) * sstep(L - .5, L - 2.5, z)
        k = 1 + (.16 * lame + .05 * strap) * (1 - (z / L) ** 2)
        q = Vector((v.x * k, v.y * k, v.z))
        e = .45 * fbm(v, .07, 3, 71) * 1.7 + .2 * fbm(v, .28, 3, 72) * 1.7 + .05 * fbm(v, 1.1, 2, 73) * 1.7
        return q + n * e
    p.map(skin)

    def crack(i, v, n):
        th = atan2(v.y / ry, v.x / rx)
        rr_ = hypot(v.x, v.y)
        best = 0.0
        for th0, za, zb_, w in ((2.0, 1.0, 11.5, .7), (-.4, 1.5, 9.0, .6), (3.9 - 2 * pi, 3.0, 12.5, .55)):
            if za < v.z < zb_:
                c = th0 + .12 * sin(v.z * .6 + th0) + .1 * fbm(Vector((v.z, th0, 0)), .5, 2, 5) * 1.7
                dist = abs((th - c + pi) % (2 * pi) - pi) * rr_
                edge = sstep(za, za + 1.2, v.z) * (1 - sstep(zb_ - 1.5, zb_, v.z))
                best = max(best, (1 - sstep(0, w, dist)) * edge)
        zc = 5.2 + .5 * sin(th * 2.3)
        if abs(v.z - zc) < .5 and th > -.5 and th < 2.4:
            best = max(best, 1 - sstep(0, .28, abs(v.z - zc)))
        if best > .12:
            p.flag[i] |= CRACK
            s = (hypot(v.x, v.y) - .9 * best) / max(hypot(v.x, v.y), 1e-6)
            return Vector((v.x * s, v.y * s, v.z))
        return v
    p.map(crack)
    cutf = lambda x, y, v: .5 * x / rx - .3 * y / ry + 1.0 * sstep(-4.5, -3.8, x) - 1.1 * sstep(1.0, 1.8, y) + .18 * sin(hypot(x, y) * 1.3 + 4 * fbm(Vector((x, y, 0)), .25, 2, 9)) + .1 * fbm(Vector((x, y, 0)), 1.5, 2, 19)
    clamp_bottom(p, cutf)
    a = Vector((.22, -.15, .96)).normalized()
    R = Vector((0, 0, 1)).rotation_difference(a).to_matrix().to_4x4()
    p.xform(R @ Matrix.Rotation(radians(25), 4, "Z"))
    mn = [min(v[i] for v in p.V) for i in range(3)]
    mx = [max(v[i] for v in p.V) for i in range(3)]
    p.xform(Matrix.Translation((-(mn[0] + mx[0]) / 2, -(mn[1] + mx[1]) / 2, -5.0 - mn[2])))
    chips(p, rng, 3, (1.4, 2.0), (4.0, 5.5), ok=lambda q, n: q.y < -4 and 3 < q.z < 13 and n.y < -.3, top=.5)
    chips(p, rng, 5, (.5, 1.0), (1.5, 2.5), ok=lambda q, n: 1 < q.z < 15, top=.3)
    return [p.to_object(mat, coll, zone_colossus, sharp=42, cull_below=-4.8)]


def finger(name, seed, L, r, end0, end1, nail=False):
    p = Part(name, 9, seed)
    N = 72
    F = fractions(N)
    rr = random.Random(seed)

    def Rz(z):
        u = z / L
        base = r * (1 - .36 * u)
        sw = .26 * r * exp(-((z - .07 * L) / (.1 * L)) ** 2) + .1 * r * exp(-((z - .52 * L) / (.07 * L)) ** 2) + .05 * r * exp(-((z - .93 * L) / (.07 * L)) ** 2)
        cr = -.16 * r * (exp(-((z - .38 * L) / .3) ** 2) + exp(-((z - .7 * L) / .3) ** 2))
        return base + sw + cr

    def sec(z, s=1.0):
        R = Rz(z)
        return ring_pts(F, 2 * R * s, 1.66 * R * s, 2.5, 0, 0, z)
    rings = []
    k = 7
    if end0 == "dome":
        rings.append(Vector((0, 0, -r * .9)))
        for j in range(1, k):
            ph = j / k * pi / 2
            rings.append(sec(0, sin(ph)))
            rings[-1] = [Vector((q.x, q.y, -r * .9 * cos(ph))) for q in rings[-1]]
        lo_planar = 0
    else:
        rings.append(Vector((0, 0, -.9)))
        for j in range(1, 12):
            s = j / 12
            rings.append([Vector((q.x * s * 1.0, q.y * s, -.9)) for q in sec(0)])
        lo_planar = 12
    zs = rows(0, L, lambda z: .12 if (abs(z - .38 * L) < .4 or abs(z - .7 * L) < .4) else .5)
    for z in zs:
        rings.append(sec(z))
    hi_idx = len(rings) - 1
    if end1 == "dome":
        for j in range(1, k):
            ph = j / k * pi / 2
            rings.append([Vector((q.x, q.y, L + r * .8 * sin(ph))) for q in sec(L, cos(ph))])
        rings.append(Vector((0, 0, L + r * .8)))
        hi_planar = None
    else:
        rings.append([Vector((q.x, q.y, L + .9)) for q in sec(L)])
        for j in range(1, 12):
            s = 1 - j / 12
            rings.append([Vector((q.x * s, q.y * s, L + .9)) for q in sec(L)])
        rings.append(Vector((0, 0, L + .9)))
        hi_planar = hi_idx + 1
    p.loft(rings, planar_lo=lo_planar, planar_hi=hi_planar)

    def skin(i, v, n):
        e = .32 * fbm(v, .12, 3, seed) * 1.7 + .13 * fbm(v, .5, 3, seed + 3) * 1.7 + .04 * fbm(v, 1.8, 2, seed + 4) * 1.7
        q = v + n * e
        if nail and v.z > L - 4.6 and n.x > .5:
            q += n * .6 * sstep(L - 4.6, L - 3.4, v.z) * sstep(.5, .8, n.x) * (1 - sstep(L - .4, L + .3, v.z))
        return q + Vector((.12 * L * (max(v.z, 0) / L) ** 2, 0, 0))
    p.map(skin)

    def crackf(i, v, n):
        res = v
        for zc in (.27 * L, .56 * L):
            d = abs(v.z - (zc + .3 * sin(atan2(v.y, v.x) * 3 + seed)))
            if d < .25 and rr.random() < 2:
                kk = 1 - d / .25
                p.flag[i] |= CRACK
                s = (hypot(v.x, v.y) - .35 * kk) / max(hypot(v.x, v.y), 1e-6)
                res = Vector((v.x * s, v.y * s, v.z))
        return res
    p.map(crackf)
    if end0 == "break":
        clamp_bottom(p, lambda x, y, v: .55 * x / r + .25 * y / r + .17 * sin(hypot(x, y) * 1.8 + seed) + .1 * fbm(Vector((x, y, 0)), 1.5, 2, seed))
    if end1 == "break":
        clamp_top(p, lambda x, y, v: L - .5 * x / r + .3 * y / r + .17 * sin(hypot(x, y) * 1.7 + seed) + .1 * fbm(Vector((x, y, 0)), 1.5, 2, seed + 1))
    chips(p, rr, 3, (.2, .5), (.9, 1.6))
    return p


def build_fingers(mat, coll):
    specs = [("Finger_A", 81, 20, 2.7, "break", "break", False, (-13, 6, 58, 25, 6, 1.6)),
             ("Finger_B", 82, 17, 2.45, "dome", "break", False, (14, -10, -32, 5, 36, 2.6)),
             ("Finger_C", 83, 14, 2.15, "break", "dome", True, (4, 21, 112, -20, -22, 1.5))]
    objs = []
    for name, seed, L, r, e0, e1, nail, (x, y, yaw, roll, pitch, sink) in specs:
        p = finger(f"Colossus_Fragment_Fingers__{name}", seed, L, r, e0, e1, nail)
        M = (Matrix.Translation((x, y, 0)) @ Matrix.Rotation(radians(yaw), 4, "Z") @
             Matrix.Rotation(radians(pitch), 4, "Y") @ Matrix.Rotation(radians(-90), 4, "Y") @
             Matrix.Rotation(radians(roll), 4, "Z"))
        p.xform(M)
        mn = min(v.z for v in p.V)
        p.xform(Matrix.Translation((0, 0, -sink - mn)))
        objs.append(p)
    allv = [v for p in objs for v in p.V]
    cx = (min(v.x for v in allv) + max(v.x for v in allv)) / 2
    cy = (min(v.y for v in allv) + max(v.y for v in allv)) / 2
    out = []
    for p in objs:
        p.xform(Matrix.Translation((-cx, -cy, 0)))
        out.append(p.to_object(mat, coll, zone_colossus, sharp=42, cull_below=-4.6))
    return out


BUILDERS = [
    ("Route_Waystone_Forest", build_forest),
    ("Route_Waystone_Snow", build_snow),
    ("Route_Waystone_Basin", build_basin),
    ("Route_Waystone_Mountain", build_mountain),
    ("Route_Pillar_Standing", build_pillar_standing),
    ("Route_Pillar_Broken", build_pillar_broken),
    ("Colossus_Fragment_Shoulder", build_shoulder),
    ("Colossus_Fragment_Fingers", build_fingers),
]


# =========================================================================== export / checks
def mesh_info(obj):
    mesh = obj.data
    mesh.calc_loop_triangles()
    tris = len(mesh.loop_triangles)
    if not 0 < tris < LIMIT:
        raise ValueError(f"{obj.name}: {tris} triangles exceeds the {LIMIT} budget")
    if len(mesh.materials) != 1 or not mesh.uv_layers.active:
        raise ValueError(f"{obj.name}: needs one material and UVs")
    co = np.array([tuple(v.co) for v in mesh.vertices])
    return tris, co.min(0), co.max(0)


def export_glb(objs, path):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", use_selection=True, export_apply=False,
                              export_yup=True, export_normals=True, export_texcoords=True,
                              export_materials="EXPORT", export_image_format="JPEG", export_jpeg_quality=88)
    if not path.is_file() or path.stat().st_size < 1000:
        raise RuntimeError(f"Empty export: {path}")


# =========================================================================== renders
CAMS = {   # dist, target z, lens, azimuth deg (0 = from the front, positive toward +X), ground rgb, mannequin
    "Route_Waystone_Forest": (17, 5.3, 28, 22, (.10, .15, .07), (6.8, -1.0)),
    "Route_Waystone_Snow": (17, 5.0, 28, 25, (.84, .87, .92), (6.2, -1.0)),
    "Route_Waystone_Basin": (17, 5.0, 28, 22, (.66, .56, .40), (7.0, -1.0)),
    "Route_Waystone_Mountain": (16, 4.8, 28, 22, (.27, .26, .25), (6.0, -1.0)),
    "Route_Pillar_Standing": (40, 9.8, 28, 20, (.50, .46, .32), (5.8, -1.0)),
    "Route_Pillar_Broken": (30, 3.8, 28, 24, (.50, .46, .32), (11.5, -2.0)),
    "Colossus_Fragment_Shoulder": (72, 8.0, 28, 20, (.72, .62, .46), (-20, -10)),
    "Colossus_Fragment_Fingers": (58, 3.5, 28, 22, (.72, .62, .46), (27, -12)),
}
DETAIL = {"Route_Waystone_Forest": (7.5, 6.3, 34, 14), "Route_Waystone_Basin": (7.5, 5.0, 34, 14),
          "Route_Waystone_Mountain": (7.0, 6.4, 34, 12), "Route_Waystone_Snow": (7.5, 6.2, 34, 18)}


def collection(name):
    c = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(c)
    return c


def setup_scene(scene):
    w = bpy.data.worlds.new("Route day")
    scene.world = w
    w.use_nodes = True
    tree = w.node_tree
    bg = next(n for n in tree.nodes if n.type == "BACKGROUND")
    co = tree.nodes.new("ShaderNodeTexCoord")
    sep = tree.nodes.new("ShaderNodeSeparateXYZ")
    ramp = tree.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = .0
    ramp.color_ramp.elements[0].color = (.70, .78, .86, 1)
    ramp.color_ramp.elements[1].position = .55
    ramp.color_ramp.elements[1].color = (.30, .50, .80, 1)
    tree.links.new(co.outputs["Normal"], sep.inputs[0])
    tree.links.new(sep.outputs["Z"], ramp.inputs[0])
    tree.links.new(ramp.outputs["Color"], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = .9
    sun = bpy.data.lights.new("Day sun", "SUN")
    sun.energy = 3.2
    sun.color = (1, .93, .82)
    sun.angle = radians(4)
    so = bpy.data.objects.new("Day sun", sun)
    scene.collection.objects.link(so)
    so.rotation_euler = Vector((.55, .75, -.45)).to_track_quat("-Z", "Y").to_euler()
    fill = bpy.data.lights.new("Sky fill", "SUN")
    fill.energy = .35
    fill.color = (.7, .8, 1)
    fill.angle = radians(40)
    fo = bpy.data.objects.new("Sky fill", fill)
    scene.collection.objects.link(fo)
    fo.rotation_euler = Vector((-.4, .2, -.9)).to_track_quat("-Z", "Y").to_euler()
    scene.render.engine = os.environ.get("ROUTE_ENGINE", "CYCLES")
    if scene.render.engine == "CYCLES":
        scene.cycles.device = "CPU"
        scene.cycles.samples = 40
        scene.cycles.use_denoising = True
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "AgX"


def ground_obj(coll):
    bpy.ops.mesh.primitive_plane_add(size=1600, location=(0, 0, 0))
    g = bpy.context.active_object
    g.name = "Ground"
    for c in g.users_collection:
        c.objects.unlink(g)
    coll.objects.link(g)
    mat = bpy.data.materials.new("MAT_Ground")
    mat.use_nodes = True
    t = mat.node_tree
    sh = next(n for n in t.nodes if n.type == "BSDF_PRINCIPLED")
    sh.inputs["Roughness"].default_value = .95
    nz = t.nodes.new("ShaderNodeTexNoise")
    nz.inputs["Scale"].default_value = .5
    nz.inputs["Detail"].default_value = 8
    ramp = t.nodes.new("ShaderNodeValToRGB")
    t.links.new(nz.outputs["Fac"], ramp.inputs[0])
    t.links.new(ramp.outputs["Color"], sh.inputs["Base Color"])
    bump = t.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = .15
    t.links.new(nz.outputs["Fac"], bump.inputs["Height"])
    t.links.new(bump.outputs["Normal"], sh.inputs["Normal"])
    g.data.materials.append(mat)
    return g, ramp


def mannequin(coll):
    mat = bpy.data.materials.new("MAT_Scale_Figure")
    mat.use_nodes = True
    next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (.35, .42, .55, 1)
    parts = []
    for (cx, cz, sx, sz) in ((-.5, 1.0, 1, 2), (.5, 1.0, 1, 2)):
        parts.append((cx, 0, cz, sx, 1, sz))
    parts += [(0, 0, 3.0, 2, 1, 2), (-1.5, 0, 3.0, 1, 1, 2), (1.5, 0, 3.0, 1, 1, 2)]
    objs = []
    for cx, cy, cz, sx, sy, sz in parts:
        bpy.ops.mesh.primitive_cube_add(size=1, location=(cx, cy, cz))
        o = bpy.context.active_object
        o.scale = (sx, sy, sz)
        objs.append(o)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=.6, location=(0, 0, 4.7))
    objs.append(bpy.context.active_object)
    for o in objs:
        for c in o.users_collection:
            c.objects.unlink(o)
        coll.objects.link(o)
        o.data.materials.append(mat)
    return objs


def luminance(path):
    im = bpy.data.images.load(str(path))
    im.colorspace_settings.name = "Non-Color"
    buf = np.empty(im.size[0] * im.size[1] * 4, dtype=np.float32)
    im.pixels.foreach_get(buf)
    a = buf.reshape(-1, 4)[:, :3]
    bpy.data.images.remove(im)
    return float((a @ np.array([.2126, .7152, .0722])).mean() * 255)


def shoot(scene, cam, name, eye, target, lens, res=(1280, 720)):
    cam.location = eye
    cam.rotation_euler = (Vector(target) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = lens
    cam.data.clip_end = 3000
    scene.render.resolution_x, scene.render.resolution_y = res
    scene.render.resolution_percentage = 100
    path = RENDERS / name
    scene.render.filepath = str(path)
    scene.view_settings.exposure = -.9
    lum = 0.0
    for attempt in range(3):
        bpy.ops.render.render(write_still=True)
        lum = luminance(path)
        print(f"ROUTES render {name}: mean luminance {lum:.1f} exposure {scene.view_settings.exposure:+.2f}", flush=True)
        if 94 <= lum <= 146:
            break
        lin = lambda v: (v / 255) ** 2.2
        scene.view_settings.exposure += .8 * np.log2(lin(120) / lin(max(lum, 5)))
    return lum


def render_all(pieces, bounds):
    scene = bpy.context.scene
    setup_scene(scene)
    gcoll = collection("COL_Render_Helpers")
    ground, ramp = ground_obj(gcoll)
    fig = mannequin(gcoll)
    cam = bpy.data.objects.new("CAM_Routes", bpy.data.cameras.new("CAM_Routes"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    lums = {}
    for name, objs in pieces.items():
        dist, tz, lens, az, gcol, (mx, my) = CAMS[name]
        for n2, o2 in pieces.items():
            for o in o2:
                o.hide_render = n2 != name
        ramp.color_ramp.elements[0].color = (gcol[0] * .72, gcol[1] * .72, gcol[2] * .72, 1)
        ramp.color_ramp.elements[1].color = (min(gcol[0] * 1.15, 1), min(gcol[1] * 1.15, 1), min(gcol[2] * 1.15, 1), 1)
        for o in fig:
            o.hide_render = False
        base = [Vector(o.location) for o in fig]
        for o, b in zip(fig, base):
            o.location = Vector((b.x + mx, b.y + my, b.z))
        a = radians(az)
        eye = Vector((dist * sin(a), -dist * cos(a), 5.5))
        lums[name] = shoot(scene, cam, f"{name}_eye.png", eye, (0, 0, tz), lens)
        for o, b in zip(fig, base):
            o.location = b
        if name in DETAIL:
            d, tz2, lens2, az2 = DETAIL[name]
            for o in fig:
                o.hide_render = True
            a = radians(az2)
            shoot(scene, cam, f"{name}_detail.png", Vector((d * sin(a), -d * cos(a), 5.5)), (0, 0, tz2), lens2)
    for o in fig:
        o.hide_render = True
    # 150 stud lineup
    x = 0.0
    spots = {}
    for name in pieces:
        b = bounds[name]
        w = b[1][0] - b[0][0]
        x += w / 2
        spots[name] = (x - (b[0][0] + b[1][0]) / 2, -(b[0][1] + b[1][1]) / 2 * 0)
        x += w / 2 + 6
    total = x - 6
    for name, objs in pieces.items():
        for o in objs:
            o.hide_render = False
            o.location = Vector((spots[name][0] - total / 2, 0, 0))
    ramp.color_ramp.elements[0].color = (.40, .34, .24, 1)
    ramp.color_ramp.elements[1].color = (.62, .54, .40, 1)
    shoot(scene, cam, "route_markers_lineup_150.png", Vector((0, -150, 5.5)), (0, 0, 9), 24, (1920, 600))
    return lums


# =========================================================================== main
def main():
    WORK.mkdir(parents=True, exist_ok=True)
    RENDERS.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mat = make_material()
    only = os.environ.get("ROUTE_ONLY")
    only = set(only.split(",")) if only else None
    pieces, bounds, specs = {}, {}, []
    for name, fn in BUILDERS:
        if only and name not in only:
            continue
        objs = fn(mat, collection("COL_" + name))
        subs, lo, hi, total = [], np.full(3, 1e9), np.full(3, -1e9), 0
        for o in objs:
            tris, a, b = mesh_info(o)
            lo, hi, total = np.minimum(lo, a), np.maximum(hi, b), total + tris
            subs.append({"name": o.name, "triangles": tris})
            print(f"ROUTES {o.name}: {tris} triangles", flush=True)
        path = WORK / f"{name}.glb"
        export_glb(objs, path)
        pieces[name] = objs
        bounds[name] = (lo, hi)
        specs.append({"name": name, "glb": path.relative_to(ROOT).as_posix(), "glb_bytes": path.stat().st_size,
                      "triangles": total, "sub_meshes": subs,
                      "bounds_min": [round(float(v), 3) for v in lo], "bounds_max": [round(float(v), 3) for v in hi],
                      "size": [round(float(h - l), 3) for l, h in zip(lo, hi)]})
        print(f"ROUTES {name}: {total} triangles, bounds {lo.round(2)} to {hi.round(2)}", flush=True)
    manifest = {"units": "studs (1 Blender unit)", "axes": "Blender X right, Y depth (front is -Y), Z up; GLB is Y up, front +Z",
                "grade_local_z": 0, "pivot": "base centre; stump centre for the broken pillar",
                "atlas": "Route_{Albedo,Normal,Roughness}_2048.png, 16 cells of 512 px with 384 px wrapped tiles",
                "pieces": specs}
    if not os.environ.get("ROUTE_NO_RENDER"):
        lums = render_all(pieces, bounds)
        for s in specs:
            s["eye_mean_luminance"] = round(lums[s["name"]], 1)
    (WORK / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
