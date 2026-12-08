"""Storm Crown gate (kit_03, Reference Analysis E): the forged-iron banner hook, its own kit prop StormCrown_BannerHook.

  blender -b --python-exit-code 1 -P tools/blender/landmarks/storm_crown_hook.py -- [out_dir]
  default out_dir: work/storm-crown/hook      env: HOOK_MODE=geo|clay|bake (default geo)

  geo   LOW + HIGH, every measured number printed and written to hook_geo_checks.json, and hook_geo.blend. No render, no
        bake: safe outside heavy.lock.
  clay  geo, then 768 px Cycles check renders of the HIGH (heavy.lock): front orthographic; plate-matched (orthographic
        along the solved plate camera's axis, scaled and anchored to crop_hook.png; the camera looks from +Y, so +X, the
        arm, runs to the image's left as on the plate, no mirror) with a silhouette IoU on the arm and J against the plate's
        dark-iron mask; three-quarter perspective; a sheet beside crop_hook.png.
  bake  geo, then normal + AO-in-colour + roughness + metal at 2048 through vesp_bake (G.finish): GLB, maps, baked
        renders, manifest.json in out_dir (heavy.lock). Point out_dir at assets/source/landmarks/storm_crown_kit only
        after the clay round is approved.

Reference: outputs/boss-integration-2026-12-03/wyrm-apex/inspiration/kit/kit_03_crown_gate.jpg (both hooks), the crop
work/storm-crown/refanalysis/crop_hook.png (about 70.8 px per stud: the backplate is 425 px tall there), and
assets/source/landmarks/storm_crown_kit/REFERENCE_ANALYSIS.md section E. Sizes are in PARTS below; each says where it came
from. What the plate shows:
  a tall flat backplate with slightly rounded corners and three domed rivets on its centre line; a square forged bar,
  chamfered, leaving the plate a third of the way down, bent down onto the plate as a flat tang that the middle rivet
  holds, thickened where it meets the plate; the bar runs ALONG the pier face (parallel to the wall) and rises toward its
  outer end; a wrapped collar near the end, from which a J of thinner square stock drops on the outer side, rounds under
  and rises on the wall side, open to the sky; a small knob finishing the bar's end. Dark forged iron, no rust, no green.
Units studs, Z up. Pivot: the centre of the backplate's back face, which touches the wall. The wall is the plane y = 0 with
the stone behind it (y < 0); the plate is 0 <= y <= 0.3. The bar runs along +X, standing off the wall by the plate, and
the J hangs under its +X end. One handed version: the gate script mirrors and places it.
Materials: one role, Iron. HIGH = LOW cut to 0.04-stud edges with hammer dents, pits and a slight forging wave. Bake base
is Poly Haven metal_plate_02 (CC0, Vesp_Iron) taken to grey (luminance only) at #2e2e2f, metal 0.6, roughness about 0.5.
Never decimated; one sub-mesh, far under the 17.5k cap.
"""
import json
import math
import os
import sys
import time
from itertools import product
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent))
sys.path.insert(0, str(HERE.parent / "vesperhold"))
import bmesh  # noqa: E402
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402

import vesperhold_figures as FG  # noqa: E402
import vesperhold_gargoyles as G  # noqa: E402
from lobby_kit_geo import Mesh  # noqa: E402
from vesperhold_figures import log  # noqa: E402

ROOT = HERE.parents[2]
NAME = "StormCrown_BannerHook"
ROLE = "Iron"
BUILDER = "tools/blender/landmarks/storm_crown_hook.py (win, forged iron bracket: chamfered square-stock sweeps, hammered HIGH, Cycles bake)"
CROP = ROOT / "work/storm-crown/refanalysis/crop_hook.png"
PLATE_CAMERA = ROOT / "work/storm-crown/refanalysis/plate_camera.json"

