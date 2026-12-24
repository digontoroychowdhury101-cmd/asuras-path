"""Pictures of the Listener (right) beside the first Monk (left): standing, close, small, and in every clip.

    blender -b OUTDIR/Listener_v1.blend -P tools/blender/opening_cast/listener_look.py -- MONK.blend CLIPDIR OUTDIR/look CLOTH_FRAMES.npz [moves | strikes]

MONK.blend is what build.py saves: his detailed master is drawn, so he needs no bake and looks a little better than in the game.
CLIPDIR holds the Listener's own frames (listener_clips.py), CLIPDIR/old the first Monk's (export.py). Each man plays his own moves;
where the first Monk has none, the Listener stands alone.
CLOTH_FRAMES.npz (listener_skin.py frames) is his skirt in each of those frames, as the game moves it.
With "moves" the standing pictures are left out, with "strikes" only the three large blows are drawn.
"""
import json
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parents[1] / "animation/opening_cast")]
import bake  # noqa: E402
import preview_blender as pv  # noqa: E402
import listener_robe as robe  # noqa: E402

VIEWS = {"front": (0, 1, 0.08), "three_quarter": (0.75, 1, 0.12), "side": (-1, 0.03, 0.08), "back": (0, -1, 0.08)}     # front, side and back as his painting shows them

STRIKES = {"Monk_L1": (-0.62, 0.79, 0.06), "Monk_Heavy": (0.93, 0.36, 0.06), "Monk_Running": (0.62, 0.79, 0.04)}


def shoot(cam, target, direction, dist, lens, size, path):
    d = Vector(direction).normalized()
    cam.location, cam.data.lens = Vector(target) + d * dist, lens
    cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    r = bpy.context.scene.render
    r.resolution_x, r.resolution_y, r.filepath = size[0], size[1], str(path)
    bpy.ops.render.render(write_still=True)


