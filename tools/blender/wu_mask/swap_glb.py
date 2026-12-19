"""Pre-script for build_masks.py: replace the rig blend's (uncut) meshes with a cut-skin glb's, same material, rest pose."""
import bpy, os
glb = os.environ["WU_GLB"]
olds = [o for o in bpy.data.objects if o.type == "MESH"]
mat = olds[0].data.materials[0]
import numpy as np
def bbox(obs):
    pts = np.array([o.matrix_world @ v.co for o in obs for v in list(o.data.vertices)[::50]]); return pts.min(0).round(3), pts.max(0).round(3)
print("SWAP rig bbox", *bbox(olds))
for o in olds: bpy.data.objects.remove(o)
before = set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=glb)
new = [o for o in bpy.data.objects if o not in before]
meshes = [o for o in new if o.type == "MESH"]
for o in meshes:
    o.data.materials.clear(); o.data.materials.append(mat)
    for p in o.data.polygons: p.use_smooth = True
print("SWAP glb bbox", *bbox(meshes), "meshes", len(meshes), "tris", sum(len(o.data.loop_triangles) or len(o.data.polygons) for o in meshes))