# Every size the gate script may need, in studs. "crop" = measured on crop_hook.png at 70.8 px per stud.
PARTS = {
    "name": NAME,
    "role": ROLE,
    "pivot": "centre of the backplate's back face (wall contact) at the origin; wall = plane y 0, stone at y < 0",
    "axes": "bar along +X parallel to the wall; plate face normal +Y; Z up",
    "plate": {"h": 6.0, "w": 1.4, "t": 0.3, "corner_r": 0.16, "chamfer": 0.05},  # brief; crop 425 x ~85 px
    # crop: rivet heads at 0.11, 0.55 and 0.86 of the plate's height from its top; the middle one holds the tang
    "rivets": {"z": [2.34, -0.30, -2.16], "r": 0.2, "dome": 0.13, "segs": 16, "sink": 0.04},
    "bar": {
        "z_wall": 0.98,  # centreline height at the plate centre: crop 0.34 of the plate down from its top
        "reach": 7.05,  # plate centre to the knob tip along X: crop 490-500 px (1.17 x the plate's height)
        "rise_deg": 12.0,  # outer end HIGHER: crop 10.5-12 deg in the image, and the solved camera tilts a level bar here
        # 0.8 deg the other way; 12 gave the best silhouette fit (11 sat 8 px low at the end)
        "w_wall": 0.5, "w_tip": 0.4,  # square stock, tapering a little; crop 0.47 at the wall, 0.40 near the end
        "chamfer_frac": 0.14,  # of the section: 0.07 at the wall
        "sink": 0.02,  # the bar's and tang's back faces sit this far into the plate: no coplanar faces, no gap
        "bend_r": 0.32,  # centreline radius of the bend down into the tang
        "weld": {"len": 0.45, "swell": 1.15},  # the thicker collar where the bar meets the plate
    },
    "tang": {"z_bottom": -0.62, "w": 0.44, "t": 0.14},  # crop: a flat strap down the plate to the middle rivet
    "scroll": {
        "stem_from_tip": 0.61,  # crop: the J leaves the bar 0.61 in from the knob tip
        "centre_from_tip": 0.75, "r": 0.47,  # crop: loop 1.16 wide outside, centre 0.75 in from the tip
        "drop": 1.1,  # bar centreline to loop centre; 1.2 hung 14 px low against the plate's loop
        "stock": 0.28, "stock_tip": 0.2,  # same square stock as the bar, thinner, tapering to the tip
        "tip_in": 0.06, "tip_rise": 0.42,  # crop: the wall-side arm rises 0.42 over the loop centre, curling in a little
        "wrap_back": 0.2, "wrap_up": 0.32,  # the J's stock starts over the bar's top and wraps down: the plate's knuckle
    },
    "j_collar": {"from_tip": [0.89, 0.51], "swell": 1.35},  # crop: a wrapped collar where the J leaves the bar
    "knob": {"len": 0.34, "swell": 1.12},  # a small ball finial finishing the bar
    "pier_arris_x": 1.58,  # crop: the pier's corner is 1.58 from the plate centre toward the arm (arm overhangs it)
    "budget_tris": [1500, 3000], "sub_mesh_cap": 17500, "maps": 2048,
    "colour_hex": "#2e2e2f", "roughness": 0.5, "metal": 0.6,
    "plate_match": {"crop_px": 660, "anchor_px": [557, 362], "px_per_stud": 70.8, "arm_region_max_x_px": 500,
                    "mask_lum": 0.22},
}
PL, RV, B, TG, J = PARTS["plate"], PARTS["rivets"], PARTS["bar"], PARTS["tang"], PARTS["scroll"]
RISE = math.radians(B["rise_deg"])
DIR = Vector((math.cos(RISE), 0.0, math.sin(RISE)))
Y_BACK = PL["t"] - B["sink"]  # back face of the bar and tang
Y_BAR = Y_BACK + B["w_wall"] / 2  # bar centreline (constant)
Y_TANG = Y_BACK + TG["t"] / 2
HI = {"edge": 0.04, "dent_cell": 0.2, "dent_depth": 0.014, "pit_depth": 0.006, "wave": 0.008}

if bpy.app.version[:2] != (5, 3):
    raise SystemExit(f"storm_crown_hook.py was written for Blender 5.3, not {bpy.app.version_string}")


def bar_z(x):
    return B["z_wall"] + x * math.tan(RISE)


def bar_w(x):
    return B["w_wall"] + (B["w_tip"] - B["w_wall"]) * x / B["reach"]


def smooth(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)


def chamfer_sq(c):
    """Unit square section (side 1) with chamfered corners, c of the side."""
    h = 0.5
    return [(h, -h + c), (h, h - c), (h - c, h), (-h + c, h), (-h, h - c), (-h, -h + c), (-h + c, -h), (h - c, -h)]


def bez(p0, p1, p2, p3, n):
    """n points of a cubic Bezier, p0 excluded, p3 included."""
    out = []
    for i in range(1, n + 1):
        t = i / n
        out.append(p0 * (1 - t) ** 3 + p1 * (3 * t * (1 - t) ** 2) + p2 * (3 * t * t * (1 - t)) + p3 * t ** 3)
    return out


# ---------------------------------------------------------------------------------------------------------- builders
def loft(m, rings, cap0=True, cap1=True):
    """Quads between consecutive rings (equal counts) and n-gon caps, all on shared vertices: closed and welded."""
    V = [[m.bm.verts.new(Vector(p)) for p in r] for r in rings]
    n = len(V[0])
    for a, b in zip(V, V[1:]):
        for j in range(n):
            m._face([a[j], a[(j + 1) % n], b[(j + 1) % n], b[j]])
    if cap0:
        m._face(list(reversed(V[0])))
    if cap1:
        m._face(V[-1])


def sweep(m, path, sx, sy, prof, cap0=True, cap1=True):
    """Section prof swept along a path lying (nearly) in the XZ plane: section x runs in that plane across the path,
    section y along +Y (the wall normal); per-point scales sx, sy. Returns [(point, side, normal, ring)]."""
    up = Vector((0.0, 1.0, 0.0))
    rings, info = [], []
    for k, p in enumerate(path):
        a, b = path[max(k - 1, 0)], path[min(k + 1, len(path) - 1)]
        t = (b - a).normalized()
        side = t.cross(up).normalized()
        nr = side.cross(t).normalized()
        ring = [p + side * (x * sx[k]) + nr * (y * sy[k]) for x, y in prof]
        rings.append(ring)
        info.append((p, side, nr, ring))
    loft(m, rings, cap0, cap1)
    return info


def rrect(hw, hh, r, n=5):
    pts = []
    for cx, cz, a0 in ((hw - r, hh - r, 0), (-hw + r, hh - r, 90), (-hw + r, -hh + r, 180), (hw - r, -hh + r, 270)):
        for i in range(n + 1):
            a = math.radians(a0 + 90 * i / n)
            pts.append((cx + r * math.cos(a), cz + r * math.sin(a)))
    return pts


def build_plate(m):
    hw, hh, r, t, c = PL["w"] / 2, PL["h"] / 2, PL["corner_r"], PL["t"], PL["chamfer"]
    outer, inner = rrect(hw, hh, r), rrect(hw - c, hh - c, r - c)
    loft(m, [[(x, 0.0, z) for x, z in outer], [(x, t - c, z) for x, z in outer], [(x, t, z) for x, z in inner]])


