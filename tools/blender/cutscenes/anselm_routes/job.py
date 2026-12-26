"""Anselm's two scenes as grey drawings: one timeline of bodies per scene, six camera routes each.
Studs in the temple's frame: +Y runs from the temple to the lake, z up, water at 0.9. Args: strip|film scene routes [fps]."""
import bpy, os, sys, re, math, json, random
import numpy as np
from mathutils import Matrix, Vector
sys.path.insert(0, os.getcwd())
MODE, SCENE, ROUTES = sys.argv[-4], sys.argv[-3], sys.argv[-2].split(","); FPS, PART = float(sys.argv[-1].split(":")[0]), [int(x) for x in (sys.argv[-1].split(":") + ["0/1"])[1].split("/")]
os.makedirs("out", exist_ok=True)
dev = bpy.context.preferences.addons["cycles"].preferences.compute_device_type
bpy.ops.wm.read_factory_settings(use_empty=True)
pr = bpy.context.preferences.addons["cycles"].preferences; pr.compute_device_type = dev; pr.get_devices()
sc = bpy.context.scene
SOLE, WATER = -3.1924, .9
B = Vector((50.1, 366.7, WATER)); F = Vector((-.4186, -.9083, 0)).normalized(); S = Vector((-F.y, F.x, 0)); UP = Vector((0, 0, 1))  # S: his left
TOP = Vector((-2, -37, 112.6)); down = (Vector((B.x, B.y, 0)) - Vector((TOP.x, TOP.y, 0))).normalized(); side = Vector((-down.y, down.x, 0))
L = lambda f, s, u: B + F * f + S * s + UP * u
C4 = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1))); CI = C4.inverted()
tb = lambda M: C4 @ Matrix(np.asarray(M, float).reshape(4, 4).tolist()) @ CI
sm = lambda x, a, b: (lambda u: u * u * (3 - 2 * u))(min(max((x - a) / (b - a), 0), 1))
def mat(n, c, rough=.8, emit=0):
    m = bpy.data.materials.new(n); m.use_nodes = True; b = next(x for x in m.node_tree.nodes if x.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Roughness"].default_value = rough
    if emit: b.inputs["Emission Color"].default_value = (*c, 1); b.inputs["Emission Strength"].default_value = emit
    return m
def add(n, v, f, m):
    me = bpy.data.meshes.new(n); f = np.asarray(f, np.int32); me.vertices.add(len(v)); me.vertices.foreach_set("co", np.asarray(v, np.float32).ravel()); me.loops.add(f.size); me.loops.foreach_set("vertex_index", f.ravel()); me.polygons.add(len(f)); me.polygons.foreach_set("loop_start", np.arange(0, f.size, 3)); me.update(); me.materials.append(m)
    o = bpy.data.objects.new(n, me); sc.collection.objects.link(o); return o
D = np.load("temple.npz")
add("stone", D["stone_v"], D["stone_f"], mat("stone", (.30, .30, .30))); add("leaf", D["leaf_v"], D["leaf_f"], mat("leaf", (.17, .15, .15)))
# ground ring round the lake, so the shore reads
n = 96; ring = [(B.x + r * math.cos(a) * (1 + .06 * math.sin(3 * a) + .04 * math.sin(7 * a + 1)), B.y + r * math.sin(a) * (1 + .05 * math.sin(5 * a)), z) for r, z in ((118, .2), (124, 3), (170, 9), (420, 40)) for a in np.linspace(0, 2 * math.pi, n, endpoint=False)]
g = [t for k in range(3) for i in range(n) for t in ((k * n + i, k * n + (i + 1) % n, k * n + n + i), (k * n + (i + 1) % n, k * n + n + (i + 1) % n, k * n + n + i)) if ring[t[0]][1] > 262]
add("shore", ring, g, mat("shore", (.13, .13, .13)))
# the water: black glass; red grows from a point, its edge torn by noise
wm = mat("water", (.012, .014, .017), .12); N, K = wm.node_tree.nodes, wm.node_tree.links; b = next(x for x in N if x.type == "BSDF_PRINCIPLED")
geo, vm, noise, mul, addn, less, mix, bump, bn = [N.new(t) for t in ("ShaderNodeNewGeometry", "ShaderNodeVectorMath", "ShaderNodeTexNoise", "ShaderNodeMath", "ShaderNodeMath", "ShaderNodeMapRange", "ShaderNodeMix", "ShaderNodeBump", "ShaderNodeTexNoise")]
vm.operation = "DISTANCE"; mul.operation, addn.operation = "MULTIPLY", "ADD"; noise.inputs["Scale"].default_value = .07; noise.inputs["Detail"].default_value = 6; bn.inputs["Scale"].default_value = .5
K.new(geo.outputs["Position"], vm.inputs[0]); K.new(geo.outputs["Position"], noise.inputs["Vector"]); K.new(geo.outputs["Position"], bn.inputs["Vector"]); K.new(noise.outputs[0], mul.inputs[0]); K.new(vm.outputs["Value"], addn.inputs[0]); K.new(mul.outputs[0], addn.inputs[1]); K.new(addn.outputs[0], less.inputs["Value"])
mix.data_type = "RGBA"; ca, cb = [i for i in mix.inputs if i.type == "RGBA"]; ca.default_value = (.42, .012, .012, 1); cb.default_value = (.012, .014, .017, 1); K.new(less.outputs[0], mix.inputs[0]); out = next(o for o in mix.outputs if o.type == "RGBA"); K.new(out, b.inputs["Base Color"])
emi = N.new("ShaderNodeMath"); emi.operation = "SUBTRACT"; emi.inputs[0].default_value = 1; K.new(less.outputs[0], emi.inputs[1]); em2 = N.new("ShaderNodeMath"); em2.operation = "MULTIPLY"; em2.inputs[1].default_value = .10; K.new(emi.outputs[0], em2.inputs[0]); b.inputs["Emission Color"].default_value = (.7, .02, .02, 1); K.new(em2.outputs[0], b.inputs["Emission Strength"])
bump.inputs["Strength"].default_value = .12; K.new(bn.outputs[0], bump.inputs["Height"]); K.new(bump.outputs[0], b.inputs["Normal"])
add("water", [(-600, 262, WATER), (700, 262, WATER), (700, 900, WATER), (-600, 900, WATER)], [(0, 1, 2), (0, 2, 3)], wm)
def red(r, at):
    vm.inputs[1].default_value = at; mul.inputs[1].default_value = min(r, 60) * .9; less.inputs["From Min"].default_value = r - 1 if r > 0 else -9; less.inputs["From Max"].default_value = r if r > 0 else -8
# his two bodies
skin = {1: mat("him", (.50, .48, .45)), 2: mat("host", (.46, .41, .40))}; steel = mat("glaive", (.8, .8, .82), .35)
BODY = {}
for ph in (1, 2):
    a0 = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath="Shen_P%d_Game.glb" % ph); a1 = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath="Shen_P%d_Props.glb" % ph)
    arm = next(o for o in a1 - a0 if o.type == "ARMATURE"); gl = [(o, o.matrix_world.copy()) for o in set(bpy.data.objects) - a1 if o.type == "MESH"]; me = [o for o in a1 - a0 if o.type == "MESH"]
    for o in me: o.data.materials.clear(); o.data.materials.append(skin[ph])
    for o, _ in gl: o.data.materials.clear(); o.data.materials.append(steel); o.parent = None
    BODY[ph] = (arm, {x.name: x.bone.matrix_local.copy() for x in arm.pose.bones}, gl, me)
