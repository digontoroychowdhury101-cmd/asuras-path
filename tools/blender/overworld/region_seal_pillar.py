"""Region seal pillar: a stone stele-pillar banded in bronze that marks a region border (headless, procedural).

Run from the repo root:
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --python-exit-code 1 -P tools/blender/overworld/region_seal_pillar.py

Units: 1 Blender unit = 1 stud, Z up, Z=0 is grade, pivot at the centre of the base footprint.
The sigil faces are -Y (front) and +Y (back); the export lands Blender (x, y, z) on Roblox local
(-x, z, y). Pairs stand 30 studs apart either side of a road, mirrored by placement.

The sigil disc is not modelled. The game puts a Part (radius 2.3, 0.3 thick) in front of each
socket with its face at |Y| = 3.70; the socket is a carved ring with a clear radius of 2.5.

Output: work/vesperhold-claude/region-seals/ (GLB, parts list, manifest, 2048 atlas maps) and
review renders in outputs/claude-open-world-2026-11-14/captures/kit/region-seals/.
The parts list is written before any geometry and every built sub-mesh is checked against it.

Atlas: 16 cells of 512 px, each a 384 px tile that repeats seamlessly with 64 px of wrapped
padding, so UVs are tile units shifted per face (the route_markers.py scheme).

Environment switches: SEAL_NO_RENDER=1  SEAL_ENGINE=BLENDER_EEVEE  SEAL_SAMPLES=40
"""
import json
import os
import random
from math import atan2, ceil, cos, exp, floor, hypot, pi, radians, sin, sqrt
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Quaternion, Vector, noise
from mathutils.bvhtree import BVHTree

ROOT = Path(__file__).resolve().parents[3]
WORK = ROOT / "work/vesperhold-claude/region-seals"
RENDERS = ROOT / "outputs/claude-open-world-2026-11-14/captures/kit/region-seals"
NAME = "Region_Seal_Pillar"
BLENDER = "5.3"
LIMIT = 18_000
SIZE, CELL, PAD, CONTENT = 2048, 512, 64, 384
CELLS = ("seal", "seal_b", "streak", "soot", "carved", "fracture", "ash", "grime",
         "lichen", "plinth", "plinth_b", "roof", "roof_b", "bronze", "bronze_worn", "bronze_dark")
ZI = {n: i for i, n in enumerate(CELLS)}
METAL = {"bronze": .95, "bronze_worn": 1.0, "bronze_dark": .72}
FR = 1                      # vertex flag: fresh fracture
T_STONE, T_BRONZE = 4.0, 3.0

SOCKET_Z, FACE_Y = 17.0, 3.25
DISC_R, DISC_FACE, DISC_T = 2.3, 3.70, 0.3
CLEAR_R, RING_R, RECESS = 2.5, 3.1, 0.40
BAND_A, BAND_B = (11.6, 12.4), (21.6, 22.4)
S1_Z, S2_Z = (2.45, 12.0), (11.9, 22.0)
S1_BOT, S1_TOP = (7.5, 7.15), (7.25, 6.9)
S2_W, S2_D = 7.0, 2 * FACE_Y

# Parts list in studs, written to parts.json before geometry. Boxes are the intended extents;
# erosion and chips may move a surface by up to TOL.
TOL = .35
PARTS = {
    "Plinth": {"material": "stone", "parent": None, "min": (-4.9, -4.9, -2.0), "max": (4.9, 4.9, 2.6),
               "note": "three stepped tiers; the lowest runs 2 studs below grade"},
    "LowerShaft": {"material": "stone", "parent": "Plinth", "min": (-3.75, -3.575, 2.45), "max": (3.75, 3.575, 12.0),
                   "note": "tapered monolith with sunk fields on the sigil faces"},
    "SealBlock": {"material": "stone", "parent": "LowerShaft", "min": (-3.5, -3.25, 11.9), "max": (3.5, 3.25, 22.0),
                  "note": "faces are the planes Y=-3.25 and Y=+3.25; sockets centred at Z=17"},
    "UpperShaft": {"material": "stone", "parent": "SealBlock", "min": (-4.05, -3.8, 21.75), "max": (4.05, 3.8, 25.98),
                   "note": "short shaft and coved cornice"},
    "Roof": {"material": "stone", "parent": "UpperShaft", "min": (-4.55, -4.45, 25.97), "max": (4.55, 4.45, 29.42),
             "note": "hipped stone cap with lifted corners and a lotus knob"},
    "Bands": {"material": "bronze", "parent": "SealBlock", "min": (-3.84, -3.66, 11.6), "max": (3.84, 3.66, 22.4),
              "note": "two riveted collars over the seal block joints"},
    "Straps": {"material": "bronze", "parent": "SealBlock", "min": (-4.0, -0.62, 2.55), "max": (4.0, 0.62, 21.65),
               "note": "plain riveted straps and a hanging ring on each side face"},
    "Finial": {"material": "bronze", "parent": "Roof", "min": (-0.92, -0.36, 29.25), "max": (0.92, 0.36, 31.87),
               "note": "stem, an open ring facing the road, a small bell"},
}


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


def fbm(p, f, octs=3, s=0):
    tot = norm = 0.0
    a = 1.0
    for o in range(octs):
        q = Vector((p[0] * f + (s + o * 5) * 13.17, p[1] * f + (s + o * 5) * 7.31, p[2] * f + (s + o * 5) * 3.77))
        tot += a * noise.noise(q)
        norm += a
        a *= .5
        f *= 2.02
    return tot / norm


def rows(a, b, sp):
    out, z = [a], a
    while True:
        z += sp
        if z >= b - 1e-6:
            break
        out.append(z)
    out.append(b)
    return out


