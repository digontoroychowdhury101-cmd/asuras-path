"""Review renders of Skarn's baked clips on his rigged sculpt (EEVEE, 384 px; a heavy.lock Blender job), and their sheets.

    blender -b work/boss_import/wyrm/rig/AzureWyrm_rig.blend --python tools/animation/wyrm/wyrm_review.py -- [Clip,...]
    python tools/animation/wyrm/wyrm_review.py sheet          # (no Blender) one contact sheet per clip

Reads work/wyrm_anim/bake/<Clip>.json (wyrm_clips.py), sets each bone's basis rotation and the Root's translation at the
review times below, and writes work/wyrm_anim/review/<Clip>_<view>_<t>.png from a three-quarter view (q1) and a high rear
view (rear) that shows the wings' spread and beat. A ground plane sits at the paws' rest height, so a planted paw reads
on it and a sinking one shows. The rig, its weights and the meshes are not changed or saved."""
import json
import math
import os
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
BAKE = os.environ.get("WYRM_REVIEW_BAKE") or os.path.join(ROOT, "work", "wyrm_anim", "bake")  # e.g. a bake of the live (HEAD) clips
OUT = os.environ.get("WYRM_REVIEW_OUT") or os.path.join(ROOT, "work", "wyrm_anim", "review")
STUDS = 5.0
TIMES = {
    "Idle": [0.0, 1.3, 2.3, 3.4],
    "Hover": [0.0, 0.76, 1.2, 1.64],  # mid-upstroke (folded), top, mid-downstroke, bottom
    "FlyForward": [0.0, 0.76, 1.2, 1.64],
    "FlyBankLeft": [0.0, 1.2],
    "FlyBankRight": [0.0, 1.2],
    "Glide": [0.0, 0.7, 1.4, 2.1],
    "GlideBankLeft": [0.0],
    "GlideBankRight": [0.0],
    "WalkForward": [0.0, 0.275, 0.55, 0.825],
    "RunForward": [0.0, 0.175, 0.35, 0.525],
    "Takeoff": [0.0, 0.35, 0.55, 0.7, 1.0, 1.3],
    "Land": [0.0, 0.25, 0.5, 1.0, 1.6],
    "Strike": [0.0, 0.3, 0.5, 0.8],
    "WingSweep": [0.0, 0.8, 1.03, 1.15, 1.28, 1.8],
    "AzureTail": [0.0, 0.9, 1.15, 1.4, 1.65, 2.4],
    "DescendingThunder": [0.0, 1.0, 1.2, 1.44, 2.8, 3.6],
    "Orbit": [0.0, 0.6, 1.0, 1.6, 2.2, 2.3, 3.0],
    "StormVanish": [0.0, 0.7, 1.0, 2.0, 2.68, 2.8, 3.6],
    "HeavenlyBreathRun": [0.35, 0.7, 1.2, 1.45, 2.0, 3.5, 5.6, 6.2],
    "PostureBreak": [0.0, 0.08, 0.7, 1.5, 2.5],
    "Death": [0.0, 0.35, 1.0, 1.6, 2.6],
    "HitLightLeft": [0.0, 0.08, 0.2, 0.5],
    "HitLightFront": [0.08, 0.2],
    "DeathblowVictim": [0.0, 0.15, 0.6, 1.0, 1.6],
}
TIMES.update(json.loads(os.environ.get("WYRM_REVIEW_TIMES", "{}")))  # e.g. frame-stepped times for a pop audit


