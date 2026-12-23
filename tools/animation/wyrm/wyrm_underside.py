"""The skin around each tail, wing and jaw bone, for the bake's floor contact (20 Dec): the bake turns these points with the bone
and keeps the lowest of them, not the bone, on or over the floor.
Usage: blender -b work/boss_import/wyrm/rig/AzureWyrm_rig.blend --python tools/animation/wyrm/wyrm_underside.py
Read-only: opens the rig blend, writes tools/animation/wyrm/data/underside.json = {bone: [[x, y, z], ...]}, rest armature space
(as rest.json) relative to the bone's head. Per bone, of the skin vertices it weights most: the one farthest from the bone's axis
in each of 16 directions around it and 4 steps along it (at most 64 points)."""
import json
import math
from pathlib import Path

import bpy

# not Tail1 or Tail2: their skin is the rump and belly, which the hips carry; a tail curl cannot lift it, so the bake reads their heads
BONES = ["Tail%d" % k for k in range(3, 10)] + ["L_Wing2", "L_Wing3", "R_Wing2", "R_Wing3", "Jaw"]
arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
pts = {b: [] for b in BONES}
for ob in (o for o in bpy.data.objects if o.type == "MESH" and any(m.type == "ARMATURE" for m in o.modifiers)):
    names = {g.index: g.name for g in ob.vertex_groups}
    to_arm = arm.matrix_world.inverted() @ ob.matrix_world
    for v in ob.data.vertices:
        if v.groups:
            b = names.get(max(v.groups, key=lambda g: g.weight).group)
            if b in pts:
                pts[b].append(to_arm @ v.co)
out = {}
for b, vs in pts.items():
    if not vs:
        continue
    bone = arm.data.bones[b]
    head, axis = bone.head_local, (bone.tail_local - bone.head_local)
    length = axis.length
    axis = axis.normalized()
    x = axis.orthogonal().normalized()
    y = axis.cross(x)
    best = {}
    for p in vs:
        d = p - head
        along = d.dot(axis)
        r = d - axis * along
        key = (int((math.atan2(r.dot(y), r.dot(x)) + math.pi) / (2 * math.pi) * 16) % 16, max(0, min(3, int(along / max(length, 1e-6) * 4))))
        if key not in best or r.length > best[key][0]:
            best[key] = (r.length, d)
    out[b] = [[round(c, 5) for c in d] for _, d in best.values()]
path = Path(bpy.data.filepath).resolve().parents[4] / "tools" / "animation" / "wyrm" / "data" / "underside.json"
path.write_text(json.dumps(out, sort_keys=True) + "\n")
print("WYRM_UNDERSIDE", {b: len(v) for b, v in out.items()}, "lowest at rest", {b: round(min(p[2] for p in v), 4) for b, v in out.items()})