# --------------------------------------------------------------------------- textures
def pn(rng, n, slope=1.0, lo=1.0, hi=None, ax=1.0, ay=1.0):
    """Periodic filtered noise, zero mean, unit deviation. ay > 1 stretches features along v."""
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

    def granite(base, var=1.0):
        c = np.array(base) * (1 + var * (.12 * big + .09 * mid + .06 * fine))[..., None]
        c = mix(c, (grit > 1.9) * .5, (.56, .55, .52))
        c = mix(c, (grit < -1.9) * .6, (.09, .09, .10))
        return c

    hs, rough = 1.0, np.full((n, n), .85)
    pits = pn(rng, n, .5, 40, 170)
    if zone in ("seal", "seal_b"):
        col = granite((.29, .30, .32) if zone == "seal" else (.33, .325, .315))
        if zone == "seal_b":
            col = mix(col, ns(.5, 1.6, big + .4 * mid) * .35, (.47, .46, .43))
        rain = pn(rng, n, 1.1, 2, 48, ax=1.0, ay=7.0)
        col = mix(col, ns(.6, 1.9, rain + .3 * big) * .28, (.15, .15, .15))
        col = mix(col, ns(1.5, 2.3, pits) * .55, (.13, .13, .14))
        h = .5 * big + .4 * mid + .3 * fine - .7 * ns(1.5, 2.3, pits)
        rough = .80 + .06 * fine
    elif zone in ("streak", "soot"):
        vs = pn(rng, n, 1.1, 2, 48, ax=1.0, ay=7.0)
        if zone == "streak":
            col = granite((.29, .30, .32))
            col = mix(col, ns(.1, 1.5, vs + .3 * big) * .6, (.10, .095, .09))
            col = mix(col, ns(1.2, 2.2, -vs) * .25, (.42, .41, .39))
        else:
            col = np.array((.12, .115, .11)) * (1 + .25 * vs + .12 * mid + .08 * fine)[..., None]
            col = mix(col, (grit > 2.2) * .4, (.26, .25, .24))
        h = .35 * vs + .35 * mid + .3 * fine
        rough = .86 + .05 * fine
    elif zone == "carved":
        chis = np.sin(2 * pi * (24 * x + 8 * y) + 1.4 * mid)
        col = granite((.22, .22, .235), .8) * (1 + .05 * chis)[..., None]
        col = mix(col, ns(.4, 1.6, -mid - .4 * big) * .45, (.09, .09, .095))
        h = .35 * chis + .3 * mid + .3 * fine
        rough = .87 + .04 * fine
    elif zone == "fracture":
        col = np.array((.37, .37, .38)) * (1 + .07 * big + .08 * mid + .07 * fine)[..., None]
        col = mix(col, (grit > 1.7) * .5, (.52, .51, .49))
        col = mix(col, (grit < -2.0) * .7, (.12, .12, .13))
        h = .5 * big + .5 * mid + .6 * fine
        rough = .88 + .05 * fine
        hs = 1.3
    elif zone == "ash":
        col = granite((.29, .30, .32))
        m = ns(-.7, .9, big + .5 * mid + .2 * fine)
        col = mix(col, m * .85, (.55, .54, .52))
        col = mix(col, (grit > 2.4) * m * .5, (.20, .19, .18))
        h = .3 * big + .25 * mid + .2 * fine
        rough = .90 + .05 * m
    elif zone == "grime":
        col = np.array((.17, .165, .15)) * (1 + .18 * big + .12 * mid + .06 * fine)[..., None]
        col = mix(col, ns(.3, 1.3, -big) * .5, (.10, .10, .09))
        col = mix(col, ((grit > 2.1) & (mid > .2)) * .8, (.40, .42, .34))
        h = .5 * big + .4 * mid + .35 * fine
        rough = .90
    elif zone == "lichen":
        col = granite((.29, .30, .32))
        m = ns(.1, .9, mid + .5 * big)
        col = mix(col, m * .85, (.37, .40, .32))
        ros = ns(1.3, 2.0, pn(rng, n, .6, 30, 120))
        col = mix(col, ros * m * .7, (.62, .63, .55))
        h = .4 * big + .3 * mid + .3 * fine + .5 * m + .3 * ros
        rough = .86 + .07 * m
    elif zone in ("plinth", "plinth_b"):
        col = granite((.34, .33, .31) if zone == "plinth" else (.30, .30, .29), 1.2)
        tm = np.sin(2 * pi * (14 * y + .3 * x) + 1.2 * mid)
        col = col * (1 + .04 * tm)[..., None]
        col = mix(col, ns(1.4, 2.2, pits) * .5, (.14, .14, .14))
        h = .5 * big + .45 * mid + .35 * fine + .25 * tm - .6 * ns(1.4, 2.2, pits)
        rough = .87 + .05 * fine
    elif zone in ("roof", "roof_b"):
        vs = pn(rng, n, 1.1, 2, 40, ax=1.0, ay=6.0)
        col = np.array((.20, .21, .22)) * (1 + .12 * big + .10 * mid + .06 * fine + .08 * vs)[..., None]
        col = mix(col, ((grit > 2.2) & (big > 0)) * .7, (.40, .42, .35))
        if zone == "roof_b":
            col = mix(col, ns(-.5, 1.0, big + .4 * mid) * .55, (.50, .49, .47))
        h = .45 * big + .35 * mid + .3 * fine + .2 * vs
        rough = .86 + .05 * fine
    elif zone == "bronze":
        m = ns(-.4, 1.0, big + .6 * mid)
        dim = pn(rng, n, .8, 16, 70)
        col = mix(np.ones((n, n, 3)) * np.array((.24, .165, .09)), m, (.13, .09, .055))
        col = col * (1 + .06 * fine + .05 * dim)[..., None]
        col = mix(col, (grit > 2.4) * .6, (.07, .05, .03))
        h = .3 * dim + .25 * fine
        rough = .40 + .18 * m + .05 * fine
    elif zone == "bronze_worn":
        sc = pn(rng, n, 1.0, 3, 80, ax=8.0, ay=1.0)
        col = np.array((.46, .35, .19)) * (1 + .07 * mid + .05 * fine)[..., None]
        col = mix(col, ns(.6, 1.8, sc) * .4, (.58, .45, .27))
        col = mix(col, ns(.4, 1.5, -big) * .35, (.36, .24, .12))
        h = .3 * sc + .2 * fine
        rough = .28 + .08 * fine
    else:  # bronze_dark
        col = np.array((.10, .075, .05)) * (1 + .22 * mid + .12 * fine)[..., None]
        col = mix(col, ns(.5, 1.6, big) * .4, (.19, .13, .08))
        h = .4 * mid + .3 * fine
        rough = .60 + .05 * fine
    cav = np.clip(.8 + .2 * (h - h.min()) / max(np.ptp(h), 1e-6), 0, 1.1)
    col = np.clip(col * cav[..., None], 0, 1)
    h = h * hs
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * .5
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * .5
    nx, ny = -dx * 1.3, -dy * 1.3
    ln = np.sqrt(nx * nx + ny * ny + 1)
    nrm = np.stack((.5 + .5 * nx / ln, .5 + .5 * ny / ln, .5 + .5 / ln), -1)
    return col, nrm, np.clip(np.broadcast_to(rough, (n, n)), .2, 1), METAL.get(zone, 0.0)


def atlas_images():
    base = np.ones((SIZE, SIZE, 4), dtype=np.float32)
    normal, rough, metal = np.ones_like(base), np.ones_like(base), np.ones_like(base)
    metal[..., :3] = 0
    for idx, zone in enumerate(CELLS):
        col, nrm, rgh, mtl = zone_tex(zone, 7300 + idx * 37)
        x0, y0 = (idx % 4) * CELL, (idx // 4) * CELL
        for dest, px in ((base, col), (normal, nrm), (rough, np.repeat(rgh[..., None], 3, -1))):
            dest[y0:y0 + CELL, x0:x0 + CELL, :3] = np.pad(px, ((PAD, PAD), (PAD, PAD), (0, 0)), mode="wrap")
        metal[y0:y0 + CELL, x0:x0 + CELL, :3] = mtl
    images = {}
    for name, data in (("Albedo", base), ("Normal", normal), ("Roughness", rough), ("Metalness", metal)):
        im = bpy.data.images.new(f"Seal_{name}_2048", width=SIZE, height=SIZE, alpha=False)
        im.colorspace_settings.name = "sRGB" if name == "Albedo" else "Non-Color"
        im.pixels.foreach_set(data.ravel())
        im.filepath_raw = str(WORK / f"Seal_{name}_2048.png")
        im.file_format = "PNG"
        im.save()
        im.pack()
        images[name] = im
    return images


def make_materials():
    """Stone and bronze share one atlas; bronze cells carry the metalness."""
    images = atlas_images()
    mats = {}
    for kind in ("Stone", "Bronze"):
        mat = bpy.data.materials.new(f"MAT_Seal_{kind}")
        mat.use_nodes = True
        tree = mat.node_tree
        sh = next(nd for nd in tree.nodes if nd.type == "BSDF_PRINCIPLED")
        nm = tree.nodes.new("ShaderNodeNormalMap")
        nm.inputs["Strength"].default_value = .8
        for name, im in images.items():
            node = tree.nodes.new("ShaderNodeTexImage")
            node.label, node.image = name, im
            sock = {"Albedo": sh.inputs["Base Color"], "Roughness": sh.inputs["Roughness"],
                    "Metalness": sh.inputs["Metallic"], "Normal": nm.inputs["Color"]}[name]
            tree.links.new(node.outputs["Color"], sock)
        tree.links.new(nm.outputs["Normal"], sh.inputs["Normal"])
        mats[kind.lower()] = mat
    return mats


# --------------------------------------------------------------------------- mesh part
class Part:
    """Polygon soup with per-face UVs, zones and tags; becomes one Blender object."""

    def __init__(self, name, T=T_STONE):
        self.name, self.T = name, T
        self.V, self.flag, self.F, self.UV, self.fz, self.ft = [], [], [], [], [], []
        self.N = None

    def addv(self, p):
        self.V.append(Vector(p))
        self.flag.append(0)
        self.N = None
        return len(self.V) - 1

    def addf(self, ids, uv=None, zone=None, tag="base"):
        self.F.append(list(ids))
        self.UV.append(uv)
        self.fz.append(zone)
        self.ft.append(tag)

    def loft(self, rings, zone=None, T=None, planar_hi=None):
        """Rings run along the axis and are CCW about it. A bare Vector is a pole."""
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
            planar = j >= hi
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
        for f, uv, z, t in zip(o.F, o.UV, o.fz, o.ft):
            self.addf([i + base for i in f], uv, z, t)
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

    def map(self, fn):
        if self.N is None:
            self.calc_normals()
        self.V = [Vector(fn(i, v, self.N[i])) for i, v in enumerate(self.V)]
        self.N = None

    def fract(self, fi):
        return all(self.flag[i] & FR for i in self.F[fi])

    def to_object(self, mat, coll, zone_fn, sharp=38, drop=None):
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
            n = n.normalized()
            c = sum(ps, Vector()) / len(ps)
            if drop and drop(c, n, self.ft[fi]):
                continue
            keep.append((fi, n, c))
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
        layer = mesh.uv_layers.new(name="Seal atlas")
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
        wn = obj.modifiers.new("WeightedNormal", "WEIGHTED_NORMAL")
        wn.mode = "FACE_AREA"
        wn.keep_sharp = True
        return obj


# --------------------------------------------------------------------------- closed solids for booleans
def tag_mat(tag):
    m = bpy.data.materials.get("TAG_" + tag)
    return m if m else bpy.data.materials.new("TAG_" + tag)


class Solid:
    def __init__(self):
        self.V, self.F = [], []

    def loft(self, rings, cap0=True, cap1=True):
        base, n = len(self.V), len(rings[0])
        for r in rings:
            self.V += [Vector(p) for p in r]
        for j in range(len(rings) - 1):
            a, b = base + j * n, base + (j + 1) * n
            for i in range(n):
                self.F.append([a + i, a + (i + 1) % n, b + (i + 1) % n, b + i])
        if cap0:
            self.F.append([base + i for i in reversed(range(n))])
        if cap1:
            self.F.append([base + (len(rings) - 1) * n + i for i in range(n)])

    def lathe(self, prof, o, ex, ey, ez, N):
        """prof: (r, h) pairs, h along ez; r == 0 makes a pole."""
        ids = []
        for r, h in prof:
            c = o + ez * h
            if r <= 1e-9:
                self.V.append(c)
                ids.append(len(self.V) - 1)
            else:
                ids.append([len(self.V) + k for k in range(N)])
                self.V += [c + (ex * cos(2 * pi * k / N) + ey * sin(2 * pi * k / N)) * r for k in range(N)]
        for a, b in zip(ids, ids[1:]):
            for i in range(N):
                i2 = (i + 1) % N
                if isinstance(a, int):
                    self.F.append([a, b[i2], b[i]])
                elif isinstance(b, int):
                    self.F.append([b, a[i], a[i2]])
                else:
                    self.F.append([a[i], a[i2], b[i2], b[i]])

    def box(self, c, hx, hy, hz):
        """c centre; hx, hy, hz half-axis vectors."""
        base = len(self.V)
        for sx in (-1, 1):
            for sy in (-1, 1):
                for sz in (-1, 1):
                    self.V.append(c + hx * sx + hy * sy + hz * sz)
        for q in ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)):
            self.F.append([base + i for i in q])

    def obj(self, name, tag, coll):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata([tuple(v) for v in self.V], [], self.F)
        mesh.update()
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(mesh)
        bm.free()
        mesh.materials.append(tag_mat(tag))
        o = bpy.data.objects.new(name, mesh)
        coll.objects.link(o)
        return o


