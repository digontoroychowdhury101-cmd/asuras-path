"""Render the title's distant mountains into its sky panorama.

    blender -b -P tools/blender/ui/title_ranges.py -- \
        --hdri work/title-sky/download/qwantani_sunset_puresky/qwantani_sunset_puresky_4k.hdr \
        --out work/title-sky/ranges/qwantani_ranges.hdr [--samples 128] [--detail 1.0] [--preview]

Four ranges of forested ridges stand in rings around a panoramic camera 60 m above a valley floor,
each farther ring taller, so their crests stack the way misty ranges do at dusk. The Poly Haven
photograph lights them and is the sky they stand under. Each surface fades into the colour of the
sky just above the horizon behind it, by distance and more in the low valleys, so mist pools
between the ridges and the crests stay clear.

Only the band of the panorama around the horizon is rendered. It is pasted into the photograph
(turned 90 degrees, as Blender's equirectangular camera sees it) and saved as a Radiance .hdr for
tools/hdri_to_roblox_sky.py. Convert the result with --yaw 143.5: the render turns the photograph
90 degrees, and 143.5 more brings its sun to azimuth 269.5, where Lighting's sun sets at the title's
ClockTime 17.55 and latitude 24 (read from Lighting:GetSunDirection in Studio).

Directions here are render azimuths: degrees from +Y toward +X, the panorama's centre column at 0.
Roblox azimuth (tools/hdri_to_roblox_sky.py) = render azimuth + 143.5. The title camera looks along
render azimuth 161.5 and the sun sets at 126, so the ranges dip there and the sun stays clear.
"""

import argparse
import json
import math
import sys

import bpy
import numpy as np
from mathutils import Vector, noise

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
parser = argparse.ArgumentParser()
parser.add_argument("--hdri", required=True)
parser.add_argument("--out", required=True, help="Radiance .hdr panorama, the photograph's size")
parser.add_argument("--samples", type=int, default=128)
parser.add_argument("--detail", type=float, default=1.0, help="Mesh density scale (previews: 0.3)")
parser.add_argument("--preview", action="store_true", help="Render at a quarter width for a look")
parser.add_argument("--report", default="", help="Write the scene state as JSON before rendering")
args = parser.parse_args(argv)

CAMERA_HEIGHT = 60.0
SUN_AZIMUTH = 126.0
# Rows of the 2048-row panorama to render: 22.5 degrees above the horizon to 11.25 below.
BAND_TOP, BAND_BOTTOM = 768, 1152

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
rng = np.random.default_rng(23)
COLLECTIONS = {}
for col_name in ("COL_TitleRanges", "COL_Geo", "COL_Camera"):
    COLLECTIONS[col_name] = bpy.data.collections.new(col_name)
scene.collection.children.link(COLLECTIONS["COL_TitleRanges"])
for col_name in ("COL_Geo", "COL_Camera"):
    COLLECTIONS["COL_TitleRanges"].children.link(COLLECTIONS[col_name])


def direction(azimuth_deg):
    a = math.radians(azimuth_deg)
    return math.sin(a), math.cos(a)


def angle_gap(a, b):
    return (a - b + 180.0) % 360.0 - 180.0


# Hero summits: render azimuth, distance (m), height (m), half-width (deg). The tallest stands
# behind the torii (render azimuth ~190 from the title camera), a second frames the left third.
HEROES = [
    (191.0, 21000.0, 5000.0, 6.5),
    (152.0, 15500.0, 2600.0, 6.0),
    (214.0, 11000.0, 2100.0, 4.0),
    (232.0, 19000.0, 3800.0, 7.0),
]

# Rings: inner and outer radius (m), crest height (m), noise scale (m), angular step (deg).
RANGES = [
    ("Foothills", 1300.0, 2600.0, 300.0, 700.0, 0.045),
    ("Near", 3200.0, 5200.0, 820.0, 1500.0, 0.05),
    ("Middle", 6800.0, 10500.0, 2000.0, 3000.0, 0.06),
    ("Far", 13500.0, 24000.0, 4200.0, 6000.0, 0.07),
]


def envelope(azimuth_deg, seed):
    """Swell and sink each range along the horizon, and lower all of them toward the setting sun
    so its disc stays above them."""
    gap = abs(angle_gap(azimuth_deg, SUN_AZIMUTH))
    toward_sun = 0.28 + 0.72 * min(1.0, max(0.0, (gap - 4.0) / 26.0)) ** 1.5
    a = math.radians(azimuth_deg)
    swell = noise.noise(Vector((math.cos(a) * 2.2 + seed, math.sin(a) * 2.2, seed * 0.37)))
    return toward_sun * max(0.25, 0.85 + 0.9 * swell)


