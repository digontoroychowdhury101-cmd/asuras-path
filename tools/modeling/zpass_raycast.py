"""Z-depth of the open scene from a camera, by ray-casting (no compositor).

Run as a second -P after a build script has left its scene in place. Objects with hide_render set (ground,
mannequin) are hidden from the casts too. Writes a float32 .npy of view-axis depth in scene units, NaN where nothing
was hit, at the render resolution divided by ZPASS_DIV (default 2).

    blender -b -P tools/blender/landmarks/storm_crown_gate.py -P tools/modeling/zpass_raycast.py -- OUT_DIR
    env: ZPASS_OUT = output .npy path
         ZPASS_CAM = optional plate camera json ({"blender": {location, forward, lens_mm_on_36mm_sensor, resolution}});
                     without it the scene's own camera and resolution are used as the build left them
"""

import json
import os

import bpy
import numpy as np
from mathutils import Vector

sc = bpy.context.scene
cam = sc.camera
if os.environ.get("ZPASS_CAM"):
    cj = json.load(open(os.environ["ZPASS_CAM"]))["blender"]
    cam.data.type = "PERSP"
    cam.rotation_mode = "XYZ"  # rotation_euler is ignored in quaternion or axis-angle mode
    cam.data.sensor_fit, cam.data.sensor_width = "HORIZONTAL", 36.0
    cam.data.lens = cj["lens_mm_on_36mm_sensor"]
    cam.data.shift_x = cam.data.shift_y = 0.0
    cam.location = Vector(cj["location"])
    cam.rotation_euler = Vector(cj["forward"]).to_track_quat("-Z", "Y").to_euler()
    sc.render.resolution_x, sc.render.resolution_y = cj["resolution"]
    sc.render.resolution_percentage = 100
    if os.environ.get("ZPASS_MIRROR_Y") == "1":  # reflect the camera across the scene's y mid-plane (a wrong-side fit check)
        ys = [(o.matrix_world @ Vector(c)).y for o in sc.objects if o.type == "MESH" and not o.hide_render for c in o.bound_box]
        mid = (min(ys) + max(ys)) / 2
        cam.location.y = 2 * mid - cam.location.y
        f = Vector(cj["forward"])
        cam.rotation_euler = Vector((f.x, -f.y, f.z)).to_track_quat("-Z", "Y").to_euler()
bpy.context.view_layer.update()
assert cam.data.type == "PERSP", "ray-cast pass expects a perspective camera"

div = int(os.environ.get("ZPASS_DIV", 2))
W, H = sc.render.resolution_x // div, sc.render.resolution_y // div
tr, br, bl, tl = cam.data.view_frame(scene=sc)  # corners in camera space, sensor fit and shift included
assert all(abs(v - 1) < 1e-6 for v in cam.matrix_world.to_scale()), "camera must be unscaled"
assert tl.x < 0 < tr.x and tl.y > 0 > bl.y, "view_frame corner order changed"
m3 = cam.matrix_world.to_3x3()
loc = cam.matrix_world.translation.copy()
fwd = (m3 @ Vector((0, 0, -1))).normalized()

for o in bpy.context.view_layer.objects:  # objects outside the view layer are not in the depsgraph, so never hit
    o.hide_set(o.hide_render)  # casts follow viewport visibility: match it to the render's
    o.hide_viewport = o.hide_render
dg = bpy.context.evaluated_depsgraph_get()
z = np.full((H, W), np.nan, np.float32)
for j in range(H):
    v = (j + 0.5) / H
    left, right = tl + (bl - tl) * v, tr + (br - tr) * v
    for i in range(W):
        d = (m3 @ (left + (right - left) * ((i + 0.5) / W))).normalized()
        hit, p, *_ = sc.ray_cast(dg, loc, d)
        if hit:
            z[j, i] = (p - loc).dot(fwd)
np.save(os.environ["ZPASS_OUT"], z)
print(f"zpass {W}x{H} hits {int(np.isfinite(z).sum())} -> {os.environ['ZPASS_OUT']}")