def build_rivet(m, z, y_face):
    r, h, s, n = RV["r"], RV["dome"], RV["sink"], RV["segs"]
    prof = [(r, -s), (r, 0.0), (0.96 * r, 0.3 * h), (0.83 * r, 0.6 * h), (0.6 * r, 0.85 * h), (0.3 * r, 0.98 * h)]
    rings = [[(rr * math.cos(2 * math.pi * j / n), y_face + hh, z + rr * math.sin(2 * math.pi * j / n)) for j in range(n)]
             for rr, hh in prof]
    loft(m, rings)


def build_bar(m, meta):
    """Tang (flat on the plate, rounded bottom) -> bend -> straight rising bar with the weld swell, the J collar and the
    knob. One welded tube."""
    pts, sx, sy = [], [], []

    def add(p, a, b):
        pts.append(Vector(p))
        sx.append(a)
        sy.append(b)

    tb, tw, tt, rb = TG["z_bottom"], TG["w"], TG["t"], B["bend_r"]
    z0 = B["z_wall"] - rb
    for dz, f in ((0.0, 0.5), (0.05, 0.78), (0.12, 0.93), (0.22, 1.0)):  # rounded strap end
        add((0.0, Y_TANG, tb + dz), tw * f, tt)
    add((0.0, Y_TANG, (tb + 0.22 + z0) / 2), tw, tt)
    add((0.0, Y_TANG, z0), tw, tt)
    p0, p3 = Vector((0.0, Y_TANG, z0)), Vector((rb, Y_BAR, bar_z(rb)))
    k = 0.55 * rb
    sw = B["weld"]["swell"]
    w_end = bar_w(rb) * sw
    for i, p in enumerate(bez(p0, p0 + Vector((0, 0, k)), p3 - DIR * k, p3, 8)):
        s = smooth((i + 1) / 8)
        add(p, tw + (w_end - tw) * s, tt + (w_end - tt) * s)
    R, wl = B["reach"], B["weld"]["len"]
    c0, c1 = PARTS["j_collar"]["from_tip"]
    js, ks = PARTS["j_collar"]["swell"], PARTS["knob"]["swell"]
    kl = PARTS["knob"]["len"]
    stations = [(rb + 0.6 * wl, sw), (rb + wl, 1.0), (1.8, 1.0), (3.2, 1.0), (4.6, 1.0), (5.6, 1.0),
                (R - c0 - 0.07, 1.0), (R - c0, js), (R - c1, js), (R - c1 + 0.07, 1.0),
                (R - kl, 0.78), (R - 0.74 * kl, 0.98 * ks / 1.12), (R - 0.5 * kl, ks), (R - 0.25 * kl, 0.95 * ks),
                (R - 0.08 * kl, 0.68), (R, 0.36)]
    first_straight = len(pts) - 1
    for x, f in stations:
        add((x, Y_BAR, bar_z(x)), bar_w(x) * f, bar_w(x) * f)
    info = sweep(m, pts, sx, sy, chamfer_sq(B["chamfer_frac"]))
    meta["bar_info"] = info
    meta["bar_straight"] = (first_straight, first_straight + 6)  # weld end .. last plain station before the J collar
    meta["bar_stations"] = [first_straight] + [first_straight + 1 + i for i in range(len(stations))]


def build_scroll(m, meta):
    R = B["reach"]
    xs, xc, r = R - J["stem_from_tip"], R - J["centre_from_tip"], J["r"]
    zc = bar_z(xc) - J["drop"]
    # the stock comes over the top of the bar (the knuckle proud of the collar), wraps down through it and drops as the stem
    Wt = Vector((xs - J["wrap_back"], Y_BAR, bar_z(xs - J["wrap_back"]) + J["wrap_up"]))
    S = Vector((xs + 0.04, Y_BAR, bar_z(xs) - 0.12))  # under the bar's centreline, inside the collar
    P0 = Vector((xc + r, Y_BAR, zc))
    path = [Wt] + bez(Wt, Wt + DIR * 0.2, S + Vector((0, 0, 0.18)), S, 4)
    path += bez(S, S + Vector((0, 0, -0.45)), P0 + Vector((0, 0, 0.5)), P0, 10)
    nl = 22
    path += [Vector((xc + r * math.cos(-math.pi * i / nl), Y_BAR, zc + r * math.sin(-math.pi * i / nl))) for i in range(1, nl + 1)]
    Pw = Vector((xc - r, Y_BAR, zc))
    Tp = Vector((xc - r + J["tip_in"], Y_BAR, zc + J["tip_rise"]))
    path += bez(Pw, Pw + Vector((0, 0, 0.17)), Tp + Vector((-0.03, 0, -0.13)), Tp, 5)
    path.append(Tp + Vector((0.012, 0, 0.045)))
    L = np.concatenate([[0.0], np.cumsum([(b - a).length for a, b in zip(path, path[1:])])])
    w = [J["stock"] + (J["stock_tip"] - J["stock"]) * (l / L[-1]) for l in L]
    w[-2] *= 0.88
    w[-1] *= 0.55
    sweep(m, path, w, w, chamfer_sq(0.16))
    meta["scroll"] = {"xc": xc, "zc": zc, "tip": Tp, "path_len": float(L[-1])}


def to_object(m, name, coll):
    bm = m.finish()
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.validate(clean_customdata=False)
    me.shade_smooth()
    ob = bpy.data.objects.new(name, me)
    coll.objects.link(ob)
    return ob


def collection(name):
    c = bpy.data.collections.get(name) or bpy.data.collections.new(name)
    if c.name not in bpy.context.scene.collection.children:
        bpy.context.scene.collection.children.link(c)
    return c