CL = {k: json.load(open("c%s_%s_routes.json" % k))["frames"] for k in (("1", "DeathblowVictim"), ("1", "PostureBreak"), ("1", "Transform"), ("1", "Idle"), ("2", "Transform"), ("2", "Idle"), ("1", "Stalk"), ("2", "Stand"))}
def blend(a, c, u):
    M = np.asarray(a) * (1 - u) + np.asarray(c) * u; U, _, V = np.linalg.svd(M[:9].reshape(3, 3)); M[:9] = (U @ V).ravel(); return M
def frame(cl, t):
    fr = CL[cl]; x = min(max((t + (.6 if cl[1] == "Idle" else 0)) * 30, 0), len(fr) - 1.001); i = int(x); u = x - i; p, q = fr[i], fr[i + 1]
    g0 = lambda f: np.asarray(f["props"]["Glaive"]).reshape(4, 4)[:3]
    G = lambda f: np.concatenate([g0(f)[:, :3].ravel(), g0(f)[:, 3]])
    d = {k: blend(p["bones"][k], q["bones"][k], u) for k in p["bones"]}; d["Glaive"] = blend(G(p), G(q), u); return d
def mixp(a, c, u): return {k: blend(a[k], c[k], u) for k in a}
walked = lambda cl, t: -1.3 * CL[cl][min(max(int(t * 30), 0), len(CL[cl]) - 1)]["root"][2]
def pose(ph, d, depth=0, lean=0, turn=0, on=0):
    root = Matrix.Translation(B + F * on + UP * depth) @ Matrix.Rotation(math.atan2(-F.x, F.y) + turn, 4, "Z") @ Matrix.Scale(1.3, 4) @ Matrix.Translation((0, 0, -SOLE)) 
    for k, (arm, rest, gl, me) in BODY.items():
        hide = k != ph
        for o in me + [g[0] for g in gl]: o.hide_render = hide
        if hide: continue
        arm.matrix_world = root
        for bone, M in d.items():
            m = tb([*M[0:3], M[9], *M[3:6], M[10], *M[6:9], M[11], 0, 0, 0, 1])
            if bone == "Glaive":
                for o, base in gl: o.matrix_world = root @ m @ base
            elif bone in rest: arm.pose.bones[bone].matrix = m @ rest[bone]
    bpy.context.view_layer.update(); return root
def headpos(ph): arm = BODY[ph][0]; return arm.matrix_world @ arm.pose.bones["Sk_Head"].matrix @ BODY[ph][1]["Sk_Head"].inverted() @ Vector((-.12, .25, 1.65))
# the player
from stand_in import build
P = json.load(open("player.json")); PM = build("fighter", {k: np.array(v) for k, v in P["rest"].items()}, tb)
for o, part, base in PM: o.data.materials.clear(); o.data.materials.append(bpy.data.materials.get("me") or mat("me", (.16, .30, .46)))
def player(at, facing, t):
    root = Matrix.Translation(at - UP * SOLE) @ Matrix.Rotation(math.atan2(-facing.x, facing.y), 4, "Z"); w = P["idle"][int(t * 10) % len(P["idle"])]
    for o, part, base in PM: o.matrix_world = root @ tb(w[part]) @ base
