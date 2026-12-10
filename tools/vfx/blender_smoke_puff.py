"""Simulated smoke effects for Roblox flipbooks: a puff, a ground dust ring, an ember burst.

Headless Blender (5.x) script. Bakes a Mantaflow gas sim, then renders each chosen
frame twice with an orthographic camera: once on pure black and once on pure white.
tools/vfx/make_flipbook.py turns the two passes into a straight-alpha 4x4 sheet, packed
soft (creator, 9 Dec: VFX never cartoonish, so no --toon).

The world colour only reaches the camera. Light that falls on the smoke comes from a
soft constant grey and a key sun from the upper left, so both passes light the smoke
the same way: a lit side, a darker core and soft edges.

    blender -b --factory-startup -P tools/vfx/blender_smoke_puff.py -- --effect puff --out work/vfx-flipbook/smoke_puff4 --res 104 --noise 2 --px 512

--preview bakes low and renders few samples, to check the motion first.
Effects:
  puff         pops from three inflating lumps, rises, billows, then thins away
               (the emitter stops at frame 5 and linear dissolve takes the density down).
  dust_ring    a ring on a closed floor under a low lid expands outward; the dust rolls
               out and up along the ground, never into a ball. Camera looks down a little.
  ember_burst  a fuel burst that burns for a few frames (Ember palette emission on the
               flame grid), then dark smoke takes over and thins.
"""
import argparse
import math
import os
import sys

import bpy
from mathutils import Vector

# Sim frames to keep, per effect. The first is the warm-up frame (dropped with --start 1).
# The spacing is front-loaded: the pop is quick, the rest is slow.
FRAMES = {
    "puff": [1, 2, 3, 4, 6, 8, 10, 12, 15, 18, 21, 25, 29, 33, 38, 43, 48],
    "dust_ring": [1, 2, 3, 4, 5, 7, 9, 11, 13, 16, 19, 22, 26, 30, 34, 39, 44],
    # Starts at sim frame 3: in frames 1 and 2 the flame is barely lit (9 Dec, grey pebbles).
    "ember_burst": [3, 4, 5, 6, 7, 8, 10, 12, 14, 17, 20, 24, 28, 32, 37, 42, 47],
}


def parse():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--effect", choices=sorted(FRAMES), default="puff")
    p.add_argument("--out", required=True)
    p.add_argument("--res", type=int, default=104, help="domain resolution_max")
    p.add_argument("--noise", type=int, default=2, help="noise upres factor, 0 for none")
    p.add_argument("--px", type=int, default=512, help="render size, square")
    p.add_argument("--samples", type=int, default=96)
    p.add_argument("--preview", action="store_true")
    p.add_argument("--seed", type=int, default=7)
    p.add_argument("--ortho", type=float, default=None, help="override the camera's ortho scale")
    p.add_argument("--dissolve", type=float, default=None,
                   help="override the effect's linear dissolve speed (0 turns dissolve off)")
    p.add_argument("--skip-bake", action="store_true",
                   help="not supported: a rebuilt scene does not load an earlier bake's cache "
                        "(9 Dec: it rendered empty frames). Re-bake instead.")
    return p.parse_args(argv)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_collection(name):
    col = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(col)
    return col


def link_only(obj, col):
    for c in list(obj.users_collection):
        c.objects.unlink(obj)
    col.objects.link(obj)


def make_domain(args, col, size, center, closed=()):
    """Gas domain box. Borders are open except those named in `closed`."""
    bpy.ops.mesh.primitive_cube_add(size=1, location=center)
    dom = bpy.context.active_object
    dom.name = "FX_Domain_" + NAMES[args.effect]
    dom.scale = size
    bpy.ops.object.transform_apply(scale=True)
    link_only(dom, col)
    mod = dom.modifiers.new("Fluid", "FLUID")
    mod.fluid_type = "DOMAIN"
    ds = mod.domain_settings
    ds.domain_type = "GAS"
    ds.resolution_max = args.res
    for side in ("front", "back", "right", "left", "top", "bottom"):
        setattr(ds, "use_collision_border_" + side, side in closed)
    ds.use_noise = args.noise > 0
    if args.noise > 0:
        ds.noise_scale = args.noise
        ds.noise_strength = 1.6
        ds.noise_pos_scale = 2.2
        ds.noise_time_anim = 0.25
    ds.cache_directory = os.path.join(os.path.abspath(args.out), "cache")
    ds.cache_type = "ALL"
    ds.cache_frame_start = 1
    ds.cache_frame_end = FRAMES[args.effect][-1]
    return dom, ds


