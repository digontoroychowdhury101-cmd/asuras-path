"""Amberfall landmark: the Cliff Monastery (LANDMARK-BUILD-SPEC section 2; concept amberfall_1_cliff_monastery_kit.webp).

  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --python-exit-code 1 -P tools/blender/landmarks/amberfall_cliff_monastery.py -- [out_dir]
  default out_dir: assets/source/landmarks/amberfall_monastery     env: MONASTERY_MODE=clay|bake  VESP_RENDER_SAMPLES
  Needs <out_dir>/wall.json, the terrain in kit axes:
    python3 tools/lune_compat.py tools/amberfall_wall_profile.luau > assets/source/landmarks/amberfall_monastery/wall.json

Pagoda halls bolted to the Amberfall chasm's west wall (LandmarkLayout.AmberfallMonastery), seen from the AmberfallCrossing up the
gorge. From the rim a gothic gate opens on a plank stair cantilevered down the cliff on diagonal braces to the Cliff Hall: two red
lacquer storeys on a timber trestle, gothic stone flanks with pointed windows, a bell eave over its balcony and torn banners. A
walkway on stilts runs on to the Pagoda Tower, a gothic stone base on the upper ledge (lancets, rose, buttresses, crocketed
pinnacles) carrying five lacquer pagoda tiers whose gilt finial clears the rim. From the tower's gallery a rope bridge between gothic
pylons crosses to a bell pavilion on a sandstone spire standing in the chasm (terrain, LandmarkLayout Seats). North of the tower a
spring leaves a grotto in the cliff and falls in two tiers to the chasm floor.

Hard-surface LOW (lobby_kit_geo solids) -> HIGH (LOW subdivided, chipped and pitted) -> vesp_bake per role on CC0 Poly Haven bases
(outputs/vesperhold/THIRD_PARTY.md):
  Gothic     medieval_blocks_03, pale gold-grey     collision Precise (tower base, hall flanks, pylons, gate, spire plinth)
  Trim       medieval_blocks_03, darker             no collision (string courses, archivolts, tracery, pinnacles)
  Planks     distressed_painted_planks, weathered   collision Precise (every floor, stair tread, walkway and bridge plank)
  Rails      distressed_painted_planks, vermilion   collision Precise (balcony, gallery, walkway and stair rails)
  Vermilion  distressed_painted_planks, vermilion   no collision (columns, lattice screens, architraves, upper-tier rails)
  Braces     distressed_painted_planks, dark brown  no collision (stilts, joists, diagonal braces, stringers)
  Tiles      roof_slates_02, dusty grey             no collision
  Soffit     distressed_painted_planks, red-brown   no collision (roof undersides, rafters)
  Rope       bark_willow_02, straw                  no collision
  Bells      metal_plate_02, bronze and verdigris   no collision
  Gilt       metal_plate_02, tarnished gold         no collision
  Iron       metal_plate_02, rust                   no collision (bell chains, brace shoes)
  Banner     distressed_painted_planks, faded red   no collision
  Water      bark_willow_02, pale aqua streaks      no collision; LandmarkWorld makes it translucent
Units studs, Z up. Origin: the foot of the upper cliff on the upper ledge. +Y out of the wall into the chasm, +X along the wall
toward the crossing (south when placed at Yaw 104).
"""
import json
import math
import os
import random
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent))
sys.path.insert(0, str(HERE.parent / "vesperhold"))
import bpy  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import amberfall_broken_bridge as BR  # noqa: E402  (src)
import bellwood_temple_hall as H  # noqa: E402  (src)
import lobby_kit_roofs as roofs  # noqa: E402
import vesperhold_figures as FG  # noqa: E402
import vesperhold_gargoyles as G  # noqa: E402
from amberfall_broken_bridge import T, foil, lancet, link_mesh, pointed  # noqa: E402
from lobby_kit_geo import Mesh, xz_plane  # noqa: E402
from vesperhold_figures import log  # noqa: E402

ROOT = HERE.parents[2]
NAME = "Amberfall_CliffMonastery"
BUILDER = "tools/blender/landmarks/amberfall_cliff_monastery.py (win-115, hard-surface + Cycles bake)"
ROLES = ("Gothic", "Trim", "Planks", "Rails", "Vermilion", "Braces", "Tiles", "Soffit", "Rope", "Bells", "Gilt", "Iron", "Banner",
         "Water")
TAU = 2 * math.pi
UP = Vector((0, 0, 1))

# ---- plan (kit axes; z = 0 is the upper ledge at the origin, the rim about +128, the lower ledge about -158, the floor about -325)
TX, TY, TW, TD, TF, TB = -52.0, 8.0, 34.0, 30.0, -8.0, 56.0   # tower base: centre, width (x), depth (y), foot, top
GAL = 4.0                                                      # gallery overhang past the base on the front and both flanks
TIERS = ((28.0, 15.0, 42.0, 8.0), (24.0, 13.0, 37.0, 7.0), (21.0, 12.0, 32.0, 6.5), (18.0, 11.0, 28.0, 6.0), (15.0, 10.0, 24.0, 5.5))
HX0, HX1, HZ, HYF, HYC = 8.0, 58.0, 62.0, 10.0, 18.0           # hall: x span, floor top, front colonnade line, balcony edge
LANDX = 68.0                                                   # the hall floor runs on south to here as the stair's landing
STAIR_TOP_X, STAIR_W, MID_LAND = 176.0, 6.5, 6.0               # stair: top x, width, length of the flat landing half way down
WALK_Y = (4.0, 11.0)                                           # hall -> tower walkway between these y
SPIRE = (-90.0, 160.0)                                         # sandstone spire (terrain) centre
SPIRE_TOP, PLAT_R = 52.0, 13.0                                 # pavilion deck height and platform radius
WFX = -140.0                                                   # the waterfall's line along the wall
BRIDGE_A = Vector((-64.0, TY + TD / 2 + GAL - 0.4, TB))        # rope bridge start on the gallery's front edge


class Piece:
    def __init__(self):
        self.meshes = {}

    def m(self, role):
        role = {"Roof": "Tiles", "Timber": "Soffit", "Lacquer": "Vermilion"}.get(role, role)
        if role not in self.meshes:
            self.meshes[role] = Mesh(f"{NAME}__{role}", role, 8.0)
        return self.meshes[role]


def placed(pc, M, fn, *args):
    """Build fn(sub, *args) in its own frame, then merge every role into pc through M."""
    sub = Piece()
    r = fn(sub, *args)
    for role, mesh in sub.meshes.items():
        pc.m(role).merge(mesh.bm, M)
    return r


# ============================================================================================ terrain (wall.json, heightAt in kit axes)
class Wall:
    def __init__(self, path):
        t = Path(path).read_text(encoding="utf-8")
        d = json.loads(t[t.index('{"x0"'):t.rindex("}") + 1])
        self.x0, self.dx, self.y0, self.dy = d["x0"], d["dx"], d["y0"], d["dy"]
        self.h = d["h"]
        self.nx, self.ny = len(self.h), len(self.h[0])
        self.seats = d.get("seats", [])  # LandmarkLayout.AmberfallMonastery.Seats: the spire the game writes

    def ground(self, x, y):
        fx = min(max((x - self.x0) / self.dx, 0), self.nx - 1.001)
        fy = min(max((y - self.y0) / self.dy, 0), self.ny - 1.001)
        i, j = int(fx), int(fy)
        u, v = fx - i, fy - j
        h = self.h
        return (h[i][j] * (1 - u) + h[i + 1][j] * u) * (1 - v) + (h[i][j + 1] * (1 - u) + h[i + 1][j + 1] * u) * v

    def rim(self, x):
        return max(self.ground(x, y) for y in range(-110, -20, 2))

    def face(self, x, z):
        """The cliff face at height z: the first y (from the rim outward) where the ground falls below z."""
        y = -110.0
        while y < 120 and self.ground(x, y) >= z:
            y += 0.25
        return y


# ============================================================================================ small solids
def frame_M(o, xa, ya, za):
    return Matrix(((xa.x, ya.x, za.x, o.x), (xa.y, ya.y, za.y, o.y), (xa.z, ya.z, za.z, o.z), (0, 0, 0, 1)))


def axes(t, up=UP):
    t = t.normalized()
    side = t.cross(up)
    if side.length < 1e-4:
        side = t.cross(Vector((1, 0, 0)))
    side.normalize()
    return t, side, side.cross(t).normalized()


def beam(mesh, a, b, w, h, up=UP, bevel=0.08):
    """Timber of cross-section w x h from a to b."""
    a, b = Vector(a), Vector(b)
    t, side, nrm = axes(b - a, up)
    mesh.box((0, 0, 0), (w, (b - a).length, h), frame_M((a + b) / 2, side, t, nrm), bevel=bevel)


def axis_M(o, d):
    """Matrix whose +Z is d, at o."""
    q = Vector((0, 0, 1)).rotation_difference(Vector(d).normalized())
    return Matrix.Translation(Vector(o)) @ q.to_matrix().to_4x4()


def circle(r, n=6):
    return [(r * math.cos(TAU * k / n), r * math.sin(TAU * k / n)) for k in range(n)]


def rope(pc, pts, r=0.28, up=UP):
    pc.m("Rope").sweep(circle(r, 6), [Vector(p) for p in pts], up=up)


