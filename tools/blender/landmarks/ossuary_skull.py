"""Ossuary skull for the Frost_OssuaryBellTower porch wall, gable and window surrounds (creator, 4 Dec 2026: the sphere-with-a-painted-face
skulls "do not look good"). v3 is built from a real skull: two hand-built signed-distance versions did not read as bone.

  "C:/Program Files/Blender Foundation/Blender 5.3/blender" -b --python tools/blender/landmarks/ossuary_skull.py

Source (CC0-1.0, credited in assets/CREDITS.md and outputs/vesperhold/THIRD_PARTY.md): "Skull - Realistic" by Paul Kotelevets and
Tonatiuh de San Julian, Blender Studio Human Base Meshes bundle v1.2.0, https://download.blender.org/demo/asset-bundles/human-base-meshes/
human-base-meshes-bundle-v1.2.0.zip (SHA-256 b7421350cbad8425dd1ba93c4248867a1c236cc8a3a3dc140d4c2a03144c4bad). The asset's own metadata
reads licence CC0. The .blend is kept, unversioned, at assets/source/overworld/frostmere/scans/human_base_meshes_bundle.blend.

Pipeline (blender-director, blender-modeler, retopology, texture-workflow, materials):
  1. The skull is appended and its multiresolution detail (3 levels, about 745k faces) applied: that mesh is only the bake source. Its loose
     parts are sorted into cranium, mandible, and upper and lower teeth; three upper and two lower teeth are lost, as in a charnel house.
  2. Game meshes: the base level of the same parts, fused by a voxel remesh, then QuadriFlow retopology with X symmetry. Variants: Cranium
     (no mandible, the stacked ossuary skull), CraniumLo (the same at a third of the triangles, for the window rings) and Skull (with the
     mandible, for the gable's hero skull). Smart-projected UVs.
  3. Bakes from the scan onto each game mesh: tangent normal, ambient occlusion and object position. The colour is composed in numpy from
     the position (mottling, stains, flecks, a paler crown) and the occlusion (grime in the hollows). The scan's own sutures are in the normals.
Outputs: assets/source/overworld/frostmere/parts/oss_skull.json (each variant's triangles, positions and UVs; base on z 0, cranium 1 unit
tall, face toward -Y), maps/Oss_Skull{,Lo,Jaw}_{Color,Normal,Roughness}.png, and review stills captures/kit/frostmere/oss_skull_*.png.
Read by tools/blender/landmarks/frost_ossuary_tower.py (its skull() places these meshes).
"""
import json
import math
import random
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / "assets/source/overworld/frostmere"
CAP = ROOT / "outputs/claude-open-world-2026-11-14/captures/kit/frostmere"
SRC = OUT / "scans/human_base_meshes_bundle.blend"
SRC_OBJECT = "Skull - Realistic"
(OUT / "maps").mkdir(parents=True, exist_ok=True)
(OUT / "parts").mkdir(parents=True, exist_ok=True)


# ------------------------------------------------------------------------------------------ the scan
def append_skull():
    with bpy.data.libraries.load(str(SRC), link=False) as (src, dst):
        assert SRC_OBJECT in src.objects, SRC_OBJECT + " missing from the bundle"
        dst.objects = [SRC_OBJECT]
    o = dst.objects[0]
    bpy.context.scene.collection.objects.link(o)
    o.parent = None
    o.matrix_world = Matrix.Identity(4)
    a = o.asset_data
    print("SKULL_SOURCE", o.name, "licence", a.license if a else None, "author", a.author if a else None)
    return o


def loose_parts(o):
    """Separate o into its loose parts; returns the new objects."""
    activate(o)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.separate(type="LOOSE")
    bpy.ops.object.mode_set(mode="OBJECT")
    return [x for x in bpy.context.selected_objects]


def sort_parts(parts):
    """Cranium, mandible, upper teeth and lower teeth, by size and height in the scan's own frame (metres, face toward -Y)."""
    def box(x):
        c = [v.co for v in x.data.vertices]
        return (min(v.x for v in c) + max(v.x for v in c)) / 2, min(v.z for v in c), max(v.z for v in c), len(c)
    info = {x: box(x) for x in parts}
    by_size = sorted(parts, key=lambda x: -info[x][3])
    cranium, rest = by_size[0], by_size[1:]
    mandible = next(x for x in rest if info[x][1] < -0.09)
    teeth = [x for x in rest if x is not mandible]
    upper = sorted([x for x in teeth if info[x][2] > -0.052], key=lambda x: info[x][0])
    lower = sorted([x for x in teeth if info[x][2] <= -0.052], key=lambda x: info[x][0])
    return cranium, mandible, upper, lower


