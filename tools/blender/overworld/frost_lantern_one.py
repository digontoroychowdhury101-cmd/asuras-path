"""Frost_Lantern_One: the Frost_Lantern as ONE MeshPart (orchestrator ruling 09:55, 8 Dec; Snowfields sits at its MeshParts budget).

Joins the four upload sub-meshes (Stone, Iron, Snow, Glow) without touching a vertex, gives the join a fresh UV map cut on the
source islands' borders and the material borders, packed by surface area, and bakes the four source materials into one 2048
set: colour (sRGB), tangent normal, roughness and metalness (linear), plus an emissive mask that is white only on the lamp
glass, so a build-time SurfaceAppearance can light the glass alone. Exports one GLB primitive with the pivot where the source
had it, and reports the glass centre for the lamp light's attachment.

Run headless under work/vesperhold-claude/heavy.lock:
  blender -b --python-exit-code 1 -P tools/blender/overworld/frost_lantern_one.py
"""
import json
from pathlib import Path

import bpy

ROOT = Path(__file__).resolve().parents[3]
SRC = ROOT / "assets/source/overworld/upload/frostmere/Frost_Lantern.glb"
OUT = ROOT / "assets/source/overworld/upload/frostmere/Frost_Lantern_One.glb"
MAPS = ROOT / "assets/source/overworld/textures/frost_lantern_one"
SIZE, MARGIN = 2048, 16
NAME = "Frost_Lantern_One__Stone"  # the sub name picks the Frostmere Slate look; the maps carry the rest

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(SRC))
parts = [o for o in bpy.data.objects if o.type == "MESH"]
assert sorted(o.name for o in parts) == ["Frost_Lantern__Glow", "Frost_Lantern__Iron", "Frost_Lantern__Snow", "Frost_Lantern__Stone"]
glow_mat = bpy.data.materials["Frost_Glow"]
tris_before = sum(len(p.vertices) - 2 for o in parts for p in o.data.polygons)
pts_before = [o.matrix_world @ v.co for o in parts for v in o.data.vertices]

# --- join (geometry untouched) ------------------------------------------------------------------------------------------
for o in bpy.data.objects:
    o.select_set(o in parts)
body = bpy.data.objects["Frost_Lantern__Stone"]
bpy.context.view_layer.objects.active = body
bpy.ops.object.join()
body.name = body.data.name = NAME
me = body.data
assert sum(len(p.vertices) - 2 for p in me.polygons) == tris_before
mats = [s.material for s in body.material_slots]
glow_slot = mats.index(glow_mat)
glass_pts = [body.matrix_world @ me.vertices[i].co for p in me.polygons if p.material_index == glow_slot for i in p.vertices]
glass_centre = [round(sum(p[i] for p in glass_pts) / len(glass_pts), 3) for i in range(3)]

# --- the atlas UV: seams on the source islands and material borders, unwrapped, area-averaged, packed ---------------------
# The active UV map is switched only in Object Mode: set from Python inside Edit Mode it does not reach the edit mesh, and
# the first run (8 Dec 10:38) unwrapped the SOURCE map instead of the atlas. Layers are re-read by name after each mode change.
import numpy as np  # noqa: E402


def uvs(name):
    out = np.empty(len(me.loops) * 2, np.float32)
    me.uv_layers[name].data.foreach_get("uv", out)
    return out.reshape(-1, 2)


src_before = uvs("UVMap")
me.uv_layers.new(name="Atlas")
me.uv_layers.active = me.uv_layers["UVMap"]
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.select_all(action="SELECT")
bpy.ops.uv.seams_from_islands(mark_seams=True)
bpy.ops.mesh.select_all(action="DESELECT")
for slot in range(len(mats)):
    body.active_material_index = slot
    bpy.ops.object.material_slot_select()
    bpy.ops.mesh.region_to_loop()
    bpy.ops.mesh.mark_seam(clear=False)
    bpy.ops.mesh.select_all(action="DESELECT")
bpy.ops.object.mode_set(mode="OBJECT")
me.uv_layers.active = me.uv_layers["Atlas"]
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.select_all(action="SELECT")
bpy.ops.uv.unwrap(method="ANGLE_BASED", margin=0.0)
bpy.ops.uv.average_islands_scale()
bpy.ops.uv.pack_islands(rotate=True, margin_method="FRACTION", margin=MARGIN / SIZE)
bpy.ops.object.mode_set(mode="OBJECT")
me.uv_layers["Atlas"].active_render = True
assert me.uv_layers.active.name == "Atlas"
assert np.array_equal(uvs("UVMap"), src_before), "the source UVs changed"
atlas_uv = uvs("Atlas")
assert atlas_uv.min() >= 0.0 and atlas_uv.max() <= 1.0, f"atlas outside 0-1: {atlas_uv.min()} {atlas_uv.max()}"

