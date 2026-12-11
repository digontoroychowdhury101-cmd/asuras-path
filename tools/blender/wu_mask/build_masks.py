"""Hester's lacquered mask (creator, 10 Dec: "she has no facial features, we need to build some sort of lacquered mask").

    blender -b work/boss_import/wu/rig_p1/SovereignWuPhase1_rig.blend --python tools/blender/wu_mask/build_masks.py -- OUT_DIR [A,B,C,none] [p1]
    blender -b work/boss_import/wu/rig_p2/SovereignWuPhase2_rig.blend --python tools/blender/wu_mask/build_masks.py -- OUT_DIR A,B,C,none p2

Builds each design from mask_shape.py (the shell, the carved face and each design's inlay) as a rigid mesh that hangs in
front of her fringe and behind the bead strings, from two silk cords through dark bronze rings, tied under the hat's front
frame. Renders front, three-quarter and fight distance (EEVEE) into OUT_DIR, "none" renders her as she is now, and
head_px_<fit>.json gives her head's pixel in the fight-distance frame for the sheet's inset. Nothing is saved to the rig .blend.
check_fit.py measures the clearance to her face and the beads (numpy, from the rig glb)."""
import json
import math
import os
import sys

import bmesh
import bpy
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mask_shape as M  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1:]
OUT = argv[0]
WANT = (argv[1] if len(argv) > 1 else "A,B,C,none").split(",")
FIT = argv[2] if len(argv) > 2 else "p1"   # p2: the remnant left after the mask breaks at Vow Unmade
M.use_fit(FIT)
os.makedirs(OUT, exist_ok=True)
print("BLENDER", bpy.app.version_string)


def g2b(x, y, z):
    """glTF (x left, y up, z forward) to Blender (x, -z, y): she faces -Y in the rig .blend."""
    return Vector((x, -z, y))


TAGS = ["lacquer", "eye", "brow", "gilt", "repair", "bone", "lip", "wash", "tear", "edge", "back", "break", "under"]


def build_mask(kind):
    pts = M.grid(kind)
    bm = bmesh.new()
    F = [[bm.verts.new(g2b(*q[0])) if q else None for q in row] for row in pts[1:]]
    B = [[bm.verts.new(g2b(*q[1])) if q else None for q in row] for row in pts[1:]]
    c = pts[0][0]   # ring 0 is the centre point repeated: one shared vertex, front and back
    cf, cb = (bm.verts.new(g2b(*c[0])), bm.verts.new(g2b(*c[1]))) if c else (None, None)
    F.insert(0, [cf] * len(pts[0]))
    B.insert(0, [cb] * len(pts[0]))
    back_of = {f: b for rf, rb in zip(F, B) for f, b in zip(rf, rb) if f}
    n, rings = len(pts[0]), len(pts) - 1
    fronts = []

    def face(vs, tag):
        if all(vs) and len(set(vs)) == len(vs):
            f = bm.faces.new(vs)
            f.material_index = TAGS.index(tag)
            return f

    for i in range(rings):
        for j in range(n):
            k = (j + 1) % n
            q = [pts[i][j], pts[i][k], pts[i + 1][k], pts[i + 1][j]]
            if not all(q):
                continue
            ts = [c[2] for c in q]
            tag = max(set(ts), key=ts.count)
            if i == 0:   # fans round the centre vertex
                fronts.append(face([F[0][j], F[1][j], F[1][k]], tag))
                face([B[0][j], B[1][k], B[1][j]], "back")
            else:
                fronts.append(face([F[i][j], F[i + 1][j], F[i + 1][k], F[i][k]], tag))
                face([B[i][j], B[i][k], B[i + 1][k], B[i + 1][j]], "back")
    rim = {v for v in F[rings] if v}
    for f in [f for f in fronts if f]:   # walls: the turned rim, and (P2) the broken edge showing the core
        for loop in f.loops:
            e = loop.edge
            if len([lf for lf in e.link_faces if lf in fronts]) == 1:
                a, b = loop.vert, loop.link_loop_next.vert
                face([b, a, back_of[a], back_of[b]], "edge" if a in rim and b in rim else "break")
    if kind in M.DETAIL:   # R: lacquer layer lines on cut walls, G: cavity (0.5 flat), B: polish on high points
        layer = bm.loops.layers.color.new("Relief")
        attr = {}
        for i, row in enumerate(pts):
            for j, q in enumerate(row):
                if q:
                    r = M.rim_radius(2 * math.pi * j / n) * (i / rings) * 0.999
                    u, v = r * math.cos(2 * math.pi * j / n), r * math.sin(2 * math.pi * j / n)
                    h, slope, lap = M.relief_attrs(kind, u, v)
                    wall = max(0.0, min(1.0, (slope - 0.04) / 0.08))
                    band = 1.0 if math.sin(h / 0.00045 * 2 * math.pi) > 0.55 else 0.0
                    attr[F[i][j]] = (wall * band, 0.5 + 0.5 * max(-1.0, min(1.0, lap / 2.0)), max(0.0, min(1.0, -lap / 2.0)), 1.0)
        for f in fronts:
            if f:
                for lp in f.loops:
                    lp[layer] = attr.get(lp.vert, (0.0, 0.5, 0.0, 1.0))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("SM_WuMask_" + kind)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    ob = bpy.data.objects.new("SM_WuMask_" + kind, me)
    bpy.context.scene.collection.objects.link(ob)
    for t in TAGS:
        me.materials.append(MATS[kind][t])
    return ob


