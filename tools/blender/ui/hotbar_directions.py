"""Three directions for the eight-slot hotbar, for the creator to choose between
(docs/reference/ui-systems-2026-12-10/HOTBAR_DIRECTIONS.md). The ornament belongs to the bar itself:
frames, dividers, terminals and key caps. No creature, statue or figurine anywhere.

    A  Bell Rail:     cast bronze rail, octagon sockets with a raised lip, ribbed posts crowned by a
                      ruyi cloud-head finial, stepped bracket-set terminals, hex key tabs hung below.
    B  Lacquer Panel: carved cinnabar lacquer plaque, leiwen bands top and bottom between gilt
                      hairlines, scalloped cloud-collar ends, gilt-lined windows, white-jade key seals.
    C  Jade Cord:     white-jade bi discs with grain-dot rings strung on a twisted silk cord, button
                      knots between discs, tasselled ends, bronze key seals hung on cords.

    blender -b --factory-startup --python-exit-code 1 -P tools/blender/ui/hotbar_directions.py -- --out-dir <dir> [--samples 192] [--game]

--game (12 Dec, A picked by the orchestrator) renders only A, as the in-game sprites: gameA_rail.png, gameA_sel.png and
gameA_lock.png over the same region. In game the image is drawn so that the 58-unit pitch lands on the bar's 60 px slot
pitch (HotbarArt.luau); the geometry is unchanged except one tab width for every key (gamepad labels vary), tabs
notched up into the foot bead, no tab necks, and smaller finials on short stems so they clear the vitals above.

Per direction it writes dir{A,B,C}_bar.png (every slot ready), dir{X}_sel.png and dir{X}_lock.png
(the selected and locked overlays on slot 0; the board shifts them by the slot pitch), and one
glyphs.png shared by all three, so the board tints glyphs the way ImageColor3 will. Units are
authored 1x px: x right, z up, the front at y <= 0, the ortho camera looking along +Y, rendered at 2x.
"""