# --- every source image samples the source UVMap; normal maps use its tangents --------------------------------------------
for mat in mats:
    nt = mat.node_tree
    uvn = nt.nodes.new("ShaderNodeUVMap")
    uvn.uv_map = "UVMap"
    for n in list(nt.nodes):
        if n.type == "TEX_IMAGE":
            nt.links.new(uvn.outputs["UV"], n.inputs["Vector"])
        elif n.type == "NORMAL_MAP":
            n.uv_map = "UVMap"

scene = bpy.context.scene
try:
    scene.render.engine = "CYCLES"
except TypeError as err:
    raise SystemExit(f"no Cycles: {err}")
scene.cycles.device = "CPU"
scene.cycles.samples = 16
scene.render.bake.margin = MARGIN
scene.render.bake.use_clear = True
for o in bpy.data.objects:
    o.select_set(o is body)
bpy.context.view_layer.objects.active = body
MAPS.mkdir(parents=True, exist_ok=True)
written = {}


def principled(mat):
    return next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")


def output(mat):
    return next(n for n in mat.node_tree.nodes if n.type == "OUTPUT_MATERIAL" and n.is_active_output)


def target(label: str, colour: bool):
    img = bpy.data.images.new(f"T_Frost_Lantern_One_{label}", SIZE, SIZE, alpha=False, float_buffer=not colour)
    img.colorspace_settings.name = "sRGB" if colour else "Non-Color"
    for mat in mats:
        nt = mat.node_tree
        old = nt.nodes.get("__bake_target")
        if old:
            nt.nodes.remove(old)
        n = nt.nodes.new("ShaderNodeTexImage")
        n.name, n.image = "__bake_target", img
        for other in nt.nodes:
            other.select = False
        n.select = True
        nt.nodes.active = n
    return img


def save(img, label):
    path = MAPS / f"T_Frost_Lantern_One_{label}.png"
    img.filepath_raw = str(path)
    img.file_format = "PNG"
    img.save()
    written[label] = str(path.relative_to(ROOT)).replace("\\", "/")


def bake_emit(label, colour, socket_name, constant=None):
    """Bake one Principled input (its link, or its value) through an Emission shader, so no light reaches the map."""
    img = target(label, colour)
    saved = []
    for mat in mats:
        nt, bsdf, out = mat.node_tree, principled(mat), output(mat)
        saved.append((mat, out.inputs["Surface"].links[0].from_socket))
        em = nt.nodes.new("ShaderNodeEmission")
        em.name = "__bake_emit"
        sock = bsdf.inputs[socket_name]
        if constant is not None:
            em.inputs["Color"].default_value = constant(mat)
        elif sock.is_linked:
            nt.links.new(sock.links[0].from_socket, em.inputs["Color"])
        else:
            v = sock.default_value
            em.inputs["Color"].default_value = tuple(v) if hasattr(v, "__len__") else (v, v, v, 1.0)
        nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    bpy.ops.object.bake(type="EMIT")
    for mat, sock in saved:
        nt = mat.node_tree
        nt.links.new(sock, output(mat).inputs["Surface"])
        nt.nodes.remove(nt.nodes["__bake_emit"])
    save(img, label)


bake_emit("Color", True, "Base Color")
bake_emit("Roughness", False, "Roughness")
bake_emit("Metalness", False, "Metallic")
bake_emit("Emissive", False, "Base Color",
          constant=lambda mat: (1.0, 1.0, 1.0, 1.0) if mat == glow_mat else (0.0, 0.0, 0.0, 1.0))
img = target("Normal", False)
scene.render.bake.normal_space = "TANGENT"
bpy.ops.object.bake(type="NORMAL")
save(img, "Normal")

# --- the bake loses nothing: each face's source colour (its own map, source UVs) against the baked atlas at its atlas UVs ------
def pixels(img):
    w, h = img.size
    out = np.empty(w * h * 4, np.float32)
    img.pixels.foreach_get(out)
    return out.reshape(h, w, 4)[..., :3]


def face_uv(name):
    loops = uvs(name)
    return np.array([loops[list(p.loop_indices)].mean(0) for p in me.polygons])


def sample(px, uv):
    h, w = px.shape[:2]
    u = np.clip(((uv[:, 0] % 1.0) * w).astype(int), 0, w - 1)
    v = np.clip(((uv[:, 1] % 1.0) * h).astype(int), 0, h - 1)
    return px[v, u]


src_face, atlas_face = face_uv("UVMap"), face_uv("Atlas")
baked = sample(pixels(bpy.data.images["T_Frost_Lantern_One_Color"]), atlas_face)
source = np.zeros_like(baked)
for slot, mat in enumerate(mats):
    link = principled(mat).inputs["Base Color"].links
    img = link[0].from_node.image if link and link[0].from_node.type == "TEX_IMAGE" else None
    rows = np.array([p.material_index == slot for p in me.polygons])
    source[rows] = sample(pixels(img), src_face[rows]) if img else principled(mat).inputs["Base Color"].default_value[:3]
