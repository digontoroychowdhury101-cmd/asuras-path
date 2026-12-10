"""Map greybox audit (9 Dec 2026): grey blocks at true size from the authored world, rendered for a silhouette and sizing check.

    blender -b --factory-startup -P tools/blender/map_greybox.py -- work/map-audit/world.json OUTDIR [aqueduct]

With "aqueduct" it renders the foothills aqueduct set instead (AQUEDUCT_GREYBOX_SPEC_2026-12-10.md section 6): a top-down of the
system with roads, elevations from the west and the south with the Summit Temple's silhouette copied in for scale, and 13 stills.

Input: the JSON from tools/map_audit_dump.luau. 1 Blender unit = 1 stud; Roblox (x, y, z) -> Blender (x, -z, y), so north (-Z)
is +Y and up in the top-down view. Nothing is saved or exported except the PNG renders and greybox_report.json in OUTDIR.
Collections: COL_Terrain (25-stud height grid), COL_Landmarks (Overworld silhouette boxes, kit landmarks at their manifest
extents, Vesperhold's tier massing), COL_Arenas (fight floors), COL_Props (every dressing placement as a box at its size),
COL_Markers (altar discs, POI pins, a 5-stud player in front of each gameplay camera).
"""
import json
import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
SRC, OUT = Path(argv[0]).resolve(), Path(argv[1]).resolve()
AQ = len(argv) > 2 and argv[2] == "aqueduct"  # absolute: Blender saves a relative render path under the drive root
OUT.mkdir(parents=True, exist_ok=True)
W = json.loads(SRC.read_text(encoding="utf-8"))
F, G, HG = W["Frame"], W["Grid"], W["Heights"]


def ground(x, z):
    fi = (z - F["MinZ"]) / G
    fj = (x - F["MinX"]) / G
    i0 = min(max(int(fi), 0), len(HG) - 2)
    j0 = min(max(int(fj), 0), len(HG[0]) - 2)
    ti, tj = min(max(fi - i0, 0), 1), min(max(fj - j0, 0), 1)
    a = HG[i0][j0] * (1 - tj) + HG[i0][j0 + 1] * tj
    b = HG[i0 + 1][j0] * (1 - tj) + HG[i0 + 1][j0 + 1] * tj
    return a * (1 - ti) + b * ti


def bl(x, y, z):
    return Vector((x, -z, y))


bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
cols = {}
for name in ("COL_Terrain", "COL_Landmarks", "COL_Arenas", "COL_Props", "COL_Markers"):
    c = bpy.data.collections.new(name)
    scene.collection.children.link(c)
    cols[name] = c

counts = {k: 0 for k in cols}


def box(name, col, x, z, y0, y1, sx, sz, yaw=0.0, color=(0.6, 0.6, 0.6, 1)):
    """A box in Roblox terms: centre x, z; bottom y0, top y1; size sx (X) by sz (Z); yaw in degrees about up."""
    h = max(y1 - y0, 0.5)
    hx, hz = sx / 2, sz / 2
    corners = [(-hx, -hz), (hx, -hz), (hx, hz), (-hx, hz)]
    r = math.radians(yaw)
    cr, sr = math.cos(r), math.sin(r)
    verts = []
    for yy in (y0, y0 + h):
        for (u, v) in corners:
            wx, wz = x + u * cr + v * sr, z - u * sr + v * cr  # Roblox yaw turns +X toward -Z
            verts.append(bl(wx, yy, wz))
    faces = [(0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], faces)
    ob = bpy.data.objects.new(name, me)
    ob.color = color
    cols[col].objects.link(ob)
    counts[col] += 1
    return ob


# ---- terrain ----
verts, faces = [], []
ni, nj = len(HG), len(HG[0])
for i in range(ni):
    for j in range(nj):
        verts.append((F["MinX"] + j * G, -(F["MinZ"] + i * G), HG[i][j]))
for i in range(ni - 1):
    for j in range(nj - 1):
        a = i * nj + j
        faces.append((a, a + 1, a + nj + 1, a + nj))
me = bpy.data.meshes.new("SM_Terrain")
me.from_pydata(verts, [], faces)
for p in me.polygons:
    p.use_smooth = True