def make_flow(obj, col, kind="SMOKE"):
    link_only(obj, col)
    obj.hide_render = True
    fm = obj.modifiers.new("Fluid", "FLUID")
    fm.fluid_type = "FLOW"
    fs = fm.flow_settings
    fs.flow_type = kind
    fs.flow_behavior = "INFLOW"
    fs.flow_source = "MESH"
    fs.surface_distance = 0.3
    fs.subframes = 3
    fs.use_initial_velocity = True
    fs.smoke_color = (1, 1, 1)
    return fs


def key_flow(fs, obj, keys, fuel=False):
    """keys: (frame, density, temperature, scale). Density 0 switches the emitter off."""
    for frame, dens, temp, sc in keys:
        fs.density, fs.temperature = dens, temp
        fs.keyframe_insert("density", frame=frame)
        fs.keyframe_insert("temperature", frame=frame)
        if fuel:
            fs.fuel_amount = 0.7 if dens > 0 else 0.0
            fs.keyframe_insert("fuel_amount", frame=frame)
        obj.scale = sc if isinstance(sc, tuple) else (sc, sc, sc)
        obj.keyframe_insert("scale", frame=frame)


def joined_lumps(lumps):
    parts = []
    for loc, r in lumps:
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=r, location=loc)
        parts.append(bpy.context.active_object)
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    return bpy.context.active_object


def turbulence(args, col, loc, strength, size):
    bpy.ops.object.effector_add(type="TURBULENCE", location=loc)
    turb = bpy.context.active_object
    turb.name = "FX_Field_Turb"
    link_only(turb, col)
    turb.field.strength = strength
    turb.field.size = size
    turb.field.flow = 0.0
    turb.field.seed = args.seed


def build_puff(args, col):
    # Wide open domain so no smoke reaches a wall (walls cut straight edges).
    dom, ds = make_domain(args, col, (5.6, 5.6, 5.6), (0, 0, 2.6))
    ds.alpha = 0.4          # density buoyancy
    ds.beta = 6.0           # heat buoyancy: the puff rises
    ds.vorticity = 1.4      # keeps the billows curling late instead of blurring
    # Linear dissolve: the density falls steadily once the emitter stops, so the coverage
    # drops through the last frames.
    ds.use_dissolve_smoke = True
    ds.use_dissolve_smoke_log = False
    ds.dissolve_speed = 1500
    emit = joined_lumps([((0, 0, 0.95), 0.34), ((0.22, 0.08, 1.10), 0.24), ((-0.2, -0.06, 1.06), 0.22)])
    emit.name = "FX_Emit_SmokePuff"
    fs = make_flow(emit, col)
    fs.velocity_normal = 3.0
    fs.velocity_coord = (0.0, 0.0, 2.0)
    fs.velocity_factor = 1.0
    # The pop: a gas sim removes any purely outward push (it is incompressible), so the
    # emitter itself inflates over frames 1 to 4, then switches off at frame 5.
    key_flow(fs, emit, ((1, 1.0, 2.5, 0.35), (2, 1.0, 2.5, 0.75), (3, 1.0, 2.5, 1.15),
                        (4, 1.0, 2.5, 1.5), (5, 0.0, 0.0, 0.001)))
    turbulence(args, col, (0, 0, 2.6), 2.0, 0.35)
    return dom