colour_error = {"mean_abs": round(float(np.abs(baked - source).mean()), 4),
                "p95_abs": round(float(np.percentile(np.abs(baked - source).max(1), 95)), 4)}
print("COLOUR_ERROR", colour_error)

# --- one material, the atlas as the only UV map, export ------------------------------------------------------------------
one = bpy.data.materials.new("MAT_Frost_Lantern_One")
one.use_nodes = True
nt = one.node_tree
bsdf = principled(one)


def tex(label, colour):
    n = nt.nodes.new("ShaderNodeTexImage")
    n.image = bpy.data.images[f"T_Frost_Lantern_One_{label}"]
    n.image.colorspace_settings.name = "sRGB" if colour else "Non-Color"
    return n


nt.links.new(tex("Color", True).outputs["Color"], bsdf.inputs["Base Color"])
nt.links.new(tex("Roughness", False).outputs["Color"], bsdf.inputs["Roughness"])
nt.links.new(tex("Metalness", False).outputs["Color"], bsdf.inputs["Metallic"])
nm = nt.nodes.new("ShaderNodeNormalMap")
nt.links.new(tex("Normal", False).outputs["Color"], nm.inputs["Color"])
nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
me.materials.clear()
me.materials.append(one)
me.uv_layers.remove(me.uv_layers["UVMap"])
me.uv_layers["Atlas"].name = "UVMap"

pts_after = [body.matrix_world @ v.co for v in me.vertices]
merged = {"tris": sum(len(p.vertices) - 2 for p in me.polygons), "uv_maps": [u.name for u in me.uv_layers],
          "materials": [m.name for m in me.materials]}
lo = lambda pts, i: min(p[i] for p in pts)
hi = lambda pts, i: max(p[i] for p in pts)
drift = max(max(abs(lo(pts_before, i) - lo(pts_after, i)), abs(hi(pts_before, i) - hi(pts_after, i))) for i in range(3))
assert drift < 1e-5, f"bounds moved by {drift}"
bpy.ops.export_scene.gltf(filepath=str(OUT), export_format="GLB", use_selection=True, export_apply=True,
                          export_yup=True, export_materials="EXPORT")

# --- 0xkense1 checklist 8 (counted only: no vertex may move) and 14 (re-import into an empty scene) -----------------------
import bmesh  # noqa: E402



def components(b):
    seen, count = set(), 0
    for v in b.verts:
        if v.index in seen:
            continue
        count += 1
        stack = [v]
        while stack:
            cur = stack.pop()
            if cur.index in seen:
                continue
            seen.add(cur.index)
            stack.extend(e.other_vert(cur) for e in cur.link_edges)
    return count


bm = bmesh.new()
bm.from_mesh(me)
bm.verts.index_update()
cleanup = {
    "zero_area_faces": sum(1 for f in bm.faces if f.calc_area() < 1e-9),
    "zero_length_edges": sum(1 for e in bm.edges if e.calc_length() < 1e-7),
    "non_manifold_edges": sum(1 for e in bm.edges if not e.is_manifold),
    "loose_verts": sum(1 for v in bm.verts if not v.link_edges),
    "connected_parts": components(bm),
}
bm.free()

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(OUT))
back = [o for o in bpy.data.objects if o.type == "MESH"]
pts_back = [o.matrix_world @ v.co for o in back for v in o.data.vertices]
reimport = {
    "meshes": len(back),
    "materials": sorted({m.name for o in back for m in o.data.materials if m}),
    "tris": sum(len(p.vertices) - 2 for o in back for p in o.data.polygons),
    "height": round(hi(pts_back, 2) - lo(pts_back, 2), 3),
    "source_height": round(hi(pts_before, 2) - lo(pts_before, 2), 3),
}
assert reimport["meshes"] == 1 and reimport["tris"] == tris_before and abs(reimport["height"] - reimport["source_height"]) < 1e-3, reimport

report = {
    "colour_error": colour_error,
    "cleanup": cleanup,
    "reimport": reimport,
    "glb": str(OUT.relative_to(ROOT)).replace("\\", "/"),
    "maps": written,
    "tris": merged["tris"],
    "bounds_min": [round(lo(pts_after, i), 3) for i in range(3)],
    "bounds_max": [round(hi(pts_after, i), 3) for i in range(3)],
    "glass_centre": glass_centre,  # Blender z-up, the object's frame
    "uv_maps": merged["uv_maps"],
    "materials": merged["materials"],
}
(MAPS / "report.json").write_text(json.dumps(report, indent=1))
print("FROST_LANTERN_ONE", json.dumps(report))
