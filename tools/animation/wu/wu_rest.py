"""Dump a Sovereign Wu rig's bone rest frames for wu_clips.py (no render, a few seconds).

    blender -b work/boss_import/wu/rig_p1/SovereignWuPhase1_rig.blend --python tools/animation/wu/wu_rest.py -- tools/animation/wu/data/rest_p1.json

Each bone: parent and matrix_local (armature space, Blender axes: +X her left, -Y her front, +Z up). The armature
object must sit at the identity, which the script checks. The glTF export keeps these bone frames, so a pose bone's
basis rotation is the Roblox Bone.Transform rotation (work/wu_anim/axis_check.py, 8 Dec 2026)."""
import json
import sys

import bpy
from mathutils import Matrix

out = sys.argv[sys.argv.index("--") + 1]
arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
dev = max(abs(a - b) for ra, rb in zip(arm.matrix_world, Matrix.Identity(4)) for a, b in zip(ra, rb))
assert dev < 1e-6, "armature object is not at the identity (%.6f)" % dev
order = []
seen = set()


def visit(b):
    if b.name in seen:
        return
    if b.parent:
        visit(b.parent)
    seen.add(b.name)
    order.append(b)


for b in arm.data.bones:
    visit(b)
json.dump({"armature": arm.name, "bones": [{"name": b.name, "parent": b.parent.name if b.parent else None,
                                            "matrix_local": [[round(v, 7) for v in row] for row in b.matrix_local]}
                                           for b in order]}, open(out, "w"), indent=0)
print("WU_REST", len(order), "bones ->", out)