def enum_pick(owner, prop, want):
    items = [i.identifier for i in owner.bl_rna.properties[prop].enum_items]
    return next((w for w in want if w in items), items[0])


def cut(base, cutters):
    """base: Solid; cutters: [(tag, Solid)]. Returns a bmesh of the difference and its face tag names."""
    scene = bpy.context.scene
    work = bpy.data.collections.new("cut_work")
    tools = bpy.data.collections.new("cut_tools")
    scene.collection.children.link(work)
    scene.collection.children.link(tools)
    bo = base.obj("cut_base", "base", work)
    for k, (tag, s) in enumerate(cutters):
        s.obj(f"cut_{tag}_{k}", tag, tools)
    mod = bo.modifiers.new("Cut", "BOOLEAN")
    mod.operation = "DIFFERENCE"
    mod.operand_type = "COLLECTION"
    mod.collection = tools
    mod.solver = enum_pick(mod, "solver", ("EXACT", "MANIFOLD", "FLOAT"))
    if "use_self" in mod.bl_rna.properties:
        mod.use_self = True
    if "material_mode" in mod.bl_rna.properties:
        mod.material_mode = "TRANSFER"
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    mesh = bpy.data.meshes.new_from_object(bo.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
    names = [m.name[4:] if m and m.name.startswith("TAG_") else "base" for m in mesh.materials] or ["base"]
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bpy.data.meshes.remove(mesh)
    for c in (tools, work):
        for o in list(c.objects):
            me = o.data
            bpy.data.objects.remove(o)
            bpy.data.meshes.remove(me)
        bpy.data.collections.remove(c)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    return bm, names


def split_large(bm, step):
    """Bisect faces wider than ~step on a world grid so per-face atlas UVs stay inside one cell."""
    def ext(f, ax):
        vals = [v.co[ax] for v in f.verts]
        return min(vals), max(vals)
    for ax in range(3):
        lo = min(v.co[ax] for v in bm.verts)
        hi = max(v.co[ax] for v in bm.verts)
        k = floor(lo / step) + 1
        while k * step < hi:
            c = k * step
            fs = []
            for f in bm.faces:
                a, b = ext(f, ax)
                if b - a > step * .75 and a < c - 1e-4 and b > c + 1e-4:
                    fs.append(f)
            if fs:
                geom = set(fs)
                for f in fs:
                    geom.update(f.edges)
                    geom.update(f.verts)
                co, no = Vector(), Vector()
                co[ax], no[ax] = c, 1.0
                bmesh.ops.bisect_plane(bm, geom=list(geom), dist=1e-6, plane_co=co, plane_no=no)
            k += 1


def part_from_bm(name, bm, T, names):
    p = Part(name, T)
    bm.verts.index_update()
    p.V = [v.co.copy() for v in bm.verts]
    p.flag = [0] * len(p.V)
    for f in bm.faces:
        p.addf([v.index for v in f.verts], None, None, names[min(f.material_index, len(names) - 1)])
    bm.free()
    return p


def solid_from_part(part):
    s = Solid()
    s.V = [v.copy() for v in part.V]
    s.F = [list(f) for f in part.F]
    return s


def part_from_solid(name, solid, T, step):
    bm = bmesh.new()
    vs = [bm.verts.new(v) for v in solid.V]
    for f in solid.F:
        bm.faces.new([vs[i] for i in f])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    split_large(bm, step)
    return part_from_bm(name, bm, T, ["base"])


# --------------------------------------------------------------------------- shape helpers
def super_poly(w, d, e, steps=720):
    th = np.linspace(0, 2 * pi, steps, endpoint=False)
    c, s = np.cos(th), np.sin(th)
    return np.stack([w / 2 * np.sign(c) * np.abs(c) ** (2 / e), d / 2 * np.sign(s) * np.abs(s) ** (2 / e)], 1)


def poly_resample(P, F):
    Q = np.vstack([P, P[:1]])
    seg = np.hypot(*np.diff(Q, axis=0).T)
    cum = np.concatenate([[0], np.cumsum(seg)])
    t = cum[-1] * np.asarray(F)
    return np.stack([np.interp(t, cum, Q[:, 0]), np.interp(t, cum, Q[:, 1])], 1)


def fractions(N):
    return np.arange(N) / N


def ring_pts(F, w, d, e, z):
    return [Vector((x, y, z)) for x, y in poly_resample(super_poly(w, d, e), F)]


def circle_ring(N, r, z):
    return [Vector((r * cos(2 * pi * i / N), r * sin(2 * pi * i / N), z)) for i in range(N)]


def rrect(w, d, r, seg=3):
    """CCW rounded rectangle; its flat sides are exactly x = +-w/2 and y = +-d/2."""
    pts = []
    for cx, cy, a0 in ((w / 2 - r, d / 2 - r, 0), (-(w / 2 - r), d / 2 - r, 90),
                       (-(w / 2 - r), -(d / 2 - r), 180), (w / 2 - r, -(d / 2 - r), 270)):
        for k in range(seg + 1):
            a = radians(a0 + 90 * k / seg)
            pts.append((cx + r * cos(a), cy + r * sin(a)))
    return pts


def block(part, w, d, z0, z1, e=16, sp=.4, bevel=.1, cap=True):
    N = max(16, int(2 * (w + d) * .93 / sp) + 1)
    F = fractions(N)
    h = z1 - z0
    b = min(bevel, h / 3)
    lay = [(0, b * .85), (b * .35, b * .30), (b, 0)]
    lay += [(z, 0) for z in rows(b, h - b, sp)[1:-1]]
    lay += [(h - b, 0), (h - b * .35, b * .30), (h, b * .85)]
    rings = [ring_pts(F, w - 2 * ins, d - 2 * ins, e, z0 + z) for z, ins in lay]
    n_side = len(rings)
    if cap:
        k = max(2, ceil(min(w, d) / 2 / sp))
        for j in range(1, k):
            s = 1 - j / k
            rings.append(ring_pts(F, (w - 2 * b * .85) * s, (d - 2 * b * .85) * s, e, z1))
        rings.append(Vector((0, 0, z1)))
    part.loft(rings, planar_hi=n_side - 1 if cap else None)


def profile_loft(part, spec, e, N, cap=True, sp=.4, zone=None):
    """spec: (w, d, z) rings bottom to top, then an optional planar cap closing to the axis."""
    F = fractions(N)
    rings = [ring_pts(F, w, d, e, z) for w, d, z in spec]
    n_side = len(rings)
    if cap:
        w, d, z = spec[-1]
        k = max(2, ceil(min(w, d) / 2 / sp))
        for j in range(1, k):
            s = 1 - j / k
            rings.append(ring_pts(F, w * s, d * s, e, z))
        rings.append(Vector((0, 0, z)))
    part.loft(rings, zone=zone, planar_hi=n_side - 1 if cap else None)


def erode(part, amp, f, amp2, f2, seed, mask=None):
    def fn(i, p, n):
        k = 1.0 if mask is None else mask(p, n)
        return p + n * k * (amp * fbm(p, f, 3, seed) * 1.7 + amp2 * fbm(p, f2, 2, seed + 9) * 1.7)
    part.map(fn)


def chips(part, rng, count, depth=(.12, .4), radius=(.5, 1.3), ok=None, top=.3):
    """Plane-cut chips at the most convex vertices (the route_markers.py method)."""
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


def lathe(part, prof, o, axis, N, zone=None, ex=None):
    """Surface of revolution into a Part; prof (r, h) runs along axis, r == 0 is a pole."""
    axis = axis.normalized()
    if ex is None:
        ex = axis.cross(Vector((0, 0, 1))) if abs(axis.z) < .9 else Vector((1, 0, 0))
    ex = (ex - axis * ex.dot(axis)).normalized()
    ey = axis.cross(ex)
    rings = []
    for r, h in prof:
        c = o + axis * h
        rings.append(c if r <= 1e-9 else [c + (ex * cos(2 * pi * k / N) + ey * sin(2 * pi * k / N)) * r for k in range(N)])
    part.loft(rings, zone=zone)


def torus(part, c, ex, ey, R, r, NM, Nm, zone=None):
    ez = ex.cross(ey)
    base = len(part.V)
    cores = []
    for i in range(NM):
        a = 2 * pi * i / NM
        d = ex * cos(a) + ey * sin(a)
        cores.append(c + d * R)
        for j in range(Nm):
            b = 2 * pi * j / Nm
            part.addv(c + d * R + (d * cos(b) + ez * sin(b)) * r)
    T = part.T
    su, sv = 2 * pi * R / NM / T, 2 * pi * r / Nm / T
    for i in range(NM):
        for j in range(Nm):
            i2, j2 = (i + 1) % NM, (j + 1) % Nm
            ids = [base + i * Nm + j, base + i2 * Nm + j, base + i2 * Nm + j2, base + i * Nm + j2]
            uv = [(i * su, j * sv), ((i + 1) * su, j * sv), ((i + 1) * su, (j + 1) * sv), (i * su, (j + 1) * sv)]
            p0, p1, p3 = part.V[ids[0]], part.V[ids[1]], part.V[ids[3]]
            if (p1 - p0).cross(p3 - p0).dot(p0 - cores[i]) < 0:
                ids, uv = ids[::-1], uv[::-1]
            part.addf(ids, uv, zone)


# --------------------------------------------------------------------------- zone rules
# Zones change only at geometric breaks (a new stone, a carving, a tier, a facing). Noise-driven
# zones on a flat face step along the face grid and read as pixel blocks.
def zone_shaft(stone, grime_below=None):
    def fn(part, fi, n, c):
        tag = part.ft[fi]
        if tag == "chip" or part.fract(fi):
            return "fracture"
        if tag == "carve":
            return "soot" if abs(n.y) > .9 and abs(c.y) < FACE_Y - .3 else "carved"
        if n.z > .6:
            return "ash"
        if n.z < -.6:
            return "soot"
        if grime_below is not None and c.z < grime_below:
            return "grime"
        return stone
    return fn


def zone_plinth(part, fi, n, c):
    if part.fract(fi):
        return "fracture"
    if n.z > .6:
        return "lichen" if c.z < .9 else "ash"
    if c.z < .45:
        return "grime"
    return "plinth_b" if .75 < c.z < 1.7 else "plinth"


def zone_roof(part, fi, n, c):
    if part.fract(fi):
        return "fracture"
    if n.z < -.3:
        return "soot"
    return "roof_b" if n.z > .8 else "roof"


def zone_bronze(part, fi, n, c):
    if n.z < -.55:
        return "bronze_dark"
    if .3 < abs(n.z) < .9:
        return "bronze_worn"
    return "bronze"


# --------------------------------------------------------------------------- pieces
def s1_dims(z):
    t = clamp((z - S1_Z[0]) / (S1_Z[1] - S1_Z[0]))
    return lerp(S1_BOT[0], S1_TOP[0], t), lerp(S1_BOT[1], S1_TOP[1], t)


def chip_box(rng, corner, out, z, size=(.45, .95), depth=(.12, .3)):
    """Two freely turned boxes that bite `depth` into a vertical arris, leaving irregular facets."""
    s = Solid()
    ox = Vector((out[0], out[1], 0)).normalized()
    for k in range(2):
        q = Vector((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, 1))).normalized()
        rot = Quaternion(q).to_matrix()
        half = [rot.col[i] * rng.uniform(*size) / 2 for i in range(3)]
        support = sum(abs(h.dot(ox)) for h in half)
        d = rng.uniform(*depth) * (1 if k == 0 else .6)
        c = Vector((corner[0], corner[1], z + rng.uniform(-.25, .25) * k)) + ox * (support - d)
        s.box(c, *half)
    return s