def build_parts():
    geo = collection("COL_Geo")
    meta, parts = {}, {}
    for key, fn in (("Plate", build_plate), ("Bar", lambda m: build_bar(m, meta)), ("Scroll", lambda m: build_scroll(m, meta))):
        m = Mesh(f"{NAME}_{key}", ROLE, 4.0)
        fn(m)
        parts[key] = to_object(m, f"{NAME}_{key}", geo)
    for key, z, yf in (("Rivet_Top", RV["z"][0], PL["t"]), ("Rivet_Mid", RV["z"][1], Y_TANG + TG["t"] / 2),
                       ("Rivet_Bottom", RV["z"][2], PL["t"])):
        m = Mesh(f"{NAME}_{key}", ROLE, 4.0)
        build_rivet(m, z, yf)
        parts[key] = to_object(m, f"{NAME}_{key}", geo)
    return parts, meta


PARENT = {"Bar": "Plate", "Scroll": "Bar", "Rivet_Top": "Plate", "Rivet_Mid": "Bar", "Rivet_Bottom": "Plate"}


# ------------------------------------------------------------------------------------------------------------ checks
def tris(ob):
    ob.data.calc_loop_triangles()
    return len(ob.data.loop_triangles)


def verts(ob):
    a = np.zeros(len(ob.data.vertices) * 3)
    ob.data.vertices.foreach_get("co", a)
    return a.reshape(-1, 3)


def tree(ob):
    me = ob.data
    return BVHTree.FromPolygons([v.co.copy() for v in me.vertices], [tuple(p.vertices) for p in me.polygons])


def gap(a, b):
    """Surface gap between two parts (0 when they touch or interpenetrate) and the count of intersecting tri pairs."""
    ta, tb = tree(a), tree(b)
    hits = ta.overlap(tb)
    if hits:
        return 0.0, len(hits)
    d = min(tb.find_nearest(v.co)[3] for v in a.data.vertices)
    d = min(d, min(ta.find_nearest(v.co)[3] for v in b.data.vertices))
    return float(d), 0


def coplanar(a, b, tol=1e-3):
    """Faces of a lying on b's surface with parallel normals: z-fighting risk."""
    tb = tree(b)
    n = 0
    for p in a.data.polygons:
        loc, nrm, _, d = tb.find_nearest(p.center)
        if loc is not None and d < tol and abs(nrm.dot(p.normal)) > 0.999:
            n += 1
    return n


def islands_bm(bm):
    bm.faces.ensure_lookup_table()
    seen, out = set(), []
    for f in bm.faces:
        if f.index in seen:
            continue
        stack, isl = [f], []
        seen.add(f.index)
        while stack:
            g = stack.pop()
            isl.append(g)
            for e in g.edges:
                for h in e.link_faces:
                    if h.index not in seen:
                        seen.add(h.index)
                        stack.append(h)
        out.append(isl)
    return out


def topology(ob):
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bm.normal_update()
    isl = islands_bm(bm)
    vols = []
    for faces in isl:
        v = 0.0
        for f in faces:
            vs = [l.vert.co for l in f.loops]
            for i in range(1, len(vs) - 1):
                v += vs[0].dot(vs[i].cross(vs[i + 1])) / 6.0
        vols.append(v)
    nonman = sum(1 for e in bm.edges if len(e.link_faces) != 2)
    zero = sum(1 for f in bm.faces if f.calc_area() < 1e-9)
    n0 = len(bm.verts)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    merged = n0 - len(bm.verts)
    bm.free()
    return {"islands": len(isl), "island_volumes": [round(v, 4) for v in vols], "inward_islands": sum(v <= 0 for v in vols),
            "non_manifold_edges": nonman, "zero_area_faces": zero, "merge_by_distance_1e-5": merged}


def section(info_k):
    p, side, nr, ring = info_k
    across = [(v - p).dot(side) for v in ring]
    deep = [(v - p).dot(nr) for v in ring]
    return max(across) - min(across), max(deep) - min(deep)


