"""Listener, stage two: turn listener_split.py's pieces into the shipping mesh (reduce, unwrap, bake, export, measure).

    blender -b --factory-startup -P tools/blender/opening_cast/listener.py -- SPLIT.npz OUTDIR [--grey]

--grey stops after the reduction and exports the bare shape, to see it move before anything is textured.
The skirt gets its bones afterwards, from listener_skin.py.

Everything it writes goes under OUTDIR: the model and its pictures stay out of the repository until they are approved.
"""
import json
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import bake  # noqa: E402
import build  # noqa: E402
from listener_rig import rig  # noqa: E402

NAME = "Listener"
# triangles per piece; the first Monk ships 19,414
BUDGET = {"Head": 3600, "UpperTorso": 4400, "LowerTorso": 5200, "UpperArm": 550, "LowerArm": 500, "Hand": 1300,
          "UpperLeg": 650, "LowerLeg": 400, "Foot": 500}
SHARP = {"Head": 1.8, "RightHand": 1.4, "LeftHand": 1.4}       # extra texture where the eye goes


def material(name, images, pale, cap):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    new, link = nt.nodes.new, nt.links.new
    out, bsdf = new("ShaderNodeOutputMaterial"), new("ShaderNodeBsdfPrincipled")
    link(bsdf.outputs[0], out.inputs["Surface"])
    tex = {}
    for k, im in images.items():
        tex[k] = new("ShaderNodeTexImage")
        tex[k].image = im
    colour = new("ShaderNodeHueSaturation")
    colour.name = "OUT_COLOR"
    colour.inputs["Saturation"].default_value, colour.inputs["Value"].default_value = (0.85, 1.0) if pale else (1.0, 1.0)      # more, and they read as plaster gloves
    link(tex["color"].outputs[0], colour.inputs["Color"])
    split = new("ShaderNodeSeparateColor")
    link(tex["orm"].outputs[0], split.inputs[0])
    rough = new("ShaderNodeMath")
    rough.name, rough.operation = "OUT_ROUGH", "MAXIMUM"       # skin and cloth never go glassy
    rough.inputs[1].default_value = 0.5
    link(split.outputs[1], rough.inputs[0])
    metal = new("ShaderNodeValue")                             # nothing he wears is metal
    metal.name = "OUT_METAL"
    metal.outputs[0].default_value = 0.0
    link(colour.outputs[0], bsdf.inputs["Base Color"])
    link(rough.outputs[0], bsdf.inputs["Roughness"])
    link(metal.outputs[0], bsdf.inputs["Metallic"])
    if not cap:                                                # caps have no spread-out UVs, so no tangents for a normal map
        nm = new("ShaderNodeNormalMap")
        link(tex["normal"].outputs[0], nm.inputs["Color"])
        link(nm.outputs[0], bsdf.inputs["Normal"])
    return m


def master(bone, V, T, uv, coll, mats):
    me = bpy.data.meshes.new(f"{NAME}_{bone}_Master")
    p = build.blender_pivot(bone)
    me.from_pydata((np.c_[V[:, 0], -V[:, 2], V[:, 1]] - np.array(p)).tolist(), [], T.tolist())
    me.uv_layers.new(name="Sculpt").data.foreach_set("uv", np.c_[uv.reshape(-1, 2)[:, 0], 1 - uv.reshape(-1, 2)[:, 1]].astype("f4").ravel())
    e = uv[:, 1:] - uv[:, :1]
    flat = np.abs(e[:, 0, 0] * e[:, 1, 1] - e[:, 0, 1] * e[:, 1, 0]) < 1e-12
    for m in mats:
        me.materials.append(m)
    me.polygons.foreach_set("material_index", flat.astype("i4"))
    me.polygons.foreach_set("use_smooth", np.ones(len(T), bool))
    me.update()
    o = bpy.data.objects.new(me.name, me)
    o.location = p
    coll.objects.link(o)
    return o


