"""Source, export and review helpers for the Frostmere waterfall family."""

import json
import math
import random
import shutil
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
OUT = ROOT / "assets/source/overworld/frostmere"
UP = ROOT / "assets/source/overworld/upload/frostmere"
CAPD = ROOT / "outputs/claude-open-world-2026-11-14/captures/kit/frostmere"
NOTE = ROOT / "outputs/claude-open-world-2026-11-14/workers/frostmere-kit.md"
REGISTRY = "assets/source/overworld/frostmere/UPLOADED_IDS.json"
TEXTURE_SIZE = 2048
GLB_LIMIT = 20_000_000
TAU = 2 * math.pi

# Isolate the slice globals so its map writer can target this family's directory.
slice_helpers = {"__file__": str(HERE / "slice_kit.py")}
source = (HERE / "slice_kit.py").read_text(encoding="utf-8")
exec(compile(source.rsplit("\nmain()", 1)[0], "slice_kit.py", "exec"), slice_helpers)
field, nmap, save, material, obj, bx, cyl, tube, lathe, rock, fbm, bbox, setup_render, shoot = (
    slice_helpers[key] for key in (
        "field", "nmap", "save", "material", "obj", "bx", "cyl", "tube", "lathe",
        "rock", "fbm", "bbox", "setup_render", "shoot"
    )
)
TRI_CAP, MATS, PIECES = (slice_helpers[key] for key in ("TRI_CAP", "MATS", "PIECES"))


def mk(name, col, height, rough, k=4.0, double=False, metal=None):
    def bake(suffix, pixels, non_color=False):
        assert pixels.shape[:2] == (TEXTURE_SIZE, TEXTURE_SIZE), (name, suffix)
        return save(f"{name}_{suffix}", pixels, non_color)

    return material(
        name, bake("Color", col), bake("Roughness", np.clip(rough, 0, 1), True),
        bake("Normal", nmap(height, k), True),
        metal=bake("Metal", metal, True) if metal is not None else None, double=double,
    )


def done(name, parts):
    vertices = [v.co for _, mesh, _, _ in parts for v in mesh.verts]
    lo = Vector(tuple(min(v[i] for v in vertices) for i in range(3)))
    hi = Vector(tuple(max(v[i] for v in vertices) for i in range(3)))
    pivot = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))
    for sub, mesh, mat, smooth in parts:
        bmesh.ops.translate(mesh, verts=mesh.verts[:], vec=-pivot)
        # Blender's tangent builder accepts triangles and quads. The closed
        # tube ends and architectural profiles also contain larger faces.
        caps = [face for face in mesh.faces if len(face.verts) > 4]
        if caps:
            bmesh.ops.triangulate(mesh, faces=caps)
        obj(name, sub, mesh, MATS[mat], smooth=smooth)


def mat_maps():
    result = {}
    for name in MATS:
        maps = {}
        for slot, suffix in (("ColorMap", "Color"), ("NormalMap", "Normal"),
                             ("RoughnessMap", "Roughness"), ("MetalnessMap", "Metal")):
            png = f"{name}_{suffix}.png"
            im = bpy.data.images.get(png.removesuffix(".png"))
            if im is not None:
                maps[slot] = {"file": f"maps/{png}", "size_px": list(im.size)}
        result[name] = maps
    return result


def write_json(path, value):
    path.write_text(json.dumps(value, indent=2) + "\n", encoding="utf-8")


def export_piece(fam, name):
    objects = PIECES[name]
    bpy.ops.object.select_all(action="DESELECT")
    for part in objects:
        part.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    path = OUT / fam / f"{name}.glb"
    export_args = dict(filepath=str(path), export_format="GLB", use_selection=True,
                       export_apply=False, export_yup=True, export_tangents=True)
    result = bpy.ops.export_scene.gltf(**export_args, export_image_format="AUTO")
    assert result == {"FINISHED"}, (name, result)
    image_format = "lossless PNG"
    if path.stat().st_size >= GLB_LIMIT:
        result = bpy.ops.export_scene.gltf(**export_args, export_image_format="JPEG", export_jpeg_quality=96)
        assert result == {"FINISHED"}, (name, result)
        image_format = "JPEG 96 with lossless loose PNGs"
    size = path.stat().st_size
    assert 0 < size < GLB_LIMIT, (name, size)
    lo, hi = bbox(objects)
    assert abs(lo.z) < 0.001 and abs(lo.x+hi.x) < 0.001 and abs(lo.y+hi.y) < 0.001, (name, lo, hi)
    dimensions = [round(hi[i] - lo[i], 2) for i in range(3)]
    sub_meshes = {part.name: len(part.data.loop_triangles) for part in objects}
    assert all(0 < count < TRI_CAP for count in sub_meshes.values()), sub_meshes
    return {
        "name": name, "family": fam, "file": path.name, "sub_meshes": sub_meshes,
        "sub_mesh_materials": {part.name: part.data.materials[0].name for part in objects},
        "tris_total": sum(sub_meshes.values()), "size_studs_wdh": dimensions,
        "size_studs_xyz_roblox": [dimensions[i] for i in (0, 2, 1)],
        "bbox_min_max_roblox": [[round(v, 2) for v in (lo.x, lo.z, -hi.y)],
                                [round(v, 2) for v in (hi.x, hi.z, -lo.y)]],
        "file_size_bytes": size, "embedded_image_format": image_format, "max_texture_px": TEXTURE_SIZE,
        "texture_max_px": TEXTURE_SIZE,
        "pivot": "base centre at origin",
        "studio_target": f"ServerStorage/FrostmereKit/{name}", "registry_file": REGISTRY,
    }


