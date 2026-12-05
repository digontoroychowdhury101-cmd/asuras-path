"""Build, bake and preview the title screen's two foreground relics: a snapped war spear and a rusted jian.

    blender -b -P tools/blender/ui/title_relics.py -- \
        [--only spear|jian] [--out assets/source/ui/title_relics] [--preview work/title-relics] \
        [--captures outputs/research/ui-rebuild/captures] [--hdri work/title-sky/...hdr] \
        [--size 2048] [--samples 64] [--look-only]

1 Blender unit = 1 stud, as in title_torii.py. Each relic stands upright on +Z with its origin where it
enters the ground (ground plane z = 0); the title scene leans it in code. Everything below z = 0 is the
buried length, kept so a lean never shows a cut end.

SM_TitleRelic_Spear: a qiang driven butt-first into the field, its shaft snapped about 10 studs up into a
fibrous break with long splinters on the side that tore. An iron ferrule at the ground and a riveted band
below the break; a red cloth wrap and knot just under the break, where TitleScene ties the ribbon Beams
(EMPTY_RibbonKnot marks the point). Disturbed earth and clods at the entry.

SM_TitleRelic_Jian: an oversized straight jian, point buried. Diamond-section blade with a central ridge
and notched edges, a cast bronze guard and pommel in an original cloud-head outline with a raised rim,
a cord-wrapped grip that has frayed loose at the top, and a short tassel hanging beside the grip.

Each mesh is one sub-mesh under 18k triangles with one material. Its procedural surface (weathered grain,
checking cracks, rust bleed under the iron, pitted rust, aged bronze, cord wrap, cloth weave) is original
and baked to one 2048 set: T_<name>_Color (sRGB, baked as Emit), _Normal (OpenGL tangent, as Roblox reads
it) and _Roughness. Previews: a lit three-quarter view, the title's backlit dusk and a close detail, joined
into one jpg per relic.
"""

import argparse
import json
import math
import os
import random
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector, geometry as mgeo, noise as mnoise

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
parser = argparse.ArgumentParser()
parser.add_argument("--only", default="", choices=["", "spear", "jian"])
parser.add_argument("--out", default="assets/source/ui/title_relics")
parser.add_argument("--preview", default="work/title-relics")
parser.add_argument("--captures", default="outputs/research/ui-rebuild/captures")
parser.add_argument("--hdri", default="work/title-sky/download/qwantani_sunset_puresky/qwantani_sunset_puresky_4k.hdr")
parser.add_argument("--size", type=int, default=2048)
parser.add_argument("--samples", type=int, default=64)
parser.add_argument("--look-only", action="store_true", help="Render the procedural material; no bake or export")
args = parser.parse_args(argv)

TRI_CAP = 18000
ISLAND = 1.9   # longest UV island edge in studs
TAU = 2 * math.pi
print("BLENDER", bpy.app.version_string)


def n3(x, y, z):
    return mnoise.noise(Vector((x, y, z)))


# ================================================================ mesh helpers
def orient_shells(bm):
    """Point every connected shell outward: closed shells by signed volume, open ones (the earth) upward."""
    todo = set(bm.faces)
    while todo:
        seed = todo.pop()
        comp, stack = [seed], [seed]
        while stack:
            f = stack.pop()
            for e in f.edges:
                for g in e.link_faces:
                    if g in todo:
                        todo.remove(g)
                        comp.append(g)
                        stack.append(g)
        closed = all(len(e.link_faces) == 2 for f in comp for e in f.edges)
        if closed:
            bmesh.ops.recalc_face_normals(bm, faces=comp)
        else:
            for f in comp:
                f.normal_update()
            if sum((f.normal * f.calc_area()).z for f in comp) < 0:
                bmesh.ops.reverse_faces(bm, faces=comp)


class Piece:
    """One closed (or deliberately open) part in its own bmesh, with a per-face float 'zone'."""

    def __init__(self, name, closed=True):
        self.name, self.closed = name, closed
        self.bm = bmesh.new()
        self.zone = self.bm.faces.layers.float.new("zone")
        self.uvset = self.bm.faces.layers.float.new("uvset")  # 1 where the loft laid its own UVs
        self.uv = self.bm.loops.layers.uv.new("UVMap")

    def face(self, verts, zone, uvs=None):
        f = self.bm.faces.new(verts)
        f[self.zone] = zone
        if uvs is not None:
            for lp, uv in zip(f.loops, uvs):
                lp[self.uv].uv = uv
            f[self.uvset] = 1.0
        return f

    def loft(self, rings, zone, apex0=None, apex1=None, cap0=False, cap1=False, closed=True):
        """Join point rings (each wound counter-clockwise seen from where the loft heads) into a skin.
        zone may be a number or a function(ring_index, segment_index)."""
        bm = self.bm
        zf = zone if callable(zone) else (lambda r, s: zone)
        vr = [[bm.verts.new(p) for p in ring] for ring in rings]
        n = len(rings[0])
        segs = n if closed else n - 1
        # Unrolled UVs: distance round each ring by distance along the loft, cut into islands no longer
        # than ISLAND studs either way so long parts pack into the square instead of lying diagonal.
        along = [0.0]
        for ra, rb in zip(rings, rings[1:]):
            along.append(along[-1] + sum((pb - pa).length for pa, pb in zip(ra, rb)) / n)
        cum = []
        for ring in rings:
            c = [0.0]
            for i in range(segs):
                c.append(c[-1] + (ring[(i + 1) % n] - ring[i]).length)
            cum.append(c)
        pmax = max(c[-1] for c in cum)
        ku = max(1, math.ceil(pmax / ISLAND))
        for r, (a, b) in enumerate(zip(vr, vr[1:])):
            v0 = math.floor(along[r] / ISLAND) * ISLAND
            for i in range(segs):
                j = (i + 1) % n
                k = min(int(i / segs * ku), ku - 1)
                lo_i, hi_i = int(round(k * segs / ku)), int(round((k + 1) * segs / ku))

                def u(ring, idx):
                    c = cum[ring]
                    return c[idx] - c[lo_i]
                uvs = [(u(r, i), along[r] - v0), (u(r, i + 1), along[r] - v0),
                       (u(r + 1, i + 1), along[r + 1] - v0), (u(r + 1, i), along[r + 1] - v0)]
                self.face((a[i], a[j], b[j], b[i]), zf(r, i), uvs)
        if apex0 is not None:
            v = bm.verts.new(apex0)
            for i in range(segs):
                j = (i + 1) % n
                self.face((v, vr[0][j], vr[0][i]), zf(-1, i))
        elif cap0:
            self.face(list(reversed(vr[0])), zf(-1, 0))
        if apex1 is not None:
            v = bm.verts.new(apex1)
            for i in range(segs):
                j = (i + 1) % n
                self.face((vr[-1][i], vr[-1][j], v), zf(len(vr), i))
        elif cap1:
            self.face(vr[-1], zf(len(vr), 0))
        return vr

    def finish(self, coll):
        bm = self.bm
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        ngons = [f for f in bm.faces if len(f.verts) > 4]
        if ngons:
            bmesh.ops.triangulate(bm, faces=ngons, quad_method="BEAUTY", ngon_method="BEAUTY")
        orient_shells(bm)
        me = bpy.data.meshes.new(self.name)
        bm.to_mesh(me)
        bm.free()
        obj = bpy.data.objects.new(self.name, me)
        coll.objects.link(obj)
        return obj


def frame_at(path, i):
    """Tangent, normal and binormal of a polyline at i (normal kept close to world-up projection)."""
    a = path[max(i - 1, 0)]
    b = path[min(i + 1, len(path) - 1)]
    t = (b - a).normalized()
    ref = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))
    nrm = (ref - t * ref.dot(t)).normalized()
    return t, nrm, t.cross(nrm)


def sweep(piece, path, profile, zone, scale=None, cap=True, twist=None, frames=None):
    """Tube along a polyline. profile: (u, v) points wound counter-clockwise in the (binormal, normal) plane."""
    rings = []
    for i, p in enumerate(path):
        t, nrm, bi = frames[i] if frames else frame_at(path, i)
        s = scale(i / (len(path) - 1)) if scale else 1.0
        ang = twist(i / (len(path) - 1)) if twist else 0.0
        ca, sa = math.cos(ang), math.sin(ang)
        ring = []
        for u, v in (profile(i / (len(path) - 1)) if callable(profile) else profile):
            uu, vv = (u * ca - v * sa) * s, (u * sa + v * ca) * s
            ring.append(p + bi * uu + nrm * vv)
        rings.append(ring)
    # Orientation of profile relative to the path direction decides the winding; fix it per piece in finish().
    return piece.loft(rings, zone, cap0=cap, cap1=cap)


def catmull(points, steps, closed=True):
    pts = [Vector(p) for p in points]
    n = len(pts)
    out = []
    rng = range(n) if closed else range(n - 1)
    for i in rng:
        p0, p1 = pts[(i - 1) % n], pts[i]
        p2, p3 = pts[(i + 1) % n], pts[(i + 2) % n]
        if not closed:
            p0 = pts[max(i - 1, 0)]
            p3 = pts[min(i + 2, n - 1)]
        for k in range(steps):
            t = k / steps
            t2, t3 = t * t, t * t * t
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2
                              + (-p0 + 3 * p1 - 3 * p2 + p3) * t3))
    if not closed:
        out.append(pts[-1])
    return out


def offset_outline(pts, d):
    """Offset a closed counter-clockwise 2D outline inward by d (mitred, clamped)."""
    n = len(pts)
    out = []
    for i in range(n):
        a, b, c = pts[i - 1], pts[i], pts[(i + 1) % n]
        e1 = (b - a).normalized()
        e2 = (c - b).normalized()
        n1 = Vector((-e1.y, e1.x))
        n2 = Vector((-e2.y, e2.x))
        m = n1 + n2
        if m.length < 1e-6:
            m = n1
        m.normalize()
        k = max(m.dot(n1), 0.55)
        out.append(b + m * (d / k))
    return out