def build_range(name, r0, r1, crest, scale, step):
    step = step / max(args.detail, 0.05)
    n_az = int(round(360.0 / step))
    n_r = max(12, int(round(56 * args.detail)))
    offset = Vector((rng.uniform(-9e3, 9e3), rng.uniform(-9e3, 9e3), rng.uniform(-9e3, 9e3)))
    seed = float(rng.uniform(0, 100))
    verts = np.empty((n_r, n_az, 3), dtype=np.float32)
    for j in range(n_r):
        t = j / (n_r - 1)
        r = r0 + (r1 - r0) * t
        profile = math.sin(math.pi * t) ** 0.65
        for i in range(n_az):
            az = i * 360.0 / n_az
            x, y = direction(az)
            x, y = x * r, y * r
            p = Vector((x / scale, y / scale, 0.0)) + offset
            ridged = noise.ridged_multi_fractal(p, 0.9, 2.1, 7, 1.0, 2.2, noise_basis="PERLIN_NEW")
            h = crest * profile * envelope(az, seed) * (0.18 + 0.42 * ridged)
            for hero_az, hero_r, hero_h, hero_w in HEROES:
                if r0 <= hero_r <= r1:
                    d_az = angle_gap(az, hero_az) / hero_w
                    d_r = (r - hero_r) / ((r1 - r0) * 0.45)
                    # A cone, not a bell: straight flanks that the ridged noise breaks into spurs.
                    falloff = math.exp(-math.sqrt(d_az * d_az + d_r * d_r) * 2.0)
                    h = max(h, hero_h * falloff * (0.5 + 0.5 * min(ridged, 1.4) / 1.4))
            verts[j, i] = (x, y, h)
    faces = []
    for j in range(n_r - 1):
        for i in range(n_az):
            a, b = j * n_az + i, j * n_az + (i + 1) % n_az
            faces.append((a, b, b + n_az, a + n_az))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([tuple(v) for v in verts.reshape(-1, 3)], [], faces)
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    mesh.update()
    obj = bpy.data.objects.new("SM_Range" + name, mesh)
    COLLECTIONS["COL_Geo"].objects.link(obj)
    print(f"{name}: {len(mesh.vertices)} verts, {len(mesh.polygons)} quads")
    return obj


def environment_node(nodes):
    env = nodes.new("ShaderNodeTexEnvironment")
    env.image = bpy.data.images.load(args.hdri, check_existing=True)
    return env


