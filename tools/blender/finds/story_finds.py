"""The five story finds (canon-world's FOR Expansion lines, 18 Dec 01:51; orchestrator brief 18 Dec): one small hero prop each in
place of the part build in src/shared/FindSites.luau, so a player knows what it is from 15 studs without text. Offline; nothing
uploaded.

  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b -P tools/blender/finds/story_finds.py
  AMBER_NORENDER=1 skips renders; AMBER_ONLY=Find_RingedScale,... builds a subset.

1 BU = 1 stud. Each prop is modelled in its site's own frame (FindSites: origin on the site floor, Roblox local -Z the reader's
side), so the uploaded mesh sits over the part build that stays as the invisible prompt anchor and collision: Blender X = site x,
Blender Y = -site z (the reader stands at +Y), Blender Z = site y. glTF export turns that back into the site frame. Pivot: the
site origin, on the floor. Reuses the overworld kit helpers (amberfall_common.py, slice_kit.py) for maps, export and checks.
Maps are 512 px tiles and one 1024 px scale map, all procedural (no outside sources, so no licence to check).
"""
import json
import math
import random
import re
from pathlib import Path

FAMILY = "story_finds"
_here = Path(__file__).resolve().parent
_ow = _here.parent / "overworld"
_mine = __file__
__file__ = str(_ow / "amberfall_common.py")  # the helpers find slice_kit.py and ROOT from their own path
exec(compile((_ow / "amberfall_common.py").read_text(encoding="utf-8"), "amberfall_common.py", "exec"), globals())
__file__ = _mine

OUT = ROOT / "assets/source/finds"
UP = OUT / "upload"
CAP = ROOT / "outputs/claude-open-world-2026-11-14/finds/renders"
NOTE = ROOT / "outputs/claude-open-world-2026-11-14/finds/BUILD_LOG.md"
PARTS = OUT / "parts"
REGISTRY = "assets/FINDS_UPLOADED.json"
PART_FILE = PARTS / f"{FAMILY}.json"
PACK = {}
N = 512
UVS = 2.0  # one tile per 2 studs: 256 px a stud on props a player reads from close
FACE = Matrix.Rotation(math.pi, 4, "Z") @ Matrix.Rotation(math.pi / 2, 4, "X")  # a sheet's local (x, y up, z face) -> face toward +Y

# Parts list (0XKENSE1 item 3), from canon-world's lines: overall size (x wide, y high, z deep, studs) and the prompt height.
PARTS_LIST = {
    "Find_OssuaryLookout": {"size_xyz": [4.3, 2.7, 3.3], "prompt_y": 0.95, "region": "Snowfields"},
    "Find_WardenRopeWard": {"size_xyz": [1.6, 4.2, 1.4], "prompt_y": 3.2, "region": "Forest"},
    "Find_ScrapedStarChart": {"size_xyz": [2.8, 1.2, 2.2], "prompt_y": 0.66, "region": "GoldenRavine"},
    "Find_CompactBuyersTag": {"size_xyz": [2.9, 1.8, 2.2], "prompt_y": 0.65, "region": "AridBasin"},
    "Find_RingedScale": {"size_xyz": [3.0, 2.3, 3.1], "prompt_y": 0.95, "region": "MountainAscent"},
}


# ------------------------------------------------------------------------------------------ materials
def tex_mats():
    f1, f2, pit = field(N, 1.4, 401), field(N, 0.8, 402), field(N, 0.4, 403)
    for nm, base in (("Find_Basalt", (0.31, 0.33, 0.36)), ("Find_FrostStone", (0.47, 0.50, 0.53))):  # build 1's near-black read as a hole
        col = np.array(base) * (0.84 + 0.10 * f1[..., None] + 0.05 * f2[..., None])
        col = col * np.where(pit[..., None] > 1.7, 0.6, 1.0)  # vesicles
        mk(nm, col, 0.5 + 0.12 * f1 + 0.05 * f2 - 0.12 * np.clip(pit - 1.5, 0, 2), 0.86 + 0.05 * f2, 5.0)
    g = field(N, 1.2, 405)
    mk("Find_Soil", np.array([0.24, 0.19, 0.13]) * (0.85 + 0.12 * g[..., None]), 0.5 + 0.08 * g, 0.95 + 0.0 * g, 4.0)
    material("Find_RingIron", save("Find_RingIron_Color", np.full((64, 64, 3), 0.34)), save("Find_RingIron_Roughness", np.full((64, 64), 0.38), True),
             None, save("Find_RingIron_Metal", np.full((64, 64), 0.85), True))
    yy, xx = np.mgrid[0:N, 0:N]
    cleave = np.sin(yy / N * TAU * 22 + 1.2 * field(N, 1.1, 411))  # thin cleavage layers
    g = field(N, 1.3, 412)
    col = np.array([0.15, 0.16, 0.19]) * (0.88 + 0.06 * cleave[..., None] + 0.08 * g[..., None])
    mk("Find_Slate", col, 0.5 + 0.03 * cleave + 0.05 * g, 0.66 + 0.06 * g, 3.0)
    g = field(128, 1.0, 421)
    mk("Find_Scratch", np.array([0.70, 0.70, 0.68]) * (0.92 + 0.06 * g[..., None]), 0.5 + 0.1 * g, 0.9 + 0.0 * g, 2.0)
    g, s = field(N, 1.6, 431), field(N, 0.6, 432)
    mk("Find_Snow", np.array([0.90, 0.93, 0.97]) * (0.96 + 0.03 * g[..., None]), 0.5 + 0.08 * g + 0.02 * s, 0.82 + 0.04 * s, 3.0)
    g, s = field(N, 0.9, 441), field(N, 0.3, 442)
    mk("Find_Rime", np.array([0.74, 0.83, 0.90]) * (0.94 + 0.05 * g[..., None]), 0.5 + 0.05 * g + 0.04 * s, 0.38 + 0.1 * s, 4.0)

    def wood(name, base, seed, fade):
        grain = field(N, 0.9, seed, 18.0)  # long streaks along v: bx's timber UVs run v along the board
        knot = np.clip(field(N, 1.6, seed + 1) - 1.6, 0, 2)
        check = np.clip(field(N, 0.5, seed + 2, 30.0) - 1.9, 0, 2)  # weather checks along the grain
        col = np.array(base) * (0.82 + 0.12 * grain[..., None] - 0.25 * knot[..., None] - 0.35 * check[..., None])
        col = col * (1 - fade) + np.array([0.55, 0.54, 0.52]) * fade * (0.9 + 0.1 * grain[..., None])  # silver weathering
        mk(name, col, 0.5 + 0.1 * grain - 0.2 * check, 0.8 + 0.06 * grain, 5.0)
    wood("Find_OldWood", (0.34, 0.27, 0.20), 451, 0.35)
    wood("Find_PaleWood", (0.66, 0.55, 0.40), 455, 0.12)
    wood("Find_SunWood", (0.56, 0.40, 0.25), 459, 0.25)
    tw = 0.5 + 0.5 * np.sin((xx / N * 32 + yy / N * 32) * math.pi)  # twisted strands
    col = np.array([0.56, 0.47, 0.32]) * (0.66 + 0.34 * tw[..., None]) * (0.9 + 0.08 * field(N, 1.0, 461)[..., None])
    mk("Find_Hemp", col, 0.3 + 0.4 * tw, np.full((N, N), 0.92), 5.0)
    weave = 0.5 + 0.25 * np.sin(xx / N * TAU * 96) + 0.25 * np.sin(yy / N * TAU * 96)
    fadec = np.clip(field(N, 1.5, 471) * 0.3, -0.3, 0.3)
    col = np.array([0.24, 0.25, 0.36]) * (0.86 + 0.12 * weave[..., None] + fadec[..., None])
    mk("Find_Cloth", col, 0.5 + 0.06 * weave, 0.9 + 0.0 * weave, 2.0)
    rust = np.clip((field(N, 1.3, 481) - 0.2) * 0.8, 0, 1)
    pitting = field(N, 0.5, 482)
    col = np.array([0.15, 0.14, 0.14]) * (1 - rust[..., None]) + np.array([0.34, 0.17, 0.08]) * rust[..., None]
    col = col * (0.9 + 0.06 * pitting[..., None])
    material("Find_Iron", save("Find_Iron_Color", col), save("Find_Iron_Roughness", 0.5 + 0.4 * rust, True),
             save("Find_Iron_Normal", nmap(0.5 + 0.06 * pitting + 0.05 * rust, 3.0), True), save("Find_Iron_Metal", 0.7 * (1 - rust), True))
    sand_tile("Find_AmberStone", (0.70, 0.52, 0.32), 491, band=0.08, streak=0.06)  # build 1 streaks read as wood
    g, s = field(N, 0.7, 501), field(N, 1.5, 502)
    mk("Find_Salt", np.array([0.90, 0.88, 0.82]) * (0.94 + 0.05 * g[..., None]), 0.5 + 0.12 * g + 0.05 * s, 0.95 + 0.0 * g, 6.0)
    rip = np.sin(xx / N * TAU * 9 + 1.5 * field(N, 1.6, 511))
    g = field(N, 1.0, 512)
    mk("Find_Sand", np.array([0.74, 0.60, 0.42]) * (0.92 + 0.04 * rip[..., None] + 0.04 * g[..., None]), 0.5 + 0.05 * rip, 0.92 + 0.0 * g, 3.0)
    g, s = field(N, 1.2, 521), field(N, 0.5, 522)
    mk("Find_Ash", np.array([0.33, 0.32, 0.31]) * (0.9 + 0.08 * g[..., None]), 0.5 + 0.05 * g + 0.02 * s, 0.95 + 0.0 * g, 2.0)
    g, s = field(N, 1.0, 531), field(N, 0.4, 532)
    col = np.array([0.20, 0.10, 0.07]) * (0.8 + 0.15 * g[..., None]) + np.array([0.08, 0.02, 0.0]) * np.clip(s[..., None], 0, 2)
    material("Find_Ore", save("Find_Ore_Color", col), save("Find_Ore_Roughness", 0.55 + 0.2 * g, True),
             save("Find_Ore_Normal", nmap(0.5 + 0.12 * g + 0.04 * s, 5.0), True), save("Find_Ore_Metal", np.clip(0.3 + 0.2 * s, 0, 0.6), True))


