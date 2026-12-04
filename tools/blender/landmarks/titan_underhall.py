"""The Sleeper's Underhall: the Slumbering Titan's arena under the deep Bellwood (blockout pass).

  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --python-exit-code 1 -P tools/blender/landmarks/titan_underhall.py -- [out_dir]
  default out_dir: outputs/boss-integration-2026-12-03/titan-underhall/blockout     env: UH_SAMPLES (EEVEE, default 32)

Brief: outputs/boss-integration-2026-12-03/titan-underhall/BRIEF.md. This pass is the blockout only: silhouette, scale and
fight space, with flat materials, so the creator can judge the layout before any kit piece is modelled in detail.

Layout (studs, Z up, origin at the hall floor centre; +Y is north, toward the dais):
  cavern      an irregular dome about 260 x 250 across and 105 high over a 240 x 240 temple floor
  sinkhole    a vertical shaft 30 studs in radius, its axis over (0, 52), from the ceiling to the forest floor at z = 125;
              the shaft's light falls on the bowl post and the Elder's bowed head
  descent     a broken stair one turn round the shaft wall, then a ruined ramp along the east cavern wall to the floor
              at the south-east corner, so the player walks the hall's length toward the dais (the reveal)
  pillars     two irregular rows (x about +-58), standing / snapped / fallen; four standing pillars sit inside the fight
              ring as collision (BRIEF item 2: the wall stop must hold against pillars)
  fight ring  the 180 x 180 arena box centred on (0, 5); 40 clear studs round the Titan's spawn at (0, 60)
  dais        three steps at the north end; the Elder seated on it (proxy ~20 studs standing, ~14 seated at scale 3)
  sealing     the broken pillar behind him: jade core split, six chain anchors, five chains slack and broken, one taut
  pool        ankle-deep water in the south third, the drip line, outside the ring
Scale: a 5-stud player figure stands at the ring's south edge in every render.
"""
import math
import os
import random
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector, noise

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = Path(argv[0]) if argv else ROOT / "outputs/boss-integration-2026-12-03/titan-underhall/blockout"
OUT.mkdir(parents=True, exist_ok=True)
SAMPLES = int(os.environ.get("UH_SAMPLES", "32"))
random.seed(11)

SHAFT = Vector((0.0, 52.0))
SHAFT_R = 30.0
CEIL = 105.0
SURFACE = 125.0
RING_C = Vector((0.0, 5.0))
RING = 180.0
SPAWN = Vector((0.0, 60.0, 0.0))

# ---------------------------------------------------------------- scene, collections, materials
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
root = bpy.data.collections.new("COL_TitanUnderhall")
sc.collection.children.link(root)
COLS = {}
for n in ("COL_Reference", "COL_Blockout", "COL_Lights"):
    c = bpy.data.collections.new(n)
    root.children.link(c)
    COLS[n] = c