# small things: beads, faces, a leaf, six low drops of water
def ball(n, r, m, sx=1, sy=1, sz=1):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=12, radius=r); o = bpy.context.active_object; o.name = n; o.scale = (sx, sy, sz); o.data.materials.append(m); return o
random.seed(4); beadm, facem, hole = mat("bead", (.75, .55, .25), .4), mat("face", (.85, .80, .74), .7, .35), mat("hole", (.01, .01, .01))
BEAD = [ball("bead%d" % i, .30, beadm) for i in range(6)]
FACE = []
for i in range(6):
    o = ball("face%d" % i, 1.0, facem, .8, .62, 1.12)
    for x, z, a, c in () and ((-.33, .22, .2, .13), (.33, .22, .2, .13), (0, -.45, .17, .3)):
        h = ball("h", 1, hole, a, .2, c); h.parent = o; h.location = (x, .84, z)
    tail = bpy.data.curves.new("t", "CURVE"); tail.dimensions = "3D"; tail.bevel_depth = 1.0; sp = tail.splines.new("NURBS"); sp.points.add(4); sp.use_endpoint_u = True; to = bpy.data.objects.new("tail", tail); tail.materials.append(facem); sc.collection.objects.link(to); FACE.append((o, to))
brom, embm = mat("brother", (.30, .35, .33), .8, .30), mat("ember", (1, .30, .08), .8, 1.6)
ripm = mat("ripple", (.05, .055, .06), .08)
leaf = add("leaf1", [(-.5, 0, 0), (0, -.35, .08), (.5, 0, 0), (0, .35, .08), (.8, 0, .1)], [(0, 1, 2), (0, 2, 3), (1, 4, 2)], mat("maple", (.75, .06, .03), .6, .4))
rise = [add("wave%d" % i, [(math.cos(a) * r * (1 + .12 * math.sin(4 * a + i) + .07 * math.sin(9 * a)), math.sin(a) * r * (1 + .1 * math.sin(3 * a + 2 * i)), z) for r, z in ((.93, 0), (1, .16), (1.08, 0)) for a in np.linspace(0, 2 * math.pi, 48, endpoint=False)], [t for k in range(2) for j in range(48) for t in ((k * 48 + j, k * 48 + (j + 1) % 48, k * 48 + 48 + j), (k * 48 + (j + 1) % 48, k * 48 + 48 + (j + 1) % 48, k * 48 + 48 + j))], ripm) for i in range(9)]
SPLASH = rise[3:]
_way = math.atan2(-2313.57 + 2275.57, -3992.6 + 3921.0); FEET = []
for i in range(6):
    x, z = math.cos(_way + (i + .5) * math.pi / 3), math.sin(_way + (i + .5) * math.pi / 3); d = min(85 / abs(x), 90 / abs(z)) + 8 - 5
    FEET.append(Vector((B.x - (x * d * -.17766 - z * d * .98409), B.y + x * d * .98409 + z * d * -.17766, WATER)))
OUT = ((0, .44), (.07, .43), (.17, .375), (.27, .285), (.36, .27), (.46, .3), (.57, .275), (.67, .215), (.735, .125), (.79, .122), (.86, .138), (.92, .118), (.97, .065), (1, .01))
half = lambda u: float(np.interp(u, [a for a, _ in OUT], [b for _, b in OUT]))
ROWS = 36; BRO = [(add("ember%d" % i, [(0, 0, -500)] * (2 * ROWS), [t for k in range(ROWS - 1) for t in ((2 * k, 2 * k + 1, 2 * k + 3), (2 * k, 2 * k + 3, 2 * k + 2))], embm), add("bro%d" % i, [(0, 0, -500)] * (4 * ROWS), [t for k in range(ROWS) for t in ((4 * k, 4 * k + 1, 4 * k + 3), (4 * k, 4 * k + 3, 4 * k + 2))], brom)) for i in range(6)]
LAND = [0] * 6  # how far each is torn
def lay(eye):  # as a mirror picture lies on the water for this lens
    for i, (em, br) in enumerate(BRO):
        fl = Vector((eye.x - FEET[i].x, eye.y - FEET[i].y, 0)); e = max(eye.z - WATER, .3); sd = Vector((-fl.y, fl.x, 0)).normalized(); k = LAND[i]
        def at(u, side, z): h = u * 13 * (1 + .3 * k * u); return FEET[i] + fl * (h / (e + h)) + sd * side * 13 * (e / (e + h)) + UP * z
        A, C = [], []
        for j in range(ROWS):
            u0, u1 = j / ROWS, (j + 1) / ROWS; bd = int(u0 * 6.2 + .4 * math.sin(u0 * 9 + i)); sl = k * (1 if bd % 2 else -1) * (.09 + .05 * math.sin(bd * 2.7 + i)); u = j / (ROWS - 1); th = (u0 * 6.2 + .4 * math.sin(u0 * 9 + i)) % 1; sh = 1 - k * .95 * (1 if th < .28 else 0)
            A += [at(u, -.8 * half(u) * min(k * 3, 1), .04), at(u, .8 * half(u) * min(k * 3, 1), .04)]
            C += [at(u0, -half(u0) * sh + sl, .07), at(u0, half(u0) * sh + sl, .07), at(u1, -half(u1) * sh + sl, .07), at(u1, half(u1) * sh + sl, .07)]
        for o, v in ((em, A), (br, C)): o.data.vertices.foreach_set("co", np.array([tuple(x) for x in v], np.float32).ravel()); o.data.update(); o.hide_render = SCENE == "wake"
