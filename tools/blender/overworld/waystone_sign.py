"""Waystone sign: a stone fingerpost whose two arms point their own ways (headless, procedural).

ROUTE_STUDY.md 7.1 and PBZ_SECTION7_COMPARISON.md change 2: the Gate Terrace waystone gets two carved directions, north to
the Snow Refuge and east to the ossuary. The game has no readable sign, so this is the reusable one: a post and two arms.
Each arm is its own kit piece and takes its own yaw when placed, so one post serves any fork (keep the two arms 30 degrees
or more apart: the high arm's knee brace drops past the low arm's top). Each arm face carries a recessed field for one
SurfaceGui line (the words are canon-world's and stay out of the mesh), readable at 20 studs.

Run from the repo root (takes work/vesperhold-claude/heavy.lock first; see work/STUDIO_QUEUE.md):
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --python-exit-code 1 -P tools/blender/overworld/waystone_sign.py

Units: 1 Blender unit = 1 stud, Z up, Z=0 is grade. All three pieces share one pivot: the post's foot on grade, so they
place at one point. An arm points along Blender +X; its text faces are the planes Y = +-FACE_Y. The export lands Blender
(x, y, z) on Roblox local (-x, z, y): an arm points along local -X and its text faces are the MeshPart's Front (-Z) and
Back (+Z) faces.

Output: work/vesperhold-claude/waystone-sign/ (three GLBs, parts list, manifest) and review renders in
outputs/claude-open-world-2026-11-14/captures/kit/waystone-sign/. Shares the gate arch's atlas (gate_terrace_arch.py).

Environment switches: SIGN_NO_RENDER=1  SEAL_ENGINE=BLENDER_EEVEE  SEAL_SAMPLES=32
"""
import json
import os
import random
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
import gate_terrace_arch as ga  # noqa: E402
import region_seal_pillar as seal  # noqa: E402

ROOT = seal.ROOT
NAME = "Waystone_Sign"
WORK = ROOT / "work/vesperhold-claude/waystone-sign"
RENDERS = ROOT / "outputs/claude-open-world-2026-11-14/captures/kit/waystone-sign"
seal.NAME, seal.WORK, seal.RENDERS = NAME, WORK, RENDERS
ga.WORK = WORK
T, STEP, TOL = seal.T_STONE, .6, .3

ARM_Z = {"ArmHigh": 8.25, "ArmLow": 6.2}     # board centre heights
ARM_X0, ARM_X1, TIP = .3, 8.8, .9            # root (inside the post), tip, length of the pointed end
HALF_H, FACE_Y = .9, .2                      # board half-height and half-thickness
# Text field: x0, x1, half-height, recess depth. Two lines of about 30 characters at a 0.4 stud font (cap height about
# 0.28, some 11 px at 20 studs on a 1080p screen) fit 6.75 x 1.32; canon-world's lines run to 50 characters.
FIELD = (1.0, 7.75, .66, .05)
KNEE = 2.0                                   # the knee brace reaches this far under the board centre
POST_W, SHAFT_TOP, POST_TOP = 1.1, 9.45, 10.85
STRAP, STRAP_GAP = .13, .12                  # bronze strap half-height, and its gap above / below an arm's board

PIECES = {
    "Post": {"Stone": {"min": (-1.0, -1.0, -.8), "max": (1.0, 1.0, POST_TOP)},
             "Bronze": {"min": (-.66, -.66, ARM_Z["ArmLow"] - HALF_H - STRAP_GAP - 2 * STRAP),
                        "max": (.66, .66, ARM_Z["ArmHigh"] + HALF_H + STRAP_GAP + 2 * STRAP)}},
    "ArmHigh": {"Stone": {"min": (ARM_X0, -FACE_Y, ARM_Z["ArmHigh"] - KNEE), "max": (ARM_X1, FACE_Y, ARM_Z["ArmHigh"] + HALF_H)}},
    "ArmLow": {"Stone": {"min": (ARM_X0, -FACE_Y, ARM_Z["ArmLow"] - KNEE), "max": (ARM_X1, FACE_Y, ARM_Z["ArmLow"] + HALF_H)}},
}


def zone_post(part, fi, n, c):
    if part.fract(fi):
        return "fracture"
    if n.z > .6:
        return "ash"
    if n.z < -.6:
        return "soot"
    if c.z < .75:
        return "plinth" if c.z > -.1 else "grime"
    return "roof" if c.z > SHAFT_TOP - .1 else "seal"