def render_all(only):
    import bpy
    from mathutils import Quaternion, Vector

    os.makedirs(OUT, exist_ok=True)
    sc = bpy.context.scene
    try:
        sc.render.engine = "BLENDER_EEVEE"
    except TypeError:
        sc.render.engine = "BLENDER_EEVEE_NEXT"
    sc.render.resolution_x = sc.render.resolution_y = int(os.environ.get("WYRM_REVIEW_RES", "384"))
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value = (0.6, 0.6, 0.62, 1)
    bg.inputs[1].default_value = 0.5
    sc.world = w
    for rot, energy in (((55, 0, 35), 3.2), ((70, 0, -60), 1.2), ((120, 0, 170), 1.6)):
        light = bpy.data.lights.new("sun", "SUN")
        light.energy = energy
        ob = bpy.data.objects.new("LGT_sun", light)
        ob.rotation_euler = [math.radians(a) for a in rot]
        sc.collection.objects.link(ob)
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    pts = [m.matrix_world @ Vector(c) for m in meshes for c in m.bound_box]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    cen = (lo + hi) / 2 + Vector((0, 0, 0.12))
    full = max(hi - lo) * 1.55
    ground_z = min(arm.data.bones[b].head_local.z for b in ("L_ForePaw", "R_ForePaw", "L_HindPaw", "R_HindPaw")) - 0.035
    if not os.environ.get("WYRM_REVIEW_NOGROUND"):  # aloft clips: the plane at the paws hides a pitched head and the downstroke
        bpy.ops.mesh.primitive_plane_add(size=4, location=(0, 0, ground_z))
        plane = bpy.context.active_object
        mat = bpy.data.materials.new("MAT_ground")
        mat.use_nodes = True
        bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        bsdf.inputs[0].default_value = (0.32, 0.33, 0.35, 1)
        plane.data.materials.append(mat)
    cam = bpy.data.cameras.new("cam")
    cam.type = "ORTHO"
    co = bpy.data.objects.new("CAM_review", cam)
    sc.collection.objects.link(co)
    sc.camera = co
    views = {"q1": Vector((0.7, -0.7, 0.35)).normalized(), "rear": Vector((-0.25, 0.8, 0.65)).normalized(),
             "side": Vector((1.0, 0.0, 0.12)).normalized(),  # side: a downstroke under the body shows
             "top": Vector((0.0, 0.001, 1.0)).normalized()}  # top: the spine's sideways bend; a hair of Y keeps the up axis defined
    views = {k: v for k, v in views.items() if k in os.environ.get("WYRM_REVIEW_VIEWS", "q1,rear").split(",")}
    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
    n = 0
    for name, times in TIMES.items():
        if only and name not in only:
            continue
        path = os.path.join(BAKE, name + ".json")
        if not os.path.exists(path):
            continue
        clip = json.load(open(path))
        for t in times:
            f = min(clip["frames"], key=lambda fr: abs(fr["t"] - t))
            for pb in arm.pose.bones:
                pb.rotation_quaternion = Quaternion(f["q"].get(pb.name, (1, 0, 0, 0)))
                pb.location = (0, 0, 0)
            arm.pose.bones["Root"].location = [x / STUDS for x in f["root"]]
            bpy.context.view_layer.update()
            focus = os.environ.get("WYRM_REVIEW_FOCUS")  # a bone to centre on (e.g. Head for jaw renders), framed WYRM_REVIEW_SPAN wide
            at = arm.matrix_world @ arm.pose.bones[focus].head if focus else cen
            for view, d in views.items():
                co.data.ortho_scale = float(os.environ["WYRM_REVIEW_SPAN"]) if focus else full * float(os.environ.get("WYRM_REVIEW_ZOOM", "1"))  # zoom below 1 frames closer
                co.location = at + d * 8
                co.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
                sc.render.filepath = os.path.join(OUT, "%s_%s_%.2f.png" % (name, view, t))
                bpy.ops.render.render(write_still=True)
                n += 1
    print("WYRM_REVIEW %d renders -> %s" % (n, OUT))


def sheets():
    from PIL import Image, ImageDraw

    clips = {}
    for fn in os.listdir(OUT):
        m = re.match(r"(.+)_(q1|rear)_([\d.]+)\.png$", fn)
        if m:
            clips.setdefault(m.group(1), []).append((m.group(2) == "rear", float(m.group(3)), os.path.join(OUT, fn)))
    for name, shots in sorted(clips.items()):
        shots.sort()
        cols = len([s for s in shots if not s[0]])
        ims = {(r, t): Image.open(p).convert("RGB") for r, t, p in shots}
        w, h = next(iter(ims.values())).size
        sheet = Image.new("RGB", (w * cols, 2 * h + 24), (40, 40, 44))
        draw = ImageDraw.Draw(sheet)
        times = sorted({t for _, t, _ in shots})
        for i, t in enumerate(times):
            for row, rear in enumerate((False, True)):
                if (rear, t) in ims:
                    sheet.paste(ims[(rear, t)], (i * w, 24 + row * h))
            draw.text((i * w + 6, 5), "%s %.2fs" % (name, t), fill=(235, 235, 235))
        sheet.save(os.path.join(OUT, "sheet_%s.png" % name))
        print("sheet", name, len(shots))


if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "sheet":
        sheets()
    else:
        args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
        render_all([c for c in (args[0].split(",") if args else []) if c])