def outline_solid(piece, outline, z_off, half_thick, zone, bevel=0.022, rim=0.03, recess=0.012, thick_fn=None,
                  x_off=0.0):
    """Extrude a closed 2D outline (x, z) through Y with rounded edges and a recessed face inside a raised rim.
    The outline is in the XZ plane (Blender X across, Z up); thickness runs along Y."""
    pts = [Vector(p) for p in outline]
    area = sum(pts[i - 1].x * pts[i].y - pts[i].x * pts[i - 1].y for i in range(len(pts))) / 2
    if area < 0:
        pts.reverse()
    o0 = pts
    o_b = offset_outline(pts, bevel)
    o_mid = offset_outline(pts, bevel * 0.3)
    o_rim = offset_outline(pts, bevel + rim)
    o_in = offset_outline(pts, bevel + rim + 0.012)

    rings = []
    seq = [(o_in, 1.0, -recess), (o_rim, 1.0, -recess), (o_rim, 1.0, 0.0), (o_b, 1.0, 0.0),
           (o_mid, 1.0, -bevel * 0.3), (o0, 1.0, -bevel), (o0, -1.0, bevel), (o_mid, -1.0, bevel * 0.3),
           (o_b, -1.0, 0.0), (o_rim, -1.0, 0.0), (o_rim, -1.0, recess), (o_in, -1.0, recess)]
    for o2, sgn, drop in seq:
        r = []
        for p in o2:
            ht = thick_fn(p.x) if thick_fn else half_thick
            r.append(Vector((p.x + x_off, sgn * ht + drop, p.y + z_off)))
        rings.append(r)
    vr = piece.loft(rings, zone)
    for ring, sgn, drop in ((vr[0], 1.0, -recess), (vr[-1], -1.0, recess)):
        grid_cap(piece, ring, lambda x, sgn=sgn, drop=drop: sgn * (thick_fn(x) if thick_fn else half_thick) + drop,
                 zone, x_off)
    return vr


def grid_cap(piece, ring, y_fn, zone, x_off=0.0, step=0.05):
    """Fill a closed ring in the XZ plane with an even constrained-Delaunay mesh whose inner points follow y_fn,
    so a face of varying thickness stays smooth instead of fanning into long slivers."""
    pts = [Vector((v.co.x, v.co.z)) for v in ring]
    area = sum(pts[i - 1].x * pts[i].y - pts[i].x * pts[i - 1].y for i in range(len(pts))) / 2
    order = list(range(len(pts))) if area > 0 else list(reversed(range(len(pts))))
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts)))
    inner = []
    gx = lo.x + step * 0.5
    while gx < hi.x:
        gz = lo.y + step * 0.5
        while gz < hi.y:
            q = Vector((gx + (step * 0.25 if int((gz - lo.y) / step) % 2 else 0.0), gz))
            if point_in_poly(q, pts) and \
                    min((q - p).length for p in pts) > step * 0.45:
                inner.append(q)
            gz += step
        gx += step
    coords = pts + inner
    out_v, _, out_f, orig_v, _, _ = mgeo.delaunay_2d_cdt(coords, [], [order], 1, 1e-7)
    bmv = []
    for k, co in enumerate(out_v):
        src = [i for i in orig_v[k] if i < len(pts)]
        if src:
            bmv.append(ring[src[0]])
        else:
            bmv.append(piece.bm.verts.new((co.x, y_fn(co.x - x_off), co.y)))
    for tri in out_f:
        vs = [bmv[i] for i in tri]
        if len(set(vs)) == len(vs):
            piece.face(vs, zone)


def point_in_poly(q, pts):
    inside = False
    j = len(pts) - 1
    for i in range(len(pts)):
        a, b = pts[i], pts[j]
        if (a.y > q.y) != (b.y > q.y) and q.x < (b.x - a.x) * (q.y - a.y) / (b.y - a.y + 1e-12) + a.x:
            inside = not inside
        j = i
    return inside


def ellipsoid(piece, centre, radii, zone, u=10, v=7, rot=None, jitter=0.0, seed=0):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=u, v_segments=v, radius=1.0)
    rng = random.Random(seed)
    for vert in bm.verts:
        co = vert.co.copy()
        if jitter:
            co *= 1.0 + jitter * n3(co.x * 2.1 + seed, co.y * 2.1, co.z * 2.1)
        co = Vector((co.x * radii[0], co.y * radii[1], co.z * radii[2]))
        if rot is not None:
            co = rot @ co
        vert.co = co + Vector(centre)
    # copy into the piece
    vmap = {}
    for vert in bm.verts:
        vmap[vert] = piece.bm.verts.new(vert.co)
    for f in bm.faces:
        piece.face([vmap[v] for v in f.verts], zone)
    bm.free()


def mound(piece, inner, rx, ry, height, zone, seed, sides=32, rings=9, crest=0.22):
    """Disturbed earth around an entry: a ring that rises near the object and sinks below z=0 at its rim."""
    rng = random.Random(seed)
    loops = []
    for k in range(rings):
        f = k / (rings - 1)
        loop = []
        for i in range(sides):
            th = TAU * i / sides
            r = inner + (1.0 - inner) * (f ** 1.35)
            x, y = math.cos(th) * r * rx, math.sin(th) * r * ry
            d = math.hypot(x / rx, y / ry)
            prof = math.exp(-((d - inner - 0.08) / crest) ** 2)
            z = height * prof - 0.07 * f ** 2.2 + 0.035 * n3(x * 3 + seed, y * 3, 0.5) * (0.3 + prof)
            if k == 0:
                z -= 0.04
            loop.append(Vector((x, y, z)))
        loops.append(loop)
    # from the rim inward, so the skin faces up
    piece.loft(list(reversed(loops)), zone)


def clods(piece, count, rmin, rmax, size, zone, seed, rx=1.0, ry=1.0):
    rng = random.Random(seed)
    for i in range(count):
        th = rng.uniform(0, TAU)
        r = rng.uniform(rmin, rmax)
        s = size * rng.uniform(0.55, 1.2)
        ellipsoid(piece, (math.cos(th) * r * rx, math.sin(th) * r * ry, s * 0.15),
                  (s, s * rng.uniform(0.7, 1.0), s * rng.uniform(0.45, 0.7)), zone, u=7, v=5, jitter=0.35,
                  seed=seed * 17 + i)


# ================================================================ scene
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
root = bpy.data.collections.new("COL_TitleRelics")
scene.collection.children.link(root)
COL = {}
for nm in ("COL_Geo", "COL_Parts", "COL_Camera", "COL_Reference"):
    c = bpy.data.collections.new(nm)
    root.children.link(c)
    COL[nm] = c


def join(parts, name):
    bpy.ops.object.select_all(action="DESELECT")
    for p in parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    obj = parts[0]
    obj.name = obj.data.name = name
    for c in list(obj.users_collection):
        c.objects.unlink(obj)
    COL["COL_Geo"].objects.link(obj)
    return obj