gone = Vector((0, 0, -500))
def reset():
    for o in BEAD + [leaf] + rise + [x for f in FACE for x in f]: o.location = gone
    red(0, B)
OPP = L(13, 0, 0)  # where the player fights from
# ---------------------------------------------------------------- the two timelines
def leafpos(t):
    p = [Vector((-6, -30, 124)), Vector((4, 60, 92)), Vector((22, 200, 48)), L(16, 5, 6), L(5.2, 2.2, .1)]; u = min(max(t / 5.0, 0), 1) * 4; i = min(int(u), 3); v = p[i].lerp(p[i + 1], u - i); return v + Vector((3 * math.sin(2.3 * t), 0, 1.2 * math.sin(4.1 * t))) * (1 - u / 4)
def wake(t, route):
    """0 still, 2 rings, 2.4-7 he unfolds upwards, 7.6-11.8 six clicks, 12.3 "Six.", 13.4 his eyes lift, 16 the player's own camera."""
    reset(); player(TOP, down, t)
    u = 1 - (1 - min(max((t - 2.4) / 4.8, 0), 1)) ** 2.2        # quick at first, slowing at the end
    d = frame(("1", "DeathblowVictim"), 2.2 * (1 - sm(t, 4.0, 7.6))) ; up = frame(("1", "DeathblowVictim"), .0)
    if 7.6 < t < 12: d = mixp(d, frame(("1", "DeathblowVictim"), .9), .10 * abs(math.sin((t - 7.6) * math.pi / .7)))
    if t > 12.9: d = mixp(d, frame(("1", "DeathblowVictim"), .22), .55 * sm(t, 13.0, 14.0))
    on = 0
    if route == "A8":  # nothing of his is hurried: he comes up evenly, stands, lays the glaive on his shoulder, walks
        u = sm(t, 2.4, 7.5)
        if t > 13.6: d = mixp(d, frame(("1", "Stalk"), t - 13.8), sm(t, 13.6, 14.2)); on = walked(("1", "Stalk"), t - 13.8)
    pose(1, d, -5.6 * (1 - u), on=on)
    if route == "A5" and t < 5.2: leaf.location = leafpos(t); leaf.scale = (1.6,) * 3; leaf.rotation_euler = (t * 2.1, t * 1.3, t * 3)
    for i, r in enumerate(rise[:3]):
        a = t - 1.6 - i * 1.5
        if route not in ("A8",) and 0 < a < 6: r.location = B + UP * .02; r.scale = (1.5 + 5 * a, 1.5 + 5 * a, 1.2 * (1 - a / 6)); r.rotation_euler.z = i * 1.7