def build_dust_ring(args, col):
    # Flat domain: closed floor and a low lid, open sides. The dust can only roll outward.
    # 11 wide, and the camera (ortho 10.6) sees +-5.3: the dust stops short of both, so
    # neither the frame nor an open wall cuts its ends straight (8 Dec: ortho 8.5 and 9.6 did).
    dom, ds = make_domain(args, col, (11.0, 11.0, 2.8), (0, 0, 1.4), closed=("top", "bottom"))
    ds.alpha = 0.1
    ds.beta = 0.8           # a little lift; at 3.0 the dust hit the lid and spread out along it (9 Dec)
    ds.vorticity = 1.4         # 2.0 spread the late dust past the frame (9 Dec)
    ds.use_dissolve_smoke = True
    ds.use_dissolve_smoke_log = False
    ds.dissolve_speed = 1500
    # Ten lumps start on a ring (radius 0.7, so the centre stays clear and reads as a ring),
    # fly a short way outward along the floor and swell as they go. Each leaves its own
    # billow, so the ring breaks into clumps instead of an even bank. Reach 1.6 to 2.0, a gentler
    # push and less vorticity keep the late dust inside the frame (9 Dec: 2.4 to 3.1 reached the edges).
    import random
    rnd = random.Random(args.seed)
    n = 10
    for k in range(n):
        ang = 2 * math.pi * (k + rnd.uniform(-0.3, 0.3)) / n
        r = rnd.uniform(0.16, 0.30)
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=r, location=(0, 0, 0))
        lump = bpy.context.active_object
        lump.name = "FX_Emit_DustRing_%02d" % k
        fs = make_flow(lump, col)
        fs.velocity_normal = 1.0
        fs.velocity_coord = (0.0, 0.0, 1.2)
        fs.velocity_factor = 0.5        # the lump's own outward motion pushes the dust out
        reach = rnd.uniform(1.6, 2.0)
        for frame, t in ((1, 0.0), (2, 0.35), (3, 0.6), (4, 0.78), (5, 0.9), (6, 1.0)):
            d = 0.7 + t * reach
            lump.location = (d * math.cos(ang), d * math.sin(ang), r * 0.9)
            lump.keyframe_insert("location", frame=frame)
        key_flow(fs, lump, ((1, 1.0, 0.6, 1.0), (3, 1.0, 0.5, 1.5), (5, 0.8, 0.3, 1.9),
                            (6, 0.0, 0.0, 0.001)))
    turbulence(args, col, (0, 0, 0.8), 2.5, 0.35)   # breaks the ring into separate billows
    return dom


def build_ember_burst(args, col):
    dom, ds = make_domain(args, col, (5.6, 5.6, 5.6), (0, 0, 2.6))
    ds.alpha = 0.3
    ds.beta = 5.0
    ds.vorticity = 1.2
    ds.burning_rate = 0.9           # burns over about five frames, so the glow holds inside the smoke (1.4 died by cell 2, 9 Dec)
    ds.flame_smoke = 2.5            # and leaves plenty of smoke behind
    ds.flame_vorticity = 0.6
    ds.flame_ignition = 1.2
    ds.flame_max_temp = 3.0
    ds.flame_smoke_color = (0.42, 0.36, 0.32)
    ds.use_dissolve_smoke = True
    ds.use_dissolve_smoke_log = False
    ds.dissolve_speed = 1500
    emit = joined_lumps([((0, 0, 1.0), 0.3), ((0.2, 0.05, 1.12), 0.2), ((-0.18, -0.05, 1.08), 0.2)])
    emit.name = "FX_Emit_EmberBurst"
    fs = make_flow(emit, col, "BOTH")
    fs.smoke_color = (0.42, 0.36, 0.32)
    fs.velocity_normal = 3.5
    fs.velocity_coord = (0.0, 0.0, 1.5)
    fs.velocity_factor = 1.0
    key_flow(fs, emit, ((1, 0.6, 3.0, 0.35), (2, 0.6, 3.0, 0.8), (3, 0.6, 3.0, 1.25),
                        (4, 0.0, 0.0, 0.001)), fuel=True)
    turbulence(args, col, (0, 0, 2.4), 2.0, 0.35)
    return dom


NAMES = {"puff": "SmokePuff", "dust_ring": "DustRing", "ember_burst": "EmberBurst"}
BUILDERS = {"puff": build_puff, "dust_ring": build_dust_ring, "ember_burst": build_ember_burst}


def build(args):
    scene = bpy.context.scene
    scene.frame_start, scene.frame_end = 1, FRAMES[args.effect][-1]
    scene.render.fps = 24
    col_fx = make_collection("COL_FX_" + NAMES[args.effect])
    dom = BUILDERS[args.effect](args, col_fx)
    if getattr(args, "dissolve", None) is not None:
        ds = dom.modifiers["Fluid"].domain_settings
        ds.use_dissolve_smoke = args.dissolve > 0
        if args.dissolve > 0:
            ds.dissolve_speed = int(args.dissolve)
    return dom