def shade(obj, angle_by_zone, default=35.0):
    """Smooth faces; mark edges sharp above a per-zone angle and between zones."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    zl = bm.faces.layers.float.get("zone")
    for f in bm.faces:
        f.smooth = True
    sharp = 0
    for e in bm.edges:
        if len(e.link_faces) != 2:
            continue
        f1, f2 = e.link_faces
        z1, z2 = round(f1[zl]), round(f2[zl])
        lim = math.radians(min(angle_by_zone.get(z1, default), angle_by_zone.get(z2, default)))
        is_sharp = z1 != z2 or e.calc_face_angle(0.0) > lim
        e.smooth = not is_sharp
        sharp += is_sharp
    bm.to_mesh(obj.data)
    bm.free()
    return sharp


# ================================================================ spear
SP_SIDES = 28
SP_R0, SP_R1 = 0.200, 0.172        # shaft radius at the ground and at the break
SP_BOTTOM = -1.0
SP_BREAK = 9.95                    # where the torn fibres start
SP_BAND = (8.52, 8.84)             # iron band
SP_WRAP = (9.2, 9.6)               # red cloth
KNOT_THETA = 0.0                   # the knot faces Blender +X (Roblox -X)


def sp_axis(z):
    return Vector((0.03 * math.sin(math.pi * z / 11.0), 0.018 * math.sin(math.pi * z / 6.5 + 0.6), z))


def sp_radius(z, th):
    base = SP_R0 + (SP_R1 - SP_R0) * max(0.0, z) / SP_BREAK
    c, s = math.cos(th), math.sin(th)
    return base + 0.007 * n3(c * 1.3, s * 1.3, z * 0.45) + 0.004 * n3(c * 3.5 + 5, s * 3.5, z * 1.7)


def sp_point(z, th, dr=0.0):
    r = sp_radius(z, th) + dr
    return sp_axis(z) + Vector((math.cos(th) * r, math.sin(th) * r, 0.0))


def build_spear():
    rng = random.Random(11)
    parts = []
    tension = 2.25  # the side that tore last: long splinters stand here

    def ang_dist(a, b):
        d = (a - b) % TAU
        return min(d, TAU - d)

    jag = []
    for i in range(SP_SIDES):
        th = TAU * i / SP_SIDES
        d = ang_dist(th, tension) / math.pi
        h = 0.34 * (1 - d) ** 1.6 + 0.05 * n3(math.cos(th) * 2.5, math.sin(th) * 2.5, 3.3) + rng.uniform(-0.03, 0.05)
        if i % 3 == 0:
            h += rng.uniform(0.0, 0.09) * (1 - d)
        jag.append(max(h, -0.02))

    # ---- shaft with the torn cap
    shaft = Piece("SM_Spear_Shaft")
    # Two blade cuts bitten into the shaft: (height, facing, angular width, depth, slant).
    cuts = [(3.35, 0.4, 1.5, 0.075, 0.05), (6.15, 3.6, 1.2, 0.055, -0.04), (7.4, 1.6, 0.9, 0.035, 0.03)]

    def cut_depth(z, th):
        d = 0.0
        for zc, thc, wid, depth, slant in cuts:
            da = (th - thc + math.pi) % TAU - math.pi
            if abs(da) > wid / 2:
                continue
            across = math.cos(da / (wid / 2) * math.pi / 2)
            zz = z - zc - slant * math.sin(da)
            v = max(0.0, 1.0 - abs(zz) / 0.05) if zz < 0 else max(0.0, 1.0 - zz / 0.022)
            d = max(d, depth * across * v)
        return d

    zs = [SP_BOTTOM, -0.45, -0.05]
    z = 0.06
    while z < SP_BREAK - 0.05:
        zs.append(z)
        z += 0.13 if z < 8.0 else 0.09
    for zc, thc, wid, depth, slant in cuts:
        zs += [zc + k * 0.011 for k in range(-9, 6)]
    zs = sorted(zs)
    zs = [z for i, z in enumerate(zs) if i == 0 or z - zs[i - 1] > 0.006]
    zs.append(SP_BREAK - 0.04)
    rings, disp = [], []
    for zz in zs:
        dd = [cut_depth(zz, TAU * i / SP_SIDES) for i in range(SP_SIDES)]
        disp.append(dd)
        rings.append([sp_point(zz, TAU * i / SP_SIDES, -dd[i]) for i in range(SP_SIDES)])
    rings.append([sp_point(SP_BREAK + jag[i], TAU * i / SP_SIDES, -0.004) for i in range(SP_SIDES)])
    n_side = len(rings)
    # torn fibres across the section: stepped and ridged, lower toward the compression side
    centre = sp_axis(SP_BREAK)
    for f, drop in ((0.78, 0.05), (0.52, 0.10), (0.26, 0.12)):
        ring = []
        for i in range(SP_SIDES):
            th = TAU * i / SP_SIDES
            r = sp_radius(SP_BREAK, th) * f
            h = jag[i] * (0.55 + 0.45 * f) - drop * (1 - jag[i] / 0.4) + 0.05 * n3(math.cos(th) * 6, math.sin(th) * 6, f * 9)
            h += 0.06 * (1 if (i + int(f * 10)) % 2 else -0.4) * f
            ring.append(centre + Vector((math.cos(th) * r, math.sin(th) * r, max(h, -0.03))))
        rings.append(ring)
    apex = centre + Vector((0.01, -0.02, 0.06))

    def shaft_zone(r, s):
        if r >= n_side - 1:
            return 1.0  # the tear is raw
        if 0 <= r < len(disp) - 1:
            j = (s + 1) % SP_SIDES
            if max(disp[r][s], disp[r][j], disp[r + 1][s], disp[r + 1][j]) > 0.012:
                return 1.0  # the cut faces show fresher wood
        return 0.0

    shaft.loft(rings, shaft_zone, apex0=sp_axis(SP_BOTTOM) - Vector((0, 0, 0.08)), apex1=apex)
    parts.append(shaft.finish(COL["COL_Parts"]))

    # ---- splinters peeled from the shell on the tension side, plus a few from inside
    spl = Piece("SM_Spear_Splinters")
    specs = []
    for k in range(13):
        off = rng.uniform(-1.05, 1.05) * (0.55 if k < 4 else 1.0)
        th = tension + off
        d = ang_dist(th, tension) / math.pi
        long_ = k < 3
        length = rng.uniform(0.7, 1.05) if long_ else rng.uniform(0.18, 0.5) * (1.15 - d)
        specs.append((th, rng.uniform(0.28, 0.42) if long_ else rng.uniform(0.16, 0.3),
                      rng.uniform(0.045, 0.07), length, rng.uniform(0.04, 0.14), rng.uniform(-0.1, 0.1)))
    for th, w0, t0, length, lean, side in specs:
        i0 = int(round(th / TAU * SP_SIDES)) % SP_SIDES
        z0 = SP_BREAK + jag[i0] - 0.16
        rings = []
        steps = 7
        for k in range(steps):
            s = k / steps
            z = z0 + length * s
            w = w0 * (1 - s) ** 0.7 + 0.01
            t = t0 * (1 - 0.65 * s)
            bend = lean * s * s * length
            r_out = sp_radius(min(z, SP_BREAK), th) + bend - 0.002
            thc = th + side * s * s
            ring = [sp_point(min(z, SP_BREAK), thc - w / 2, bend), sp_point(min(z, SP_BREAK), thc, bend + 0.004),
                    sp_point(min(z, SP_BREAK), thc + w / 2, bend), sp_point(min(z, SP_BREAK), thc + w * 0.4, bend - t),
                    sp_point(min(z, SP_BREAK), thc - w * 0.4, bend - t)]
            for p in ring:
                p.z = z
            rings.append(ring)
        tip_th = th + side
        tip = sp_point(SP_BREAK, tip_th, lean * length - t0 * 0.3)
        tip.z = z0 + length + rng.uniform(0.0, 0.05)
        spl.loft(rings, lambda r, s: 0.0 if s in (0, 1) and r < 5 else 1.0, cap0=True, apex1=tip)
    for k in range(7):
        th = rng.uniform(0, TAU)
        r = rng.uniform(0.03, 0.11)
        c = sp_axis(SP_BREAK) + Vector((math.cos(th) * r, math.sin(th) * r, 0.0))
        length = rng.uniform(0.12, 0.38)
        w = rng.uniform(0.014, 0.026)
        tilt = Vector((rng.uniform(-0.12, 0.12), rng.uniform(-0.12, 0.12), 1.0)).normalized()
        base_z = SP_BREAK + 0.02
        rings = []
        for s in (0.0, 0.5):
            p = Vector((c.x, c.y, base_z)) + tilt * length * s
            ww = w * (1 - s * 0.6)
            rings.append([p + Vector((ww, 0, 0)), p + Vector((0, ww, 0)), p + Vector((-ww, 0, 0)), p + Vector((0, -ww, 0))])
        spl.loft(rings, 1.0, cap0=True, apex1=Vector((c.x, c.y, base_z)) + tilt * length)
    parts.append(spl.finish(COL["COL_Parts"]))

    # ---- iron: ground ferrule (partly buried) and the band below the break, both riveted
    def revolve(name, profile, zone, sides=SP_SIDES):
        pc = Piece(name)
        rings = []
        for dr, zz in profile:
            rings.append([sp_point(zz, TAU * i / sides, dr) for i in range(sides)])
        pc.loft(rings, zone, cap0=True, cap1=True)  # the caps sit inside the shaft
        return pc

    fer = revolve("SM_Spear_Ferrule", [(-0.01, -0.55), (0.022, -0.52), (0.026, 0.30), (0.03, 0.42), (0.036, 0.45),
                                       (0.04, 0.5), (0.036, 0.55), (0.028, 0.575), (-0.008, 0.59)], 2.0)
    for th in (0.9, 0.9 + math.pi):
        p = sp_point(0.22, th, 0.026)
        ellipsoid(fer, p, (0.032, 0.032, 0.032), 2.0, u=8, v=5)
    parts.append(fer.finish(COL["COL_Parts"]))
    band = revolve("SM_Spear_Band", [(-0.008, SP_BAND[0] - 0.02), (0.018, SP_BAND[0]), (0.027, SP_BAND[0] + 0.025),
                                     (0.03, SP_BAND[0] + 0.07), (0.025, SP_BAND[0] + 0.09), (0.025, SP_BAND[1] - 0.09),
                                     (0.03, SP_BAND[1] - 0.07), (0.027, SP_BAND[1] - 0.025), (0.018, SP_BAND[1]),
                                     (-0.008, SP_BAND[1] + 0.02)], 2.0)
    for th in (KNOT_THETA + 1.9, KNOT_THETA + 1.9 + math.pi):
        ellipsoid(band, sp_point((SP_BAND[0] + SP_BAND[1]) / 2, th, 0.028), (0.026, 0.026, 0.026), 2.0, u=8, v=5)
    parts.append(band.finish(COL["COL_Parts"]))

    # ---- red cloth: a wrapped strip, a knot and two short cut ends
    cloth = Piece("SM_Spear_Cloth")

    def wrap(a0, turns, z0, rise, lift, half_w, seed, per=30):
        path, frames = [], []
        count = int(turns * per) + 1
        for k in range(count):
            a = a0 + TAU * k / per
            zz = z0 + rise * k / count + 0.012 * n3(k * 0.31, seed, 1.0)
            dr = lift + 0.003 * n3(k * 0.5, seed, 2.0)
            path.append(sp_point(zz, a, dr))
        for k, p in enumerate(path):
            a = a0 + TAU * k / per
            radial = Vector((math.cos(a), math.sin(a), 0.0))
            t = (path[min(k + 1, count - 1)] - path[max(k - 1, 0)]).normalized()
            frames.append((t, radial, t.cross(radial).normalized()))

        def prof(s):
            k = s * (count - 1)
            w = half_w * (0.86 + 0.16 * n3(k * 0.23, seed + 3.0, 0.0))
            top = w * (1.0 + 0.12 * n3(k * 0.9, seed + 5.0, 0.0))     # ragged edges
            bot = -w * (1.0 + 0.12 * n3(k * 0.9, seed + 7.0, 0.0))
            crease = 0.004 * math.sin(k * 1.7 + seed) + 0.003 * n3(k * 0.6, seed, 4.0)
            taper = min(1.0, (1.0 - s) / 0.06, s / 0.04 + 0.35)
            return [(bot * taper, -0.003), (bot * 0.8 * taper, 0.007 + crease), (0.0, 0.01 + crease * 1.5),
                    (top * 0.8 * taper, 0.007 + crease), (top * taper, -0.003), (0.0, -0.005)]
        sweep(cloth, path, prof, 3.0, frames=frames)

    wrap(KNOT_THETA + 0.4, 2.15, SP_WRAP[0] + 0.07, 0.16, 0.014, 0.075, 1.0)
    wrap(KNOT_THETA + 0.9, 1.05, SP_WRAP[0] + 0.03, 0.34, 0.03, 0.06, 9.0)    # the crossing turn
    kz = 0.5 * (SP_WRAP[0] + SP_WRAP[1]) + 0.02
    kc = sp_point(kz, KNOT_THETA, 0.07)
    radial = Vector((math.cos(KNOT_THETA), math.sin(KNOT_THETA), 0.0))
    tang = Vector((-math.sin(KNOT_THETA), math.cos(KNOT_THETA), 0.0))
    basis = Matrix((radial, tang, Vector((0, 0, 1)))).transposed()
    ellipsoid(cloth, kc + tang * -0.06 + Vector((0, 0, 0.04)), (0.07, 0.095, 0.072), 3.0, u=14, v=9,
              rot=basis @ Matrix.Rotation(0.55, 3, "X"), jitter=0.2, seed=3)
    ellipsoid(cloth, kc + tang * 0.06 - Vector((0, 0, 0.035)), (0.07, 0.095, 0.07), 3.0, u=14, v=9,
              rot=basis @ Matrix.Rotation(-0.65, 3, "X"), jitter=0.2, seed=4)
    ellipsoid(cloth, kc + radial * 0.018, (0.062, 0.055, 0.06), 3.0, u=12, v=8, rot=basis, jitter=0.14, seed=5)
    for side, drift in ((-1, -0.04), (1, 0.05)):
        p0 = kc + radial * 0.03 + tang * side * 0.035 - Vector((0, 0, 0.05))
        tail = [p0 + radial * (0.05 * s) + tang * (side * 0.06 * s + drift * s * s) - Vector((0, 0, 0.24 * s))
                for s in (0.0, 0.25, 0.5, 0.75, 1.0)]

        def tail_prof(s, side=side):
            w = 0.05 * (1.0 - 0.15 * s)
            notch = 0.02 * s ** 4  # the cut end is ragged
            return [(-w, -0.004), (w - notch, -0.004), (w - notch, 0.004), (-w, 0.004)]
        sweep(cloth, tail, tail_prof, 3.0, twist=lambda s, side=side: side * 0.6 * s)
    knot = kc + radial * 0.08
    parts.append(cloth.finish(COL["COL_Parts"]))

    # ---- disturbed earth at the entry
    earth = Piece("SM_Spear_Earth", closed=False)
    mound(earth, 0.22, 0.95, 0.85, 0.14, 4.0, seed=21)
    clods(earth, 7, 0.32, 0.75, 0.07, 4.0, seed=22, rx=0.95, ry=0.85)
    parts.append(earth.finish(COL["COL_Parts"]))
    return parts, knot


# ================================================================ jian
J_TIP = -1.0          # the buried point
J_GUARD = 6.0         # blade shoulder meets the guard
J_HW = (0.245, 0.198)  # blade half-width at the guard and at the ground
J_HT = (0.042, 0.032)  # ridge half-thickness
J_GRIP = (6.5, 8.3)
J_POMMEL = 8.3


def build_jian():
    rng = random.Random(5)
    parts = []

    # ---- blade: diamond section with a central ridge, notched edges
    notches = {1: [], -1: []}
    for side in (1, -1):
        for k in range(5 if side == 1 else 4):
            zc = rng.uniform(0.4, 5.6)
            notches[side].append((zc, rng.uniform(0.025, 0.07), rng.uniform(0.018, 0.04)))
    notches[1].append((3.05, 0.1, 0.085))       # one bad bite that breaks the silhouette
    notches[-1].append((1.45, 0.075, 0.055))
    notches[-1].append((4.6, 0.05, 0.04))

    def notch_depth(side, z):
        d = 0.0
        for zc, half, depth in notches[side]:
            u = (z - zc) / half
            if -1 < u < 1:
                shape = (1 - abs(u)) ** 1.6 if u < 0 else (1 - u) ** 0.6  # a V chip, steeper on the upper lip
                d = max(d, depth * shape)
        return d

    zs = set()
    z = J_TIP
    while z < J_GUARD + 0.15:
        zs.add(round(z, 4))
        z += 0.05 if z > -0.1 else 0.12
    for side in (1, -1):
        for zc, half, depth in notches[side]:
            for f in (-1, -0.6, -0.3, -0.1, 0, 0.12, 0.4, 0.75, 1):
                zs.add(round(zc + f * half, 4))
    zs = sorted(zs)
    zs = [z for i, z in enumerate(zs) if i == 0 or z - zs[i - 1] > 0.012]

    def hw_at(z):
        if z >= 0:
            return J_HW[1] + (J_HW[0] - J_HW[1]) * z / J_GUARD
        t = (z - J_TIP) / (-J_TIP)       # 0 at the point, 1 at the ground
        return J_HW[1] * min(1.0, (t / 0.55) ** 0.6) if t < 0.55 else J_HW[1]

    def ht_at(z):
        return J_HT[1] + (J_HT[0] - J_HT[1]) * max(0.0, z) / J_GUARD

    def bend(z):
        return Vector((0.018 * math.sin(math.pi * (z - J_TIP) / (J_GUARD - J_TIP)), 0.012 * math.sin(math.pi * (z - J_TIP) / 4.0), 0))

    blade = Piece("SM_Jian_Blade")
    rings = []
    for z in zs[1:]:
        hw = hw_at(z)
        ht = ht_at(z) * min(1.0, hw / J_HW[1] + 0.25)
        hr = hw - notch_depth(1, z)
        hl = hw - notch_depth(-1, z)
        e = 0.0055
        c = bend(z)
        # wound counter-clockwise seen from +Z: right edge, front, left edge, back
        pts = [(hr, 0.0), (hr - 0.026, e), (0.022, ht - 0.002), (0.0, ht), (-0.022, ht - 0.002), (-hl + 0.026, e),
               (-hl, 0.0), (-hl + 0.026, -e), (-0.022, -ht + 0.002), (0.0, -ht), (0.022, -ht + 0.002), (hr - 0.026, -e)]
        rings.append([c + Vector((x, y, z)) for x, y in pts])
    blade.loft(rings, 0.0, apex0=Vector((0, 0, J_TIP)), cap1=True)
    parts.append(blade.finish(COL["COL_Parts"]))

    # ---- guard: cloud-head arms that dip toward the blade, a langet over the blade's root
    half = [(0.0, 0.215), (0.11, 0.21), (0.23, 0.185), (0.35, 0.135), (0.45, 0.09),
            (0.52, 0.105), (0.6, 0.125), (0.675, 0.09), (0.668, 0.035),
            (0.715, 0.005), (0.73, -0.06), (0.69, -0.115), (0.635, -0.105),
            (0.615, -0.165), (0.555, -0.2), (0.49, -0.17), (0.475, -0.11),
            (0.42, -0.085), (0.34, -0.11), (0.25, -0.15), (0.15, -0.205), (0.07, -0.29), (0.0, -0.325)]
    full = half + [(-x, z) for x, z in reversed(half[1:-1])]
    outline = [Vector((p.x, p.y)) for p in catmull(full, 4)]
    guard = Piece("SM_Jian_Guard")
    outline_solid(guard, outline, J_GUARD + 0.235, 0.16, 1.0, bevel=0.024, rim=0.032, recess=0.013,
                  thick_fn=lambda x: 0.135 - 0.065 * min(1.0, abs(x) / 0.72) ** 1.6)
    parts.append(guard.finish(COL["COL_Parts"]))

    # ---- grip: oval core wrapped in cord (the wrap is in the normal map), bronze collars at both ends
    grip = Piece("SM_Jian_Grip")
    sides = 22
    rings = []
    gz0, gz1 = J_GUARD + 0.42, J_POMMEL + 0.06
    nz = 26
    for k in range(nz + 1):
        z = gz0 + (gz1 - gz0) * k / nz
        t = k / nz
        swell = 1.0 + 0.07 * math.sin(math.pi * t) - 0.03 * t
        ring = []
        for i in range(sides):
            th = TAU * i / sides
            rx, ry = 0.142 * swell, 0.112 * swell
            wob = 0.004 * n3(math.cos(th) * 2, math.sin(th) * 2, z * 3)
            ring.append(Vector((math.cos(th) * (rx + wob), math.sin(th) * (ry + wob), z)))
        rings.append(ring)
    grip.loft(rings, 2.0, cap0=True, cap1=True)
    parts.append(grip.finish(COL["COL_Parts"]))

    def collar(name, z0, z1, rx, ry, zone=1.0):
        pc = Piece(name)
        rings = []
        prof = [(0.0, z0), (0.92, z0), (1.0, z0 + 0.02), (1.0, z1 - 0.02), (0.92, z1), (0.0, z1)]
        for f, zz in prof:
            if f == 0.0:
                continue
            rings.append([Vector((math.cos(TAU * i / sides) * rx * f, math.sin(TAU * i / sides) * ry * f, zz))
                          for i in range(sides)])
        pc.loft(rings, zone, cap0=True, cap1=True)
        return pc.finish(COL["COL_Parts"])

    parts.append(collar("SM_Jian_CollarLow", J_GUARD + 0.38, J_GUARD + 0.52, 0.17, 0.138))
    parts.append(collar("SM_Jian_CollarHigh", J_POMMEL - 0.1, J_POMMEL + 0.04, 0.165, 0.132))

    # ---- pommel: a ruyi head, flattened in the blade's plane
    phalf = [(0.0, 0.0), (0.1, 0.0), (0.135, 0.045), (0.185, 0.11), (0.245, 0.2), (0.275, 0.285), (0.255, 0.355),
             (0.205, 0.37), (0.175, 0.405), (0.14, 0.46), (0.07, 0.5), (0.0, 0.505)]
    pfull = phalf + [(-x, z) for x, z in reversed(phalf[1:-1])]
    poutline = [Vector((p.x, p.y)) for p in catmull(pfull, 4)]
    pommel = Piece("SM_Jian_Pommel")
    outline_solid(pommel, poutline, J_POMMEL + 0.02, 0.12, 1.0, bevel=0.022, rim=0.026, recess=0.011,
                  thick_fn=lambda x: 0.112 - 0.04 * min(1.0, abs(x) / 0.28) ** 2)
    parts.append(pommel.finish(COL["COL_Parts"]))
    top = J_POMMEL + 0.02 + 0.505

    # ---- tassel: a cord from a ring at the crown, hanging down beside the grip to a bound head and strands
    tas = Piece("SM_Jian_Tassel")
    ring_c = Vector((0.0, 0.0, top + 0.035))
    loop = [ring_c + Vector((math.cos(a) * 0.07, 0.0, math.sin(a) * 0.055)) for a in [TAU * k / 16 for k in range(17)]]
    sweep(tas, loop, [(0.016 * math.cos(a), 0.016 * math.sin(a)) for a in [TAU * k / 6 for k in range(6)]], 3.0)
    cord = catmull([(0.05, 0.0, top + 0.08), (0.17, 0.02, top + 0.06), (0.31, 0.03, top - 0.08),
                    (0.355, 0.035, top - 0.32), (0.365, 0.04, top - 0.62), (0.37, 0.045, top - 0.86)], 5, closed=False)
    cord = [Vector(p) for p in cord]
    sweep(tas, cord, [(0.014 * math.cos(a), 0.014 * math.sin(a)) for a in [TAU * k / 6 for k in range(6)]], 3.0)
    head = Vector((0.37, 0.045, top - 0.93))
    ellipsoid(tas, head, (0.055, 0.055, 0.08), 3.0, u=10, v=7, jitter=0.06, seed=9)
    ellipsoid(tas, head - Vector((0, 0, 0.065)), (0.063, 0.063, 0.024), 3.0, u=10, v=5, seed=10)
    for k in range(26):
        a = TAU * k / 26 + rng.uniform(-0.12, 0.12)
        r0 = 0.045 + rng.uniform(-0.01, 0.006)
        p0 = head + Vector((math.cos(a) * r0, math.sin(a) * r0, -0.07))
        length = rng.uniform(0.5, 0.72) if k % 6 else rng.uniform(0.25, 0.4)
        splay = rng.uniform(0.015, 0.05)
        ph, amp = rng.uniform(0, TAU), rng.uniform(0.006, 0.014)
        strand = [p0 + Vector((math.cos(a) * splay * s + 0.06 * s * s + amp * math.sin(ph + 9 * s),
                               math.sin(a) * splay * s + amp * math.cos(ph + 7 * s), -length * s))
                  for s in (0.0, 0.15, 0.3, 0.45, 0.6, 0.75, 0.9, 1.0)]
        sweep(tas, strand, [(0.012, 0.0), (0.0, 0.012), (-0.012, 0.0), (0.0, -0.012)], 3.0,
              scale=lambda s: 1.0 - 0.55 * s ** 2)
    parts.append(tas.finish(COL["COL_Parts"]))

    # ---- frayed cord ends peeling off the top of the wrap and one at the bottom
    fray = Piece("SM_Jian_Fray")
    for k, (z0, a0, out, drop, curl) in enumerate(((8.12, 0.7, 0.05, 0.42, 0.6), (8.08, 1.05, 0.04, 0.3, -0.5),
                                                   (6.62, 4.3, 0.05, 0.12, -0.8))):
        p0 = Vector((math.cos(a0) * 0.155, math.sin(a0) * 0.122, z0))
        radial = Vector((math.cos(a0), math.sin(a0), 0))
        tang = Vector((-math.sin(a0), math.cos(a0), 0))
        pts = [p0 + radial * (out * math.sin(min(s * 3.0, 1.0) * math.pi / 2) + 0.012 * s) +
               tang * (0.04 * curl * math.sin(s * 2.4)) - Vector((0, 0, drop * s ** 1.4))
               for s in (0.0, 0.1, 0.2, 0.35, 0.5, 0.65, 0.8, 1.0)]
        sweep(fray, pts, [(0.012 * math.cos(a), 0.012 * math.sin(a)) for a in [TAU * j / 5 for j in range(5)]], 2.0,
              scale=lambda s: 1.0 - 0.6 * s)
    parts.append(fray.finish(COL["COL_Parts"]))

    # ---- earth heaved up along the blade's width
    earth = Piece("SM_Jian_Earth", closed=False)
    mound(earth, 0.18, 0.95, 0.62, 0.12, 4.0, seed=31)
    clods(earth, 6, 0.35, 0.8, 0.065, 4.0, seed=32, rx=0.95, ry=0.62)
    parts.append(earth.finish(COL["COL_Parts"]))
    return parts, None


# ================================================================ materials
class NB:
    def __init__(self, mat):
        self.nt = mat.node_tree
        self.N, self.L = self.nt.nodes, self.nt.links
        self.N.clear()
        self.out = self.N.new("ShaderNodeOutputMaterial")
        self.bsdf = self.N.new("ShaderNodeBsdfPrincipled")
        self.L.new(self.bsdf.outputs["BSDF"], self.out.inputs["Surface"])
        self.P = self.N.new("ShaderNodeTexCoord").outputs["Object"]
        self.geo = self.N.new("ShaderNodeNewGeometry")
        sep = self.N.new("ShaderNodeSeparateXYZ")
        self.L.new(self.P, sep.inputs[0])
        self.x, self.y, self.z = sep.outputs["X"], sep.outputs["Y"], sep.outputs["Z"]
        sn = self.N.new("ShaderNodeSeparateXYZ")
        self.L.new(self.geo.outputs["Normal"], sn.inputs[0])
        self.nz = sn.outputs["Z"]
        at = self.N.new("ShaderNodeAttribute")
        at.attribute_name = "zone"
        self.zone = at.outputs["Fac"]

    def put(self, sock, v):
        if isinstance(v, (int, float)):
            sock.default_value = v
        elif isinstance(v, tuple):
            sock.default_value = (*v, 1.0) if len(sock.default_value) == 4 else v
        else:
            self.L.new(v, sock)

    def vscale(self, s, vec=None):
        m = self.N.new("ShaderNodeVectorMath")
        m.operation = "MULTIPLY"
        self.L.new(vec if vec is not None else self.P, m.inputs[0])
        m.inputs[1].default_value = s
        return m.outputs[0]

    def vadd(self, a, off):
        m = self.N.new("ShaderNodeVectorMath")
        m.operation = "ADD"
        self.L.new(a, m.inputs[0])
        m.inputs[1].default_value = off
        return m.outputs[0]

    def noise(self, scale, detail=4.0, rough=0.5, vec=None, distort=0.0, color=False):
        n = self.N.new("ShaderNodeTexNoise")
        n.inputs["Scale"].default_value = scale
        n.inputs["Detail"].default_value = detail
        n.inputs["Roughness"].default_value = rough
        n.inputs["Distortion"].default_value = distort
        self.L.new(vec if vec is not None else self.P, n.inputs["Vector"])
        return n.outputs["Color" if color else "Fac"]

    def voronoi(self, scale, feature="F1", vec=None, rand=1.0, out="Distance"):
        v = self.N.new("ShaderNodeTexVoronoi")
        v.feature = feature
        v.inputs["Scale"].default_value = scale
        if "Randomness" in v.inputs:
            v.inputs["Randomness"].default_value = rand
        self.L.new(vec if vec is not None else self.P, v.inputs["Vector"])
        return v.outputs[out]

    def m(self, op, a, b=None, c=None, clamp=False):
        n = self.N.new("ShaderNodeMath")
        n.operation = op
        n.use_clamp = clamp
        for i, val in enumerate((a, b, c)):
            if val is not None:
                self.put(n.inputs[i], val)
        return n.outputs[0]

    def mr(self, v, a, b, c=0.0, d=1.0, smooth=True):
        n = self.N.new("ShaderNodeMapRange")
        n.interpolation_type = "SMOOTHSTEP" if smooth else "LINEAR"
        n.clamp = True
        n.inputs["From Min"].default_value, n.inputs["From Max"].default_value = a, b
        n.inputs["To Min"].default_value, n.inputs["To Max"].default_value = c, d
        self.put(n.inputs["Value"], v)
        return n.outputs["Result"]

    def mix(self, fac, a, b, blend="MIX"):
        n = self.N.new("ShaderNodeMix")
        n.data_type = "RGBA"
        n.blend_type = blend
        n.clamp_result = True
        self.put(n.inputs[0], fac)
        self.put(n.inputs[6], a)
        self.put(n.inputs[7], b)
        return n.outputs[2]

    def lerp(self, fac, a, b):
        n = self.N.new("ShaderNodeMix")
        n.data_type = "FLOAT"
        self.put(n.inputs[0], fac)
        self.put(n.inputs[2], a)
        self.put(n.inputs[3], b)
        return n.outputs[0]

    def ramp(self, fac, stops):
        r = self.N.new("ShaderNodeValToRGB")
        els = r.color_ramp.elements
        els[0].position, els[0].color = stops[0][0], (*stops[0][1], 1)
        els[1].position, els[1].color = stops[-1][0], (*stops[-1][1], 1)
        for pos, col in stops[1:-1]:
            e = els.new(pos)
            e.color = (*col, 1)
        self.put(r.inputs["Fac"], fac)
        return r.outputs["Color"]

    def is_zone(self, k):
        return self.m("COMPARE", self.zone, float(k), 0.5)

    def edges(self, radius=0.018, lo=0.03, hi=0.16):
        """Rounded-edge mask from the Bevel shader (independent of mesh density, unlike Pointiness)."""
        bv = self.N.new("ShaderNodeBevel")
        bv.samples = 8
        bv.inputs["Radius"].default_value = radius
        d = self.N.new("ShaderNodeVectorMath")
        d.operation = "DOT_PRODUCT"
        self.L.new(bv.outputs["Normal"], d.inputs[0])
        self.L.new(self.geo.outputs["Normal"], d.inputs[1])
        return self.mr(self.m("SUBTRACT", 1.0, d.outputs["Value"]), lo, hi)

    def convex(self, radius=0.018):
        """Worn high edges: bevel deviation where the surface is open (AO high)."""
        if not hasattr(self, "_ao_local"):
            self._ao_local = self.ao(0.05)
        return self.m("MULTIPLY", self.edges(radius), self.mr(self._ao_local, 0.82, 0.97))

    def cavity(self, dist=0.05, lo=0.55, hi=0.9):
        if not hasattr(self, "_ao_local"):
            self._ao_local = self.ao(dist)
        return self.mr(self._ao_local, hi, lo)

    def ao(self, distance=0.12):
        n = self.N.new("ShaderNodeAmbientOcclusion")
        n.samples = 16
        n.inputs["Distance"].default_value = distance
        return n.outputs["AO"]

    def finish(self, color, rough, height, bump_dist=0.02, ao_amount=0.45, ao_dist=0.12, metal=None):
        occl = self.mr(self.ao(ao_dist), 0.0, 1.0, 1.0 - ao_amount, 1.0, smooth=False)
        color = self.mix(1.0, color, self.m("MULTIPLY", occl, 1.0), "MULTIPLY")
        self.L.new(color, self.bsdf.inputs["Base Color"])
        self.put(self.bsdf.inputs["Roughness"], rough)
        self.bsdf.inputs["Specular IOR Level"].default_value = 0.4
        if metal is not None:
            self.put(self.bsdf.inputs["Metallic"], metal)
        b = self.N.new("ShaderNodeBump")
        b.inputs["Strength"].default_value = 1.0
        b.inputs["Distance"].default_value = bump_dist
        self.L.new(height, b.inputs["Height"])
        self.L.new(b.outputs["Normal"], self.bsdf.inputs["Normal"])
        self.color = color


def select(nb, masks, values, kind):
    """Pick per zone: values[0] is the default, then (mask, value) pairs in order."""
    out = values[0]
    for mk, val in zip(masks, values[1:]):
        out = nb.mix(mk, out, val) if kind == "color" else nb.lerp(mk, out, val)
    return out


def earth_layer(nb):
    e = nb.noise(5.0, 8, 0.65)
    col = nb.ramp(e, [(0.32, (0.035, 0.026, 0.019)), (0.55, (0.075, 0.055, 0.038)), (0.72, (0.13, 0.1, 0.07))])
    straw = nb.mr(nb.noise(1.0, 3, 0.5, vec=nb.vscale((30, 30, 6))), 0.66, 0.72)
    col = nb.mix(nb.m("MULTIPLY", straw, 0.6), col, (0.24, 0.2, 0.12))
    h = nb.m("ADD", e, nb.m("MULTIPLY", nb.noise(22.0, 4), 0.5))
    return col, nb.mr(e, 0.3, 0.7, 0.98, 0.9), h


def spear_material():
    mat = bpy.data.materials.new("MAT_TitleRelic_Spear")
    mat.use_nodes = True
    nb = NB(mat)
    m_raw, m_iron, m_cloth, m_earth = (nb.is_zone(k) for k in (1, 2, 3, 4))
    worn = nb.convex(0.02)
    cav = nb.cavity()

    # Weathered shaft: sun-bleached silver-grey grain over old brown, long checking cracks along the grain.
    fibre = nb.noise(1.0, 9, 0.62, vec=nb.vscale((26, 26, 0.9)), distort=0.3)
    fine = nb.noise(1.0, 5, 0.5, vec=nb.vscale((90, 90, 3.5)))
    tone = nb.noise(0.45, 3)
    wood = nb.ramp(fibre, [(0.28, (0.115, 0.104, 0.09)), (0.46, (0.18, 0.168, 0.152)), (0.62, (0.235, 0.224, 0.207)),
                           (0.8, (0.29, 0.28, 0.265))])
    wood = nb.mix(nb.m("MULTIPLY", nb.mr(tone, 0.4, 0.66), 0.5), wood, (0.15, 0.105, 0.07))
    grime = nb.mr(nb.noise(1.0, 3, 0.5, vec=nb.vscale((2.0, 2.0, 0.35))), 0.45, 0.65)
    wood = nb.mix(nb.m("MULTIPLY", grime, 0.45), wood, (0.07, 0.058, 0.047))
    wood = nb.mix(nb.m("MULTIPLY", nb.mr(fine, 0.55, 0.75), 0.22), wood, (0.07, 0.06, 0.05))
    ridged = nb.m("ABSOLUTE", nb.m("SUBTRACT", nb.noise(1.0, 3, 0.45, vec=nb.vscale((11, 11, 0.2))), 0.5))
    crack = nb.m("MULTIPLY", nb.mr(ridged, 0.022, 0.0), nb.mr(nb.noise(0.9, 3), 0.42, 0.58))
    ridged2 = nb.m("ABSOLUTE", nb.m("SUBTRACT", nb.noise(1.0, 2, 0.4, vec=nb.vscale((30, 30, 0.6))), 0.5))
    crack = nb.m("MAXIMUM", crack, nb.m("MULTIPLY", nb.mr(ridged2, 0.02, 0.0), nb.mr(nb.noise(1.7, 3), 0.5, 0.62)))
    wood = nb.mix(crack, wood, (0.022, 0.018, 0.015))
    wet = nb.mr(nb.z, 1.6, 0.05)
    wood = nb.mix(nb.m("MULTIPLY", wet, 0.65), wood, (0.06, 0.047, 0.036))
    # Rust bled from the iron runs down the grain below the band and the ferrule.
    streak = nb.mr(nb.noise(1.0, 5, 0.55, vec=nb.vscale((14, 14, 0.5))), 0.45, 0.7)
    bleed1 = nb.m("MULTIPLY", nb.mr(nb.z, SP_BAND[0] - 1.8, SP_BAND[0] - 0.02), nb.mr(nb.z, SP_BAND[0], SP_BAND[0] - 0.02))
    bleed2 = nb.m("MULTIPLY", nb.mr(nb.z, 1.6, 0.6), nb.mr(nb.z, 0.55, 0.62))
    bleed = nb.m("MULTIPLY", nb.m("MAXIMUM", bleed1, bleed2), streak)
    wood = nb.mix(nb.m("MULTIPLY", bleed, 0.8), wood, (0.17, 0.065, 0.028))
    lich = nb.m("MULTIPLY", nb.mr(nb.voronoi(3.2), 0.14, 0.04), nb.mr(nb.noise(2.0, 3), 0.55, 0.66))
    wood = nb.mix(nb.m("MULTIPLY", lich, 0.7), wood, (0.36, 0.37, 0.31))
    wood = nb.mix(nb.m("MULTIPLY", worn, 0.35), wood, (0.38, 0.365, 0.34))

    # Torn and cut wood: paler, fibrous; greyed where it has stood in the weather.
    rawf = nb.noise(1.0, 8, 0.6, vec=nb.vscale((40, 40, 1.4)), distort=0.4)
    raw = nb.ramp(rawf, [(0.3, (0.13, 0.1, 0.07)), (0.5, (0.27, 0.21, 0.14)), (0.72, (0.4, 0.33, 0.23))])
    raw = nb.mix(nb.m("MULTIPLY", nb.mr(nb.z, 10.2, 11.0), 0.6), raw, (0.3, 0.285, 0.26))
    raw = nb.mix(nb.m("MULTIPLY", nb.mr(nb.z, 9.0, 8.0), 0.45), raw, (0.2, 0.18, 0.15))
    raw = nb.mix(nb.m("MULTIPLY", cav, 0.7), raw, (0.04, 0.03, 0.022))

    # Iron: black scale with brown and orange rust, pits, worn rims.
    ir = nb.noise(7.0, 9, 0.66)
    iron = nb.ramp(ir, [(0.3, (0.02, 0.016, 0.014)), (0.48, (0.045, 0.03, 0.022)), (0.62, (0.095, 0.045, 0.022)),
                        (0.8, (0.17, 0.075, 0.03))])
    bloom = nb.mr(nb.noise(2.2, 5), 0.56, 0.68)
    iron = nb.mix(nb.m("MULTIPLY", bloom, 0.5), iron, (0.2, 0.085, 0.03))
    pits = nb.m("MULTIPLY", nb.mr(nb.voronoi(70.0), 0.0, 0.3, 1.0, 0.0), nb.mr(nb.noise(3.0, 3), 0.42, 0.6))
    iron = nb.mix(nb.m("MULTIPLY", pits, 0.8), iron, (0.015, 0.012, 0.01))
    iron = nb.mix(nb.m("MULTIPLY", worn, 0.7), iron, (0.16, 0.14, 0.12))

    # Red cloth: deep madder red, sun-faded on the outer folds, grimy in the creases.
    ang = nb.m("ARCTAN2", nb.y, nb.x)
    weave = nb.m("MAXIMUM", nb.m("ABSOLUTE", nb.m("SINE", nb.m("MULTIPLY", nb.z, 520.0))),
                 nb.m("ABSOLUTE", nb.m("SINE", nb.m("MULTIPLY", ang, 95.0))))
    cl = nb.noise(4.0, 5, 0.55)
    cloth = nb.ramp(cl, [(0.3, (0.15, 0.01, 0.01)), (0.55, (0.26, 0.016, 0.014)), (0.75, (0.34, 0.03, 0.022))])
    cloth = nb.mix(nb.m("MULTIPLY", nb.mr(nb.noise(1.4, 3), 0.52, 0.7), 0.45), cloth, (0.38, 0.1, 0.075))
    cloth = nb.mix(nb.m("MULTIPLY", cav, 0.75), cloth, (0.05, 0.01, 0.008))
    cloth = nb.mix(nb.m("MULTIPLY", weave, 0.12), cloth, (0.1, 0.008, 0.007))
    cloth = nb.mix(nb.m("MULTIPLY", nb.mr(nb.noise(6.0, 4), 0.62, 0.72), 0.5), cloth, (0.09, 0.05, 0.03))  # dust

    ecol, erough, eh = earth_layer(nb)
    color = select(nb, [m_raw, m_iron, m_cloth, m_earth], [wood, raw, iron, cloth, ecol], "color")
    rough = select(nb, [m_raw, m_iron, m_cloth, m_earth],
                   [nb.m("ADD", 0.8, nb.m("MULTIPLY", fibre, 0.12)), 0.88,
                    nb.lerp(worn, nb.mr(ir, 0.3, 0.8, 0.66, 0.92), 0.55), 0.94, erough], "float")
    h_wood = nb.m("SUBTRACT", nb.m("ADD", nb.m("MULTIPLY", fibre, 0.6), nb.m("MULTIPLY", fine, 0.3)),
                  nb.m("MULTIPLY", crack, 1.6))
    h_raw = nb.m("MULTIPLY", rawf, 1.5)
    h_iron = nb.m("SUBTRACT", nb.m("ADD", nb.m("MULTIPLY", ir, 0.6), nb.m("MULTIPLY", bloom, 0.25)), nb.m("MULTIPLY", pits, 0.7))
    h_cloth = nb.m("ADD", nb.m("MULTIPLY", weave, 0.18), nb.m("MULTIPLY", cl, 0.45))
    height = select(nb, [m_raw, m_iron, m_cloth, m_earth], [h_wood, h_raw, h_iron, h_cloth, eh], "float")
    nb.finish(color, rough, height, bump_dist=0.018)
    return mat


def jian_material():
    mat = bpy.data.materials.new("MAT_TitleRelic_Jian")
    mat.use_nodes = True
    nb = NB(mat)
    m_bronze, m_cord, m_tassel, m_earth = (nb.is_zone(k) for k in (1, 2, 3, 4))
    worn = nb.convex(0.016)
    cav = nb.cavity()

    # Rusted blade: near-black corrosion under brown and orange rust, pitting, run-down streaks,
    # and dull steel where the ridge and flats have been scoured.
    rb = nb.noise(3.2, 10, 0.66)
    rust = nb.ramp(rb, [(0.3, (0.022, 0.016, 0.013)), (0.45, (0.06, 0.032, 0.02)), (0.58, (0.15, 0.064, 0.026)),
                        (0.76, (0.27, 0.12, 0.042))])
    bloom = nb.mr(nb.noise(1.1, 6, 0.6), 0.56, 0.7)
    rust = nb.mix(nb.m("MULTIPLY", bloom, 0.55), rust, (0.34, 0.14, 0.04))
    pitv = nb.voronoi(55.0)
    pits = nb.m("MULTIPLY", nb.mr(pitv, 0.0, 0.3, 1.0, 0.0), nb.mr(nb.noise(1.8, 3), 0.4, 0.62))
    rust = nb.mix(nb.m("MULTIPLY", pits, 0.85), rust, (0.014, 0.01, 0.008))
    streak = nb.mr(nb.noise(1.0, 5, 0.55, vec=nb.vscale((18, 18, 0.45))), 0.5, 0.72)
    rust = nb.mix(nb.m("MULTIPLY", streak, 0.45), rust, (0.04, 0.025, 0.018))
    ridge = nb.m("MULTIPLY", nb.mr(nb.m("ABSOLUTE", nb.x), 0.045, 0.0), nb.mr(nb.noise(2.5, 6), 0.45, 0.6))
    steel = nb.m("MAXIMUM", nb.m("MULTIPLY", nb.mr(nb.noise(6.0, 8, 0.6), 0.65, 0.72), nb.mr(nb.z, 0.5, 1.5)), ridge)
    rust = nb.mix(nb.m("MULTIPLY", steel, 0.75), rust, (0.3, 0.285, 0.27))
    rust = nb.mix(nb.m("MULTIPLY", nb.mr(nb.z, 0.9, 0.0), 0.7), rust, (0.065, 0.045, 0.03))
    rust = nb.mix(nb.m("MULTIPLY", worn, 0.5), rust, (0.035, 0.022, 0.015))

    # Aged dark bronze (no verdigris): brown body, near-black recesses, rims burnished by handling.
    bz = nb.noise(5.0, 7, 0.6)
    bronze = nb.ramp(bz, [(0.3, (0.045, 0.028, 0.016)), (0.55, (0.1, 0.06, 0.028)), (0.75, (0.16, 0.1, 0.045))])
    bronze = nb.mix(nb.m("MULTIPLY", nb.mr(nb.noise(1.6, 4), 0.5, 0.66), 0.6), bronze, (0.035, 0.026, 0.02))
    bronze = nb.mix(nb.m("MULTIPLY", worn, 0.9), bronze, (0.6, 0.41, 0.19))
    bronze = nb.mix(nb.m("MULTIPLY", cav, 0.85), bronze, (0.016, 0.011, 0.008))
    bronze = nb.mix(nb.m("MULTIPLY", nb.mr(nb.noise(3.0, 4), 0.6, 0.7), 0.5), bronze, (0.09, 0.07, 0.05))  # dust

    # Cord wrap: one tight helix of twisted cord, each turn a raised round with diagonal strands,
    # frayed open in a patch to the wood core.
    ang = nb.m("DIVIDE", nb.m("ARCTAN2", nb.y, nb.x), TAU)
    pz = nb.m("ADD", nb.m("DIVIDE", nb.z, 0.058), ang)
    cords = nb.m("POWER", nb.m("SINE", nb.m("MULTIPLY", nb.m("FRACT", pz), math.pi)), 0.45)
    twist = nb.m("SINE", nb.m("MULTIPLY", nb.m("SUBTRACT", nb.m("MULTIPLY", pz, 3.0), nb.m("MULTIPLY", ang, 34.0)), TAU))
    cords = nb.m("MULTIPLY", cords, nb.m("ADD", 0.85, nb.m("MULTIPLY", twist, 0.15)))
    fibres = nb.noise(1.0, 4, 0.5, vec=nb.vscale((120, 120, 120)))
    fray = nb.m("MULTIPLY", nb.mr(nb.noise(2.4, 5, 0.6), 0.64, 0.67), nb.mr(nb.z, 6.9, 7.3))
    cord_col = nb.mix(cords, (0.008, 0.006, 0.005), (0.055, 0.04, 0.03))
    cord_col = nb.mix(nb.m("MULTIPLY", nb.mr(nb.noise(1.2, 3), 0.5, 0.7), 0.4), cord_col, (0.09, 0.07, 0.05))
    core = nb.ramp(nb.noise(1.0, 6, 0.6, vec=nb.vscale((30, 30, 1.2))), [(0.3, (0.025, 0.019, 0.013)), (0.7, (0.075, 0.056, 0.038))])
    cord_col = nb.mix(fray, cord_col, core)

    # Tassel silk: faded dark red, paler toward the ends, dusty.
    ts = nb.noise(1.0, 5, 0.5, vec=nb.vscale((70, 70, 3)))
    tassel = nb.ramp(ts, [(0.3, (0.08, 0.012, 0.011)), (0.7, (0.2, 0.026, 0.022))])
    tassel = nb.mix(nb.m("MULTIPLY", nb.mr(nb.z, 7.7, 7.15), 0.5), tassel, (0.28, 0.12, 0.085))
    tassel = nb.mix(nb.m("MULTIPLY", cav, 0.6), tassel, (0.03, 0.008, 0.007))

    ecol, erough, eh = earth_layer(nb)
    color = select(nb, [m_bronze, m_cord, m_tassel, m_earth], [rust, bronze, cord_col, tassel, ecol], "color")
    rough = select(nb, [m_bronze, m_cord, m_tassel, m_earth],
                   [nb.lerp(steel, nb.mr(rb, 0.3, 0.75, 0.68, 0.92), 0.45),
                    nb.lerp(worn, nb.mr(bz, 0.3, 0.8, 0.42, 0.62), 0.28), 0.9, 0.9, erough], "float")
    patina = nb.mr(nb.noise(1.6, 4), 0.5, 0.66)
    metal = select(nb, [m_bronze, m_cord, m_tassel, m_earth],
                   [nb.m("MULTIPLY", steel, 0.75), nb.lerp(worn, nb.lerp(patina, 0.5, 0.15), 1.0), 0.0, 0.0, 0.0], "float")
    h_rust = nb.m("SUBTRACT", nb.m("ADD", nb.m("MULTIPLY", rb, 0.45), nb.m("MULTIPLY", bloom, 0.35)), nb.m("MULTIPLY", pits, 0.9))
    casting = nb.m("MULTIPLY", nb.mr(nb.voronoi(150.0), 0.0, 0.16, -0.25, 0.0), nb.mr(nb.noise(2.0, 3), 0.5, 0.62))
    h_bronze = nb.m("ADD", nb.m("MULTIPLY", bz, 0.3), casting)
    h_cord = nb.lerp(fray, nb.m("ADD", nb.m("MULTIPLY", cords, 1.4), nb.m("MULTIPLY", fibres, 0.25)), nb.m("MULTIPLY", fibres, 0.3))
    h_tassel = nb.m("MULTIPLY", ts, 0.8)
    height = select(nb, [m_bronze, m_cord, m_tassel, m_earth], [h_rust, h_bronze, h_cord, h_tassel, eh], "float")
    nb.finish(color, rough, height, bump_dist=0.014, metal=metal)
    return mat


# ================================================================ finish, bake, export
def set_colorspace(img, name):
    try:
        img.colorspace_settings.name = name
    except TypeError:
        alt = {"sRGB": "sRGB", "Non-Color": "Non-Color"}[name]
        items = [i.identifier for i in img.colorspace_settings.bl_rna.properties["name"].enum_items]
        img.colorspace_settings.name = next(i for i in items if alt.lower().split("-")[0] in i.lower())


def uv_unwrap(obj):
    """Keep the lofts' unrolled UVs, smart-project only the caps and blobs, then give every island the same
    texel density and pack them concave."""
    me = obj.data
    flags = [0.0] * len(me.polygons)
    me.attributes["uvset"].data.foreach_get("value", flags)
    for poly, f in zip(me.polygons, flags):
        poly.select = f < 0.5
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_mode(type="FACE")
    bpy.ops.uv.smart_project(angle_limit=math.radians(55), island_margin=0.002, area_weight=0.0, scale_to_bounds=False)
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    try:
        bpy.ops.uv.pack_islands(rotate=True, margin=0.003, shape_method="CONCAVE")
    except TypeError:
        bpy.ops.uv.pack_islands(rotate=True, margin=0.003)
    bpy.ops.object.mode_set(mode="OBJECT")
    # pack efficiency: share of the square covered by UV triangles
    bm = bmesh.new()
    bm.from_mesh(me)
    uv = bm.loops.layers.uv.active
    area = 0.0
    for f in bm.faces:
        pts = [lp[uv].uv for lp in f.loops]
        for k in range(1, len(pts) - 1):
            area += abs((pts[k] - pts[0]).cross(pts[k + 1] - pts[0])) / 2
    bm.free()
    return area


def bounds(obj):
    bb = [obj.matrix_world @ Vector(c) for c in obj.bound_box]
    lo = [min(v[i] for v in bb) for i in range(3)]
    hi = [max(v[i] for v in bb) for i in range(3)]
    return lo, hi


def to_roblox(v):
    return [round(-v[0], 4), round(v[2], 4), round(v[1], 4)]


def bake_and_export(obj, mat, name):
    tex = name.replace("SM_", "T_")
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    bake = scene.render.bake
    bake.margin = 16
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    baked = {}
    metal_link = bsdf.inputs["Metallic"].links
    passes = [("EMIT", "Color", "sRGB", 16), ("ROUGHNESS", "Roughness", "Non-Color", 1), ("NORMAL", "Normal", "Non-Color", 8)]
    if metal_link:
        passes.append(("EMIT", "Metalness", "Non-Color", 4))
    for kind, label, cs, samples in passes:
        img = bpy.data.images.new(f"{tex}_{label}", args.size, args.size, alpha=False, float_buffer=False)
        set_colorspace(img, cs)
        node = nt.nodes.new("ShaderNodeTexImage")
        node.image = img
        nt.nodes.active = node
        scene.cycles.samples = samples
        link = None
        if kind == "EMIT":  # base colour through an Emission shader, so no lighting or metal gets in
            emit = nt.nodes.new("ShaderNodeEmission")
            nt.links.new(nb_color(mat) if label == "Color" else metal_link[0].from_socket, emit.inputs["Color"])
            link = nt.links.new(emit.outputs["Emission"], out.inputs["Surface"])
            bpy.ops.object.bake(type="EMIT", margin=16, use_clear=True)
            nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
            nt.nodes.remove(emit)
        elif kind == "NORMAL":
            bake.normal_space = "TANGENT"
            bpy.ops.object.bake(type="NORMAL", normal_space="TANGENT", margin=16, use_clear=True)
        else:
            bpy.ops.object.bake(type=kind, margin=16, use_clear=True)
        path = os.path.abspath(os.path.join(args.out, f"{tex}_{label}.png"))
        img.filepath_raw = path
        img.file_format = "PNG"
        img.save()
        nt.nodes.remove(node)
        baked[label] = img
        print("BAKED", path, flush=True)

    bmat = bpy.data.materials.new(f"MAT_{name[3:]}_Baked")
    bmat.use_nodes = True
    n2 = bmat.node_tree
    b2 = next(n for n in n2.nodes if n.type == "BSDF_PRINCIPLED")
    tc, tr, tn = (n2.nodes.new("ShaderNodeTexImage") for _ in range(3))
    tc.image, tr.image, tn.image = baked["Color"], baked["Roughness"], baked["Normal"]
    nm = n2.nodes.new("ShaderNodeNormalMap")
    n2.links.new(tc.outputs["Color"], b2.inputs["Base Color"])
    n2.links.new(tr.outputs["Color"], b2.inputs["Roughness"])
    n2.links.new(tn.outputs["Color"], nm.inputs["Color"])
    n2.links.new(nm.outputs["Normal"], b2.inputs["Normal"])
    b2.inputs["Specular IOR Level"].default_value = 0.4
    if "Metalness" in baked:
        tm = n2.nodes.new("ShaderNodeTexImage")
        tm.image = baked["Metalness"]
        n2.links.new(tm.outputs["Color"], b2.inputs["Metallic"])
    obj.data.materials.clear()
    obj.data.materials.append(bmat)

    glb = os.path.abspath(os.path.join(args.out, f"{name}.glb"))
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=glb, export_format="GLB", use_selection=True, export_apply=True,
                              export_materials="PLACEHOLDER", export_yup=True)
    print("EXPORTED", glb, flush=True)
    return glb, sorted(baked)


def nb_color(mat):
    """The colour socket feeding the Principled base colour (after AO), for the Emit bake."""
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    return bsdf.inputs["Base Color"].links[0].from_socket


def reimport_check(glb):
    """Re-import the GLB into a scratch collection and report its triangles and height (studs)."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=glb)
    new = [o for o in bpy.data.objects if o not in before]
    meshes = [o for o in new if o.type == "MESH"]
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in meshes)
    lo, hi = bounds(meshes[0])
    for o in new:
        bpy.data.objects.remove(o, do_unlink=True)
    return {"tris": tris, "height": hi[2] - lo[2], "min_z": lo[2], "max_z": hi[2]}