def change(t, route):
    """0 he breaks, 1.3 the beads tear, 2.3 black and still, 2.7 the red runs, 3.2-5.6 six faces leave, 6.2 he rises, 7.0 the line, 9.6 the player's camera."""
    reset(); player(OPP, -F, t); hand = L(1.8, 1.6, 4.2); real = t; t = t if route != "C8" or t < 4.2 else max(4.2, t - .9)
    if t < 4.9:
        a = mixp(frame(("1", "Idle"), 0), frame(("1", "PostureBreak"), .14), sm(t, .1, .35)) if t < .35 else frame(("1", "PostureBreak"), min(.14 + (t - .35) * .75, 1.0))
        if t > 1.5: a = mixp(a, frame(("1", "DeathblowVictim"), 1.5 + .4 * sm(t, 1.5, 4)), sm(t, 1.5, 2.6))
        if t > 4.2: a = mixp(a, frame(("1", "Transform"), 1.7), sm(t, 4.2, 4.9))
        pose(1, a, turn=.05 * math.sin(t * 38) * sm(t, 3, 4.8))
    elif route == "C8":  # up slowly, then still a moment too long, then he walks
        a = frame(("2", "Transform"), .3 * sm(real, 6.0, 8.2)); pose(2, mixp(a, frame(("2", "Stand"), real - 9.6), sm(real, 7.0, 9.0)), on=walked(("2", "Stand"), real - 9.6))
    else:
        k = sm(t, 5.0, 6.2); a = mixp(frame(("2", "Transform"), 0), frame(("2", "Transform"), .3), k) if t < 6.2 else frame(("2", "Transform"), .3 + min((t - 6.2) * .22, .5)); pose(2, a, turn=.06 * math.sin(t * 31) * (1 - sm(t, 5, 6)))
    t = real
    for i in range(6):
        a = t - 1.3 - i * .13; ang = -.9 + i * .62; end = L(3 + 2.2 * math.cos(ang) + .5 * i, 5.5 * math.sin(ang), .15)
        if 0 <= a: 
            q = min(a / .62, 1); BEAD[i].location = hand.lerp(end, q) + UP * 3.2 * q * (1 - q) * 4 * .55 - UP * (.5 * max(a - .62, 0) * 3)
            if route != "C8" and .62 < a < 2.2: SPLASH[i].location = B.lerp(end, 1) - UP * .13; s = .25 + (a - .62) * 2.4; SPLASH[i].scale = (s, s, 1.1 * max(1 - (a - .62) / 1.5, .02))
    if t > 3.0: red(4 + 150 * ((t - 3.0) / (2.6 if route == "C8" else 2.2)) ** 1.6 if t < (6.05 if route == "C8" else 5.2) else 260, L(4.2, 4.4, 0))
    light(1 - .82 * sm(t, 1.6, 2.4) + .50 * sm(t, 3.1, 5.0))
    h = headpos(1 if t < (5.8 if route == "C8" else 4.9) else 2)
    if route == "C8":
        for i, (o, tail) in enumerate(FACE):
            n = (5, 0, 3, 2, 4, 1)[i]; a = (t - 3.4 - i * .27) / 1.25; LAND[n] = sm(a, 1, 1.45); foot = FEET[n]
            def path(q): q = min(max(q, 0), 1) ** 1.5; return h.lerp(foot + UP * .3, q) + UP * 20 * 4 * q * (1 - q) * .8
            if 0 < a < 1.12:
                s = .7 + 1.7 * min(a, 1); s *= 1 - max(a - 1, 0) * 8; o.location = path(a); o.scale = (.8 * s, .62 * s, 1.12 * s); tail.location = (0, 0, 0)
                for j, pt in enumerate(tail.data.splines[0].points): pt.co = (*path(a - .012 - j * .06), 1); pt.radius = s * (.78, .55, .30, .14, .02)[j]
        return
    for i, (o, tail) in enumerate(FACE):
        a = (t - 3.4 - i * .32) / 1.5
        if 0 < a < 1.25:
            ang = math.radians((-150, 150, -95, 95, -48, 48)[i]); dr = F * math.cos(ang) + S * math.sin(ang); path = lambda q: h + dr * 34 * max(q, 0) ** 1.7 + UP * (3.2 * math.sin(min(max(q, 0), 1) * math.pi) - 3 * max(q, 0) ** 2)
            p = path(a); s = (.75 if route == "C8" else 1.05) * (.55 + .6 * min(a * 3, 1)) * (1 - max(a - 1, 0) * 4); o.location = p; o.scale = (.8 * s, .62 * s, 1.12 * s); o.rotation_euler = (0, .25 * math.sin(7 * a + i), math.atan2(-dr.x, dr.y) + .2 * math.sin(5 * a))
            tail.location = (0, 0, 0)
            for j, pt in enumerate(tail.data.splines[0].points): pt.co = (*path(a - .012 - j * .045), 1); pt.radius = s * (.78, .55, .30, .14, .02)[j]