def main(old_blend, clips, out, cloth, only=None):
    out = Path(out).resolve()
    out.mkdir(parents=True, exist_ok=True)
    with bpy.data.libraries.load(old_blend) as (src, dst):
        dst.collections = ["Monk_Master"]
    bpy.context.scene.collection.children.link(bpy.data.collections["Monk_Master"])
    new = pv.setup("Listener")
    old = [o for o in bpy.data.collections["Monk_Master"].all_objects if o.type == "MESH"]
    for o in old:                                               # setup() hides masters
        o.hide_render = False
    sc = bpy.context.scene
    print("device", bake.gpu(sc))
    for im in bpy.data.images:                                  # the full-size maps, which are what ships
        full = Path(bpy.path.abspath(im.filepath).replace("game", "master").replace("_1024.", "_2048."))
        if im.filepath and full.name.startswith("ListenerBody") and full.exists():
            im.filepath = str(full)
            im.reload()
            print("map", full.name)
    sc.view_settings.exposure = -0.45                           # the studio light is brighter than the painting's and washes pale cloth out
    sc.render.use_persistent_data = True
    bpy.context.view_layer.update()
    rest = {o: o.matrix_world.copy() for o in new + old}

    skirt = next(o for o in new if o["AsuraBone"] == "LowerTorso")
    cloth, me = np.load(cloth), skirt.data
    co = np.empty(len(me.vertices) * 3, "f4")
    me.vertices.foreach_get("co", co)
    M = np.array(rest[skirt])
    P = co.reshape(-1, 3) @ M[:3, :3].T + M[:3, 3]
    P = np.c_[P[:, 0], P[:, 2], -P[:, 1]]                       # the game's axes
    F = np.array([p.vertices for p in me.polygons])
    J, W, off = robe.carry(P, F, cloth["V"], cloth["J"].astype(int), cloth["W"])
    print("skirt weights carried from at most", round(float(off.max()), 3))

    def dress(D):                                               # the skirt in one frame, in the scene's axes
        p = robe.skin(D, J, W, P) if D is not None else P
        me.vertices.foreach_set("co", np.c_[p[:, 0], -p[:, 2], p[:, 1]].astype("f4").ravel())
        me.update()

    def stand(frame, right, gap, drop=0.0, alone=False, was=None, D=None):   # alone: only the Listener, in the middle of the light; was: the first Monk's frame
        dress(D)
        frames = [{b: np.array(m).reshape(4, 4) @ np.linalg.inv(pv.REST[b]) for b, m in f["parts"].items()} for f in (was or frame, frame)] if frame else None
        for i, (objs, k) in enumerate(((old, -40 if alone else -gap), (new, 0 if alone else gap))):
            shift = Matrix.Translation(Vector(right) * k + Vector((0, 0, drop if i == 0 else 0)))      # drop: the first Monk's soles are at -3, the floor and this one's are lower
            for o in objs:
                pose = pv.to_blender(frames[i][o["AsuraBone"]]) if frame else Matrix()
                o.matrix_world = shift @ pose @ rest[o] if o != skirt else shift
    across = lambda d: (-Vector(d).cross(Vector((0, 0, 1)))).normalized()   # screen right for a camera looking back along d
    sc.cycles.samples = 48
    if only is None:
        for name, d in VIEWS.items():
            stand(None, across(d), 1.7, -0.19)
            shoot(sc.camera, (0, 0, -0.65), d, 14, 60, (1000, 760), out / f"rest_{name}.png")
        d = VIEWS["three_quarter"]
        stand(None, across(d), 0, alone=True)
        shoot(sc.camera, (0, 0, 1.35), d, 4.4, 85, (760, 760), out / "close_head.png")
        shoot(sc.camera, (0, 0, 0.2), d, 6.5, 70, (760, 760), out / "close_chest.png")
        shoot(sc.camera, (0.9, 0, -0.95), d, 3.6, 85, (760, 760), out / "close_hand.png")
        shoot(sc.camera, (0, 0, -1.7), d, 6.5, 70, (760, 760), out / "close_legs.png")
        d = VIEWS["front"]
        stand(None, across(d), 1.7, -0.19)
        shoot(sc.camera, (0, 0, -0.6), d, 40, 50, (560, 420), out / "far_40_studs.png")
    for name, d in STRIKES.items():                             # large, alone, at the moment of the blow
        data = json.loads((Path(clips) / f"{name}.json").read_text())
        i = min(range(len(data["frames"])), key=lambda k: abs(data["frames"][k]["t"] - data["contacts"][0]))
        at = np.array(data["frames"][i]["parts"]["LowerTorso"]).reshape(4, 4)[:3, 3]
        stand(data["frames"][i], across(d), 0, alone=True, D=cloth[name][i])
        shoot(sc.camera, (at[0], -at[2] + 0.25, at[1] + 0.35), d, 12.6, 75, (900, 1000), out / f"strike_{name}.png")
    if only == "strikes":
        return
    sc.cycles.samples = 16
    d = VIEWS["three_quarter"]
    for f in sorted(Path(clips).glob("Monk_*.json")):
        data = json.loads(f.read_text())
        frames = data["frames"]
        n = len(frames)
        hit = data["contacts"][0] if data.get("contacts") else None
        picks = [0, n // 3, 2 * n // 3, n - 1]
        if hit is not None:
            i = min(range(n), key=lambda i: abs(frames[i]["t"] - hit))
            picks = [i // 2, i, (i + n) // 2, n - 1]
        before = Path(clips) / "old" / f.name
        before = json.loads(before.read_text())["frames"] if before.exists() else None
        for i in sorted(set(picks)):
            was = before and min(before, key=lambda x: abs(x["t"] - frames[i]["t"]))
            stand(frames[i], across(d), 2.1, alone=not was, was=was, D=cloth[f.stem][i])
            shoot(sc.camera, (0, 0.6, -0.9), d, 14, 50, (520, 390), out / f"{f.stem}_{i:03d}{'_HIT' if hit is not None and i == picks[1] else ''}.png")


if __name__ == "__main__":
    main(*sys.argv[sys.argv.index("--") + 1:])