# ------------------------------------------------------------------------------------------ geometry helpers
def fresh(n):
    """n empty bmeshes with every layer the builders use made first: a layer added after geometry left earlier vert lists
    stale in Blender 5.3 (ReferenceError, finds rounds 4 and 5)."""
    out = []
    for _ in range(n):
        bm = bmesh.new()
        bm.loops.layers.uv.verify()
        bm.verts.layers.int.new("old")
        out.append(bm)
    return out


def grab(bm, fn):
    """Run fn (which adds geometry to bm) and return the verts it added. A set of BMVert wrappers did not survive the bmesh ops
    (build 1: earlier pieces were moved again), so old verts are marked in an int layer; new ones come in as 0."""
    lay = bm.verts.layers.int.get("old")
    if lay is None:  # not `or`: a layer item can test false, and each new layer left earlier vert lists stale
        lay = bm.verts.layers.int.new("old")
    for v in bm.verts:
        v[lay] = 1
    fn()
    new = [v for v in bm.verts if not v[lay]]
    assert new, "grab: fn added no verts"
    return new


def place(bm, verts, M):
    for v in verts:
        v.co = M @ v.co
    bm.normal_update()


CONV = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))  # Roblox site (x, y, z) -> Blender (x, -z, y)


def site_m(at, turn=(0, 0, 0), parent=None):
    """FindSites row -> (Blender matrix, Roblox-frame matrix). At/Turn in the Roblox site frame (degrees, CFrame.Angles order:
    X then Y then Z); parent: an earlier row's Roblox-frame matrix (an On row)."""
    R = Matrix.Translation(Vector(at)) @ (Matrix.Rotation(math.radians(turn[0]), 4, "X") @ Matrix.Rotation(math.radians(turn[1]), 4, "Y")
                                          @ Matrix.Rotation(math.radians(turn[2]), 4, "Z"))
    if parent is not None:
        R = parent @ R
    return CONV @ R @ CONV.inverted(), R


def box_uv(bm, faces, uvs=UVS):
    uvl = bm.loops.layers.uv.verify()
    for f in faces:
        a = max(range(3), key=lambda i: abs(f.normal[i]))
        ua, va = [i for i in range(3) if i != a]
        for l in f.loops:
            l[uvl].uv = (l.vert.co[ua] / uvs, l.vert.co[va] / uvs)


def lump(bm, c, R, rr, sub=4, lumpy=0.22, rough=0.10, planes=0, flat_top=None, bottom=None, rz=0.0):
    """A noise-displaced, plane-faceted ellipsoid (radii R) at c; flat_top / bottom clamp z. Returns its verts."""
    c = Vector(c)
    ox = Vector((rr.uniform(0, 80), rr.uniform(0, 80), rr.uniform(0, 80)))
    cuts = []
    for _ in range(planes):
        n = Vector((rr.uniform(-1, 1), rr.uniform(-1, 1), rr.uniform(-0.3, 1.0))).normalized()
        cuts.append((n, math.sqrt((n.x * R[0]) ** 2 + (n.y * R[1]) ** 2 + (n.z * R[2]) ** 2) * rr.uniform(0.62, 0.86)))
    rot = Matrix.Rotation(rz, 3, "Z")
    vs = bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)["verts"]
    for v in vs:
        u = v.co.copy()
        k = 1 + lumpy * fbm(u * 1.3 + ox, 2) + rough * fbm(u * 4.5 + ox, 3)
        p = Vector((u.x * R[0] * k, u.y * R[1] * k, u.z * R[2] * k))
        for n, dd in cuts:
            e = p.dot(n)
            if e > dd:
                p -= n * (e - dd)
        if flat_top is not None:
            p.z = min(p.z, flat_top - c.z)
        v.co = rot @ p + c
        if bottom is not None:
            v.co.z = max(v.co.z, bottom)
    bm.normal_update()
    box_uv(bm, {f for v in vs for f in v.link_faces})
    return vs


def cap(dst, src_verts, up=0.55, off=0.12, skirt=0.16, uvs=UVS):
    """A layer (snow) over the up-facing faces of a lump: offset along the normals, its rim turned down into the lump."""
    faces = [f for f in {f for v in src_verts for f in v.link_faces} if f.normal.z > up + 0.12 * fbm(f.calc_center_median() * 1.7, 2)]
    fset, vmap, low = set(faces), {}, {}
    for f in faces:
        for v in f.verts:
            if v not in vmap:
                k = off * (1.0 + 0.6 * max(0.0, fbm(v.co * 2.2, 2))) * max(0.35, v.normal.z)
                vmap[v] = dst.verts.new(v.co + v.normal * k + Vector((0, 0, k * 0.5)))
    for f in faces:
        dst.faces.new([vmap[v] for v in f.verts])
    for f in faces:
        for e in f.edges:
            if sum(1 for g in e.link_faces if g in fset) == 1:
                a, b = e.verts
                for v in (a, b):
                    if v not in low:
                        low[v] = dst.verts.new(v.co - v.normal * skirt * 0.4 - Vector((0, 0, skirt)))
                try:
                    dst.faces.new((vmap[b], vmap[a], low[a], low[b]))
                except ValueError:
                    pass
    dst.normal_update()
    bmesh.ops.recalc_face_normals(dst, faces=dst.faces[:])
    box_uv(dst, dst.faces, uvs)


def mound(bm, cx, cy, rx, ry, h, rr, n=12, seg=20, z0=0.0, sink=0.12, skew=(0.0, 0.0), pw=1.2):
    """A low drift / heap: polar rings, height h*(1-r^2)^1.2 with noise, rim sunk below z0, closed underneath."""
    ox = Vector((rr.uniform(0, 50), rr.uniform(0, 50), 0))
    rings = []
    for i in range(1, n + 1):
        r = i / n
        ring = []
        for k in range(seg):
            a = TAU * k / seg
            x, y = math.cos(a) * r * rx, math.sin(a) * r * ry
            w = 1 + 0.18 * fbm(Vector((x, y, 0)) * 0.9 + ox, 2)
            z = z0 + h * max(0.0, 1 - r * r) ** pw * w + (skew[0] * x + skew[1] * y) * (1 - r) - sink * r ** 4
            ring.append(bm.verts.new((cx + x * w, cy + y * w, z)))
        rings.append(ring)
    top = bm.verts.new((cx, cy, z0 + h * (1 + 0.1 * fbm(ox, 2))))
    fs = [bm.faces.new((top, rings[0][k], rings[0][(k + 1) % seg])) for k in range(seg)]
    for i in range(n - 1):
        for k in range(seg):
            k2 = (k + 1) % seg
            fs.append(bm.faces.new((rings[i][k], rings[i + 1][k], rings[i + 1][k2], rings[i][k2])))
    fs.append(bm.faces.new(list(reversed(rings[-1]))))
    bm.normal_update()
    box_uv(bm, fs)


