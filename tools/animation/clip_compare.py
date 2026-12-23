"""Pictures of boss clips from the player's fight camera, the version players have beside the newer one.

    python tools/animation/clip_compare.py JOB.json [--main DIR] [--sheet-only]

JOB: {"boss": "voss" | "bull" | "shen1" | "shen2" | "monk" | "fighter", "title": str, "out": sheet.png, "old_label": str, "new_label": str,
      "rows": [{"label": str, "old": clip.rbxmx or null, "new": clip.rbxmx, "times": [seconds, ...]}]}
Optional: "distance" (studs to the fighter, 8), "view": "own" (from behind him, for the player's own moves), "crop" (degrees of
height; 25 makes a cell exactly as big as on a 1080-line screen). "monk" and "fighter" are plain stand-ins (stand_in.py).
Every row shows, for each time, the old pose directly above the new one. Anselm's cloth goes through the game's own
simulation (cloth_bake.py). --main is the checkout that holds the untracked models. This file also runs inside Blender.
"""
import json
import math
import os
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
RUNNER = str(HERE.parent / "blender_job.py")  # this PC or Colab
CELL = (300, 340)
SCALE = {"voss": 1.2, "bull": 1.7, "shen1": 1.3, "shen2": 1.3, "monk": 1.0, "fighter": 1.0}  # BossRoster.luau
SOLE = -3.1924
LEAD = 0.6  # cloth_bake's idle before a "c1_" shot


def cells(job):
    for r, row in enumerate(job["rows"]):
        for side in ("old", "new"):
            if row.get(side):
                for c, t in enumerate(row["times"]):
                    yield r, side, c, t, "r%02d_%s_%d.png" % (r, side, c)


