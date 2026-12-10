"""Read-only probe of Hester's head for the lacquered mask (10 Dec): what lies in front of her face, measured.

    blender -b work/boss_import/wu/rig_p<n>/SovereignWuPhase<n>_rig.blend --python tools/blender/wu_mask/probe_head.py -- OUT_DIR

Writes OUT_DIR/head_p<n>.json (objects near the head with bounds, the Head bone, and a ray grid over the face: every
surface each forward ray crosses, nearest first) and ortho close-ups head_<view>_p<n>.png. Nothing is saved."""
import json
import os
import sys

import bpy
from mathutils import Vector

out = sys.argv[sys.argv.index("--") + 1]
os.makedirs(out, exist_ok=True)
phase = 2 if "Phase2" in bpy.data.filepath else 1
print("BLENDER", bpy.app.version_string)
dg = bpy.context.evaluated_depsgraph_get()
arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
hb = arm.data.bones["Head"]
head = {"head": list(arm.matrix_world @ hb.head_local), "tail": list(arm.matrix_world @ hb.tail_local)}
hz0, hz1 = min(head["head"][2], head["tail"][2]), max(head["head"][2], head["tail"][2])
objs = []
for o in bpy.data.objects:
    if o.type != "MESH" or not o.visible_get():
        continue
    e = o.evaluated_get(dg)
    pts = [e.matrix_world @ Vector(c) for c in e.bound_box]
    lo = [min(p[i] for p in pts) for i in range(3)]
    hi = [max(p[i] for p in pts) for i in range(3)]
    if hi[2] < hz0 - 0.1 or lo[2] > hz1 + 0.4:
        continue
    objs.append({"name": o.name, "verts": len(e.data.vertices), "lo": lo, "hi": hi,
                 "mats": [s.material.name for s in o.material_slots if s.material],
                 "parent_bone": o.parent_bone, "groups": len(o.vertex_groups)})
# forward = the side her face points: the Head bone's nose direction is unknown, so cast from both sides and keep the
# side where the face (the skin material) is hit first
grid = []
for zi in range(0, 29):
    z = hz0 + (hz1 - hz0) * zi / 28 - 0.02
    for xi in range(-12, 13):
        x = head["head"][0] + xi * 0.01
        for sgn in (-1, 1):
            o = Vector((x, sgn * 2.0, z)); d = Vector((0, -sgn, 0)); hits = []
            for _ in range(8):
                ok, loc, nrm, idx, ob, _m = bpy.context.scene.ray_cast(dg, o, d)
                if not ok:
                    break
                mat = ob.material_slots[ob.data.polygons[idx].material_index].material.name if ob.material_slots and idx < len(ob.data.polygons) else ""
                hits.append([ob.name, mat, round(loc[1], 4)])
                o = loc + d * 0.0005
            grid.append({"x": round(x, 3), "z": round(z, 4), "side": sgn, "hits": hits})
json.dump({"phase": phase, "head": head, "objects": objs, "grid": grid}, open(os.path.join(out, "head_p%d.json" % phase), "w"), indent=0)
# close-ups (workbench, material colour) from the front, side and three-quarter
sc = bpy.context.scene
sc.render.engine = "BLENDER_WORKBENCH"
sc.display.shading.color_type = "TEXTURE"
sc.display.shading.light = "STUDIO"
sc.render.resolution_x = sc.render.resolution_y = 768
cx, cz = head["head"][0], (hz0 + hz1) / 2 + 0.03
for name, loc in {"front": (0, -1, 0), "back": (0, 1, 0), "side": (1, 0, 0), "q": (0.7, -0.7, 0)}.items():
    cam = bpy.data.cameras.new(name); cam.type = "ORTHO"; cam.ortho_scale = 0.42
    co = bpy.data.objects.new("CAM_" + name, cam); sc.collection.objects.link(co)
    co.location = (cx + loc[0] * 3, head["head"][1] + loc[1] * 3, cz)
    co.rotation_euler = (Vector((cx, head["head"][1], cz)) - co.location).to_track_quat("-Z", "Y").to_euler()
    sc.camera = co
    sc.render.filepath = os.path.join(out, "head_%s_p%d.png" % (name, phase))
    bpy.ops.render.render(write_still=True)
print("PROBE_DONE", len(objs), "objects", len(grid), "rays")
