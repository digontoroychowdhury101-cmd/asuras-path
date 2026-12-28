"""The skeleton test drawn by Blender's quick renderer, for the cloud: grey figure, grid on the floor, three cameras side by side. A job folder's script (outputs/orchestration cloud guide): reads slim.npz, film.npz, glaive.npz beside it, writes out/film.mp4 and stills.
blender -b --python render.py -- first last step"""
import os, subprocess, sys, time
import bpy, numpy as np
from mathutils import Matrix, Vector
SIZE = 640; a = [int(x) for x in (sys.argv + ["--"])[(sys.argv + ["--"]).index("--") + 1:] if x != "--"]; z = dict(np.load("slim.npz")); q = np.load("film.npz"); g = dict(np.load("glaive.npz")); D, shaft, fps = q["D"], q["shaft"], int(q["fps"]); cols = [str(c) for c in q["cols"]]
P, F, I, w = z["P"], z["F"], z["I"].astype(int), z["w"]; H = np.c_[P, np.ones(len(P), "f4")]; T = np.vstack([F, g["T"] + len(P)]); frames = range(*a) if a else range(len(D)); os.makedirs("out/f", exist_ok=True)
turn = np.array([[1, 0, 0], [0, 0, -1], [0, 1, 0]], float)      # game y up -> Blender z up


def skin(i):
    X = np.zeros((len(P), 3), "f4")
    for j in range(4): X += w[:, j, None] * np.einsum("nij,nj->ni", D[i][I[:, j]], H)
    return np.vstack([X, g["P"] @ shaft[i][:3, :3].T + shaft[i][:3, 3]]) @ turn.T


who = np.char.lower(z["who"].astype(str)); has = lambda *k: np.any([np.char.find(who, x) >= 0 for x in k], 0); hand = (w * np.isin(I, [i for i, n in enumerate(cols) if any(x in n for x in ("Hand", "Thumb", "Index", "Middle", "Ring", "Little")) and not n.startswith("Cl")])).sum(1)[F].mean(1) > .5
v = np.full(len(F), .42); v[has("robe")] = .36; v[has("head")] = .72; v[has("hair", "beard")] = .85; v[has("bead")] = .16; v[hand] = .80; v = np.r_[v, np.full(len(g["T"]), .20)]
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
me = bpy.data.meshes.new("man"); me.from_pydata([tuple(x) for x in skin(frames[0]).tolist()], [], T.tolist()); me.polygons.foreach_set("use_smooth", np.ones(len(me.polygons), bool)); at = me.color_attributes.new("c", "FLOAT_COLOR", "CORNER"); at.data.foreach_set("color", np.repeat(np.c_[v, v, v, np.ones(len(v))], 3, 0).ravel().astype("f4")); me.color_attributes.active_color = at; man = bpy.data.objects.new("man", me); S = bpy.context.scene; S.collection.objects.link(man); assert len(me.polygons) == len(T)
bars = []; far = 14
for k in range(-far, far + 1):
    for x0, x1, y0, y1 in ((k - .012, k + .012, -far, far), (-far, far, k - .012, k + .012)): bars.append(((x0, y0), (x1, y0), (x1, y1), (x0, y1)))
gm = bpy.data.meshes.new("grid"); gm.from_pydata([(x, y + 3, -3.235) for b in bars for x, y in b], [], [tuple(range(4 * i, 4 * i + 4)) for i in range(len(bars))]); gc = gm.color_attributes.new("c", "FLOAT_COLOR", "CORNER"); gc.data.foreach_set("color", np.tile(np.array((.25, .25, .25, 1), "f4"), 4 * len(bars))); S.collection.objects.link(bpy.data.objects.new("grid", gm))
S.render.engine = "BLENDER_WORKBENCH"; d = S.display; d.shading.light = "STUDIO"; d.shading.color_type = "VERTEX"; d.shading.show_cavity = True; d.shading.cavity_type = "BOTH"; d.shading.show_shadows = True; d.shading.shadow_intensity = .35; d.shading.show_backface_culling = False; d.shading.background_type = "WORLD"; S.world = S.world or bpy.data.worlds.new("w"); S.world.color = (.42, .42, .42); d.render_aa = "8"; S.view_settings.view_transform = "Standard"; S.render.resolution_x = S.render.resolution_y = SIZE; S.render.image_settings.file_format = "JPEG"; S.render.image_settings.quality = 90
# where hips and hands go, for the cameras
held = lambda n: (w * (I == cols.index(n))).sum(1); mid = {n: P[held(n) > .5].mean(0) for n in ("Sk_LowerTorso", "Sk_LeftHand", "Sk_RightHand")}; go = lambda n: np.einsum("fij,j->fi", D[:, cols.index(n), :, :3], mid[n]) + D[:, cols.index(n), :, 3]
soft = lambda x, k: np.stack([np.convolve(np.pad(c, k, "edge"), np.hanning(2 * k + 3)[1:-1] / np.hanning(2 * k + 3)[1:-1].sum(), "valid") for c in x.T], 1); hips = soft(go("Sk_LowerTorso"), 20); hips[:, 1] = hips[0, 1]; t = np.arange(len(D)) / fps; left = np.clip((7.6 - t) / .5, 0, 1)[:, None]; near = soft(left * go("Sk_LeftHand") + (1 - left) * go("Sk_RightHand"), 5)
cams = []
for k in range(3): c = bpy.data.objects.new("cam%d" % k, bpy.data.cameras.new("cam%d" % k)); c.data.type = "ORTHO"; c.data.ortho_scale = (8.6, 8.6, 2.5)[k]; c.data.clip_end = 100; S.collection.objects.link(c); cams.append(c)


def aim(c, eye, at):
    e = Vector(turn @ np.array(eye, float)).normalized(); c.matrix_world = Matrix.Translation(Vector(turn @ at) + e * 40) @ e.to_track_quat("Z", "Y").to_matrix().to_4x4()


t0 = time.time()
for i in frames:
    X = skin(i); me.vertices.foreach_set("co", X.astype("f4").ravel()); me.update(); c = hips[i] + (0, .55, 0)
    for k, (eye, at) in enumerate((((-.45, .22, -1), c), ((-1, .16, .05), c), ((-.35, .2, -1) if i < 2.9 * fps else (-.7, .3, -1), near[i]))): aim(cams[k], eye, at); S.camera = cams[k]; S.render.filepath = os.path.abspath("out/f/%d_%04d.jpg" % (k, i)); bpy.ops.render.render(write_still=True)
    if i % 60 == 0: print("picture", i, "%.0f s" % (time.time() - t0), flush=True)
if len(frames) > 40:
    r = subprocess.run(["ffmpeg", "-y", "-loglevel", "error"] + [x for k in range(3) for x in ("-framerate", str(fps), "-start_number", str(frames[0]), "-i", "out/f/%d_%%04d.jpg" % k)] + ["-filter_complex", "hstack=inputs=3", "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "19", "out/film.mp4"], capture_output=True, text=True); print("ffmpeg", r.returncode, r.stderr[-400:])
open("out/done.txt", "w").write("%d pictures %.0f s" % (len(frames), time.time() - t0))