def mini_chain(pc, top, bot, L=1.25, W=0.72, r=0.14):
    """Small bell chain: links of length L from top down to bot, alternating 90 degrees."""
    top, bot = Vector(top), Vector(bot)
    d = bot - top
    n = max(int(d.length / (L * 0.78)), 1)
    t = d.normalized()
    for k in range(n):
        c = top + d * ((k + 0.5) / n)
        nrm = Vector((1, 0, 0)) if k % 2 == 0 else Vector((0, 1, 0))
        link_mesh(pc.m("Iron"), c, t, nrm, L=L, W=W, r=r, nu=8, nv=5)


def arch_ring(mesh, cx, w, zs, k, wd, depth, M):
    """Archivolt round a pointed opening of width w springing at zs (the bridge tower's moulding)."""
    ri = pointed(cx, w, zs, k, 10)
    ro = pointed(cx, w + 2 * wd, zs, k * w / (w + 2 * wd) * 1.1, 10)
    mesh.prism([(cx + w / 2 + wd, zs)] + ro + [(cx - w / 2 - wd, zs), (cx - w / 2, zs)] + ri[::-1] + [(cx + w / 2, zs)], (), depth,
               M @ xz_plane(0, depth))


def tracery(mesh, cx, z0, w, zs, M):
    """A mullion and a trefoil in a lancet's head."""
    mesh.box((cx, 0, (z0 + zs) / 2), (0.6, 0.45, zs - z0), M, bevel=0.05)
    mesh.prism(foil(cx, zs + w * 0.42, w * 0.32, 3, 36, math.pi / 2), [foil(cx, zs + w * 0.42, w * 0.2, 3, 36, math.pi / 2)], 0.45,
               M @ xz_plane(0, 0.45))


def bell(pc, top, R, rng, chain_len=0.0, bands=True, bosses=0):
    """Bronze temple bell hanging from `top` (chain_len of chain first): flared mouth, hollow, raised bands, bosses on the waist."""
    b = pc.m("Bells")
    top = Vector(top)
    if chain_len > 0:
        mini_chain(pc, top, top - Vector((0, 0, chain_len)), L=0.5 + R * 0.4, W=0.3 + R * 0.22, r=0.06 + R * 0.04)
    Hh = 2.3 * R
    c = top - Vector((0, 0, chain_len))
    prof = [(0.0, -0.32 * Hh), (0.62 * R, -0.42 * Hh), (0.86 * R, -Hh), (1.0 * R, -0.985 * Hh), (1.04 * R, -0.93 * Hh),
            (0.95 * R, -0.8 * Hh), (0.86 * R, -0.55 * Hh), (0.83 * R, -0.3 * Hh), (0.78 * R, -0.1 * Hh), (0.6 * R, -0.01 * Hh),
            (0.0, 0.03 * Hh)]
    b.lathe(prof, 16, T(*c))
    link_mesh(b, c + Vector((0, 0, 0.18 * R)), Vector((0, 0, 1)), Vector((1, 0, 0)), L=0.62 * R, W=0.46 * R, r=0.09 * R, nu=10, nv=5)
    if bands:
        for f, rr in ((0.27, 0.835), (0.6, 0.88), (0.87, 0.99)):
            z = c.z - f * Hh
            b.lathe([(rr * R, z - 0.035 * Hh), (rr * R + 0.06 * R, z - 0.02 * Hh), (rr * R + 0.06 * R, z + 0.02 * Hh),
                     (rr * R, z + 0.035 * Hh)], 16, T(c.x, c.y, 0), caps=(False, False))
    for k in range(bosses):  # lotus bosses on the waist
        a = TAU * k / bosses + 0.3
        d = Vector((math.cos(a), math.sin(a), 0))
        o = c + d * (0.87 * R) - Vector((0, 0, 0.44 * Hh))
        pc.m("Gilt").lathe([(0.0, 0.0), (0.16 * R, 0.0), (0.13 * R, 0.07 * R), (0.0, 0.1 * R)], 8, axis_M(o, d))
    pc.m("Banner").lathe([(0.0, 0.0), (0.09 * R, -0.05 * R), (0.07 * R, -0.5 * R), (0.0, -0.55 * R)], 6,
                         T(c.x, c.y, c.z - Hh - 0.1 * R))  # a short tassel under the clapper


LANTERNS = []  # each paper lantern's body centre (kit axes), written to fit.json for LandmarkLayout.AmberfallMonastery.Lanterns


def lantern(pc, hook, chain=1.0, R=0.9):
    """Red paper lantern hanging from `hook`: a short iron chain, gilt caps, a ribbed oval body (Banner cloth) and a tassel. The game
    hangs a warm light at the body centre."""
    hook = Vector(hook)
    if chain > 0:
        mini_chain(pc, hook, hook - Vector((0, 0, chain)), L=0.5, W=0.32, r=0.06)
    top = hook.z - chain
    H = 2.1 * R
    zc = top - 0.3 - H / 2
    g = pc.m("Gilt")
    g.lathe([(0.0, top + 0.05), (0.3 * R, top + 0.05), (0.5 * R, top - 0.18), (0.46 * R, top - 0.34)], 12, T(hook.x, hook.y, 0))
    prof = []
    for k in range(15):
        t = k / 14
        r = R * (0.42 + 0.58 * math.sin(math.pi * t)) * (0.965 if k % 2 else 1.0)
        prof.append((r, zc + H / 2 - H * t))
    pc.m("Banner").lathe([(0.0, zc + H / 2)] + prof + [(0.0, zc - H / 2)], 16, T(hook.x, hook.y, 0))
    g.lathe([(0.46 * R, zc - H / 2 + 0.06), (0.5 * R, zc - H / 2 - 0.12), (0.3 * R, zc - H / 2 - 0.3), (0.0, zc - H / 2 - 0.3)], 12,
            T(hook.x, hook.y, 0))
    pc.m("Banner").lathe([(0.0, 0.0), (0.12 * R, -0.08), (0.09 * R, -0.9 * R), (0.0, -0.95 * R)], 6,
                         T(hook.x, hook.y, zc - H / 2 - 0.3))
    LANTERNS.append((hook.x, hook.y, zc))


def rail(pc, pts, h=3.4, role="Rails", post_every=3.3, gaps=()):
    """Lattice rail along a polyline of deck-top points: posts with caps, top / mid / bottom rails, balusters between.
    gaps = [(a, b)] fractions of the whole length left open."""
    m = pc.m(role)
    pts = [Vector(p) for p in pts]
    L = [0.0]
    for i in range(1, len(pts)):
        L.append(L[-1] + (pts[i] - pts[i - 1]).length)
    tot = L[-1]

    def at(s):
        for i in range(1, len(pts)):
            if s <= L[i] + 1e-6:
                f = (s - L[i - 1]) / max(L[i] - L[i - 1], 1e-6)
                return pts[i - 1].lerp(pts[i], f)
        return pts[-1]

    n = max(int(math.ceil(tot / post_every)), 1)
    marks = [tot * k / n for k in range(n + 1)]
    for k in range(n + 1):
        s = marks[k]
        if any(a * tot + 0.3 < s < b * tot - 0.3 for a, b in gaps):
            continue
        p = at(s)
        m.box((p.x, p.y, p.z + (h + 0.3) / 2), (0.55, 0.55, h + 0.3), bevel=0.05)
        m.lathe([(0.34, p.z + h + 0.3), (0.3, p.z + h + 0.5), (0.0, p.z + h + 0.75)], 8, T(p.x, p.y, 0))
    for k in range(n):
        s0, s1 = marks[k], marks[k + 1]
        if any(a * tot - 0.3 < (s0 + s1) / 2 < b * tot + 0.3 for a, b in gaps):
            continue
        a, b = at(s0), at(s1)
        for z, w, hh in ((h, 0.42, 0.36), (h * 0.55, 0.28, 0.26), (0.35, 0.3, 0.3)):
            beam(m, a + Vector((0, 0, z)), b + Vector((0, 0, z)), w, hh, bevel=0.04)
        nb = max(int((b - a).length / 0.95), 1)
        for j in range(1, nb):
            q = a.lerp(b, j / nb)
            hi = h * 0.55 if j % 2 else h
            m.box((q.x, q.y, q.z + (0.35 + hi) / 2), (0.2, 0.2, hi - 0.35))


def plank_deck(pc, a, b, width, rng, thick=0.5, gap=0.14, run=1.2):
    """Planks laid across a walkway centre line from a to b (deck top on the line)."""
    a, b = Vector(a), Vector(b)
    t, side, nrm = axes(b - a)
    Lt = (b - a).length
    n = max(int(Lt / (run + gap)), 1)
    pk = pc.m("Planks")
    for i in range(n):
        c = a + (b - a) * ((i + 0.5) / n) - nrm * (thick / 2) + nrm * rng.uniform(-0.04, 0.04)
        M = frame_M(c, t, side, nrm) @ Matrix.Rotation(rng.uniform(-0.02, 0.02), 4, "Z")
        pk.box((0, 0, 0), (Lt / n - gap, width + rng.uniform(-0.2, 0.2), thick), M, bevel=0.06)