# ------------------------------------------------------------------------------------------------ inside Blender
def in_blender(job, tmp, main):
    import bpy
    import numpy as np
    from mathutils import Matrix, Vector
    sys.path.insert(0, str(HERE))
    from clip_poses import Clip

    boss = job["boss"]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    C = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
    CI = C.inverted()

    def to_blender(M):
        return C @ Matrix(np.asarray(M, float).reshape(4, 4).tolist()) @ CI

    pieces, arm = [], None  # (object, part, rest matrix)
    if boss == "voss":
        blend = main / "assets/source/bosses/general_zhao/v2_design/GeneralZhao_v2.blend"
        with bpy.data.libraries.load(str(blend), link=False) as (_, dst):
            dst.collections = ["ZhaoV2_Game"]
        for o in dst.collections[0].all_objects:
            sc.collection.objects.link(o)
            o.parent = None
            pieces.append((o, o["AsuraBone"], Matrix.Identity(4)))
        found = {f.name: f for f in blend.parent.glob("textures/*/*.png")}
        for image in bpy.data.images:  # the file remembers its textures by the Mac's paths
            hit = found.get(Path(image.filepath.replace("\\", "/")).name)
            if hit:
                image.filepath = str(hit)
                image.reload()
    elif boss == "bull":
        bpy.ops.import_scene.gltf(filepath=str(main / "work/bull_import/labelled.glb"))
        bone = {"Weapon": "RightHand", "Shield": "LeftLowerArm"}
        for o in [o for o in bpy.data.objects if o.type == "MESH"]:
            name = o.name.split(".")[0]
            pieces.append((o, bone.get(name, name), o.matrix_world.copy()))
    elif boss in ("monk", "fighter"):
        from clip_poses import _load
        from stand_in import build
        pieces = build(boss, _load(HERE / "general_zhao", "rig").fk({}), to_blender)
    else:
        phase = int(boss[-1])
        bpy.ops.import_scene.gltf(filepath=str(main / ("assets/build/grandmaster_shen/Shen_P%d_Game.glb" % phase)))
        arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
        body = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=str(main / ("assets/build/grandmaster_shen/Shen_P%d_Props.glb" % phase)))
        pieces = [(o, "Glaive", o.matrix_world.copy()) for o in set(bpy.data.objects) - body if o.type == "MESH"]
        rest = {b.name: b.bone.matrix_local.copy() for b in arm.pose.bones}

    for m in bpy.data.materials:
        images = [n for n in m.node_tree.nodes if n.type == "TEX_IMAGE" and n.image] if m.node_tree else []
        shader = next((n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None) if m.node_tree else None
        link = shader.inputs["Base Color"].links if shader else None
        color = [n for n in images if "_Color_" in n.image.name] or ([link[0].from_node] if link and link[0].from_node in images else images)
        if color:
            m.node_tree.nodes.active = color[0]

    sc.render.engine = "BLENDER_WORKBENCH"
    sh = sc.display.shading
    sh.light, sh.color_type, sh.show_cavity, sh.show_shadows = "STUDIO", "TEXTURE", True, True
    sc.view_settings.exposure = 0.3 if boss in ("monk", "fighter") else 1.5  # the bosses are near black; lift them so the pose reads
    sc.world = bpy.data.worlds.new("w")
    sh.background_type, sh.background_color = "VIEWPORT", (0.20, 0.21, 0.23)
    bpy.ops.mesh.primitive_grid_add(x_subdivisions=30, y_subdivisions=30, size=60, location=(0, 0, SOLE))
    floor = bpy.context.active_object
    for i, tint in enumerate(((0.10, 0.10, 0.11, 1), (0.15, 0.15, 0.16, 1))):
        m = bpy.data.materials.new("floor%d" % i)
        m.diffuse_color = tint
        floor.data.materials.append(m)
    for p in floor.data.polygons:
        p.material_index = (int(p.center.x // 2) + int(p.center.y // 2)) % 2
    # CameraController.luau, locked on: 1.8 across, 8 + 0.28 x the distance behind the player (16 at most), looking 10 degrees down.
    s = SCALE[boss]
    distance = job.get("distance", 8)
    back, down = min(8 + 0.28 * distance, 16), math.radians(10)
    eye = Vector((-1.8, distance + back * math.cos(down), 3 + 1.4 + back * math.sin(down))) / s
    if job.get("view") == "own":
        eye = Vector((1.8, -back * math.cos(down), 3 + 1.4 + back * math.sin(down))) / s
    eye.z += SOLE
    look = Vector((0, 0, (job.get("look", 3.9)) / s + SOLE))
    cam = bpy.data.cameras.new("fight")
    cam.sensor_fit, cam.clip_end = "VERTICAL", 400
    cam.angle_y = math.radians(job.get("crop", 40))  # the middle of the player's 70 degree view
    co = bpy.data.objects.new("fight", cam)
    sc.collection.objects.link(co)
    co.location, co.rotation_euler = eye, (look - eye).to_track_quat("-Z", "Y").to_euler()
    sc.camera = co
    sc.render.resolution_x, sc.render.resolution_y = CELL
    sc.render.image_settings.file_format = "PNG"

    loaded = {}
    for r, side, _, t, name in cells(job):
        row = job["rows"][r]
        if arm:
            if (r, side) not in loaded:
                loaded[r, side] = json.loads((tmp / ("shot_%d_%s.json" % (r, side))).read_text())
            shot = loaded[r, side]
            f = shot["frames"][min(int(round((LEAD + t) * 30)), len(shot["frames"]) - 1)]
            arm.matrix_world = Matrix.Identity(4)
            for bone, v in f["bones"].items():
                if bone in rest:
                    M = [*v[0:3], v[9], *v[3:6], v[10], *v[6:9], v[11], 0, 0, 0, 1]
                    arm.pose.bones[bone].matrix = to_blender(M) @ rest[bone]
            world = f["props"]
        else:
            if (r, side) not in loaded:
                loaded[r, side] = Clip(row[side])
            world = loaded[r, side].world(t)
        for o, part, base in pieces:
            o.matrix_world = to_blender(world[part]) @ base
        bpy.context.view_layer.update()
        sc.render.filepath = str(tmp / name)
        bpy.ops.render.render(write_still=True)
    print("CLIP_COMPARE done", flush=True)


# ------------------------------------------------------------------------------------------------ outside Blender
def bake_cloth(job, tmp, main):
    from clip_poses import Clip
    phase = int(job["boss"][-1])
    todo = []
    for r, row in enumerate(job["rows"]):
        for side in ("old", "new"):
            if row.get(side):
                bake = tmp / ("bake_%d_%s" % (r, side))
                bake.mkdir(exist_ok=True)
                idle = ROOT / ("assets/animations/opening_cast/shen/GrandmasterShen_P%d_Idle.rbxmx" % phase)
                clip = row["new"] and Path(row["new"]).stem.split("_", 2)[2]
                for path, name in ((idle, "Idle"), (row[side], clip)):
                    c = Clip(path)
                    (bake / ("GrandmasterShen_P%d_%s.json" % (phase, name))).write_text(
                        json.dumps({"length": c.length, "frames": c.frames()}))
                todo.append((r, side, bake, "c%d_%s" % (phase, clip)))
    for r, side, bake, shot in todo:
        suffix = "_cmp_%d_%s" % (r, side)
        env = dict(os.environ, SHEN_BAKE_DIR=str(bake), SHEN_SHOT_SUFFIX=suffix, SHEN_CLOTH_DIR=job.get("cloth", str(main / "work/shen_import")))
        subprocess.run([sys.executable, str(HERE / "opening_cast/cloth_bake.py"), shot], env=env, check=True,
                       stdout=subprocess.DEVNULL)
        (ROOT / "work/opening_cast_bake/shen_shots" / (shot + suffix + ".json")).replace(tmp / ("shot_%d_%s.json" % (r, side)))


def sheet(job, tmp):
    from PIL import Image, ImageDraw, ImageFont
    font = lambda n: ImageFont.truetype("C:/Windows/Fonts/segoeui.ttf", n)  # noqa: E731
    side_w, head, gap = 210, 64, 14
    wide = max(len(r["times"]) for r in job["rows"])
    heights = [CELL[1] * (2 if r.get("old") else 1) + gap + 22 for r in job["rows"]]
    im = Image.new("RGB", (side_w + wide * CELL[0], head + sum(heights)), (18, 18, 20))
    d = ImageDraw.Draw(im)
    d.text((14, 12), job["title"], font=font(28), fill="white")
    y = head
    for r, row in enumerate(job["rows"]):
        d.text((14, y + 30), row["label"], font=font(22), fill="white")
        sides = [s for s in ("old", "new") if row.get(s)]
        for k, side in enumerate(sides):
            top = y + 22 + k * CELL[1]
            d.text((14, top + CELL[1] // 2), job[side + "_label"], font=font(19), fill=(240, 190, 90) if side == "old" else (130, 220, 150))
            for c, t in enumerate(row["times"]):
                im.paste(Image.open(tmp / ("r%02d_%s_%d.png" % (r, side, c))).convert("RGB"), (side_w + c * CELL[0], top))
        for c, t in enumerate(row["times"]):
            d.text((side_w + c * CELL[0] + 6, y), "%.2f s" % t, font=font(15), fill=(170, 170, 170))
        y += heights[r]
    Path(job["out"]).parent.mkdir(parents=True, exist_ok=True)
    im.save(job["out"])
    print("wrote", job["out"], im.size)


def main():
    argv = sys.argv[1:]
    main_dir = Path(argv[argv.index("--main") + 1]) if "--main" in argv else Path("C:/Users/disha/AsurasPath")
    job = json.loads(Path(argv[0]).read_text(encoding="utf8"))
    tmp = ROOT / "work/clip_compare" / Path(argv[0]).stem
    tmp.mkdir(parents=True, exist_ok=True)
    if "--sheet-only" not in argv:
        if job["boss"].startswith("shen"):
            bake_cloth(job, tmp, main_dir)
        for *_, name in cells(job):
            (tmp / name).unlink(missing_ok=True)  # a failed render must not leave an older picture to be read as new
        models = {"voss": ["assets/source/bosses/general_zhao/v2_design/GeneralZhao_v2.blend", "assets/source/bosses/general_zhao/v2_design/textures"],
                  "bull": ["work/bull_import/labelled.glb"],
                  "shen": ["assets/build/grandmaster_shen/Shen_P%s_%s.glb" % (job["boss"][-1], k) for k in ("Game", "Props")]}
        sends = [a for p in (HERE, HERE.parent / "blender/bull_import", HERE.parent / "blender/shen_import", tmp, *(main_dir / m for m in models.get(job["boss"].rstrip("12"), []))) for a in ("--send", str(p))]
        run = subprocess.run([sys.executable, RUNNER, "blender", "--what", job["title"], *sends, "--out", str(tmp), "--",
                              "-b", "--factory-startup", "--python-exit-code", "1", "-P", __file__, "--",
                              str(Path(argv[0]).resolve()), str(tmp), str(main_dir)], capture_output=True, text=True)
        if run.returncode == 75:
            sys.exit(75)  # this machine cannot take it now: the queue tries the other one
        if run.returncode or "CLIP_COMPARE done" not in run.stdout:
            sys.exit(run.stdout[-2500:] + run.stderr[-2500:])
    sheet(job, tmp)


if __name__ == "__main__":
    if "bpy" in sys.modules or Path(sys.executable).stem.lower() == "blender" or "--" in sys.argv:
        a = sys.argv[sys.argv.index("--") + 1:]
        in_blender(json.loads(Path(a[0]).read_text(encoding="utf8")), Path(a[1]), Path(a[2]))
    else:
        main()