# ---------------------------------------------------------------- the routes: (time, eye, look, lens in degrees of height). None = a cut
def behind(p, d, back=9.5, up=6.4, over=1.8): s = Vector((d.y, -d.x, 0)); return p - d * back + s * over + UP * up
topcam = (behind(TOP, down, 9, 7.6), B + UP * 14, 58)
topcam2 = (behind(TOP, down, 9, 7.6), B + UP * 6, 50)
fc = (behind(OPP, -F, 10, 6.2), L(0, 0, 5), 58)
K_ = lambda t, e, l, f: (t, e, l, f)
WAKE = {
 # A1 mended after the blind readers: he stays whole while he counts, the face fills the picture for the word and the eyes, and the way back never loses him
 "A8": [K_(0, *topcam), K_(1.6, TOP + down * 4 + UP * 8, B + UP * 8, 50), K_(4.2, Vector((22, 190, 58)), B + UP * 3, 32), K_(6.8, L(27, 9, 4.2), L(.5, 0, 2.8), 32), K_(8.4, L(14.5, 6.2, 2.2), L(1.0, .3, 2.9), 36), K_(11.6, L(11.5, 4.2, 2.5), L(1.0, .1, 3.2), 34), K_(12.7, L(7.4, 1.7, 3.3), L(1.2, 0, 4.3), 27), K_(14.1, L(6.9, 1.4, 3.4), L(1.2, 0, 4.4), 26), K_(15.2, L(8.4, 1.9, 2.8), L(1.1, 0, 4.8), 36), K_(17.0, L(12.0, 3.0, 1.7), L(.5, 0, 5.0), 42), K_(19.6, L(16.0, 3.8, 1.5), L(.5, .2, 5.0), 40), K_(21.8, L(18.5, 4.2, 1.6), L(3.5, .2, 4.8), 38), K_(23.8, Vector((20, 215, 52)), L(8, 0, 3), 24), K_(25.6, *topcam2)],
 # one breath: a single unbroken flight down the stair and back up
 "A1": [K_(0, *topcam), K_(1.6, TOP + down * 4 + UP * 8, B + UP * 8, 50), K_(4.2, Vector((22, 190, 58)), B + UP * 3, 40), K_(6.6, L(24, 7, 4.5), L(.5, 0, 2.6), 32), K_(10.5, L(11, 5.0, 2.8), L(.8, 0, 2.9), 32), K_(13.4, L(8.4, 2.8, 3.2), L(1.1, -.1, 3.6), 32), K_(16, *topcam2)],
 # the long lens: never leaves the top, the lens narrows
 "A2": [K_(0, *topcam), K_(1.8, TOP + side * 5 - down * 3 + UP * 6.4, B + UP * 6, 40), K_(5.5, TOP + side * 5 - down * 2 + UP * 6.6, B + UP * 2.2, 5), K_(9, TOP + side * 4.4 - down * 2 + UP * 6.6, B + UP * 2.6, 1.8), K_(13, TOP + side * 4 - down * 2 + UP * 6.6, B + UP * 2.8, 1.35), K_(14.4, TOP + side * 4 - down * 2 + UP * 6.6, B + UP * 2.8, 1.35), K_(16, *topcam2)],
 # straight down: black glass from above, then down to his level and up past him at the temple
 "A3": [K_(0, *topcam), K_(1.5, TOP + down * 3 + UP * 9, B + UP * 6, 46), None, K_(1.55, L(-1, 0, 34), L(0, 0, 0), 40), K_(5.4, L(-1.5, 1, 17), L(0, 0, 1), 40), K_(8.2, L(-8.5, 5, 5.0), L(1.2, 0, 2.8), 40), K_(11.5, L(-8.5, 3.0, 1.6), L(4, 0, 4.6), 48), K_(14.0, L(-8, 2.6, 1.4), L(5, 0, 6.4), 50), None, K_(14.05, TOP - down * 2 + UP * 9, B + UP * 6, 40), K_(16, *topcam2)],
 # from the water: he rises between the lens and the tiny player on the temple
 "A4": [K_(0, *topcam), K_(1.5, TOP + down * 2 + UP * 9, B + UP * 6, 46), None, K_(1.55, L(-17, 1.5, 1.1), L(10, 0, 9), 42), K_(6.8, L(-13, 1.8, 1.3), L(6, 0, 6.6), 42), K_(9.0, L(-11, 2.6, 2.0), L(4, 0, 5.6), 42), None, K_(9.05, L(10, -3.6, 2.6), L(.9, -.2, 3.0), 36), K_(13.9, L(7.2, -1.8, 3.3), L(1.2, -.2, 3.8), 34), None, K_(13.95, TOP - down * 2 + UP * 9, B + UP * 6, 30), K_(16, *topcam2)],
 # the falling leaf
 "A5": [K_(0, *topcam)] + [K_(t, leafpos(t) - (leafpos(t + .4) - leafpos(t - .4)).normalized() * (9 if t < 3.6 else 7) + UP * 2.4, leafpos(t).lerp(B + UP * 1, .15), 46) for t in (1.0, 1.8, 2.6, 3.4, 4.2)] + [K_(5.2, L(11, 5, 3.0), L(2.5, 1, .8), 42), K_(8.0, L(10, 5.0, 2.6), L(.8, 0, 2.6), 36), K_(13.4, L(8.0, 3.0, 3.2), L(1.1, -.1, 3.6), 32), K_(16, *topcam2)],
 # parts: hands, crown, profile, whole, word, eyes
 "A6": [K_(0, *topcam), K_(2.2, TOP + down * 3 + UP * 8, B + UP * 4, 28), None, K_(2.25, L(8.0, 3.0, .8), L(1.7, -.2, .7), 30), K_(4.1, L(7.2, 2.7, 1.1), L(1.6, -.2, 1.2), 32), None, K_(4.15, L(-6.5, -3.6, 5.2), L(.8, 0, 1.4), 40), K_(6.0, L(-7.2, -3.8, 5.4), L(.8, 0, 2.2), 40), None, K_(6.05, L(2.2, 7.4, 3.6), L(1.3, 0, 3.6), 30), K_(8.2, L(2.4, 6.6, 3.9), L(1.3, 0, 4.0), 30), None, K_(8.25, L(19, -6.5, 2.2), L(.6, 0, 2.8), 30), K_(11.9, L(15, -5, 2.2), L(.6, 0, 2.8), 30), None, K_(11.95, L(7.6, 1.4, 3.9), L(1.2, -.2, 3.9), 28), K_(14.2, L(6.4, 1.0, 3.7), L(1.0, -.2, 4.3), 26), None, K_(14.25, TOP - down * 2 + UP * 9, B + UP * 6, 30), K_(16, *topcam2)],
}
edge = lambda t: L(3.2, 1, 0) + (F * .94 + S * .34) * (4 + 150 * (max(t - 2.7, 0) / 2.2) ** 1.6)
CHG = {
 # the three blind readers' join: beads close (C1), thrown up with the red as it takes the lake (C2), a cut to him low from the front as he rises (C5)
 "C8": [K_(0, *fc), K_(.6, L(17.5, 6.6, 5.2), L(.6, .2, 4.4), 52), K_(1.2, L(10.8, 5.8, 4.0), L(1.4, .5, 3.4), 48), K_(2.2, L(11.4, 7.6, 3.0), L(2.4, 1.8, 2.4), 47), K_(3.15, L(11.0, 7.8, 2.8), L(2.6, 2.2, 2.0), 46), K_(3.9, L(24, 6, 36), L(1.5, 1, 0), 54), K_(5.0, L(58, 3, 84), L(-8, 0, 0), 60), K_(6.05, L(62, 1, 90), L(-10, 0, 0), 60), None, K_(6.1, L(12.0, -3.6, 1.3), L(0, 0, 4.6), 56), K_(8.4, L(11.4, -3.3, 1.4), L(0, 0, 5.4), 56), K_(10.6, L(9.6, -2.8, 1.8), L(0, 0, 5.4), 58), K_(12.0, *fc), K_(14.8, *fc)],
 # the bead: down with one bead, out on the red's edge past the player, round
 "C1": [K_(0, *fc), K_(1.2, L(9.5, 5.5, 4.4), L(1.4, .6, 3.6), 44), K_(2.2, L(9.4, 7.0, 1.7), L(4.0, 3.4, .9), 38), K_(3.0, L(9.2, 7.6, 1.4), L(3.6, 3.6, .5), 36), K_(3.9, L(23, 9.5, 3.2), L(4, 1, 2.5), 48), K_(5.2, L(29, 9, 4.2), L(0, 0, 4.4), 46), K_(6.4, L(20, 6.5, 2.6), L(0, 0, 5.0), 40), K_(8.4, L(11, 3.8, 2.4), L(0, 0, 6.0), 42), K_(9.6, *fc)],
 # from above
 "C2": [K_(0, *fc), K_(1.4, L(12, 4, 11), L(0, 0, 3), 48), K_(2.7, L(5, 1.5, 34), L(1, 0, 0), 48), K_(4.6, L(9, 2, 62), L(1, 0, 0), 56), K_(5.7, L(16, 3, 40), L(0, 0, 2), 50), K_(7.2, L(19, 2.6, 8.4), L(0, 0, 5), 44), K_(8.6, L(18, 2.2, 6.4), L(0, 0, 5.4), 44), K_(9.6, *fc)],
 # the held face: one push in, no cut
 "C3": [K_(0, *fc), K_(1.5, L(10.5, -1.8, 2.8), L(1.2, -.2, 3.7), 36), K_(3.2, L(7.6, -1.2, 2.2), L(1.6, -.3, 3.4), 34), K_(5.2, L(6.8, -.8, 2.0), L(1.4, -.3, 3.9), 36), K_(7.2, L(7.6, -.9, 2.8), L(-.6, 0, 5.8), 42), K_(8.5, L(8.4, -1.2, 3.4), L(0, 0, 6.2), 46), K_(9.6, *fc)],
 # behind him, at the small player
 "C4": [K_(0, *fc), K_(1.2, L(9, -7.5, 5.0), L(1, 0, 4), 46), None, K_(1.25, L(-9.0, 4.2, 5.4), L(6, 0, 2.4), 46), K_(3.0, L(-9.5, 3.6, 4.4), L(8, 0, 2.6), 46), K_(5.2, L(-10.5, 3.2, 3.0), L(8, 0, 4.2), 48), K_(7.0, L(-9.5, 3.6, 1.6), L(6, 0, 6.0), 52), None, K_(7.05, L(9.2, -2.6, 3.0), L(0, 0, 6.0), 44), K_(8.5, L(9.8, -2.2, 3.6), L(0, 0, 6.0), 46), K_(9.6, *fc)],
 # the waterline
 "C5": [K_(0, *fc), K_(1.15, L(10, 3, 4.2), L(0, 0, 4), 46), None, K_(1.2, L(9.6, -2.8, .55), L(2, .4, 1.4), 40), K_(2.7, L(9.2, -2.4, .55), L(2, .4, 1.5), 40), K_(4.9, L(9.2, -2.0, .6), L(1, 0, 2.6), 46), K_(6.4, L(8.4, -1.7, .7), L(0, 0, 5.0), 52), K_(8.6, L(8.0, -1.6, .9), L(0, 0, 6.0), 54), K_(9.6, *fc)],
 # six turns, and the seventh is the player's own eye
 "C6": [K_(0, *fc), K_(1.25, L(10.5, 1.2, 5.4), L(0, 0, 4), 46)] + [k for i, a in enumerate((-150, 150, -95, 95, -48, 48)) for ang in [math.radians(a)] for e in [L(17 * math.cos(ang), 17 * math.sin(ang), 1.8 + .5 * i)] for t in [3.2 + i * .42] for k in ([None, K_(1.3, L(10.5, 5.5, 2.4), L(2.8, .6, 1.9), 40), K_(3.15, L(9.6, 5.0, 2.0), L(3.0, .8, 1.5), 38)] if i == 0 else []) + [None, K_(t, e, L(0, 0, 4), 38), K_(t + .40, e * .93 + L(0, 0, 4) * .07, L(0, 0, 4), 38)]] + [None, K_(5.75, OPP + UP * 5.0, L(0, 0, 4.6), 44), K_(8.7, OPP + UP * 5.0 - F * 1.6, L(0, 0, 6.0), 42), K_(9.6, *fc)],
}
def cam_at(R, t):
    seg = [[]]
    for k in R: seg.append([]) if k is None else seg[-1].append(k)
    ks = next((s for i, s in enumerate(seg) if i == len(seg) - 1 or t < seg[i + 1][0][0]), seg[-1])
    v = lambda k: np.array([*k[1], *k[2], math.log(math.tan(math.radians(k[3] / 2)))], float)
    if t <= ks[0][0]: x = v(ks[0])
    elif t >= ks[-1][0]: x = v(ks[-1])
    else:  # cubic through the marks, resting at both ends of a shot
        i = next(i for i in range(len(ks) - 1) if ks[i + 1][0] >= t); m = [np.zeros(7) if j in (0, len(ks) - 1) else np.where((v(ks[j]) - v(ks[j - 1])) * (v(ks[j + 1]) - v(ks[j])) > 0, (v(ks[j + 1]) - v(ks[j - 1])) / (ks[j + 1][0] - ks[j - 1][0]), 0) for j in (i, i + 1)]
        h = ks[i + 1][0] - ks[i][0]; u = (t - ks[i][0]) / h; x = v(ks[i]) * (2 * u ** 3 - 3 * u ** 2 + 1) + m[0] * h * (u ** 3 - 2 * u ** 2 + u) + v(ks[i + 1]) * (3 * u ** 2 - 2 * u ** 3) + m[1] * h * (u ** 3 - u ** 2)
    return Vector(x[:3]), Vector(x[3:6]), 2 * math.atan(math.exp(x[6]))
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; bg = next(x for x in w.node_tree.nodes if x.type == "BACKGROUND"); bg.inputs[0].default_value = (.40, .46, .55, 1); bg.inputs[1].default_value = .42
for nm, en, rot, col in (("sun", 2.6, (.9, .15, .6), (1, .93, .84)),):
    l = bpy.data.lights.new(nm, "SUN"); l.energy = en; l.angle = .05; l.color = col; o = bpy.data.objects.new(nm, l); o.rotation_euler = rot; sc.collection.objects.link(o)