def haze_material(name, ground):
    """Surface shading faded into the sky colour above the horizon behind it."""
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nodes, links = nt.nodes, nt.links
    out = next(n for n in nodes if n.type == "OUTPUT_MATERIAL")
    bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
    geometry = nodes.new("ShaderNodeNewGeometry")
    position = nodes.new("ShaderNodeSeparateXYZ")
    links.new(geometry.outputs["Position"], position.inputs[0])
    normal = nodes.new("ShaderNodeSeparateXYZ")
    links.new(geometry.outputs["Normal"], normal.inputs[0])

    def math_node(op, a, b=None, clamp=False):
        node = nodes.new("ShaderNodeMath")
        node.operation = op
        node.use_clamp = clamp
        for index, value in enumerate((a, b)):
            if value is None:
                continue
            if isinstance(value, (int, float)):
                node.inputs[index].default_value = value
            else:
                links.new(value, node.inputs[index])
        return node.outputs[0]

    def mix_color(fac, a, b):
        node = nodes.new("ShaderNodeMix")
        node.data_type = "RGBA"
        for index, value in ((0, fac), (6, a), (7, b)):
            if isinstance(value, tuple):
                node.inputs[index].default_value = value
            elif isinstance(value, (int, float)):
                node.inputs[index].default_value = value
            else:
                links.new(value, node.inputs[index])
        return node.outputs[2]

    texcoord = nodes.new("ShaderNodeTexCoord")
    # Canopy: broad patches of autumn colour over dark evergreens, rock where slopes steepen.
    patches = nodes.new("ShaderNodeTexNoise")
    patches.inputs["Scale"].default_value = 0.0021
    patches.inputs["Detail"].default_value = 6
    links.new(texcoord.outputs["Object"], patches.inputs["Vector"])
    crowns = nodes.new("ShaderNodeTexNoise")
    crowns.inputs["Scale"].default_value = 0.09
    crowns.inputs["Detail"].default_value = 4
    links.new(texcoord.outputs["Object"], crowns.inputs["Vector"])
    if ground:
        canopy = mix_color(patches.outputs["Fac"], (0.035, 0.028, 0.016, 1), (0.075, 0.05, 0.022, 1))
    else:
        autumn = mix_color(math_node("POWER", patches.outputs["Fac"], 2.2), (0.11, 0.035, 0.016, 1), (0.16, 0.085, 0.025, 1))
        evergreen = (0.018, 0.026, 0.017, 1)
        canopy = mix_color(math_node("SUBTRACT", patches.outputs["Fac"], 0.08, clamp=True), evergreen, autumn)
        steep = math_node("MULTIPLY", math_node("SUBTRACT", 0.78, normal.outputs["Z"]), 4.0, clamp=True)
        canopy = mix_color(steep, canopy, (0.07, 0.062, 0.058, 1))
        # Thin snow on the far summits, where the dusk light turns it pink.
        snow = math_node("MULTIPLY", math_node("SUBTRACT", position.outputs["Z"], 3000.0), 0.003, clamp=True)
        snow = math_node("MULTIPLY", snow, math_node("SUBTRACT", normal.outputs["Z"], 0.45, clamp=True))
        snow = math_node("MULTIPLY", snow, 2.4, clamp=True)
        canopy = mix_color(snow, canopy, (0.62, 0.62, 0.66, 1))
    shade = mix_color(math_node("MULTIPLY", crowns.outputs["Fac"], 0.6), canopy, (0, 0, 0, 1))
    links.new(shade, bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.92
    bsdf.inputs["Specular IOR Level"].default_value = 0.0  # no grazing glints under the sun
    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.6
    bump.inputs["Distance"].default_value = 6.0
    links.new(crowns.outputs["Fac"], bump.inputs["Height"])
    links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])

    # Aerial perspective: optical depth grows with distance, thickest low in the valleys.
    camera = nodes.new("ShaderNodeCameraData")
    dist = camera.outputs["View Distance"]
    height = position.outputs["Z"]
    mean_height = math_node("MULTIPLY", math_node("ADD", height, CAMERA_HEIGHT), 0.5)
    thin = math_node("MULTIPLY", math_node("EXPONENT", math_node("MULTIPLY", mean_height, -1 / 2500.0)), 6.5e-5)
    pooled = math_node("MULTIPLY", math_node("EXPONENT", math_node("MULTIPLY", height, -1 / 110.0)), 2.6e-4)
    density = math_node("ADD", math_node("ADD", thin, pooled), 1.2e-5)
    transmit = math_node("EXPONENT", math_node("MULTIPLY", math_node("MULTIPLY", dist, density), -1.0))
    # Sky colour a little above the horizon, along the line of sight.
    view = nodes.new("ShaderNodeVectorMath")
    view.operation = "SCALE"
    view.inputs["Scale"].default_value = -1.0
    links.new(geometry.outputs["Incoming"], view.inputs[0])
    split = nodes.new("ShaderNodeSeparateXYZ")
    links.new(view.outputs[0], split.inputs[0])
    lifted = nodes.new("ShaderNodeCombineXYZ")
    links.new(split.outputs["X"], lifted.inputs["X"])
    links.new(split.outputs["Y"], lifted.inputs["Y"])
    lifted.inputs["Z"].default_value = 0.045
    env = environment_node(nodes)
    links.new(lifted.outputs[0], env.inputs["Vector"])
    glow = nodes.new("ShaderNodeEmission")
    glow.inputs["Strength"].default_value = 0.92
    links.new(env.outputs["Color"], glow.inputs["Color"])
    mix = nodes.new("ShaderNodeMixShader")
    links.new(math_node("SUBTRACT", 1.0, transmit, clamp=True), mix.inputs["Fac"])
    links.new(bsdf.outputs["BSDF"], mix.inputs[1])
    links.new(glow.outputs["Emission"], mix.inputs[2])
    links.new(mix.outputs["Shader"], out.inputs["Surface"])
    return mat


terrain = haze_material("MAT_TitleRanges", ground=False)
for spec in RANGES:
    build_range(*spec).data.materials.append(terrain)

bpy.ops.mesh.primitive_circle_add(vertices=256, radius=60000.0, fill_type="NGON", location=(0, 0, 0))
floor = bpy.context.active_object
floor.name = "SM_ValleyFloor"
for owner in list(floor.users_collection):
    owner.objects.unlink(floor)
COLLECTIONS["COL_Geo"].objects.link(floor)
floor.data.materials.append(haze_material("MAT_ValleyFloor", ground=True))

world = bpy.data.worlds.new("WorldTitle")
scene.world = world
world.use_nodes = True
background = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
world.node_tree.links.new(environment_node(world.node_tree.nodes).outputs["Color"], background.inputs["Color"])

cam_data = bpy.data.cameras.new("CAM_TitlePanorama")
cam_data.type = "PANO"
cam_data.panorama_type = "EQUIRECTANGULAR"
cam_data.clip_end = 100000.0
camera = bpy.data.objects.new("CAM_TitlePanorama", cam_data)
COLLECTIONS["COL_Camera"].objects.link(camera)
camera.location = (0, 0, CAMERA_HEIGHT)
camera.rotation_euler = (math.pi / 2, 0, 0)
scene.camera = camera