def build_plinth(mat, coll):
    rng = random.Random(911)
    p = Part(f"{NAME}__Plinth", T_STONE)
    block(p, 9.8, 9.8, -2.0, .75, e=18, sp=.4, bevel=.12)
    block(p, 8.8, 8.8, .7, 1.7, e=18, sp=.38, bevel=.1)
    spec = [(8.25, 8.25, 1.66), (8.3, 8.3, 1.7), (8.3, 8.3, 1.84), (8.18, 8.18, 1.94), (7.96, 7.96, 2.08),
            (7.82, 7.82, 2.26), (7.74, 7.74, 2.42), (7.7, 7.7, 2.6)]
    profile_loft(p, spec, 18, 104, sp=.4)
    erode(p, .05, .5, .025, 2.4, 61, mask=lambda q, n: sstep(-2.0, -1.7, q.z) * (1.0 if q.z < 1.75 else .6))
    chips(p, rng, 9, (.08, .22), (.35, .8), ok=lambda q, n: q.z > -.2)
    return [p.to_object(mat, coll, zone_plinth, drop=lambda c, n, t: c.z < -1.95 and n.z < -.9)]


def build_lower_shaft(mat, coll):
    rng = random.Random(912)
    base = Part("s1")
    zl = rows(S1_Z[0], S1_Z[1], .3)
    N = 96
    F = fractions(N)
    rings = [Vector((0, 0, S1_Z[0]))] + [ring_pts(F, *s1_dims(z), 16, z) for z in zl]
    w, d = S1_TOP
    for j in range(1, 6):
        s = 1 - j / 6
        rings.append(ring_pts(F, w * s, d * s, 16, S1_Z[1]))
    rings.append(Vector((0, 0, S1_Z[1])))
    base.loft(rings)
    cutters = []
    for sgn in (-1, 1):
        s = Solid()
        x0, x1, z0, z1 = -2.3, 2.3, 3.7, 10.6
        rs = []
        for grow, depth in ((.25, -.6), (.09, 0.0), (0.0, .14)):
            pts = []
            for x, z in ((x0 - grow, z0 - grow), (x1 + grow, z0 - grow), (x1 + grow, z1 + grow), (x0 - grow, z1 + grow)):
                pts.append(Vector((x, sgn * (s1_dims(z)[1] / 2 - depth), z)))
            rs.append(pts)
        s.loft(rs)
        cutters.append(("carve", s))
    for k in range(6):
        sx, sy = rng.choice((-1, 1)), rng.choice((-1, 1))
        z = rng.uniform(3.2, 11.0)
        w, d = s1_dims(z)
        k_ = 2 ** (-1 / 16)
        cutters.append(("chip", chip_box(rng, (sx * w / 2 * k_, sy * d / 2 * k_), (sx, sy), z)))
    bm, names = cut(solid_from_part(base), cutters)
    split_large(bm, .6)
    p = part_from_bm(f"{NAME}__LowerShaft", bm, T_STONE, names)
    erode(p, .022, .5, .012, 2.2, 62)
    return [p.to_object(mat, coll, zone_shaft("seal_b", grime_below=3.3),
                        drop=lambda c, n, t: c.z < S1_Z[0] + .02 and n.z < -.9)]