def gate(pc, w, h, depth=3.0):
    """Gothic pylon pair carrying a pointed arch over a walk that runs along local x (stair top, rope bridge ends): crocketed
    pier caps with gilt finials and a quatrefoil in the spandrel. Built at the origin, floor z = 0; returns the cornice height."""
    st, tr = pc.m("Gothic"), pc.m("Trim")
    pw = 2.8
    top = h + w * 0.95
    M = Matrix.Rotation(math.pi / 2, 4, "Z")  # the wall spans y, so the walk passes through along x
    st.prism([(-w / 2 - pw, 0.0), (w / 2 + pw, 0.0), (w / 2 + pw, top), (-w / 2 - pw, top)], [lancet(0.0, 0.0, w, h, 1.0, 10)],
             depth, M @ xz_plane(0, depth))
    for s in (-1, 1):
        arch_ring(tr, 0.0, w, h, 1.0, 0.8, 0.8, M @ T(0, s * (depth / 2 + 0.3), 0))
    tr.prism(foil(0.0, h + w * 0.5, w * 0.22, 4, 32), [foil(0.0, h + w * 0.5, w * 0.13, 4, 32)], depth + 0.4, M @ xz_plane(0, depth + 0.4))
    tr.box((0.0, 0.0, top + 0.3), (depth + 1.0, w + 2 * pw + 1.0, 0.8), bevel=0.1)
    for u in (-w / 2 - pw / 2, w / 2 + pw / 2):
        st.box((0.0, u, top + 2.6), (depth + 0.8, pw + 0.6, 4.4), bevel=0.15)
        st.lathe([(1.5, top + 4.8), (1.2, top + 5.4), (0.0, top + 9.9)], 4, T(0.0, u, 0), phase=math.pi / 4)
        for k in range(3):
            zz = top + 6.0 + 1.2 * k
            rr = 1.2 * (1 - (zz - top - 5.4) / 4.5)
            for q in range(4):
                a = q * math.pi / 2 + math.pi / 4
                tr.box(((rr + 0.25) * math.cos(a), u + (rr + 0.25) * math.sin(a), zz), (0.45, 0.45, 0.45), bevel=0.04)
        pc.m("Gilt").lathe([(0.25, top + 9.8), (0.45, top + 10.4), (0.0, top + 11.6)], 8, T(0.0, u, 0))
    return top


# ============================================================================================ pagoda tower
def tower_base(pc, rng):
    st, tr = pc.m("Gothic"), pc.m("Trim")
    hw, hd, th = TW / 2, TD / 2, 3.0
    for face, Lf in (("y+", TW), ("x+", TD), ("x-", TD), ("y-", TW)):
        h = Lf / 2
        holes, frames = [], []
        if face == "y+":  # the chasm front: two tall lancets, a rose between their heads
            for u in (-8.0, 8.0):
                holes.append(lancet(u, 12.0, 6.0, 36.0, 1.15, 10))
                frames.append((u, 6.0, 36.0, 1.15, 12.0))
            holes.append(foil(0.0, 44.0, 4.2, 6, 60, 0.0))
        elif face == "x+":  # the walkway flank: the portal onto the ledge and a lancet over it
            holes.append(lancet(0.0, 1.0, 7.0, 11.0, 1.0, 10))
            holes.append(lancet(0.0, 24.0, 5.0, 40.0, 1.15, 8))
            frames += [(0.0, 7.0, 11.0, 1.0, 1.0), (0.0, 5.0, 40.0, 1.15, 24.0)]
        elif face == "x-":
            holes.append(lancet(0.0, 20.0, 5.0, 40.0, 1.15, 8))
            frames.append((0.0, 5.0, 40.0, 1.15, 20.0))
        sgn = 1 if face[1] == "+" else -1
        if face[0] == "y":
            M = T(TX, TY + sgn * (hd - th / 2), 0)
            ow = [(-h, TF), (h, TF), (h, TB), (-h, TB)]
            Mo = M @ T(0, sgn * (th / 2 + 0.5), 0)
        else:  # the rotation turns local +y into world -x, so the outward offset flips
            M = T(TX + sgn * (hw - th / 2), TY, 0) @ Matrix.Rotation(math.pi / 2, 4, "Z")
            ow = [(-h + th, TF), (h - th, TF), (h - th, TB), (-h + th, TB)]
            Mo = M @ T(0, -sgn * (th / 2 + 0.5), 0)
        st.prism(ow, holes, th, M @ xz_plane(0, th))
        for u, w, zs, k, z0 in frames:
            arch_ring(tr, u, w, zs, k, 1.1, 1.0, Mo)
            if w < 7.0:
                tracery(tr, u, z0, w, zs, Mo)
        if face == "y+":
            tr.prism(foil(0.0, 44.0, 5.6, 6, 60, 0.0), [foil(0.0, 44.0, 4.2, 6, 60, 0.0)], 1.0, Mo @ xz_plane(0, 1.0))
            tr.prism(foil(0.0, 44.0, 2.0, 4, 40), [], 0.5, Mo @ xz_plane(0, 0.5))
    # floors inside (dark through the lancets), plinth, string courses, a corbelled cornice
    st.box((TX, TY, 1.0), (TW - 2 * th, TD - 2 * th, 2.0))
    st.box((TX, TY, TB - 1.5), (TW, TD, 3.0), bevel=0.1)
    st.box((TX, TY, TF + 4.0), (TW + 3.0, TD + 3.0, 8.0), bevel=0.25)
    for z, g, hh in ((12.0, 1.6, 1.2), (30.0, 1.4, 1.0), (TB - 3.6, 2.4, 1.2)):
        tr.box((TX, TY, z), (TW + g, TD + g, hh), bevel=0.1)
    for k in range(int(TW / 2.4)):
        u = -hw + 1.2 + 2.4 * k
        tr.box((TX + u, TY + hd + 0.9, TB - 5.0), (1.0, 1.4, 2.0), bevel=0.06)
    for k in range(int(TD / 2.4)):
        u = -hd + 1.2 + 2.4 * k
        for sx in (-1, 1):
            tr.box((TX + sx * (hw + 0.9), TY + u, TB - 5.0), (1.4, 1.0, 2.0), bevel=0.06)
    # stepped buttresses on the two front corners, each with a crocketed pinnacle and gilt finial
    for bx, by in ((TX - hw - 1.0, TY + hd + 1.0), (TX + hw + 1.0, TY + hd + 1.0)):
        for z0, z1, bw in ((TF, 14.0, 7.0), (14.0, 34.0, 5.6), (34.0, TB - 4.0, 4.4)):
            st.box((bx, by, (z0 + z1) / 2), (bw, bw, z1 - z0), bevel=0.2)
            tr.lathe([(bw * 0.72, z1), (bw * 0.5, z1 + 1.3), (0.0, z1 + 1.4)], 4, T(bx, by, 0), phase=math.pi / 4)
        z0 = TB - 4.0
        st.box((bx, by, z0 + 3.0), (3.0, 3.0, 6.0), bevel=0.1)
        st.lathe([(2.0, z0 + 6.0), (1.6, z0 + 6.8), (0.2, z0 + 15.0), (0.0, z0 + 15.2)], 4, T(bx, by, 0), phase=math.pi / 4)
        for k in range(4):
            zz = z0 + 7.5 + 1.7 * k
            rr = 1.6 * (1 - (zz - z0 - 6.8) / 8.4)
            for q in range(4):
                a = q * math.pi / 2
                tr.box((bx + (rr + 0.3) * math.cos(a), by + (rr + 0.3) * math.sin(a), zz), (0.5, 0.5, 0.5), bevel=0.04)
        pc.m("Gilt").lathe([(0.3, z0 + 15.0), (0.55, z0 + 15.8), (0.0, z0 + 17.4)], 8, T(bx, by, 0))
    # gallery: a plank deck round the base top on brackets, railed except where the walkway and the rope bridge arrive
    x0, x1, y0, y1 = TX - hw - GAL, TX + hw + GAL, TY - hd, TY + hd + GAL
    pk = pc.m("Planks")
    for k in range(int((x1 - x0) / 1.34)):
        x = x0 + 0.67 + 1.34 * k
        pk.box((x, (y0 + y1) / 2, TB - 0.25), (1.2, y1 - y0, 0.5), bevel=0.05)
    br = pc.m("Braces")
    for x in [x0 + 1.0 + (x1 - x0 - 2.0) * k / 7 for k in range(8)]:
        beam(br, (x, TY + hd, TB - 9.0), (x, y1 - 0.4, TB - 0.6), 0.9, 0.9)
    for y in (y0 + 3.0, TY, y1 - 3.0):
        for sx, xe in ((-1, x0), (1, x1)):
            beam(br, (TX + sx * hw, y, TB - 9.0), (xe - sx * 0.4, y, TB - 0.6), 0.9, 0.9)
    beam(br, (x0, y1 - 0.4, TB - 1.0), (x1, y1 - 0.4, TB - 1.0), 0.9, 1.2)
    fx0, fx1 = (BRIDGE_A.x - 3.2 - x0) / (x1 - x0), (BRIDGE_A.x + 3.2 - x0) / (x1 - x0)
    rail(pc, [(x0, y0 + 0.4, TB), (x0, y1 - 0.4, TB)])
    rail(pc, [(x0, y1 - 0.4, TB), (x1, y1 - 0.4, TB)], gaps=((fx0, fx1),))
    rail(pc, [(x1, y1 - 0.4, TB), (x1, y0 + 0.4, TB)],
         gaps=(((y1 - 0.4 - WALK_Y[1]) / (y1 - y0 - 0.8), (y1 - 0.4 - WALK_Y[0]) / (y1 - y0 - 0.8)),))


