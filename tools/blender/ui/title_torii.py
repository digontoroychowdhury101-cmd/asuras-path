"""Build, bake and preview the title screen's stone torii.

    blender -b -P tools/blender/ui/title_torii.py -- \
        [--out assets/source/ui/title_torii] [--preview work/title-torii] \
        [--hdri work/title-sky/download/qwantani_sunset_puresky/qwantani_sunset_puresky_4k.hdr] \
        [--size 2048] [--samples 96] [--report work/title-torii/state.json] [--look-only]

A weathered granite myojin torii at the size of the Part torii it replaces in
src/loading/TitleScene.luau (1 Blender unit = 1 stud): round pillars that taper and lean 2 degrees
inward on rounded footings, daiwa collars, a nuki tie beam held by kusabi wedges, a gakuzuka strut,
and a shimaki and kasagi that lift toward their ends, the kasagi's end faces cut so the tips rise.

One mesh, SM_TitleTorii, under the 18k-triangle sub-mesh cap. Its procedural granite (moss on the
upward faces and the feet, lichen, rain streaks, worn edges) is original and baked to one 2048 set:
T_TitleTorii_Color (sRGB), _Normal (OpenGL tangent, as Roblox reads it) and _Roughness. The mesh is
exported as SM_TitleTorii.glb with its origin on the ground between the footings.

Previews: the title camera (282 studs out, 4.5 studs above the base, the gate on the right third,
the sun 35.5 degrees left of the view and 6 degrees up) and a close three-quarter view.
"""

import argparse
import json
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
parser = argparse.ArgumentParser()
parser.add_argument("--out", default="assets/source/ui/title_torii")
parser.add_argument("--preview", default="work/title-torii")
parser.add_argument("--hdri", default="work/title-sky/download/qwantani_sunset_puresky/qwantani_sunset_puresky_4k.hdr")
parser.add_argument("--size", type=int, default=2048)
parser.add_argument("--samples", type=int, default=96)
parser.add_argument("--report", default="")
parser.add_argument("--look-only", action="store_true", help="Preview the procedural material; no bake or export")
args = parser.parse_args(argv)

# Heights in studs, from the ground under the footings.
HALF_SPAN = 13.5          # pillar centres at the foot
LEAN = math.radians(2.0)  # uchikorobi: the pillars lean in
PLINTH_TOP = 1.0
FOOT_TOP = 2.6
PILLAR_BASE = 1.6
PILLAR_TOP = 38.6
PILLAR_R = (1.85, 1.55)
SHIMAKI_Z, SHIMAKI_H, SHIMAKI_D, SHIMAKI_L = 38.9, 2.0, 2.9, 23.0
KASAGI_H, KASAGI_D, KASAGI_L = 2.9, 3.9, 26.5
NUKI_Z, NUKI_H, NUKI_D, NUKI_L = 31.5, 2.4, 1.7, 17.6
SORI = 2.2                 # how far the kasagi tips lift above its middle


def sori(x: float) -> float:
    return SORI * (min(abs(x), KASAGI_L) / KASAGI_L) ** 2.4


def pillar_x(side: int, z: float) -> float:
    return side * (HALF_SPAN - (z - PILLAR_BASE) * math.tan(LEAN))


# ---------------------------------------------------------------- scene
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
root = bpy.data.collections.new("COL_TitleTorii")
scene.collection.children.link(root)
cols = {}
for name in ("COL_Geo", "COL_Camera", "COL_Reference"):
    c = bpy.data.collections.new(name)
    root.children.link(c)
    cols[name] = c


def link(obj, col="COL_Geo"):
    for c in obj.users_collection:
        c.objects.unlink(obj)
    cols[col].objects.link(obj)
    return obj


def mesh_object(name: str, bm: bmesh.types.BMesh):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(name, me)
    cols["COL_Geo"].objects.link(obj)
    return obj