# Ember palette (VFX_STANDARD), linear: hot #FFF3DC in the core, glow #FFB066, ember #D18A56,
# then soot #3A2A22 where the flame dies, so the fire falls off smoothly into the smoke.
EMBER_RAMP = ((0.0, (0.0, 0.0, 0.0)), (0.06, (0.042, 0.023, 0.016)), (0.18, (0.638, 0.254, 0.093)),
              (0.40, (1.0, 0.434, 0.133)), (0.70, (1.0, 0.896, 0.716)))


def shade(dom, effect):
    mat = bpy.data.materials.new("MAT_" + NAMES[effect])
    mat.use_nodes = True
    nt = mat.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    vol = nt.nodes.new("ShaderNodeVolumePrincipled")
    attr = nt.nodes.new("ShaderNodeAttribute")
    attr.attribute_name = "density"
    mul = nt.nodes.new("ShaderNodeMath")
    mul.operation = "MULTIPLY"
    # Soft look (9 Dec, no cartoon): dense enough for a darker core and a lit side, thin
    # enough that the edges stay soft and show light through them.
    mul.inputs[1].default_value = 20.0
    nt.links.new(attr.outputs["Fac"], mul.inputs[0])
    nt.links.new(mul.outputs[0], vol.inputs["Density"])
    vol.inputs["Anisotropy"].default_value = 0.2
    vol.inputs["Blackbody Intensity"].default_value = 0.0
    if effect == "ember_burst":
        col = nt.nodes.new("ShaderNodeAttribute")
        col.attribute_name = "color"
        # Lift the baked smoke colour to a mid grey-brown albedo (about #6B5E57 once lit); at
        # 1.0 the run 4 smoke read as near-black rock.
        lift = nt.nodes.new("ShaderNodeVectorMath")
        lift.operation = "SCALE"
        lift.inputs["Scale"].default_value = 1.3
        nt.links.new(col.outputs["Vector"], lift.inputs[0])
        nt.links.new(lift.outputs["Vector"], vol.inputs["Color"])
        flame = nt.nodes.new("ShaderNodeAttribute")
        flame.attribute_name = "flame"
        ramp = nt.nodes.new("ShaderNodeValToRGB")
        els = ramp.color_ramp.elements
        (p0, c0), (p1, c1) = EMBER_RAMP[0], EMBER_RAMP[-1]
        els[0].position, els[0].color = p0, (*c0, 1)
        els[1].position, els[1].color = p1, (*c1, 1)
        for pos, rgb in EMBER_RAMP[1:-1]:
            els.new(pos).color = (*rgb, 1)
        nt.links.new(flame.outputs["Fac"], ramp.inputs["Fac"])
        nt.links.new(ramp.outputs["Color"], vol.inputs["Emission Color"])
        emi = nt.nodes.new("ShaderNodeMath")
        emi.operation = "MULTIPLY"
        emi.inputs[1].default_value = 40.0   # 9 read as dull brown at full resolution
        nt.links.new(flame.outputs["Fac"], emi.inputs[0])
        nt.links.new(emi.outputs[0], vol.inputs["Emission Strength"])
    else:
        vol.inputs["Color"].default_value = (1, 1, 1, 1)
    nt.links.new(vol.outputs["Volume"], out.inputs["Volume"])
    dom.data.materials.clear()
    dom.data.materials.append(mat)


