"""Hester's crown and fan rebuilt as real objects, for the creator's proposal sheet (19 Dec: "the models miss a sort of
realism"). Render only: nothing is saved or exported.

Runs after the cut-skin swap and before build_masks.py, in one Blender process:
    WU_GLB=<even glb> WU_CROWN=1|2 blender -b <P1 rig.blend> --python <swap_glb.py> \
        --python tools/blender/wu_mask/build_regalia.py --python tools/blender/wu_mask/build_masks.py -- OUT A p1

It deletes the supplied sculpt's crown box (with its side brackets) and its flat fan from the swapped-in skin, by region
and main bone (Head, Collar), then builds new ones in the same footprint so her silhouette holds:
  crown 1  a black lacquer board on a rim of carved cinnabar lacquer cloud scrolls between gilt rails
  crown 2  the same board on a pierced gilt key-fret rim over dark lacquer
  both     gilt bindings, corner mounts with rivets, a gilt cap and ring where each bead strand hangs, a silk cord with a
           stone ear-bead at each end (in place of the brackets), and a gilt hairpin through the bun
  fan      13 lacquered ribs from a gilt hub, a cupped silk leaf with thickness, a woven surface, painted gilt border
           lines, gilt bindings on both edges and capped rib tips
Metal is aged gilt: bright and smooth on the edges, a brown tarnish rough in the recesses, never green.
glTF coordinates throughout (x her left, y up, z forward); g2b converts to the rig blend.
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mask_shape import FRET  # noqa: E402  (5x5 key-fret cell, "1" = solid)

OPT = os.environ.get("WU_CROWN", "1")
LOD = os.environ.get("WU_LOD", "proof")   # game: the upload mesh; its rim carving bakes to the maps from a proof build
AXIS = 0.0556                                       # the face and strand centre line
X0, X1, Z0, Z1 = -0.115, 0.226, -0.065, 0.200       # the old crown's footprint, measured on the cut skin
CX0, CX1 = -0.083, 0.195                          # the old front board's width (the footprint above includes its brackets); the new crown is built to it
YB, YT = 0.783, 0.831                               # rim foot (covers the old strand stubs) and board top
STRANDS = (-0.0574, -0.006, AXIS, 2 * AXIS + 0.006, 2 * AXIS + 0.0574)   # as wu_even_strands.py hangs them
STRAND_Z = 0.169
FAN_C, FAN_R, FAN_Z = (0.058, 0.437), 0.36, -0.085   # old fan's centre and depth; radius held to its silhouette (its corners reach 0.405 but its top sits about 0.1 lower)
FAN_A0, FAN_A1, RIBS = -12.0, 192.0, 13


def g2b(x, y, z):
    return Vector((x, -z, y))


def b2g(v):
    return v.x, v.z, -v.y


# ------------------------------------------------------------------------------------------------ remove the old pieces
def in_crown(x, y, z):
    board = X0 - 0.01 < x < X1 + 0.01 and YB - 0.008 < y < YT + 0.006 and Z0 - 0.008 < z < Z1 + 0.012
    brackets = (x < X0 + 0.04 or x > X1 - 0.04) and 0.63 < y < YT + 0.006 and Z0 - 0.008 < z < 0.11
    return board or brackets


def in_fan(x, y, z):
    return 0.085 < math.hypot(x - FAN_C[0], y - FAN_C[1]) < 0.45 and y > 0.33 and -0.17 < z < -0.012


removed = {"Head": 0, "Collar": 0}
for ob in [o for o in bpy.data.objects if o.type == "MESH"]:
    names = {g.index: g.name for g in ob.vertex_groups}
    dom = [names.get(max(v.groups, key=lambda g: g.weight).group) if len(v.groups) else None for v in ob.data.vertices]
    mw = ob.matrix_world
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    kill = []
    for f in bm.faces:
        ds = {dom[v.index] for v in f.verts}
        c = b2g(mw @ f.calc_center_median())
        if ds == {"Head"} and in_crown(*c) or ds == {"Collar"} and in_fan(*c):
            kill.append(f)
            removed[ds.pop()] += 1
    if kill:
        bmesh.ops.delete(bm, geom=kill, context="FACES")
        bm.to_mesh(ob.data)
    bm.free()
print("REGALIA removed old faces", removed)
assert removed["Head"] > 500 and removed["Collar"] > 5000, "old crown or fan not found: footprint constants are off"


# ------------------------------------------------------------------------------------------------------------ materials
def principled(name):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    return m, n, l, next(x for x in n if x.type == "BSDF_PRINCIPLED")


def mix_rgb(n, a, b):
    mx = n.new("ShaderNodeMix")
    mx.data_type = "RGBA"
    mx.inputs["A"].default_value, mx.inputs["B"].default_value = (*a, 1), (*b, 1)
    return mx


def gilt():
    m, n, l, b = principled("MAT_Regalia_Gilt")
    ao = n.new("ShaderNodeAmbientOcclusion")
    ao.inputs["Distance"].default_value = 0.006
    ramp = n.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position, ramp.color_ramp.elements[1].position = 0.35, 0.85
    l.new(ao.outputs["AO"], ramp.inputs["Fac"])
    col = mix_rgb(n, (0.20, 0.12, 0.05), (0.83, 0.60, 0.26))      # brown tarnish in recesses, gold on the edges
    l.new(ramp.outputs["Color"], col.inputs["Factor"])
    l.new(col.outputs["Result"], b.inputs["Base Color"])
    rough = n.new("ShaderNodeMapRange")
    rough.inputs["To Min"].default_value, rough.inputs["To Max"].default_value = 0.62, 0.22
    l.new(ramp.outputs["Color"], rough.inputs["Value"])
    l.new(rough.outputs["Result"], b.inputs["Roughness"])
    b.inputs["Metallic"].default_value = 1.0
    return m


def lacquer(name, col, rough=0.16, carved=False, aged=False):
    m, n, l, b = principled(name)
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Roughness"].default_value = rough
    # no clear coat: Roblox has none, and at 0.05 it mirrored the key light white off the carved rim (19 Dec proof)
    out = None
    if carved:   # carved lacquer: the cut walls show the darker layers beneath
        ao = n.new("ShaderNodeAmbientOcclusion")
        ao.inputs["Distance"].default_value = 0.003
        mx = mix_rgb(n, tuple(c * 0.25 for c in col), col)
        l.new(ao.outputs["AO"], mx.inputs["Factor"])
        out = mx.outputs["Result"]
        l.new(out, b.inputs["Base Color"])
    if aged:     # aged to match mask A (20 Dec ruling): fine crackle in the colour, handling breaks up the sheen
        tc = n.new("ShaderNodeTexCoord")
        vor = n.new("ShaderNodeTexVoronoi")
        vor.feature, vor.inputs["Scale"].default_value = "DISTANCE_TO_EDGE", 260.0
        l.new(tc.outputs["Object"], vor.inputs["Vector"])
        cr = n.new("ShaderNodeMapRange")
        cr.inputs["From Max"].default_value, cr.inputs["To Min"].default_value, cr.inputs["To Max"].default_value = 0.05, 0.0, 1.0
        l.new(vor.outputs["Distance"], cr.inputs["Value"])
        mx = mix_rgb(n, tuple(c * 0.75 for c in col), col)
        if out is not None:
            l.new(out, mx.inputs["B"])
        l.new(cr.outputs["Result"], mx.inputs["Factor"])
        l.new(mx.outputs["Result"], b.inputs["Base Color"])
        nz = n.new("ShaderNodeTexNoise")
        nz.inputs["Scale"].default_value, nz.inputs["Detail"].default_value = 18.0, 4.0
        l.new(tc.outputs["Object"], nz.inputs["Vector"])
        rr = n.new("ShaderNodeMapRange")
        rr.inputs["To Min"].default_value, rr.inputs["To Max"].default_value = rough * 0.6, rough * 1.6
        l.new(nz.outputs["Fac"], rr.inputs["Value"])
        l.new(rr.outputs["Result"], b.inputs["Roughness"])
    return m


def silk(col):
    """Fan leaf: a fine plain weave in the bump and gilt border lines painted where the 'paint' attribute is 1."""
    m, n, l, b = principled("MAT_Regalia_FanSilk")
    tc = n.new("ShaderNodeTexCoord")
    add = n.new("ShaderNodeMath")
    add.operation = "ADD"
    for k, axis in enumerate(("X", "Y")):
        w = n.new("ShaderNodeTexWave")
        w.bands_direction, w.inputs["Scale"].default_value = axis, 900
        l.new(tc.outputs["Object"], w.inputs["Vector"])
        l.new(w.outputs["Fac"], add.inputs[k])
    bump = n.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value, bump.inputs["Distance"].default_value = 0.08, 0.0004   # 0.25 glinted the leaf grey
    l.new(add.outputs["Value"], bump.inputs["Height"])
    l.new(bump.outputs["Normal"], b.inputs["Normal"])
    attr = n.new("ShaderNodeAttribute")
    attr.attribute_name = "paint"
    mx = mix_rgb(n, col, (0.70, 0.48, 0.18))
    l.new(attr.outputs["Fac"], mx.inputs["Factor"])
    l.new(mx.outputs["Result"], b.inputs["Base Color"])
    l.new(attr.outputs["Fac"], b.inputs["Metallic"])
    b.inputs["Roughness"].default_value = 0.55
    b.inputs["Roughness"].default_value = 0.6    # no sheen (Roblox has none); silk over paper reads matte
    b.inputs["Specular IOR Level"].default_value = 0.2   # full specular greyed the leaf: measured 168,163,181 lit vs today's 113,102,134
    return m


def plain(name, col, rough, **extra):
    m, n, l, b = principled(name)
    b.inputs["Base Color"].default_value, b.inputs["Roughness"].default_value = (*col, 1), rough
    for k, v in extra.items():
        b.inputs[k].default_value = v
    return m


GILT = gilt()
BLACK = lacquer("MAT_Regalia_BlackLacquer", (0.010, 0.009, 0.010))
CINN = lacquer("MAT_Regalia_CarvedCinnabar", (0.12, 0.004, 0.005), rough=0.22, carved=True, aged=True)   # mask A's cinnabar, aged to match (20 Dec)
# the board top: aged black lacquer, red kept on the frieze and rim (orchestrator, 20 Dec). Red lacquer facing the sky never
# left pink under a high sun at any base, roughness or metalness on the baked sheet (Roblox has no specular level); black
# takes the sky as a soft grey sheen. The crackle and wear stay; the cracks show the warmer ground as faint lines.
TOP = lacquer("MAT_Regalia_BlackTop", (0.020, 0.014, 0.011), rough=0.40, aged=True)
# r3d-r4 (red top): rough 0.6 spread the key into fog, rough 0.32 with a deep bump read as frosted glass; the bump stays shallow
_n, _l = TOP.node_tree.nodes, TOP.node_tree.links
_b = next(x for x in _n if x.type == "BSDF_PRINCIPLED")
_cv = _n.new("ShaderNodeTexVoronoi")
_cv.feature, _cv.inputs["Scale"].default_value = "DISTANCE_TO_EDGE", 120.0   # cells ~8 mm: visible from the high camera
_l.new(next(x for x in _n if x.type == "TEX_COORD").outputs["Object"], _cv.inputs["Vector"])
_cr = _n.new("ShaderNodeMapRange")
_cr.inputs["From Max"].default_value = 0.06          # 0 on the crack line, 1 on the cell: the cracks sink
_l.new(_cv.outputs["Distance"], _cr.inputs["Value"])
_bp = _n.new("ShaderNodeBump")
_bp.inputs["Strength"].default_value, _bp.inputs["Distance"].default_value = 0.15, 0.0003
_l.new(_cr.outputs["Result"], _bp.inputs["Height"])
_l.new(_bp.outputs["Normal"], _b.inputs["Normal"])
_cc = _n.new("ShaderNodeMix"); _cc.data_type = "RGBA"                  # crack lines show the ground
_l.new(_b.inputs["Base Color"].links[0].from_socket, _cc.inputs[7]) if _b.inputs["Base Color"].links else None
_cc.inputs[6].default_value = (0.034, 0.025, 0.019, 1)   # a warm grey-brown ground, faint against the black
_l.new(_cr.outputs["Result"], _cc.inputs["Factor"]); _l.new(_cc.outputs[2], _b.inputs["Base Color"])
UNDER = lacquer("MAT_Regalia_DarkLacquer", (0.018, 0.012, 0.022), rough=0.30)
SILK = silk((0.045, 0.030, 0.110))
STONE = plain("MAT_Regalia_EarStone", (0.42, 0.40, 0.70), 0.20, **{"Subsurface Weight": 0.3})   # the beads' lavender
CORD = plain("MAT_Regalia_Cord", (0.12, 0.016, 0.012), 0.6, **{"Sheen Weight": 0.6})


# ------------------------------------------------------------------------------------------------------------- builders
def obj(name, bm, mats, smooth=True):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = smooth
    for m in mats:
        me.materials.append(m)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def box(name, lo, hi, mat, bevel=0.0):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    c, s = [(a + b) / 2 for a, b in zip(lo, hi)], [b - a for a, b in zip(lo, hi)]
    for v in bm.verts:
        v.co = g2b(c[0] + v.co.x * s[0], c[1] + v.co.y * s[1], c[2] + v.co.z * s[2])
    ob = obj(name, bm, [mat], smooth=False)
    if bevel:
        md = ob.modifiers.new("bevel", "BEVEL")
        md.width, md.segments = bevel, 3
    return ob


def tube(name, pts, radius, mat, closed=False):
    cu = bpy.data.curves.new(name, "CURVE")
    cu.dimensions, cu.bevel_depth, cu.bevel_resolution = "3D", radius, 3
    sp = cu.splines.new("POLY")
    sp.points.add(len(pts) - 1)
    for p, q in zip(sp.points, pts):
        p.co = (*g2b(*q), 1)
    sp.use_cyclic_u = closed
    cu.materials.append(mat)
    ob = bpy.data.objects.new(name, cu)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def sphere(name, c, r, mat, squash=1.0, flat=1.0):
    """squash scales y (up), flat scales the axis facing away from her (z)."""
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=10, radius=r)
    for v in bm.verts:
        v.co = g2b(c[0] + v.co.x, c[1] + v.co.z * squash, c[2] + v.co.y * flat)
    return obj(name, bm, [mat])


def rim_face(name, origin, au, an, L, kind):
    """One face of the rim, L long, from YB up to the board, facing an. 'relief': carved cinnabar cloud scrolls between
    gilt rails (a height field). 'openwork': a pierced gilt key-fret 1.5 mm thick, standing proud of the dark core."""
    H, rail = YT - 0.007 - YB, 2
    cell = 0.0008 if kind == "relief" else 0.0022   # the scroll lines are ~1.8 mm wide: 2.2 mm cells smeared them (19 Dec proof)
    if LOD == "game" and kind == "relief":
        cell = 0.0024                               # game grid: the rails stay geometry, the scrolls come from the bake
    rail = rail if kind != "relief" else round(rail * 0.0022 / cell)
    nu, nv = max(2, round(L / cell)), max(2 * rail + 5, round(H / cell))
    if LOD == "game" and kind == "relief":
        nu = max(2, round(L / 0.02))                # the rails run the length unchanged: long columns, the bake draws the scrolls
    o, au, av, an = Vector(origin), Vector(au), Vector((0, 1, 0)), Vector(an)
    bm = bmesh.new()

    def at(i, j, h):
        return g2b(*(o + au * (L * i / nu) + av * (H * j / nv) + an * h))

    if kind == "relief":
        def height(i, j):
            if j < rail or j > nv - rail:
                return 0.0018                                  # the gilt rails stand proud
            if LOD == "game":
                return 0.0
            k = 0.026                                          # one scroll per 2.6 cm
            cu, cv = (L * i / nu) % k - k / 2, H * j / nv - H / 2
            r, a = math.hypot(cu, cv * 1.25), math.atan2(cv, cu)
            return 0.0012 if r < 0.0125 and abs((r / 0.0042 - a / (2 * math.pi)) % 1.0 - 0.5) > 0.28 else 0.0
        V = [[bm.verts.new(at(i, j, height(i, j))) for j in range(nv + 1)] for i in range(nu + 1)]
        for i in range(nu):
            for j in range(nv):
                f = bm.faces.new((V[i][j], V[i + 1][j], V[i + 1][j + 1], V[i][j + 1]))
                f.material_index = 0 if j < rail or j >= nv - rail else 1
        return obj(name, bm, [GILT, CINN], smooth=False)   # flat: crisp carved walls
    V = [[bm.verts.new(at(i, j, 0.0004)) for j in range(nv + 1)] for i in range(nu + 1)]
    for i in range(nu):
        for j in range(nv):
            if j < rail or j >= nv - rail or FRET[(j - rail) % 5][i % 5] == "1":
                bm.faces.new((V[i][j], V[i + 1][j], V[i + 1][j + 1], V[i][j + 1]))
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    ob = obj(name, bm, [GILT], smooth=False)
    md = ob.modifiers.new("thick", "SOLIDIFY")
    md.thickness, md.offset = 0.0015, 1.0
    return ob


# ------------------------------------------------------------------------------------------------------------- the crown
crown = []
core_top = YT - 0.007
crown.append(box("SM_Crown_Core", (CX0 + 0.001, YB, Z0 + 0.001), (CX1 - 0.001, core_top, Z1 - 0.001), UNDER))
crown.append(box("SM_Crown_Board", (CX0 - 0.004, core_top, Z0 - 0.004), (CX1 + 0.004, YT + 0.001, Z1 + 0.004), BLACK, 0.0012))
# the board's top face (20 Dec: a bare black slab read flat in storyboard frames 4-5): an aged warm-black lacquer panel inset
# in the board, ringed by a gilt line so the top keeps an edge; the outer gilt edge is the binding below
TI, TL = 0.012, 0.007                                           # panel inset from the board edge; gilt line inset
crown.append(box("SM_Crown_TopPanel", (CX0 + TI, YT + 0.001, Z0 + TI), (CX1 - TI, YT + 0.0022, Z1 - TI), TOP, 0.0006))
crown.append(tube("SM_Crown_TopLine", [(CX0 + TL, YT + 0.0018, Z0 + TL), (CX1 - TL, YT + 0.0018, Z0 + TL),
                                       (CX1 - TL, YT + 0.0018, Z1 - TL), (CX0 + TL, YT + 0.0018, Z1 - TL)], 0.0011, GILT, closed=True))
kind = "relief" if OPT == "1" else "openwork"
for k, (o, au, an, L) in enumerate((
        ((CX0, YB, Z1), (1, 0, 0), (0, 0, 1), CX1 - CX0),          # front
        ((CX1, YB, Z0), (-1, 0, 0), (0, 0, -1), CX1 - CX0),        # back
        ((CX0, YB, Z0), (0, 0, 1), (-1, 0, 0), Z1 - Z0),         # her right
        ((CX1, YB, Z1), (0, 0, -1), (1, 0, 0), Z1 - Z0))):       # her left
    crown.append(rim_face("SM_Crown_Rim%d" % k, o, au, an, L, kind))
for y, d in ((YT + 0.001, 0.0045), (YB + 0.001, 0.0018)):       # bindings round the board edge and the rim foot
    crown.append(tube("SM_Crown_Binding", [(CX0 - d, y, Z0 - d), (CX1 + d, y, Z0 - d), (CX1 + d, y, Z1 + d), (CX0 - d, y, Z1 + d)],
                      0.0022, GILT, closed=True))
W, T = 0.018, 0.0016                                            # corner mounts: an L of gilt sheet, two rivets per leg
for cx, cz in ((CX0, Z1), (CX1, Z1), (CX0, Z0), (CX1, Z0)):
    sx, sz = (1 if cx == CX0 else -1), (-1 if cz == Z1 else 1)   # pointing along the faces, into the crown
    ox, oz = -sx * T, -sz * T                                   # out of the faces
    crown.append(box("SM_Crown_Mount", (min(cx + ox, cx + sx * W), YB, min(cz, cz + oz)),
                     (max(cx + ox, cx + sx * W), core_top, max(cz, cz + oz)), GILT, 0.0005))
    crown.append(box("SM_Crown_Mount", (min(cx, cx + ox), YB, min(cz + oz, cz + sz * W)),
                     (max(cx, cx + ox), core_top, max(cz + oz, cz + sz * W)), GILT, 0.0005))
    for y in (YB + 0.010, core_top - 0.010):
        crown.append(sphere("SM_Crown_Rivet", (cx + sx * 0.011, y, cz + oz * 1.6), 0.0018, GILT, flat=0.6))
        crown.append(sphere("SM_Crown_Rivet", (cx + ox * 1.6, y, cz + sz * 0.011), 0.0018, GILT, flat=0.6))
for x in STRANDS:                                               # a gilt cap and ring where each strand hangs
    crown.append(sphere("SM_Crown_BeadCap", (x, YB - 0.0015, STRAND_Z), 0.0058, GILT, squash=0.7))
    crown.append(tube("SM_Crown_BeadRing", [(x, YB - 0.0065 + 0.0028 * math.sin(a), STRAND_Z + 0.0028 * math.cos(a))
                                            for a in (i * math.pi / 6 for i in range(12))], 0.0008, GILT, closed=True))
for x, s in ((CX0 + 0.006, -1), (CX1 - 0.006, 1)):                # ear-beads on silk cords, where the brackets hung
    low = (x + s * 0.010, 0.70, 0.05)
    crown.append(tube("SM_Crown_EarCord", [(x, YB, 0.06), (x + s * 0.008, 0.745, 0.056), low], 0.0013, CORD))
    crown.append(sphere("SM_Crown_EarCap", (low[0], low[1] - 0.001, low[2]), 0.0036, GILT, squash=0.6))
    crown.append(sphere("SM_Crown_EarBead", (low[0], low[1] - 0.011, low[2]), 0.0095, STONE))
crown.append(tube("SM_Crown_Hairpin", [(CX0 + 0.03, 0.862, -0.025), (CX1 - 0.03, 0.862, -0.025)], 0.0026, GILT))
for x in (CX0 + 0.03, CX1 - 0.03):
    crown.append(sphere("SM_Crown_PinEnd", (x, 0.862, -0.025), 0.0055, GILT))


# --------------------------------------------------------------------------------------------------------------- the fan
def fan_pt(r, a_deg, dz=0.0):
    a = math.radians(a_deg)
    cup = -0.028 * max(0.0, (r - 0.10) / (FAN_R - 0.10)) ** 2   # the leaf cups back, away from her
    return Vector((FAN_C[0] + r * math.cos(a), FAN_C[1] + r * math.sin(a), FAN_Z + cup + dz))


R_IN, NR, NA = 0.16, 14, 6
step = (FAN_A1 - FAN_A0) / (RIBS - 1)
fan = []
bm = bmesh.new()
paint = bm.verts.layers.float.new("paint")
for k in range(RIBS - 1):
    grid = []
    for i in range(NR + 1):
        r = R_IN + (FAN_R - R_IN) * i / NR
        row = []
        for jj in range(NA + 1):
            t = jj / NA
            sag = -0.0035 * math.sin(math.pi * t) * (r - R_IN) / (FAN_R - R_IN)   # silk sags between the ribs
            v = bm.verts.new(g2b(*fan_pt(r, FAN_A0 + step * (k + t), sag)))
            v[paint] = 1.0 if min(abs(r - (FAN_R - 0.018)), abs(r - (R_IN + 0.016))) < 0.0025 else 0.0
            row.append(v)
        grid.append(row)
    for i in range(NR):
        for jj in range(NA):
            bm.faces.new((grid[i][jj], grid[i + 1][jj], grid[i + 1][jj + 1], grid[i][jj + 1]))
leaf = obj("SM_Fan_Leaf", bm, [SILK])
md = leaf.modifiers.new("thick", "SOLIDIFY")
md.thickness, md.offset = 0.0012, 0.0
fan.append(leaf)
for k in range(RIBS):
    a = FAN_A0 + step * k
    guard = k in (0, RIBS - 1)                                  # the two guard sticks are heavier
    side = Vector((-math.sin(math.radians(a)), math.cos(math.radians(a)), 0))
    bm = bmesh.new()
    segs = 16
    for i in range(segs + 1):
        r = 0.035 + (FAN_R + 0.004 - 0.035) * i / segs
        w = (0.0060 if guard else 0.0042) * (1.0 - 0.35 * i / segs)
        th = 0.0034 if guard else 0.0026
        c = fan_pt(r, a)
        for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            bm.verts.new(g2b(*(c + side * (sx * w) + Vector((0, 0, sz * th)))))
    bm.verts.ensure_lookup_table()
    vs = bm.verts
    for i in range(segs):
        for q in range(4):
            a0, a1 = i * 4 + q, i * 4 + (q + 1) % 4
            bm.faces.new((vs[a0], vs[a1], vs[a1 + 4], vs[a0 + 4]))
    bm.faces.new([vs[q] for q in range(4)][::-1])
    bm.faces.new([vs[segs * 4 + q] for q in range(4)])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    rib = obj("SM_Fan_Rib", bm, [BLACK], smooth=False)
    md = rib.modifiers.new("bevel", "BEVEL")
    md.width, md.segments = 0.0008, 2
    fan.append(rib)
    fan.append(sphere("SM_Fan_TipCap", fan_pt(FAN_R + 0.006, a), 0.0042, GILT, flat=0.8))
    fan.append(sphere("SM_Fan_RibCollar", fan_pt(R_IN, a), 0.0036, GILT, flat=0.8))
for r, rad in ((FAN_R - 0.001, 0.0030), (R_IN, 0.0026)):
    fan.append(tube("SM_Fan_Binding", [fan_pt(r, FAN_A0 + (FAN_A1 - FAN_A0) * i / 96) for i in range(97)], rad, GILT))
fan.append(sphere("SM_Fan_Hub", fan_pt(0.0, 90, 0.002), 0.034, GILT, flat=0.25))
fan.append(sphere("SM_Fan_HubRivet", fan_pt(0.0, 90, 0.010), 0.011, GILT, flat=0.6))

dg = bpy.context.evaluated_depsgraph_get()
tris = {name: sum(sum(len(p.vertices) - 2 for p in o.evaluated_get(dg).to_mesh().polygons) for o in parts if o.type == "MESH")
        for name, parts in (("crown", crown), ("fan", fan))}
print("REGALIA crown %s (%s): %d parts; fan %d parts; mesh tris (curves not counted) %s" % (OPT, kind, len(crown), len(fan), tris))