def pagoda(pc, rng):
    """Five lacquer tiers on the base: columned drums with lattice screens and rails, flared pyramid roofs, corner bells, a finial.
    Returns the finial's tip height."""
    lq, gilt = pc.m("Vermilion"), pc.m("Gilt")
    z = TB
    for ti, (dw, dh, rw, rh) in enumerate(TIERS):
        hd = dw / 2
        lq.box((TX, TY, z + 0.5), (dw + 1.6, dw + 1.6, 1.0), bevel=0.1)
        n = 5 if ti == 0 else 4
        for i in range(n + 1):
            u = -hd + dw * i / n
            for px, py in ((u, -hd), (u, hd), (-hd, u), (hd, u)):
                lq.lathe([(0.6, z + 1.0), (0.52, z + dh - 1.2), (0.7, z + dh - 0.6)], 8, T(TX + px, TY + py, 0))
        for face in range(4):
            M = T(TX, TY, 0) @ Matrix.Rotation(face * math.pi / 2, 4, "Z") @ T(0, hd - 0.4, 0)
            holes = []
            for i in range(n):
                xa, xb = -hd + dw * i / n + 0.8, -hd + dw * (i + 1) / n - 0.8
                if ti == 0 and face == 0 and i == n // 2:  # a door onto the gallery on the chasm side
                    holes.append([(xa, z + 1.7), (xb, z + 1.7), (xb, z + dh - 3.0), (xa, z + dh - 3.0)])
                    continue
                for j in range(3):
                    for k in range(4):
                        cxh = xa + (xb - xa) * (j + 0.5) / 3
                        cz = z + 2.6 + (dh - 5.0) * (k + 0.5) / 4
                        hw_, hh_ = (xb - xa) / 3 / 2 - 0.22, (dh - 5.0) / 4 / 2 - 0.22
                        holes.append([(cxh - hw_, cz - hh_), (cxh + hw_, cz - hh_), (cxh + hw_, cz + hh_), (cxh - hw_, cz + hh_)])
            lq.prism([(-hd, z + 1.6), (hd, z + 1.6), (hd, z + dh - 1.6), (-hd, z + dh - 1.6)], holes, 0.35, M @ xz_plane(0, 0.35))
            lq.box((0, 0, z + dh - 0.8), (dw + 1.0, 0.9, 1.4), M, bevel=0.08)
            if ti > 0:  # a narrow balcony rail round each upper tier, out of reach
                r = hd + 1.4
                nb = int(dw / 1.6) + 2
                lq.box((0, 1.4, z + 0.2), (dw + 2.8, 1.8, 0.4), M, bevel=0.04)
                lq.box((0, 2.0, z + 2.4), (dw + 2.8, 0.3, 0.3), M, bevel=0.03)
                for i in range(nb):
                    lq.box((-r + 2 * r * i / (nb - 1), 2.0, z + 1.3), (0.25, 0.25, 2.0), M)
        sub = Piece()
        roofs.hall(sub, rw, rw, rh, 1.0, 2.0, 1.6, (0.5, 1.0), top="Roof", under="Timber", ridge_scale=0.9, finial=None, nu=30,
                   nt=(8, 8))
        for role, mesh in sub.meshes.items():
            pc.m(role).merge(mesh.bm, T(TX, TY, z + dh))
        for px in (-1, 1):
            for py in (-1, 1):
                bell(pc, (TX + px * (rw / 2 + 0.4), TY + py * (rw / 2 + 0.4), z + dh + 0.9), 0.75 - 0.07 * ti, rng, chain_len=0.8,
                     bands=False)
        if ti < len(TIERS) - 1:
            t_edge = 1.0 - (TIERS[ti + 1][0] + 2.0) / 2 / (rw / 2)
            z += dh + rh * (0.3 * t_edge + 0.7 * t_edge * t_edge) - 0.3
        else:
            z += dh + rh * 0.8
    gilt.lathe([(0.0, 0.0), (1.4, 0.0), (1.4, 0.8), (0.8, 1.6), (1.2, 2.9), (0.6, 4.2), (1.0, 5.2), (0.4, 6.8), (0.9, 7.6),
                (0.35, 8.6), (0.15, 13.5), (0.0, 14.0)], 12, T(TX, TY, z - 0.8))
    for k in range(6):  # rings on the finial's mast
        zz = z + 5.4 + 1.0 * k
        gilt.lathe([(0.5 - 0.04 * k, zz), (0.72 - 0.05 * k, zz + 0.2), (0.5 - 0.04 * k, zz + 0.4)], 10, T(TX, TY, 0), caps=(False, False))
    return z + 13.2


