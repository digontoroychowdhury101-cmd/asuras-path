"""The colossal temple as one light grey mesh for camera drawings, and four views from the real places. Kit studs: +Y to the lake, z up."""
import bpy, os, re, math, json
import numpy as np
from mathutils import Vector
bpy.ops.wm.open_mainfile(filepath=os.path.abspath("temple.blend"))
dg = bpy.context.evaluated_depsgraph_get(); G = {}; rows = []
rng = np.random.RandomState(1)
for o in list(bpy.context.scene.objects):
    if o.type != "MESH": continue
    e = o.evaluated_get(dg); m = e.to_mesh(); m.calc_loop_triangles()
    v = np.empty(len(m.vertices) * 3, np.float32); m.vertices.foreach_get("co", v); v = v.reshape(-1, 3)
    f = np.empty(len(m.loop_triangles) * 3, np.int32); m.loop_triangles.foreach_get("vertices", f); f = f.reshape(-1, 3)
    if not len(f): continue
    M = np.array(o.matrix_world); v = v @ M[:3, :3].T + M[:3, 3]
    rows.append((o.name, len(f), v.min(0).round().tolist(), v.max(0).round().tolist(), o.hide_render))
    leafy = re.search(r"maple|leaf|leaves|shoot|twig|ivy|moss|crown", o.name, re.I)
    if leafy and len(f) > 20000: f = f[rng.rand(len(f)) < 60000 / len(f)]
    u, inv = np.unique(f, return_inverse=True)
    G.setdefault("leaf" if leafy else "stone", []).append((v[u], inv.reshape(-1, 3))); e.to_mesh_clear()
os.makedirs("out", exist_ok=True); D = {}
for k, L in G.items():
    n = 0; V, F = [], []
    for v, f in L: V.append(v); F.append(f + n); n += len(v)
    D[k + "_v"], D[k + "_f"] = np.concatenate(V).astype(np.float32), np.concatenate(F).astype(np.int32)
np.savez_compressed("out/temple.npz", **D)
open("out/objects.txt", "w").write("\n".join(map(str, sorted(rows, key=lambda r: -r[1]))))
print({k: v.shape for k, v in D.items()}, flush=True)
dev = bpy.context.preferences.addons["cycles"].preferences.compute_device_type
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.context.preferences.addons["cycles"].preferences.compute_device_type = dev; bpy.context.preferences.addons["cycles"].preferences.get_devices()
sc = bpy.context.scene
def add(n, v, f, c):
    m = bpy.data.meshes.new(n); m.vertices.add(len(v)); m.vertices.foreach_set("co", np.asarray(v, np.float32).ravel()); m.loops.add(f.size); m.loops.foreach_set("vertex_index", f.ravel()); m.polygons.add(len(f)); m.polygons.foreach_set("loop_start", np.arange(0, f.size, 3)); m.update()
    t = bpy.data.materials.new(n); t.diffuse_color = (*c, 1); t.use_nodes = True; b = next(x for x in t.node_tree.nodes if x.type == "BSDF_PRINCIPLED"); b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Roughness"].default_value = .9; m.materials.append(t)
    o = bpy.data.objects.new(n, m); sc.collection.objects.link(o); return o
for k in G: add(k, D[k + "_v"], D[k + "_f"], (.35, .35, .35) if k == "stone" else (.2, .2, .2))
add("water", np.array([(-900, -900, .5), (900, -900, .5), (900, 900, .5), (-900, 900, .5)]), np.array([(0, 1, 2), (0, 2, 3)]), (.03, .035, .04))
add("man", np.array([(x, 367 + y, z) for z in (0, 7.6) for x, y in ((-1.4, -1), (1.4, -1), (1.4, 1), (-1.4, 1))]), np.array([(0, 1, 5), (0, 5, 4), (1, 2, 6), (1, 6, 5), (2, 3, 7), (2, 7, 6), (3, 0, 4), (3, 4, 7), (4, 5, 6), (4, 6, 7)]), (.9, .3, .1))
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; bg = next(x for x in w.node_tree.nodes if x.type == "BACKGROUND"); bg.inputs[0].default_value = (.5, .55, .6, 1); bg.inputs[1].default_value = .7
l = bpy.data.lights.new("s", "SUN"); l.energy = 3; o = bpy.data.objects.new("s", l); o.rotation_euler = (.7, .5, 0); sc.collection.objects.link(o)
sc.render.engine = "CYCLES"; sc.cycles.device = "GPU" if dev != "NONE" else "CPU"; sc.cycles.samples = 24; sc.cycles.use_denoising = True; sc.render.resolution_x, sc.render.resolution_y = 1280, 720
c = bpy.data.cameras.new("c"); c.clip_end = 4000; co = bpy.data.objects.new("c", c); sc.collection.objects.link(co); sc.camera = co
for n, eye, look, fov in (("altar", (0, -84, 119), (0, 367, 4), 70), ("edge", (6, -44, 121), (0, 367, 4), 70), ("edge_long", (6, -44, 121), (0, 367, 4), 9), ("lake", (6, 392, 5), (0, 0, 90), 70)):
    co.location = eye; c.angle_y = math.radians(fov); c.sensor_fit = "VERTICAL"; c.angle = math.radians(fov); co.rotation_euler = (Vector(look) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = os.path.abspath("out/%s.png" % n); bpy.ops.render.render(write_still=True); print("picture", n, flush=True)