def lost(teeth, n, seed):
    keep = list(teeth)
    R = random.Random(seed)
    for _ in range(n):
        keep.pop(R.randrange(len(keep)))
    return keep


def joined(objs, name):
    """A new object joining copies of objs, moved into skull units (1 unit = 10 cm, centred on the whole skull)."""
    copies = []
    for x in objs:
        c = x.copy()
        c.data = x.data.copy()
        bpy.context.scene.collection.objects.link(c)
        copies.append(c)
    activate(copies[0])
    for c in copies[1:]:
        c.select_set(True)
    bpy.ops.object.join()
    o = copies[0]
    o.name = o.data.name = name
    o.data.transform(Matrix.Scale(10.0, 4) @ Matrix.Translation(-CENTRE))
    for p in o.data.polygons:
        p.use_smooth = True
    return o


def proxy(o, name):
    """The base level fused into one closed surface for QuadriFlow (teeth meet the maxilla, nothing non-manifold)."""
    c = o.copy()
    c.data = o.data.copy()
    c.name = c.data.name = name
    bpy.context.scene.collection.objects.link(c)
    activate(c)
    c.data.remesh_voxel_size = 0.02
    bpy.ops.object.voxel_remesh()
    bm = bmesh.new()
    bm.from_mesh(c.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bad = sum(1 for e in bm.edges if not e.is_manifold)
    bm.to_mesh(c.data)
    bm.free()
    print("SKULL_PROXY", name, len(c.data.polygons), "faces, non-manifold edges", bad)
    return c


# ------------------------------------------------------------------------------------------ game meshes
def activate(o):
    for x in bpy.context.view_layer.objects:
        x.select_set(False)
    bpy.context.view_layer.objects.active = o
    o.select_set(True)


def game_mesh(src, name, target):
    o = src.copy()
    o.data = src.data.copy()
    o.name = o.data.name = name
    bpy.context.scene.collection.objects.link(o)
    activate(o)
    n0 = len(o.data.polygons)
    try:
        bpy.ops.object.quadriflow_remesh(target_faces=target, use_mesh_symmetry=True, use_preserve_sharp=False, use_preserve_boundary=False,
                                         smooth_normals=True, seed=3)
    except Exception as e:  # noqa: BLE001
        print("SKULL_QUADRIFLOW_FAILED", e)
    if len(o.data.polygons) in (0, n0) or len(o.data.polygons) > target * 2:
        o.data = src.data.copy()  # QuadriFlow refused: collapse the fused proxy instead; the scan's detail is in the bakes either way
        md = o.modifiers.new("Collapse", "DECIMATE")
        md.ratio = (target * 2.0) / max(1, sum(len(p.vertices) - 2 for p in o.data.polygons))
        md.use_symmetry = True
        md.symmetry_axis = "X"
        bpy.ops.object.modifier_apply(modifier=md.name)
        print("SKULL_COLLAPSE_FALLBACK", name)
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(o.data)
    bm.free()
    for p in o.data.polygons:
        p.use_smooth = True
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(62), island_margin=0.012)
    bpy.ops.object.mode_set(mode="OBJECT")
    print("SKULL_GAME", name, len(o.data.polygons), "tris")
    return o