def zone_arm(part, fi, n, c):
    if part.ft[fi] == "field":
        return "carved"
    if n.z > .6:
        return "lichen"                              # the gate atlas's snow cell: frost on the board's top
    if n.z < -.6:
        return "soot"
    return "seal_b"


def build_post(mats, coll):
    rng = random.Random(5101)
    p = seal.Part(f"{NAME}_Post__Stone", T)
    seal.block(p, 2.0, 2.0, -.8, .7, e=16, sp=.25, bevel=.08)
    t = SHAFT_TOP
    spec = [(POST_W + .14, POST_W + .14, .65), (POST_W + .14, POST_W + .14, .82), (POST_W, POST_W, .95), (POST_W, POST_W, t),
            (1.34, 1.34, t + .1), (1.38, 1.38, t + .32), (1.16, 1.16, t + .42), (.78, .78, t + .8), (.4, .4, t + 1.02),
            (.13, .13, t + 1.12)]
    seal.profile_loft(p, ga.dense(spec, .5), 14, 64, sp=.2)
    ga.sphere(p, Vector((0, 0, t + 1.18)), .22, 16)
    seal.erode(p, .02, .9, .01, 3.0, 5102)
    seal.chips(p, rng, 6, (.04, .1), (.15, .3), ok=lambda q, n: q.z > .7)
    stone = p.to_object(mats["stone"], coll, zone_post, drop=lambda c, n, t: c.z < -.75 and n.z < -.9)
    b = seal.Part(f"{NAME}_Post__Bronze", seal.T_BRONZE)
    # Two slim straps clasp the post above and below each arm's board: the bracket the arm hangs from.
    for z in ARM_Z.values():
        for zc in (z - HALF_H - STRAP_GAP - STRAP, z + HALF_H + STRAP_GAP + STRAP):
            z0, z1 = zc - STRAP, zc + STRAP
            w = POST_W + .16
            bs = [(POST_W - .04, POST_W - .04, z0), (w - .04, w - .04, z0), (w, w, z0 + .04), (w, w, z1 - .04),
                  (w - .04, w - .04, z1), (POST_W - .04, POST_W - .04, z1)]
            b.loft([seal.ring_pts(seal.fractions(64), ww, d, 14, zz) for ww, d, zz in ga.dense(bs, .2)])
            for k in range(4):
                a = k * np.pi / 2
                d = Vector((np.cos(a), np.sin(a), 0))
                seal.rivet(b, Vector((0, 0, zc)) + d * (w / 2), d, .055)
    bronze = b.to_object(mats["bronze"], coll, seal.zone_bronze)
    return {"Stone": stone, "Bronze": bronze}


def build_arm(key, mats, coll):
    zc = ARM_Z[key]
    board = [(ARM_X0, zc - HALF_H), (ARM_X1 - TIP, zc - HALF_H), (ARM_X1, zc), (ARM_X1 - TIP, zc + HALF_H), (ARM_X0, zc + HALF_H)]
    knee = [(ARM_X0, zc - HALF_H + .05), (2.1, zc - HALF_H + .05), (ARM_X0, zc - KNEE)]
    base = seal.Solid()
    ga.prism(base, board, "y", -FACE_Y, FACE_Y, .05)
    ga.prism(base, knee, "y", -.13, .13, .03)
    cutters = []
    x0, x1, hh, dep = FIELD
    for sy in (-1, 1):
        s = seal.Solid()
        s.box(Vector(((x0 + x1) / 2, sy * (FACE_Y + .2 - dep), zc)), Vector(((x1 - x0) / 2, 0, 0)),
              Vector((0, .2, 0)), Vector((0, 0, hh)))
        cutters.append(("field", s))
    bm, names = seal.cut(base, cutters)
    seal.split_large(bm, STEP)
    p = seal.part_from_bm(f"{NAME}_{key}__Stone", bm, T, names)
    seal.erode(p, .012, 1.2, .006, 3.5, 5200 + int(zc * 10),
               mask=lambda q, n: 0.0 if abs(q.y) > FACE_Y - dep - .01 and x0 - .02 < q.x < x1 + .02 and abs(q.z - zc) < hh + .02 else 1.0)
    return {"Stone": p.to_object(mats["stone"], coll, zone_arm)}