def beam(name: str, half_len: float, height: float, depth: float, z0: float, segments: int,
         curve: bool, end_cut: float = 0.0, crown: float = 0.0):
    """A box along X with `segments` loops, its bottom at z0. `curve` lifts it by sori(x)."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=(half_len * 2, depth, height), verts=bm.verts)
    for i in range(1, segments):
        x = -half_len + 2 * half_len * i / segments
        geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
        bmesh.ops.bisect_plane(bm, geom=geom, plane_co=(x, 0, 0), plane_no=(1, 0, 0))
    for v in bm.verts:
        t = (v.co.z + height / 2) / height
        if end_cut and abs(abs(v.co.x) - half_len) < 1e-4:
            v.co.x += math.copysign((t - 0.5) * end_cut, v.co.x)
        if crown and t > 0.99:
            v.co.z -= crown * (v.co.y / (depth / 2)) ** 2
        v.co.z += z0 + height / 2 + (sori(v.co.x) if curve else 0.0)
    return mesh_object(name, bm)


def cylinder(name: str, r0: float, r1: float, z0: float, z1: float, verts: int, rings: int):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=verts, radius1=r0, radius2=r1, depth=z1 - z0)
    bmesh.ops.translate(bm, vec=(0, 0, (z0 + z1) / 2), verts=bm.verts)
    for i in range(1, rings):
        z = z0 + (z1 - z0) * i / rings
        geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
        bmesh.ops.bisect_plane(bm, geom=geom, plane_co=(0, 0, z), plane_no=(0, 0, 1))
    return mesh_object(name, bm)


def bevel(obj, width: float, segments: int = 2, angle: float = 40.0):
    mod = obj.modifiers.new("Bevel", "BEVEL")
    mod.width, mod.segments = width, segments
    mod.limit_method = "ANGLE"
    mod.angle_limit = math.radians(angle)
    return obj


parts = []
for side in (-1, 1):
    tag = "L" if side < 0 else "R"
    # Square plinth slab, then a rounded footing (kamebara) that the pillar sinks into.
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=(6.2, 6.2, PLINTH_TOP), verts=bm.verts)
    bmesh.ops.translate(bm, vec=(side * HALF_SPAN, 0, PLINTH_TOP / 2), verts=bm.verts)
    parts.append(bevel(mesh_object(f"SM_TitleTorii_Plinth{tag}", bm), 0.22, 3))

    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=32, v_segments=14, radius=2.7)
    bmesh.ops.scale(bm, vec=(1, 1, (FOOT_TOP - PLINTH_TOP) / 2.7), verts=bm.verts)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 0),
                           plane_no=(0, 0, 1), clear_inner=True)
    bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary])
    bmesh.ops.translate(bm, vec=(side * HALF_SPAN, 0, PLINTH_TOP - 0.05), verts=bm.verts)
    parts.append(mesh_object(f"SM_TitleTorii_Foot{tag}", bm))

    # Pillar and its daiwa collar, built upright on the foot's axis, then leaned in about the foot.
    lean = Matrix.Translation((side * HALF_SPAN, 0, PILLAR_BASE)) @ Matrix.Rotation(side * -LEAN, 4, "Y") \
        @ Matrix.Translation((-side * HALF_SPAN, 0, -PILLAR_BASE))
    pillar = cylinder(f"SM_TitleTorii_Pillar{tag}", PILLAR_R[0], PILLAR_R[1], PILLAR_BASE, PILLAR_TOP, 32, 10)
    pillar.data.transform(Matrix.Translation((side * HALF_SPAN, 0, 0)))
    pillar.data.transform(lean)
    parts.append(pillar)
    # The collar rises to meet the shimaki, which lifts a little by the pillar.
    top = PILLAR_TOP + sori(pillar_x(side, PILLAR_TOP)) + 0.32
    daiwa = cylinder(f"SM_TitleTorii_Daiwa{tag}", 1.98, 1.98, PILLAR_TOP - 1.3, top, 32, 1)
    daiwa.data.transform(Matrix.Translation((side * HALF_SPAN, 0, 0)))
    daiwa.data.transform(lean)
    parts.append(bevel(daiwa, 0.12, 2))

    # Kusabi wedge on the pillar's outer face, through the nuki.
    px = pillar_x(side, NUKI_Z)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=(0.75, 2.1, 3.0), verts=bm.verts)
    for v in bm.verts:
        if v.co.z < 0:
            v.co.y *= 0.72
    bmesh.ops.translate(bm, vec=(px + side * (PILLAR_R[0] + 0.25), 0, NUKI_Z), verts=bm.verts)
    parts.append(bevel(mesh_object(f"SM_TitleTorii_Kusabi{tag}", bm), 0.08, 2))

parts.append(bevel(beam("SM_TitleTorii_Nuki", NUKI_L, NUKI_H, NUKI_D, NUKI_Z - NUKI_H / 2, 24, False), 0.14, 2))
parts.append(bevel(beam("SM_TitleTorii_Gakuzuka", 1.15, SHIMAKI_Z - (NUKI_Z + NUKI_H / 2), 1.45,
                        NUKI_Z + NUKI_H / 2, 1, False), 0.1, 2))
parts.append(bevel(beam("SM_TitleTorii_Shimaki", SHIMAKI_L, SHIMAKI_H, SHIMAKI_D, SHIMAKI_Z, 48, True), 0.14, 2))
parts.append(bevel(beam("SM_TitleTorii_Kasagi", KASAGI_L, KASAGI_H, KASAGI_D, SHIMAKI_Z + SHIMAKI_H, 64, True,
                        end_cut=1.5, crown=0.28), 0.18, 3))

# Apply modifiers and join into one mesh.
for obj in parts:
    bpy.context.view_layer.objects.active = obj
    for mod in list(obj.modifiers):
        bpy.ops.object.modifier_apply(modifier=mod.name)
bpy.ops.object.select_all(action="DESELECT")
for obj in parts:
    obj.select_set(True)
torii = parts[0]
bpy.context.view_layer.objects.active = torii
bpy.ops.object.join()
torii.name = torii.data.name = "SM_TitleTorii"
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.mesh.remove_doubles(threshold=0.0001)
bpy.ops.mesh.normals_make_consistent(inside=False)
bpy.ops.uv.smart_project(angle_limit=math.radians(50), island_margin=0.004, area_weight=0.0, scale_to_bounds=False)
bpy.ops.object.mode_set(mode="OBJECT")
try:
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(35))
except Exception:  # older builds: flat shading still bakes correctly
    bpy.ops.object.shade_flat()


# ---------------------------------------------------------------- granite material
def granite_material():
    mat = bpy.data.materials.new("MAT_TitleToriiGranite")
    mat.use_nodes = True
    nt = mat.node_tree
    N, L = nt.nodes, nt.links
    N.clear()
    out = N.new("ShaderNodeOutputMaterial")
    bsdf = N.new("ShaderNodeBsdfPrincipled")
    L.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    coord = N.new("ShaderNodeTexCoord").outputs["Object"]
    geo = N.new("ShaderNodeNewGeometry")

    def noise(scale, detail=6.0, rough=0.55, vec=None):
        n = N.new("ShaderNodeTexNoise")
        n.inputs["Scale"].default_value = scale
        n.inputs["Detail"].default_value = detail
        n.inputs["Roughness"].default_value = rough
        L.new(vec if vec is not None else coord, n.inputs["Vector"])
        return n.outputs["Fac"]

    def ramp(fac, stops):
        r = N.new("ShaderNodeValToRGB")
        r.color_ramp.elements[0].position, r.color_ramp.elements[0].color = stops[0][0], (*stops[0][1], 1)
        r.color_ramp.elements[1].position, r.color_ramp.elements[1].color = stops[-1][0], (*stops[-1][1], 1)
        for pos, col in stops[1:-1]:
            e = r.color_ramp.elements.new(pos)
            e.color = (*col, 1)
        L.new(fac, r.inputs["Fac"])
        return r.outputs["Color"]

    def maprange(value, a, b, c=0.0, d=1.0):
        m = N.new("ShaderNodeMapRange")
        m.interpolation_type = "SMOOTHSTEP"
        m.inputs["From Min"].default_value, m.inputs["From Max"].default_value = a, b
        m.inputs["To Min"].default_value, m.inputs["To Max"].default_value = c, d
        L.new(value, m.inputs["Value"])
        return m.outputs["Result"]

    def math_op(op, a, b=None):
        m = N.new("ShaderNodeMath")
        m.operation = op
        for i, val in enumerate((a, b)):
            if val is None:
                continue
            if isinstance(val, float):
                m.inputs[i].default_value = val
            else:
                L.new(val, m.inputs[i])
        return m.outputs[0]

    def mix(fac, a, b, blend="MIX"):
        m = N.new("ShaderNodeMix")
        m.data_type = "RGBA"
        m.blend_type = blend
        if isinstance(fac, float):
            m.inputs[0].default_value = fac
        else:
            L.new(fac, m.inputs[0])
        for sock, val in ((m.inputs[6], a), (m.inputs[7], b)):
            if isinstance(val, tuple):
                sock.default_value = (*val, 1)
            else:
                L.new(val, sock)
        return m.outputs[2]

    sep_n = N.new("ShaderNodeSeparateXYZ")
    L.new(geo.outputs["Normal"], sep_n.inputs[0])
    sep_p = N.new("ShaderNodeSeparateXYZ")
    L.new(geo.outputs["Position"], sep_p.inputs[0])
    up = maprange(sep_n.outputs["Z"], 0.35, 0.9)

    # Granite: broad tone drift, medium mottling, dark mica and pale feldspar specks.
    tone = ramp(noise(0.3, 4), [(0.3, (0.82, 0.8, 0.78)), (0.7, (1.06, 1.03, 0.98))])
    mottle = ramp(noise(2.4, 10, 0.62), [(0.35, (0.16, 0.155, 0.145)), (0.65, (0.27, 0.262, 0.245))])
    vor = N.new("ShaderNodeTexVoronoi")
    vor.inputs["Scale"].default_value = 26.0
    L.new(coord, vor.inputs["Vector"])
    specks = maprange(vor.outputs["Distance"], 0.02, 0.16, 1.0, 0.0)
    granite = mix(math_op("MULTIPLY", specks, 0.55), mottle, (0.08, 0.075, 0.07))
    pale = maprange(noise(18.0, 2), 0.62, 0.7)
    granite = mix(math_op("MULTIPLY", pale, 0.35), granite, (0.56, 0.54, 0.5))
    granite = mix(1.0, granite, tone, "MULTIPLY")
    # Old stone blackens in broad patches, and the splash zone above the ground is grimed.
    crust = maprange(noise(0.55, 8, 0.6), 0.45, 0.64)
    granite = mix(math_op("MULTIPLY", crust, 0.55), granite, (0.045, 0.043, 0.04))
    splash = maprange(sep_p.outputs["Z"], 6.0, 0.5)
    granite = mix(math_op("MULTIPLY", splash, 0.45), granite, (0.07, 0.058, 0.042))

    # Rain streaks run down the vertical faces; worn edges lighten, cavities darken.
    streak_vec = N.new("ShaderNodeVectorMath")
    streak_vec.operation = "MULTIPLY"
    streak_vec.inputs[1].default_value = (5.0, 5.0, 0.22)
    L.new(coord, streak_vec.inputs[0])
    streaks = math_op("MULTIPLY", maprange(noise(1.0, 5, 0.5, streak_vec.outputs[0]), 0.5, 0.72),
                      math_op("SUBTRACT", 1.0, up))
    granite = mix(math_op("MULTIPLY", streaks, 0.6), granite, (0.05, 0.048, 0.044))
    edges = maprange(geo.outputs["Pointiness"], 0.505, 0.56)
    cavity = maprange(geo.outputs["Pointiness"], 0.495, 0.44)
    granite = mix(math_op("MULTIPLY", edges, 0.25), granite, (0.42, 0.4, 0.37))
    granite = mix(math_op("MULTIPLY", cavity, 0.45), granite, (0.05, 0.045, 0.04))

    # Lichen: pale grey-green rosettes, a few rust-orange ones.
    lich_v = N.new("ShaderNodeTexVoronoi")
    lich_v.inputs["Scale"].default_value = 1.6
    L.new(coord, lich_v.inputs["Vector"])
    lichen = math_op("MULTIPLY", maprange(lich_v.outputs["Distance"], 0.22, 0.08),
                     maprange(noise(9.0, 4), 0.42, 0.58))
    granite = mix(math_op("MULTIPLY", lichen, 0.7), granite, (0.5, 0.52, 0.42))
    rust = math_op("MULTIPLY", maprange(lich_v.outputs["Distance"], 0.05, 0.02),
                   maprange(noise(0.8, 2), 0.55, 0.62))
    granite = mix(math_op("MULTIPLY", rust, 0.8), granite, (0.46, 0.27, 0.1))

    # Moss: on the faces turned to the sky and in a band around the feet, patchy.
    patch = maprange(noise(0.75, 8, 0.6), 0.44, 0.6)
    foot = math_op("MULTIPLY", maprange(sep_p.outputs["Z"], 12.0, 1.0), maprange(noise(1.4, 6), 0.38, 0.56))
    moss = math_op("MAXIMUM", math_op("MULTIPLY", up, patch), foot)
    moss_col = ramp(noise(7.0, 6), [(0.3, (0.045, 0.062, 0.02)), (0.7, (0.12, 0.15, 0.045))])
    color = mix(moss, granite, moss_col)
    L.new(color, bsdf.inputs["Base Color"])

    rough_stone = maprange(noise(2.4, 10, 0.62), 0.3, 0.7, 0.9, 0.78)
    rough = math_op("ADD", math_op("MULTIPLY", math_op("SUBTRACT", 0.96, rough_stone), moss), rough_stone)
    rough = math_op("SUBTRACT", rough, math_op("MULTIPLY", streaks, 0.12))
    L.new(rough, bsdf.inputs["Roughness"])
    bsdf.inputs["Specular IOR Level"].default_value = 0.35

    height = math_op("ADD", noise(6.0, 12, 0.6), math_op("MULTIPLY", vor.outputs["Distance"], 0.35))
    height = math_op("ADD", height, math_op("MULTIPLY", moss, noise(22.0, 4)))
    bump = N.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.55
    bump.inputs["Distance"].default_value = 0.06
    L.new(height, bump.inputs["Height"])
    L.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


granite = granite_material()
torii.data.materials.clear()
torii.data.materials.append(granite)

tris = sum(len(p.vertices) - 2 for p in torii.data.polygons)


def scene_state():
    bb = [torii.matrix_world @ Vector(c) for c in torii.bound_box]
    lo = [min(v[i] for v in bb) for i in range(3)]
    hi = [max(v[i] for v in bb) for i in range(3)]
    return {
        "collections": {c.name: [o.name for o in c.objects] for c in bpy.data.collections},
        "objects": [{"name": o.name, "type": o.type, "verts": len(o.data.vertices) if o.type == "MESH" else None,
                     "tris": sum(len(p.vertices) - 2 for p in o.data.polygons) if o.type == "MESH" else None,
                     "materials": [m.name for m in o.data.materials] if o.type == "MESH" else []}
                    for o in bpy.data.objects],
        "bounds": {"min": lo, "max": hi, "size": [h - l for h, l in zip(hi, lo)],
                   "centre": [(h + l) / 2 for h, l in zip(hi, lo)]},
        "uv_layers": [uv.name for uv in torii.data.uv_layers],
        "images": [i.name for i in bpy.data.images],
        "render": {"engine": scene.render.engine},
    }


state = scene_state()
print("TORII", json.dumps({"tris": tris, "bounds": state["bounds"]}))
if tris > 18000:
    raise SystemExit(f"SM_TitleTorii has {tris} tris, over the 18k sub-mesh cap")
if args.report:
    os.makedirs(os.path.dirname(os.path.abspath(args.report)), exist_ok=True)
    with open(args.report, "w") as handle:
        json.dump(state, handle, indent=1)

# ---------------------------------------------------------------- bake
render = scene.render
render.engine = "CYCLES"
scene.cycles.device = "CPU"
os.makedirs(args.out, exist_ok=True)
os.makedirs(args.preview, exist_ok=True)

if not args.look_only:
    nt = granite.node_tree
    bake = scene.render.bake
    bake.margin = 16
    bake.use_clear = True
    bpy.ops.object.select_all(action="DESELECT")
    torii.select_set(True)
    bpy.context.view_layer.objects.active = torii
    baked = {}
    for kind, label, colorspace, samples in (("DIFFUSE", "Color", "sRGB", 4), ("ROUGHNESS", "Roughness", "Non-Color", 4),
                                             ("NORMAL", "Normal", "Non-Color", 8)):
        img = bpy.data.images.new(f"T_TitleTorii_{label}", args.size, args.size, alpha=False, float_buffer=False)
        img.colorspace_settings.name = colorspace
        node = nt.nodes.new("ShaderNodeTexImage")
        node.image = img
        nt.nodes.active = node
        scene.cycles.samples = samples
        if kind == "DIFFUSE":
            bpy.ops.object.bake(type="DIFFUSE", pass_filter={"COLOR"}, margin=16, use_clear=True)
        elif kind == "NORMAL":
            bake.normal_space = "TANGENT"
            bpy.ops.object.bake(type="NORMAL", margin=16, use_clear=True)
        else:
            bpy.ops.object.bake(type=kind, margin=16, use_clear=True)
        path = os.path.abspath(os.path.join(args.out, f"T_TitleTorii_{label}.png"))
        img.filepath_raw = path
        img.file_format = "PNG"
        img.save()
        nt.nodes.remove(node)
        baked[label] = img
        print("BAKED", path)

    # The baked material is what the previews render and what the GLB carries.
    mat = bpy.data.materials.new("MAT_TitleTorii_Baked")
    mat.use_nodes = True
    n2 = mat.node_tree
    b2 = next(n for n in n2.nodes if n.type == "BSDF_PRINCIPLED")
    tc = n2.nodes.new("ShaderNodeTexImage")
    tc.image = baked["Color"]
    tr = n2.nodes.new("ShaderNodeTexImage")
    tr.image = baked["Roughness"]
    tn = n2.nodes.new("ShaderNodeTexImage")
    tn.image = baked["Normal"]
    nm = n2.nodes.new("ShaderNodeNormalMap")
    n2.links.new(tc.outputs["Color"], b2.inputs["Base Color"])
    n2.links.new(tr.outputs["Color"], b2.inputs["Roughness"])
    n2.links.new(tn.outputs["Color"], nm.inputs["Color"])
    n2.links.new(nm.outputs["Normal"], b2.inputs["Normal"])
    b2.inputs["Specular IOR Level"].default_value = 0.35
    torii.data.materials.clear()
    torii.data.materials.append(mat)

    glb = os.path.abspath(os.path.join(args.out, "SM_TitleTorii.glb"))
    bpy.ops.object.select_all(action="DESELECT")
    torii.select_set(True)
    bpy.ops.export_scene.gltf(filepath=glb, export_format="GLB", use_selection=True, export_apply=True,
                              export_materials="PLACEHOLDER", export_yup=True)
    print("EXPORTED", glb)
    with open(os.path.join(args.out, "SM_TitleTorii.json"), "w") as handle:
        json.dump({"tris": tris, **state["bounds"]}, handle, indent=1)

# ---------------------------------------------------------------- previews
world = bpy.data.worlds.new("WLD_TitleDusk")
scene.world = world
world.use_nodes = True
wn = world.node_tree
bg = next(n for n in wn.nodes if n.type == "BACKGROUND")
if os.path.exists(args.hdri):
    env = wn.nodes.new("ShaderNodeTexEnvironment")
    env.image = bpy.data.images.load(os.path.abspath(args.hdri))
    wn.links.new(env.outputs["Color"], bg.inputs["Color"])
bg.inputs["Strength"].default_value = 0.55

# Title layout (Blender = Roblox (-x, z, y) in the title origin's frame): camera at eye height over
# the origin, torii 260 out and 108 to the right, turned -14 degrees.
torii.location = (-108.0, -260.0, 3.0)
torii.rotation_euler = (0, 0, math.radians(-14))
ground = bpy.data.objects.new("SM_PreviewGround", bpy.data.meshes.new("SM_PreviewGround"))
gb = bmesh.new()
bmesh.ops.create_grid(gb, x_segments=1, y_segments=1, size=3000)
gb.to_mesh(ground.data)
gb.free()
cols["COL_Reference"].objects.link(ground)
gm = bpy.data.materials.new("MAT_PreviewGround")
gm.use_nodes = True
gbsdf = next(n for n in gm.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
gbsdf.inputs["Base Color"].default_value = (0.075, 0.058, 0.034, 1)
gbsdf.inputs["Roughness"].default_value = 1.0
ground.data.materials.append(gm)
mound = bpy.data.objects.new("SM_PreviewMound", bpy.data.meshes.new("SM_PreviewMound"))
mb = bmesh.new()
bmesh.ops.create_uvsphere(mb, u_segments=48, v_segments=16, radius=1.0)
bmesh.ops.scale(mb, vec=(60, 44, 3.2), verts=mb.verts)
mb.to_mesh(mound.data)
mb.free()
cols["COL_Reference"].objects.link(mound)
mound.location = (-108.0, -260.0, 0.0)
mound.rotation_euler = (0, 0, math.radians(-14))
mound.data.materials.append(gm)

sun_vec = Vector((math.sin(math.radians(35.5)), -math.cos(math.radians(35.5)), math.tan(math.radians(6.1)))).normalized()
sun = bpy.data.objects.new("LGT_Sun", bpy.data.lights.new("LGT_Sun", "SUN"))
cols["COL_Camera"].objects.link(sun)
sun.data.energy = 3.2
sun.data.color = (1.0, 0.64, 0.38)
sun.data.angle = math.radians(1.2)
sun.rotation_euler = (-sun_vec).to_track_quat("-Z", "Y").to_euler()

cam = bpy.data.objects.new("CAM_Title", bpy.data.cameras.new("CAM_Title"))
cols["COL_Camera"].objects.link(cam)
scene.camera = cam
render.resolution_x, render.resolution_y = 1920, 1080
render.image_settings.file_format = "PNG"
scene.cycles.samples = args.samples
scene.cycles.use_denoising = True
scene.view_settings.view_transform = "AgX"


def shot(name, loc, target, fov_v):
    cam.location = loc
    cam.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    cam.data.sensor_fit = "VERTICAL"
    cam.data.angle_y = math.radians(fov_v)
    render.filepath = os.path.abspath(os.path.join(args.preview, f"{name}.png"))
    bpy.ops.render.render(write_still=True)
    print("RENDERED", render.filepath)


shot("title_camera", (0, 0, 7.5), (0, -260, 26.0), 70)
centre = Vector((-108.0, -260.0, 3.0 + 22.0))
shot("close_three_quarter", centre + Vector((48, 62, -12)), centre + Vector((0, 0, 2)), 40)