def cord(name, pts, radius, mat):
    cu = bpy.data.curves.new(name, "CURVE")
    cu.dimensions, cu.bevel_depth, cu.bevel_resolution = "3D", radius, 4
    sp = cu.splines.new("BEZIER")
    sp.bezier_points.add(len(pts) - 1)
    for bp, p in zip(sp.bezier_points, pts):
        bp.co = p
        bp.handle_left_type = bp.handle_right_type = "AUTO"
    cu.materials.append(mat)
    ob = bpy.data.objects.new(name, cu)
    bpy.context.scene.collection.objects.link(ob)
    return ob


# where each cord leaves the mask (u, v) and where it is tied (glTF): P1 under the hat's front frame, behind the fringe;
# P2 back into her hair, since the hat is gone
ANCHORS = {"p1": [((-0.85, 0.45), lambda x, y: (x - 0.004, 0.786, 0.142)), ((0.85, 0.45), lambda x, y: (x + 0.004, 0.786, 0.142))],
           "p2": [((-0.85, 0.40), lambda x, y: (x - 0.012, y + 0.03, 0.12)), ((0.85, 0.60), lambda x, y: (x + 0.012, y + 0.03, 0.12))]}


def fittings(kind):
    """Two silk cords, each from a dark bronze ring at the mask's edge to where it is tied."""
    obs = []
    for (u0, v0), tie in ANCHORS[FIT]:
        a = math.atan2(v0, u0)
        r = M.rim_radius(a) * 0.93
        u, v = r * math.cos(a), r * math.sin(a)
        assert M.kept(u, v), (FIT, u0, v0)
        x, y = M.FACE_X + u * M.HALF_W, M.CY + v * M.HALF_H
        z = M.shell_z(x, y) + 0.0015
        top = tie(x, y)
        s = 1 if u0 > 0 else -1
        obs.append(cord("SM_WuMaskCord_%s_%d" % (kind, s),
                        [g2b(x, y, z), g2b((x + top[0]) / 2, (y + top[1]) / 2, (z + top[2]) / 2 - 0.004), g2b(*top)], 0.0013, MATS["cord"]))
        bpy.ops.mesh.primitive_torus_add(major_radius=0.0040, minor_radius=0.0011, location=g2b(x, y, z),
                                         rotation=(math.radians(90), 0, 0))
        ring = bpy.context.object
        ring.name = "SM_WuMaskRing_%s_%d" % (kind, s)
        ring.data.materials.append(MATS["bronze"])
        obs.append(ring)
    return obs


# ---------------------------------------------------------------------------------------------------------- materials
def io(sockets, ident):
    """A Mix node has an A, B and Result per data type under one name; pick the colour ones by identifier."""
    return next(x for x in sockets if x.identifier == ident)


def principled(name, base, rough, metal=0.0, coat=0.0, coat_rough=0.04, crackle=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*base, 1)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if coat:
        bsdf.inputs["Coat Weight"].default_value = coat
        bsdf.inputs["Coat Roughness"].default_value = coat_rough
    if crackle:   # fine crackle: voronoi cell edges darken the colour
        tc = nt.nodes.new("ShaderNodeTexCoord")
        vor = nt.nodes.new("ShaderNodeTexVoronoi")
        vor.feature = "DISTANCE_TO_EDGE"
        vor.inputs["Scale"].default_value = 260.0
        nt.links.new(tc.outputs["Object"], vor.inputs["Vector"])
        ramp = nt.nodes.new("ShaderNodeValToRGB")
        ramp.color_ramp.elements[0].position, ramp.color_ramp.elements[1].position = 0.0, 0.05
        nt.links.new(vor.outputs["Distance"], ramp.inputs["Fac"])
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        io(mix.inputs, "A_Color").default_value = (*(c * (1 - crackle) for c in base), 1)
        io(mix.inputs, "B_Color").default_value = (*base, 1)
        nt.links.new(ramp.outputs["Color"], mix.inputs["Factor"])
        nt.links.new(io(mix.outputs, "Result_Color"), bsdf.inputs["Base Color"])
    return m