def socket_cutters(sgn):
    """Carved ring, its notches, the corner spandrels and the incised lines for one sigil face."""
    o = Vector((0, sgn * FACE_Y, SOCKET_Z))
    ex, ey, ez = Vector((1, 0, 0)), Vector((0, 0, 1)), Vector((0, -sgn, 0))   # ez points into the stone
    ring = Solid()
    prof = [(0, -1.0), (3.12, -1.0), (3.12, -.02), (3.0, .08), (2.66, .08), (2.62, .05), (2.58, .03),
            (2.53, .03), (2.50, .07), (2.50, .36), (2.46, .40), (0, .40)]
    ring.lathe(prof, o, ex, ey, ez, 128)
    out = [("carve", ring)]
    for k in range(16):
        a = 2 * pi * (k + .5) / 16
        rd = ex * cos(a) + ey * sin(a)
        tg = ex * -sin(a) + ey * cos(a)
        s = Solid()
        s.box(o + rd * 2.82 + ez * -.1, rd * .12, tg * .035, ez * .25)
        out.append(("carve", s))
    h, rc = 3.2, 3.37
    v0 = sqrt(rc * rc - h * h)
    a0, a1 = atan2(v0, h), atan2(h, v0)
    for su in (-1, 1):
        for sv in (-1, 1):
            poly = [(h, v0), (h, h), (v0, h)]
            poly += [(rc * cos(a1 - (a1 - a0) * t / 20), rc * sin(a1 - (a1 - a0) * t / 20)) for t in range(1, 20)]
            rs = []
            for dpt in (-.5, .09):
                rs.append([o + ex * (su * u) + ey * (sv * v) + ez * dpt for u, v in poly])
            s = Solid()
            s.loft(rs)
            out.append(("carve", s))
    for vz in (-3.62, -3.47, 3.47, 3.62):
        sec = [(vz - .06, -.3), (vz + .06, -.3), (vz + .06, 0.0), (vz, .06), (vz - .06, 0.0)]
        rs = [[o + ex * xx + ey * v + ez * dpt for v, dpt in sec] for xx in (-h, h)]
        s = Solid()
        s.loft(rs)
        out.append(("carve", s))
    return out


def build_seal_block(mat, coll):
    rng = random.Random(913)
    base = Solid()
    sec = rrect(S2_W, S2_D, .12)
    base.loft([[Vector((x, y, z)) for x, y in sec] for z in S2_Z])
    cutters = socket_cutters(-1) + socket_cutters(1)
    cx, cy = S2_W / 2 - .12 * (1 - 1 / sqrt(2)), S2_D / 2 - .12 * (1 - 1 / sqrt(2))
    for k in range(7):
        sx, sy = rng.choice((-1, 1)), rng.choice((-1, 1))
        z = rng.choice((rng.uniform(12.5, 13.3), rng.uniform(20.7, 21.5)))
        cutters.append(("chip", chip_box(rng, (sx * cx, sy * cy), (sx, sy), z, (.4, .8), (.1, .22))))
    bm, names = cut(base, cutters)
    split_large(bm, .6)
    p = part_from_bm(f"{NAME}__SealBlock", bm, T_STONE, names)
    return [p.to_object(mat, coll, zone_shaft("seal"), drop=lambda c, n, t: c.z < S2_Z[0] + .02 and n.z < -.99)]


def build_upper_shaft(mat, coll):
    rng = random.Random(914)
    p = Part(f"{NAME}__UpperShaft", T_STONE)
    N = 104
    spec = [(6.9, 6.4, 21.75)]          # starts inside the seal block, under band B
    for z in rows(22.0, 25.05, .3):
        t = (z - 22.0) / 3.05
        spec.append((lerp(7.02, 6.75, t), lerp(6.52, 6.25, t), z))
    profile_loft(p, spec, 16, N, cap=False)
    cor = [(6.6, 6.1, 24.95), (6.8, 6.3, 25.0), (7.05, 6.55, 25.1), (7.4, 6.9, 25.22), (7.75, 7.25, 25.32),
           (8.0, 7.5, 25.4), (8.1, 7.6, 25.47), (8.1, 7.6, 25.7), (8.1, 7.6, 25.9), (8.0, 7.5, 25.98)]
    profile_loft(p, cor, 16, 120, sp=.4)
    erode(p, .02, .55, .01, 2.4, 64)
    chips(p, rng, 7, (.08, .22), (.4, .9), ok=lambda q, n: q.z > 25.3)
    return [p.to_object(mat, coll, zone_shaft("streak"))]


def build_roof(mat, coll):
    rng = random.Random(915)
    p = Part(f"{NAME}__Roof", T_STONE)
    N, e, K = 288, 10, 64
    F = fractions(N)

    def ring(w, d, z, up, tile, hip):
        P = poly_resample(super_poly(w, d, e), F)
        a, b = w / 2, d / 2
        prod = np.abs(P[:, 0]) / a * np.abs(P[:, 1]) / b
        seg = np.hypot(*np.diff(np.vstack([P, P[:1]]), axis=0).T)
        per = seg.sum()
        corners = []
        for qx in (1, -1):
            for qy in (1, -1):
                m = np.where((np.sign(P[:, 0]) == qx) & (np.sign(P[:, 1]) == qy), prod, -1)
                corners.append(F[int(np.argmax(m))])
        out = []
        for k, (x, y) in enumerate(P):
            df = min(min(abs(F[k] - fc), 1 - abs(F[k] - fc)) for fc in corners) * per
            wc = exp(-(df / 1.5) ** 2)
            hp = exp(-(df / .16) ** 2)
            ridge = abs(sin(pi * K * F[k])) ** .7
            fl = 1 + .04 * up * wc
            out.append(Vector((x * fl, y * fl, z + .45 * up * wc * wc + tile * .045 * ridge * (1 - hp) + hip * .13 * hp)))
        return out

    rings = [ring(7.7, 7.2, 25.97, 0, 0, 0), ring(8.7, 8.5, 26.08, .85, 0, 0), ring(9.1, 8.9, 26.18, 1, 0, 0),
             ring(9.1, 8.9, 26.38, 1, 0, 0), ring(8.95, 8.75, 26.45, 1, .3, .5)]
    for s in np.linspace(0, 1, 15)[1:]:
        rings.append(ring(8.95 - 7.05 * s, 8.75 - 6.85 * s, 26.45 + 1.95 * s ** 1.6, (1 - s) ** 3, 1 - .4 * s, 1))
    n_side = len(rings)
    rings.append(ring(1.2, 1.2, 28.43, 0, 0, 0))
    rings.append(Vector((0, 0, 28.45)))
    p.loft(rings, planar_hi=n_side - 1)
    knob = [(0, 28.3), (1.0, 28.36), (1.0, 28.5), (.86, 28.62), (.63, 28.75), (.58, 28.85), (.68, 28.95), (.73, 29.08),
            (.64, 29.2), (.44, 29.3), (.25, 29.37), (0, 29.42)]
    lathe(p, [(r, z) for r, z in knob], Vector((0, 0, 0)), Vector((0, 0, 1)), 48)
    erode(p, .012, .6, .008, 2.6, 65)
    chips(p, rng, 5, (.06, .16), (.3, .7), ok=lambda q, n: 26.1 < q.z < 26.9)
    return [p.to_object(mat, coll, zone_roof)]


def band(p, z0, z1, below, above, e=18, N=160):
    """Bronze collar. below/above: (w, d) of the stone at its lower and upper edge."""
    F = fractions(N)
    wo, do = max(below[0], above[0]) + .38, max(below[1], above[1]) + .38
    c = .07
    spec = [(below[0] - .2, below[1] - .2, z0), (wo - .1, do - .1, z0), (wo, do, z0 + c),
            (wo + .04, do + .04, (z0 + z1) / 2), (wo, do, z1 - c), (wo - .1, do - .1, z1), (above[0] - .2, above[1] - .2, z1)]
    p.loft([ring_pts(F, w, d, e, z) for w, d, z in spec])
    M = 24
    Fr = (np.arange(M) + .5) / M
    P = poly_resample(super_poly(wo + .04, do + .04, e), Fr)
    Pn = poly_resample(super_poly(wo + .04, do + .04, e), Fr + 1e-3)
    for (x, y), (x2, y2) in zip(P, Pn):
        nrm = Vector((y2 - y, -(x2 - x), 0)).normalized()
        if nrm.dot(Vector((x, y, 0))) < 0:
            nrm = -nrm
        rivet(p, Vector((x, y, (z0 + z1) / 2)), nrm)