terrain = bpy.data.objects.new("SM_Terrain", me)
terrain.color = (0.72, 0.72, 0.70, 1)
cols["COL_Terrain"].objects.link(terrain)
counts["COL_Terrain"] += 1
box("SM_Water", "COL_Terrain", (F["MinX"] + F["MaxX"]) / 2, (F["MinZ"] + F["MaxZ"]) / 2, F["WaterY"] - 1, F["WaterY"],
    F["MaxX"] - F["MinX"], F["MaxZ"] - F["MinZ"], 0, (0.35, 0.45, 0.55, 1))

LANDMARK = (0.85, 0.55, 0.25, 1)
# ---- Overworld landmarks: silhouette boxes (dy = box centre above base, base = terrain - 3) ----
for lid, l in W["Landmarks"].items():
    p = l["Position"]
    base = ground(p["X"], p["Z"]) - 3
    for k, b in enumerate(l.get("Silhouette") or []):
        dx, dy, dz, sx, sy, sz = b
        box(f"SM_LM_{lid}_{k}", "COL_Landmarks", p["X"] + dx, p["Z"] + dz, base + dy - sy / 2, base + dy + sy / 2, sx, sz, 0, LANDMARK)

# ---- kit landmarks at their manifest extents (Blender XYZ, Z up: footprint X by Y, vertical min..max from the origin) ----
KIT = {"Bellwood": (126.5, 142.3, -39.2, 50.5), "AmberfallMonastery": (336.8, 220.7, -304.2, 144.4),
       "SaltPalace": (292.4, 127.2, -26.0, 207.6)}
for lid, l in W["KitLandmarks"].items():
    o = l["Origin"]
    if lid in KIT:
        sx, sz, lo, hi = KIT[lid]
        box(f"SM_KIT_{lid}", "COL_Landmarks", o["X"], o["Z"], o["Y"] + lo, o["Y"] + hi, sx, sz, l.get("Yaw", 0), LANDMARK)
    elif lid == "AmberfallBridge":
        box("SM_KIT_AmberfallBridge_Deck", "COL_Landmarks", o["X"], o["Z"], o["Y"] - 6, o["Y"], 584.8, 26, l.get("Yaw", 0), LANDMARK)
        for s in (-1, 1):
            box(f"SM_KIT_AmberfallBridge_Pier{s}", "COL_Landmarks", o["X"] + s * 150, o["Z"], o["Y"] - 300, o["Y"] + 42, 50, 50, 0, LANDMARK)

# ---- Vesperhold tier massing (VesperholdLayout.Tiers; gate at the origin facing west, local -Z runs east) ----
v = W["Vesperhold"]
gx, gy, gz = v["X"], v["Y"], v["Z"]
for name, z0, z1, half, top, bottom in (("T0", 12, 110, 340, 0, -150), ("T1", 30, 110, 330, 190, 0), ("T2", 110, 180, 260, 260, 190),
                                        ("T3", 180, 330, 200, 330, 260)):
    box(f"SM_Vesperhold_{name}", "COL_Landmarks", gx + (z0 + z1) / 2, gz, gy + bottom, gy + top, z1 - z0, 2 * half, 0, LANDMARK)
box("SM_Vesperhold_Viaduct", "COL_Landmarks", gx - 80, gz, gy - 120, gy, 153, 19.5, 0, LANDMARK)

# ---- arenas: the fight floor (slab top 2 under the box centre, as the Baize court) ----
for aid, a in W["Arenas"].items():
    c, s = a["Arena"]["Center"], a["Arena"]["Size"]
    box(f"SM_Arena_{aid}", "COL_Arenas", c["X"], c["Z"], c["Y"] - 6, c["Y"] - 2, s["X"], s["Z"], 0, (0.55, 0.35, 0.65, 1))

# ---- props ----
PROP = {"Scatter": (0.32, 0.45, 0.30, 1), "Hero": (0.55, 0.52, 0.48, 1), "Set": (0.62, 0.48, 0.40, 1), "Interior": (0.50, 0.42, 0.36, 1)}
for k, p in enumerate(W["Props"]):
    if not p.get("SX"):
        continue
    col = (0.95, 0.75, 0.30, 1) if p["Landmark"] else PROP.get(p["Kind"], (0.5, 0.5, 0.5, 1))
    if p["Kind"] == "Greybox":  # the map greybox fixes, in cyan so before and after read apart
        col = (0.25, 0.80, 0.95, 1)
    y0 = p["Y"] if p.get("Y") is not None else ground(p["X"], p["Z"])
    box(f"SM_Prop_{k}_{p['Piece']}", "COL_Props", p["X"], p["Z"], y0, y0 + p["SY"], p["SX"], p["SZ"], p.get("Yaw", 0), col)