kl = bpy.data.lights.new("his", "AREA"); kl.energy = 2600; kl.size = 7; kl.color = (1, .9, .75); ko = bpy.data.objects.new("his", kl); ko.location = L(9, 11, 15); ko.rotation_euler = (L(0, 0, 3) - ko.location).to_track_quat("-Z", "Y").to_euler(); sc.collection.objects.link(ko); ko.visible_glossy = False
SUN = bpy.data.lights["sun"]
def light(k): SUN.energy = 2.4 * k; kl.energy = 2600 * (.25 + .75 * k); bg.inputs[1].default_value = .42 * (.2 + .8 * k)
sc.render.engine = "CYCLES"; sc.cycles.device = "GPU" if dev != "NONE" else "CPU"; sc.cycles.use_denoising = True; sc.cycles.max_bounces = 3; sc.render.use_persistent_data = True; sc.view_settings.view_transform = "Standard"
sc.render.resolution_x, sc.render.resolution_y = (640, 360); sc.cycles.samples = 24 if MODE == "strip" else 14
c = bpy.data.cameras.new("c"); c.clip_end = 4000; c.clip_start = .05; c.sensor_fit = "VERTICAL"; co = bpy.data.objects.new("c", c); sc.collection.objects.link(co); sc.camera = co
STEP, LEN, TAB = (wake, 26.0 if ROUTES[0] == "A8" else 16.4, WAKE) if SCENE == "wake" else (change, 14.8 if ROUTES[0] == "C8" else 10.0, CHG)
T = ([2.4, 4.0, 5.4, 7.2, 10, 12.5, 14.0, 16.0, 17.6, 18.8, 20.4, 21.8, 23.4, 25.8] if SCENE == "wake" else [0.1, 1.9, 3.2, 4.0, 4.6, 5.2, 5.9, 6.4, 7.6, 9.0, 10.8, 12.4, 13.6, 14.7]) if MODE == "strip" else list(np.arange(0, LEN, 1 / FPS))
sc.render.image_settings.file_format = "PNG" if MODE == "strip" else "JPEG"; meas = {}
order = [(r, i, t) for i, t in enumerate(T) if i % PART[1] == PART[0] for r in ROUTES]
for r, i, t in order:
    if r == ROUTES[0] or r == "A5" or len(ROUTES) == 1 or ROUTES[ROUTES.index(r) - 1] == "A5": STEP(t, r)
    e, l, f = cam_at(TAB[r], t); e.z = max(e.z, WATER + .35); co.location = e; co.rotation_euler = (l - e).to_track_quat("-Z", "Y").to_euler(); c.angle = f
    hid = [x[0] for x in PM] if (e - (TOP if SCENE == "wake" else OPP) - UP * 4).length < 2.2 else []
    if r == "C8" and (1.1 < t < 3.3 or 6.05 < t < 11.2): hid = [x[0] for x in PM]  # his sword would poke into the close shots
    for x in PM: x[0].hide_render = x[0] in hid
    lay(e); sc.render.filepath = os.path.abspath("out/%s_%03d" % (r, i)); bpy.ops.render.render(write_still=True); print("PIC", r, i, round(t, 2), flush=True)
print("ALL DONE", flush=True)