def rivet(p, at, nrm, r=.12):
    prof = [(r, -.03), (r * 1.04, .02), (r * .92, .06), (r * .62, .09), (0, .105)]
    lathe(p, prof, at, nrm, 10, zone="bronze_worn")


def build_bands(mat, coll):
    p = Part(f"{NAME}__Bands", T_BRONZE)
    band(p, *BAND_A, S1_TOP, (S2_W, S2_D))
    band(p, *BAND_B, (S2_W, S2_D), (S2_W, S2_D))
    return [p.to_object(mat, coll, zone_bronze)]


def strap_solid(s, sgn, z0, z1, hw):
    sec = [(-.08, -.55), (.08, -.55), (.11, -.52), (.11, .52), (.08, .55), (-.08, .55)]
    rs = []
    for z in (z0, z1):
        rs.append([Vector((sgn * (hw(z) + ox), oy * sgn, z)) for ox, oy in sec])
    s.loft(rs)


def build_straps(mat, coll):
    s = Solid()
    for sgn in (-1, 1):
        strap_solid(s, sgn, 2.55, BAND_A[0] + .05, lambda z: s1_dims(z)[0] / 2)
        strap_solid(s, sgn, BAND_A[1] - .05, BAND_B[0] + .05, lambda z: S2_W / 2)
        plate = [(-.31, 17.98), (.31, 17.98), (.34, 18.01), (.34, 18.59), (.31, 18.62), (-.31, 18.62), (-.34, 18.59), (-.34, 18.01)]
        s.loft([[Vector((sgn * x, y, z)) for y, z in plate] for x in (3.58, 3.72)])
    p = part_from_solid(f"{NAME}__Straps", s, T_BRONZE, .8)
    for sgn in (-1, 1):
        nrm = Vector((sgn, 0, 0))
        for z in np.arange(3.2, BAND_A[0] - .3, 1.15):
            rivet(p, Vector((sgn * (s1_dims(z)[0] / 2 + .11), 0, z)), nrm)
        for z in np.arange(13.0, BAND_B[0] - .3, 1.1):
            if not 17.6 < z < 19.0:
                rivet(p, Vector((sgn * (S2_W / 2 + .11), 0, z)), nrm)
        for dz in (-.18, .18):
            rivet(p, Vector((sgn * 3.72, 0, 18.3 + dz)), nrm, .07)
        torus(p, Vector((sgn * 3.80, 0, 18.3)), Vector((1, 0, 0)), Vector((0, 0, 1)), .16, .04, 20, 8)
        torus(p, Vector((sgn * 3.80, 0, 17.71)), Vector((0, 1, 0)), Vector((0, 0, 1)), .55, .07, 40, 10)
    return [p.to_object(mat, coll, zone_bronze)]


def build_finial(mat, coll):
    p = Part(f"{NAME}__Finial", T_BRONZE)
    up = Vector((0, 0, 1))
    stem = [(.2, 29.25), (.2, 29.4), (.3, 29.42), (.32, 29.5), (.3, 29.58), (.2, 29.6), (.17, 29.9), (.19, 30.0),
            (.17, 30.15), (0, 30.17)]
    lathe(p, [(r, z) for r, z in stem], Vector((0, 0, 0)), up, 24)
    c = Vector((0, 0, 30.9))
    torus(p, c, Vector((1, 0, 0)), Vector((0, 0, 1)), .8, .12, 64, 12)
    for a in (45, 135, 225, 315):
        d = Vector((cos(radians(a)), 0, sin(radians(a))))
        lathe(p, [(.075, -.04), (.07, .08), (.035, .2), (0, .3)], c + d * .9, d, 10)
    torus(p, Vector((0, 0, 31.70)), Vector((0, 1, 0)), Vector((0, 0, 1)), .17, .035, 16, 6)
    bell = [(0, 31.46), (.16, 31.45), (.27, 31.30), (.31, 31.10), (.34, 30.90), (.35, 30.82), (.36, 30.78),
            (.32, 30.78), (.30, 30.85), (.28, 31.05), (.24, 31.25), (.14, 31.40), (0, 31.42)]
    bell = bell[::-1]   # inner pole first, down the inside, out over the lip, up the outside
    lathe(p, [(r, z) for r, z in bell], Vector((0, 0, 0)), up, 32)
    lathe(p, [(.05, 31.43), (.05, 31.52), (0, 31.53)], Vector((0, 0, 0)), up, 8)
    return [p.to_object(mat, coll, zone_bronze)]


BUILDERS = [("Plinth", build_plinth, "stone"), ("LowerShaft", build_lower_shaft, "stone"),
            ("SealBlock", build_seal_block, "stone"), ("UpperShaft", build_upper_shaft, "stone"),
            ("Roof", build_roof, "stone"), ("Bands", build_bands, "bronze"),
            ("Straps", build_straps, "bronze"), ("Finial", build_finial, "bronze")]


# --------------------------------------------------------------------------- checks
def mesh_info(obj):
    mesh = obj.data
    mesh.calc_loop_triangles()
    tris = len(mesh.loop_triangles)
    if not 0 < tris < LIMIT:
        raise ValueError(f"{obj.name}: {tris} triangles is outside the {LIMIT} budget")
    if len(mesh.materials) != 1 or not mesh.uv_layers.active:
        raise ValueError(f"{obj.name}: needs one material and UVs")
    co = np.array([tuple(v.co) for v in mesh.vertices])
    return tris, co.min(0), co.max(0), co