source = bpy.data.images.load(args.hdri, check_existing=True)
width, height = source.size
if height * 2 != width or height != 2048:
    raise SystemExit(f"expected a 4096x2048 panorama, got {width}x{height}")
render = scene.render
render.engine = "CYCLES"
scene.cycles.samples = args.samples
scene.cycles.use_denoising = True
scene.view_settings.view_transform = "Standard"
scale = 0.25 if args.preview else 1.0
render.resolution_x, render.resolution_y = int(width * scale), int(height * scale)
render.use_border, render.use_crop_to_border = True, True
render.border_min_x, render.border_max_x = 0.0, 1.0
render.border_min_y, render.border_max_y = 1 - BAND_BOTTOM / height, 1 - BAND_TOP / height
render.image_settings.file_format = "OPEN_EXR"
render.image_settings.color_depth = "32"
band_path = args.out + ".band.exr"
render.filepath = band_path


def scene_state():
    """Facts to check before trusting the picture: what exists, where, and where it should land."""
    objects = []
    for obj in scene.objects:
        entry = {"name": obj.name, "type": obj.type, "collections": [c.name for c in obj.users_collection]}
        if obj.type == "MESH":
            co = np.empty(len(obj.data.vertices) * 3, dtype=np.float32)
            obj.data.vertices.foreach_get("co", co)
            co = co.reshape(-1, 3)
            entry.update(verts=len(obj.data.vertices), faces=len(obj.data.polygons),
                         bounds_min=co.min(0).round(1).tolist(), bounds_max=co.max(0).round(1).tolist(),
                         materials=[m.name for m in obj.data.materials])
            if obj.name.startswith("SM_Range"):
                azimuth = (np.degrees(np.arctan2(co[:, 0], co[:, 1])) % 360.0)
                elevation = np.degrees(np.arctan2(co[:, 2] - CAMERA_HEIGHT, np.hypot(co[:, 0], co[:, 1])))
                bins = np.floor(azimuth / 10).astype(int)
                entry["crest_elevation_by_10deg"] = [round(float(elevation[bins == b].max()), 2) for b in range(36)]
        objects.append(entry)
    return {
        "objects": objects,
        "camera": {"location": list(camera.location), "rotation": list(camera.rotation_euler),
                   "type": cam_data.type, "panorama": cam_data.panorama_type, "clip_end": cam_data.clip_end},
        "world_image": args.hdri,
        "render": {"engine": render.engine, "samples": scene.cycles.samples,
                   "resolution": [render.resolution_x, render.resolution_y],
                   "border_y": [render.border_min_y, render.border_max_y]},
        "heroes": [{"azimuth": a, "distance": r, "height": h,
                    "expected_elevation": round(math.degrees(math.atan2(h - CAMERA_HEIGHT, r)), 2),
                    "expected_column_4096": round((a / 360.0 + 0.5) % 1.0 * 4096)} for a, r, h, _ in HEROES],
        "sun": {"azimuth": SUN_AZIMUTH, "expected_column_4096": round((SUN_AZIMUTH / 360.0 + 0.5) % 1.0 * 4096)},
    }


if args.report:
    with open(args.report, "w", encoding="utf-8") as handle:
        json.dump(scene_state(), handle, indent=1)
    print("state report", args.report)
bpy.ops.render.render(write_still=True)

band = bpy.data.images.load(band_path)
band_w, band_h = band.size
rows = np.empty(band_w * band_h * 4, dtype=np.float32)
band.pixels.foreach_get(rows)
rows = rows.reshape(band_h, band_w, 4)
sky = np.empty(width * height * 4, dtype=np.float32)
source.pixels.foreach_get(sky)
sky = np.roll(sky.reshape(height, width, 4), width // 4, axis=1)  # Blender's view: +90 degrees
if args.preview:
    sky = sky.reshape(height // 4, 4, width // 4, 4, 4).mean(axis=(1, 3))
    width, height = width // 4, height // 4
lo = height - round(BAND_BOTTOM * height / 2048)  # Blender rows run bottom-up
if band_h != round((BAND_BOTTOM - BAND_TOP) * height / 2048) or band_w != width:
    raise SystemExit(f"band is {band_w}x{band_h}, expected {width}x{round((BAND_BOTTOM - BAND_TOP) * height / 2048)}")
sky[lo:lo + band_h, :, :3] = rows[:, :, :3]
sky[:, :, 3] = 1.0
result = bpy.data.images.new("TitlePanorama", width, height, float_buffer=True, alpha=False)
result.pixels.foreach_set(sky.ravel())
result.filepath_raw = args.out
result.file_format = "HDR"
result.save()
print("wrote", args.out, f"{width}x{height}")