# ================================================================ previews
def preview_world():
    world = bpy.data.worlds.new("WLD_TitleDusk")
    scene.world = world
    world.use_nodes = True
    wn = world.node_tree
    bg = next(n for n in wn.nodes if n.type == "BACKGROUND")
    mapping = None
    hdri_az = 0.0
    if os.path.exists(args.hdri):
        env = wn.nodes.new("ShaderNodeTexEnvironment")
        env.image = bpy.data.images.load(os.path.abspath(args.hdri))
        mapping = wn.nodes.new("ShaderNodeMapping")
        tc = wn.nodes.new("ShaderNodeTexCoord")
        wn.links.new(tc.outputs["Generated"], mapping.inputs["Vector"])
        wn.links.new(mapping.outputs["Vector"], env.inputs["Vector"])
        wn.links.new(env.outputs["Color"], bg.inputs["Color"])
        # Find the HDRI's sun (its brightest pixel) so the shots can turn it to match the lamp.
        w, h = env.image.size
        px = np.empty(w * h * 4, dtype=np.float32)
        env.image.pixels.foreach_get(px)
        lum = px.reshape(h, w, 4)[..., :3].sum(axis=2)
        row, col = np.unravel_index(int(np.argmax(lum)), lum.shape)
        u = (col + 0.5) / w
        hdri_az = (0.5 - u) * TAU        # Blender equirect: u = 0.5 - atan2(d.y, d.x) / 2pi
        print("HDRI sun", round(math.degrees(hdri_az), 1), "deg az,", round(((row + 0.5) / h - 0.5) * 180, 1), "deg el")
    bg.inputs["Strength"].default_value = 0.6
    ground = bpy.data.objects.new("SM_PreviewGround", bpy.data.meshes.new("SM_PreviewGround"))
    gb = bmesh.new()
    bmesh.ops.create_grid(gb, x_segments=1, y_segments=1, size=400)
    gb.to_mesh(ground.data)
    gb.free()
    COL["COL_Reference"].objects.link(ground)
    gm = bpy.data.materials.new("MAT_PreviewGround")
    gm.use_nodes = True
    gnb = gm.node_tree
    gbsdf = next(n for n in gnb.nodes if n.type == "BSDF_PRINCIPLED")
    nz = gnb.nodes.new("ShaderNodeTexNoise")
    nz.inputs["Scale"].default_value = 0.8
    rp = gnb.nodes.new("ShaderNodeValToRGB")
    rp.color_ramp.elements[0].color = (0.05, 0.045, 0.025, 1)
    rp.color_ramp.elements[1].color = (0.11, 0.09, 0.045, 1)
    gnb.links.new(nz.outputs["Fac"], rp.inputs["Fac"])
    gnb.links.new(rp.outputs["Color"], gbsdf.inputs["Base Color"])
    gbsdf.inputs["Roughness"].default_value = 1.0
    ground.data.materials.append(gm)
    sun = bpy.data.objects.new("LGT_Sun", bpy.data.lights.new("LGT_Sun", "SUN"))
    COL["COL_Camera"].objects.link(sun)
    sun.data.angle = math.radians(1.2)
    cam = bpy.data.objects.new("CAM_Relic", bpy.data.cameras.new("CAM_Relic"))
    COL["COL_Camera"].objects.link(cam)
    scene.camera = cam
    return sun, cam, bg, (mapping, hdri_az)


