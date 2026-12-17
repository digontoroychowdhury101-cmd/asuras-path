"""Read-only probe of Skarn's source sculpt: import it, print bounds and triangle size, render close ortho views of the
mid-body flank, the back and the belly so one real scale can be picked to cut. Writes only to the scratchpad."""
import bpy, math, sys
from mathutils import Vector
SRC = r"C:\Users\disha\AsurasPath\work\boss_inputs\glb\Azure-Wyrm-Grimdark-PBR.glb"
OUT = r"C:\Users\disha\AppData\Local\Temp\claude\e54ce3b7c0163f24\d2244b76-7b56-438a-ae14-c875c4570505\scratchpad\skarn_probe"
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
ms = [o for o in bpy.context.scene.objects if o.type == "MESH"]
pts = [o.matrix_world @ Vector(c) for o in ms for c in o.bound_box]
lo = Vector([min(p[i] for p in pts) for i in range(3)]); hi = Vector([max(p[i] for p in pts) for i in range(3)])
tris = sum(len(o.data.polygons) for o in ms)
print("PROBE bounds", [round(v, 3) for v in lo], [round(v, 3) for v in hi], "meshes", len(ms), "faces", tris, flush=True)
for im in bpy.data.images:
    print("PROBE image", im.name, tuple(im.size), flush=True)
sc = bpy.context.scene
ids = {e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items}
sc.render.engine = next(e for e in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT") if e in ids)
w = bpy.data.worlds.new("w"); sc.world = w
try:
    w.use_nodes = True
except Exception:
    pass
bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND"); bg.inputs["Strength"].default_value = 0.7
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sun.data.energy = 3.0
sun.rotation_euler = (0.7, 0.3, 0.8); sc.collection.objects.link(sun)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
cam.data.type = "ORTHO"; cam.data.clip_start, cam.data.clip_end = 0.001, 100
sc.render.resolution_x, sc.render.resolution_y = 2048, 1024
c = (lo + hi) / 2; L = hi - lo
long_ax = max(range(3), key=lambda i: L[i])
print("PROBE long axis", "XYZ"[long_ax], flush=True)


def shoot(name, eye, target, width):
    cam.location = eye
    cam.rotation_euler = (target - eye).to_track_quat("-Z", "Y").to_euler()
    cam.data.ortho_scale = width
    sc.render.filepath = f"{OUT}/{name}.png"
    bpy.ops.render.render(write_still=True)
    print("PROBE shot", name, flush=True)


up = Vector((0, 0, 1))
side = Vector((1, 0, 0)) if long_ax == 1 else Vector((0, 1, 0))
for f, nm in ((0.5, "mid"), (0.35, "fore"), (0.65, "aft")):
    t = lo.copy(); t[long_ax] += L[long_ax] * f; t[2] = c.z
    shoot(f"side_{nm}", t + side * 3, t, L[long_ax] * 0.18)
    shoot(f"top_{nm}", t + up * 3, t, L[long_ax] * 0.18)
    shoot(f"belly_{nm}", t - up * 3, t, L[long_ax] * 0.18)