def merge_pack():
    path = UP / "upload_manifest.json"
    pack = json.loads(path.read_text(encoding="utf-8")) if path.exists() else {}
    pieces = pack.setdefault("pieces", {})
    materials = pack.setdefault("materials", {})
    legacy_registry = pack.get("legacy_registry_file", pack.get("registry_file", REGISTRY))
    if legacy_registry != REGISTRY:
        pack["legacy_registry_file"] = legacy_registry

    merged = {}
    for family_json in sorted(OUT.glob("*/family_*.json")):
        family = json.loads(family_json.read_text(encoding="utf-8"))
        for name, maps in family.pop("_materials").items():
            materials[name] = maps
            for slot in maps.values():
                shutil.copy2(family_json.parent / slot["file"], UP / slot["file"])
        for name, piece in family.items():
            shutil.copy2(family_json.parent / piece["file"], UP / piece["file"])
            piece["maps_per_material"] = {
                mat: materials[mat] for mat in sorted(set(piece["sub_mesh_materials"].values()))
            }
            merged[name] = piece
    pieces.update(merged)
    biggest = max((count, sub) for p in pieces.values() for sub, count in p["sub_meshes"].items())
    pack.setdefault("format", "GLB (glTF 2.0, textures embedded; same maps also loose in maps/)")
    pack.setdefault("units", "1 stud = 1 unit, Y up after import")
    pack.update(
        tri_cap_per_sub_mesh=TRI_CAP, texture_cap_px=TEXTURE_SIZE, registry_file=REGISTRY,
        pieces_count=len(pieces), largest_sub_mesh={"name": biggest[1], "tris": biggest[0]},
    )
    pack.setdefault("registry_shape", {
        "pieces": {"<Piece>": {"<Piece>__<Sub>": dict.fromkeys(
            ("MeshId", "ColorMap", "NormalMap", "RoughnessMap", "MetalnessMap"), ""
        )}}
    })
    write_json(path, pack)

    instructions = UP / "UPLOAD.md"
    previous = instructions.read_text(encoding="utf-8") if instructions.exists() else ""
    marker = "\n## Frozen Waterfall Shrine\n"
    rows = "\n".join(
        f"| {name} | {' x '.join(map(str, p['size_studs_wdh']))} | {max(p['sub_meshes'].values())} | "
        f"{p['file_size_bytes'] / 1_000_000:.2f} |"
        for name, p in sorted(merged.items()) if p["family"] == "waterfall"
    )
    instructions.write_text(previous.partition(marker)[0].rstrip() + "\n" + marker + f"""
Rebuild with `blender -b --python tools/blender/overworld/frostmere_waterfall.py`.

Use scale 1 and keep the Y-up base pivot and the `Piece__Sub` MeshPart names.
The 2048 px loose PNG maps carry OpenGL normals. Keep the waterfall ice opaque. Its blue cores,
fractures and pale rims are baked. Turn on DoubleSided for `Frost_Waterfall_Shrine__Banners`
if the importer does not carry over the GLB setting. The paper lanterns use warm albedo and
a preview emission tint. They require no Light instances.

The waterfall family reserves `{REGISTRY}` for future IDs.

| Piece | W x D x H (studs) | Largest sub-mesh (tris) | GLB (MB) |
| --- | --- | --- | --- |
{rows}
""", encoding="utf-8")


def note(line):
    NOTE.parent.mkdir(parents=True, exist_ok=True)
    with NOTE.open("a", encoding="utf-8") as stream:
        stream.write(line + "\n")