def reduce(src, bone, coll):
    o = src.copy()
    o.data = src.data.copy()
    o.name = o.data.name = f"{NAME}_{bone}"
    coll.objects.link(o)
    d = o.modifiers.new("Reduce", "DECIMATE")
    d.ratio = BUDGET[bone.replace("Left", "").replace("Right", "")] / len(o.data.polygons)
    d.use_collapse_triangulate = True
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    o.modifiers.clear()
    o.data = me
    me.name = o.name
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.dissolve_degenerate(bm, dist=1e-5, edges=bm.edges)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary], sides=3)   # single lost triangles
    left = set(bm.faces)
    while left:                                                 # crumbs the reduction shook loose
        part, stack = set(), [left.pop()]
        while stack:
            f = stack.pop()
            part.add(f)
            near = {g for e in f.edges for g in e.link_faces} & left
            left -= near
            stack += near
        if len(part) < 20:
            bmesh.ops.delete(bm, geom=list(part), context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(me)
    bm.free()
    me.polygons.foreach_set("use_smooth", np.ones(len(me.polygons), bool))
    o["AsuraBone"], o["AsuraRole"] = bone, "Skin"
    return o


def main(split, out, grey=False):
    out, split = Path(out).resolve(), str(Path(split).resolve())
    build.ROOT = bake.ROOT = out
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    device = bake.gpu(sc)
    Z = np.load(split)
    images = {}
    for k in ("color", "orm", "normal"):
        images[k] = bpy.data.images.load(split.replace(".npz", f"_{k}.png"))
        images[k].colorspace_settings.name = "sRGB" if k == "color" else "Non-Color"
    mats = {pale: [material(f"{NAME}_{'Pale' if pale else 'Body'}{'Cap' if cap else ''}", images, pale, cap) for cap in (0, 1)] for pale in (0, 1)}
    high, low = build.make_collection(f"{NAME}_Master"), build.make_collection(f"{NAME}_Game")
    objs = []
    for bone in build.PIVOT:
        src = master(bone, *(Z[f"{bone}/{a}"] for a in ("V", "T", "uv")), high, mats["Hand" in bone])
        objs.append(reduce(src, bone, low))
    tex = {}
    if not grey:
        bake.unwrap(objs, {f"{NAME}_{k}": v for k, v in SHARP.items()}, patches=True)
        bake.EXTRUSION, bake.MAX_RAY = 0.04, 0.12               # the robe hangs close to the legs
        tex = bake.bake_set(out, f"{NAME}Body", 2048, 1024, objs)
    glb, fbx = out / f"{NAME}_v1_Game.glb", out / f"{NAME}_v1_Game.fbx"
    bake.export(objs, glb, "GLB")
    bake.export(objs, fbx, "FBX")
    bpy.context.view_layer.update()
    pieces = {}
    for o in objs:
        lo, hi = bake.roblox_bounds([o])
        pieces[o.name] = {"bone": o["AsuraBone"], "triangles": bake.tris(o), "low": [round(lo.x, 3), round(lo.z, 3), round(-hi.y, 3)],
                          "high": [round(hi.x, 3), round(hi.z, 3), round(-lo.y, 3)]}
    lo, hi = bake.roblox_bounds(objs)
    report = {"game_triangles": sum(p["triangles"] for p in pieces.values()), "largest_piece": max(p["triangles"] for p in pieces.values()),
              "master_triangles": sum(bake.tris(o) for o in high.objects), "sole_y": round(lo.z, 3), "top_y": round(hi.z, 3),
              "width": round(hi.x - lo.x, 3), "bake_device": device, "pieces": pieces, "textures": tex,
              "provenance": "Hyper3D sculpt made for this project from its own concept picture (Monk B), cut and fitted by listener_split.py"}
    for im in bpy.data.images:                                  # so the file still finds its pictures when the folder moves to another machine
        if im.filepath_raw:
            im.filepath_raw = bpy.path.relpath(im.filepath_raw, start=str(out))
    bpy.ops.wm.save_as_mainfile(filepath=str(out / f"{NAME}_v1.blend"), compress=True, relative_remap=False)
    # read the exported file back: what the importer will see
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(glb))
    bpy.context.view_layer.update()
    back = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    lo, hi = bake.roblox_bounds(back)
    report["read_back"] = {"meshes": len(back), "triangles": sum(bake.tris(o) for o in back), "sole_y": round(lo.z, 3), "top_y": round(hi.z, 3)}
    (out / "report.json").write_text(json.dumps(report, indent=1))
    print(json.dumps({k: v for k, v in report.items() if k not in ("pieces", "textures")}, indent=1))
    assert len(back) == 15 and report["read_back"]["triangles"] == report["game_triangles"], "the export does not match the scene"
    assert report["largest_piece"] <= bake.PIECE_CAP and abs(report["sole_y"] - rig.GROUND) < 0.02 and abs(report["top_y"] - 2) < 0.05


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:]
    main(*[a for a in args if a != "--grey"], grey="--grey" in args)