# ------------------------------------------------------------------------------------------ bakes
def bake(low, high, kind, im, emit_pos=False, emit_ao=False):
    nt = low.data.materials[0].node_tree
    node = nt.nodes.new("ShaderNodeTexImage")
    node.image = im
    nt.nodes.active = node
    hnt = high.data.materials[0].node_tree
    out = next(n for n in hnt.nodes if n.type == "OUTPUT_MATERIAL")
    bsdf = next(n for n in hnt.nodes if n.type == "BSDF_PRINCIPLED")
    if emit_pos:
        tc = hnt.nodes.new("ShaderNodeTexCoord")
        em = hnt.nodes.new("ShaderNodeEmission")
        hnt.links.new(tc.outputs["Object"], em.inputs["Color"])
        hnt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    if emit_ao:
        # Only the scan itself may occlude: a world AO bake also saw the overlapping game meshes and proxies, which left hard
        # black-and-pale blotches wherever a low surface stood outside the scan (v3a, v3b)
        ao = hnt.nodes.new("ShaderNodeAmbientOcclusion")
        ao.only_local = True
        ao.samples = 24
        ao.inputs["Distance"].default_value = 0.3
        em = hnt.nodes.new("ShaderNodeEmission")
        hnt.links.new(ao.outputs["AO"], em.inputs["Color"])
        hnt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    activate(low)
    high.select_set(True)
    sc = bpy.context.scene
    sc.render.bake.use_selected_to_active = True
    sc.render.bake.cage_extrusion = 0.3  # the collapsed game mesh strays up to ~2.5 cm from the scan; a short cage left holes (v3a)
    sc.render.bake.max_ray_distance = 0.6
    sc.render.bake.margin = 6
    if kind == "NORMAL":
        bpy.ops.object.bake(type=kind, normal_space="TANGENT")
    else:
        bpy.ops.object.bake(type=kind)
    if emit_pos or emit_ao:
        hnt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    nt.nodes.remove(node)
    return np.array(im.pixels[:], np.float32).reshape(im.size[1], im.size[0], 4)[..., :3]


def vnoise(p, scale, seed):
    """Smooth 3D value noise in numpy, about 0..1; p (..., 3)."""
    g = np.random.default_rng(seed).random((64, 64, 64)).astype(np.float32)
    q = p * scale + 31.0
    i = np.floor(q).astype(np.int64)
    f = q - i
    f = f * f * (3 - 2 * f)
    r = 0.0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (f[..., 0] if dx else 1 - f[..., 0]) * (f[..., 1] if dy else 1 - f[..., 1]) * (f[..., 2] if dz else 1 - f[..., 2])
                r = r + w * g[(i[..., 0] + dx) % 64, (i[..., 1] + dy) % 64, (i[..., 2] + dz) % 64]
    return r


def fbm(p, scale, seed, oct_=4):
    s, a, tot, r = scale, 1.0, 0.0, 0.0
    for k in range(oct_):
        r = r + a * vnoise(p, s, seed + k)
        tot += a
        s, a = s * 2.1, a * 0.5
    return r / tot


def finish(low, high, mat_name, size):
    """Normal, occlusion and position bakes onto the game mesh, then the colour and roughness composed from them."""
    nrm = bake(low, high, "NORMAL", bpy.data.images.new(mat_name + "_NBake", size, size, alpha=False, is_data=True))
    ao = bake(low, high, "EMIT", bpy.data.images.new(mat_name + "_AOBake", size, size, alpha=False, float_buffer=True, is_data=True),
              emit_ao=True)[..., 0]
    print("SKULL_AO", mat_name, "mean", round(float(ao[ao > 0].mean()), 3), "p10", round(float(np.percentile(ao[ao > 0], 10)), 3))
    pos = bake(low, high, "EMIT", bpy.data.images.new(mat_name + "_PBake", size, size, alpha=False, float_buffer=True, is_data=True), emit_pos=True)
    covered = (np.abs(pos).sum(-1) > 1e-4).astype(np.float32)
    print("SKULL_BAKE_COVER", mat_name, round(float(covered.mean()), 3))
    nrm = np.where(covered[..., None] > 0, nrm, np.array([0.5, 0.5, 1.0], np.float32))  # a ray miss must not leave an inward normal
    mot = fbm(pos, 4.0, 11)
    stain = np.clip((fbm(pos, 2.2, 21) - 0.6) * 2.0, 0, 1)
    fleck = np.clip((vnoise(pos, 38.0, 31) - 0.8) * 3.0, 0, 1)
    top = np.clip((pos[..., 2] - 0.2) * 1.5, 0, 1)  # the crown is paler, washed by snowmelt; the face darker
    bone = np.array([0.66, 0.60, 0.48], np.float32)
    col = bone * (0.86 + 0.18 * mot[..., None]) * (0.92 + 0.12 * top[..., None])
    col = col * (1 - 0.4 * stain[..., None]) + np.array([0.32, 0.24, 0.14], np.float32) * 0.4 * stain[..., None]
    col = col * (1 - 0.25 * fleck[..., None])
    occ = np.clip(ao, 0, 1)
    soot = np.clip((0.4 - occ) * 2.5, 0, 1)  # only the deep hollows: orbits, nasal opening, behind the teeth
    col = col * (0.72 + 0.28 * occ[..., None]) * (1 - 0.4 * soot[..., None])
    col = np.where(covered[..., None] > 0, col, bone * 0.8)
    deep = np.clip((0.45 - occ) * 4.0, 0, 1)  # inside the nasal opening and the orbit floors: grime, matte, so the collapsed shards read as shadow
    col = col * (1 - 0.55 * deep[..., None])
    rough = np.clip(0.68 + 0.12 * stain + 0.1 * (1 - occ) + 0.3 * deep, 0, 1)
    imgs = {}
    for suffix, arr, data in (("_Color", col, False), ("_Roughness", np.repeat(rough[..., None], 3, -1), True), ("_Normal", nrm, True)):
        im = bpy.data.images.new(mat_name + suffix, size, size, alpha=False, is_data=data)
        im.pixels.foreach_set(np.concatenate([np.clip(arr, 0, 1), np.ones(arr.shape[:2] + (1,), np.float32)], -1).astype(np.float32).ravel())
        im.filepath_raw = str(OUT / "maps" / f"{mat_name}{suffix}.png")
        im.file_format = "PNG"
        im.save()
        imgs[suffix] = im
    m = plain_material(mat_name)
    nt = m.node_tree
    p = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    for suffix, sock in (("_Color", "Base Color"), ("_Roughness", "Roughness")):
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = imgs[suffix]
        nt.links.new(t.outputs["Color"], p.inputs[sock])
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = imgs["_Normal"]
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(t.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], p.inputs["Normal"])
    low.data.materials.clear()
    low.data.materials.append(m)
    return m