def shot(sun, cam, bg, path, cam_loc, target, fov_v, sun_az, sun_el, energy, color, world, res=(800, 1200)):
    sun_vec = Vector((math.cos(math.radians(sun_el)) * math.cos(math.radians(sun_az)),
                      math.cos(math.radians(sun_el)) * math.sin(math.radians(sun_az)),
                      math.sin(math.radians(sun_el))))
    sun.rotation_euler = (-sun_vec).to_track_quat("-Z", "Y").to_euler()
    sun.data.energy = energy
    sun.data.color = color
    mapping, hdri_az = HDRI
    if mapping is not None:   # turn the sky so its sun sits behind the lamp
        mapping.inputs["Rotation"].default_value = (0.0, 0.0, hdri_az - math.radians(sun_az))
    bg.inputs["Strength"].default_value = world
    cam.location = cam_loc
    cam.rotation_euler = (Vector(target) - Vector(cam_loc)).to_track_quat("-Z", "Y").to_euler()
    cam.data.sensor_fit = "VERTICAL"
    cam.data.angle_y = math.radians(fov_v)
    r = scene.render
    r.engine = "CYCLES"
    scene.cycles.device = "CPU"
    r.resolution_x, r.resolution_y = res
    r.resolution_percentage = 100
    r.image_settings.file_format = "PNG"
    scene.cycles.samples = args.samples
    scene.cycles.use_denoising = True
    scene.view_settings.view_transform = "AgX"
    r.filepath = os.path.abspath(path)
    bpy.ops.render.render(write_still=True)
    print("RENDERED", r.filepath, flush=True)
    return r.filepath