def mat(name, rgb, rough=0.85, emit=None, strength=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    p = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    p.inputs["Base Color"].default_value = (*[c / 255 for c in rgb], 1)
    p.inputs["Roughness"].default_value = rough
    if emit:
        p.inputs["Emission Color"].default_value = (*[c / 255 for c in emit], 1)
        p.inputs["Emission Strength"].default_value = strength
    return m


M = {
    "Rock": mat("MAT_UH_WetRock", (34, 36, 38), 0.45),
    "Granite": mat("MAT_UH_Granite", (95, 104, 96)),
    "Floor": mat("MAT_UH_FloorStone", (118, 124, 114)),
    "Moss": mat("MAT_UH_Moss", (74, 96, 52), 0.95),
    "Root": mat("MAT_UH_RootBark", (78, 62, 48), 0.9),
    "Jade": mat("MAT_UH_JadeCore", (88, 160, 128), 0.3, (88, 200, 150), 1.5),
    "Iron": mat("MAT_UH_ChainIron", (58, 52, 48), 0.6),
    "Bronze": mat("MAT_UH_Bronze", (140, 98, 52), 0.4),
    "Titan": mat("MAT_UH_TitanProxy", (88, 98, 84)),
    "Player": mat("MAT_UH_PlayerFigure", (200, 60, 40), 0.6),
    "Water": mat("MAT_UH_Water", (40, 58, 52), 0.05),
    "Ring": mat("MAT_UH_RingGuide", (220, 200, 60), 0.5, (220, 200, 60), 0.6),
}


def put(obj, col="COL_Blockout", material=None):
    for c in obj.users_collection:
        c.objects.unlink(obj)
    COLS[col].objects.link(obj)
    if material is not None:
        obj.data.materials.clear()
        obj.data.materials.append(material)
    return obj


def from_bm(name, bm, material, col="COL_Blockout"):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    COLS[col].objects.link(ob)
    ob.data.materials.append(material)
    return ob


def box(name, size, loc, material, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    ob = bpy.context.active_object
    ob.name = name
    ob.scale = size
    bpy.ops.object.transform_apply(scale=True)
    return put(ob, material=material)


def cyl(name, r, h, loc, material, verts=12, rot=(0, 0, 0), r2=None):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r, radius2=r if r2 is None else r2, depth=h,
                                    location=loc, rotation=rot)
    ob = bpy.context.active_object
    ob.name = name
    return put(ob, material=material)


# ---------------------------------------------------------------- cavern shell (inward-facing, displaced dome)
def cavern():
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=5, radius=1.0)
    for v in bm.verts:
        d = v.co.copy()
        z = max(d.z, -0.02)
        p = Vector((d.x * 132.0, d.y * 126.0, z * CEIL))
        n = noise.fractal(p * 0.018, 0.55, 2.1, 4)
        ridge = noise.ridged_multi_fractal(p * 0.04, 0.8, 2.0, 3, 1.0, 2.0)
        s = 1.0 + 0.10 * n + 0.03 * ridge
        v.co = Vector((p.x * s, p.y * s, max(-2.0, p.z * (1.0 + 0.12 * n))))
    gone = [v for v in bm.verts if (Vector((v.co.x, v.co.y)) - SHAFT).length < SHAFT_R and v.co.z > CEIL * 0.55]
    bmesh.ops.delete(bm, geom=gone, context="VERTS")
    bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    return from_bm("SM_UH_CavernShell_Blockout", bm, M["Rock"])


def shaft():
    bm = bmesh.new()
    segs, rings = 40, 10
    rows = []
    for j in range(rings + 1):
        z = CEIL * 0.7 + (SURFACE - CEIL * 0.7) * j / rings
        row = []
        for i in range(segs):
            a = 2 * math.pi * i / segs
            r = SHAFT_R * (1.0 + 0.12 * noise.noise(Vector((math.cos(a) * 3, math.sin(a) * 3, z * 0.05))))
            if j == rings:
                r *= 1.15  # the lip flares where the forest floor collapsed
            row.append(bm.verts.new((SHAFT.x + r * math.cos(a), SHAFT.y + r * math.sin(a), z)))
        rows.append(row)
    for j in range(rings):
        for i in range(segs):
            a, b = rows[j][i], rows[j][(i + 1) % segs]
            c, d = rows[j + 1][(i + 1) % segs], rows[j + 1][i]
            bm.faces.new((a, d, c, b))
    return from_bm("SM_UH_Sinkhole_Blockout", bm, M["Rock"])


# ---------------------------------------------------------------- floor, steps, pool
def floor():
    box("SM_UH_TempleFloor_Blockout", (240, 240, 2), (0, 0, -1), M["Floor"])
    box("SM_UH_Pool_Blockout", (120, 26, 0.4), (-20, -103, 0.15), M["Water"])  # south of the ring (edge y = -85)
    for k, (w, d, h) in enumerate(((96, 46, 2.0), (76, 36, 2.0), (56, 26, 2.0))):
        box(f"SM_UH_Dais_Step{k + 1}_Blockout", (w, d, h), (0, 88 - k * 1.0, h / 2 + k * 2.0), M["Granite"])