def plain_material(name):
    m = bpy.data.materials.new(name)
    try:
        m.use_nodes = True
    except Exception:  # noqa: BLE001
        pass
    return m


# ------------------------------------------------------------------------------------------ export
def export(objs, scale, zmin):
    data = {"unit": "cranium height", "face": "-Y", "variants": {}}
    for key, o in objs.items():
        me = o.data
        uv = me.uv_layers.active.data
        verts = [[round(v.co.x * scale, 5), round(v.co.y * scale, 5), round((v.co.z - zmin) * scale, 5)] for v in me.vertices]
        tris, uvs = [], []
        for p in me.polygons:
            tris.append([me.loops[i].vertex_index for i in p.loop_indices])
            uvs.append([[round(uv[i].uv[0], 5), round(uv[i].uv[1], 5)] for i in p.loop_indices])
        data["variants"][key] = {"material": me.materials[0].name, "verts": verts, "tris": tris, "uvs": uvs}
    (OUT / "parts" / "oss_skull.json").write_text(json.dumps(data, separators=(",", ":")), encoding="utf-8")


# ------------------------------------------------------------------------------------------ review stills
def stills(game, sky=(0.50, 0.58, 0.70)):
    sc = bpy.context.scene
    sc.cycles.samples = 96
    sc.cycles.use_denoising = True
    sc.render.resolution_x, sc.render.resolution_y = 1280, 960
    w = sc.world
    w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = sky + (1.0,)
    bg.inputs["Strength"].default_value = 0.7
    sc.world = w
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy = 3.2
    sun.rotation_euler = (math.radians(52), 0, math.radians(-35))
    sc.collection.objects.link(sun)
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam

    def shoot(name, eye, tgt, lens, show):
        for o in bpy.data.objects:
            if o.type == "MESH":
                o.hide_render = o not in show
        cam.location = Vector(eye)
        cam.rotation_euler = (Vector(tgt) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
        cam.data.lens = lens
        sc.render.filepath = str(CAP / f"oss_skull_{name}.png")
        bpy.ops.render.render(write_still=True)

    cr, jw = game["Cranium"], game["Skull"]
    jw.location = (2.2, 0, 0)
    shoot("front", (0.9, -3.4, 0.35), (0, 0, -0.05), 60, [cr])
    shoot("side", (3.4, -0.9, 0.5), (0, 0, -0.05), 60, [cr])
    shoot("jaw", (2.2 + 1.2, -3.3, 0.1), (2.2, 0, -0.25), 60, [jw])
    # a test course of an ossuary wall: crania in rows against dark stone, each turned, tilted and sized a little differently
    R = random.Random(7)
    back = bpy.data.objects.new("Back", bpy.data.meshes.new("Back"))
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bm.to_mesh(back.data)
    bm.free()
    back.scale = (9.0, 0.5, 6.0)
    back.location = (0, 0.95, 0.4)
    stone = plain_material("WallStone")
    next(n for n in stone.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (0.09, 0.085, 0.08, 1)
    back.data.materials.append(stone)
    sc.collection.objects.link(back)
    wall = [back]
    for row in range(3):
        for k in range(6):
            src = game["Cranium"] if R.random() > 0.12 else game["Skull"]
            o = src.copy()
            sc.collection.objects.link(o)
            s = R.uniform(0.88, 1.08)
            o.scale = (s, s, s)
            o.rotation_euler = (R.uniform(-0.12, 0.1), R.uniform(-0.08, 0.08), R.uniform(-0.35, 0.35))
            o.location = (-3.4 + k * 1.36 + R.uniform(-0.08, 0.08) + (0.6 if row % 2 else 0), R.uniform(-0.05, 0.08), -1.0 + row * 1.42)
            wall.append(o)
    shoot("wall", (1.6, -7.8, 1.4), (0.3, 0, 0.3), 50, wall)


# ------------------------------------------------------------------------------------------ main
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
sc.cycles.samples = 24
CAP.mkdir(parents=True, exist_ok=True)
_w = bpy.data.worlds.new("BakeWorld")
_w.light_settings.distance = 0.3  # occlusion reach in skull units (3 cm)
sc.world = _w

scan = append_skull()
base = scan.copy()
base.data = scan.data.copy()
base.modifiers.clear()
sc.collection.objects.link(base)
mr = scan.modifiers[0]
mr.levels = mr.total_levels
activate(scan)
bpy.ops.object.modifier_apply(modifier=mr.name)
print("SKULL_HIGH", len(scan.data.polygons), "faces")
cs = [v.co for v in base.data.vertices]
CENTRE = Vector(((min(v.x for v in cs) + max(v.x for v in cs)) / 2, (min(v.y for v in cs) + max(v.y for v in cs)) / 2,
                 (min(v.z for v in cs) + max(v.z for v in cs)) / 2))
hi = sort_parts(loose_parts(scan))
lo = sort_parts(loose_parts(base))
assert len(hi[2]) == len(lo[2]) and len(hi[3]) == len(lo[3]), (len(hi[2]), len(lo[2]), len(hi[3]), len(lo[3]))
print("SKULL_PARTS upper teeth", len(hi[2]), "lower teeth", len(hi[3]))
up_keep = [i for i in lost(range(len(hi[2])), 3, 41)]
dn_keep = [i for i in lost(range(len(hi[3])), 2, 43)]


def pick(parts, jaw):
    cr, md, up, dn = parts
    objs = [cr] + [up[i] for i in up_keep]
    if jaw:
        objs += [md] + [dn[i] for i in dn_keep]
    return objs


high_c = joined(pick(hi, False), "Sculpt_Cranium")
high_j = joined(pick(hi, True), "Sculpt_Skull")
prox_c = proxy(joined(pick(lo, False), "Base_Cranium"), "Proxy_Cranium")
prox_j = proxy(joined(pick(lo, True), "Base_Skull"), "Proxy_Skull")
for h in (high_c, high_j):
    h.data.materials.clear()
    h.data.materials.append(plain_material(h.name + "_M"))
game = {"Cranium": game_mesh(prox_c, "SM_Oss_Cranium", 1100), "CraniumLo": game_mesh(prox_c, "SM_Oss_CraniumLo", 320),
        "Skull": game_mesh(prox_j, "SM_Oss_Skull", 1600)}
for key, o in game.items():
    o.data.materials.clear()
    o.data.materials.append(plain_material(o.name + "_bake"))
srcs = {"Cranium": high_c, "CraniumLo": high_c, "Skull": high_j}
mats = {"Cranium": ("Oss_Skull", 2048), "CraniumLo": ("Oss_SkullLo", 1024), "Skull": ("Oss_SkullJaw", 2048)}
for key, o in game.items():
    finish(o, srcs[key], *mats[key])
zs = [v.co.z for v in game["Cranium"].data.vertices]
zmin, zmax = min(zs), max(zs)
export(game, 1.0 / (zmax - zmin), zmin)
for key, o in game.items():
    print("SKULL_OUT", key, len(o.data.polygons), "tris", mats[key][0])
for o in list(bpy.data.objects):
    if o.type == "MESH" and o not in game.values():
        o.hide_render = True
stills(game)
print("SKULL_OK")