def carved_lacquer(name, base):
    """A2's cinnabar: a clear coat over the red, the black under-layers in the cut walls, deeper red in the cavities and
    a polish on the high points, all read from the mesh's Relief colour (baked to the 2048 maps for Roblox)."""
    m = principled(name, base, 0.34, coat=1.0, coat_rough=0.06, crackle=0.12)
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    att = nt.nodes.new("ShaderNodeAttribute")
    att.attribute_name = "Relief"
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(att.outputs["Color"], sep.inputs["Color"])
    deep = nt.nodes.new("ShaderNodeMix")
    deep.data_type = "RGBA"
    nt.links.new(bsdf.inputs["Base Color"].links[0].from_socket, io(deep.inputs, "A_Color"))
    io(deep.inputs, "B_Color").default_value = (0.12, 0.010, 0.006, 1)
    cav = nt.nodes.new("ShaderNodeMapRange")       # cavity 0.5 (flat) .. 1 (deep) -> 0 .. 0.8
    cav.inputs["From Min"].default_value, cav.inputs["From Max"].default_value = 0.5, 1.0
    cav.inputs["To Max"].default_value = 0.8
    nt.links.new(sep.outputs["Green"], cav.inputs["Value"])
    nt.links.new(cav.outputs["Result"], deep.inputs["Factor"])
    lines = nt.nodes.new("ShaderNodeMix")
    lines.data_type = "RGBA"
    nt.links.new(io(deep.outputs, "Result_Color"), io(lines.inputs, "A_Color"))
    io(lines.inputs, "B_Color").default_value = (0.020, 0.014, 0.010, 1)   # the black lacquer laid under the red
    nt.links.new(sep.outputs["Red"], lines.inputs["Factor"])
    nt.links.new(io(lines.outputs, "Result_Color"), bsdf.inputs["Base Color"])
    rough = nt.nodes.new("ShaderNodeMapRange")     # polished high points 0.18, recesses 0.45
    rough.inputs["To Min"].default_value, rough.inputs["To Max"].default_value = 0.34, 0.18
    nt.links.new(sep.outputs["Blue"], rough.inputs["Value"])
    nt.links.new(rough.outputs["Result"], bsdf.inputs["Roughness"])
    return m


def twisted_cord(name, base):
    """Silk cord: a two-ply twist as a bump in object space (a cord is a few mm thick, so the bands read as a twist)."""
    m = principled(name, base, 0.55)
    nt = m.node_tree
    tc = nt.nodes.new("ShaderNodeTexCoord")
    wave = nt.nodes.new("ShaderNodeTexWave")
    wave.wave_type, wave.bands_direction = "BANDS", "DIAGONAL"
    wave.inputs["Scale"].default_value = 900.0
    nt.links.new(tc.outputs["Object"], wave.inputs["Vector"])
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.6
    nt.links.new(wave.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], nt.nodes["Principled BSDF"].inputs["Normal"])
    return m


# linear colours: cinnabar, black lacquer, bone, gilt, pale (ivory) lacquer
CINNABAR, BLACK, BONE, GILT, PALE = (0.30, 0.022, 0.010), (0.012, 0.010, 0.010), (0.70, 0.62, 0.48), (0.78, 0.52, 0.18), (0.62, 0.56, 0.45)
FACE = {"A": (CINNABAR, 0.30), "B": (BLACK, 0.15), "C": (PALE, 0.25), "A2": (CINNABAR, 0.12)}
MATS = {"cord": twisted_cord("MAT_MaskCord", (0.10, 0.015, 0.012)),
        "bronze": principled("MAT_MaskBronze", (0.14, 0.085, 0.05), 0.45, metal=1.0)}   # dark bronze, no green