def slab(bm, w, h, t, rr, chip=0.07, seg=7, layers=2, wave=0):
    """A cleaved sheet in its local frame: x across (w), y up (h), z its thickness (face at +z); a ragged, chipped outline, the edge
    stepped in layers so it reads as split stone or worn board."""
    base, ph = [], rr.uniform(0, math.tau) if wave else 0.0
    for side in range(4):
        for i in range(seg):
            f = i / seg
            x, y = ((-1 + 2 * f, -1), (1, -1 + 2 * f), (1 - 2 * f, 1), (-1, 1 - 2 * f))[side]
            p = Vector((x * w / 2, y * h / 2, 0))
            inward = Vector((0, 1, 0)) if side == 0 else Vector((-1, 0, 0)) if side == 1 else Vector((0, -1, 0)) if side == 2 else Vector((1, 0, 0))
            if wave:  # long shallow bites with small jitter: independent chips per vertex read as sawtooth (agy r14)
                p += inward * chip * (0.5 + 0.4 * math.sin((side * seg + i) / (4 * seg) * math.tau * wave + ph) + 0.1 * rr.random())
            else:
                p += inward * rr.uniform(0, chip)
            if i == 0:  # a corner: knock it off
                p += Vector((-x, -y, 0)).normalized() * rr.uniform(0.04, chip * 2.2)
            base.append(p)
    rings = []
    for k in range(layers + 1):
        z = t / 2 - k * t / layers
        sh = 1.0 - (0.012 * rr.uniform(0.5, 1.5) if 0 < k < layers else 0.0)
        rings.append([bm.verts.new((p.x * sh + rr.uniform(-0.01, 0.01), p.y * sh + rr.uniform(-0.01, 0.01), z)) for p in base])
    m = len(base)
    fs = [bm.faces.new(rings[0]), bm.faces.new(list(reversed(rings[-1])))]
    for a, b in zip(rings, rings[1:]):
        for i in range(m):
            fs.append(bm.faces.new((a[i], b[i], b[(i + 1) % m], a[(i + 1) % m])))
    bmesh.ops.recalc_face_normals(bm, faces=fs)
    box_uv(bm, fs)