# ============================================================================================ cliff hall
def hall(pc, W, rng):
    st, tr, lq, br = pc.m("Gothic"), pc.m("Trim"), pc.m("Vermilion"), pc.m("Braces")
    cx = (HX0 + HX1) / 2
    back = min(W.face(x, HZ - 0.5) for x in (HX0, cx, HX1)) - 1.5
    # floor: planks over joists, running on south as the stair landing
    pk = pc.m("Planks")
    for k in range(int((LANDX - HX0) / 1.34)):
        x = HX0 + 0.67 + 1.34 * k
        yb = back if x <= HX1 + 0.5 else W.face(x, HZ - 0.5) - 1.0
        pk.box((x, (yb + HYC) / 2, HZ - 0.25), (1.2, HYC - yb, 0.5), bevel=0.05)
    for y in [back + 1.0 + (HYC - back - 2.0) * k / 8 for k in range(9)]:
        beam(br, (HX0, y, HZ - 1.1), (LANDX, y, HZ - 1.1), 0.8, 1.2)
    for y in (HYF, HYC - 0.6):
        beam(br, (HX0 - 0.5, y, HZ - 2.0), (LANDX + 0.5, y, HZ - 2.0), 1.4, 2.0)
    # trestle: stilts to the ledge on stone footings, tie beams, X bracing, knee braces, and struts from the cliff
    xs = [10.0, 21.0, 33.0, 45.0, 56.0, 66.0]
    for x in xs:
        for y in (2.0, 16.0):
            g = W.ground(x, y)
            st.box((x, y, g + 0.5), (4.2, 4.2, 4.0), bevel=0.25)
            beam(br, (x, y, g + 2.4), (x, y, HZ - 2.0), 2.2, 2.2)
            for sx in (-1, 1):
                if (x == xs[0] and sx < 0) or (x == xs[-1] and sx > 0):
                    continue
                beam(br, (x, y, HZ - 9.0), (x + sx * 4.5, y, HZ - 2.4), 0.9, 0.9)
        beam(br, (x, 2.0, HZ - 9.0), (x, 2.0 - 4.5, HZ - 2.4), 0.9, 0.9)
        beam(br, (x, 16.0, HZ - 9.0), (x, 20.0, HZ - 2.2), 0.9, 0.9)
        zc = 28.0
        yf = W.face(x, zc) + 0.3
        beam(br, (x, yf, zc), (x, 15.0, HZ - 2.4), 1.4, 1.4)
        pc.m("Iron").box((x, yf + 0.2, zc), (2.0, 0.4, 2.0), bevel=0.1)
        beam(br, (x, 2.0, 30.0), (x, 16.0, 30.0), 1.0, 1.2)
    for y in (2.0, 16.0):
        for z in (30.0, HZ - 14.0):
            beam(br, (xs[0], y, z), (xs[-1], y, z), 1.0, 1.2)
        for a, b in zip(xs, xs[1:]):
            for z0, z1 in ((max(W.ground(a, y), W.ground(b, y)) + 4.0, 30.0), (30.0, HZ - 14.0)):
                beam(br, (a, y, z0), (b, y, z1), 0.7, 0.7)
                beam(br, (b, y, z0), (a, y, z1), 0.7, 0.7)
    # storey 1: gothic stone back and flanks (a pointed window in each flank), lacquer colonnade and transoms to the balcony
    Z1 = HZ + 15.0
    st.box((cx, back + 1.0, (HZ + Z1 + 4.0) / 2), (HX1 - HX0, 2.6, Z1 + 4.0 - HZ), bevel=0.1)
    for sx, x in ((-1, HX0), (1, HX1)):
        M = T(x, (back + HYF) / 2, 0) @ Matrix.Rotation(math.pi / 2, 4, "Z")
        L = HYF - back
        st.prism([(-L / 2, HZ), (L / 2, HZ), (L / 2, Z1), (-L / 2, Z1)], [lancet(0.0, HZ + 3.0, 4.6, HZ + 10.5, 1.15, 8)], 2.4,
                 M @ xz_plane(0, 2.4))
        Mo = M @ T(0, -sx * 1.6, 0)
        arch_ring(tr, 0.0, 4.6, HZ + 10.5, 1.15, 0.9, 0.8, Mo)
        tracery(tr, 0.0, HZ + 3.0, 4.6, HZ + 10.5, Mo)
        for y in (back + 1.2, HYF - 0.4):  # quoins
            tr.box((x + sx * 0.3, y, (HZ + Z1) / 2), (3.0, 1.6, Z1 - HZ), bevel=0.15)
    cols = [HX0 + 1.0 + (HX1 - HX0 - 2.0) * k / 6 for k in range(7)]
    for x in cols:
        tr.box((x, HYF, HZ + 0.6), (1.9, 1.9, 1.2), bevel=0.12)
        lq.lathe([(0.75, HZ + 1.2), (0.66, Z1 - 1.0), (0.85, Z1 - 0.5)], 10, T(x, HYF, 0))
    for a, b in zip(cols, cols[1:]):  # lattice transoms under the eave beam, carved brackets at each column head
        w = b - a - 1.6
        holes = []
        for j in range(5):
            for k in range(2):
                cxh = (a + b) / 2 - w / 2 + w * (j + 0.5) / 5
                cz = Z1 - 3.6 + 1.1 * (k + 0.5)
                holes.append([(cxh - w / 10 + 0.18, cz - 0.38), (cxh + w / 10 - 0.18, cz - 0.38), (cxh + w / 10 - 0.18, cz + 0.38),
                              (cxh - w / 10 + 0.18, cz + 0.38)])
        lq.prism([((a + b) / 2 - w / 2, Z1 - 3.6), ((a + b) / 2 + w / 2, Z1 - 3.6), ((a + b) / 2 + w / 2, Z1 - 1.4),
                  ((a + b) / 2 - w / 2, Z1 - 1.4)], holes, 0.3, T(0, HYF, 0) @ xz_plane(0, 0.3))
    lq.box((cx, HYF, Z1 - 0.6), (HX1 - HX0 + 1.0, 1.0, 1.4), bevel=0.08)
    for x in cols:
        for sx in (-1, 1):
            beam(lq, (x, HYF, Z1 - 4.2), (x + sx * 2.6, HYF, Z1 - 1.3), 0.5, 0.6)
    # balcony rail along the front and the north end (opening onto the walkway)
    ln = HYC - 0.4 - (back + 0.5)
    rail(pc, [(HX0 - 0.2, back + 0.5, HZ), (HX0 - 0.2, HYC - 0.4, HZ)],
         gaps=(((WALK_Y[0] - back - 0.5) / ln, (WALK_Y[1] - back - 0.5) / ln),))
    rail(pc, [(HX0 - 0.2, HYC - 0.4, HZ), (LANDX, HYC - 0.4, HZ)])
    # skirt roof over storey 1 (front eave over the balcony), storey 2 set back, top hip-and-gable roof with rosettes
    yr = (back + HYC) / 2
    sub = Piece()
    roofs.hall(sub, HX1 - HX0 + 12.0, HYC - back + 6.0, 7.0, 0.55, 2.2, 1.6, (0.5, 1.1), top="Roof", under="Timber", ridge_scale=1.0,
               finial=None, nu=34, nt=(8, 7))
    for role, mesh in sub.meshes.items():
        pc.m(role).merge(mesh.bm, T(cx, yr, Z1))
    s0, s1, y20, y21 = HX0 + 7.0, HX1 - 7.0, back + 2.0, HYF - 4.0
    Z2 = Z1 + 4.5
    Z3 = Z2 + 11.0
    lq.box((cx, (y20 + y21) / 2, Z2 - 0.5), (s1 - s0 + 1.6, y21 - y20 + 1.6, 1.0), bevel=0.08)
    st.box((cx, y20, (Z2 + Z3) / 2), (s1 - s0, 2.0, Z3 - Z2), bevel=0.1)
    for sx, x in ((-1, s0), (1, s1)):
        M = T(x, (y20 + y21) / 2, 0) @ Matrix.Rotation(math.pi / 2, 4, "Z")
        L = y21 - y20
        st.prism([(-L / 2, Z2), (L / 2, Z2), (L / 2, Z3), (-L / 2, Z3)], [lancet(0.0, Z2 + 2.0, 3.2, Z2 + 7.0, 1.15, 8)], 1.8,
                 M @ xz_plane(0, 1.8))
        arch_ring(tr, 0.0, 3.2, Z2 + 7.0, 1.15, 0.7, 0.6, M @ T(0, -sx * 1.2, 0))
    cols2 = [s0 + 1.0 + (s1 - s0 - 2.0) * k / 5 for k in range(6)]
    for x in cols2:
        lq.lathe([(0.6, Z2), (0.54, Z3 - 0.8), (0.7, Z3 - 0.4)], 8, T(x, y21, 0))
    holes = []
    for a, b in zip(cols2, cols2[1:]):
        xa, xb = a + 0.7, b - 0.7
        for j in range(3):
            for k in range(4):
                cxh = xa + (xb - xa) * (j + 0.5) / 3
                cz = Z2 + 1.4 + (Z3 - Z2 - 3.4) * (k + 0.5) / 4
                hw_, hh_ = (xb - xa) / 6 - 0.2, (Z3 - Z2 - 3.4) / 8 - 0.2
                holes.append([(cxh - hw_, cz - hh_), (cxh + hw_, cz - hh_), (cxh + hw_, cz + hh_), (cxh - hw_, cz + hh_)])
    lq.prism([(s0, Z2 + 1.0), (s1, Z2 + 1.0), (s1, Z3 - 1.4), (s0, Z3 - 1.4)], holes, 0.35, T(0, y21, 0) @ xz_plane(0, 0.35))
    lq.box((cx, y21, Z3 - 0.6), (s1 - s0 + 1.0, 0.9, 1.3), bevel=0.08)
    sub = Piece()
    roofs.hall(sub, s1 - s0 + 14.0, y21 - y20 + 14.0, 10.0, 0.6, 2.6, 1.8, (0.55, 1.2), top="Roof", under="Timber", ridge_scale=1.3,
               finial="Gilt", nu=34, nt=(9, 7))
    for role, mesh in sub.meshes.items():
        pc.m(role).merge(mesh.bm, T(cx, (y20 + y21) / 2, Z3))
    # bell eave: a carved beam under the skirt's front eave with six bells of mixed sizes
    beam(lq, (HX0 + 1.0, HYC - 1.2, Z1 - 0.9), (HX1 - 1.0, HYC - 1.2, Z1 - 0.9), 0.8, 1.0)
    for x, R, ch in ((14.0, 0.9, 1.6), (20.5, 1.25, 1.0), (27.0, 0.8, 2.4), (39.0, 1.1, 1.4), (45.5, 0.85, 2.2), (52.0, 1.3, 0.9)):
        bell(pc, (x, HYC - 1.2, Z1 - 1.4), R, rng, chain_len=ch, bosses=6 if R > 1.0 else 0)
    for x in (9.5, 33.0, 56.5):  # paper lanterns between the bells
        lantern(pc, (x, HYC - 1.2, Z1 - 1.4), chain=1.2)
    # banners off the balcony rail
    for x, ln_ in ((19.0, 24.0), (47.0, 20.0)):
        BR.banner(pc, Vector((x, HYC + 0.4, HZ + 2.6)), 6.0, ln_, Vector((0, 1, 0)), rng, sway=rng.uniform(-0.3, 0.3))
    return back


def bell_cluster(pc, rng):
    """BellCluster at the hall's north end: a bracketed beam out beside the walkway, hung with one great bell and three small ones
    under a little tiled hood (clear of the walk, so nobody ducks under it)."""
    lq, br = pc.m("Vermilion"), pc.m("Braces")
    z = HZ + 14.0
    y = WALK_Y[1] + 2.6
    beam(lq, (HX0 + 1.0, y, z), (HX0 - 13.0, y, z), 1.2, 1.5)
    beam(br, (HX0 + 1.0, y, z - 6.5), (HX0 - 4.0, y, z - 0.8), 0.9, 0.9)
    sub = Piece()
    roofs.hall(sub, 9.0, 7.0, 2.6, 0.5, 0.8, 0.8, (0.4, 0.8), top="Roof", under="Timber", ridge_scale=0.6, finial=None, nu=16,
               nt=(5, 4))
    for role, mesh in sub.meshes.items():
        pc.m(role).merge(mesh.bm, T(HX0 - 9.0, y, z + 0.9))
    bell(pc, (HX0 - 9.0, y, z - 0.8), 2.0, rng, chain_len=0.6, bosses=8)
    for dx, R, ch in ((-4.0, 0.7, 2.0), (-12.6, 0.8, 1.2), (-1.0, 0.6, 2.8)):
        bell(pc, (HX0 + dx, y, z - 0.8), R, rng, chain_len=ch)


# ============================================================================================ walkway, stair
def walkway(pc, W, rng):
    """Hall north end -> tower gallery's south edge on stilts, falling 6 studs."""
    br = pc.m("Braces")
    xa, xb = HX0, TX + TW / 2 + GAL
    ym, wd = (WALK_Y[0] + WALK_Y[1]) / 2, WALK_Y[1] - WALK_Y[0]
    plank_deck(pc, (xa, ym, HZ), (xb, ym, TB), wd, rng)
    for y in WALK_Y:
        beam(br, (xa, y, HZ - 0.9), (xb, y, TB - 0.9), 0.8, 1.2)
    rail(pc, [(xa, WALK_Y[0] + 0.3, HZ), (xb, WALK_Y[0] + 0.3, TB)])
    rail(pc, [(xa, WALK_Y[1] - 0.3, HZ), (xb, WALK_Y[1] - 0.3, TB)])
    n = 4
    for k in range(1, n):
        x = xa + (xb - xa) * k / n
        zt = HZ + (TB - HZ) * k / n
        beam(br, (x, WALK_Y[0] - 0.2, zt - 1.6), (x, WALK_Y[1] + 0.2, zt - 1.6), 1.0, 1.2)
        for y in WALK_Y:
            g = W.ground(x, y)
            pc.m("Gothic").box((x, y, g + 0.5), (3.4, 3.4, 3.0), bevel=0.2)
            beam(br, (x, y, g + 2.0), (x, y, zt - 1.6), 1.8, 1.8)
            beam(br, (x, y, zt - 8.0), (x + 3.5, y, zt - 1.8), 0.8, 0.8)
            beam(br, (x, y, zt - 8.0), (x - 3.5, y, zt - 1.8), 0.8, 0.8)
        beam(br, (x, WALK_Y[0], 26.0), (x, WALK_Y[1], zt - 9.0), 0.7, 0.7)
        beam(br, (x, WALK_Y[1], 26.0), (x, WALK_Y[0], zt - 9.0), 0.7, 0.7)
        yf = W.face(x, 24.0) + 0.3
        beam(br, (x, yf, 24.0), (x, WALK_Y[0], zt - 2.0), 1.2, 1.2)
        pc.m("Iron").box((x, yf + 0.2, 24.0), (1.8, 0.4, 1.8), bevel=0.1)