# ---------------------------------------------------------------- pillars
def pillar(name, x, y, kind, h=None, yaw=0.0):
    r = 6.0
    if kind == "standing":
        h = h or CEIL * 0.88
        cyl(name + "_Shaft", r, h, (x, y, h / 2), M["Granite"], verts=8)
        box(name + "_Plinth", (r * 2.8, r * 2.8, 4), (x, y, 2), M["Granite"])
        box(name + "_Capital", (r * 3.0, r * 3.0, 5), (x, y, h - 2.5), M["Granite"])
        cyl(name + "_MossCap", r * 1.02, 6, (x, y, 7), M["Moss"], verts=8)
    elif kind == "snapped":
        h = h or random.uniform(18, 34)
        box(name + "_Plinth", (r * 2.8, r * 2.8, 4), (x, y, 2), M["Granite"])
        cyl(name + "_Shaft", r, h, (x, y, h / 2), M["Granite"], verts=8, r2=r * 0.85)
        for k in range(3):  # fallen drums at its foot
            a = yaw + k * 0.9
            cyl(name + f"_Drum{k}", r, 7, (x + math.cos(a) * (10 + k * 7), y + math.sin(a) * (10 + k * 7), r),
                M["Granite"], verts=8, rot=(math.pi / 2, 0, a + 0.3))
    elif kind == "fallen":
        cyl(name + "_Shaft", r, h or 70.0, (x, y, r * 0.95), M["Granite"], verts=8, rot=(math.pi / 2, 0, yaw))


def colonnade():
    # west and east rows, irregular; the ring (x -90..90, y -85..95) keeps four standing pillars inside it
    west = [(-58, 62, "standing"), (-62, 24, "snapped"), (-57, -14, "standing"), (-61, -52, "snapped"), (-104, -92, "standing")]
    east = [(57, 64, "snapped"), (60, 26, "standing"), (56, -12, "snapped"), (61, -50, "standing"), (104, 96, "standing")]
    for i, (x, y, k) in enumerate(west + east):
        pillar(f"SM_UH_Pillar_{i:02d}_{k}", x + random.uniform(-2, 2), y, k, yaw=random.uniform(0, 6.28))
    pillar("SM_UH_Pillar_Fallen", -40, -34, "fallen", h=66, yaw=math.radians(62))  # west half, the centre stays open
    # the outer ring engaged with the cavern wall: none behind the dais (north) or on the ramp foot (south-east)
    for i, deg in enumerate((135, 160, 185, 210, 235, 255, 275, 20, 0, 340)):
        a = math.radians(deg)
        pillar(f"SM_UH_WallPillar_{i:02d}", math.cos(a) * 114, math.sin(a) * 110 + 4, "snapped", h=random.uniform(30, 60),
               yaw=a + math.pi)


# ---------------------------------------------------------------- descent: shaft stair + east ramp
def descent():
    steps = 36
    top, bottom = SURFACE - 2, CEIL * 0.72
    for i in range(steps):
        t = i / (steps - 1)
        a = math.radians(-90 + 360 * t)
        z = top - (top - bottom) * t
        r = SHAFT_R - 4.5
        if i in (9, 10, 23):  # broken treads: the stair is a ruin
            continue
        box(f"SM_UH_ShaftStair_{i:02d}", (8, 4.2, 1.2), (SHAFT.x + r * math.cos(a), SHAFT.y + r * math.sin(a), z),
            M["Granite"], rot=(0, 0, a + math.pi / 2))
    # off the shaft stair's foot east to the cavern wall, then south along the wall outside the ring (x > 90)
    p0 = Vector((SHAFT.x + 28, SHAFT.y - 4, bottom - 1))
    p1 = Vector((108, 40, 58))
    p2 = Vector((106, -104, 1))
    pts = [p0.lerp(p1, t) for t in (0, 0.25, 0.5, 0.75)] + [p1.lerp(p2, t) for t in (0, 0.25, 0.5, 0.75, 1.0)]
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]
        d = b - a
        yaw = math.atan2(d.y, d.x)
        pitch = math.atan2(d.z, Vector((d.x, d.y)).length)
        box(f"SM_UH_Ramp_{i:02d}", (d.length + 0.6, 10, 2), (a + b) / 2, M["Granite"], rot=(0, -pitch, yaw))