def strip(bm, pts, side, w, t):
    """A ribbon of width w and thickness t along pts (Vectors), its width along `side` (projected off each tangent)."""
    rings = []
    for i, p in enumerate(pts):
        tg = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        s = (side - tg * side.dot(tg)).normalized()
        nrm = tg.cross(s)
        rings.append([bm.verts.new(p + s * sx * w / 2 + nrm * sz * t / 2) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
    fs = []
    for a, b in zip(rings, rings[1:]):
        for k in range(4):
            fs.append(bm.faces.new((a[k], a[(k + 1) % 4], b[(k + 1) % 4], b[k])))
    fs += [bm.faces.new(list(reversed(rings[0]))), bm.faces.new(rings[-1])]
    bmesh.ops.recalc_face_normals(bm, faces=fs)
    box_uv(bm, fs, 0.6)


def coil(bm, cx, cy, z0, r, turns, pitch, rad=0.05, n=40):
    pts = [Vector((cx + r * math.cos(TAU * turns * i / n), cy + r * math.sin(TAU * turns * i / n), z0 + pitch * turns * i / n)) for i in range(n + 1)]
    tube(bm, pts, [rad] * len(pts), sides=6, uvs=0.6)


def torus(bm, M, R, r, n=24, sides=8):
    pts = [M @ Vector((R * math.cos(TAU * i / n), R * math.sin(TAU * i / n), 0)) for i in range(n + 1)]
    tube(bm, pts, [r] * len(pts), sides=sides, uvs=0.5)


def strokes(bm, M, rows, rr, w=0.03, proud=0.012, L=(0.06, 0.14)):
    """Hand-cut writing: short strokes in rows (y, x0, x1) on a face frame M (local z out of the face), lifted by `proud`."""
    for y, x0, x1 in rows:
        x = x0
        while x < x1:
            ln = rr.uniform(*L)
            a = rr.uniform(-0.9, 0.9) if rr.random() < 0.5 else rr.choice((0.0, math.pi / 2))
            vs = grab(bm, lambda: bx(bm, 0, 0, -0.01, ln, w, 0.01 + proud, bev=0.0))
            place(bm, vs, M @ Matrix.Translation((x, y + rr.uniform(-0.02, 0.02), 0)) @ Matrix.Rotation(a, 4, "Z"))
            x += ln * 0.7 + rr.uniform(0.02, 0.07) + (0.08 if rr.random() < 0.25 else 0.0)


# ------------------------------------------------------------------------------------------ the five props
def seg_dist(X, Y, x0, y0, x1, y1):
    """Distance from each (X, Y) to the segment (x0, y0)-(x1, y1), and the position t (0..1) along it."""
    dx, dy = x1 - x0, y1 - y0
    t = np.clip(((X - x0) * dx + (Y - y0) * dy) / (dx * dx + dy * dy), 0, 1)
    return np.hypot(X - x0 - t * dx, Y - y0 - t * dy), t


def ossuary_mats(rr, W, H, tallies, words, n=1024):
    """Two materials. Find_OssuaryAtlas: 2x2 atlas of n px tiles (frost stone | stone dusted with snow / snow | rime). Find_OssuarySlate:
    the slate face, UV 0..1 over W x H studs, with the six tallies and the cut words scratched INTO it: a V groove in the height
    (normal) map, pale dust in the groove, scuffed lighter lips."""
    f1, f2, pit = field(n, 1.4, 601), field(n, 0.8, 602), field(n, 0.4, 603)
    stone = np.array([0.47, 0.50, 0.53]) * (0.84 + 0.10 * f1[..., None] + 0.05 * f2[..., None]) * np.where(pit[..., None] > 1.7, 0.6, 1.0)
    hs = 0.5 + 0.12 * f1 + 0.05 * f2 - 0.12 * np.clip(pit - 1.5, 0, 2)
    g, sg = field(n, 1.6, 611), field(n, 0.6, 612)
    snow = np.array([0.80, 0.84, 0.89]) * (0.9 + 0.1 * g[..., None])  # greyer, with grain: flat white read synthetic (agy r17)
    hn = 0.5 + 0.06 * g + 0.02 * sg
    mask = np.clip((field(n, 1.5, 621) + 0.2) * 0.9, 0, 1)[..., None]  # snow lying in the stone's hollows
    dust, hd = stone * (1 - mask * 0.8) + snow * mask * 0.8, hs * 0.6 + hn * 0.4
    g = field(n, 0.9, 631)
    rime = np.array([0.74, 0.83, 0.90]) * (0.94 + 0.05 * g[..., None])
    hr = 0.5 + 0.05 * g
    col = np.concatenate([np.concatenate([stone, dust], 1), np.concatenate([snow, rime], 1)], 0)  # rows: v; quadrant (qu, qv)
    hgt = np.concatenate([np.concatenate([hs, hd], 1), np.concatenate([hn, hr], 1)], 0)
    rough = np.concatenate([np.concatenate([0.86 + 0.05 * f2, 0.84 + 0.0 * f2], 1), np.concatenate([0.82 + 0.0 * f2, 0.4 + 0.1 * g], 1)], 0)
    material("Find_OssuaryAtlas", save("Find_OssuaryAtlas_Color", np.clip(col, 0, 1)), save("Find_OssuaryAtlas_Roughness", np.clip(rough, 0, 1), True),
             save("Find_OssuaryAtlas_Normal", nmap(hgt, 4.0), True))
    nf = n * 3 // 4  # the face fills v 0.25..1; the strip below holds the knife (blade left, leather grip right)
    v, u = np.mgrid[0:nf, 0:n] / np.array([nf - 1, n - 1])[:, None, None]
    X, Y = (u - 0.5) * W, (v - 0.5) * H  # slate-face studs
    cleave = np.sin(Y * 90 + 1.2 * field(n, 1.1, 641)[:nf])
    g = field(n, 1.3, 642)[:nf]
    col = np.array([0.15, 0.16, 0.19]) * (0.88 + 0.06 * cleave[..., None] + 0.08 * g[..., None])
    h = 0.5 + 0.02 * cleave + 0.04 * g
    groove, lip, shade = np.zeros((nf, n)), np.zeros((nf, n)), np.zeros((nf, n))
    ragged = field(n, 0.7, 643)[:nf]
    for (x0, y0, x1, y1, w0) in tallies + words:
        d, t = seg_dist(X, Y, x0, y0, x1, y1)
        hw = w0 * (1.0 - 0.25 * t) * (1 + 0.15 * ragged)  # near-even width: a long taper read as icicles (agy r18)  # tapering: the knife bit in at the top and ran out below
        groove = np.maximum(groove, np.clip((1 - d / hw) * 2.5, 0, 1))
        lip = np.maximum(lip, np.clip(1 - np.abs(d - hw * 1.25) / (hw * 0.6), 0, 1))
        ds, _ = seg_dist(X - hw * 0.9, Y + hw * 0.5, x0, y0, x1, y1)  # the same cut shifted: its edge is the wall in shadow
        shade = np.maximum(shade, np.clip((1 - ds / hw) * 2.5, 0, 1))
    dustc = np.array([0.66, 0.72, 0.78])  # frost settled in the cuts * (0.9 + 0.08 * g[..., None])
    cut = np.array([0.21, 0.22, 0.25]) * (1 + 0.1 * g[..., None])  # fresh-cut slate, paler than the weathered face
    col = col * (1 - groove[..., None]) + cut * groove[..., None]
    col = col * (1 - 0.95 * np.clip(shade - groove * 0.6, 0, 1)[..., None]) * (1 + 0.12 * lip[..., None])  # the cut's shadowed wall: cut in, not painted on
    # rime packed into the cuts, grainy and thinning at the edges of each groove, so the count is the lightest thing on the slab
    # (orchestrator 20 Dec: dark grooves on dark slate read as "a tablet", not as a tally kept)
    rimec = np.array([0.76, 0.84, 0.91]) * (0.86 + 0.1 * g[..., None] + 0.06 * ragged[..., None])
    col = col + (rimec - col) * (0.88 * groove ** 1.5)[..., None]
    # a thin frost line along the top edge and the lee (right) side, dimmer than the cuts
    edge = np.maximum(np.clip(1 - (H / 2 - Y) / (0.05 * (1 + 0.5 * ragged)), 0, 1), np.clip(1 - (W / 2 - X) / (0.04 * (1 + 0.5 * ragged)), 0, 1))
    col = col + (rimec * 0.9 - col) * (0.6 * edge)[..., None]
    h = h - 0.9 * groove + 0.05 * lip
    rough = 0.66 + 0.06 * g + 0.2 * groove - 0.15 * edge
    ns = n - nf
    f1, f2 = field(n, 1.2, 651)[:ns], field(n, 0.4, 652)[:ns]
    left = (np.arange(n) < n // 2)[None, :, None]
    steel = np.array([0.20, 0.21, 0.23]) * (0.85 + 0.1 * f2[..., None]) + np.array([0.18, 0.07, 0.02]) * np.clip(f1[..., None], 0, 1)
    wrap = np.array([0.22, 0.13, 0.07]) * (0.8 + 0.15 * np.sin(np.arange(n)[None, :, None] * 0.35) + 0.08 * f2[..., None])
    col = np.concatenate([np.where(left, steel, wrap), col], 0)
    h = np.concatenate([0.5 + 0.04 * f2 + 0.03 * np.where(left[..., 0], 0, np.sin(np.arange(n)[None, :] * 0.35)), h], 0)
    rough = np.concatenate([np.where(left[..., 0], 0.45 + 0.3 * np.clip(f1, 0, 1), 0.8), rough], 0)
    material("Find_OssuarySlate", save("Find_OssuarySlate_Color", np.clip(col, 0, 1)), save("Find_OssuarySlate_Roughness", np.clip(rough, 0, 1), True),
             save("Find_OssuarySlate_Normal", nmap(h, 20.0), True))


def atlas_faces(bm, faces, quad, lo, S):
    """UVs for faces into 2x2 atlas quadrant quad (qu, qv), box-projected over S studs from lo (never tiled across quadrants)."""
    uvl, pad = bm.loops.layers.uv.verify(), 0.02
    qu, qv = quad
    for f in faces:
        n = f.normal
        ua, va = ((1, 2), (0, 2), (0, 1))[max(range(3), key=lambda i: abs(n[i]))]
        for l in f.loops:
            co = l.vert.co
            fu, fv = (co[ua] - lo[ua]) / S, (co[va] - lo[va]) / S
            l[uvl].uv = ((qu + pad + fu * (1 - 2 * pad)) * 0.5, (qv + pad + fv * (1 - 2 * pad)) * 0.5)


def ossuary():
    """The Chapter watcher's slate, frozen to a frost-grey rock on the lookout ledge: six tallies scratched into it, one per night,
    each beside the word cut small; rime at its foot, snow lying on the rock. Two sub-meshes (Snowfields stands at its MeshParts
    budget): the rock with its snow and rime on one atlas, and the slate."""
    rr, name = random.Random(4440), "Find_OssuaryLookout"
    W, H = 2.0, 1.5
    tallies, words = [], []
    for x in (-0.7, -0.46, -0.2, 0.05, 0.33, 0.6):  # six nights, cut by hand: uneven length, lean and width
        x += rr.uniform(-0.04, 0.04)
        ln, lean, y0 = rr.uniform(0.34, 0.5), math.radians(rr.uniform(-13, 11)), rr.uniform(0.42, 0.52)
        tallies.append((x, y0, x + math.sin(lean) * ln, y0 - math.cos(lean) * ln, rr.uniform(0.042, 0.052)))
        wx = x - 0.09
        for _ in range(5):  # 'silent', cut small below it
            ln2, a = rr.uniform(0.03, 0.06), rr.uniform(-1.2, 1.2)
            words.append((wx, -0.13, wx + math.cos(a) * ln2, -0.13 + math.sin(a) * ln2, 0.014))  # wider: 0.009 vanished at 15 studs (agy r16)
            wx += rr.uniform(0.035, 0.05)
    ossuary_mats(rr, W, H, tallies, words)
    # No vert or face lists are held across bmesh calls here (they went stale in Blender 5.3 three builds running):
    # every piece is tagged in an int layer made before any geometry, and gathered again by tag where it is used.
    Rk, Sl = fresh(2)
    tagR, tagS, wl = Rk.verts.layers.int.new("tag"), Sl.verts.layers.int.new("tag"), Rk.verts.layers.float.new("wt")

    def mark(bm, lay, n, fn):
        for v in grab(bm, fn):
            v[lay] = n

    def tagged(bm, lay, n):
        return [v for v in bm.verts if v[lay] == n]

    lump(Rk, (0.0, -0.25, 0.92), (1.6, 1.25, 1.2), rr, sub=5, planes=2, lumpy=0.16, bottom=-0.25, rz=math.radians(-12))  # one cleave only: three read as low-poly facets (agy r11)
    lump(Rk, (1.45, 0.45, 0.3), (0.6, 0.5, 0.42), rr, sub=4, planes=2, bottom=-0.2, rz=math.radians(20))  # the spall
    Rk.normal_update()

    def snow_w(v):  # snow lies where the rock faces up, in a soft noisy band
        w = min(1.0, max(0.0, (v.normal.z + 0.18 * fbm(v.co * 0.55, 2) - 0.5) / 0.3))  # crown only: wide caps read harsh (agy r17)  # broad blobs: face-sized noise made the edge jagged (r15)
        return w * w * (3 - 2 * w)
    # the atlas quadrant is chosen per face, so the snow edge steps along the facets (r14): cut the faces finer in that band only
    edge_band = [e for e in Rk.edges if any(0.1 < snow_w(v) < 0.95 for v in e.verts)]
    bmesh.ops.subdivide_edges(Rk, edges=edge_band, cuts=1, use_grid_fill=True, smooth=0.5)
    Rk.normal_update()
    for v in Rk.verts:  # it thickens the rock there, no separate cap
        v[wl] = snow_w(v)
    for v in Rk.verts:
        v.co += v.normal * 0.07 * v[wl]
    for _ in range(4):  # the snow's offset edge left spikes on the facets (agy r11: low-poly faceting): relax them
        bmesh.ops.smooth_vert(Rk, verts=list(Rk.verts), factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    # the atlas tile is chosen per face, so a face-by-face snow border steps (agy r14-r16): cut the mesh along the w = 0.5 contour
    # itself, then every face lies wholly on one side and the snow edge follows the smooth line
    iso = []
    for e in [e for e in Rk.edges if (e.verts[0][wl] - 0.5) * (e.verts[1][wl] - 0.5) < 0]:
        a, b = e.verts
        fa = (0.5 - a[wl]) / (b[wl] - a[wl])
        _, nv = bmesh.utils.edge_split(e, a, fa)
        nv[wl] = 0.5
        iso.append(nv)
    bmesh.ops.connect_verts(Rk, verts=iso)
    Rk.normal_update()
    lo, S = Vector((-2.2, -2.2, -0.3)), 4.4
    q = {"stone": (0, 0), "dust": (1, 0), "snow": (0, 1), "rime": (1, 1)}
    Ms, _ = site_m((-0.05, 0.95, -1.4), (18, 0, 0))  # top back against the rock
    F = Ms @ FACE
    mark(Rk, tagR, 1, lambda: mound(Rk, -0.05, 1.4, 1.6, 0.55, 0.68, rr, z0=0.0, skew=(0.0, -0.35)))  # banked up the slate's foot  # rime drifted round the slate's foot (agy r16: too small, isolated)
    groups = {k: [] for k in q}
    for f in Rk.faces:
        if any(v[tagR] for v in f.verts):
            groups["rime"].append(f)
        else:
            m = sum(v[wl] for v in f.verts) / len(f.verts)
            groups["snow" if min(v[wl] for v in f.verts) > 0.5 - 1e-6 else "dust" if m > 0.2 else "stone"].append(f)
    for k, fs in groups.items():
        atlas_faces(Rk, fs, q[k], lo, S)
    mark(Sl, tagS, 1, lambda: slab(Sl, W, H, 0.45, rr, chip=0.16, seg=14, layers=3, wave=3))  # thicker, with smooth bites (agy r14: paper-thin, sawtooth)
    uvl = Sl.loops.layers.uv.verify()
    for f in Sl.faces:  # the face's own map, 0..1 over the slate
        for l in f.loops:
            l[uvl].uv = (l.vert.co.x / W + 0.5, 0.25 + 0.75 * (l.vert.co.y / H + 0.5))
    place(Sl, tagged(Sl, tagS, 1), F)
    # no knife: at 15 studs it read as a stray peg (agy r16, r18)
    obj(name, "Rock", Rk, MATS["Find_OssuaryAtlas"], smooth=True)
    obj(name, "Slate", Sl, MATS["Find_OssuarySlate"])


def ward():
    """A Bell Warden's rope ward: a split old stake in footstones, two hemp bindings and a hanging end, a strip of warden cloth
    lifting in the wind, a pale tag nailed on its face."""
    rr, name = random.Random(1543), "Find_WardenRopeWard"
    St, Fo, Hp, Cl, Tg, Ir = (bmesh.new() for _ in range(6))
    Mst, _ = site_m((0, 1.8, 0), (0, 0, 6))  # the stake's frame (Blender axes), its centre 1.8 up

    def stake():
        pts, radii = [], []
        for i in range(12):
            pts.append(Vector((0.02 * math.sin(i * 1.7), 0.02 * math.cos(i * 1.3), -2.3 + 4.1 * i / 11)))
            radii.append(0.27 - 0.03 * i / 11 + 0.015 * math.sin(i * 2.3))
        pts.append(Vector((0.05, -0.02, 2.05)))  # the top, weathered to a blunt split point
        radii.append(0.08)
        tube(St, pts, radii, sides=7, uvs=UVS)
        bx(St, 0.03, 0.0, 1.55, 0.05, 0.62, 0.42, bev=0.0)  # the split down the top
    place(St, grab(St, stake), Mst)
    for x, y, s in ((0.45, 0.25, 0.42), (-0.42, 0.3, 0.36), (0.05, -0.5, 0.4), (-0.25, -0.35, 0.28), (0.5, -0.3, 0.25)):
        lump(Fo, (x, y, s * 0.4), (s, s * 0.85, s * 0.7), rr, sub=3, planes=3, bottom=-0.15, rz=rr.uniform(0, 3))
    So = bmesh.new()
    mound(So, 0.0, 0.0, 0.85, 0.72, 0.2, rr, z0=-0.04, sink=0.04)  # the stones bedded in a low heap of earth
    for zl, turns in ((1.0, 3.2), (0.6, 2.6)):  # the two bindings
        place(Hp, grab(Hp, lambda: coil(Hp, 0, 0, zl - 0.1, 0.31, turns, 0.07)), Mst)
    end = [Vector(p) for p in ((0.3, 0.0, 0.62), (0.45, 0.08, 0.45), (0.55, 0.17, 0.18), (0.52, 0.24, -0.08), (0.42, 0.3, -0.26), (0.33, 0.38, -0.34))]
    place(Hp, grab(Hp, lambda: tube(Hp, end, [0.055, 0.05, 0.048, 0.045, 0.04, 0.03], sides=6, uvs=0.6)), Mst)
    place(Hp, grab(Hp, lambda: lump(Hp, (0.3, 0.0, 0.62), (0.1, 0.09, 0.08), rr, sub=2, lumpy=0.3)), Mst)  # the knot
    lift = [Vector((-0.3 - 0.12 * t, 0.12 + 0.35 * t ** 1.5 + 0.06 * math.sin(t * 9), 1.0 - 1.05 * t)) for t in (i / 11 for i in range(12))]
    place(Cl, grab(Cl, lambda: lump(Cl, (-0.28, 0.06, 1.04), (0.1, 0.09, 0.08), rr, sub=2, lumpy=0.3)), Mst)  # the cloth's knot
    place(Cl, grab(Cl, lambda: strip(Cl, lift, Vector((1, -0.3, 0)), 0.42, 0.03)), Mst)  # the cloth, lifted toward the wind
    tg = Mst @ Matrix.Translation((0, 0.28, 1.4)) @ FACE @ Matrix.Rotation(math.radians(-7), 4, "Z")  # the tag on the reader's side
    place(Tg, grab(Tg, lambda: slab(Tg, 1.05, 0.66, 0.08, rr, chip=0.04, seg=5, layers=1)), tg)
    tf = tg @ Matrix.Translation((0, 0, 0.04))
    strokes(St, tf, [(0.1, -0.36, 0.38), (-0.08, -0.36, 0.3)], rr, w=0.028)  # its cut words, dark
    for x in (0.0,):  # one nail: two read as eyes in build 1
        place(Ir, grab(Ir, lambda: cyl(Ir, 0, 0, -0.01, 0.05, 0.045, 0.05, seg=8)), tf @ Matrix.Translation((x, 0.18, 0)))
    obj(name, "Stake", St, MATS["Find_OldWood"])
    obj(name, "Footstones", Fo, MATS["Find_Basalt"], smooth=True)
    obj(name, "Earth", So, MATS["Find_Soil"], smooth=True)
    obj(name, "Rope", Hp, MATS["Find_Hemp"], smooth=True)
    obj(name, "Cloth", Cl, MATS["Find_Cloth"], smooth=True)
    obj(name, "Tag", Tg, MATS["Find_PaleWood"])
    obj(name, "Nails", Ir, MATS["Find_Iron"], smooth=True)


def chart():
    """A star chart scratched on a slate sheet, left on a flat amber stone, a basalt weight on one corner: pits, a few joining
    lines and a rim, every star in the wrong place."""
    rr, name = random.Random(3324), "Find_ScrapedStarChart"
    Am, Sl, Sc, Bw = (bmesh.new() for _ in range(4))
    tip, _ = site_m((0, 0, 0), (-12, 0, 0))  # tipped toward the reader so the face reads from 15 studs
    place(Am, lump(Am, (0.0, -0.2, 0.18), (1.42, 1.12, 0.62), rr, planes=4, lumpy=0.14, flat_top=0.62, bottom=-0.2, rz=math.radians(-10)), tip)
    Mc, Rc = site_m((0, 0.66, 0), (-12, 15, 0))
    F = Mc @ Matrix.Rotation(math.radians(1.5), 4, "X")  # lying flat, face up
    place(Sl, grab(Sl, lambda: slab(Sl, 1.8, 1.3, 0.1, rr, chip=0.07)), F)
    face = F @ Matrix.Translation((0, 0, 0.05))
    stars = [(rr.uniform(-0.7, 0.7), rr.uniform(-0.48, 0.48), rr.choice((0.045, 0.055, 0.075, 0.1))) for _ in range(16)]
    for x, y, r in stars:  # pale pits, the bright ones with cut rays
        place(Sc, grab(Sc, lambda: cyl(Sc, 0, 0, -0.01, r, r * 0.85, 0.022, seg=7)), face @ Matrix.Translation((x, y, 0)))
        if r > 0.07:
            for a in (0.0, math.pi / 2):
                place(Sc, grab(Sc, lambda: bx(Sc, 0, 0, -0.01, r * 3.4, 0.018, 0.02, bev=0.0)), face @ Matrix.Translation((x, y, 0)) @ Matrix.Rotation(a + 0.4, 4, "Z"))
    for a, b in ((0, 3), (3, 7), (7, 2), (5, 9), (9, 12), (11, 14)):  # scratched joins
        (x0, y0, _), (x1, y1, _) = stars[a], stars[b]
        L = math.hypot(x1 - x0, y1 - y0)
        place(Sc, grab(Sc, lambda: bx(Sc, 0, 0, -0.01, L, 0.03, 0.02, bev=0.0)),
              face @ Matrix.Translation(((x0 + x1) / 2, (y0 + y1) / 2, 0)) @ Matrix.Rotation(math.atan2(y1 - y0, x1 - x0), 4, "Z"))
    ring = [face @ Vector((0.78 * math.cos(TAU * i / 40), 0.56 * math.sin(TAU * i / 40), 0.005)) for i in range(41)]
    tube(Sc, ring, [0.014] * 41, sides=4, uvs=0.5)  # the chart's scratched rim
    Mw, _ = site_m((0.6, 0.2, 0.4), parent=Rc)
    lump(Bw, Mw.translation, (0.24, 0.2, 0.17), rr, sub=3, planes=3)
    obj(name, "Stone", Am, MATS["Find_AmberStone"], smooth=True)
    obj(name, "Chart", Sl, MATS["Find_Slate"])
    obj(name, "Scratches", Sc, MATS["Find_Scratch"])
    obj(name, "Weight", Bw, MATS["Find_Basalt"], smooth=True)


def crate():
    """A Compact ore crate half in a sand drift: board sides on corner posts, an iron band, the lid knocked askew with one board
    gone and dark ore showing, salt crust on the lid, the buyer's tag still nailed to its face."""
    rr, name = random.Random(3230), "Find_CompactBuyersTag"
    Wd, Ir, Sa, Sd, Tg, Or = (bmesh.new() for _ in range(6))
    M, _ = site_m((0, 0.6, 0), (0, 8, 0))  # the crate's centre; local x 2.0 wide, y 1.6 deep, z 1.6 up
    W, D, H = 2.0, 1.6, 1.6

    def body():
        for sx in (-1, 1):
            for sy in (-1, 1):
                bx(Wd, sx * (W / 2 - 0.09), sy * (D / 2 - 0.09), -H / 2, 0.2, 0.2, H - 0.05, mode="timber", bev=0.03)
        for k in range(4):  # boards: faces along x, ends along y
            z = -H / 2 + 0.03 + k * 0.385
            for sy in (-1, 1):
                bx(Wd, rr.uniform(-0.02, 0.02), sy * (D / 2 - 0.04), z, W - 0.22, 0.08, 0.33 + rr.uniform(-0.02, 0.01), mode="timber", bev=0.025)
            for sx in (-1, 1):
                bx(Wd, sx * (W / 2 - 0.04), 0, z, 0.08, D - 0.22, 0.33 + rr.uniform(-0.02, 0.01), mode="timber", bev=0.025)
        bx(Wd, 0, 0, -H / 2, W - 0.1, D - 0.1, 0.08, bev=0.0)  # the floor
    place(Wd, grab(Wd, body), M)

    def band():
        z = 0.3
        for sy in (-1, 1):
            bx(Ir, 0, sy * (D / 2 + 0.005), z, W + 0.04, 0.03, 0.12, bev=0.01)
        for sx in (-1, 1):
            bx(Ir, sx * (W / 2 + 0.005), 0, z, 0.03, D + 0.04, 0.12, bev=0.01)
        for sx in (-1, 1):
            for sy in (-1, 1):
                cyl(Ir, sx * (W / 2 - 0.15), sy * (D / 2 + 0.025), z + 0.03, 0.035, 0.03, 0.06, seg=6)
                for zc in (-0.78, 0.5):  # corner plates
                    bx(Ir, sx * (W / 2 - 0.14), sy * (D / 2 + 0.012), zc, 0.28, 0.025, 0.26, bev=0.008)
        bx(Ir, -0.45, D / 2 + 0.03, 0.42, 0.13, 0.04, 0.36, bev=0.01)  # the hasp, hanging open
    place(Ir, grab(Ir, band), M)
    place(Or, grab(Or, lambda: bx(Or, 0, 0, -H / 2 + 0.05, W - 0.17, D - 0.17, H - 0.12, bev=0.0)), M)  # ore dust dark behind the gaps
    Ml = M @ Matrix.Translation((0.06, 0.03, H / 2 - 0.02)) @ Matrix.Rotation(math.radians(6), 4, "Y")  # the lid, lifted on one side

    def lid():
        for k, y in enumerate((-0.6, -0.2, 0.2, 0.6)):
            if k != 2:  # one board gone
                bx(Wd, rr.uniform(-0.03, 0.03), y, 0.0, W + 0.1, 0.38, 0.1, mode="timber", bev=0.025)
        for x in (-0.75, 0.75):
            bx(Wd, x, 0, -0.08, 0.16, D - 0.3, 0.08, mode="timber", bev=0.02)
    place(Wd, grab(Wd, lid), Ml)
    for i in range(12):  # ore heaped up through the gap
        place(Or, grab(Or, lambda: lump(Or, (0, 0, 0), (rr.uniform(0.13, 0.2), rr.uniform(0.12, 0.18), rr.uniform(0.1, 0.15)), rr, sub=2, planes=3, lumpy=0.3)),
              Ml @ Matrix.Translation((-0.85 + 0.155 * i + rr.uniform(-0.04, 0.04), 0.2 + rr.uniform(-0.09, 0.09), 0.02 + rr.uniform(0, 0.05))))
    for x, y, rx, ry in ((0.45, -0.62, 0.42, 0.12), (-0.3, -0.55, 0.3, 0.1), (-0.5, 0.62, 0.36, 0.11), (0.7, 0.6, 0.22, 0.1),
                         (0.05, -0.2, 0.18, 0.08), (-0.85, -0.15, 0.12, 0.2), (0.88, 0.0, 0.1, 0.25)):  # crust along the board edges
        place(Sa, grab(Sa, lambda: slab(Sa, rx * 2, ry * 2, 0.025, rr, chip=0.05, seg=5, layers=1)), Ml @ Matrix.Translation((x, y, 0.105)))
    tg = M @ Matrix.Translation((0.3, D / 2 + 0.03, 0.05)) @ FACE @ Matrix.Rotation(math.radians(8), 4, "Z")  # the tag, reader's side
    place(Tg, grab(Tg, lambda: slab(Tg, 0.8, 0.5, 0.05, rr, chip=0.03, seg=4, layers=1)), tg)
    tf = tg @ Matrix.Translation((0, 0, 0.025))
    torus(Ir, tf @ Matrix.Translation((-0.17, -0.02, 0.005)), 0.13, 0.02, n=20, sides=4)  # the Compact's burnt seal
    for a in (0.6, -0.6):
        place(Ir, grab(Ir, lambda: bx(Ir, 0, 0, -0.01, 0.2, 0.025, 0.025, bev=0.0)), tf @ Matrix.Translation((-0.17, -0.02, 0)) @ Matrix.Rotation(a, 4, "Z"))
    strokes(Ir, tf, [(0.05, 0.02, 0.32), (-0.07, 0.02, 0.28)], rr, w=0.02, L=(0.04, 0.08))  # the buyer's name
    place(Ir, grab(Ir, lambda: cyl(Ir, 0, 0, -0.01, 0.045, 0.04, 0.045, seg=8)), tf @ Matrix.Translation((0, 0.18, 0)))  # one nail
    mound(Sd, 0.15, -0.3, 1.45, 1.05, 0.8, rr, n=16, z0=-0.03, sink=0.02, skew=(-0.12, -0.18), pw=2.2)  # feathered into the ground
    obj(name, "Wood", Wd, MATS["Find_SunWood"])
    obj(name, "Iron", Ir, MATS["Find_Iron"])
    obj(name, "Salt", Sa, MATS["Find_Salt"], smooth=True)
    obj(name, "Drift", Sd, MATS["Find_Sand"], smooth=True)
    obj(name, "Tag", Tg, MATS["Find_PaleWood"])
    obj(name, "Ore", Or, MATS["Find_Ore"])


SC_L, SC_W = 2.2, 1.7  # the hero scale: length root to tip, width (studs)
RING = (0.30, 0.20, 0.17, 0.034)  # ring centre x (studs), v (0..1 up the scale), radius, wire radius


def sc_shape(x, v, seed=0):
    """The shed scale's outline and big form, shared by the mesh and its maps. x studs across, v 0 (root) .. 1 (tip).
    Returns (inside, height in studs, groove mask for the maps). Shield-broad low, drawn to a blunt point, chipped rim,
    broken root, a keel up the middle, growth ridges round the root, and scale grown over the ring's upper arc."""
    hw = SC_W / 2 * (1 - np.clip((v - 0.32) / 0.68, 0, 1) ** 1.7) ** 0.75 * (0.86 + 0.14 * np.clip(v / 0.32, 0, 1))
    k = np.abs(x) / np.maximum(hw, 1e-3)
    chips = 0.07 * np.clip(np.sin(v * 41 + seed) * np.sin(v * 17 + 2.1 + seed), 0, 1) ** 3
    root = 0.035 + 0.05 * np.abs(np.sin(x * 9.0 + 1.3 + seed)) ** 2 + 0.03 * np.clip(np.sin(x * 23 + seed), 0, 1)  # broken where it tore loose
    inside = (k < 1 - chips) & (v > root) & (v < 1)
    g = np.sqrt((x / (SC_W * 0.62)) ** 2 + ((v + 0.12) / 1.12) ** 2)  # growth rings centre below the root
    fan = np.arctan2(v + 0.12, x)  # striations fan from the root to the tip, like a reptile's keeled scale (rings read as a clam)
    ridge = 0.003 * np.clip(np.sin(g * 2 * np.pi * 6.5), 0, 1) ** 2 + 0.006 * np.clip(np.sin(fan * 14), 0, 1) ** 2 * np.clip(v * 2, 0, 1)
    h = 0.13 * (1 - np.clip(k, 0, 1) ** 2) * (0.6 + 0.4 * np.sin(np.pi * np.clip(v, 0, 1)))  # domed across, highest mid-length
    h = h + 0.11 * np.exp(-(x / 0.13) ** 2) * np.clip(v, 0, 1) ** 0.7 + ridge  # the keel runs out to the tip
    rx, rv, R, r = RING
    dx, dy = x - rx, (v - rv) * SC_L
    dr = np.hypot(dx, dy)
    over = np.exp(-((dr - R) / (2.6 * r)) ** 2) * np.clip(np.cos(np.arctan2(dy, dx) - 2.1) * 1.6, 0, 1)  # the arc toward the keel
    h = h + 0.075 * over
    edge = np.clip((k - 0.82) / 0.18, 0, 1)
    h = h - 0.05 * edge ** 2  # the rim thins and turns down
    groove = np.clip(1 - np.sin(fan * 14) * 2, 0, 1) * 0.3 * np.clip(v * 2, 0, 1)
    return inside, h, groove


def sc_thick(v):
    return 0.2 * (1 - v) + 0.06 * v


def scale_mat2(n=1024):
    """Skarn's own palette: near-black charcoal with a cold steel-blue on the ridges, pale ash in every groove and settled
    toward the root, the chipped rim worn grey (never white), matte. UV: u across (0..1 over SC_W), v root to tip."""
    vv, uu = np.mgrid[0:n, 0:n] / (n - 1)
    x, v = (uu - 0.5) * SC_W, vv
    inside, h, groove = sc_shape(x, v)
    g = np.sqrt((x / (SC_W * 0.62)) ** 2 + ((v + 0.12) / 1.12) ** 2)
    fine = np.sin(np.arctan2(v + 0.12, x) * 150 + 0.8 * field(n, 1.4, 551))  # fine striations between the ridges
    ang = np.arctan2(v + 0.12, x)
    stri = np.sin(ang * 260 + 3 * field(n, 1.2, 552)) * np.clip(g, 0, 1)  # striations fanning from the root
    pits, dust = field(n, 0.45, 553), field(n, 1.6, 554)
    hmap = h * 6 + 0.015 * fine + 0.01 * stri - 0.05 * np.clip(pits - 1.6, 0, 2)
    crest = np.clip(nmap(hmap, 30.0)[..., 1] - 0.5, 0, 1)  # faces turned toward the tip catch the cold light
    base = np.array([0.05, 0.14, 0.30]) * (0.85 + 0.15 * field(n, 1.1, 555)[..., None])
    steel = np.array([0.30, 0.55, 0.80])
    col = base + (steel - base) * np.clip(crest * 3 + 0.25 * np.clip(fine, 0, 1), 0, 0.8)[..., None]
    ash = np.array([0.40, 0.42, 0.44]) * (0.9 + 0.08 * dust[..., None])
    hw = SC_W / 2 * (1 - np.clip((v - 0.32) / 0.68, 0, 1) ** 1.7) ** 0.75 * (0.86 + 0.14 * np.clip(v / 0.32, 0, 1))
    k = np.abs(x) / np.maximum(hw, 1e-3)
    amt = np.clip(0.55 * groove * np.clip(1 - fine, 0, 1) + 0.5 * np.clip(0.3 - v, 0, 1) + 0.15 * np.clip(dust - 0.6, 0, 1), 0, 0.6)
    col = col * (1 - amt[..., None]) + ash * amt[..., None]
    worn = np.maximum(np.clip((k - 0.80) / 0.14, 0, 1) * 0.8, 0.55 * np.exp(-(x / 0.09) ** 2) * np.clip(v * 1.4, 0, 1))  # rim and keel worn pale
    col = col * (1 - worn[..., None]) + np.array([0.62, 0.70, 0.76]) * worn[..., None]
    rough = 0.55 - 0.25 * np.clip(crest * 3, 0, 1) + 0.25 * amt  # a horn plate's sheen on the crest
    material("Find_Scale", save("Find_Scale_Color", np.clip(col, 0, 1)), save("Find_Scale_Roughness", np.clip(rough, 0, 1), True),
             save("Find_Scale_Normal", nmap(hmap, 10.0), True))
    f1, f2 = field(512, 1.3, 561), field(512, 0.5, 562)
    rust = np.array([0.30, 0.13, 0.06]) * (0.8 + 0.2 * f2[..., None])
    iron = np.array([0.10, 0.10, 0.11])
    m = np.clip(0.55 + 0.35 * f1, 0, 1)[..., None]
    material("Find_RustIron", save("Find_RustIron_Color", np.clip(iron * (1 - m) + rust * m, 0, 1)),
             save("Find_RustIron_Roughness", np.clip(0.62 + 0.25 * m[..., 0], 0, 1), True), save("Find_RustIron_Normal", nmap(0.5 + 0.1 * f2, 6.0), True),
             metal=save("Find_RustIron_Metal", np.clip(0.7 - 0.6 * m[..., 0], 0, 1), True))


def sc_mesh(bm, s=1.0, seed=0, nu=56, nv=72, v_cut=1.0):
    """The scale as a solid shell from sc_shape: a domed top grid, the same grid pushed down by the thickness, walls round
    its chipped outline. s scales it; v_cut < 1 keeps only the part below v_cut (a broken fragment). Local frame: x across,
    y up its length (root at y=0), z out of its face. Returns its verts."""
    uvl = bm.loops.layers.uv.verify()
    xs = np.linspace(-SC_W / 2, SC_W / 2, nu + 1)
    vs = np.linspace(0, 1, nv + 1)
    X, V = np.meshgrid(xs, vs)
    inside, H, _ = sc_shape(X, V, seed)
    inside &= V <= v_cut + 1e-6
    # The outline follows the cells unless the rim verts move onto it: each inside vert with an outside neighbour slides
    # toward that neighbour to where inside ends (bisection), so the edge is the shape's own curve, not a staircase.
    PX, PV = X.copy(), V.copy()
    for j in range(nv + 1):
        for i in range(nu + 1):
            if not inside[j, i]:
                continue
            out = [(jj, ii) for jj, ii in ((j, i - 1), (j, i + 1), (j - 1, i), (j + 1, i))
                   if 0 <= jj <= nv and 0 <= ii <= nu and not inside[jj, ii]]
            if not out:
                continue
            dx = sum(X[jj, ii] - X[j, i] for jj, ii in out) / len(out)
            dv = sum(V[jj, ii] - V[j, i] for jj, ii in out) / len(out)
            lo_, hi_ = 0.0, 0.9
            for _ in range(7):
                mid = (lo_ + hi_) / 2
                ok_ = sc_shape(np.array(X[j, i] + dx * mid), np.array(V[j, i] + dv * mid), seed)[0]
                ok_ = bool(ok_) and V[j, i] + dv * mid <= v_cut + 1e-6
                lo_, hi_ = (mid, hi_) if ok_ else (lo_, mid)
            PX[j, i], PV[j, i] = X[j, i] + dx * lo_, V[j, i] + dv * lo_
    H = sc_shape(PX, PV, seed)[1]
    grid = {}
    for j in range(nv + 1):
        for i in range(nu + 1):
            grid[j, i] = bm.verts.new((PX[j, i] * s, PV[j, i] * SC_L * s, H[j, i] * s))
    top = []
    for j in range(nv):
        for i in range(nu):
            if inside[j, i] and inside[j, i + 1] and inside[j + 1, i] and inside[j + 1, i + 1]:
                f = bm.faces.new((grid[j, i], grid[j, i + 1], grid[j + 1, i + 1], grid[j + 1, i]))
                for l, (jj, ii) in zip(f.loops, ((j, i), (j, i + 1), (j + 1, i + 1), (j + 1, i))):
                    l[uvl].uv = (ii / nu, jj / nv)
                top.append(f)
    for v in [v for v in grid.values() if not v.link_faces]:
        bm.verts.remove(v)
    ex = bmesh.ops.extrude_face_region(bm, geom=top)
    for v in [e for e in ex["geom"] if isinstance(e, bmesh.types.BMVert)]:
        v.co.z -= sc_thick(v.co.y / (SC_L * s)) * s
    bmesh.ops.reverse_faces(bm, faces=top)
    return [v for v in bm.verts]


def scale():
    """A shed scale of Skarn, the Azure Wyrm, leaning on the basalt in the pilgrims' shelter, its foot in the
    ash. Azure, a horn plate with a pale worn keel and rim (charcoal vanished on the black basalt); it grew round a man's
    iron ring, which shows rusted on one side and vanishes under the scale on the other. No glow."""
    rr, name = random.Random(6556), "Find_RingedScale"
    scale_mat2()
    Rk, As, Sc, Ir = fresh(4)
    lump(Rk, (0.05, -0.45, 0.66), (1.45, 1.1, 1.0), rr, sub=5, planes=6, lumpy=0.16, bottom=-0.25, rz=math.radians(-20))
    mound(As, 0.0, 0.9, 1.3, 0.7, 0.17, rr, z0=-0.03)
    Ms, _ = site_m((0, 0.95, -1.0), (16, 0, 8))
    F = Ms @ FACE @ Matrix.Translation((0, -0.45 * SC_L, 0))  # the prompt point sits mid-scale; root down in the ash
    place(Sc, grab(Sc, lambda: sc_mesh(Sc)), F)
    rx, rv, R, r = RING
    _, hr, _ = sc_shape(np.array(rx), np.array(rv))
    torus(Ir, F @ Matrix.Translation((rx, rv * SC_L, float(hr) - 0.045)) @ Matrix.Rotation(0.12, 4, "X"), R, r, n=28, sides=10)
    obj(name, "Rock", Rk, MATS["Find_Basalt"], smooth=True)
    obj(name, "Ash", As, MATS["Find_Ash"], smooth=True)
    obj(name, "Scale", Sc, MATS["Find_Scale"], smooth=True)
    obj(name, "Ring", Ir, MATS["Find_RustIron"], smooth=True)


BUILD = [("Find_OssuaryLookout", ossuary), ("Find_WardenRopeWard", ward), ("Find_ScrapedStarChart", chart),
         ("Find_CompactBuyersTag", crate), ("Find_RingedScale", scale)]


# ------------------------------------------------------------------------------------------ the boxes they replace (FindSites.luau)
def load_sites():
    src = (ROOT / "src/shared/FindSites.luau").read_text(encoding="utf-8")
    cols = {k: tuple(int(c) / 255 for c in v.split(",")) for k, v in re.findall(r"(\w+) = \{ (\d+, \d+, \d+) \}", src)}
    sites, cur = {}, None
    num = r"\{ ([-\d.]+), ([-\d.]+), ([-\d.]+) \}"
    for line in src.splitlines():
        m = re.search(r'Id = "(\w+)"', line)
        if m:
            cur = sites.setdefault(m.group(1), [])
        m = re.search(r'part\("(\w+)", ' + num + ", " + num + r', "(\w+)"', line)
        if m and cur is not None:
            g = m.groups()
            turn, on = re.search(r"Turn = " + num, line), re.search(r'On = "(\w+)"', line)
            cur.append({"name": g[0], "size": tuple(map(float, g[1:4])), "at": tuple(map(float, g[4:7])), "color": cols.get(g[7], (0.5, 0.5, 0.5)),
                        "turn": tuple(map(float, turn.groups())) if turn else (0, 0, 0), "on": on.group(1) if on else None})
    return sites  # shortcut: the slate's generated scratches and the chart's pits are left out of the box set


def box_set(site_id, rows):
    bm, frames = bmesh.new(), {}
    me = bpy.data.meshes.new(f"Box_{site_id}")
    for r in rows:
        Mb, Rr = site_m(r["at"], r["turn"], frames.get(r["on"]))
        frames[r["name"]] = Rr
        vs = grab(bm, lambda: bmesh.ops.create_cube(bm, size=1.0))
        sx, sy, sz = r["size"]
        for v in vs:
            v.co = Mb @ Vector((v.co.x * sx, -v.co.z * sz, v.co.y * sy))
        m = bpy.data.materials.new(f"BoxCol_{site_id}_{r['name']}")
        try:
            m.use_nodes = True
        except Exception:
            pass
        next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = r["color"] + (1,)
        me.materials.append(m)
        for f in {f for v in vs for f in v.link_faces}:
            f.material_index = len(me.materials) - 1
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(f"Box_{site_id}", me)
    bpy.context.scene.collection.objects.link(o)
    return o


# ------------------------------------------------------------------------------------------ the sheet renders
LOOK = {  # ground colour, sky colour, sun energy, world strength
    "Find_OssuaryLookout": ((0.82, 0.86, 0.90), (0.62, 0.68, 0.76), 2.2, 0.8),
    "Find_WardenRopeWard": ((0.10, 0.15, 0.06), (0.50, 0.58, 0.55), 2.4, 0.8),
    "Find_ScrapedStarChart": ((0.52, 0.33, 0.17), (0.86, 0.66, 0.50), 2.6, 0.9),
    "Find_CompactBuyersTag": ((0.68, 0.54, 0.37), (0.86, 0.74, 0.60), 2.8, 0.9),
    "Find_RingedScale": ((0.12, 0.12, 0.13), (0.42, 0.46, 0.52), 1.1, 0.6),  # the shelter's basalt, light as the in-game still
}


def sheet_renders():
    sc = bpy.context.scene
    cam, ground, sun = sc.camera, bpy.data.objects["Ground"], next(o for o in sc.objects if o.type == "LIGHT")
    gm = next(n for n in ground.data.materials[0].node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bg = next(n for n in sc.world.node_tree.nodes if n.type == "BACKGROUND")
    ground.scale, ground.location = (300, 300, 1), Vector((0, 0, -0.02))
    for o in sc.objects:
        if o.name.startswith("Ref_Figure"):
            o.hide_render = True
    sites = load_sites()
    boxes = {k: box_set(k[5:], sites[k[5:]]) for k in LOOK}
    allp = [o for os_ in PIECES.values() for o in os_]
    for name, (gc, sky, sun_e, w_s) in LOOK.items():
        if name not in PIECES:
            continue
        gm.inputs["Base Color"].default_value = gc + (1,)
        bg.inputs["Color"].default_value = sky + (1,)
        bg.inputs["Strength"].default_value = w_s
        sun.data.energy = sun_e
        h = PARTS_LIST[name]["size_xyz"][1]
        aim = Vector((0, 0, h * 0.45))
        far = Vector((2.0, 15.0, 4.6))  # a player's eye 15 studs off on the reader's side, a little to one side
        for show, tag in (("box", "box15"), ("model", "model15"), ("model", "close")):
            for o in allp:
                o.hide_render = not (show == "model" and o in PIECES[name])
            for k, b in boxes.items():
                b.hide_render = not (show == "box" and k == name)
            if tag == "close":
                shoot(sc, cam, aim + Vector((1.6, 4.6, 1.8)) * max(1.0, h / 2.4), aim, 35.0, CAP / f"{name}_{tag}.png", res=(960, 540))
            else:  # Roblox's default 70 degree vertical field of view; the sheet crops the middle quarter at one to one
                shoot(sc, cam, far, aim, 12 / math.tan(math.radians(35)), CAP / f"{name}_{tag}_full.png", res=(1920, 1080), vert=True)
    for o in allp:
        o.hide_render = False


prep()
for d in (OUT, UP, CAP, PARTS, NOTE.parent):
    d.mkdir(parents=True, exist_ok=True)
tex_mats()
(PARTS / f"{FAMILY}_parts_list.json").write_text(json.dumps(PARTS_LIST, indent=2) + "\n")
run_family(BUILD)
for name in PARTS_LIST:
    if name in PACK:
        got, want = PACK[name]["size_studs_xyz_roblox"], PARTS_LIST[name]["size_xyz"]
        print("FIND_SIZE", name, got, "want", want, "OK" if all(abs(g - w) <= max(0.5, w * 0.2) for g, w in zip(got, want)) else "OFF",
              "max_sub", max(PACK[name]["sub_meshes"].values()), flush=True)
if not NORENDER:
    sheet_renders()
print("FINDS_OK", flush=True)