def stair(pc, W, rng):
    """Rim gate -> hall landing: treads cantilevered off the cliff on joists and diagonal braces, an outer rail, a landing half way.
    Returns the top height, the treads [(x, top z, run, is_landing)] and each tread's inner edge y."""
    br = pc.m("Braces")
    edge = W.face(STAIR_TOP_X, W.rim(STAIR_TOP_X) - 4.0)
    ztop = W.ground(STAIR_TOP_X + 6.0, edge - 6.0)
    drop = ztop - HZ
    n = int(round(drop / 0.78))
    rise, step = drop / n, (STAIR_TOP_X - LANDX - MID_LAND) / n
    treads = []
    x, z = STAIR_TOP_X, ztop
    for i in range(n):
        if i == n // 2:  # the landing half way: one flat run
            treads.append((x - MID_LAND / 2, z, MID_LAND, True))
            x -= MID_LAND
        z -= rise
        treads.append((x - step / 2, z, step, False))
        x -= step
    # inner edge: where the cliff stands at the tread's level, smoothed so the flight runs straight
    raw = [W.face(tx, tz - 0.5) for tx, tz, _, _ in treads]
    yin = []
    for i in range(len(raw)):
        win = raw[max(i - 4, 0):i + 5]
        yin.append(sum(win) / len(win) + 0.4)
    pk = pc.m("Planks")
    outer = []
    for (tx, tz, ln, _), y0 in zip(treads, yin):
        pk.box((tx, y0 + STAIR_W / 2, tz - 0.25), (ln - 0.08, STAIR_W, 0.5), bevel=0.05)
        pk.box((tx, y0 + STAIR_W / 2, tz - 0.9), (ln * 0.9, STAIR_W - 0.6, 0.8))
        outer.append(Vector((tx, y0 + STAIR_W - 0.3, tz)))
    pk.box((STAIR_TOP_X + 4.0, yin[0] + STAIR_W / 2, ztop - 0.25), (8.0, STAIR_W, 0.5), bevel=0.05)  # top landing under the gate
    for off in (0.2, STAIR_W - 0.1):  # stringers along both edges
        pts = [Vector((tx, y0 + off, tz - 1.0)) for (tx, tz, _, _), y0 in zip(treads, yin)]
        br.sweep([(-0.4, -0.8), (0.4, -0.8), (0.4, 0.5), (-0.4, 0.5)], pts)
    rail(pc, [Vector((STAIR_TOP_X + 1.0, outer[0].y, ztop))] + outer + [Vector((LANDX, outer[-1].y, HZ))])
    rail(pc, [(LANDX, HYC - 0.4, HZ), (LANDX, outer[-1].y + 0.6, HZ)])  # the landing's open south end beside the stair
    for i in range(0, len(treads), 11):  # joists and diagonal braces into the cliff
        tx, tz, _, _ = treads[i]
        y0 = yin[i]
        beam(br, (tx, y0 - 1.6, tz - 1.6), (tx, y0 + STAIR_W + 0.6, tz - 1.6), 1.0, 1.2)
        zl = tz - 13.0
        yf = W.face(tx, zl) + 0.2
        beam(br, (tx, yf, zl), (tx, y0 + STAIR_W, tz - 1.9), 1.1, 1.1)
        pc.m("Iron").box((tx, yf + 0.2, zl), (1.6, 0.4, 1.6), bevel=0.1)
    return ztop, treads, yin


# ============================================================================================ rope bridge and the spire pavilion
def rope_bridge(pc, rng):
    sx, sy = SPIRE
    a = BRIDGE_A.copy()
    d = Vector((sx - a.x, sy - a.y, 0)).normalized()
    b = Vector((sx, sy, SPIRE_TOP)) - d * (PLAT_R - 0.8)
    t, side, nrm = axes(b - a)
    sag, n, wd = 7.0, 60, 5.0
    deck = [a.lerp(b, i / n) - Vector((0, 0, sag * 4 * (i / n) * (1 - i / n))) for i in range(n + 1)]
    pk = pc.m("Planks")
    lost = {23, 24, 41}  # three planks gone; the foot ropes still carry
    for i in range(n):
        if i in lost:
            continue
        p, q = deck[i], deck[i + 1]
        tt = (q - p).normalized()
        sd = tt.cross(UP).normalized()
        nn = sd.cross(tt).normalized()
        M = frame_M((p + q) / 2 - nn * 0.22, tt, sd, nn) @ Matrix.Rotation(rng.uniform(-0.05, 0.05), 4, "Z") \
            @ Matrix.Rotation(rng.uniform(-0.03, 0.03), 4, "X")
        pk.box((0, 0, 0), ((q - p).length * 0.82, wd + rng.uniform(-0.5, 0.3), 0.42), M, bevel=0.06)

    def hand(i, s):
        return a.lerp(b, i / n) + side * s * (wd / 2 + 0.2) + Vector((0, 0, 4.0 - 5.0 * 4 * (i / n) * (1 - i / n)))

    for s in (-1, 1):
        foot = [p + side * s * (wd / 2 + 0.1) - Vector((0, 0, 0.35)) for p in deck]
        hr = [hand(i, s) for i in range(n + 1)]
        rope(pc, foot, 0.32)
        rope(pc, hr, 0.34)
        for i in range(2, n - 1, 2):  # hangers, a few snapped
            if rng.random() < 0.08:
                rope(pc, [hr[i], hr[i] - Vector((0, 0, rng.uniform(0.8, 1.8)))], 0.12, up=Vector((1, 0, 0)))
                continue
            rope(pc, [hr[i], foot[i]], 0.12, up=Vector((1, 0, 0)))
        for e in (a, b):  # lashings round the anchor posts
            p = e + side * s * (wd / 2 + 0.3) + Vector((0, 0, 4.0))
            pc.m("Braces").box((p.x, p.y, p.z - 2.2), (0.9, 0.9, 5.2), bevel=0.08)
            for k in range(3):
                pc.m("Rope").lathe([(0.55, p.z - 0.4 + 0.3 * k), (0.62, p.z - 0.25 + 0.3 * k), (0.55, p.z - 0.1 + 0.3 * k)], 8,
                                   T(p.x, p.y, 0), caps=(False, False))
    # torn banners off the hand rope on the crossing's side, facing it
    for f, ln in ((0.3, 16.0), (0.62, 22.0)):
        i = int(f * n)
        BR.banner(pc, hand(i, 1) - Vector((0, 0, 0.4)), 4.5, ln, side, rng, sway=rng.uniform(-0.4, 0.4))
    return a, b, d


def spire_top(pc, b, rng):
    """Stone plinth on the spire, plank deck, a rail ring, four lacquer columns, a pyramid roof and the great bell."""
    sx, sy = SPIRE
    st, tr, lq = pc.m("Gothic"), pc.m("Trim"), pc.m("Vermilion")
    z = SPIRE_TOP
    ring = [(PLAT_R * math.cos(TAU * k / 12 + 0.26), PLAT_R * math.sin(TAU * k / 12 + 0.26)) for k in range(12)]
    st.prism(ring, (), 11.5, T(sx, sy, z - 12.0))
    for k in range(12):
        a0 = TAU * k / 12 + 0.26 + TAU / 24
        tr.box((0, 0, 0), (1.4, 1.4, 2.0), T(sx + (PLAT_R + 0.2) * math.cos(a0), sy + (PLAT_R + 0.2) * math.sin(a0), z - 2.6)
               @ Matrix.Rotation(a0, 4, "Z"), bevel=0.08)
    tr.lathe([(PLAT_R + 1.0, z - 1.6), (PLAT_R + 1.2, z - 1.0), (PLAT_R + 0.6, z - 0.9)], 12, T(sx, sy, 0), phase=0.26)
    for zz in (z - 8.0,):
        tr.lathe([(PLAT_R + 0.6, zz - 0.5), (PLAT_R + 0.7, zz), (PLAT_R + 0.6, zz + 0.5)], 12, T(sx, sy, 0), phase=0.26,
                 caps=(False, False))
    pk = pc.m("Planks")
    for k in range(-int(PLAT_R / 1.34), int(PLAT_R / 1.34) + 1):
        x = k * 1.34
        half = math.sqrt(max(PLAT_R * PLAT_R * 0.9 - x * x, 1.0))
        pk.box((sx + x, sy, z - 0.25), (1.2, 2 * half, 0.5), bevel=0.05)
    bang = math.atan2(b.y - sy, b.x - sx)
    pts = [(sx + (PLAT_R - 1.2) * math.cos(bang + 0.42 + (TAU - 0.84) * k / 24),
            sy + (PLAT_R - 1.2) * math.sin(bang + 0.42 + (TAU - 0.84) * k / 24), z) for k in range(25)]
    rail(pc, pts, post_every=3.0)
    for px in (-5.0, 5.0):
        for py in (-5.0, 5.0):
            tr.box((sx + px, sy + py, z + 0.5), (1.8, 1.8, 1.0), bevel=0.1)
            lq.lathe([(0.65, z + 1.0), (0.58, z + 10.0), (0.8, z + 10.6)], 10, T(sx + px, sy + py, 0))
    for face in range(4):
        M = T(sx, sy, 0) @ Matrix.Rotation(face * math.pi / 2, 4, "Z") @ T(0, 5.0, 0)
        lq.box((0, 0, z + 10.4), (11.4, 0.9, 1.2), M, bevel=0.06)
        for s in (-1, 1):
            lq.box((s * 3.6, 0, z + 9.2), (2.4, 0.5, 1.4), M, bevel=0.04)
    beam(lq, (sx - 5.0, sy, z + 10.4), (sx + 5.0, sy, z + 10.4), 1.0, 1.2)
    sub = Piece()
    roofs.hall(sub, 19.0, 19.0, 6.5, 1.0, 2.0, 1.4, (0.5, 1.0), top="Roof", under="Timber", ridge_scale=0.9, finial=None, nu=24,
               nt=(7, 7))
    for role, mesh in sub.meshes.items():
        pc.m(role).merge(mesh.bm, T(sx, sy, z + 11.0))
    pc.m("Gilt").lathe([(0.0, 0.0), (1.0, 0.0), (0.6, 1.2), (0.9, 2.2), (0.3, 3.6), (0.1, 6.0), (0.0, 6.3)], 10,
                       T(sx, sy, z + 11.0 + 6.5 * 0.94 - 0.6))
    bell(pc, (sx, sy, z + 9.8), 2.2, rng, chain_len=0.5, bosses=8)
    for face in range(4):
        a = face * math.pi / 2 + math.pi / 2
        lantern(pc, (sx + 5.0 * math.cos(a), sy + 5.0 * math.sin(a), z + 9.8), chain=0.8, R=0.8)
    for px in (-1, 1):
        for py in (-1, 1):
            bell(pc, (sx + px * 10.0, sy + py * 10.0, z + 11.6), 0.7, rng, chain_len=0.8, bands=False)


