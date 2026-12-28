"""Old beside new in Blender with the real maps and light. blender -b --factory-startup --python render_mend.py -- OLDDIR NEWDIR OUTDIR
OLDDIR: Shen_P<n>_Game.glb and _Props.glb; NEWDIR also _Haft.glb. Pictures form<n>_<old|new>_<view>.png"""
import bpy, os, sys
from mathutils import Vector
old, new, out = sys.argv[sys.argv.index("--") + 1:][:3]; os.makedirs(out, exist_ok=True); g = lambda v: Vector((v[0], -v[2], v[1]))
PALM = {1: (.901, -.406, -.431), 2: (1.033, -.334, -.372)}; TOP = {1: (1.954, 1.573, 1.315), 2: (2.153, 1.359, 1.116)}; END = {1: (.542, -1.100, -1.145), 2: (.627, -.982, -1.074)}
for ph in (1, 2):
    for which, d in (("old", old), ("new", new)):
        bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene
        for part in ("Game", "Props", "Haft"):
            p = os.path.abspath(os.path.join(d, "Shen_P%d_%s.glb" % (ph, part)))
            if os.path.exists(p): bpy.ops.import_scene.gltf(filepath=p)
        if not any("Weapon" in o.name for o in bpy.data.objects): raise SystemExit("no weapon")
        for m in bpy.data.materials:   # the sculpt's own maps carry metal in blue, roughness in green: glTF reads them so
            m.use_backface_culling = False
        sc.render.engine = "CYCLES"; sc.cycles.samples = 96; sc.cycles.use_denoising = True; sc.view_settings.view_transform = "Standard"
        try:
            pr = bpy.context.preferences.addons["cycles"].preferences; pr.compute_device_type = "CUDA" if os.name != "nt" else "NONE"; pr.get_devices(); [setattr(x, "use", True) for x in pr.devices]; sc.cycles.device = "GPU"
        except Exception as e: print("no graphics card:", e)
        w = bpy.data.worlds.new("w"); w.use_nodes = True; b = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND"); b.inputs[0].default_value = (.26, .28, .32, 1); b.inputs[1].default_value = .9; sc.world = w
        for eye, power, size, colour in (((-3, 5, -5), 420, 2, (1, .93, .84)), ((6, 3, -3), 160, 3, (.75, .85, 1)), ((2, 4, 6), 380, 2, (.85, .9, 1))):
            L = bpy.data.lights.new("l", "AREA"); L.energy, L.size, L.color = power, size, colour; o = bpy.data.objects.new("l", L); o.location = g(eye); o.rotation_euler = (g((.4, 0, 0)) - o.location).to_track_quat("-Z", "Y").to_euler(); sc.collection.objects.link(o)
        cam = bpy.data.cameras.new("c"); co = bpy.data.objects.new("c", cam); sc.collection.objects.link(co); sc.camera = co; cam.clip_start = .01; cam.lens = 70
        mid = tuple((a + b) / 2 for a, b in zip(TOP[ph], END[ph]))
        for name, at, eye, wh in (("grip", PALM[ph], (0, .25, -1.7), (900, 900)), ("under", PALM[ph], (-.5, -.9, -1.4), (900, 900)), ("out", PALM[ph], (1.5, .0, -.7), (900, 900)), ("cap", TOP[ph], (-.3, .3, -1.5), (900, 900)), ("all", (.1, .05, 0), (1.5, 1.2, -13), (900, 900)), ("alone", mid, (1.6, 2.2, -8.5), (1800, 700))):
            for o in bpy.data.objects:
                if o.type == "MESH": o.hide_render = name == "alone" and not any(x in o.name for x in ("Weapon", "Haft"))
            sc.render.resolution_x, sc.render.resolution_y = wh; co.location = g(tuple(a + b for a, b in zip(at, eye))); co.rotation_euler = (g(at) - co.location).to_track_quat("-Z", "Y").to_euler(); sc.render.filepath = os.path.abspath(os.path.join(out, "form%d_%s_%s.png" % (ph, which, name))); bpy.ops.render.render(write_still=True)
print("RENDER_MEND done")