def measure(parts, meta):
    out = {"blender": bpy.app.version_string}
    out["tris_per_part"] = {k: tris(o) for k, o in parts.items()}
    pv = verts(parts["Plate"])
    out["plate_size_wxhxt"] = [round(float(np.ptp(pv[:, 0])), 3), round(float(np.ptp(pv[:, 2])), 3), round(float(np.ptp(pv[:, 1])), 3)]
    out["plate_back_y"] = round(float(pv[:, 1].min()), 4)
    bv, sv = verts(parts["Bar"]), verts(parts["Scroll"])
    info = meta["bar_info"]
    i0, i1 = meta["bar_straight"]
    c = np.array([tuple(info[i][0]) for i in range(i0, i1 + 1)])
    slope = np.polyfit(c[:, 0], c[:, 2], 1)[0]
    out["bar_rise_deg_measured"] = round(math.degrees(math.atan(slope)), 2)
    out["bar_rise_sense"] = "outer end higher" if slope > 0 else "wall end higher"
    out["bar_tip_x"] = round(float(bv[:, 0].max()), 3)
    out["bar_reach_from_plate_centre"] = out["bar_tip_x"]
    out["bar_reach_past_plate_edge"] = round(float(bv[:, 0].max() - PL["w"] / 2), 3)
    out["bar_length_along_axis_bend_to_tip"] = round((B["reach"] - B["bend_r"]) / math.cos(RISE), 3)
    out["bar_tip_rise_over_wall"] = round(bar_z(B["reach"]) - B["z_wall"], 3)
    out["bar_z_at_wall_centreline"] = B["z_wall"]
    out["bar_from_plate_top_fraction"] = round((PL["h"] / 2 - B["z_wall"]) / PL["h"], 3)
    secs = {}
    for name, i in (("weld", meta["bar_stations"][1]), ("mid_x3.2", meta["bar_stations"][4]),
                    ("before_collar", meta["bar_stations"][7]), ("j_collar", meta["bar_stations"][8]),
                    ("knob", meta["bar_stations"][13])):
        a, d = section(info[i])
        secs[name] = [round(a, 3), round(d, 3)]
    out["bar_sections_across_x_deep"] = secs
    t0 = section(info[4])
    out["tang_w_x_t"] = [round(t0[0], 3), round(t0[1], 3)]
    out["tang_back_y"] = round(min((v - info[4][0]).dot(info[4][2]) for v in info[4][3]) + info[4][0].y, 4)
    out["bar_min_y_anywhere"] = round(float(bv[:, 1].min()), 4)  # under the J collar's swell, in the air past the plate
    sc = meta["scroll"]
    band = sv[np.abs(sv[:, 2] - sc["zc"]) < 0.08]
    out["scroll_loop_outer_width"] = round(float(np.ptp(band[:, 0])), 3)
    out["scroll_bbox_w_x_h"] = [round(float(np.ptp(sv[:, 0])), 3), round(float(np.ptp(sv[:, 2])), 3)]
    out["scroll_bottom_below_bar_centre"] = round(float(bar_z(sc["xc"]) - sv[:, 2].min()), 3)
    tip_top = float(sv[sv[:, 0] < sc["xc"] - 0.25][:, 2].max())  # the wall-side arm only (the wrap is further out)
    under = bar_z(sc["tip"].x) - bar_w(sc["tip"].x) / 2
    out["scroll_opening_tip_to_bar_underside"] = round(under - tip_top, 3)
    out["scroll_path_length"] = round(sc["path_len"], 3)
    out["scroll_stock"] = [J["stock"], J["stock_tip"]]
    out["knob_diameter"] = secs["knob"][0]
    gaps = {}
    for k, p in PARENT.items():
        g, n = gap(parts[k], parts[p])
        gaps[f"{k}->{p}"] = {"gap": round(g, 5), "intersecting_tri_pairs": n}
    out["gaps_to_parent"] = gaps
    zf = {}
    for a, b in (("Bar", "Plate"), ("Rivet_Top", "Plate"), ("Rivet_Bottom", "Plate"), ("Rivet_Mid", "Bar"), ("Scroll", "Bar")):
        zf[f"{a}/{b}"] = coplanar(parts[a], parts[b]) + coplanar(parts[b], parts[a])
    out["coplanar_faces_z_fight"] = zf
    nonplate = np.concatenate([verts(o) for k, o in parts.items() if k != "Plate"])
    out["min_y_off_plate_parts"] = round(float(nonplate[:, 1].min()), 4)
    return out


# --------------------------------------------------------------------------------------------------------- LOW / HIGH
def join(parts):
    objs = list(parts.values())
    with bpy.context.temp_override(active_object=objs[0], object=objs[0], selected_objects=objs,
                                   selected_editable_objects=objs):
        bpy.ops.object.join()
    lo = objs[0]
    lo.name = lo.data.name = f"{NAME}__{ROLE}"
    return lo


def weighted_normals(lo):
    mod = lo.modifiers.new("WN", "WEIGHTED_NORMAL")
    mod.mode, mod.weight, mod.keep_sharp = "FACE_AREA", 50, True
    with bpy.context.temp_override(active_object=lo, object=lo, selected_objects=[lo]):
        bpy.ops.object.modifier_apply(modifier="WN")
    n = len(lo.data.loops)
    a = np.zeros(n * 3)
    lo.data.corner_normals.foreach_get("vector", a)
    return float(np.linalg.norm(a.reshape(-1, 3), axis=1).min())


def hammer(ob, seed=11):
    """Forged surface on the HIGH: shallow hammer dents (Voronoi dishes with ridges between), fine pits, and a slight
    unevenness of the stock. The wall-contact back of the plate stays flat."""
    co, nr = G._co_nr(ob)
    cell = HI["dent_cell"]
    g = np.floor(co / cell).astype(np.int64)
    f1 = np.full(len(co), 1e9)
    f2 = f1.copy()
    hv = np.zeros(len(co))
    for dx, dy, dz in product((-1, 0, 1), repeat=3):
        c = g + np.array([dx, dy, dz])
        jit = np.stack([FG._hash(c[:, 0], c[:, 1], c[:, 2], seed + i) for i in range(3)], 1)
        d = np.linalg.norm(co - (c + 0.1 + 0.8 * jit) * cell, axis=1)
        h = FG._hash(c[:, 0], c[:, 1], c[:, 2], seed + 9)
        closer = d < f1
        f2 = np.where(closer, f1, np.minimum(f2, d))
        hv = np.where(closer, h, hv)
        f1 = np.where(closer, d, f1)
    t = np.clip(2 * f1 / np.maximum(f1 + f2, 1e-9), 0, 1)
    dent = -HI["dent_depth"] * (0.55 + 0.45 * hv) * (1 - t * t)
    pits = -HI["pit_depth"] * FG.sst(0.35, 0.6, G.fbm(co * 18.0, 2, seed + 3) * 0.5 + 0.5)
    wave = HI["wave"] * G.fbm(co * 1.3, 2, seed + 5)
    d = dent + pits + wave
    d[co[:, 1] < 0.02] = 0.0  # the whole wall-contact rim, corner vertices included
    ob.data.vertices.foreach_set("co", (co + nr * d[:, None]).astype(np.float32).ravel())
    ob.data.update()
    return float(np.abs(d).max())