# ============================================================================================ waterfall
def waterfall(pc, W, rng):
    """A spring leaves a gothic grotto in the cliff, runs over the upper ledge and falls in two tiers to the chasm floor. The ribbon is
    a falling particle's path (sliding on the ground, falling free over each lip) swept into a rippled sheet."""
    x, z0 = WFX, 24.0
    p = Vector((x, W.face(x, z0) - 0.8, z0))
    v = Vector((0, 8.0, 0))
    path = [p.copy()]
    g, dt = 34.0, 0.05
    # Roblox draws the terrain about 2 studs over heightAt (measured in Studio, win-115), so the sheet keeps 3.5 over a ledge and
    # 4.5 off a cliff face, easing out to that from the grotto mouth over the first second.
    SLIDE, FACE = 3.5, 4.5
    steps = 0
    while p.z > -320 and p.y < 140 and len(path) < 4000:
        steps += 1
        ground = W.ground(p.x, p.y) + SLIDE
        if p.z <= ground + 0.01:  # on the ground: slide outward
            v = Vector((0, max(v.y, 8.0), 0))
            p.y += v.y * dt
            nz = W.ground(p.x, p.y) + SLIDE
            if nz < p.z - 0.6:
                v.z = 0.0  # a lip: leave the ground
            else:
                p.z = nz
        else:
            v.z -= g * dt
            p += v * dt
            fy = W.face(p.x, p.z) + min(FACE, 0.6 + 0.2 * steps)
            if p.y < fy:  # never closer to the cliff than FACE
                p.y = fy
            gz = W.ground(p.x, p.y) + SLIDE
            if p.z < gz:
                p.z = gz
                v = Vector((0, v.y * 0.5 + 1.0, 0))
        if (p - path[-1]).length >= 1.6:
            path.append(p.copy())
    wat = pc.m("Water")
    rows_f, rows_b = [], []
    nx, L = 10, 0.0
    for i, c in enumerate(path):
        if i:
            L += (c - path[i - 1]).length
        tt = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        across = Vector((1, 0, 0))
        nrm = across.cross(tt).normalized()
        if nrm.dot(Vector((0, 1, 0.3))) < 0:
            nrm = -nrm
        w = 13.0 + 11.0 * min(L / 300.0, 1.0) + 1.6 * math.sin(L * 0.07)
        thick = 0.5 + 0.7 * min(L / 200.0, 1.0)
        rf, rb = [], []
        for j in range(nx + 1):
            u = -w / 2 + w * j / nx
            rip = 0.35 * math.sin(L * 0.31 + j * 1.3) + 0.25 * math.sin(L * 0.11 - j * 0.7)
            q = c + across * u + nrm * (rip - (abs(u) / (w / 2)) ** 3 * 0.8)
            rf.append(q + nrm * thick / 2)
            rb.append(q - nrm * thick / 2)
        rows_f.append(rf)
        rows_b.append(rb)
    wat.grid(rows_f, expect=Vector((0, 1, 0.3)))
    wat.grid(rows_b, expect=Vector((0, -1, -0.3)))
    wat.grid([[r[0] for r in rows_f], [r[0] for r in rows_b]], expect=Vector((-1, 0, 0)))
    wat.grid([[r[-1] for r in rows_b], [r[-1] for r in rows_f]], expect=Vector((1, 0, 0)))
    for k in range(1, len(path) - 1):  # foam where it lands on the lower ledge and the floor
        a, c, e = path[k - 1], path[k], path[k + 1]
        if (a - c).z > 0.9 and abs((e - c).z) < 0.3:
            for j in range(9):
                o = c + Vector((rng.uniform(-8, 8), rng.uniform(-3, 5), 0.2))
                wat.lathe([(0.0, 0.0), (rng.uniform(1.2, 2.6), 0.2), (rng.uniform(0.6, 1.4), 1.0), (0.0, 1.3)], 8, T(o.x, o.y, o.z))
    # the grotto the spring leaves: a pointed niche frame and a worn sill
    st, tr = pc.m("Gothic"), pc.m("Trim")
    fy = W.face(x, z0 + 6.0) + 0.6
    M = T(x, fy, 0)
    st.prism([(-8.0, z0 - 3.0), (8.0, z0 - 3.0), (8.0, z0 + 16.0), (-8.0, z0 + 16.0)], [lancet(0.0, z0 - 1.0, 10.0, z0 + 7.0, 1.0, 10)],
             2.4, M @ xz_plane(0, 2.4))
    arch_ring(tr, 0.0, 10.0, z0 + 7.0, 1.0, 1.0, 0.9, M @ T(0, 1.5, 0))
    tr.box((x, fy + 1.4, z0 - 1.6), (12.0, 3.0, 1.4), bevel=0.2)
    return path


# ============================================================================================ build
def build(pc, W):
    rng = random.Random(115)
    tower_base(pc, rng)
    top = pagoda(pc, rng)
    back = hall(pc, W, rng)
    bell_cluster(pc, rng)
    walkway(pc, W, rng)
    ztop, treads, yin = stair(pc, W, rng)
    gy = yin[0] + STAIR_W / 2
    gtop = placed(pc, T(STAIR_TOP_X + 2.0, gy, ztop), gate, STAIR_W + 1.0, 8.0)
    lantern(pc, (STAIR_TOP_X + 2.0, gy, ztop + 8.0 + 0.86 * (STAIR_W + 1.0)), chain=2.0)
    for s in (-1, 1):
        BR.banner(pc, Vector((STAIR_TOP_X + 3.9, gy + s * (STAIR_W / 2 + 2.2), ztop + gtop - 1.0)), 2.6, 9.0, Vector((1, 0, 0)), rng)
    a, b, d = rope_bridge(pc, rng)
    ang = math.atan2(d.y, d.x)
    for e in (a, b):  # gothic pylons astride each end of the rope bridge
        placed(pc, T(e.x - d.x * 0.6, e.y - d.y * 0.6, e.z) @ Matrix.Rotation(ang, 4, "Z"), gate, 5.6, 7.0, 2.6)
        lantern(pc, (e.x - d.x * 0.6, e.y - d.y * 0.6, e.z + 7.0 + 0.86 * 5.6), chain=1.4)
    spire_top(pc, b, rng)
    path = waterfall(pc, W, rng)
    log(f"tower top {top:.1f}  hall back {back:.1f}  stair top {ztop:.1f} ({len(treads)} treads)  waterfall {len(path)} pts "
        f"foot {path[-1].z:.0f}  bridge {(b - a).length:.0f}")
    log(f"{len(LANTERNS)} paper lanterns")
    return {"tower_top": top, "stair_top": ztop, "stair_y": yin[0], "bridge": (a, b), "waterfall": path, "lanterns": LANTERNS}


def objects(pc):
    out = {}
    for role in ROLES:
        if role not in pc.meshes:
            continue
        mesh = pc.meshes[role]
        bm = mesh.finish()
        me = bpy.data.meshes.new(mesh.name)
        bm.to_mesh(me)
        bm.free()
        me.shade_smooth()
        me.set_sharp_from_angle(angle=math.radians(38))
        me.validate(clean_customdata=False)
        ob = bpy.data.objects.new(mesh.name, me)
        bpy.context.scene.collection.objects.link(ob)
        out[role] = ob
    return out


# ============================================================================================ review renders (chasm context)
def wall_context(W):
    """The chasm round the monastery from wall.json, and the spire the Seats build, in clay."""
    m = Mesh("Chasm", "Clay", 8.0)
    rows = [[Vector((W.x0 + W.dx * i, W.y0 + W.dy * j, W.h[i][j])) for j in range(W.ny)] for i in range(W.nx)]
    m.grid(rows, expect=Vector((0, 0, 1)), open_surface=True)
    for st in W.seats:
        (x, y, z), (a, b, c) = st["kit"], st["size"]
        if st["mat"] == "Air":
            continue
        if st["shape"] == "Ball":
            r = a / 2
            m.lathe([(max(r * math.sin(math.pi * k / 10), 0.0), z - r * math.cos(math.pi * k / 10)) for k in range(11)], 24,
                    T(x, y, 0))
        elif st["shape"] == "Cylinder":
            m.lathe([(a / 2, z - c / 2), (a / 2, z + c / 2)], 28, T(x, y, 0))
        else:
            m.box((x, y, z), (a, b, c))
    bm = m.finish()
    me = bpy.data.meshes.new("Chasm")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("Chasm", me)
    bpy.context.scene.collection.objects.link(ob)
    mat = bpy.data.materials.new("ChasmClay")
    mat.use_nodes = True
    p = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    p.inputs["Base Color"].default_value = (0.5, 0.34, 0.15, 1)
    p.inputs["Roughness"].default_value = 0.95
    me.materials.append(mat)
    return ob