import argparse
import json
import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
parser = argparse.ArgumentParser(allow_abbrev=False)
parser.add_argument("--out-dir", required=True)
parser.add_argument("--samples", type=int, default=192)
parser.add_argument("--game", action="store_true")
args = parser.parse_args(argv)
OUT = Path(args.out_dir).resolve()  # Blender resolves relative render paths against its own folder
OUT.mkdir(parents=True, exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
PITCH, CZ = 58, 32
XS = [56 + PITCH * i for i in range(8)]        # slot centres
KEYS = ["M1", "V", "F", "Shift", "G", "1", "E", "R"]
REGION = (-6, 524, -20, 78)                    # x0, x1, z0, z1 in 1x px
parts = []
COL = {}


def lin(hexcode):
    c = [int(hexcode[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return tuple(v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in c) + (1.0,)


def col(name):
    if name not in COL:
        COL[name] = bpy.data.collections.new(name)
        scene.collection.children.link(COL[name])
    return name


def adopt(ob, c, mat, smooth=True):
    for u in ob.users_collection:
        u.objects.unlink(ob)
    COL[col(c)].objects.link(ob)
    ob.data.materials.append(mat)
    if ob.type == "MESH":
        for p in ob.data.polygons:
            p.use_smooth = smooth
    parts.append({"name": ob.name, "collection": c})
    return ob


def named(ob, name):
    ob.name = parts[-1]["name"] = name
    return ob


def obj_from_bm(name, bm, c, mat, smooth=False):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    scene.collection.objects.link(ob)
    return adopt(ob, c, mat, smooth)


def bevelled(ob, width, segments=3):
    mod = ob.modifiers.new("Bevel", "BEVEL")
    mod.width, mod.segments, mod.limit_method = width, segments, "ANGLE"
    ob.modifiers.new("Normals", "WEIGHTED_NORMAL").keep_sharp = True
    return ob


def slab(name, polys, y0, y1, c, mat, bevel=0.0, seg=3):
    """Extrude closed (x, z) outlines from y0 (front) to y1 (back) into one object."""
    bm = bmesh.new()
    for poly in polys:
        f = [bm.verts.new((x, y0, z)) for x, z in poly]
        b = [bm.verts.new((x, y1, z)) for x, z in poly]
        bm.faces.new(f)
        bm.faces.new(list(reversed(b)))
        n = len(poly)
        for k in range(n):
            bm.faces.new((f[k], b[k], b[(k + 1) % n], f[(k + 1) % n]))
    ob = obj_from_bm(name, bm, c, mat)
    return bevelled(ob, bevel, seg) if bevel else ob


def frame(name, outer, inner, y0, y1, c, mat, bevel=0.0, seg=3):
    """A flat ring between two equal-length outlines."""
    bm = bmesh.new()
    o0, o1 = [bm.verts.new((x, y0, z)) for x, z in outer], [bm.verts.new((x, y1, z)) for x, z in outer]
    i0, i1 = [bm.verts.new((x, y0, z)) for x, z in inner], [bm.verts.new((x, y1, z)) for x, z in inner]
    n = len(outer)
    for k in range(n):
        j = (k + 1) % n
        for quad in ((o0[k], o0[j], i0[j], i0[k]), (o1[k], i1[k], i1[j], o1[j]), (o0[k], o1[k], o1[j], o0[j]), (i0[k], i0[j], i1[j], i1[k])):
            bm.faces.new(quad)
    ob = obj_from_bm(name, bm, c, mat)
    return bevelled(ob, bevel, seg) if bevel else ob


def box(name, x0, x1, z0, z1, y0, y1, c, mat, bevel=0.0):
    return slab(name, [[(x0, z0), (x1, z0), (x1, z1), (x0, z1)]], y0, y1, c, mat, bevel)


def octagon(cx, cz, w, h, ch):
    x0, x1, z0, z1 = cx - w / 2, cx + w / 2, cz - h / 2, cz + h / 2
    return [(x0 + ch, z0), (x1 - ch, z0), (x1, z0 + ch), (x1, z1 - ch), (x1 - ch, z1), (x0 + ch, z1), (x0, z1 - ch), (x0, z0 + ch)]


def rrect(cx, cz, w, h, r, n=6):
    """Rounded rectangle, 4 * (n + 1) points, counter-clockwise from the bottom right corner."""
    pts = []
    for qx, qz, a0 in ((1, -1, -90), (1, 1, 0), (-1, 1, 90), (-1, -1, 180)):
        ox, oz = cx + qx * (w / 2 - r), cz + qz * (h / 2 - r)
        pts += [(ox + r * math.cos(math.radians(a0 + 90 * i / n)), oz + r * math.sin(math.radians(a0 + 90 * i / n))) for i in range(n + 1)]
    return pts


def circle(cx, cz, r, n=64):
    return [(cx + r * math.cos(2 * math.pi * i / n), cz + r * math.sin(2 * math.pi * i / n)) for i in range(n)]


def hexlong(cx, cz, w, h):
    return [(cx - w / 2, cz), (cx - w / 2 + h / 2, cz - h / 2), (cx + w / 2 - h / 2, cz - h / 2), (cx + w / 2, cz), (cx + w / 2 - h / 2, cz + h / 2), (cx - w / 2 + h / 2, cz + h / 2)]


def sphere(name, loc, r, scale, c, mat, seg=20):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=max(6, seg // 2), radius=r, location=loc)
    ob = named(adopt(bpy.context.active_object, c, mat), name)
    ob.scale = scale
    return ob


def rod_x(name, x0, x1, cz, cy, r, c, mat):
    bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=r, depth=x1 - x0, location=((x0 + x1) / 2, cy, cz), rotation=(0, math.pi / 2, 0))
    named(adopt(bpy.context.active_object, c, mat), name)
    for x in (x0, x1):
        sphere(name + "Cap", (x, cy, cz), r, (1, 1, 1), c, mat, 24)


def curve(name, pts, radius, c, mat):
    cu = bpy.data.curves.new(name, "CURVE")
    cu.dimensions, cu.bevel_depth, cu.bevel_resolution, cu.resolution_u = "3D", radius, 4, 8
    cu.use_fill_caps = True
    sp = cu.splines.new("NURBS")
    sp.points.add(len(pts) - 1)
    for p, (x, y, z) in zip(sp.points, pts):
        p.co = (x, y, z, 1)
    sp.use_endpoint_u, sp.order_u = True, min(4, len(pts))
    ob = bpy.data.objects.new(name, cu)
    scene.collection.objects.link(ob)
    return adopt(ob, c, mat)


def fret(name, x0, x1, z0, c, mat, s=0.6, y0=-1.0, y1=0.2):
    """Leiwen key-fret: a square spiral that turns once, one module per period, scaled by s."""
    path = [(0, 0), (12, 0), (12, 10), (2, 10), (2, 3), (9, 3), (9, 7), (5, 7)]
    segs = list(zip(path, path[1:])) + [((12, 0), (14, 0))]
    bm, h, k = bmesh.new(), 0.9 * s, 0
    while x0 + k * 14 * s < x1:
        ox = x0 + k * 14 * s
        for (ax, az), (bx, bz) in segs:
            ax, az, bx, bz = ax * s, az * s, bx * s, bz * s
            if az == bz:
                a0, a1, za, zb = min(ax, bx) + ox - h, max(ax, bx) + ox + h, az + z0 - h, az + z0 + h
            else:
                a0, a1, za, zb = ax + ox - h, ax + ox + h, min(az, bz) + z0 - h, max(az, bz) + z0 + h
            a0, a1 = max(a0, x0), min(a1, x1)
            if a1 - a0 > 0.2:
                v = [bm.verts.new((x, y, z)) for y in (y0, y1) for x, z in ((a0, za), (a1, za), (a1, zb), (a0, zb))]
                for f in ((0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)):
                    bm.faces.new([v[i] for i in f])
        k += 1
    return bevelled(obj_from_bm(name, bm, c, mat), 0.4 * s, 2)


# ---------- materials ----------
def principled(name):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    return mat, mat.node_tree, next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")


def mix_rgb(nt, fac, a, b):
    node = nt.nodes.new("ShaderNodeMix")
    node.data_type = "RGBA"
    sock = {s.identifier: s for s in node.inputs}
    for key, val in (("Factor_Float", fac), ("A_Color", a), ("B_Color", b)):
        if isinstance(val, (tuple, float)):
            sock[key].default_value = val
        else:
            nt.links.new(val, sock[key])
    return next(s for s in node.outputs if s.identifier == "Result_Color")


def math_node(nt, op, a, b=None, clamp=False):
    node = nt.nodes.new("ShaderNodeMath")
    node.operation, node.use_clamp = op, clamp
    for i, v in enumerate((a, b)):
        if v is None:
            continue
        if isinstance(v, (int, float)):
            node.inputs[i].default_value = v
        else:
            nt.links.new(v, node.inputs[i])
    return node.outputs[0]


def edge_mask(nt, radius=0.6):
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    bevel = nt.nodes.new("ShaderNodeBevel")
    bevel.inputs["Radius"].default_value = radius
    dot = nt.nodes.new("ShaderNodeVectorMath")
    dot.operation = "DOT_PRODUCT"
    nt.links.new(bevel.outputs["Normal"], dot.inputs[0])
    nt.links.new(geo.outputs["Normal"], dot.inputs[1])
    return math_node(nt, "MULTIPLY", math_node(nt, "SUBTRACT", 1.0, dot.outputs["Value"]), 6.0, clamp=True), geo


def ao_node(nt, dist):
    ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
    ao.inputs["Distance"].default_value, ao.only_local = dist, True
    return math_node(nt, "POWER", ao.outputs["AO"], 2.2)


def bronze_material():
    """Aged dark bronze (round-4 values): Patina in cavities, Bronze on worn edges, Gilt only on
    crests facing the key light. No green."""
    mat, nt, bsdf = principled("MAT_Bronze")
    edge, geo = edge_mask(nt)
    light = nt.nodes.new("ShaderNodeVectorMath")
    light.operation = "DOT_PRODUCT"
    light.inputs[1].default_value = Vector((-0.66, -0.35, 0.66)).normalized()
    nt.links.new(geo.outputs["Normal"], light.inputs[0])
    facing = math_node(nt, "MAXIMUM", light.outputs["Value"], 0.0)
    mottle = nt.nodes.new("ShaderNodeTexNoise")
    mottle.inputs["Scale"].default_value, mottle.inputs["Detail"].default_value = 0.12, 6
    dark = args.game  # game: oil-rubbed, about 28% darker, so the rail stops reading as tan clay (agy, 12 Dec)
    base = mix_rgb(nt, mottle.outputs["Fac"], lin("#34271A" if dark else "#5E4930"), lin("#44331F" if dark else "#7A5F3E"))  # v2d: body ~22% darker again, so the gilt rim and caps carry the light (agy)
    toned = mix_rgb(nt, ao_node(nt, 2.5), lin("#0F0B07" if dark else "#1E1710"), base)
    worn = mix_rgb(nt, math_node(nt, "MULTIPLY", edge, 0.85, clamp=True), toned, lin("#7A6243" if dark else "#8C7451"))
    crest = math_node(nt, "MULTIPLY", math_node(nt, "SUBTRACT", math_node(nt, "MULTIPLY", edge, facing), 0.4 if dark else 0.55), 4.0, clamp=True)
    nt.links.new(mix_rgb(nt, crest, worn, lin("#E2BD76" if dark else "#D6B680")), bsdf.inputs["Base Color"])  # game v2: worn gilt on more of the raised edges
    bsdf.inputs["Roughness"].default_value = 0.42
    bsdf.inputs["Metallic"].default_value = 0.6
    pits = nt.nodes.new("ShaderNodeTexNoise")
    pits.inputs["Scale"].default_value, pits.inputs["Detail"].default_value = 0.9, 8
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value, bump.inputs["Distance"].default_value = 0.25, 0.3
    nt.links.new(pits.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def lacquer(name, colour, ground=None, rough=0.32):
    """Urushi with a clear coat; with ground set, cavities sink toward a darker ground colour."""
    mat, nt, bsdf = principled(name)
    if ground:
        nt.links.new(mix_rgb(nt, ao_node(nt, 1.5), lin(ground), lin(colour)), bsdf.inputs["Base Color"])
    else:
        bsdf.inputs["Base Color"].default_value = lin(colour)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Coat Weight"].default_value = 1.0
    bsdf.inputs["Coat Roughness"].default_value = 0.08
    return mat


def floor_material():
    """The well floor: black lacquer lifting toward the centre (smoky vignette), sheen upper left."""
    mat, nt, bsdf = principled("MAT_Well")
    tc = nt.nodes.new("ShaderNodeTexCoord")
    centre = nt.nodes.new("ShaderNodeVectorMath")
    centre.operation = "SUBTRACT"
    centre.inputs[1].default_value = (0.5, 0.5, 0.5)
    nt.links.new(tc.outputs["Generated"], centre.inputs[0])
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(centre.outputs["Vector"], sep.inputs[0])
    d = math_node(nt, "SQRT", math_node(nt, "ADD", math_node(nt, "POWER", sep.outputs["X"], 2.0), math_node(nt, "POWER", sep.outputs["Z"], 2.0)))
    smoke = mix_rgb(nt, math_node(nt, "MULTIPLY", math_node(nt, "SUBTRACT", d, 0.18), 1.6, clamp=True), lin("#100E0D"), lin("#040303"))
    sheen = math_node(nt, "MULTIPLY", math_node(nt, "SUBTRACT", sep.outputs["Z"], sep.outputs["X"]), 0.35, clamp=True)
    nt.links.new(mix_rgb(nt, sheen, smoke, lin("#1E1A17")), bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.32
    bsdf.inputs["Coat Weight"].default_value = 1.0
    bsdf.inputs["Coat Roughness"].default_value = 0.06
    return mat


def gilt_material():
    mat, nt, bsdf = principled("MAT_Gilt")
    edge, _ = edge_mask(nt, 0.5)
    nt.links.new(mix_rgb(nt, edge, lin("#E0AE4E" if args.game else "#B8924F"), lin("#FFE9AE" if args.game else "#EBD49C")), bsdf.inputs["Base Color"])
    bsdf.inputs["Metallic"].default_value = 1.0
    bsdf.inputs["Roughness"].default_value = 0.18 if args.game else 0.24  # game: the held lip must read at 1080p (agy)
    return mat


def jade_material():
    """White nephrite: warm cream, waxy, light passing a little way in. Not green."""
    mat, nt, bsdf = principled("MAT_WhiteJade")
    cloud = nt.nodes.new("ShaderNodeTexNoise")
    cloud.inputs["Scale"].default_value, cloud.inputs["Detail"].default_value = 0.18, 5
    toned = mix_rgb(nt, cloud.outputs["Fac"], lin("#D8CFB8"), lin("#ECE5D2"))
    nt.links.new(mix_rgb(nt, ao_node(nt, 2.0), lin("#8F8470"), toned), bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.26
    bsdf.inputs["Subsurface Weight"].default_value = 0.35
    bsdf.inputs["Subsurface Radius"].default_value = (1.2, 0.9, 0.6)
    bsdf.inputs["Subsurface Scale"].default_value = 1.5
    bsdf.inputs["Coat Weight"].default_value = 0.35
    return mat


def silk_material():
    mat, nt, bsdf = principled("MAT_Silk")
    nt.links.new(mix_rgb(nt, ao_node(nt, 1.2), lin("#2A0B0B"), lin("#7A2420")), bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.5
    for key, val in (("Sheen Weight", 0.8), ("Sheen Roughness", 0.35)):
        if key in bsdf.inputs:
            bsdf.inputs[key].default_value = val
    return mat


def bone_material():
    mat, nt, bsdf = principled("MAT_Glyph_Bone")
    grain = nt.nodes.new("ShaderNodeTexWave")
    grain.inputs["Scale"].default_value, grain.inputs["Distortion"].default_value = 0.35, 4.0
    nt.links.new(mix_rgb(nt, math_node(nt, "MULTIPLY", grain.outputs["Fac"], 0.25), lin("#DCD4C6"), lin("#BDB3A2")), bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.3
    bsdf.inputs["Subsurface Weight"].default_value = 0.12
    return mat


BRONZE, WELL, GILT, JADE, SILK, BONE = bronze_material(), floor_material(), gilt_material(), jade_material(), silk_material(), bone_material()
CINNABAR = lacquer("MAT_Cinnabar", "#8A2A1B", ground="#3A0E09", rough=0.36)
GROUND = lacquer("MAT_CinnabarGround", "#3E100A", rough=0.5)
LACQ = lacquer("MAT_Lacquer", "#0E0D0C")


def recess_material():
    """Game v2: the dark ground the cast relief stands on, so the bands read as cast, not as more brown."""
    mat, nt, bsdf = principled("MAT_BronzeRecess")
    nt.links.new(mix_rgb(nt, ao_node(nt, 1.2), lin("#050302"), lin("#1A120A")), bsdf.inputs["Base Color"])
    bsdf.inputs["Metallic"].default_value, bsdf.inputs["Roughness"].default_value = 0.5, 0.62
    return mat


RECESS = recess_material()


def cloud_band(name, x0, x1, zc, amp, r0, y, c, mat, tube=0.5):
    """Running cloud scroll (xiangyun): one wave the length of the band, and at every crest and trough a
    spiral leaving it tangentially and curling 1.3 turns inward, all as round-section cast lines."""
    half = PITCH / 2
    curve(name + "Wave", [(x, y, zc + amp * math.sin(math.pi * (x - x0) / half)) for x in
                          [x0 + (x1 - x0) * k / 240 for k in range(241)]], tube, c, mat)
    k = 0
    while x0 + half / 2 + k * half < x1 - 2:
        sgn = 1 if k % 2 == 0 else -1
        cx, cz = x0 + half / 2 + k * half, zc + sgn * (amp - r0)
        pts = []
        for i in range(40):
            t = i / 39
            th = math.pi / 2 - sgn * 2 * math.pi * 1.3 * t  # top crests turn clockwise, troughs counter-clockwise
            r = r0 * (1 - 0.72 * t)
            pts.append((cx + r * math.cos(th) * sgn, y, cz + r * math.sin(th) * sgn))
        curve(f"{name}Curl{k}", pts, tube * 0.9, c, mat)
        k += 1


def bell(name, cx, cy, top, h, R, c, mat):
    """A small cast bell spun from a profile: domed crown, a raised girdle, flared lip; a hanging loop and
    two rows of bosses on its face (the mei of a bianzhong)."""
    prof = [(0.0, top), (0.42, top - 0.03 * h), (0.72, top - 0.09 * h), (0.84, top - 0.18 * h), (0.85, top - 0.36 * h),
            (0.93, top - 0.39 * h), (0.93, top - 0.43 * h), (0.86, top - 0.46 * h), (0.9, top - 0.8 * h), (1.0, top - 0.92 * h),
            (1.03, top - h), (0.9, top - h), (0.8, top - 0.93 * h), (0.0, top - 0.93 * h)]
    bm = bmesh.new()
    vs = [bm.verts.new((cx + r * R, cy, z)) for r, z in prof]
    es = [bm.edges.new((a, b)) for a, b in zip(vs, vs[1:])]
    bmesh.ops.spin(bm, geom=vs + es, cent=(cx, cy, 0), axis=(0, 0, 1), angle=2 * math.pi, steps=40, use_merge=True)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-4)
    bevelled(obj_from_bm(name, bm, c, mat, smooth=True), 0.15, 2)
    bpy.ops.mesh.primitive_torus_add(major_radius=1.5, minor_radius=0.45, location=(cx, cy, top + 1.1), rotation=(math.pi / 2, 0, 0))
    named(adopt(bpy.context.active_object, c, mat), name + "Loop")
    for row, z in enumerate((top - 0.55 * h, top - 0.7 * h)):
        for k, a in enumerate((-40, 0, 40)):
            rr = 0.88 * R + 0.2
            sphere(f"{name}Mei{row}{k}", (cx + rr * math.sin(math.radians(a)), cy - rr * math.cos(math.radians(a)), z), 0.75, (1, 1, 1), c, mat, 12)


def ruyi(cx, cz, r):
    """Cloud-head outline: three lobes, the middle one up, as a polar curve."""
    return [(cx + 1.15 * r * (1 + 0.34 * math.cos(3 * (t - math.pi / 2))) * math.cos(t),
             cz + r * (1 + 0.34 * math.cos(3 * (t - math.pi / 2))) * math.sin(t)) for t in (2 * math.pi * i / 72 for i in range(72))]


# ---------- A: Bell Rail ----------
def direction_a():
    B, S, L = "COL_DirA_Bar", "COL_DirA_Sel", "COL_DirA_Lock"
    box("SM_A_Rail", 24, 494, 4, 60, 0, 10, B, BRONZE, 0.6)
    if args.game:  # v2d (15 Dec): judged at 1x (~450 px wide): the cloud scroll and foot fret read as brown noise on a dark floor
        box("SM_A_BandTopGround", 24, 494, 56.4, 63.6, -0.6, 0.5, B, RECESS)
        rod_x("SM_A_BandTopFillet57", 24, 494, 56.6, -0.9, 0.75, B, BRONZE)
        rod_x("SM_A_TopRim", 22, 496, 62.6, -1.6, 1.7, B, GILT)  # one bright gilt rim along the top: the silhouette edge on any floor
        box("SM_A_BandFootGround", 24, 494, -0.8, 7.8, -0.6, 0.5, B, RECESS)
        rod_x("SM_A_BandFootFillet8", 24, 494, 7.6, -0.9, 0.75, B, BRONZE)
        rod_x("SM_A_FootRim", 22, 496, -0.4, -1.2, 1.1, B, GILT)  # a thinner gilt line closes the foot
    else:
        rod_x("SM_A_BeadTop", 24, 494, 61, -0.8, 2.2, B, BRONZE)
        rod_x("SM_A_BeadFoot", 24, 494, 3.2, -1.0, 2.6, B, BRONZE)
    for i, x in enumerate(XS):
        frame(f"SM_A_Lip{i}", octagon(x, CZ, 48, 48, 7), octagon(x, CZ, 40, 40, 5), -3.4, 0.2, B, BRONZE, 1.0, 4)  # raised, worn rim
        frame(f"SM_A_Wire{i}", octagon(x, CZ, 39, 39, 4.6), octagon(x, CZ, 37, 37, 4.2), -1.4, 0.1, B, BRONZE, 0.3, 2)
        slab(f"SM_A_Well{i}", [octagon(x, CZ, 37, 37, 4.2)], -0.4, 0.2, B, WELL)
        for sx in (-1, 1):  # bosses on the top chamfers only, so the lip keeps one clear line below
            sphere(f"SM_A_Boss{i}{sx:+d}", (x + sx * 20.3, -3.0, CZ + 20.3), 2.3, (1, 0.7, 1), B, BRONZE)
        w = (46 if KEYS[i] == "Shift" else 34) if args.game else (34 if KEYS[i] == "Shift" else 26)  # game v2d: Shift 46, its letters touched the bevel at 40 (agy)
        tz = -2.0 if args.game else -8.5  # game: notched into the foot bead (agy, round 1), so the bar hangs only 7 px
        slab(f"SM_A_Tab{i}", [hexlong(x, tz, w, 14)], -4.0 if args.game else -1.6, 1.0, B, BRONZE, 0.6)  # game: proud of the foot bead (its front is at -3.6)
        slab(f"SM_A_TabFace{i}", [hexlong(x, tz, w - 4.4, 10.4)], -4.6 if args.game else -2.2, -1.2, B, LACQ, 0.3)  # lacquer face, bone ink (agy and codex both asked for dark caps)
        if not args.game:
            box(f"SM_A_TabNeck{i}", x - 2.5, x + 2.5, -2, 1.5, -0.6, 0.6, B, BRONZE, 0.3)
    for i in range(9):  # posts between sockets and at both ends of the run
        x = XS[0] - PITCH / 2 + PITCH * i
        box(f"SM_A_Post{i}", x - 3, x + 3, 9, 55, -2.2, 0, B, BRONZE, 0.5)
        box(f"SM_A_PostRib{i}", x - 0.8, x + 0.8, 11, 53, -3.0, -1.6, B, BRONZE, 0.35)
        stem, head, r = ((62, 64.5, 2.4) if args.game else (66, 69.5, 4.0))  # game: a lower roofline (agy) that clears the vitals
        if not args.game:  # game v2: at 0.84 scale the finials read as 2-3 px teeth (agy); the gilt band carries the roofline
            box(f"SM_A_Stem{i}", x - 1.4, x + 1.4, 60, stem, -1.8, 0.4, B, BRONZE, 0.4)
            slab(f"SM_A_Ruyi{i}", [ruyi(x, head, r)], -2.8, 0.6, B, BRONZE, 0.9, 4)
        if args.game and i == 4:  # v2: a gilt clasp on the centre post splits the eight stamped sockets into two fours (agy)
            slab("SM_A_Clasp", [[(x - 4.6, CZ), (x, CZ + 8), (x + 4.6, CZ), (x, CZ - 8)]], -4.2, -1.6, B, GILT, 0.5)
            sphere("SM_A_ClaspBoss", (x, -4.4, CZ), 1.6, (1, 0.7, 1), B, BRONZE, 16)
    for side in (-1, 1):  # stepped bracket sets: an upright, two arms reaching out, a bearing block
        m = (lambda v: v) if side < 0 else (lambda v: 518 - v)
        x0, x1 = sorted((m(12), m(26)))
        box(f"SM_A_Upright{side:+d}", x0, x1, 4, 58, -1.4, 10, B, BRONZE, 1.2 if args.game else 0.6)
        if args.game:  # v2d: a plain recessed panel; its gilt fret rows were 1 px noise at 1x
            box(f"SM_A_UprightPanel{side:+d}", x0 + 2, x1 - 2, 8, 28, -1.9, -1.2, B, RECESS, 0.3)
        for k, (reach, z0, z1) in enumerate(((5, 30, 40), (0, 44, 54))):
            a0, a1 = sorted((m(reach + 4), m(26)))
            box(f"SM_A_Arm{side:+d}{k}", a0, a1, z0, z1, -2.0 - k * 0.6, 10, B, BRONZE, 0.6)  # fronts stand proud of the upright, never coplanar
            bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=(z1 - z0) / 2, depth=12.5, location=(m(reach + 4), 3.25, (z0 + z1) / 2), rotation=(math.pi / 2, 0, 0))  # front at -3.0, proud of both arms: coplanar with the lower arm it shaded black
            bevelled(named(adopt(bpy.context.active_object, B, BRONZE), f"SM_A_ArmEnd{side:+d}{k}"), 0.6)
        d0, d1 = sorted((m(-1), m(9)))
        if args.game:  # v2d: a shaped bearing block (dou): a wide cap stepping in to a waist, gilt on the cap, so the ends read as cast, not stubs
            dou = [(-2, 64.5), (11, 64.5), (11, 61.5), (9, 59.5), (9, 54), (-1, 54), (-1, 59.5), (-2, 61.5)]
            slab(f"SM_A_Dou{side:+d}", [[(m(px), pz) for px, pz in (dou if side < 0 else reversed(dou))]], -2.4, 10, B, BRONZE, 0.7)
            c0, c1 = sorted((m(-2.2), m(11.2)))
            box(f"SM_A_DouCap{side:+d}", c0, c1, 62.2, 65.0, -3.4, -1.8, B, GILT, 0.5)
        else:
            box(f"SM_A_Dou{side:+d}", d0, d1, 54, 63, -2.4, 10, B, BRONZE, 0.7)
        f0, f1 = sorted((m(8), m(26)))
        box(f"SM_A_Foot{side:+d}", f0, f1, -1, 6, -2.2, 10, B, BRONZE, 0.6)
        if args.game:  # v2: the rail is a bell rail: a cast bell hangs from each lower arm's end
            h0, h1 = sorted((m(4.3), m(6.9)))  # v2d: a strap from the bearing block down to the bell's loop, so the bell hangs from the end block (agy: they looked detached)
            box(f"SM_A_Hanger{side:+d}", h0, h1, 31.5, 55, -8.2, -2.4, B, BRONZE, 0.5)
            bell(f"SM_A_Bell{side:+d}", m(5.6), -10.0, 29.4, 26, 8.6, B, GILT)  # v2d: 2.4 in from 3.2, so the sprite's outer shadow fits inside the render region
    x = XS[0]
    frame("SM_A_SelLip", octagon(x, CZ, 49, 49, 7.2), octagon(x, CZ, 40, 40, 5), -3.7, -0.4, S, GILT, 1.0, 4)
    for sx in (-1, 1):
        sphere(f"SM_A_SelBoss{sx:+d}", (x + sx * 20.3, -3.2, CZ + 20.3), 2.4, (1, 0.7, 1), S, GILT)
    box("SM_A_LockBar", x - 21, x + 21, CZ - 2.6, CZ + 2.6, -6.2, -3.8, L, BRONZE, 0.7)
    if args.game:  # v2d: a gilt edge round the bar, gilt rivets and ring, so "barred" reads at 1x over a dimmed glyph (agy: it read "empty")
        frame("SM_A_LockEdge", rrect(x, CZ, 44.4, 7.6, 1.6), rrect(x, CZ, 40.4, 3.8, 1.0), -6.9, -5.4, L, GILT, 0.3)
    for sx in (-1, 1):
        sphere(f"SM_A_LockRivet{sx:+d}", (x + sx * 16.5, -6.4 if not args.game else -7.2, CZ), 2.6, (1, 0.6, 1), L, GILT if args.game else BRONZE)
    frame("SM_A_LockHasp", octagon(x, CZ, 10, 13, 2.5), octagon(x, CZ, 5, 8, 1.4), -7.4 if not args.game else -8.2, -5.6, L, GILT if args.game else BRONZE, 0.5)


# ---------- B: Lacquer Panel ----------
def panel_outline(x0, x1, z0, z1, depth, lobes=3, n=36):
    """A plaque whose two ends are scalloped into cloud-collar lobes."""
    def end(xe, sgn):
        return [(xe + sgn * depth * (0.35 + 0.65 * abs(math.sin(math.pi * lobes * t))), z0 + (z1 - z0) * t) for t in (i / n for i in range(n + 1))]
    return end(x1, 1) + end(x0, -1)[::-1]


def direction_b():
    B, S, L = "COL_DirB_Bar", "COL_DirB_Sel", "COL_DirB_Lock"
    slab("SM_B_Plaque", [panel_outline(30, 488, -4, 68, 18)], 0, 8, B, CINNABAR, 0.9, 3)
    for z0, z1 in ((-0.5, 7.5), (56.5, 64.5)):  # recessed ground bands carrying the carved leiwen
        tag = "Low" if z0 < 0 else "High"
        box(f"SM_B_Ground{tag}", 32, 486, z0, z1, -0.3, 0.6, B, GROUND)
        fret(f"SM_B_Fret{tag}", 33, 485, z0 + 0.9, B, CINNABAR, s=0.55, y0=-1.1, y1=-0.2)
        for j, zl in enumerate((z0 - 0.9, z1 + 0.9)):
            box(f"SM_B_Hair{tag}{j}", 31, 487, zl - 0.45, zl + 0.45, -1.2, 0.2, B, GILT, 0.2)
    for i, x in enumerate(XS):
        frame(f"SM_B_Bezel{i}", rrect(x, CZ, 48, 46, 6), rrect(x, CZ, 40, 38, 4), -2.4, 0.2, B, CINNABAR, 0.6)
        frame(f"SM_B_Line{i}", rrect(x, CZ, 41, 39, 4.4), rrect(x, CZ, 39.4, 37.4, 3.8), -2.7, -1.0, B, GILT, 0.25, 2)
        frame(f"SM_B_OuterLine{i}", rrect(x, CZ, 50.6, 48.6, 7), rrect(x, CZ, 49.4, 47.4, 6.6), -1.6, 0.2, B, GILT, 0.2, 2)
        slab(f"SM_B_Well{i}", [rrect(x, CZ, 40, 38, 4)], -0.4, 0.2, B, WELL)
        w = 26 if KEYS[i] == "Shift" else 15
        slab(f"SM_B_Seal{i}", [rrect(x - 25 + w / 2, CZ + 22, w, 11, 3.2)], -4.6, -2.2, B, JADE, 0.7)  # white-jade seal over the top-left corner
    for i in range(7):
        x = XS[i] + PITCH / 2
        box(f"SM_B_Divider{i}", x - 0.7, x + 0.7, 11, 53, -1.6, 0.2, B, GILT, 0.25)
        sphere(f"SM_B_Bead{i}", (x, -2.0, CZ), 2.7, (1, 0.8, 1), B, JADE)
        for j, zc in enumerate((CZ - 4.4, CZ + 4.4)):
            bpy.ops.mesh.primitive_torus_add(major_radius=1.4, minor_radius=0.45, location=(x, -1.6, zc))
            named(adopt(bpy.context.active_object, B, GILT), f"SM_B_Collar{i}{j}")
    for side, xe in ((-1, 30), (1, 488)):  # a gilt boss at the heart of each cloud-collar end
        sphere(f"SM_B_EndBoss{side:+d}", (xe + side * 7, -1.4, CZ), 4.2, (1, 0.6, 1), B, GILT)
        frame(f"SM_B_EndRing{side:+d}", circle(xe + side * 7, CZ, 7.6, 48), circle(xe + side * 7, CZ, 6.4, 48), -1.2, 0.2, B, GILT, 0.2, 2)
    x = XS[0]
    frame("SM_B_SelFrame", rrect(x, CZ, 51, 49, 7.4), rrect(x, CZ, 44, 42, 5), -3.4, -1.8, S, GILT, 0.5)
    for sx in (-1, 1):
        for sz in (-1, 1):  # L-shaped corner brackets just outside the frame; the top-left one would hide the key seal
            if (sx, sz) == (-1, 1):
                continue
            cx, cz = x + sx * 27, CZ + sz * 26
            poly = [(cx, cz), (cx - sx * 9, cz), (cx - sx * 9, cz - sz * 2), (cx - sx * 2, cz - sz * 2), (cx - sx * 2, cz - sz * 9), (cx, cz - sz * 9)]
            slab(f"SM_B_SelCorner{sx:+d}{sz:+d}", [poly if sx * sz < 0 else poly[::-1]], -3.6, -1.6, S, GILT, 0.35)
    COL[S].objects.link(bpy.data.objects["SM_B_Seal0"])  # the seal sits in front of the gilt frame, so the selected layer carries it too
    for k in (-1, 0, 1):  # a window lattice over the well
        box(f"SM_B_LockV{k}", x + k * 10 - 0.9, x + k * 10 + 0.9, CZ - 18.5, CZ + 18.5, -3.4, -2.4, L, BRONZE, 0.3)
        box(f"SM_B_LockH{k}", x - 19.5, x + 19.5, CZ + k * 10 - 0.9, CZ + k * 10 + 0.9, -3.0, -2.0, L, BRONZE, 0.3)


# ---------- C: Jade Cord ----------
def direction_c():
    B, S, L = "COL_DirC_Bar", "COL_DirC_Sel", "COL_DirC_Lock"
    for j, phase in enumerate((0, math.pi)):  # a two-strand twisted silk cord running behind the discs
        pts = [(x, 3.0 + 1.1 * math.cos(x * 0.55 + phase), CZ + 1.1 * math.sin(x * 0.55 + phase)) for x in [10 + 0.8 * k for k in range(623)]]
        curve(f"SM_C_Cord{j}", pts, 1.25, B, SILK)
    for i, x in enumerate(XS):
        frame(f"SM_C_Disc{i}", circle(x, CZ, 25.5), circle(x, CZ, 18.6), -3.0, 0.8, B, JADE, 1.3, 4)
        frame(f"SM_C_InnerLip{i}", circle(x, CZ, 18.8), circle(x, CZ, 17.6), -3.5, 0.2, B, JADE, 0.35, 2)
        frame(f"SM_C_OuterLip{i}", circle(x, CZ, 25.6), circle(x, CZ, 24.6), -3.4, 0.4, B, JADE, 0.3, 2)
        slab(f"SM_C_Well{i}", [circle(x, CZ, 17.6)], -0.8, 0.2, B, WELL)
        bm = bmesh.new()  # grain-dot ring: two staggered rows of low domes on the disc face
        for r, n, off in ((20.6, 22, 0.0), (22.9, 26, 0.5)):
            for k in range(n):
                a = 2 * math.pi * (k + off) / n
                bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=6, radius=0.95,
                                          matrix=Matrix.Translation((x + r * math.cos(a), -3.4, CZ + r * math.sin(a))) @ Matrix.Diagonal((1, 0.55, 1, 1)))
        obj_from_bm(f"SM_C_Grain{i}", bm, B, JADE, smooth=True)
        curve(f"SM_C_Drop{i}", [(x, 1.0, CZ - 25), (x + 0.6, 0.5, CZ - 30), (x, 0.0, -1.0)], 0.6, B, SILK)
        w = 24 if KEYS[i] == "Shift" else 15
        slab(f"SM_C_Seal{i}", [rrect(x, -7.5, w, 11.5, 1.6)], -1.8, 1.6, B, BRONZE, 0.6)
        slab(f"SM_C_SealFace{i}", [rrect(x, -7.5, w - 3.6, 8, 1.0)], -2.2, -1.2, B, LACQ)
    for i in range(7):  # button knots between discs
        x = XS[i] + PITCH / 2
        sphere(f"SM_C_Knot{i}", (x, 1.2, CZ), 3.3, (1, 0.9, 1), B, SILK, 16)
        for j, rot in enumerate((math.radians(45), math.radians(-45))):
            bpy.ops.mesh.primitive_torus_add(major_radius=2.9, minor_radius=0.85, location=(x, 0.6, CZ), rotation=(math.pi / 2, rot, 0))
            named(adopt(bpy.context.active_object, B, SILK), f"SM_C_KnotLoop{i}{j}")
    for side, xe in ((-1, 10), (1, 508)):  # tassels: a knot head, a gilt cap and binding, a fall of strands
        sphere(f"SM_C_TasselHead{side:+d}", (xe, 0.0, CZ), 4.6, (1, 0.9, 1.1), B, SILK, 20)
        bpy.ops.mesh.primitive_cone_add(vertices=24, radius1=4.0, radius2=2.0, depth=4, location=(xe, 0.0, CZ - 6))
        named(adopt(bpy.context.active_object, B, GILT), f"SM_C_TasselCap{side:+d}")
        bpy.ops.mesh.primitive_torus_add(major_radius=3.4, minor_radius=0.8, location=(xe, 0.0, CZ - 9))
        named(adopt(bpy.context.active_object, B, GILT), f"SM_C_TasselBand{side:+d}")
        for k in range(15):
            t, sway = k / 14 - 0.5, 0.6 * math.sin(k * 2.3)
            curve(f"SM_C_Strand{side:+d}{k}", [(xe + t * 6.4, 0.2 + 0.8 * math.cos(k), CZ - 9), (xe + t * 7.2 + sway, 0.5, CZ - 20),
                                              (xe + t * 8.0 + sway * 1.6, 0.6, CZ - 34 - 2.5 * abs(math.sin(k * 1.7)))], 0.42, B, SILK)
    x = XS[0]
    frame("SM_C_SelBezel", circle(x, CZ, 29.0), circle(x, CZ, 24.8), -4.2, -0.8, S, GILT, 0.7)
    for a in (90, 210, 330):  # three small gilt claws gripping the disc
        r = math.radians(a)
        sphere(f"SM_C_SelClaw{a}", (x + 27 * math.cos(r), -3.6, CZ + 27 * math.sin(r)), 2.2, (1, 0.7, 1), S, GILT)
    box("SM_C_LockBand", x - 19.5, x + 19.5, CZ - 3.4, CZ + 3.4, -5.4, -3.6, L, BRONZE, 0.6)  # a bronze binding band sealed with a keyhole plate
    for sx in (-1, 1):
        sphere(f"SM_C_LockRivet{sx:+d}", (x + sx * 15.5, -5.6, CZ), 1.7, (1, 0.6, 1), L, BRONZE)
    slab("SM_C_LockPlate", [rrect(x, CZ, 12, 15, 2.6)], -7.2, -5.0, L, BRONZE, 0.6)
    slab("SM_C_LockKeyhole", [circle(x, CZ + 1.8, 1.6, 24), [(x - 0.8, CZ + 1.4), (x + 0.8, CZ + 1.4), (x + 1.2, CZ - 3.6), (x - 1.2, CZ - 3.6)]], -7.5, -6.8, L, LACQ)


# ---------- glyphs (shared by all three directions, from round 4) ----------
def ring(x, z, r, n=28, a0=0.0, a1=360.0):
    return [(x + r * math.cos(math.radians(a0 + (a1 - a0) * i / n)), z + r * math.sin(math.radians(a0 + (a1 - a0) * i / n)))
            for i in range(n + (a1 - a0 < 360))]


def stroke(pts, widths):
    left, right = [], []
    for i, (x, z) in enumerate(pts):
        a, b = pts[max(i - 1, 0)], pts[min(i + 1, len(pts) - 1)]
        t = Vector((b[0] - a[0], b[1] - a[1])).normalized()
        n = Vector((-t.y, t.x)) * widths[i] / 2
        left.append((x + n.x, z + n.y))
        right.append((x - n.x, z - n.y))
    return left + right[::-1]


def taper(n, w, ends=0.15):
    return [max(ends, w * math.sin(math.pi * i / (n - 1)) ** 0.7) for i in range(n)]


def inlay(name, slot, polys):
    """Raised bone inlay from (x, z) outlines relative to the slot centre, scaled 0.92 to sit in a 36 px well."""
    gx, k = XS[slot], 0.92
    bm = bmesh.new()
    for poly, depth in polys:
        front = [bm.verts.new((gx + k * x, -2.6, CZ + k * z)) for x, z in poly]
        back = [bm.verts.new((gx + k * x, -2.6 + depth, CZ + k * z)) for x, z in poly]
        bm.faces.new(front)
        bm.faces.new(list(reversed(back)))
        for j in range(len(poly)):
            bm.faces.new((front[j], back[j], back[(j + 1) % len(poly)], front[(j + 1) % len(poly)]))
    bevelled(obj_from_bm("SM_Glyph" + name, bm, "COL_Glyphs", BONE), 0.75, 4)


def glyphs():
    col("COL_Glyphs")
    D = 1.6
    blade = [(-6 + 18 * t + 2.6 * math.sin(math.pi * t), -6 + 18 * t - 2.6 * math.sin(math.pi * t)) for t in (i / 16 for i in range(17))]
    arc = ring(-1, 0, 14.2, 18, 62, -118)
    inlay("Slash", 0, [(stroke(blade, [3.6 * (1 - i / 16) ** 0.6 + 0.2 for i in range(17)]), D), (stroke([(-9.2, -2.8), (-2.8, -9.2)], [1.9, 1.9]), D),
                       (stroke([(-7, -7), (-12.2, -12.2)], [2.2, 2.2]), D), (ring(-12.8, -12.8, 1.5, 12), D), (stroke(arc, taper(len(arc), 2.4)), D * 0.8)])
    inlay("Heavy", 1, [(octagon(0, 9, 20, 9, 2.2), D), (stroke([(0, 5), (0, -14)], [3.0, 3.4]), D),
                       (stroke([(-13, 1), (-9.5, -3.5)], [1.5, 0.3]), D), (stroke([(13, 1), (9.5, -3.5)], [1.5, 0.3]), D)])
    side = [(10, 12), (10, 2)] + [(10 * (1 - t) ** 1.4, 2 - 16 * t) for t in (i / 10 for i in range(1, 11))]
    inlay("Guard", 2, [([(-10, 12)] + side + [(-x, z) for x, z in reversed(side[1:-1])], D), (ring(0, 3, 3.4, 18), D + 0.8)])
    inlay("Dodge", 3, [(stroke([(-6, 11), (2, 0), (-6, -11)], [3.4] * 3), D), (stroke([(4, 11), (12, 0), (4, -11)], [3.4] * 3), D),
                       (stroke([(-15, 5), (-9, 5)], [0.3, 1.8]), D), (stroke([(-15, -5), (-9, -5)], [0.3, 1.8]), D)])
    star = [((14 if i % 2 == 0 else 3.2) * math.cos(math.radians(90 + 45 * i)), (14 if i % 2 == 0 else 3.2) * math.sin(math.radians(90 + 45 * i))) for i in range(8)]
    inlay("Art", 4, [(star, D), (stroke(ring(0, 0, 9.5, 10, 20, 70), taper(11, 1.6)), D), (stroke(ring(0, 0, 9.5, 10, 200, 250), taper(11, 1.6)), D)])
    inlay("SpellOne", 5, [([(1, 14), (-8, -1), (-1, -1), (-5, -14), (8, 3), (1.5, 3), (6.5, 14)], D)])
    flame = [(1.5, 14.5), (-3.5, 8), (-8, 1), (-8, -5)] + ring(0, -5, 8, 12, 180, 360)[1:] + [(8, 0), (5.5, 6), (3, 7.5)]
    inlay("SpellTwo", 6, [(flame, D)])
    inlay("Gourd", 7, [(ring(0, -5, 8.6, 28), D), (ring(0, 6.4, 5.6, 24), D), (stroke([(0, 11), (0, 14.6)], [2, 1.6]), D),
                       (stroke([(-5.6, 1.2), (5.6, 1.2)], [1.6, 1.6]), D + 0.6)])


direction_a()
direction_b()
direction_c()
glyphs()

# ---------- light, world, camera, render (the casting rig, moved back to clear the wider bar) ----------
centre = Vector(((REGION[0] + REGION[1]) / 2, 0, (REGION[2] + REGION[3]) / 2))
for name, direction, energy, lsize, color in (
    ("LGT_Key", (-0.3, -1.15, 1.0) if args.game else (-1.0, -1.15, 1.0), 5.2e6, 160, (1.0, 0.93, 0.82)),
    ("LGT_Rim", (1.2, 0.5, -0.7), 1.6e6, 90, (1.0, 0.74, 0.5)),
    ("LGT_Fill", (0.9, -1.5, 0.2), 0.9e6, 260, (0.86, 0.88, 1.0)),
    ("LGT_RimLeft", (-1.3, 0.9, 0.5), 1.1e6, 80, (1.0, 0.86, 0.68)),
):
    light = bpy.data.lights.new(name, "AREA")
    light.energy, light.size, light.color = energy * (700 / 420) ** 2, lsize * 700 / 420, color  # same irradiance and softness at 700 px
    lob = bpy.data.objects.new(name, light)
    scene.collection.objects.link(lob)
    lob.location = centre + Vector(direction).normalized() * 700
    lob.rotation_euler = (centre - lob.location).to_track_quat("-Z", "Y").to_euler()
    if args.game and name == "LGT_Key":  # v2: a strip as long as the bar, so the right half's gilt does not fall dark (agy)
        light.shape, light.size, light.size_y = "RECTANGLE", 1400, lsize * 700 / 420
        light.energy *= 1.3  # same power spread along the bar; its far ends sit at a slant
    lob.visible_glossy = name != "LGT_Fill"  # its broad mirror image washed out the right-hand wells
world = bpy.data.worlds.new("WorldBar")
scene.world = world
world.use_nodes = True
next(n for n in world.node_tree.nodes if n.type == "BACKGROUND").inputs["Color"].default_value = (0.05, 0.045, 0.04, 1)
cam_data = bpy.data.cameras.new("CAM_Bar")
cam_data.type, cam_data.ortho_scale, cam_data.clip_end = "ORTHO", REGION[1] - REGION[0], 5000
cam = bpy.data.objects.new("CAM_Bar", cam_data)
scene.collection.objects.link(cam)
cam.location, cam.rotation_euler = (centre.x, -1000, centre.z), (math.pi / 2, 0, 0)
scene.camera = cam
render = scene.render
render.engine = "CYCLES"
scene.cycles.samples, scene.cycles.use_denoising = args.samples, True
render.film_transparent = True
render.resolution_x, render.resolution_y = (REGION[1] - REGION[0]) * 2, (REGION[3] - REGION[2]) * 2
render.image_settings.file_format, render.image_settings.color_mode = "PNG", "RGBA"
scene.view_settings.view_transform, scene.view_settings.exposure = "Standard", -0.3


def shot(name, show):
    for key, c in COL.items():
        c.hide_render = key not in show
    render.filepath = str(OUT / f"{name}.png")
    bpy.ops.render.render(write_still=True)
    print("wrote", render.filepath)


if args.game:  # the live MoveIcons draw the glyphs in game
    shot("gameA_rail", {"COL_DirA_Bar"})
    shot("gameA_sel", {"COL_DirA_Sel"})
    shot("gameA_lock", {"COL_DirA_Lock"})
else:
    for d in "ABC":
        shot(f"dir{d}_bar", {f"COL_Dir{d}_Bar"})
        shot(f"dir{d}_sel", {f"COL_Dir{d}_Sel"})
        shot(f"dir{d}_lock", {f"COL_Dir{d}_Lock"})
    shot("glyphs", {"COL_Glyphs"})

deps = bpy.context.evaluated_depsgraph_get()
tris = {}
for part in parts:
    ob = bpy.data.objects.get(part["name"])
    if ob:
        ev = ob.evaluated_get(deps)
        me = ev.to_mesh()
        me.calc_loop_triangles()
        tris[part["collection"]] = tris.get(part["collection"], 0) + len(me.loop_triangles)
        ev.to_mesh_clear()
(OUT / ("gameA_parts.json" if args.game else "parts.json")).write_text(json.dumps({"blender": bpy.app.version_string, "region_px": REGION, "scale": 2, "pitch": PITCH,
                                           "slot_x": XS, "slot_z": CZ, "keys": KEYS, "tris": tris, "parts": len(parts)}, indent=1))
print("DIRECTIONS_DONE parts", len(parts), "tris", tris)