def high(lo):
    me = lo.data.copy()
    me.name = "HI_" + lo.data.name
    ob = bpy.data.objects.new("HI_" + lo.name, me)
    collection("COL_High").objects.link(ob)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.triangulate(bm, faces=bm.faces, quad_method="BEAUTY", ngon_method="BEAUTY")
    rounds = 0
    for rounds in range(1, 13):
        long = [e for e in bm.edges if e.calc_length() > HI["edge"]]
        if not long:
            break
        bmesh.ops.subdivide_edges(bm, edges=long, cuts=1, use_grid_fill=True)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
    bm.to_mesh(me)
    bm.free()
    me.shade_smooth()
    amp = hammer(ob)
    return ob, rounds, amp


def preview_material():
    m = bpy.data.materials.get("MAT_Iron_Forged") or bpy.data.materials.new("MAT_Iron_Forged")
    m.use_nodes = True
    p = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    p.inputs["Base Color"].default_value = (0.027, 0.027, 0.029, 1)  # #2e2e2f
    p.inputs["Metallic"].default_value = PARTS["metal"]
    p.inputs["Roughness"].default_value = PARTS["roughness"]
    return m


def build(out):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    t = time.time()
    parts, meta = build_parts()
    nums = measure(parts, meta)
    nums["topology_per_part"] = {k: topology(o) for k, o in parts.items()}
    lo = join(parts)
    nums["low_tris"] = tris(lo)
    nums["low_topology"] = topology(lo)
    hi, rounds, amp = high(lo)  # from the LOW before its custom normals
    nums["min_corner_normal_length"] = round(weighted_normals(lo), 4)
    lv = verts(lo)
    nums["low_bounds_min"] = [round(float(v), 3) for v in lv.min(0)]
    nums["low_bounds_max"] = [round(float(v), 3) for v in lv.max(0)]
    nums["low_size_xyz"] = [round(float(v), 3) for v in np.ptp(lv, 0)]
    hv = verts(hi)
    nums["high_tris"] = tris(hi)
    nums["high_subdivision_rounds"] = rounds
    nums["high_max_displacement"] = round(amp, 4)
    nums["high_min_y"] = round(float(hv[:, 1].min()), 4)
    nums["sub_meshes"] = 1 if nums["low_tris"] < PARTS["sub_mesh_cap"] else -1
    nums["within_budget"] = PARTS["budget_tris"][0] <= nums["low_tris"] <= PARTS["budget_tris"][1]
    nums["build_seconds"] = round(time.time() - t, 1)
    return lo, hi, nums, meta