def contact_sheet(paths, out_jpg):
    imgs = [bpy.data.images.load(p) for p in paths]
    arrs = []
    for im in imgs:
        w, h = im.size
        a = np.empty(w * h * 4, dtype=np.float32)
        im.pixels.foreach_get(a)
        arrs.append(a.reshape(h, w, 4))
    hmax = max(a.shape[0] for a in arrs)
    gap = np.ones((hmax, 6, 4), dtype=np.float32) * 0.08
    row = []
    for i, a in enumerate(arrs):
        if a.shape[0] < hmax:
            pad = np.zeros((hmax - a.shape[0], a.shape[1], 4), dtype=np.float32)
            a = np.concatenate([pad, a], axis=0)
        row.append(a)
        if i < len(arrs) - 1:
            row.append(gap)
    sheet = np.concatenate(row, axis=1)
    sheet[..., 3] = 1.0
    h, w = sheet.shape[:2]
    out = bpy.data.images.new("CONTACT", w, h, alpha=False, float_buffer=False)
    out.colorspace_settings.name = imgs[0].colorspace_settings.name
    out.pixels.foreach_set(sheet.ravel())
    out.filepath_raw = os.path.abspath(out_jpg)
    out.file_format = "JPEG"
    try:
        out.save(quality=90)
    except TypeError:
        out.save()
    print("SHEET", out.filepath_raw, flush=True)