def topology(obj):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    boundary = sum(1 for e in bm.edges if len(e.link_faces) == 1)
    nonman = sum(1 for e in bm.edges if len(e.link_faces) > 2)
    flipped = 0
    for e in bm.edges:
        if len(e.link_loops) == 2 and e.link_loops[0].vert == e.link_loops[1].vert:
            flipped += 1
    parent = list(range(len(bm.faces)))

    def find(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i
    bm.faces.index_update()
    for e in bm.edges:
        fs = [f.index for f in e.link_faces]
        for f in fs[1:]:
            parent[find(f)] = find(fs[0])
    shells = len({find(i) for i in range(len(bm.faces))})
    bm.free()
    return {"open_edges": boundary, "nonmanifold_edges": nonman, "flipped_edges": flipped, "shells": shells}


def run_checks(objs):
    dg = bpy.context.evaluated_depsgraph_get()
    trees = {k: BVHTree.FromObject(o, dg) for k, o in objs.items()}
    hard, notes = [], {}
    allco = np.vstack([np.array([tuple(v.co) for v in o.data.vertices]) for o in objs.values()])
    lo, hi = allco.min(0), allco.max(0)
    notes["height_above_grade"] = round(float(hi[2]), 3)
    notes["depth_below_grade"] = round(float(-lo[2]), 3)
    if not 30.0 <= hi[2] <= 32.0:
        hard.append(f"height {hi[2]:.2f} outside 30-32")
    if lo[2] < -2.0 - 1e-3:
        hard.append(f"plinth reaches {lo[2]:.2f}, below -2")
    up = allco[allco[:, 2] > 4.0]
    notes["max_abs_x_above_z4"] = round(float(np.abs(up[:, 0]).max()), 3)
    notes["max_abs_y_above_z4"] = round(float(np.abs(up[:, 1]).max()), 3)
    notes["footprint"] = [round(float(hi[0] - lo[0]), 3), round(float(hi[1] - lo[1]), 3)]
    if notes["max_abs_x_above_z4"] > 5 or notes["max_abs_y_above_z4"] > 5:
        hard.append("something above Z=4 passes |X| or |Y| = 5")
    if notes["footprint"][0] > 10 or notes["footprint"][1] > 10:
        hard.append("footprint wider than 10 x 10")

    def first_hit(o, d, dist=200.0):
        best = None
        for t in trees.values():
            loc, nrm, idx, dd = t.ray_cast(o, d, dist)
            if loc is not None and (best is None or dd < best[1]):
                best = (loc, dd)
        return best

    face_err, socket_floor, blocked, rays = 0.0, [], 0, 0
    for sgn in (-1, 1):
        for k in range(24):
            a = 2 * pi * k / 24
            x, z = 3.24 * cos(a), SOCKET_Z + 3.24 * sin(a)
            hit = first_hit(Vector((x, sgn * 10, z)), Vector((0, -sgn, 0)))
            face_err = max(face_err, abs(abs(hit[0].y) - FACE_Y) if hit else 9.0)
        for r in (0, .8, 1.6, 2.2, 2.45):
            for k in range(12 if r else 1):
                a = 2 * pi * k / 12
                hit = first_hit(Vector((r * cos(a), sgn * 10, SOCKET_Z + r * sin(a))), Vector((0, -sgn, 0)))
                socket_floor.append(abs(hit[0].y) if hit else 0.0)
        for eye in (Vector((0, sgn * (DISC_FACE + 40), SOCKET_Z)), Vector((0, sgn * (DISC_FACE + 40), 5.5))):
            for r in (0, .8, 1.6, 2.28):
                for k in range(16 if r else 1):
                    a = 2 * pi * k / 16
                    tgt = Vector((r * cos(a), sgn * DISC_FACE, SOCKET_Z + r * sin(a)))
                    d = tgt - eye
                    rays += 1
                    if first_hit(eye, d.normalized(), d.length - 1e-3):
                        blocked += 1
    notes["sigil_face_plane_error"] = round(face_err, 5)
    notes["socket_floor_abs_y_max"] = round(max(socket_floor), 4)
    notes["disc_visibility_rays"] = {"cast": rays, "blocked": blocked}
    if face_err > .002:
        hard.append(f"sigil face is off the |Y|=3.25 plane by {face_err:.4f}")
    if max(socket_floor) > FACE_Y - .35:
        hard.append("socket is not clear to 0.35 deep inside radius 2.45")
    if blocked:
        hard.append(f"{blocked} of {rays} rays to the disc face are blocked")
    disc = Solid()
    inside = 0
    for sgn in (-1, 1):
        disc.lathe([(0, 0), (DISC_R, 0), (DISC_R, DISC_T), (0, DISC_T)], Vector((0, sgn * (DISC_FACE - DISC_T), SOCKET_Z)),
                   Vector((1, 0, 0)), Vector((0, 0, 1)), Vector((0, sgn, 0)), 64)
        m = (np.abs(allco[:, 1]) >= DISC_FACE - DISC_T) & (np.abs(allco[:, 1]) <= DISC_FACE) & \
            (np.hypot(allco[:, 0], allco[:, 2] - SOCKET_Z) < DISC_R)
        inside += int(m.sum())
    dtree = BVHTree.FromPolygons([tuple(v) for v in disc.V], disc.F)
    hits = sum(len(t.overlap(dtree)) for t in trees.values())
    notes["disc_volume_intersections"] = hits + inside
    if hits + inside:
        hard.append("geometry enters the disc volume")
    gaps = {}
    for k, spec in PARTS.items():
        par = spec["parent"]
        if par:
            ov = len(trees[k].overlap(trees[par]))
            gaps[f"{k}->{par}"] = "touching" if ov else "GAP"
            if not ov:
                hard.append(f"{k} does not touch {par}")
    notes["parent_contact"] = gaps
    zf = {}
    keys = list(objs)
    for i, a in enumerate(keys):
        me = objs[a].data
        for b in keys[i + 1:]:
            cnt = 0
            for poly in me.polygons:
                loc, nrm, idx, dd = trees[b].find_nearest(poly.center, .003)
                if loc is not None and abs(nrm.dot(poly.normal)) > .999:
                    cnt += 1
            if cnt:
                zf[f"{a}/{b}"] = cnt
    notes["coplanar_face_pairs"] = zf
    if zf:
        hard.append(f"coplanar faces between parts: {zf}")
    return hard, notes


# --------------------------------------------------------------------------- export
def export_glb(objs, path):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", use_selection=True, export_apply=True,
                              export_yup=True, export_normals=True, export_texcoords=True,
                              export_materials="EXPORT", export_image_format="JPEG", export_jpeg_quality=88)
    if not path.is_file() or path.stat().st_size < 1000:
        raise RuntimeError(f"Empty export: {path}")


def reimport(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(path))
    out, lo, hi = {}, np.full(3, 1e9), np.full(3, -1e9)
    for o in bpy.context.scene.objects:
        if o.type != "MESH":
            continue
        me = o.data
        me.calc_loop_triangles()
        co = np.array([tuple(o.matrix_world @ v.co) for v in me.vertices])
        lo, hi = np.minimum(lo, co.min(0)), np.maximum(hi, co.max(0))
        out[o.name] = {"triangles": len(me.loop_triangles), "materials": [m.name for m in me.materials if m]}
    return {"meshes": out, "bounds_min": [round(float(v), 3) for v in lo], "bounds_max": [round(float(v), 3) for v in hi]}


# --------------------------------------------------------------------------- renders
def collection(name):
    c = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(c)
    return c


def flat_mat(name, rgb, emit=0.0, rough=.6):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    sh = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    sh.inputs["Base Color"].default_value = (*rgb, 1)
    sh.inputs["Roughness"].default_value = rough
    if emit:
        sh.inputs["Emission Color"].default_value = (*rgb, 1)
        sh.inputs["Emission Strength"].default_value = emit
    return mat


def setup_scene(scene):
    w = bpy.data.worlds.new("Ashen sky")
    scene.world = w
    w.use_nodes = True
    tree = w.node_tree
    bg = next(n for n in tree.nodes if n.type == "BACKGROUND")
    co = tree.nodes.new("ShaderNodeTexCoord")
    sep = tree.nodes.new("ShaderNodeSeparateXYZ")
    ramp = tree.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = .0
    ramp.color_ramp.elements[0].color = (.66, .64, .60, 1)
    ramp.color_ramp.elements[1].position = .6
    ramp.color_ramp.elements[1].color = (.34, .40, .50, 1)
    tree.links.new(co.outputs["Normal"], sep.inputs[0])
    tree.links.new(sep.outputs["Z"], ramp.inputs[0])
    tree.links.new(ramp.outputs["Color"], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = .8
    sun = bpy.data.lights.new("Low sun", "SUN")
    sun.energy = 3.4
    sun.color = (1, .9, .78)
    sun.angle = radians(3)
    so = bpy.data.objects.new("Low sun", sun)
    scene.collection.objects.link(so)
    so.rotation_euler = Vector((.62, .68, -.40)).to_track_quat("-Z", "Y").to_euler()
    fill = bpy.data.lights.new("Sky fill", "SUN")
    fill.energy = .4
    fill.color = (.72, .8, 1)
    fill.angle = radians(40)
    fo = bpy.data.objects.new("Sky fill", fill)
    scene.collection.objects.link(fo)
    fo.rotation_euler = Vector((-.4, -.3, -.85)).to_track_quat("-Z", "Y").to_euler()
    try:
        scene.render.engine = os.environ.get("SEAL_ENGINE", "CYCLES")
    except TypeError as err:
        print(f"SEAL engine fallback: {err}", flush=True)
    if scene.render.engine == "CYCLES":
        scene.cycles.device = "CPU"
        scene.cycles.samples = int(os.environ.get("SEAL_SAMPLES", "40"))
        scene.cycles.use_denoising = True
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "AgX"


def ground(coll):
    def plane(name, sx, sy, z, cols, bump):
        bpy.ops.mesh.primitive_plane_add(size=1, location=(0, 0, z))
        g = bpy.context.active_object
        g.name = name
        g.scale = (sx, sy, 1)
        for c in g.users_collection:
            c.objects.unlink(g)
        coll.objects.link(g)
        mat = bpy.data.materials.new("MAT_" + name)
        mat.use_nodes = True
        t = mat.node_tree
        sh = next(n for n in t.nodes if n.type == "BSDF_PRINCIPLED")
        sh.inputs["Roughness"].default_value = .95
        nz = t.nodes.new("ShaderNodeTexNoise")
        nz.inputs["Scale"].default_value = .6
        nz.inputs["Detail"].default_value = 8
        ramp = t.nodes.new("ShaderNodeValToRGB")
        ramp.color_ramp.elements[0].color = (*cols[0], 1)
        ramp.color_ramp.elements[1].color = (*cols[1], 1)
        t.links.new(nz.outputs["Fac"], ramp.inputs[0])
        t.links.new(ramp.outputs["Color"], sh.inputs["Base Color"])
        bp = t.nodes.new("ShaderNodeBump")
        bp.inputs["Strength"].default_value = bump
        t.links.new(nz.outputs["Fac"], bp.inputs["Height"])
        t.links.new(bp.outputs["Normal"], sh.inputs["Normal"])
        g.data.materials.append(mat)
        return g
    plane("Ground", 1600, 1600, 0, ((.13, .12, .11), (.27, .25, .22)), .2)
    road = plane("Road", 16, 400, .02, ((.20, .17, .14), (.32, .28, .23)), .3)
    road.hide_render = True
    return road


def scale_figure(coll):
    """A red 5.5-stud figure for scale."""
    mat = flat_mat("MAT_Scale_Figure", (.62, .08, .06))
    objs = []
    for cx, cz, sx, sz in ((-.45, 1.35, .8, 2.7), (.45, 1.35, .8, 2.7), (0, 3.7, 1.9, 2.0), (-1.3, 3.6, .7, 1.9),
                           (1.3, 3.6, .7, 1.9)):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(cx, 0, cz))
        o = bpy.context.active_object
        o.scale = (sx, .9, sz)
        objs.append(o)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=.4, location=(0, 0, 5.1))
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