def refresh_piece_notes(data):
    marker = "<!-- Render review log -->"
    previous = NOTE.read_text(encoding="utf-8") if NOTE.exists() else ""
    _, _, reviews = previous.partition(marker)
    NOTE.parent.mkdir(parents=True, exist_ok=True)
    NOTE.write_text("# Frostmere Frozen Waterfall Shrine\n\n"
                    "Bounding boxes are width x depth x height in studs. GLB sizes are decimal MB. "
                    "Render links are relative to this note.\n\n", encoding="utf-8")
    for name, piece in data.items():
        if name == "_materials":
            continue
        counts = ", ".join(f"{sub.split('__', 1)[1]} {count:,}" for sub, count in piece["sub_meshes"].items())
        dims = " x ".join(map(str, piece["size_studs_wdh"]))
        path = Path(piece["render"]).name
        note(f"- {name} | {counts} tris | {dims} | {piece['file_size_bytes'] / 1_000_000:.2f} MB | "
             f"[Eye-height render](../captures/kit/frostmere/{path})")
    note("\n" + marker + reviews.rstrip())


def make_figure():
    mesh = bmesh.new()
    for x in (-0.53, 0.53):
        bx(mesh, x, 0, 0, 0.90, 0.85, 2, bev=0.07)
    bx(mesh, 0, 0, 2, 2.15, 1.1, 2.15, bev=0.12)
    for x in (-1.45, 1.45):
        bx(mesh, x, 0, 2.15, 0.72, 0.78, 1.95, bev=0.08)
    bx(mesh, 0, 0, 4.15, 1.28, 1.15, 1.35, bev=0.22)
    data = bpy.data.meshes.new("Ref_Figure")
    mesh.to_mesh(data)
    mesh.free()
    figure = bpy.data.objects.new("Ref_Figure_5.5studs", data)
    bpy.context.scene.collection.objects.link(figure)
    data.materials.append(preview_material("Ref_Ochre", (0.68, 0.32, 0.095)))
    return figure


def preview_material(name, rgb):
    mat = bpy.data.materials.new(name)
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*rgb, 1)
    bsdf.inputs["Roughness"].default_value = 0.82
    return mat


def render_piece(name, scene, camera, ground, figure):
    for piece, parts in PIECES.items():
        for part in parts:
            part.hide_render = piece != name
    lo, hi = bbox(PIECES[name])
    figure.location = (hi.x + 2.7, lo.y + 0.6, 0)
    height = max(hi.z, 5.5)
    x = (lo.x + figure.location.x + 1.7) / 2
    distance = max((figure.location.x - lo.x + 5) * 1.11, height * 1.90, 13)
    ground.scale = (500, 500, 1)
    path = CAPD / f"eye_{name}.png"
    shoot(scene, camera, Vector((x + distance * 0.14, lo.y - distance, 5.0)),
          Vector((x, 0, height * 0.47)), 37, path, res=(1000, 820))
    return path


def run(fam, build, mats):
    folder = OUT / fam
    for directory in (folder / "maps", UP / "maps", CAPD):
        directory.mkdir(parents=True, exist_ok=True)
    slice_helpers["OUT"] = folder
    slice_helpers["rng"].seed(741)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats()
    scene, camera, ground = setup_render()
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"
    scene.view_settings.view_transform = "AgX"
    ground.data.materials[0] = preview_material("Ref_Snowfield", (0.47, 0.57, 0.67))
    ground.location.z = -0.016
    sun = bpy.data.objects["sun"]
    sun.rotation_euler = Vector((0.60, 0.72, -0.59)).to_track_quat("-Z", "Y").to_euler()
    sun.data.energy, sun.data.angle = 2.8, math.radians(1.25)
    sun.data.color = (0.97, 0.95, 0.90)
    fill = bpy.data.objects.new("Cold sky fill", bpy.data.lights.new("Cold sky fill", "SUN"))
    scene.collection.objects.link(fill)
    fill.rotation_euler = Vector((-0.65, 0.35, -0.80)).to_track_quat("-Z", "Y").to_euler()
    fill.data.energy, fill.data.color = 0.63, (0.48, 0.69, 1.0)
    fill.data.use_shadow = False
    figure = make_figure()
    data = {"_materials": mat_maps()}
    for name, build_piece in build:
        build_piece()
        data[name] = export_piece(fam, name)
    for name, _ in build:
        data[name]["render"] = str(render_piece(name, scene, camera, ground, figure).relative_to(ROOT).as_posix())
    write_json(folder / f"family_{fam}.json", data)
    merge_pack()
    refresh_piece_notes(data)
    print(f"FROSTMERE_OK {fam} {len(build)} pieces", flush=True)
    return scene, camera, ground, figure