def context_render(W, rdir, tag, samples=24):
    for o in list(bpy.data.objects):
        if o.type in ("LIGHT", "CAMERA") or o.name.startswith(("Ground", "Mannequin", "Chasm")):
            bpy.data.objects.remove(o, do_unlink=True)
    sc, cam, man = FG.setup_scene(samples)
    BR.cpu_only()
    for o in list(bpy.data.objects):
        if o.name in ("Ground",):
            o.hide_render = True
    man.hide_render = True
    bg = next(n for n in sc.world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (0.62, 0.45, 0.26, 1)
    bg.inputs["Strength"].default_value = 0.55
    for L in (o for o in bpy.data.objects if o.type == "LIGHT"):
        L.data.color = (1.0, 0.84, 0.6)
    wall_context(W)
    sc.render.resolution_x, sc.render.resolution_y = 1600, 900
    sc.render.image_settings.file_format = "PNG"
    cam.data.lens = 28
    cam.data.clip_end = 6000
    views = {
        # from the AmberfallCrossing's mid-deck, 600 studs down the gorge (the acceptance view)
        "crossing": ((604, 66, 110), (-40, 40, 50)),
        # the concept's angle: along the wall from out over the chasm, a little below the hall
        "concept": ((150, 140, 30), (-30, 0, 55)),
        "front": ((-20, 330, 40), (-40, 0, 30)),
        "shelf": ((216, 207, -168), (-60, 30, 20)),
        "hall": ((70, 62, 72), (20, 0, 72)),
        "bridge": ((-10, 85, 70), (-80, 120, 52)),
        "stair": ((200, 30, 118), (100, -15, 92)),
        "falls": ((-250, 210, -70), (-140, 40, -110)),
    }
    out = []
    for name, (eye, look) in views.items():
        cam.location = eye
        d = Vector(look) - Vector(eye)
        cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
        f = Path(rdir) / f"{NAME}_{tag}_{name}.png"
        sc.render.filepath = str(f)
        bpy.ops.render.render(write_still=True)
        out.append(f)
        log(f"render {f.name}")
    return out


def main():
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = Path(a[0] if a else ROOT / "assets/source/landmarks/amberfall_monastery").resolve()
    rdir = out / "renders"
    rdir.mkdir(parents=True, exist_ok=True)
    W = Wall(out / "wall.json")
    mode = os.environ.get("MONASTERY_MODE", "clay")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    t = time.time()
    pc = Piece()
    info = build(pc, W)
    lows = objects(pc)
    log("LOW " + " ".join(f"{r}={sum(len(p.vertices) - 2 for p in o.data.polygons)}" for r, o in lows.items())
        + f"  total={sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in lows.values())}  {time.time() - t:.1f}s")
    (out / "fit.json").write_text(json.dumps({"tower_top": info["tower_top"], "stair_top": info["stair_top"],
                                              "stair_y": info["stair_y"], "bridge": [list(v) for v in info["bridge"]],
                                              "waterfall": [list(p) for p in info["waterfall"][::6]],
                                              "lanterns": [[round(c, 2) for c in p] for p in info["lanterns"]]}, indent=1))
    if mode == "clay":
        cm = G.clay_mat()
        for o in lows.values():
            o.data.materials.append(cm)
        files = context_render(W, rdir, "clay", int(os.environ.get("VESP_RENDER_SAMPLES", 24)))
    else:
        import vesp_bake as VB
        BR.cpu_cycles()
        stone, wood = H.src("medieval_blocks_03", "stone"), H.src("distressed_painted_planks", "timber")
        tile, metal, bark = H.src("roof_slates_02", "tiles"), H.src("metal_plate_02", "metal"), H.src("bark_willow_02", "rope")
        srcs = {"Gothic": (stone, 6.0, 0.6), "Trim": (stone, 5.0, 0.5), "Planks": (wood, 5.0, 0.5), "Rails": (wood, 4.0, 0.4),
                "Vermilion": (wood, 4.0, 0.45), "Braces": (wood, 5.0, 0.6), "Tiles": (tile, 7.0, 0.55), "Soffit": (wood, 5.0, 0.6),
                "Rope": (bark, 2.0, 0.3), "Bells": (metal, 2.5, 0.3), "Gilt": (metal, 3.0, 0.35), "Iron": (metal, 2.0, 0.25),
                "Banner": (wood, 9.0, 0.6), "Water": (bark, 10.0, 0.8)}
        highs = {}
        for i, (role, lo) in enumerate(lows.items()):
            s, tl, edge = srcs[role]
            highs[role] = BR.high_copy(lo, 91 + 7 * i, edge)
            highs[role].data.materials.append(VB.hi_material(f"Hi_Monastery{role}", s, tile=tl))
            VB.unwrap(lo)
            log(f"HIGH {role} {VB.tris(highs[role])} tris")
        gold_moss = (0.42, 0.33, 0.12)
        stone_look = dict(base=0.44, grime=0.4, edge=0.35, sat=0.32, stone_tint=(1.06, 0.92, 0.7), moss=0.5, moss_open=0.45,
                          moss_col=gold_moss, lichen=0.45, lichen_col=(0.78, 0.66, 0.36), cavity=0.6, rough_base=0.86)
        verm = dict(base=0.34, grime=0.45, edge=0.3, sat=0.62, stone_tint=(1.0, 0.27, 0.18), cavity=0.55, rough_base=0.6,
                    streak_dark=0.25)
        looks = {
            "Gothic": VB.Look(**stone_look),
            "Trim": VB.Look(**dict(stone_look, base=0.36, grime=0.5, cavity=0.75)),
            "Planks": VB.Look(base=0.3, grime=0.5, edge=0.25, sat=0.3, stone_tint=(0.86, 0.7, 0.52), cavity=0.6, rough_base=0.85),
            "Rails": VB.Look(**verm),
            "Vermilion": VB.Look(**verm),
            "Braces": VB.Look(base=0.18, grime=0.55, edge=0.2, sat=0.35, stone_tint=(0.7, 0.48, 0.32), cavity=0.6, rough_base=0.85),
            "Tiles": VB.Look(base=0.2, grime=0.5, edge=0.25, sat=0.18, stone_tint=(1.02, 0.96, 0.86), moss=0.5, moss_open=0.6,
                             moss_col=gold_moss, lichen=0.3, lichen_col=(0.78, 0.66, 0.36), cavity=0.7, rough_base=0.8),
            "Soffit": VB.Look(base=0.16, grime=0.6, edge=0.15, sat=0.5, stone_tint=(0.75, 0.32, 0.25), cavity=0.5, rough_base=0.8),
            "Rope": VB.Look(base=0.42, grime=0.35, edge=0.1, sat=0.35, stone_tint=(0.98, 0.84, 0.6), cavity=0.5, rough_base=0.92),
            "Bells": VB.Look(base=0.3, grime=0.45, edge=0.55, sat=0.55, stone_tint=(0.66, 0.78, 0.6), moss=0.35, moss_open=0.7,
                             moss_col=(0.3, 0.52, 0.42), cavity=0.75, rough_base=0.5),
            "Gilt": VB.Look(base=0.5, grime=0.45, edge=0.55, sat=0.75, stone_tint=(1.0, 0.76, 0.36), cavity=0.7, rough_base=0.45),
            "Iron": VB.Look(base=0.16, grime=0.55, edge=0.35, sat=0.7, stone_tint=(0.72, 0.36, 0.2), cavity=0.8, rough_base=0.85),
            "Banner": VB.Look(base=0.36, grime=0.4, edge=0.1, sat=0.7, stone_tint=(1.0, 0.2, 0.14), cavity=0.3, rough_base=0.92),
            "Water": VB.Look(base=0.74, grime=0.05, edge=0.0, sat=0.2, stone_tint=(0.86, 0.96, 1.0), cavity=0.15, rough_base=0.22),
        }
        rkw = {"views": (("q34", 150.0), ("front", 180.0)), "ez": 6.0, "res": (1600, 1000)}
        files, entry = G.finish(NAME, "Amberfall", lows, highs, out, looks, {r: (0.35, 0.7) for r in lows},
                                "Poly Haven medieval_blocks_03, roof_slates_02, distressed_painted_planks, metal_plate_02, "
                                "bark_willow_02 (CC0)",
                                extra={"collision": {"Gothic": "PreciseConvexDecomposition", "Planks": "PreciseConvexDecomposition",
                                                     "Rails": "PreciseConvexDecomposition"}},
                                builder=BUILDER, render_kw=rkw)
        G.merge_manifest(out, {NAME: entry}, "Amberfall landmark: Cliff Monastery")
        files = files + context_render(W, rdir, "baked", 48)
    dst = rdir / f"{NAME}_{mode}_sheet.jpg"
    try:
        FG.sheet([files[:4], files[4:8]] if len(files) >= 8 else [files], dst)
        log("sheet", dst)
    except Exception as e:  # noqa: BLE001
        log("sheet skipped:", e)


if __name__ == "__main__":
    main()
