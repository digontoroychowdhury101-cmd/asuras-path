"""The Sleeper's Underhall: the Slumbering Titan's arena under the deep Bellwood (blockout pass, v2).

  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --python-exit-code 1 -P tools/blender/landmarks/titan_underhall.py -- [out_dir]
  default out_dir: outputs/boss-integration-2026-12-03/titan-underhall/blockout     env: UH_SAMPLES (EEVEE, default 32)

Brief: outputs/boss-integration-2026-12-03/titan-underhall/BRIEF.md; v2 applies AUDIT.md (scale to the real rig, the dais and
bowl inside the ring, one chain, debris out of the ring, a wall gallery instead of a bridge over the hall).
Flat materials only, so the creator can judge layout and scale before any kit piece is modelled in detail.

Layout (studs, Z up, origin at the hall floor centre; +Y is north, toward the dais):
  cavern      an irregular vault about 264 x 252 across over a 240 x 240 temple floor; nave ceiling about 64, steep walls
  oculus      the sinkhole, 20 studs in radius over (8, 72), up to the forest floor at z = 92; light only, no way down
  descent     a tunnel from a cleft in the forest floor reaches a mouth 45 studs up the east wall; a gallery stair then
              follows the wall south and down into the south vestibule, outside the fight ring, behind the pool
  pillars     four standing pillars inside the ring at (+-52, 18) and (+-52, -46), 50 tall, radius 4.2 (collision, and
              BossBodies.pillars for the Colossus); the ruined colonnade, drums and the fallen shaft lie outside the ring
  fight ring  180 x 180 centred on (0, 0); 40 clear studs round the Titan's stand-up spot at (0, 40)
  dais        44 x 28 x 4 in three steps, its front at y = 62; the Elder seated on top (about 14 studs seated, 20 standing)
  sealing     his own shattered jade pillar on its footing east of him at (24, 88); one iron chain, taut, into his back
  bowl        an empty cracked clay bowl on a 3.2-stud post on the hall floor at (0, 54)
  pool        a still reflection pool in the south strip, outside the ring
Scale: 5-stud player figures stand in the vestibule and at the bowl in every render.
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

SHAFT = Vector((8.0, 72.0))
SHAFT_R = 20.0
CEIL = 64.0
SURFACE = 92.0
RING_C = Vector((0.0, 0.0))
RING = 180.0
SPAWN = Vector((0.0, 40.0, 0.0))
SEAT = Vector((0.0, 80.0, 4.0))
SEAL = Vector((24.0, 88.0, 0.0))
BOWL = Vector((0.0, 54.0, 0.0))
GALLERY_R, GALLERY_TOP = 121.0, 45.0
GALLERY_FROM, GALLERY_TO = 35.0, -62.0  # degrees round the hall centre: east wall mouth to the south vestibule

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
    "Clay": mat("MAT_UH_CrackedClay", (150, 96, 70), 0.9),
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


# ---------------------------------------------------------------- cavern shell (inward-facing, displaced vault)
def cavern():
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=5, radius=1.0)
    for v in bm.verts:
        d = v.co.copy()
        z = max(d.z, 0.0) ** 0.35  # steep walls, a low vault: the hall reads as carved, not a bubble
        p = Vector((d.x * 132.0, d.y * 126.0, z * CEIL))
        n = noise.fractal(p * 0.02, 0.55, 2.1, 4)
        ridge = noise.ridged_multi_fractal(p * 0.045, 0.8, 2.0, 3, 1.0, 2.0)
        s = 1.0 + 0.08 * n + 0.03 * ridge
        v.co = Vector((p.x * s, p.y * s, max(-2.0, p.z * (1.0 + 0.10 * n)) if d.z > -0.02 else -2.0))
    gone = [v for v in bm.verts if (Vector((v.co.x, v.co.y)) - SHAFT).length < SHAFT_R and v.co.z > CEIL * 0.6]
    bmesh.ops.delete(bm, geom=gone, context="VERTS")
    bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    return from_bm("SM_UH_CavernShell_Blockout", bm, M["Rock"])


def shaft():
    bm = bmesh.new()
    segs, rings = 36, 8
    rows = []
    lo = CEIL * 0.75
    for j in range(rings + 1):
        z = lo + (SURFACE - lo) * j / rings
        row = []
        for i in range(segs):
            a = 2 * math.pi * i / segs
            r = SHAFT_R * (1.0 + 0.14 * noise.noise(Vector((math.cos(a) * 3, math.sin(a) * 3, z * 0.05))))
            if j == rings:
                r *= 1.2  # the lip flares where the forest floor collapsed
            row.append(bm.verts.new((SHAFT.x + r * math.cos(a), SHAFT.y + r * math.sin(a), z)))
        rows.append(row)
    for j in range(rings):
        for i in range(segs):
            a, b = rows[j][i], rows[j][(i + 1) % segs]
            c, d = rows[j + 1][(i + 1) % segs], rows[j + 1][i]
            bm.faces.new((a, d, c, b))
    return from_bm("SM_UH_Oculus_Blockout", bm, M["Rock"])


# ---------------------------------------------------------------- floor, dais, pool
def floor():
    box("SM_UH_TempleFloor_Blockout", (240, 240, 2), (0, 0, -1), M["Floor"])
    box("SM_UH_Pool_Blockout", (96, 20, 0.2), (-14, -104, 0.1), M["Water"])  # south strip, outside the ring (edge y = -90)
    # 44 x 28 x 4 in three gentle steps, its front at y = 62, all inside the ring (north edge y = 90)
    for k, (w, d, h) in enumerate(((44, 28, 1.3), (38, 23, 1.3), (32, 18, 1.4))):
        z0 = (0.0, 1.3, 2.6)[k]
        box(f"SM_UH_Dais_Step{k + 1}_Blockout", (w, d, h), (0, 90 - d / 2, z0 + h / 2), M["Granite"])
    box("SM_UH_Vestibule_Threshold", (34, 14, 0.6), (52, -106, 0.3), M["Granite"])


# ---------------------------------------------------------------- pillars
def pillar(name, x, y, kind, h=None, yaw=0.0, r=4.2, scatter=-1.0):
    if kind == "standing":
        h = h or 50.0
        cyl(name + "_Shaft", r, h, (x, y, h / 2), M["Granite"], verts=8)
        box(name + "_Plinth", (11, 11, 3), (x, y, 1.5), M["Granite"])
        box(name + "_Capital", (r * 3.0, r * 3.0, 4), (x, y, h - 2.0), M["Granite"])
        cyl(name + "_MossCap", r * 1.03, 5, (x, y, 5.5), M["Moss"], verts=8)
    elif kind == "snapped":
        h = h or random.uniform(16, 30)
        box(name + "_Plinth", (11, 11, 3), (x, y, 1.5), M["Granite"])
        cyl(name + "_Shaft", r, h, (x, y, h / 2), M["Granite"], verts=8, r2=r * 0.85)
        for k in range(2):  # drums fall outward, away from the ring
            a = yaw + k * 0.7
            cyl(name + f"_Drum{k}", r, 6, (x + scatter * (9 + k * 6), y + math.sin(a) * (6 + k * 5), r),
                M["Granite"], verts=8, rot=(math.pi / 2, 0, a))
    elif kind == "fallen":
        cyl(name + "_Shaft", r, h or 50.0, (x, y, r * 0.95), M["Granite"], verts=8, rot=(math.pi / 2, 0, yaw))


def colonnade():
    # inside the ring: exactly four standing pillars, placed to shape movement round the Titan
    for i, (x, y) in enumerate(((-52, 18), (52, 18), (-52, -46), (52, -46))):
        pillar(f"SM_UH_RingPillar_{i}", x, y, "standing")
    # the ruined colonnade outside the ring (x beyond +-90): the west row, and the east row's north end above the gallery
    west = [(-106, 78, "standing"), (-104, 40, "snapped"), (-106, 2, "standing"), (-104, -36, "snapped"), (-106, -74, "standing")]
    east = [(104, 84, "snapped")]
    for i, (x, y, k) in enumerate(west + east):
        pillar(f"SM_UH_Colonnade_{i:02d}_{k}", x, y, k, h=56 if k == "standing" else None,
               yaw=random.uniform(0, 6.28), scatter=-1.0 if x < 0 else 1.0)
    pillar("SM_UH_Pillar_Fallen", -98, -100, "fallen", h=46, yaw=math.radians(8))  # across the south-west corner


# ---------------------------------------------------------------- descent: the east-wall gallery into the south vestibule
def gallery_point(t):
    a = math.radians(GALLERY_FROM + (GALLERY_TO - GALLERY_FROM) * t)
    return Vector((math.cos(a) * GALLERY_R, math.sin(a) * GALLERY_R * 0.96, GALLERY_TOP * (1 - t)))


def descent():
    n = 44
    for i in range(n):
        p, q = gallery_point(i / n), gallery_point((i + 1) / n)
        d = q - p
        yaw = math.atan2(d.y, d.x)
        mid = (p + q) / 2
        box(f"SM_UH_Gallery_{i:02d}", (Vector((d.x, d.y)).length + 0.4, 10, 1.4), mid - Vector((0, 0, 0.7)),
            M["Granite"], rot=(0, 0, yaw))
        inward = -Vector((mid.x, mid.y)).normalized()
        if i % 3 != 1:  # a broken balustrade on the hall side; its collider in Roblox is continuous
            box(f"SM_UH_Balustrade_{i:02d}", (Vector((d.x, d.y)).length, 1.0, 3.2),
                mid + inward.to_3d() * 5.2 + Vector((0, 0, 1.6)), M["Granite"], rot=(0, 0, yaw))
    top = gallery_point(0.0)
    box("SM_UH_TunnelMouth", (12, 14, 12), top + Vector((6, 6, 6)), M["Rock"])
    cyl("SM_UH_SurfaceCleft", 9, SURFACE - GALLERY_TOP, (top.x + 10, top.y + 12, (SURFACE + GALLERY_TOP) / 2), M["Rock"], verts=10)


# ---------------------------------------------------------------- the Elder, the sealing pillar, the chain, bowl, roots
def elder():
    b = SEAT
    box("SM_UH_TitanProxy_Hips", (11, 8, 4.5), b + Vector((0, 1.5, 2.2)), M["Titan"])
    box("SM_UH_TitanProxy_Torso", (12, 7.5, 9), b + Vector((0, -0.8, 8.5)), M["Titan"], rot=(math.radians(-32), 0, 0))
    box("SM_UH_TitanProxy_ShoulderSlab", (15, 7, 3.2), b + Vector((0, -3.2, 12.6)), M["Titan"], rot=(math.radians(-20), 0, 0.06))
    box("SM_UH_TitanProxy_Head", (3.4, 3.6, 3.2), b + Vector((0, -5.6, 10.2)), M["Titan"], rot=(math.radians(-40), 0, 0))
    for s in (-1, 1):  # antlers into the hanging roots
        cyl(f"SM_UH_TitanProxy_Antler{s}", 0.45, 7, b + Vector((s * 2.6, -4.4, 14.2)), M["Root"], verts=5,
            rot=(math.radians(-25), math.radians(s * 38), 0))
    box("SM_UH_TitanProxy_BackColumn", (2.4, 2.4, 9), b + Vector((1.2, 2.4, 13)), M["Granite"], rot=(math.radians(20), 0.2, 0))
    # right hand planted on the dais at his hip; left arm draped forward over the knee
    box("SM_UH_TitanProxy_ArmR", (2.8, 2.8, 10), b + Vector((7.4, -1.0, 5.2)), M["Titan"], rot=(math.radians(-8), math.radians(-10), 0))
    box("SM_UH_TitanProxy_HandR", (3.4, 3.8, 1.6), b + Vector((8.0, -1.6, 0.8)), M["Titan"])
    box("SM_UH_TitanProxy_ArmL", (2.8, 2.8, 10), b + Vector((-5.6, -5.4, 6.2)), M["Titan"], rot=(math.radians(-55), 0, 0))
    for s in (-1, 1):
        box(f"SM_UH_TitanProxy_Thigh{s}", (3.4, 8, 3.4), b + Vector((s * 3.6, -3.8, 2.2)), M["Titan"])
        box(f"SM_UH_TitanProxy_Shin{s}", (2.6, 2.6, 6.4), b + Vector((s * 3.6, -8.2, -0.6)), M["Titan"])
        cyl(f"SM_UH_TitanProxy_Shackle{s}", 1.9, 1.1, b + Vector((s * 3.6, -8.2, -2.6)), M["Bronze"], verts=10)
    # his own pillar shard on its footing, east of him, clear of his silhouette from the hall
    cyl("SM_UH_SealPillar_Footing", 8, 2, SEAL + Vector((0, 0, 1)), M["Granite"], verts=8)
    cyl("SM_UH_SealPillar_Base", 6, 36, SEAL + Vector((0, 0, 20)), M["Granite"], verts=8, r2=5.2)
    cyl("SM_UH_SealPillar_Core", 2.2, 30, SEAL + Vector((-0.8, -1.2, 22)), M["Jade"], verts=8)
    box("SM_UH_SealPillar_Break", (13, 13, 2.4), SEAL + Vector((1, 0, 37)), M["Granite"], rot=(0.25, 0.15, 0.4))
    anc = SEAL + Vector((-5.5, -1.5, 24))
    box("SM_UH_ChainAnchor", (2.6, 2.6, 2.6), anc, M["Iron"])
    end = b + Vector((1.5, 2.0, 10))
    d = end - anc
    links = int(d.length / 1.5)
    for i in range(links):  # one chain, taut, link to link
        p = anc.lerp(end, (i + 0.5) / links)
        cyl(f"SM_UH_Chain_{i:02d}", 0.55, 1.7, p, M["Iron"], verts=6,
            rot=(d.to_track_quat("Z", "Y").to_euler().x, d.to_track_quat("Z", "Y").to_euler().y + (i % 2) * 1.57,
                 d.to_track_quat("Z", "Y").to_euler().z))
    # the empty cracked clay bowl on the hall floor at the dais foot (non-colliding in Roblox, it shatters on the wake)
    cyl("SM_UH_BowlPost", 0.9, 3.2, BOWL + Vector((0, 0, 1.6)), M["Granite"], verts=8)
    cyl("SM_UH_Bowl", 1.4, 0.7, BOWL + Vector((0, 0, 3.55)), M["Clay"], verts=14, r2=0.9)
    for k in range(9):  # roots from the vault knotting into his back
        top = Vector((random.uniform(-26, 26), random.uniform(78, 104), random.uniform(44, 54)))
        e = b + Vector((random.uniform(-4, 4), random.uniform(1, 4), random.uniform(9, 13)))
        dd = e - top
        cyl(f"SM_UH_Root_{k}", random.uniform(0.6, 1.4), dd.length, (top + e) / 2, M["Root"], verts=6,
            rot=dd.to_track_quat("Z", "Y").to_euler())


def root_curtains():
    for k in range(24):
        a = random.uniform(0, 2 * math.pi)
        r = random.uniform(6, SHAFT_R + 6)
        L = random.uniform(10, 30)
        cyl(f"SM_UH_RootCurtain_{k:02d}", random.uniform(0.25, 0.6), L,
            (SHAFT.x + math.cos(a) * r, SHAFT.y + math.sin(a) * r, CEIL * 0.95 - L / 2), M["Root"], verts=5)


# ---------------------------------------------------------------- references: ring guide, spawn clearance, players
def references():
    h = RING / 2
    for i, (sx, sy, w, d) in enumerate(((0, -1, RING, 1.2), (0, 1, RING, 1.2), (-1, 0, 1.2, RING), (1, 0, 1.2, RING))):
        box(f"REF_UH_FightRing_{i}", (w, d, 0.3), (RING_C.x + sx * h, RING_C.y + sy * h, 0.2), M["Ring"])
        put(bpy.data.objects[f"REF_UH_FightRing_{i}"], "COL_Reference")
    for k in range(32):
        a = 2 * math.pi * k / 32
        box(f"REF_UH_SpawnClear_{k:02d}", (2, 2, 0.3), (SPAWN.x + 40 * math.cos(a), SPAWN.y + 40 * math.sin(a), 0.2), M["Ring"])
        put(bpy.data.objects[f"REF_UH_SpawnClear_{k:02d}"], "COL_Reference")
    for nm, at in (("REF_UH_PlayerVestibule", (48, -104, 2.5)), ("REF_UH_PlayerAtBowl", (2.6, 51, 2.5))):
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
    # at most three shadow casters (the shaft and two dais lights); candles and the jade crack cast none
    s = add("LGT_UH_ShaftDaylight", "SPOT", (SHAFT.x + 2, SHAFT.y + 4, SURFACE + 30), 1.6e6, (0.78, 0.84, 0.9),
            spot_size=math.radians(46), spot_blend=0.5, shadow_soft_size=5)
    s.rotation_euler = (math.radians(4), math.radians(4), 0)
    for x in (-18, 18):
        add(f"LGT_UH_DaisCandles_{x}", "POINT", (x, 60, 3), 9000, (1.0, 0.7, 0.43), shadow_soft_size=1)
    for k in range(12):  # pilgrim candles down the gallery turns and in the vestibule
        p = gallery_point(k / 11) + Vector((0, 0, 2.5))
        add(f"LGT_UH_Candle_{k:02d}", "POINT", p, 3500, (1.0, 0.7, 0.43), shadow_soft_size=1, use_shadow=False)
    add("LGT_UH_JadeCrack", "POINT", SEAL + Vector((-3, -3, 22)), 12000, (0.35, 0.8, 0.6), shadow_soft_size=2, use_shadow=False)
    add("LGT_UH_CoolFill", "AREA", (0, -20, CEIL * 0.85), 60000, (0.6, 0.7, 0.8), size=120, use_shadow=False)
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
        camera("CAM_UH_Reveal", (12, -62, 8), (0, 78, 12), 28),  # past the pool, the hall's length to him (~140 studs)
        camera("CAM_UH_Vestibule", (46, -108, 6), (0, 70, 14), 26),  # where the gallery lands
        camera("CAM_UH_Plan", (0, 0, 380), (0, 0.01, 0), 28, ortho=290),  # top-down layout with the ring guide
        camera("CAM_UH_Bowl", (4, 42, 5.5), (0, 80, 10), 24),  # the player at the bowl, pitched up at him
        camera("CAM_UH_Gallery", tuple(gallery_point(0.3) + Vector((-4, 0, 6))), (0, 60, 6), 22),  # from the stair
    ]
    for cam in shots:
        sc.camera = cam
        plan = cam.name == "CAM_UH_Plan"
        for n in ("SM_UH_CavernShell_Blockout", "SM_UH_Oculus_Blockout"):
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