# ----------------------------------------------------------------------------------------------------- check renders
def _lin(hexs):
    v = [int(hexs[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return tuple(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in v)


def _box(name, lo, hi, mat):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector([lo[i] + (v.co[i] + 0.5) * (hi[i] - lo[i]) for i in range(3)])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat)
    ob = bpy.data.objects.new(name, me)
    collection("COL_Reference").objects.link(ob)
    return ob


def _mat(name, col, rough, metal=0.0, emit=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    if emit is not None:
        for n in list(nt.nodes):
            nt.nodes.remove(n)
        o, e = nt.nodes.new("ShaderNodeOutputMaterial"), nt.nodes.new("ShaderNodeEmission")
        e.inputs["Color"].default_value = (1, 1, 1, 1)
        e.inputs["Strength"].default_value = emit
        nt.links.new(e.outputs[0], o.inputs["Surface"])
        return m
    p = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    p.inputs["Base Color"].default_value = (*col, 1)
    p.inputs["Roughness"].default_value = rough
    p.inputs["Metallic"].default_value = metal
    return m


def _cam(sc, name):
    cam = bpy.data.objects.get(name) or bpy.data.objects.new(name, bpy.data.cameras.new(name))
    if cam.name not in sc.collection.objects:
        sc.collection.objects.link(cam)
    sc.camera = cam
    cam.data.clip_start, cam.data.clip_end = 0.05, 1000.0
    return cam


def _aim(cam, direction, target, dist=60.0):
    d = Vector(direction).normalized()
    cam.location = Vector(target) + d * dist
    cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    return d


def _read_png(path, size=None):
    im = bpy.data.images.load(str(path), check_existing=False)
    if size and tuple(im.size) != (size, size):
        im.scale(size, size)
    w, h = im.size
    a = np.empty(w * h * 4, np.float32)
    im.pixels.foreach_get(a)
    bpy.data.images.remove(im)
    return a.reshape(h, w, 4)[::-1]  # top row first


def _write_png(path, rgb):
    h, w = rgb.shape[:2]
    im = bpy.data.images.new(Path(path).stem, w, h, alpha=False)
    a = np.ones((h, w, 4), np.float32)
    a[..., :3] = rgb
    im.pixels.foreach_set(a[::-1].ravel())
    im.filepath_raw, im.file_format = str(path), "PNG"
    im.save()
    bpy.data.images.remove(im)


def plate_axis():
    f = json.loads(PLATE_CAMERA.read_text())["blender"]["forward"]
    return Vector([-c for c in f]).normalized()  # from the hook toward the plate camera (orthographic: same everywhere)


def check_renders(objs, out, tag, res=768, mask=True):
    """Front orthographic, plate-matched orthographic (anchored to crop_hook.png) and three-quarter views of
    objs (identity transforms) against a stone pier proxy, with a silhouette IoU on the arm and J."""
    import vesp_bake as VB
    rdir = out / "renders"
    rdir.mkdir(parents=True, exist_ok=True)
    sc = VB.cycles(int(os.environ.get("VESP_RENDER_SAMPLES", 64)))
    sc.cycles.use_denoising = True
    sc.render.resolution_x = sc.render.resolution_y = res
    sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = "PNG"
    keep = set(objs)
    for o in bpy.data.objects:  # anything another helper left in the scene (ground, mannequin, lights) stays out
        if o not in keep and o.type in {"MESH", "LIGHT"}:
            o.hide_render = True
    w = sc.world
    w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (*_lin("#78787b"), 1)  # the plate's backdrop
    bg.inputs["Strength"].default_value = 1.0
    sun = bpy.data.objects.new("LGT_Key_Sun", bpy.data.lights.new("LGT_Key_Sun", "SUN"))
    sun.data.energy, sun.data.angle = 2.2, math.radians(10)
    # key from the viewer's upper left front; seen from +Y the viewer's left is +X
    sun.rotation_euler = Vector((-0.45, -0.55, -0.7)).normalized().to_track_quat("-Z", "Y").to_euler()
    sc.collection.objects.link(sun)
    stone = _mat("MAT_Stone_Proxy", _lin("#7a7a7c"), 0.9)
    ax = PARTS["pier_arris_x"]
    wall = _box("REF_PierFace", (-12.0, -6.0, -9.0), (ax, 0.0, 7.0), stone)
    lo_b, hi_b = FG.bbox(objs)
    ctr = (Vector(lo_b) + Vector(hi_b)) / 2
    cam = _cam(sc, "CAM_Hook")
    files = {}

    def shot(view):
        f = rdir / f"{NAME}_{tag}_{view}.png"
        sc.render.filepath = str(f)
        bpy.ops.render.render(write_still=True)
        files[view] = f
        log(f"render {f.name}")
        return f

    # 1 front orthographic
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = max(hi_b[0] - lo_b[0], hi_b[2] - lo_b[2]) * 1.12
    _aim(cam, (0, 1, 0), ctr)
    shot("front_ortho")
    # 2 three-quarter perspective, from the plate camera's side (-X, the pier) and a little above: shows the stand-off
    cam.data.type, cam.data.lens = "PERSP", 50.0
    d = Vector((-0.5, 0.8, 0.33)).normalized()
    rad = (Vector(hi_b) - Vector(lo_b)).length / 2
    _aim(cam, d, ctr, rad / math.tan(cam.data.angle / 2) * 1.08)
    shot("q34")
    # 3 plate-matched: orthographic along the solved camera's axis (236 studs off with a 79 mm lens: perspective is
    # negligible over the hook), at the crop's scale, the plate centre on the crop's plate centre
    pm = PARTS["plate_match"]
    cam.data.type = "ORTHO"
    k = res / pm["crop_px"]
    ppu = pm["px_per_stud"] * k
    cam.data.ortho_scale = res / ppu
    d = plate_axis()
    q = (-d).to_track_quat("-Z", "Y")  # the camera's frame (matrix_world is not updated until the next depsgraph eval)
    right, upv = q @ Vector((1, 0, 0)), q @ Vector((0, 1, 0))
    anchor = Vector((0.0, PL["t"], 0.0))
    ax_, ay_ = pm["anchor_px"][0] * k, pm["anchor_px"][1] * k
    tgt = anchor - right * ((ax_ - res / 2) / ppu) + upv * ((ay_ - res / 2) / ppu)
    _aim(cam, d, tgt)
    shot("plate_match")
    result = {"files": {k_: str(v) for k_, v in files.items()}}
    if mask:
        # silhouette pass: the hook white on black, the pier hidden
        saved = [(o, list(o.data.materials)) for o in objs]
        white = _mat("MAT_Mask", (1, 1, 1), 1.0, emit=1.0)
        for o in objs:
            o.data.materials.clear()
            o.data.materials.append(white)
        wall.hide_render = True
        sun.hide_render = True
        bg.inputs["Strength"].default_value = 0.0
        vt = sc.view_settings.view_transform
        sc.view_settings.view_transform = "Standard"
        sc.cycles.samples, sc.cycles.use_denoising = 8, False
        mf = shot("mask_plate_match")
        sc.view_settings.view_transform = vt
        for o, ms in saved:
            o.data.materials.clear()
            for m_ in ms:
                o.data.materials.append(m_)
        ren = _read_png(mf)[..., 0] > 0.5
        crop = _read_png(CROP, res)
        lim = int(pm["arm_region_max_x_px"] * k)
        A = ren[:, :lim]
        for lum in (pm["mask_lum"], 0.26):  # 0.22 misses the bar's anti-aliased edges; 0.26 is the softer read
            Bm = crop[:, :lim, :3].mean(-1) < lum
            inter, uni = (A & Bm).sum(), (A | Bm).sum()
            result[f"lum<{lum}"] = {"iou_arm_and_j": round(float(inter / max(uni, 1)), 3),
                                    "precision": round(float(inter / max(A.sum(), 1)), 3),
                                    "recall": round(float(inter / max(Bm.sum(), 1)), 3)}
        plate = crop[..., :3].mean(-1) < pm["mask_lum"]
        result.update(result[f"lum<{pm['mask_lum']}"])
        result["region"] = f"x < {lim} px of {res}"
        ov = np.zeros((res, res, 3), np.float32)
        ov[..., 0], ov[..., 1] = plate, ren
        ov[:, lim:lim + 2] = 0.4
        _write_png(rdir / f"{NAME}_{tag}_overlay_plate_match.png", ov)
        result["files"]["overlay"] = str(rdir / f"{NAME}_{tag}_overlay_plate_match.png")
        log(f"silhouette plate_match: IoU {result['iou_arm_and_j']}  precision {result['precision']}  recall {result['recall']}"
            f"  (red = plate's dark iron, green = render, yellow = both; arm and J only, {result['region']})")
    try:
        rows = [[CROP, files["plate_match"]] + ([Path(result["files"]["overlay"])] if mask else []),
                [files["front_ortho"], files["q34"]]]
        dst = rdir / f"{NAME}_{tag}_sheet.jpg"
        FG.sheet(rows, dst)
        result["files"]["sheet"] = str(dst)
        log("sheet", dst)
    except Exception as e:  # the sheet needs a system python with Pillow (VESP_PYTHON)
        log(f"sheet skipped: {e}")
    return result


# ------------------------------------------------------------------------------------------------------------- bake
def iron_hi_material(out):
    import vesp_bake as VB
    src = VB.stone_source("Vesp_Iron", out / "maps")  # Poly Haven metal_plate_02 (CC0)
    mat = VB.hi_material("Hi_SCIron", src, tile=1.6, tint=(0.38, 0.38, 0.39), metal=PARTS["metal"], rough=PARTS["roughness"])
    nt = mat.node_tree
    ci = next(n for n in nt.nodes if n.type == "TEX_IMAGE" and n.image and n.image.colorspace_settings.name != "Non-Color")
    bw = nt.nodes.new("ShaderNodeRGBToBW")  # luminance only: the plate's rust hue never reaches the albedo
    nt.links.new(ci.outputs["Color"], bw.inputs[0])
    nt.links.new(bw.outputs[0], nt.nodes["VB_ALB"].inputs[6])
    return mat, src


def bake(lo, hi, nums, out):
    import vesp_bake as VB
    mat, src = iron_hi_material(out)
    hi.data.materials.clear()
    hi.data.materials.append(mat)
    lo.data.materials.clear()
    VB.unwrap(lo)
    # base 0.2: grime and cavity pull the mean to about #2e2e2f (a 256 px trial bake at 0.18 came out #2a2a2a)
    look = VB.Look(base=0.2, grime=0.35, edge=0.4, edge_lo=0.55, edge_hi=0.7, sat=0.0, stone_tint=(1.0, 1.0, 1.01),
                   rough_base=0.52, wet_gloss=0.06, streak_dark=0.08, cavity=0.35, frost=0.0)
    _setup = FG.setup_scene

    def setup_no_ground(*a, **k):  # the hook spans z -3..3 about its pivot: the review floor would cut it in half
        r = _setup(*a, **k)
        g = bpy.data.objects.get("Ground")
        if g:
            g.hide_render = True
        return r

    FG.setup_scene = setup_no_ground
    lo_b, hi_b = FG.bbox([lo])
    rkw = {"views": (("q34", 215.0), ("front", 180.0)), "ez": 0.0, "res": (1100, 800), "man_xy": (float(hi_b[0]) + 2.0, 2.0)}
    files, entry = G.finish(NAME, "StormCrown", {ROLE: lo}, {ROLE: hi}, out, {ROLE: look}, {ROLE: (0.04, 0.1)},
                            f"Poly Haven metal_plate_02 (CC0), luminance only, tinted to {PARTS['colour_hex']}",
                            extra={"collision": {ROLE: "None: decorative, overhead (CanCollide false)"}, "colliders": [],
                                   "pivot": PARTS["pivot"], "parts": PARTS, "measured": nums},
                            builder=BUILDER, render_kw=rkw)
    FG.setup_scene = _setup
    G.merge_manifest(out, {NAME: entry}, "Storm Crown kit")
    objs = [o for o in bpy.data.objects if o.type == "MESH" and o.name.startswith(NAME)]
    res = check_renders(objs, out, "baked", mask=False)
    return files, entry, res


# ------------------------------------------------------------------------------------------------------------- run
def report(nums):
    for k, v in nums.items():
        log(f"  {k}: {v}")


def main():
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = Path(a[0] if a else ROOT / "work/storm-crown/hook").resolve()
    out.mkdir(parents=True, exist_ok=True)
    mode = os.environ.get("HOOK_MODE", "geo")
    if mode not in ("geo", "clay", "bake"):
        raise SystemExit(f"HOOK_MODE must be geo, clay or bake, not {mode}")
    log(f"Blender {bpy.app.version_string}  mode={mode}  out={out}")
    log("PARTS " + json.dumps(PARTS))
    lo, hi, nums, meta = build(out)
    log(f"{NAME}: measured")
    report(nums)
    chk = {"parts": PARTS, "measured": nums, "mode": mode}
    if mode == "geo":
        import vesp_bake as VB
        VB.unwrap(lo)
        uv = np.zeros(len(lo.data.loops) * 2)
        lo.data.uv_layers.active.data.foreach_get("uv", uv)
        uv = uv.reshape(-1, 2)
        nums["uv_range"] = [round(float(uv.min()), 4), round(float(uv.max()), 4)]
        log(f"  uv_range: {nums['uv_range']}")
        lo.data.materials.append(preview_material())
        hi.data.materials.append(preview_material())
        hi.hide_set(True)
        (out / "hook_geo_checks.json").write_text(json.dumps(chk, indent=1, default=str))
        bpy.ops.wm.save_as_mainfile(filepath=str(out / "hook_geo.blend"))
        log("saved", out / "hook_geo.blend")
    elif mode == "clay":
        cm = _mat("MAT_Iron_Clay", _lin(PARTS["colour_hex"]), PARTS["roughness"], PARTS["metal"])
        hi.data.materials.append(cm)
        lo.hide_render = True
        chk["clay"] = check_renders([hi], out, "clay")
        (out / "hook_clay_checks.json").write_text(json.dumps(chk, indent=1, default=str))
    else:
        files, entry, res = bake(lo, hi, nums, out)
        chk["bake"] = {"renders": [str(f) for f in files], "entry": entry, "check_renders": res}
        (out / "hook_bake_checks.json").write_text(json.dumps(chk, indent=1, default=str))
    log("done")


if __name__ == "__main__":
    main()