def shoot(scene, cam, name, eye, target, lens, res):
    cam.location = eye
    cam.rotation_euler = (Vector(target) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = lens
    cam.data.clip_end = 3000
    scene.render.resolution_x, scene.render.resolution_y = res
    scene.render.resolution_percentage = 100
    path = RENDERS / name
    scene.render.filepath = str(path)
    scene.view_settings.exposure = -.6
    lum = 0.0
    for attempt in range(2):
        bpy.ops.render.render(write_still=True)
        lum = luminance(path)
        print(f"SEAL render {name}: mean luminance {lum:.1f} exposure {scene.view_settings.exposure:+.2f}", flush=True)
        if 85 <= lum <= 140:
            break
        lin = lambda v: (v / 255) ** 2.2
        scene.view_settings.exposure += .8 * np.log2(lin(110) / lin(max(lum, 5)))
    return round(lum, 1)


HOME = {}


def move(objs, offset, yaw=0.0):
    """Place objects at their first-seen location plus offset, turned by yaw about Z."""
    for o in objs:
        base = HOME.setdefault(o.name, o.location.copy())
        o.location = base + Vector(offset)
        o.rotation_euler = (0, 0, yaw)


def render_all(objs):
    scene = bpy.context.scene
    setup_scene(scene)
    helpers = collection("COL_Render_Helpers")
    road = ground(helpers)
    fig = scale_figure(helpers)
    cam = bpy.data.objects.new("CAM_Seal", bpy.data.cameras.new("CAM_Seal"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    lums = {}
    move(fig, (5.6, -6.0, 0))

    def orbit(dist, az, h=5.5):
        a = radians(az)
        return Vector((dist * sin(a), -dist * cos(a), h))
    portrait = (1000, 1400)
    lums["front34"] = shoot(scene, cam, f"{NAME}_front34.png", orbit(46, 34), (0, 0, 15.6), 40, portrait)
    move(fig, (6.0, 5.6, 0))
    lums["side"] = shoot(scene, cam, f"{NAME}_side.png", orbit(46, 90), (0, 0, 15.6), 40, portrait)
    for o in fig:
        o.hide_render = True
    lums["socket"] = shoot(scene, cam, f"{NAME}_socket_detail.png", orbit(16, 14, 15.0), (0, 0, 17.0), 40, (1280, 960))
    lums["crown"] = shoot(scene, cam, f"{NAME}_crown_detail.png", orbit(19, 32, 23.5), (0, 0, 27.4), 40, (1280, 960))
    # Pair framing a road, with the game's discs as stand-ins: gold (closed) left, ember (broken) right.
    pair = [o.copy() for o in objs]
    for o in pair:
        helpers.objects.link(o)
    move(objs, (-15, 0, 0))
    move(pair, (15, 0, 0), pi)
    for x, rgb in ((-15, (.95, .62, .12)), (15, (.85, .18, .04))):
        s = Solid()
        s.lathe([(0, 0), (DISC_R, 0), (DISC_R, DISC_T), (0, DISC_T)], Vector((x, -DISC_FACE, SOCKET_Z)),
                Vector((1, 0, 0)), Vector((0, 0, 1)), Vector((0, 1, 0)), 64)
        d = s.obj(f"Disc_{x}", "disc", helpers)
        d.data.materials.clear()
        d.data.materials.append(flat_mat(f"MAT_Disc_{x}", rgb, .35, .35))
    road.hide_render = False
    for o in fig:
        o.hide_render = False
    move(fig, (3.0, -9.0, 0))
    lums["pair"] = shoot(scene, cam, f"{NAME}_pair_road.png", Vector((0, -54, 5.5)), (0, 0, 14.5), 26, (1600, 900))
    return lums


# --------------------------------------------------------------------------- main
def main():
    ver = bpy.app.version_string
    if not ver.startswith(BLENDER):
        raise RuntimeError(f"Written for Blender {BLENDER}, running {ver}")
    WORK.mkdir(parents=True, exist_ok=True)
    RENDERS.mkdir(parents=True, exist_ok=True)
    (WORK / "parts.json").write_text(json.dumps({"units": "studs", "tolerance": TOL, "parts": PARTS}, indent=2) + "\n",
                                     encoding="utf-8")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats = make_materials()
    coll = collection("COL_" + NAME)
    objs, subs, mismatch = {}, [], []
    for key, fn, kind in BUILDERS:
        (obj,) = fn(mats[kind], coll)
        tris, lo, hi, _ = mesh_info(obj)
        objs[key] = obj
        exp_lo, exp_hi = np.array(PARTS[key]["min"]), np.array(PARTS[key]["max"])
        dev = float(max(np.abs(lo - exp_lo).max(), np.abs(hi - exp_hi).max()))
        if dev > TOL:
            mismatch.append(f"{key}: bounds differ from the parts list by {dev:.2f}")
        subs.append({"name": obj.name, "material": obj.data.materials[0].name, "triangles": tris,
                     "bounds_min": [round(float(v), 3) for v in lo], "bounds_max": [round(float(v), 3) for v in hi],
                     "parts_list_deviation": round(dev, 3), "topology": topology(obj)})
        print(f"SEAL {obj.name}: {tris} triangles, bounds {lo.round(2)} to {hi.round(2)}, deviation {dev:.2f}", flush=True)
    hard, notes = run_checks(objs)
    hard += mismatch
    for s in subs:
        if s["topology"]["flipped_edges"]:
            hard.append(f"{s['name']}: {s['topology']['flipped_edges']} edges with flipped winding")
    print("SEAL checks: " + json.dumps(notes), flush=True)
    path = WORK / f"{NAME}.glb"
    export_glb(list(objs.values()), path)
    allco = np.vstack([np.array([tuple(v.co) for v in o.data.vertices]) for o in objs.values()])
    lo, hi = allco.min(0), allco.max(0)
    piece = {"name": NAME, "glb": path.relative_to(ROOT).as_posix(), "glb_bytes": path.stat().st_size,
             "triangles": sum(s["triangles"] for s in subs), "sub_meshes": subs,
             "bounds_min": [round(float(v), 3) for v in lo], "bounds_max": [round(float(v), 3) for v in hi],
             "size": [round(float(h - l), 3) for l, h in zip(lo, hi)]}
    if not os.environ.get("SEAL_NO_RENDER"):
        piece["render_mean_luminance"] = render_all(list(objs.values()))
    manifest = {"units": "studs (1 Blender unit)", "blender": ver,
                "axes": "Blender X right, Y depth (front sigil face is -Y), Z up; GLB is Y up; Roblox local = (-x, z, y)",
                "grade_local_z": 0, "pivot": "base centre",
                "sockets": {"centres": [[0, -FACE_Y, SOCKET_Z], [0, FACE_Y, SOCKET_Z]], "clear_radius": CLEAR_R,
                            "ring_outer_radius": RING_R, "recess_depth": RECESS, "disc_face_abs_y": DISC_FACE,
                            "disc_radius": DISC_R, "disc_thickness": DISC_T},
                "atlas": "Seal_{Albedo,Normal,Roughness,Metalness}_2048.png, 16 cells of 512 px with 384 px wrapped tiles; "
                         f"stone {T_STONE:g} studs per tile, bronze {T_BRONZE:g}",
                "parts_list": (WORK / "parts.json").relative_to(ROOT).as_posix(),
                "pieces": [piece], "checks": notes, "failures": hard}
    manifest["reimport"] = reimport(path)
    (WORK / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    print(f"SEAL reimport: {json.dumps(manifest['reimport'])}", flush=True)
    if hard:
        raise RuntimeError("SEAL checks failed: " + "; ".join(hard))
    print("SEAL done", flush=True)


if __name__ == "__main__":
    main()