# ---------------------------------------------------------------- the Elder, the sealing pillar, chains, bowl, roots
def elder():
    base = Vector((0, 90, 6))
    box("SM_UH_TitanProxy_Hips", (12, 9, 5), base + Vector((0, 2, 2.5)), M["Titan"])
    box("SM_UH_TitanProxy_Torso", (13, 8, 11), base + Vector((0, 0.5, 9.5)), M["Titan"], rot=(math.radians(-18), 0, 0))
    box("SM_UH_TitanProxy_Head", (5, 5, 5), base + Vector((0, -4.5, 14.5)), M["Titan"], rot=(math.radians(-35), 0, 0))
    for s in (-1, 1):
        box(f"SM_UH_TitanProxy_Shin{s}", (3.4, 3.4, 7), base + Vector((s * 4.2, -5.5, -0.5)), M["Titan"])
        box(f"SM_UH_TitanProxy_Arm{s}", (3, 3, 10), base + Vector((s * 7.6, -3.2, 6.5)), M["Titan"],
            rot=(math.radians(-25), 0, 0))
    sp = Vector((0, 108, 6))
    cyl("SM_UH_SealPillar_Base", 9, 44, sp + Vector((0, 0, 22)), M["Granite"], verts=8)
    cyl("SM_UH_SealPillar_Core", 3.2, 52, sp + Vector((0, -1.5, 26)), M["Jade"], verts=8)
    box("SM_UH_SealPillar_Break", (20, 20, 3), sp + Vector((2, 0, 45)), M["Granite"], rot=(0.2, 0.15, 0.4))
    for k in range(6):  # six anchors; five broken chains slack to the floor, one taut into his back
        a = math.radians(-150 + k * 60)
        anc = sp + Vector((math.cos(a) * 10, math.sin(a) * 10, 30 + (k % 2) * 6))
        box(f"SM_UH_ChainAnchor_{k}", (3, 3, 3), anc, M["Iron"])
        if k == 1:
            end, sag = base + Vector((0, 3, 12)), 0.0
        else:
            end, sag = Vector((anc.x * 1.6 + random.uniform(-6, 6), anc.y - 6 + random.uniform(-4, 4), 6.5)), 6.0
        n = 14
        for i in range(n):
            t = (i + 0.5) / n
            p = anc.lerp(end, t)
            p.z -= sag * math.sin(math.pi * t)
            box(f"SM_UH_Chain_{k}_{i:02d}", (1.0, 1.0, 1.6), p, M["Iron"], rot=(random.uniform(0, 1), 0, a))
    cyl("SM_UH_BowlPost", 1.2, 4.5, (0, 72, 6 + 2.25), M["Granite"], verts=8)
    cyl("SM_UH_Bowl", 1.8, 0.9, (0, 72, 6 + 4.95), M["Bronze"], verts=16, r2=1.2)
    for k in range(9):  # roots from the ceiling knotting into his back
        top = Vector((random.uniform(-30, 30), random.uniform(85, 118), CEIL * random.uniform(0.75, 0.9)))
        end = base + Vector((random.uniform(-5, 5), random.uniform(2, 5), random.uniform(9, 15)))
        d = end - top
        cyl(f"SM_UH_Root_{k}", random.uniform(0.9, 2.0), d.length, (top + end) / 2, M["Root"], verts=6,
            rot=d.to_track_quat("Z", "Y").to_euler())


def root_curtains():
    for k in range(26):
        a = random.uniform(0, 2 * math.pi)
        r = random.uniform(8, SHAFT_R + 4)
        L = random.uniform(15, 45)
        cyl(f"SM_UH_RootCurtain_{k:02d}", random.uniform(0.3, 0.8), L,
            (SHAFT.x + math.cos(a) * r, SHAFT.y + math.sin(a) * r, CEIL * 0.85 - L / 2 + 10), M["Root"], verts=5)


# ---------------------------------------------------------------- references: ring guide, spawn clearance, player
def references():
    h = RING / 2
    for i, (sx, sy, w, d) in enumerate(((0, -1, RING, 1.2), (0, 1, RING, 1.2), (-1, 0, 1.2, RING), (1, 0, 1.2, RING))):
        box(f"REF_UH_FightRing_{i}", (w, d, 0.3), (RING_C.x + sx * h, RING_C.y + sy * h, 0.2), M["Ring"])
        put(bpy.data.objects[f"REF_UH_FightRing_{i}"], "COL_Reference")
    for k in range(32):
        a = 2 * math.pi * k / 32
        box(f"REF_UH_SpawnClear_{k:02d}", (2, 2, 0.3), (SPAWN.x + 40 * math.cos(a), SPAWN.y + 40 * math.sin(a), 0.2), M["Ring"])
        put(bpy.data.objects[f"REF_UH_SpawnClear_{k:02d}"], "COL_Reference")
    for nm, at in (("REF_UH_Player", (6, -80, 2.5)), ("REF_UH_PlayerAtBowl", (3, 69, 8.5))):
        cyl(nm, 1.0, 5, at, M["Player"], verts=8)
        put(bpy.data.objects[nm], "COL_Reference")