# ================================================================ run
os.makedirs(args.out, exist_ok=True)
os.makedirs(args.preview, exist_ok=True)
os.makedirs(args.captures, exist_ok=True)
built = {}
for which in ("spear", "jian"):
    if args.only and args.only != which:
        continue
    name = "SM_TitleRelic_Spear" if which == "spear" else "SM_TitleRelic_Jian"
    parts, knot = build_spear() if which == "spear" else build_jian()
    report = {p.name: sum(len(f.vertices) - 2 for f in p.data.polygons) for p in parts}
    obj = join(parts, name)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.remove_doubles(threshold=0.0001)
    bpy.ops.mesh.delete_loose()
    bpy.ops.object.mode_set(mode="OBJECT")
    nsharp = shade(obj, {0: 30.0, 1: 40.0, 2: 40.0, 3: 50.0, 4: 60.0} if which == "spear" else
                   {0: 14.0, 1: 40.0, 2: 45.0, 3: 60.0, 4: 60.0})
    tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
    lo, hi = bounds(obj)
    info = {"tris": tris, "parts": report, "sharp_edges": nsharp, "min": lo, "max": hi,
            "size": [h - l for h, l in zip(hi, lo)], "centre": [(h + l) / 2 for h, l in zip(hi, lo)]}
    if knot is not None:
        info["knot"] = list(knot)
        empty = bpy.data.objects.new("EMPTY_RibbonKnot", None)
        empty.location = knot
        empty.empty_display_size = 0.15
        COL["COL_Geo"].objects.link(empty)
    print("RELIC", name, json.dumps({k: info[k] for k in ("tris", "parts", "size", "min", "max")}), flush=True)
    if tris > TRI_CAP:
        raise SystemExit(f"{name} has {tris} tris, over the {TRI_CAP} sub-mesh cap")
    info["uv_coverage"] = round(uv_unwrap(obj), 3)
    print("UV coverage", info["uv_coverage"], flush=True)
    mat = spear_material() if which == "spear" else jian_material()
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    if not args.look_only:
        glb, maps = bake_and_export(obj, mat, name)
        info["maps"] = maps
        info["reimport"] = reimport_check(glb)
        info["roblox"] = {"size": [round(info["size"][0], 4), round(info["size"][2], 4), round(info["size"][1], 4)],
                          "centre": to_roblox(info["centre"])}
        if knot is not None:
            info["roblox"]["knot"] = to_roblox(knot)
        info["blender"] = bpy.app.version_string
        with open(os.path.join(args.out, f"{name}.json"), "w") as handle:
            json.dump(info, handle, indent=1)
    built[which] = (obj, info)
    obj.hide_render = True