# ---- markers ----
for aid, a in W["Altars"].items():
    pl = a["Placement"]
    box(f"SM_Altar_{aid}", "COL_Markers", pl["X"], pl["Z"], pl["Y"] - 1, pl["Y"] + 3, 18, 18, 0, (0.2, 0.8, 1.0, 1))
for poi in W["POIs"]:
    p = poi["Position"]
    if poi["Level"] == "Surface":
        y = ground(p["X"], p["Z"])
        box(f"SM_POI_{poi['Id']}", "COL_Markers", p["X"], p["Z"], y, y + 30, 4, 4, 0, (1.0, 0.85, 0.1, 1))

# ---- render setup ----
scene.render.engine = "BLENDER_WORKBENCH"
sh = scene.display.shading
sh.light = "STUDIO"
sh.color_type = "OBJECT"
sh.show_shadows = True
sh.shadow_intensity = 0.45
sh.show_cavity = False
scene.display.light_direction = (0.45, -0.35, 0.82)
scene.world = bpy.data.worlds.new("World")
scene.world.color = (0.62, 0.70, 0.80)
sh.background_type = "WORLD"
scene.view_settings.view_transform = "Standard"


def render(name, cam_loc, look_at, ortho=None, res=(1600, 900), clip=(0.5, 30000)):
    cam_data = bpy.data.cameras.new("CAM_" + name)
    cam_data.clip_start, cam_data.clip_end = clip
    if ortho:
        cam_data.type = "ORTHO"
        cam_data.ortho_scale = ortho
    else:
        cam_data.sensor_fit = "VERTICAL"
        cam_data.angle_y = math.radians(70)  # Roblox default vertical field of view
    cam = bpy.data.objects.new("CAM_" + name, cam_data)
    scene.collection.objects.link(cam)
    d = Vector(look_at) - Vector(cam_loc)
    cam.location = cam_loc
    cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam
    scene.render.resolution_x, scene.render.resolution_y = res
    scene.render.filepath = str(OUT / f"{name}.png")
    bpy.ops.render.render(write_still=True)
    return cam


cx, cz = (F["MinX"] + F["MaxX"]) / 2, (F["MinZ"] + F["MaxZ"]) / 2
if not AQ:
    render("greybox_topdown", (cx, -cz, 6000), (cx, -cz, 0), ortho=F["MaxX"] - F["MinX"], res=(2400, 2400))

