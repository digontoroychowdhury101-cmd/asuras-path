"""Several shafts in Anselm's real hands, one Blender run. blender -b --factory-startup --python render_shafts.py -- BASEDIR SHAFTSDIR OUTDIR NAMES
BASEDIR: Shen_P<n>_Game.glb, _Props.glb. SHAFTSDIR/<name>/Shen_P<n>_Haft.glb. Pictures form<n>_<name>_<view>.png"""
import bpy, os, sys
from mathutils import Vector
base, shafts, out, names = sys.argv[sys.argv.index("--") + 1:][:4]; names = names.split(","); os.makedirs(out, exist_ok=True); g = lambda v: Vector((v[0], -v[2], v[1]))
PALM = {1: (.901, -.406, -.431), 2: (1.033, -.334, -.372)}; TOP = {1: (1.954, 1.573, 1.315), 2: (2.153, 1.359, 1.116)}; END = {1: (.542, -1.100, -1.145), 2: (.627, -.982, -1.074)}
for ph in (1, 2):
    bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; own = {}
    for part in ("Game", "Props"): bpy.ops.import_scene.gltf(filepath=os.path.abspath("%s/Shen_P%d_%s.glb" % (base, ph, part)))
    for n in names:
        was = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=os.path.abspath("%s/%s/Shen_P%d_Haft.glb" % (shafts, n, ph))); own[n] = [o for o in set(bpy.data.objects) - was if o.type == "MESH"]; assert own[n], n
    haft = {o for v in own.values() for o in v}
    sc.render.engine = "CYCLES"; sc.cycles.samples = 64; sc.cycles.use_denoising = True; sc.view_settings.view_transform = "Standard"
    try:
        pr = bpy.context.preferences.addons["cycles"].preferences; pr.compute_device_type = "CUDA" if os.name != "nt" else "NONE"; pr.get_devices(); [setattr(x, "use", True) for x in pr.devices]; sc.cycles.device = "GPU"
    except Exception as e: print("no graphics card:", e)
    w = bpy.data.worlds.new("w"); w.use_nodes = True; b = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND"); b.inputs[0].default_value = (.26, .28, .32, 1); b.inputs[1].default_value = .9; sc.world = w
    for eye, power, size, colour in (((-3, 5, -5), 420, 2, (1, .93, .84)), ((6, 3, -3), 160, 3, (.75, .85, 1)), ((2, 4, 6), 380, 2, (.85, .9, 1))):
        L = bpy.data.lights.new("l", "AREA"); L.energy, L.size, L.color = power, size, colour; o = bpy.data.objects.new("l", L); o.location = g(eye); o.rotation_euler = (g((.4, 0, 0)) - o.location).to_track_quat("-Z", "Y").to_euler(); sc.collection.objects.link(o)
    cam = bpy.data.cameras.new("c"); co = bpy.data.objects.new("c", cam); sc.collection.objects.link(co); sc.camera = co; cam.clip_start = .01; cam.lens = 70; mid = tuple((a + b) / 2 for a, b in zip(TOP[ph], END[ph])); low = tuple(a * .35 + b * .65 for a, b in zip(PALM[ph], END[ph]))
    for name, at, eye, wh in (("grip", PALM[ph], (0, .25, -1.7), (800, 800)), ("blade", low, (-.4, .5, -2.1), (800, 800)), ("butt", tuple(a * .75 + b * .25 for a, b in zip(TOP[ph], PALM[ph])), (-.6, .9, -2.6), (800, 800)), ("all", (.1, .05, 0), (1.5, 1.2, -13), (800, 800)), ("alone", mid, (1.6, 2.2, -8.5), (1500, 580))):
        for n in names:
            for o in bpy.data.objects:
                if o.type == "MESH": o.hide_render = (o in haft and o not in own[n]) or (name == "alone" and o not in haft and "Weapon" not in o.name)
            sc.render.resolution_x, sc.render.resolution_y = wh; co.location = g(tuple(a + b for a, b in zip(at, eye))); co.rotation_euler = (g(at) - co.location).to_track_quat("-Z", "Y").to_euler(); sc.render.filepath = os.path.abspath("%s/form%d_%s_%s.png" % (out, ph, n, name)); bpy.ops.render.render(write_still=True)
print("RENDER_SHAFTS done")