sun, cam, bg, HDRI = preview_world()
for which, (obj, info) in built.items():
    obj.hide_render = False
    for other, (o2, _) in built.items():
        if other != which:
            o2.hide_render = True
    top = info["max"][2]
    mid = Vector((0, 0, top * 0.48))
    tag = "look" if args.look_only else "render"
    warm = (1.0, 0.62, 0.36)
    shots = []
    # Lit three-quarter: the sun low behind the camera's left shoulder.
    shots.append(shot(sun, cam, bg, os.path.join(args.preview, f"{which}_three_quarter.png"),
                      mid + Vector((-13.5, -15.0, 1.2)) * (top / 11.0), mid, 44, -150, 18, 2.4, warm, 0.42))
    # Title dusk: sun behind the relic and left of the view, 6 degrees up; mostly backlit with a warm rim.
    shots.append(shot(sun, cam, bg, os.path.join(args.preview, f"{which}_backlit.png"),
                      mid + Vector((2.0, -19.0, -2.5)) * (top / 11.0), mid + Vector((0, 0, 0.8)), 42, 125, 6, 4.2, warm, 0.5))
    # Close detail: the break and knot on the spear, the hilt on the jian.
    focus = Vector((0, 0, top - (0.9 if which == "spear" else 1.5)))
    shots.append(shot(sun, cam, bg, os.path.join(args.preview, f"{which}_detail.png"),
                      focus + Vector((-2.6, -3.2, 0.6)), focus, 38, -150, 22, 2.4, warm, 0.45))
    contact_sheet(shots, os.path.join(args.captures if not args.look_only else args.preview,
                                      f"2026-12-05_relic_{which}_{tag}.jpg"))
print("DONE", flush=True)
