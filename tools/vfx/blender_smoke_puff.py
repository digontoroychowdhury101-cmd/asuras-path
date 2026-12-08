"""Simulated smoke puff for a Roblox flipbook: pops, rises, frays into strands.

Headless Blender (5.x) script. Bakes a Mantaflow gas sim, then renders each chosen
frame twice with an orthographic camera: once on pure black and once on pure white.
tools/vfx/make_flipbook.py turns the two passes into a straight-alpha 4x4 sheet.

The world colour only reaches the camera. Light that falls on the smoke comes from a
constant grey and a key sun, so both passes light the smoke the same way.

    blender -b --factory-startup -P tools/vfx/blender_smoke_puff.py -- \
        --out work/vfx-flipbook/smoke_puff --res 104 --noise 2 --px 512 --samples 80

--preview bakes low and renders few samples, to check the motion first.
"""
import argparse
import math
import os
import sys

import bpy

# Sim frames to keep. The first is the warm-up frame (dropped with --start 1).
# The spacing is front-loaded: the pop is quick, the rise and fray are slow.
FRAMES = [1, 2, 3, 4, 6, 8, 10, 12, 15, 18, 21, 25, 29, 33, 38, 43, 48]


def parse():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--out", required=True)
    p.add_argument("--res", type=int, default=104, help="domain resolution_max")
    p.add_argument("--noise", type=int, default=2, help="noise upres factor, 0 for none")
    p.add_argument("--px", type=int, default=512, help="render size, square")
    p.add_argument("--samples", type=int, default=96)
    p.add_argument("--preview", action="store_true")
    p.add_argument("--seed", type=int, default=7)
    p.add_argument("--skip-bake", action="store_true", help="reuse the cache in OUT/cache")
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


def build(args):
    scene = bpy.context.scene
    scene.frame_start, scene.frame_end = 1, FRAMES[-1]
    scene.render.fps = 24
    col_fx = make_collection("COL_FX_SmokePuff")

    # Domain: tall box, open borders so the smoke leaves instead of piling on a wall.
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 2.6))
    dom = bpy.context.active_object
    dom.name = "FX_Domain_SmokePuff"
    dom.scale = (5.6, 5.6, 5.6)   # wide enough that no smoke reaches a wall
    bpy.ops.object.transform_apply(scale=True)
    link_only(dom, col_fx)
    mod = dom.modifiers.new("Fluid", "FLUID")
    mod.fluid_type = "DOMAIN"
    ds = mod.domain_settings
    ds.domain_type = "GAS"
    ds.resolution_max = args.res
    ds.use_collision_border_front = False
    ds.use_collision_border_back = False
    ds.use_collision_border_right = False
    ds.use_collision_border_left = False
    ds.use_collision_border_top = False
    ds.use_collision_border_bottom = False
    ds.alpha = 0.4          # density buoyancy
    ds.beta = 7.0           # heat buoyancy: the puff rises
    ds.vorticity = 0.85     # curls that pull the edges into strands
    ds.use_dissolve_smoke = True
    ds.dissolve_speed = 40
    ds.use_dissolve_smoke_log = True
    ds.use_noise = args.noise > 0
    if args.noise > 0:
        ds.noise_scale = args.noise
        ds.noise_strength = 1.6
        ds.noise_pos_scale = 2.2
        ds.noise_time_anim = 0.25
    ds.cache_directory = os.path.join(os.path.abspath(args.out), "cache")
    ds.cache_type = "ALL"
    ds.cache_frame_start = 1
    ds.cache_frame_end = FRAMES[-1]

    # Emitter: three overlapping lumps, so the pop is lumpy, not a ball.
    lumps = [((0, 0, 0.95), 0.34), ((0.22, 0.08, 1.10), 0.24), ((-0.2, -0.06, 1.06), 0.22)]
    parts = []
    for loc, r in lumps:
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=r, location=loc)
        parts.append(bpy.context.active_object)
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    emit = bpy.context.active_object
    emit.name = "FX_Emit_SmokePuff"
    link_only(emit, col_fx)
    emit.hide_render = True
    fm = emit.modifiers.new("Fluid", "FLUID")
    fm.fluid_type = "FLOW"
    fs = fm.flow_settings
    fs.flow_type = "SMOKE"
    fs.flow_behavior = "INFLOW"
    fs.flow_source = "MESH"
    fs.surface_distance = 0.3
    fs.subframes = 3
    fs.use_initial_velocity = True
    fs.velocity_normal = 3.0      # churn at the surface of the growing lumps
    fs.velocity_coord = (0.0, 0.0, 2.0)
    fs.velocity_factor = 1.0
    fs.smoke_color = (1, 1, 1)
    # The pop. A gas sim removes any purely outward push (it is incompressible), so the
    # emitter itself inflates over frames 1 to 4 and fills its volume, then switches off.
    keys = ((1, 1.0, 2.5, 0.35), (2, 1.0, 2.5, 0.75), (3, 1.0, 2.5, 1.15),
            (4, 1.0, 2.5, 1.5), (5, 0.0, 0.0, 0.001))
    for frame, dens, temp, s in keys:
        fs.density, fs.temperature = dens, temp
        fs.keyframe_insert("density", frame=frame)
        fs.keyframe_insert("temperature", frame=frame)
        emit.scale = (s, s, s)
        emit.keyframe_insert("scale", frame=frame)

    # Turbulence: frays the rising puff into strands.
    bpy.ops.object.effector_add(type="TURBULENCE", location=(0, 0, 2.6))
    turb = bpy.context.active_object
    turb.name = "FX_Field_Fray"
    link_only(turb, col_fx)
    turb.field.strength = 2.5
    turb.field.size = 0.22
    turb.field.flow = 0.0
    turb.field.seed = args.seed
    return dom, emit


def shade(dom):
    mat = bpy.data.materials.new("MAT_SmokePuff")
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
    mul.inputs[1].default_value = 18.0
    nt.links.new(attr.outputs["Fac"], mul.inputs[0])
    nt.links.new(mul.outputs[0], vol.inputs["Density"])
    vol.inputs["Color"].default_value = (1, 1, 1, 1)
    vol.inputs["Anisotropy"].default_value = 0.25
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
    amb.inputs["Strength"].default_value = 0.45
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
    sun.data.energy = 6.0
    sun.data.angle = math.radians(8)
    sun.rotation_euler = (math.radians(40), math.radians(-25), math.radians(-20))

    bpy.ops.object.camera_add(location=(0, -14, 2.6), rotation=(math.radians(90), 0, 0))
    cam = bpy.context.active_object
    cam.name = "CAM_Front"
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 5.8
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
        for i, f in enumerate(FRAMES):
            scene.frame_set(f)
            scene.render.filepath = os.path.join(folder, "f_%02d_%03d.png" % (i, f))
            bpy.ops.render.render(write_still=True)
            print("[smoke_puff] %s frame %d -> %s" % (label, f, scene.render.filepath))


def main():
    args = parse()
    os.makedirs(args.out, exist_ok=True)
    if args.preview:
        args.res, args.noise = min(args.res, 48), 0
    clear_scene()
    dom, _ = build(args)
    shade(dom)
    stage(args)
    blend = os.path.join(os.path.abspath(args.out), "smoke_puff.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend)
    if not args.skip_bake:
        bake(dom)
    render(args)
    bpy.ops.wm.save_as_mainfile(filepath=blend)
    print("[smoke_puff] done:", args.out)


if __name__ == "__main__":
    main()