# Third-person gameplay vantages: player stands at P facing T; the camera is 14 studs behind and Up (default 4) above the head
# (Roblox default follow), aimed Dy (default 40) above the ground at T.
VANTAGES = [
    ("vantage1_glade_to_bellterrace", (-2210, -1440), (-3000, -2000)),
    ("vantage2_bambooshrine_to_frostmere", (-2600, -3660), (-2010, -4720)),
    ("vantage3_overlook_across_ravine", (-5600, -3150), (-6400, -3400)),
    ("vantage4_snowrefuge_to_vesperhold", (-3400, -6440), (-2700, -6400)),
    ("vantage5_mountainrefuge_to_summit", (-7750, -6540), (-7200, -8100)),
    # the map greybox fixes (MapGreybox), each seen from the road a quarter of the way along the leg it serves
    ("vantage6_refugeroad_to_pilgrimshelter", (-3917, -6612), (-4478, -6392)),
    ("vantage7_kilnroad_to_tollfort", (-8398, -3647), (-8474, -4011)),
    ("vantage8_gladeroad_to_ravinemill", (-2211, -1812), (-2690, -2050)),
    ("vantage9_stormtrail_to_wreckedcamp", (-6577, -6724), (-6490, -7175)),
]
if AQ:
    # roads as dark strips (16 wide), so the top-down and the stills show where the line crosses them
    for k, r in enumerate(W["Roads"]):
        pts = r["Points"]
        for a, b in zip(pts, pts[1:]):
            mx, mz = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
            y = ground(mx, mz)
            box(f"SM_Road_{k}", "COL_Markers", mx, mz, y - 2, y + 0.6, math.hypot(b[0] - a[0], b[1] - a[1]) + 8, 16,
                -math.degrees(math.atan2(b[1] - a[1], b[0] - a[0])), (0.30, 0.27, 0.24, 1))
    # the Summit Temple's silhouette copied into each elevation's band (beside the Castellum; south of the Rim branch) for scale
    st = W["Landmarks"]["SummitTemple"]
    for n, (rx, rz) in enumerate(((-8400, -2650), (-7350, -4850))):
        base = ground(rx, rz) - 3
        for k, b in enumerate(st.get("Silhouette") or []):
            dx, dy, dz, sx, sy, sz = b
            box(f"SM_Ref_SummitTemple_{n}_{k}", "COL_Landmarks", rx + dx, rz + dz, base + dy - sy / 2, base + dy + sy / 2, sx, sz, 0, LANDMARK)
    ax, az = -7700, -4600  # the system's centre; it spans X -8700..-6700, Z -6700..-2500
    render("aqueduct_topdown", (ax, -az, 6000), (ax, -az, 0), ortho=4400, res=(2400, 2400))
    # elevations: orthographic slices of a band round the line (near and far clip), so nearer and farther terrain is cut away
    render("aqueduct_elevation_from_west", (-9150, -az, 450), (0, -az, 450), ortho=4600, res=(3200, 1100), clip=(450, 1200))  # X -8700..-7950
    render("aqueduct_elevation_from_south", (ax, 3850, 450), (ax, 20000, 450), ortho=2900, res=(3200, 1100), clip=(450, 1100))  # Z -4300..-4950
    VANTAGES = [  # spec section 6, rows 1 to 13; stands moved off node landmarks and pins (work/map-audit/aq/clear_stands.py)
        ("aq01_passfoot_junction", (-8327, -4671), (-8150, -4560)),
        ("aq02_rimroad_arch_clearance", (-8190, -4725), (-8110, -4722), 50),
        ("aq03_deserter_post_to_arch", (-8263, -4824), (-8110, -4722), 60),
        ("aq04_tollgate_and_fall", (-8420, -3803), (-8360, -4033), 60),
        ("aq05_kilnworks_skyline", (-8509, -3356), (-8280, -3600)),
        ("aq06_kilnroad_to_brokenspan", (-8389, -3593), (-8240, -3578), 30),
        ("aq07_cistern_to_castellum", (-8100, -2300), (-8060, -2717), 50),
        ("aq08_caravan_to_ravine_arcade", (-7700, -2980), (-8135, -2994), 70),
        ("aq09_northrim_to_rimtower", (-6663, -4165), (-6790, -4380), 40),
        ("aq10_canyon_to_leat", (-9001, -3980), (-8640, -3990), 40),
        ("aq11_rocksteps_to_stair", (-8107, -5583), (-7990, -5400), 40),
        ("aq12_mountainrefuge_to_stair", (-7750, -6500), (-7560, -6460), 40, 14),
        ("aq13_gallery_to_intake", (-8240, -6395), (-8340, -5915), 50),
    ]
report = {}
for name, (px, pz), (tx, tz), *opt in VANTAGES:
    dy, up = (opt + [40, 4][len(opt):])[:2]
    py = ground(px, pz)
    dx, dz = tx - px, tz - pz
    L = math.hypot(dx, dz)
    ux, uz = dx / L, dz / L
    box("SM_Player_" + name, "COL_Markers", px, pz, py, py + 5, 2, 1, -math.degrees(math.atan2(uz, ux)), (0.9, 0.1, 0.1, 1))
    eye = bl(px - ux * 14, py + 5 + up, pz - uz * 14)
    ty = ground(tx, tz) + dy
    render(name, tuple(eye), tuple(bl(tx, ty, tz)))
    report[name] = {"Player": [px, round(py, 1), pz], "Target": [tx, round(ty, 1), tz], "DistanceToTarget": round(L)}

report["Objects"] = counts
(OUT / "greybox_report.json").write_text(json.dumps(report, indent=1), encoding="utf-8")
print("GREYBOX_DONE", json.dumps(counts))