# ---------------------------------------------------------------- light and cameras
def lights():
    def add(name, kind, loc, energy, color, **kw):
        d = bpy.data.lights.new(name, kind)
        d.energy = energy
        d.color = color
        for k, v in kw.items():
            setattr(d, k, v)
        o = bpy.data.objects.new(name, d)
        o.location = loc
        COLS["COL_Lights"].objects.link(o)
        return o
    s = add("LGT_UH_ShaftDaylight", "SPOT", (SHAFT.x, SHAFT.y + 6, SURFACE + 30), 2.6e6, (0.78, 0.84, 0.9),
            spot_size=math.radians(38), spot_blend=0.5, shadow_soft_size=6)
    s.rotation_euler = (math.radians(8), 0, 0)
    for k in range(14):
        a = math.radians(200 + k * 10)
        add(f"LGT_UH_Candle_{k:02d}", "POINT", (math.cos(a) * 104, math.sin(a) * 104 + 8, random.uniform(3, 9)),
            9000, (1.0, 0.7, 0.43), shadow_soft_size=1)
    for x in (-24, 24):
        add(f"LGT_UH_DaisCandles_{x}", "POINT", (x, 80, 9), 14000, (1.0, 0.7, 0.43), shadow_soft_size=1)
    add("LGT_UH_JadeCrack", "POINT", (0, 104, 30), 30000, (0.35, 0.8, 0.6), shadow_soft_size=3)
    w = bpy.data.worlds.new("WLD_UH_Dark")
    w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (0.012, 0.014, 0.016, 1)
    sc.world = w
    return bg


def camera(name, loc, target, lens, ortho=None):
    d = bpy.data.cameras.new(name)
    d.lens = lens
    if ortho:
        d.type = "ORTHO"
        d.ortho_scale = ortho
    d.clip_end = 2000
    o = bpy.data.objects.new(name, d)
    o.location = loc
    o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    COLS["COL_Reference"].objects.link(o)
    return o


def setup_render():
    ids = {e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items}
    sc.render.engine = next(e for e in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT") if e in ids)
    sc.render.resolution_x, sc.render.resolution_y = 1600, 900
    try:
        sc.eevee.taa_render_samples = SAMPLES
    except AttributeError:
        pass
    try:
        sc.view_settings.view_transform = "AgX"
    except TypeError:
        pass
    sc.view_settings.exposure = 0.6


def main():
    cavern()
    shaft()
    floor()
    colonnade()
    descent()
    elder()
    root_curtains()
    references()
    bg = lights()
    setup_render()
    shots = [
        camera("CAM_UH_Reveal", (40, -112, 12), (0, 88, 20), 24),  # past the ramp foot: the hall's length to the dais
        camera("CAM_UH_Plan", (0, 0, 380), (0, 0.01, 0), 28, ortho=290),  # top-down layout with the ring guide
        camera("CAM_UH_Bowl", (6, 52, 7), (0, 92, 14), 24),  # the player at the bowl, the Elder above
        camera("CAM_UH_Descent", (SHAFT.x - 18, SHAFT.y - 10, CEIL * 0.95), (0, -40, 0), 20),  # from the shaft stair
    ]
    for cam in shots:
        sc.camera = cam
        plan = cam.name == "CAM_UH_Plan"
        for n in ("SM_UH_CavernShell_Blockout", "SM_UH_Sinkhole_Blockout"):
            bpy.data.objects[n].hide_render = plan
        bg.inputs["Strength"].default_value = 25.0 if plan else 1.0
        sc.render.filepath = str(OUT / f"{cam.name}.png")
        bpy.ops.render.render(write_still=True)
        print("[UH] rendered", sc.render.filepath, flush=True)
    tris = 0
    for o in bpy.data.objects:
        if o.type == "MESH":
            o.data.calc_loop_triangles()
            tris += len(o.data.loop_triangles)
    blend = ROOT / "work/titan-underhall/titan_underhall_blockout.blend"
    blend.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(blend))
    print(f"[UH] blockout done: {len(bpy.data.objects)} objects, {tris} tris, saved {blend}", flush=True)


main()