def world(color):
    """Camera sees `color`; everything else is lit by a constant grey."""
    w = bpy.data.worlds.get("WLD_Matte") or bpy.data.worlds.new("WLD_Matte")
    bpy.context.scene.world = w
    w.use_nodes = True
    nt = w.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputWorld")
    lp = nt.nodes.new("ShaderNodeLightPath")
    amb = nt.nodes.new("ShaderNodeBackground")
    amb.inputs["Color"].default_value = (1, 1, 1, 1)
    amb.inputs["Strength"].default_value = 0.4    # soft fill: shadowed sides stay readable
    cam = nt.nodes.new("ShaderNodeBackground")
    cam.inputs["Color"].default_value = (*color, 1)
    cam.inputs["Strength"].default_value = 1.0
    mix = nt.nodes.new("ShaderNodeMixShader")
    nt.links.new(lp.outputs["Is Camera Ray"], mix.inputs["Fac"])
    nt.links.new(amb.outputs["Background"], mix.inputs[1])
    nt.links.new(cam.outputs["Background"], mix.inputs[2])
    nt.links.new(mix.outputs["Shader"], out.inputs["Surface"])


def stage(args):
    scene = bpy.context.scene
    bpy.ops.object.light_add(type="SUN", location=(-3, -4, 6))
    sun = bpy.context.active_object
    sun.name = "LGT_Key"
    sun.data.energy = 7.0
    sun.data.angle = math.radians(6)
    # Key from the upper left and a little in front.
    travel = Vector((0.55, 0.45, -0.70)).normalized()
    sun.rotation_euler = travel.to_track_quat("-Z", "Y").to_euler()

    if args.effect == "dust_ring":
        # Looking down about 22 degrees, so the ring reads as a ring rolling over the ground.
        tilt = math.radians(12)
        cam_loc = (0, -14 * math.cos(tilt), 0.7 + 14 * math.sin(tilt))
        cam_rot = (math.radians(90) - tilt, 0, 0)
        ortho = 10.6
    else:
        cam_loc, cam_rot, ortho = (0, -14, 2.6), (math.radians(90), 0, 0), 5.8
    bpy.ops.object.camera_add(location=cam_loc, rotation=cam_rot)
    cam = bpy.context.active_object
    cam.name = "CAM_Front"
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = args.ortho if getattr(args, "ortho", None) else ortho
    scene.camera = cam

    r = scene.render
    r.engine = "CYCLES"
    r.resolution_x = r.resolution_y = args.px
    r.resolution_percentage = 100
    r.film_transparent = False
    r.image_settings.file_format = "PNG"
    r.image_settings.color_mode = "RGB"
    r.image_settings.color_depth = "16"
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
    scene.view_settings.exposure = 0.0
    scene.view_settings.gamma = 1.0
    c = scene.cycles
    c.device = "CPU"
    c.samples = 24 if args.preview else args.samples
    c.use_adaptive_sampling = False
    c.use_denoising = False
    c.seed = args.seed
    c.max_bounces = 2
    c.volume_bounces = 1
    c.volume_step_rate = 2.0 if args.preview else 1.0
    c.use_animated_seed = False


def bake(dom):
    with bpy.context.temp_override(active_object=dom, object=dom, selected_objects=[dom],
                                   selected_editable_objects=[dom]):
        bpy.ops.fluid.free_all()
        res = bpy.ops.fluid.bake_all()
    print("[smoke_puff] bake:", res)


def render(args):
    scene = bpy.context.scene
    for label, color in (("black", (0.0, 0.0, 0.0)), ("white", (1.0, 1.0, 1.0))):
        world(color)
        folder = os.path.join(os.path.abspath(args.out), label)
        os.makedirs(folder, exist_ok=True)
        for i, f in enumerate(FRAMES[args.effect]):
            scene.frame_set(f)
            scene.render.filepath = os.path.join(folder, "f_%02d_%03d.png" % (i, f))
            bpy.ops.render.render(write_still=True)
            print("[smoke_puff] %s frame %d -> %s" % (label, f, scene.render.filepath))


def main():
    args = parse()
    if args.skip_bake:
        sys.exit("--skip-bake is not supported: a rebuilt scene does not load the old cache, "
                 "so it would render empty frames over the good ones. Re-bake instead.")
    os.makedirs(args.out, exist_ok=True)
    if args.preview:
        args.res, args.noise = min(args.res, 48), 0
    clear_scene()
    dom = build(args)
    shade(dom, args.effect)
    stage(args)
    blend = os.path.join(os.path.abspath(args.out), args.effect + ".blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend)
    bake(dom)
    render(args)
    bpy.ops.wm.save_as_mainfile(filepath=blend)
    print("[smoke_puff] done:", args.out)


if __name__ == "__main__":
    main()
