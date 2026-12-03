"""How far can a supplied boss sculpt be decimated with no visible loss? (creator, 3 Dec 2026: "slightly decimated without
loss in visual appeal such that integration is easier")

    Blender -b --factory-startup --python tools/blender/boss_import/decimate_study.py -- GLB OUTDIR RATIO [RATIO ...]

For the source and each ratio, renders the same four cameras (full side, full three-quarter, head front, head side) at
matched framing, and writes OUTDIR/study.json with triangle counts and the 18k-chunk count. Decimation is Blender's
collapse with UV seams delimited, so the 2048 maps still land where they did; the normal map keeps the sculpt's fine
relief. Judge the head close-ups: the face, eyes, fangs and claws are where loss shows first.
"""
import json
import math
import os
import sys

import bpy
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
SRC, OUT = os.path.abspath(argv[0]), os.path.abspath(argv[1])
RATIOS = [float(a) for a in argv[2:]]
STEM = os.path.splitext(os.path.basename(SRC))[0]
os.makedirs(OUT, exist_ok=True)
CHUNK = 18000


def tris(obj):
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def stage():
    sc = bpy.context.scene
    try:
        sc.render.engine = "BLENDER_EEVEE"
    except TypeError:
        sc.render.engine = "BLENDER_EEVEE_NEXT"
    sc.render.resolution_x = sc.render.resolution_y = 900
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value = (0.6, 0.6, 0.62, 1)
    bg.inputs[1].default_value = 0.5
    sc.world = w
    for rot, energy in (((55, 0, 35), 3.2), ((70, 0, -60), 1.2), ((120, 0, 170), 1.6)):
        light = bpy.data.lights.new("sun", "SUN")
        light.energy = energy
        ob = bpy.data.objects.new("sun", light)
        ob.rotation_euler = [math.radians(a) for a in rot]
        sc.collection.objects.link(ob)
    cam = bpy.data.cameras.new("cam")
    cam.type = "ORTHO"
    co = bpy.data.objects.new("cam", cam)
    sc.collection.objects.link(co)
    sc.camera = co
    return sc, co


def shots(obj):
    """Cameras framed on the source once, reused for every ratio. glTF +Z (the face) imports as Blender -Y."""
    pts = [obj.matrix_world @ v.co for v in obj.data.vertices]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    cen, size = (lo + hi) / 2, hi - lo
    head = [p for p in pts if p.y < lo.y + size.y * 0.22]
    hlo = Vector((min(p.x for p in head), min(p.y for p in head), min(p.z for p in head)))
    hhi = Vector((max(p.x for p in head), max(p.y for p in head), max(p.z for p in head)))
    hcen, hsize = (hlo + hhi) / 2, max(hhi - hlo)
    full = max(size) * 1.08
    cams = [("side", cen, Vector((1, 0, 0)), full), ("q1", cen, Vector((0.7, -0.7, 0.25)).normalized(), full),
            ("headfront", hcen, Vector((0, -1, 0.1)).normalized(), hsize * 1.15),
            ("headside", hcen, Vector((1, -0.15, 0.05)).normalized(), hsize * 1.15)]
    # Optional close-ups for bodies whose frontmost part is not the head (the Titan's hands hang furthest forward):
    # STUDY_FOCUS=path.json holding [{"name", "center": glTF [x, y, z], "dir": glTF [x, y, z], "size"}].
    focus = os.environ.get("STUDY_FOCUS")
    if focus:
        with open(focus) as f:
            for c in json.load(f):
                g, d = c["center"], c["dir"]
                cams.append((c["name"], Vector((g[0], -g[2], g[1])), Vector((d[0], -d[2], d[1])).normalized(), c["size"]))
    return cams


def render(sc, co, cams, tag):
    for name, target, d, scale in cams:
        co.data.ortho_scale = scale
        co.location = target + d * 6
        co.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(OUT, f"{tag}_{name}.png")
        bpy.ops.render.render(write_still=True)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=SRC)
    obj = next(o for o in bpy.context.scene.objects if o.type == "MESH")
    sc, co = stage()
    cams = shots(obj)
    base = tris(obj)
    rows = [{"ratio": 1.0, "tris": base, "chunks": -(-base // CHUNK)}]
    render(sc, co, cams, "r100")
    src_mesh = obj.data
    for r in RATIOS:
        obj.data = src_mesh.copy()
        mod = obj.modifiers.new("dec", "DECIMATE")
        mod.decimate_type = "COLLAPSE"
        mod.ratio = r
        mod.use_collapse_triangulate = True
        mod.delimit = {"UV"}
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier=mod.name)
        n = tris(obj)
        rows.append({"ratio": r, "tris": n, "chunks": -(-n // CHUNK)})
        print("RATIO %.2f tris %d chunks %d" % (r, n, -(-n // CHUNK)))
        render(sc, co, cams, "r%03d" % round(r * 100))
    with open(os.path.join(OUT, "study.json"), "w") as f:
        json.dump({"source": STEM, "rows": rows}, f, indent=1)


main()
print("DONE", STEM)