for k in M.DESIGNS + M.DETAIL:
    col, crk = FACE[k]
    lac = carved_lacquer("MAT_Mask%s_Lacquer" % k, col) if k in M.DETAIL else principled("MAT_Mask%s_Lacquer" % k, col, 0.30, coat=1.0, crackle=crk)
    gilt = principled("MAT_Mask%s_Gilt" % k, GILT, 0.30, metal=1.0)
    black = principled("MAT_Mask%s_Black" % k, BLACK, 0.30, coat=1.0)
    red = principled("MAT_Mask%s_Red" % k, CINNABAR, 0.30, coat=1.0, crackle=0.2)
    MATS[k] = {"lacquer": lac, "gilt": gilt, "repair": gilt, "eye": black, "brow": black, "edge": gilt if k == "B" else black,
               "bone": principled("MAT_Mask%s_Bone" % k, BONE, 0.22, coat=0.7, coat_rough=0.10),
               "lip": black if k == "A" else red, "wash": red, "tear": red,
               "back": principled("MAT_Mask%s_Back" % k, (0.04, 0.025, 0.02), 0.75),
               "break": principled("MAT_Mask%s_Core" % k, (0.09, 0.055, 0.035), 0.85),   # the hemp-and-wood core
               "under": principled("MAT_Mask%s_Under" % k, (0.018, 0.013, 0.010), 0.55)}   # satin black under-layer


# ---------------------------------------------------------------------------------------------------------- render
def aim(ob, target):
    ob.rotation_euler = (Vector(target) - ob.location).to_track_quat("-Z", "Y").to_euler()


def light(name, loc, energy, size, color):
    ld = bpy.data.lights.new(name, "AREA")
    ld.energy, ld.size, ld.color = energy, size, color
    lo = bpy.data.objects.new(name, ld)
    sc.collection.objects.link(lo)
    lo.location = loc
    aim(lo, g2b(M.FACE_X, M.CY, 0.1))


def camera(name, loc, target, lens):
    cd = bpy.data.cameras.new(name)
    cd.lens = lens
    co = bpy.data.objects.new(name, cd)
    sc.collection.objects.link(co)
    co.location = loc
    aim(co, target)
    return co


sc = bpy.context.scene
sc.render.engine = "BLENDER_EEVEE"
sc.render.resolution_x = sc.render.resolution_y = 640
sc.view_settings.view_transform = "AgX"
for o in [o for o in bpy.data.objects if o.type in ("LIGHT", "CAMERA")]:
    bpy.data.objects.remove(o)
sc.world = sc.world or bpy.data.worlds.new("W")
sc.world.use_nodes = True
bg = sc.world.node_tree.nodes["Background"]
bg.inputs["Color"].default_value, bg.inputs["Strength"].default_value = (0.03, 0.03, 0.035, 1), 0.5
light("LGT_Key", g2b(0.9, 1.3, 1.4), 170, 0.6, (1.0, 0.90, 0.78))
light("LGT_Fill", g2b(-1.2, 0.7, 0.9), 30, 1.4, (0.70, 0.78, 1.0))
light("LGT_Rim", g2b(-0.5, 1.2, -1.2), 140, 0.5, (0.85, 0.8, 1.0))
face = g2b(M.FACE_X, M.CY, 0.12)
cams = {
    "front": camera("CAM_Front", face + Vector((0, -0.9, 0.04)), face + Vector((0, 0, 0.04)), 85),
    "q": camera("CAM_Q", face + Vector((0.55, -0.7, 0.08)), face + Vector((0, 0, 0.04)), 85),
    # close three-quarter from her left, raking under the key: the crack, the fret and the carving's depth
    "close": camera("CAM_Close", face + Vector((0.30, -0.36, 0.10)), face + Vector((0.01, 0, 0.03)), 85),
    # fight distance: she stands about 13 studs and the camera about 30 studs off; in rig units (1.85 tall) about 4.3
    # away, at Roblox's 70 degree vertical field
    "game": camera("CAM_Game", g2b(0.6, 0.55, 4.2), g2b(0.0, 0.1, 0.0), 25.7),
}
sc.camera = cams["game"]
bpy.context.view_layer.update()   # the cameras' matrices, before projecting through one
px = world_to_camera_view(sc, cams["game"], g2b(M.FACE_X, M.CY + 0.04, 0.12))
json.dump({"x": px.x, "y": 1 - px.y}, open(os.path.join(OUT, "head_px_%s.json" % FIT), "w"))
masks = {k: [build_mask(k)] + fittings(k) for k in WANT if k in M.DESIGNS + M.DETAIL}
for k, obs in masks.items():
    print("MASK %s design-mesh tris %d" % (k, sum(len(p.vertices) - 2 for p in obs[0].data.polygons)))
for k in WANT:
    for kk, obs in masks.items():
        for o in obs:
            o.hide_render = kk != k
    for name, cam in cams.items():
        sc.camera = cam
        sc.render.resolution_x = sc.render.resolution_y = 1080 if name == "game" else 640   # the game frame as a 1080p screen
        sc.render.filepath = os.path.join(OUT, "mask_%s%s_%s.png" % ("" if FIT == "p1" else FIT + "_", k, name))
        bpy.ops.render.render(write_still=True)
print("MASKS_DONE", WANT)