def field_check(obj, zc):
    """The text field floors are flat planes at |Y| = FACE_Y - depth, facing +-Y, inside the field rectangle."""
    x0, x1, hh, dep = FIELD
    area, worst = {-1: 0.0, 1: 0.0}, 0.0
    for poly in obj.data.polygons:
        c, n = poly.center, poly.normal
        if abs(n.y) > .999 and x0 + .05 < c.x < x1 - .05 and abs(c.z - zc) < hh - .05 and abs(c.y) < FACE_Y - dep / 2:
            sy = 1 if n.y > 0 else -1
            area[sy] += poly.area
            worst = max(worst, abs(abs(c.y) - (FACE_Y - dep)))
    return {"floor_area_front": round(area[-1], 3), "floor_area_back": round(area[1], 3), "plane_error": round(worst, 4)}


def render_all(groups):
    scene = bpy.context.scene
    seal.setup_scene(scene)
    helpers = seal.collection("COL_Render_Helpers")
    bpy.ops.mesh.primitive_plane_add(size=1, location=(0, 0, 0))
    g = bpy.context.active_object
    g.name, g.scale = "Ground", (600, 600, 1)
    for c in g.users_collection:
        c.objects.unlink(g)
    helpers.objects.link(g)
    g.data.materials.append(seal.flat_mat("MAT_Ground_Snow", (.55, .57, .60), rough=.9))
    yaws = {"ArmHigh": np.pi / 2, "ArmLow": 0.0}      # as at the fork: high arm north (+Y here), low arm east (+X)
    for key, yaw in yaws.items():
        for o in groups[key].values():
            o.rotation_euler = (0, 0, yaw)
    ink = seal.flat_mat("MAT_Text_Standin", (.80, .77, .70), rough=.8)    # the in-game fill: pale lime wash in the cut letters
    # canon-world's lines (src/shared/WaystoneSigns.luau), wrapped to the field's two lines as the SurfaceGui will
    for key, word in (("ArmHigh", "North \u00b7 the Headwater Gorge\nand the Snow Refuge"),
                      ("ArmLow", "East \u00b7 the Chapter's ossuary,\nunder the bell tower")):
        yaw = yaws[key]
        for sy in (-1, 1):
            bpy.ops.object.text_add(location=(0, 0, 0))
            t = bpy.context.active_object
            t.data.body, t.data.align_x, t.data.align_y, t.data.size = word, "CENTER", "CENTER", .4
            t.data.materials.append(ink)
            for c in t.users_collection:
                c.objects.unlink(t)
            helpers.objects.link(t)
            local = Vector(((FIELD[0] + FIELD[1]) / 2, sy * (FACE_Y + .005), ARM_Z[key]))
            t.rotation_euler = (np.pi / 2, 0, (np.pi if sy > 0 else 0.0) + yaw)
            t.location = Vector((local.x * np.cos(yaw) - local.y * np.sin(yaw), local.x * np.sin(yaw) + local.y * np.cos(yaw), local.z))
    fig = seal.scale_figure(helpers)
    seal.move(fig, (-2.6, 1.8, 0))                    # behind the post, clear of both arms and every camera's line
    cam = bpy.data.objects.new("CAM_Sign", bpy.data.cameras.new("CAM_Sign"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    lums = {}
    mid = (FIELD[0] + FIELD[1]) / 2
    lums["three_quarter"] = seal.shoot(scene, cam, f"{NAME}_three_quarter.png", Vector((13, -14, 7.5)), (2.5, 2.5, 6.2), 40, (1200, 1200))
    # 20 studs off each face at eye height (about 5.2), 1600 x 900 at a 50 mm lens (about 40 degrees across)
    lums["read_20_low"] = seal.shoot(scene, cam, f"{NAME}_read_20_studs_low.png", Vector((mid, -20, 5.2)), (mid, 0, 6.2), 50, (1600, 900))
    lums["read_20_high"] = seal.shoot(scene, cam, f"{NAME}_read_20_studs_high.png", Vector((20, mid, 5.2)), (0, mid, 8.25), 50, (1600, 900))
    return lums


def main():
    ver = bpy.app.version_string
    if not ver.startswith(seal.BLENDER):
        raise RuntimeError(f"Written for Blender {seal.BLENDER}, running {ver}")
    WORK.mkdir(parents=True, exist_ok=True)
    RENDERS.mkdir(parents=True, exist_ok=True)
    (WORK / "parts.json").write_text(json.dumps({"units": "studs", "tolerance": TOL, "pivot": "post foot on grade",
                                                "arm_heights": ARM_Z, "field": FIELD, "pieces": PIECES}, indent=2) + "\n",
                                     encoding="utf-8")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats = ga.make_materials()
    coll = seal.collection("COL_" + NAME)
    groups = {"Post": build_post(mats, coll), "ArmHigh": build_arm("ArmHigh", mats, coll), "ArmLow": build_arm("ArmLow", mats, coll)}
    hard, pieces, notes = [], {}, {}
    for key, subs in groups.items():
        rows = []
        for sub, obj in subs.items():
            tris, lo, hi, _ = seal.mesh_info(obj)
            exp = PIECES[key][sub]
            dev = float(max(np.abs(lo - np.array(exp["min"])).max(), np.abs(hi - np.array(exp["max"])).max()))
            if dev > TOL:
                hard.append(f"{obj.name}: bounds differ from the parts list by {dev:.2f} ({lo.round(2)} to {hi.round(2)})")
            topo = seal.topology(obj)
            if topo["flipped_edges"]:
                hard.append(f"{obj.name}: {topo['flipped_edges']} flipped edges")
            rows.append({"name": obj.name, "material": obj.data.materials[0].name, "triangles": tris,
                         "bounds_min": [round(float(v), 3) for v in lo], "bounds_max": [round(float(v), 3) for v in hi],
                         "parts_list_deviation": round(dev, 3), "topology": topo})
            print(f"SIGN {obj.name}: {tris} triangles, bounds {lo.round(2)} to {hi.round(2)}, deviation {dev:.2f}", flush=True)
        pieces[key] = rows
    dg = bpy.context.evaluated_depsgraph_get()
    post = [BVHTree.FromObject(o, dg) for o in groups["Post"].values()]
    for key in ARM_Z:
        arm = groups[key]["Stone"]
        tree = BVHTree.FromObject(arm, dg)
        touch = sum(len(tree.overlap(t)) for t in post)
        fc = field_check(arm, ARM_Z[key])
        notes[key] = {"touches_post": bool(touch), "field": fc}
        if not touch:
            hard.append(f"{key} does not touch the post")
        if fc["floor_area_front"] < 2.5 or fc["floor_area_back"] < 2.5 or fc["plane_error"] > .002:
            hard.append(f"{key}: text field floor is not a clean plane on both faces {fc}")
    print("SIGN checks: " + json.dumps(notes), flush=True)
    files = {}
    for key, subs in groups.items():
        path = WORK / f"{NAME}_{key}.glb"
        seal.export_glb(list(subs.values()), path)
        files[key] = path
    lums = None
    if not os.environ.get("SIGN_NO_RENDER"):
        lums = render_all(groups)
    manifest = {"units": "studs (1 Blender unit)", "blender": ver, "pivot": "post foot on grade, shared by all three pieces",
                "axes": "Blender X along an arm, Y its thickness, Z up; Roblox local = (-x, z, y): an arm points local -X, "
                        "its text faces are the MeshPart Front (-Z) and Back (+Z)",
                "text": {"arm_heights": ARM_Z, "field_x": FIELD[:2], "field_half_height": FIELD[2], "recess": FIELD[3],
                         "face_abs_y": FACE_Y, "words": "canon-world's, as a SurfaceGui on each face; not in the mesh"},
                "placement": "arms 30 degrees or more apart in yaw", "atlas": "the gate arch's GateArch_* 2048 atlas",
                "pieces": pieces, "glb": {k: v.relative_to(ROOT).as_posix() for k, v in files.items()}, "checks": notes,
                "render_mean_luminance": lums, "failures": hard, "reimport": {}}
    for key, path in files.items():
        manifest["reimport"][key] = seal.reimport(path)
    (WORK / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    print(f"SIGN reimport: {json.dumps(manifest['reimport'])}", flush=True)
    if hard:
        raise RuntimeError("SIGN checks failed: " + "; ".join(hard))
    print("SIGN done", flush=True)


if __name__ == "__main__":
    main()
