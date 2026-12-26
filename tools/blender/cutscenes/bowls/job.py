"""Seven Bowls, shot 2: the supper seen from the seventh seat. Units are studs, z up. Args: samples, percent size."""
import bpy, os, sys, math, random, time
import numpy as np
from mathutils import Matrix, Vector, noise
A = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
SAMPLES, PCT = int(A[0]) if A else 64, int(A[1]) if len(A) > 1 else 50
T0 = time.time()
def say(*a): print("[%5.0f]" % (time.time() - T0), *a, flush=True)
dev = (bpy.context.scene.cycles.device, bpy.context.preferences.addons["cycles"].preferences.compute_device_type)
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
sc = bpy.context.scene
COL = {}
for n in ("Hall", "Table", "Guests", "Host", "Lamps", "Cameras"):
    COL[n] = bpy.data.collections.new("COL_" + n); sc.collection.children.link(COL[n])
def put(o, c):
    for k in list(o.users_collection): k.objects.unlink(o)
    COL[c].objects.link(o); return o
def mesh(name, v, f, c, mat=None, smooth=False):
    m = bpy.data.meshes.new(name); m.from_pydata([tuple(map(float, p)) for p in v], [], [tuple(map(int, q)) for q in f]); m.validate(); m.update()
    o = bpy.data.objects.new(name, m); COL[c].objects.link(o)
    if mat: m.materials.append(mat)
    if smooth: m.shade_smooth()
    return o
def only(o):
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o
def bake(o):  # freeze the modifiers into the mesh
    dg = bpy.context.evaluated_depsgraph_get(); m = bpy.data.meshes.new_from_object(o.evaluated_get(dg), depsgraph=dg)
    o.modifiers.clear(); o.data = m; return o

# ---------------------------------------------------------------- materials
def material(name, base, rough, spec=0.4, build=None, sheen=0.0):
    m = bpy.data.materials.new("MAT_" + name); m.use_nodes = True
    s = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    s.inputs["Base Color"].default_value = (*base, 1); s.inputs["Roughness"].default_value = rough
    s.inputs["Specular IOR Level"].default_value = spec; s.inputs["Sheen Weight"].default_value = sheen; s.inputs["Sheen Roughness"].default_value = 0.4
    if build: build(m.node_tree, s)
    return m
def grain(scale, dark, light, bump, stretch, detail=8):
    def go(t, s):
        N, K = t.nodes.new, t.links.new
        co, mp, no, ra, bu, inf, add = N("ShaderNodeTexCoord"), N("ShaderNodeMapping"), N("ShaderNodeTexNoise"), N("ShaderNodeValToRGB"), N("ShaderNodeBump"), N("ShaderNodeObjectInfo"), N("ShaderNodeVectorMath")
        mul = N("ShaderNodeVectorMath"); mul.operation = "SCALE"; mul.inputs["Scale"].default_value = 37
        com = N("ShaderNodeCombineXYZ"); K(inf.outputs["Random"], com.inputs[0]); K(inf.outputs["Random"], com.inputs[2]); K(com.outputs[0], mul.inputs[0])
        K(co.outputs["Object"], add.inputs[0]); K(mul.outputs[0], add.inputs[1]); K(add.outputs[0], mp.inputs["Vector"]); mp.inputs["Scale"].default_value = stretch
        K(mp.outputs[0], no.inputs["Vector"]); no.inputs["Scale"].default_value = scale; no.inputs["Detail"].default_value = detail; no.inputs["Distortion"].default_value = 0.6
        ra.color_ramp.elements[0].position, ra.color_ramp.elements[1].position = 0.32, 0.7
        ra.color_ramp.elements[0].color, ra.color_ramp.elements[1].color = (*dark, 1), (*light, 1)
        K(no.outputs["Fac"], ra.inputs[0]); K(ra.outputs[0], s.inputs["Base Color"])
        bu.inputs["Strength"].default_value = bump; bu.inputs["Distance"].default_value = 0.05; K(no.outputs["Fac"], bu.inputs["Height"]); K(bu.outputs[0], s.inputs["Normal"])
    return go
WOOD_T = material("TableWood", (0.1, 0.05, 0.02), 0.42, build=grain(2.2, (0.030, 0.014, 0.007), (0.13, 0.066, 0.032), 0.5, (5, 0.35, 5)))
WOOD_F = material("FloorWood", (0.05, 0.03, 0.02), 0.5, build=grain(1.8, (0.018, 0.010, 0.007), (0.065, 0.036, 0.021), 0.5, (4, 0.3, 4)))
WOOD_P = material("PostWood", (0.05, 0.02, 0.01), 0.55, build=grain(1.6, (0.020, 0.009, 0.006), (0.075, 0.030, 0.018), 0.6, (4, 4, 0.3)))
CLAY = material("Clay", (0.2, 0.13, 0.09), 0.5, build=grain(5, (0.10, 0.055, 0.033), (0.24, 0.155, 0.10), 0.35, (1, 1, 1)))
IRON = material("Iron", (0.02, 0.02, 0.02), 0.5, build=grain(8, (0.012, 0.011, 0.011), (0.04, 0.034, 0.03), 0.4, (1, 1, 1)))
SOUP = material("Soup", (0.16, 0.085, 0.030), 0.07, 0.6)
SKIN = material("Shade", (0.05, 0.032, 0.024), 0.7)
MAT_CUSH = material("Cushion", (0.06, 0.02, 0.018), 0.95, build=grain(14, (0.030, 0.012, 0.011), (0.075, 0.028, 0.022), 0.5, (1, 1, 1)), sheen=0.3)
def robe(name, rgb):
    r = np.array(rgb); return material("Robe_" + name, rgb, 0.92, 0.15, grain(11, r * 0.6, r * 1.25, 0.35, (1, 1, 1), 10), sheen=0.25)

# ---------------------------------------------------------------- simple solids
def box(name, size, loc, c, mat, bevel=0.03, rot=0):
    x, y, z = (s / 2 for s in size)
    o = mesh(name, [(a * x, b * y, d * z) for a in (-1, 1) for b in (-1, 1) for d in (-1, 1)], [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)], c, mat)
    o.location, o.rotation_euler[2] = loc, rot
    if bevel:
        b = o.modifiers.new("Bevel", "BEVEL"); b.width, b.segments = bevel, 2
        o.modifiers.new("WN", "WEIGHTED_NORMAL"); o.data.shade_smooth()
    return o
def lathe(name, prof, loc, c, mat, seg=72, wob=0.0, seed=0):
    v, f, n = [], [], len(prof)
    for i in range(seg):
        a = 2 * math.pi * i / seg
        for r, z in prof:
            k = 1 + wob * noise.noise(Vector((math.cos(a) * 1.3 + seed * 7, math.sin(a) * 1.3, z * 2)))
            v.append((r * k * math.cos(a), r * k * math.sin(a), z * (1 + wob * 0.5 * noise.noise(Vector((math.cos(a) + seed * 3, math.sin(a), 4))))))
        for j in range(n - 1): f.append((i * n + j, ((i + 1) % seg) * n + j, ((i + 1) % seg) * n + j + 1, i * n + j + 1))
    o = mesh(name, v, f, c, mat, True); o.location = loc; return o

# ---------------------------------------------------------------- hall, table
random.seed(4)
for i in range(-7, 8):
    y = -6.0
    while y < 24:
        L = random.uniform(6, 10); box("SM_Floor", (1.44, L - 0.03, 0.2), (i * 1.48, y + L / 2, -0.1 - random.uniform(0, 0.02)), "Hall", WOOD_F, 0.025); y += L
for s in (-1, 1):
    for y in (-1.5, 5.6, 12.7, 19.2):
        lathe("SM_Post", [(0, 0), (0.95, 0), (0.95, 0.35), (0.72, 0.5), (0.62, 0.7), (0.60, 9), (0.0, 9)], (s * 7.6, y, 0), "Hall", WOOD_P, 40)
    box("SM_Beam", (0.8, 26, 1.0), (s * 7.6, 8, 8.6), "Hall", WOOD_P, 0.06)
    box("SM_Wall", (0.3, 28, 10), (s * 10.6, 8, 5), "Hall", WOOD_P, 0)
for y in (5.6, 12.7, 19.2): box("SM_Cross", (16, 0.7, 0.9), (0, y, 8.1), "Hall", WOOD_P, 0.06)
# the closed lattice door behind the host, night behind the paper
paper = bpy.data.materials.new("MAT_NightPaper"); paper.use_nodes = True
s = next(n for n in paper.node_tree.nodes if n.type == "BSDF_PRINCIPLED"); s.inputs["Base Color"].default_value = (0.25, 0.25, 0.24, 1); s.inputs["Roughness"].default_value = 0.9
s.inputs["Emission Color"].default_value = (0.16, 0.27, 0.45, 1); s.inputs["Emission Strength"].default_value = 0.045
box("SM_Paper", (9.2, 0.03, 7.4), (0, 19.55, 4.0), "Hall", paper, 0)
for i in range(13): box("SM_LatticeV", (0.10 if i % 3 else 0.26, 0.16, 7.4), (-4.6 + i * 0.767, 19.42, 4.0), "Hall", WOOD_P, 0.01)
for i in range(9): box("SM_LatticeH", (9.3, 0.13, 0.10 if i % 4 else 0.24), (0, 19.44, 0.35 + i * 0.92), "Hall", WOOD_P, 0.01)
for s in (-1, 1): box("SM_BackWall", (6.2, 0.4, 10), (s * 7.75, 19.6, 5), "Hall", WOOD_P, 0)
TOP, T_Y0, T_Y1 = 1.15, 0.85, 12.9
for i, w in enumerate((0.98, 1.06, 1.0)):
    box("SM_Plank", (w - 0.018, T_Y1 - T_Y0 + (0.06, -0.05, 0.03)[i], 0.2), (-1.03 + i * 1.03, (T_Y0 + T_Y1) / 2, TOP - 0.1 + (0.0, 0.007, -0.006)[i]), "Table", WOOD_T, 0.035)
for y in (2.0, 6.9, 11.8):
    box("SM_Trestle", (2.7, 0.28, 0.24), (0, y, TOP - 0.32), "Table", WOOD_T); box("SM_Leg", (2.2, 0.22, 0.75), (0, y, 0.38), "Table", WOOD_T)
bowl_prof = [(0, 0.07), (0.17, 0.07), (0.19, 0.0), (0.24, 0.0), (0.25, 0.08), (0.38, 0.17), (0.475, 0.32), (0.505, 0.45), (0.49, 0.475), (0.46, 0.455), (0.43, 0.33), (0.34, 0.2), (0.15, 0.13), (0, 0.125)]
def bowl(i, x, y):
    lathe("SM_Bowl_%d" % i, bowl_prof, (x, y, TOP), "Table", CLAY, 72, 0.07, i)
    lathe("SM_Soup_%d" % i, [(0, 0.365), (0.30, 0.365), (0.445, 0.372)], (x, y, TOP), "Table", SOUP, 48)
    # a spoon beside it
    sx = x + 0.68 * (1 if y < 3 else 0); sy = y + (0 if y < 3 else -0.72)
    o = box("SM_Spoon", (0.055, 0.72, 0.035), (sx, sy, TOP + 0.03), "Table", WOOD_P, 0.015, 0.1 if y < 3 else math.pi / 2 + 0.08 * i)
SEAT_Y = (4.3, 7.5, 10.7)
bowl(0, 0.0, 2.15)
n = 1
for x in (-0.95, 0.95):
    for y in SEAT_Y: bowl(n, x, y); n += 1
lathe("SM_Pot", [(0, 0), (0.42, 0), (0.62, 0.16), (0.70, 0.42), (0.64, 0.66), (0.60, 0.70), (0.63, 0.74), (0.57, 0.74), (0.55, 0.66), (0.60, 0.42), (0.4, 0.12), (0, 0.1)], (0.05, 12.1, TOP), "Table", IRON, 72, 0.02)
lathe("SM_PotSoup", [(0, 0.56), (0.57, 0.56)], (0.05, 12.1, TOP), "Table", SOUP, 48)

# ---------------------------------------------------------------- lamps
glow = bpy.data.materials.new("MAT_LampPaper"); glow.use_nodes = True; t = glow.node_tree
s = next(n for n in t.nodes if n.type == "BSDF_PRINCIPLED"); s.inputs["Base Color"].default_value = (0.8, 0.62, 0.40, 1); s.inputs["Roughness"].default_value = 0.9
gc, gx, gr, gm = t.nodes.new("ShaderNodeTexCoord"), t.nodes.new("ShaderNodeSeparateXYZ"), t.nodes.new("ShaderNodeValToRGB"), t.nodes.new("ShaderNodeMath")
t.links.new(gc.outputs["Generated"], gx.inputs[0]); t.links.new(gx.outputs[2], gr.inputs[0])
e = gr.color_ramp.elements; e[0].color, e[1].color = (1.0, 0.36, 0.085, 1), (0.42, 0.10, 0.018, 1); k = gr.color_ramp.elements.new(0.35); k.color = (1.0, 0.47, 0.14, 1)
t.links.new(gr.outputs[0], s.inputs["Emission Color"]); s.inputs["Emission Strength"].default_value = 3.0
def lamp(name, x, y, power, h=1.25, z=0.0):
    box("SM_LampPaper", (0.62, 0.62, h - 0.24), (x, y, z + 0.14 + (h - 0.24) / 2), "Lamps", glow, 0)
    for a in (-1, 1):
        for b in (-1, 1): box("SM_LampPost", (0.06, 0.06, h), (x + a * 0.34, y + b * 0.34, z + h / 2), "Lamps", WOOD_P, 0.01)
        for q in (0.12, h - 0.07):
            box("SM_LampRail", (0.72, 0.05, 0.06), (x, y + a * 0.34, z + q), "Lamps", WOOD_P, 0.01); box("SM_LampRail", (0.05, 0.72, 0.06), (x + a * 0.34, y, z + q), "Lamps", WOOD_P, 0.01)
    L = bpy.data.lights.new("LGT_" + name, "POINT"); L.energy, L.color, L.shadow_soft_size = power, (1.0, 0.50, 0.19), 0.34
    o = bpy.data.objects.new("LGT_" + name, L); o.location = (x, y, z + h * 0.62); o.visible_camera = False; COL["Lamps"].objects.link(o)
    return o

# ---------------------------------------------------------------- guests
def ball(p, r):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=12, radius=1, location=p); o = bpy.context.active_object
    o.scale = r if hasattr(r, "__len__") else (r, r, r); return o
def tube(a, b, ra, rb):
    a, b = Vector(a), Vector(b); n = max(2, int((b - a).length / (0.35 * min(ra, rb))) + 1)
    return [ball(a.lerp(b, i / (n - 1)), ra + (rb - ra) * i / (n - 1)) for i in range(n)]
def fuse(parts, name, voxel, smooth):
    bpy.ops.object.select_all(action="DESELECT")
    for p in parts: p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]; bpy.ops.object.join(); o = bpy.context.active_object; o.name = name
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    r = o.modifiers.new("Remesh", "REMESH"); r.mode, r.voxel_size = "VOXEL", voxel
    q = o.modifiers.new("Smooth", "SMOOTH"); q.iterations, q.factor = smooth, 0.5
    bake(o); o.data.shade_smooth(); return put(o, "Guests")
def body(g, grow):
    """a person kneeling on their heels, facing +y; grow 0 is the person, more is the robe before it falls"""
    k, w, hun, lean, d = g["tall"], g["wide"], g["hunch"], g["lean"], g["deep"]
    hip = Vector((0, -0.35, 0.95)); up = Vector((0, math.sin(lean), math.cos(lean)))
    chest = hip + up * 1.15 * k; sh = chest + up * 0.52 * k + Vector((0, 0.42 * hun, -0.18 * hun)); neck = sh + Vector((0, 0.16 + 0.2 * hun, 0.32 - 0.12 * hun))
    P = []
    for q in np.linspace(0, 1, 7):
        c = hip.lerp(sh, q); back = -0.30 * hun * math.sin(math.pi * min(1, q * 1.05)); wx = w * (0.62 + 0.30 * q) if q < 0.9 else w * 0.80
        P.append(ball(c + Vector((0, back, 0)), (wx * 0.82 + grow, 0.50 * d + grow, 0.44 * k + grow)))
    for s in (-1, 1):
        S, E, W = sh + Vector((s * w * 0.95, -0.02, -0.12)), hip + Vector((s * (w * 1.12 + 0.12), 0.35 + 0.3 * hun, 0.72 * k)), Vector((s * 0.34, 1.12, 1.12))
        P += tube(S, E, 0.27 * d + grow, 0.23 * d + grow * 1.2) + tube(E, W, 0.22 * d + grow * 1.2, 0.17 + grow * 2.3)
        P += tube(hip + Vector((s * 0.36, 0, -0.25)), Vector((s * 0.55 * max(w, 0.85), 1.45, 0.42)), 0.42 * d + grow * 0.6, 0.36 + grow * 0.6)
        P += tube(Vector((s * 0.45, 1.35, 0.28)), Vector((s * 0.4, -0.9, 0.24)), 0.24 + grow * 0.5, 0.22 + grow * 0.5)
        P += tube(sh + Vector((0, 0, 0.02)), S, 0.24 + grow * 0.7, 0.26 * d + grow * 0.7)
    P += tube(sh, neck, 0.22 + grow * 0.4, 0.20 + grow * 0.3)
    return P, neck
def cloth(o, grow, pin=None, frames=60, bend=0.6):
    m = o.modifiers.new("Cloth", "CLOTH"); q = m.settings
    q.quality, q.mass, q.air_damping = 8, 0.35, 1.5
    q.tension_stiffness = q.compression_stiffness = 14; q.shear_stiffness = 6; q.bending_stiffness = bend
    q.shrink_min = -grow; q.effector_weights.gravity = 1
    if pin: q.vertex_group_mass = pin; q.pin_stiffness = 1
    c = m.collision_settings; c.use_collision, c.collision_quality, c.distance_min = True, 4, 0.02; c.use_self_collision, c.self_distance_min = True, 0.02; c.friction = 12
    m.point_cache.frame_start, m.point_cache.frame_end = 1, frames
    for f in range(1, frames + 1): sc.frame_set(f)
    bake(o); sc.frame_set(1)
def solid(o, fr=10, th=0.02):
    c = o.modifiers.new("Collision", "COLLISION"); o.collision.thickness_outer = th; o.collision.cloth_friction = fr
sc.gravity = (0, 0, -30)
floor = box("COL_floor", (30, 40, 1), (0, 0, -0.5), "Guests", None, 0); solid(floor)
G = {  # tall, wide, deep: build; hunch, lean, bow: how he sits; colour close together, one order's cloth
    "Voss":    dict(tall=1.03, wide=0.72, deep=0.84, hunch=0.05, lean=0.02, bow=18, hood=(0.50, 0.62, 0.66), seat=(-1, 0), rgb=(0.045, 0.040, 0.036), yaw=14),
    "Cairn":   dict(tall=1.32, wide=1.25, deep=1.32, hunch=0.25, lean=0.10, bow=30, hood=(0.62, 0.72, 0.74), seat=(-1, 1), rgb=(0.050, 0.036, 0.024), yaw=8),
    "Drust":   dict(tall=0.86, wide=1.22, deep=1.18, hunch=1.05, lean=0.30, bow=38, hood=(0.60, 0.70, 0.64), seat=(-1, 2), rgb=(0.040, 0.034, 0.030), yaw=0),
    "Bulwark": dict(tall=1.06, wide=1.18, deep=1.28, hunch=0.15, lean=0.06, bow=22, hood=(0.60, 0.66, 0.62), seat=(1, 0), rgb=(0.046, 0.030, 0.024), yaw=14),
    "Hester":  dict(tall=0.90, wide=0.60, deep=0.74, hunch=0.10, lean=0.08, bow=28, hood=(0.49, 0.62, 0.74), seat=(1, 1), rgb=(0.056, 0.048, 0.044), yaw=8),
    "Skarn":   dict(tall=1.27, wide=0.66, deep=0.72, hunch=0.0, lean=-0.02, bow=12, hood=(0.46, 0.58, 0.78), seat=(1, 2), rgb=(0.036, 0.036, 0.040), yaw=0),
}
def guest(name, g):
    P, neck = body(g, 0.0); man = fuse(P, "Body_" + name, 0.09, 4); solid(man)
    P, _ = body(g, 0.13); rob = fuse(P, "SM_Robe_" + name, 0.075, 3)
    cloth(rob, 0.09, frames=45); solid(rob)
    hc = neck + Vector((0, 0.10, 0.36)); hx, hy, hz = g["hood"]
    head = fuse([ball(hc, (0.36, 0.43, 0.50)), ball(hc + Vector((0, 0.30, -0.26)), (0.21, 0.20, 0.22)), ball(hc + Vector((0, 0.44, -0.04)), (0.07, 0.12, 0.13))], "SM_Head_" + name, 0.05, 2)
    R = Matrix.Translation(neck) @ Matrix.Rotation(-math.radians(g["bow"]), 4, "X") @ Matrix.Translation(-neck)
    head.data.transform(R); solid(head); head.data.materials.append(SKIN)
    # hood: a shell round the head that runs down into a collar over the shoulders, open in front
    seg, rows = 96, 60; V, F = [], []
    wide = g["wide"]
    for j in range(rows + 1):
        q = j / rows
        for i in range(seg):
            a = 2 * math.pi * i / seg - math.pi / 2  # i = 0 is the back
            if q < 0.62:
                th = q / 0.62 * math.pi * 0.74; r, z = math.sin(th), math.cos(th)
                p = Vector((hx * r * math.cos(a), hy * r * math.sin(a) + 0.02, hz * z))
                p.y += 0.20 * max(0, math.sin(a)) * r; p = R @ (hc + p)
            else:
                u = (q - 0.62) / 0.38; th = math.pi * 0.74; r = math.sin(th)
                p0 = R @ (hc + Vector((hx * r * math.cos(a), hy * r * math.sin(a) + 0.20 * max(0, math.sin(a)) * r, hz * math.cos(th))))
                p1 = Vector((math.cos(a) * (wide * 1.08 + 0.30), neck.y - 0.12 + math.sin(a) * (0.62 * g["deep"] + 0.30), neck.z - 0.42))
                p = p0.lerp(p1, u); p.z += 0.10 * math.sin(math.pi * u)
            V.append(p)
        if j:
            for i in range(seg):
                a = 2 * math.pi * (i + 0.5) / seg - math.pi / 2; front = math.sin(a); mid = (j - 0.5) / rows
                if front > 0.70 - 0.25 * math.sin(math.pi * min(1, max(0, (mid - 0.16) / 0.42))) and 0.17 < mid < 0.60: continue
                F.append(((j - 1) * seg + i, (j - 1) * seg + (i + 1) % seg, j * seg + (i + 1) % seg, j * seg + i))
    hood = mesh("SM_Hood_" + name, V, F, "Guests", None, True)
    only(hood); bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.remove_doubles(threshold=0.004); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.mesh.delete_loose(); bpy.ops.object.mode_set(mode="OBJECT")
    pin = hood.vertex_groups.new(name="PIN"); top = (R @ (hc + Vector((0, 0, hz)))).z
    for v in hood.data.vertices:
        d = top - v.co.z
        if d < 0.16: pin.add([v.index], 1.0, "REPLACE")
    # the front rim is a stiff hem, so the opening keeps its shape
    import bmesh
    bm = bmesh.new(); bm.from_mesh(hood.data); rim = [v.index for v in bm.verts if v.is_boundary and v.co.z > neck.z - 0.1]; bm.free()
    pin.add(rim, 0.55, "REPLACE")
    cloth(hood, 0.07, "PIN", 40)
    M = robe(name, g["rgb"])
    for o, th in ((rob, 0.0), (hood, 0.045)):
        o.data.materials.clear(); o.data.materials.append(M)
        if th: q = o.modifiers.new("Solid", "SOLIDIFY"); q.thickness, q.offset = th, 0
        q = o.modifiers.new("Subdiv", "SUBSURF"); q.levels = q.render_levels = 1; o.data.shade_smooth()
    for o in (man, rob, head):
        c = o.modifiers.get("Collision");  c and o.modifiers.remove(c)
    man.hide_render = True
    side, row = g["seat"]
    X = Matrix.Translation((side * 2.95, SEAT_Y[row], 0.16)) @ Matrix.Rotation(math.radians(side * (90 + g["yaw"])), 4, "Z")  # to the table, turned a little to us
    e = bpy.data.objects.new("GST_" + name, None); COL["Guests"].objects.link(e)
    for o in (man, rob, head, hood): o.parent = e
    e.matrix_world = X
    cz = [X @ v.co for v in hood.data.vertices]
    say(name, "verts", len(rob.data.vertices), len(hood.data.vertices), "crown z %.2f" % max(p.z for p in cz))
    c = lathe("SM_Cushion_" + name, [(0, 0), (0.95, 0), (1.12, 0.06), (1.16, 0.12), (1.08, 0.18), (0.8, 0.2), (0, 0.19)], (side * 2.95, SEAT_Y[row], 0), "Guests", MAT_CUSH, 64, 0.05, row)
    lamp(name, side * 5.0, SEAT_Y[row] + 0.75, 230)
    return e, X
seats = {}
for n, g in G.items():
    seats[n] = guest(n, g)
    for o in COL["Guests"].objects:  # the finished ones must not touch the next one
        c = o.modifiers.get("Collision")
        if c and o is not floor: o.modifiers.remove(c)
floor.hide_render = True

# ---------------------------------------------------------------- Anselm, his own game body
before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath="Shen_P1_Game.glb"); new = set(bpy.data.objects) - before
arm = next(o for o in new if o.type == "ARMATURE"); PB = arm.pose.bones
AW = arm.matrix_world.copy(); REST = {b.name: AW @ b.bone.matrix_local for b in PB}
g2b = lambda x, y, z: Vector((x, -z, y))
def move(names, M):
    for b in PB:
        if any(b.name.startswith(n) for n in names): b.matrix = AW.inverted() @ M @ REST[b.name]
def swing(a, b, about): return Matrix.Translation(about) @ (a.normalized().rotation_difference(b.normalized())).to_matrix().to_4x4() @ Matrix.Translation(-about)
S, E, W = (REST["Sk_Right" + n].translation.copy() for n in ("UpperArm", "LowerArm", "Hand"))
goal = g2b(0.30, 0.22, -0.98); l1, l2 = (E - S).length, (W - E).length; d = goal - S; D = min(d.length, l1 + l2 - 0.02); dn = d.normalized()
aa = math.acos((l1 * l1 + D * D - l2 * l2) / (2 * l1 * D)); pole = g2b(1, -0.5, 0.25); pole = (pole - dn * pole.dot(dn)).normalized()
E2 = S + dn * l1 * math.cos(aa) + pole * l1 * math.sin(aa); W2 = S + dn * D
M1 = swing(E - S, E2 - S, S); M2 = Matrix.Translation(E2 - E) @ swing(W - E, W2 - E2, E)
move(["Sk_RightUpperArm", "Cl_RSleeve"], M1); move(["Sk_RightLowerArm", "Sk_RightHand"], M2)
nk = g2b(-0.12, 1.65, -0.10); bow = Matrix.Translation(nk) @ Matrix.Rotation(-math.radians(13), 4, "X") @ Matrix.Translation(-nk)
move(["Sk_Head", "Cl_Hair", "Cl_Beard"], bow)
host = bpy.data.objects.new("HOST", None); COL["Host"].objects.link(host)
for o in new:
    put(o, "Host")
    if o.parent is None: o.parent = host
K = 1.12; host.scale = (K, K, K); host.location = (0, 14.5, 3.19 * K); host.rotation_euler[2] = math.pi
lamp("Host", 1.75, 13.2, 330, 1.35)
fl = bpy.data.lights.new("LGT_HostFace", "POINT"); fl.energy, fl.color, fl.shadow_soft_size = 90, (1.0, 0.52, 0.22), 0.3
o = bpy.data.objects.new("LGT_HostFace", fl); o.location = (0.5, 12.2, 2.3); o.visible_camera = False; COL["Lamps"].objects.link(o)  # the glow off the table
lamp("Ours", 1.9, -1.9, 120)

# ---------------------------------------------------------------- steam
def steam(x, y, z, h, r, den):
    o = lathe("VOL_Steam", [(0, 0), (r * 0.8, 0), (r, h * 0.5), (r * 0.8, h), (0, h)], (x, y, z), "Table", None, 24)
    m = bpy.data.materials.new("MAT_Steam"); m.use_nodes = True; t = m.node_tree; N, L = t.nodes.new, t.links.new
    for n in [n for n in t.nodes if n.type == "BSDF_PRINCIPLED"]: t.nodes.remove(n)
    out = next(n for n in t.nodes if n.type == "OUTPUT_MATERIAL"); v, no, co, mp, ra, mu, sx, fa, gr = N("ShaderNodeVolumePrincipled"), N("ShaderNodeTexNoise"), N("ShaderNodeTexCoord"), N("ShaderNodeMapping"), N("ShaderNodeValToRGB"), N("ShaderNodeMath"), N("ShaderNodeSeparateXYZ"), N("ShaderNodeValToRGB"), N("ShaderNodeMath")
    L(co.outputs["Object"], mp.inputs[0]); mp.inputs["Scale"].default_value = (2.2, 2.2, 0.9); mp.inputs["Location"].default_value = (x * 3, y, 0); L(mp.outputs[0], no.inputs["Vector"]); no.inputs["Scale"].default_value = 1.6; no.inputs["Distortion"].default_value = 1.4; no.inputs["Detail"].default_value = 3
    L(no.outputs["Fac"], ra.inputs[0]); ra.color_ramp.elements[0].position, ra.color_ramp.elements[1].position = 0.50, 0.72
    L(co.outputs["Generated"], sx.inputs[0]); L(sx.outputs[2], fa.inputs[0]); fa.color_ramp.elements[0].color, fa.color_ramp.elements[1].color = (1, 1, 1, 1), (0, 0, 0, 1)
    mu.operation = gr.operation = "MULTIPLY"; L(ra.outputs[0], mu.inputs[0]); L(fa.outputs[0], mu.inputs[1]); L(mu.outputs[0], gr.inputs[0]); gr.inputs[1].default_value = den; L(gr.outputs[0], v.inputs["Density"])
    v.inputs["Color"].default_value = (0.9, 0.9, 0.9, 1); v.inputs["Anisotropy"].default_value = 0.5; L(v.outputs[0], out.inputs["Volume"]); o.data.materials.clear(); o.data.materials.append(m)
steam(0, 2.15, TOP + 0.36, 1.5, 0.40, 0.7)
for x in (-0.95, 0.95):
    for y in SEAT_Y: steam(x, y, TOP + 0.36, 1.3, 0.38, 0.9)
steam(0.05, 12.1, TOP + 0.55, 2.0, 0.55, 0.9)

# ---------------------------------------------------------------- camera, picture
def camera(name, eye, look, fov):
    c = bpy.data.cameras.new(name); c.sensor_fit = "HORIZONTAL"; c.angle = math.radians(fov); c.clip_end = 200
    o = bpy.data.objects.new(name, c); COL["Cameras"].objects.link(o); o.location = eye; o.rotation_euler = (Vector(look) - Vector(eye)).to_track_quat("-Z", "Y").to_euler(); return o
seat = camera("CAM_Seat7", (0, -0.7, 3.15), (0, 9, 2.55), 78)
seat.data.dof.use_dof = True; seat.data.dof.focus_distance = 11; seat.data.dof.aperture_fstop = 2.8 * 0.3  # one unit is a stud, 0.28 m
w = bpy.data.worlds.new("Night"); sc.world = w; w.use_nodes = True
bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND"); bg.inputs[0].default_value = (0.02, 0.03, 0.05, 1); bg.inputs[1].default_value = 0.05
sc.render.engine = "CYCLES"; c = sc.cycles; c.samples, c.use_adaptive_sampling, c.adaptive_threshold = SAMPLES, True, 0.02
c.use_denoising = True; c.sample_clamp_indirect = 6; c.max_bounces, c.volume_bounces = 8, 1
sc.view_settings.view_transform = "AgX"; sc.view_settings.look = next((l.identifier for l in sc.view_settings.bl_rna.properties["look"].enum_items if "Medium High" in l.name), sc.view_settings.look)
sc.render.resolution_x, sc.render.resolution_y, sc.render.resolution_percentage = 1920, 1080, PCT
sc.render.image_settings.file_format = "PNG"
def shot(name, cam):
    sc.camera = cam; sc.render.filepath = os.path.abspath("out/" + name); bpy.ops.render.render(write_still=True); say("picture", name)
say("scene ready", dev); shot("seat7.png", seat)
if "look" in A:
    # the six and the host alone, in plain light, to judge the shapes
    for o in COL["Lamps"].objects: o.hide_render = True
    for n in ("Hall", "Table"):
        for o in COL[n].objects: o.hide_render = True
    bg.inputs[0].default_value = (0.5, 0.52, 0.55, 1); bg.inputs[1].default_value = 0.9; c.samples = 32
    L = bpy.data.lights.new("LGT_Look", "SUN"); L.energy, L.angle = 5, 0.1; o = bpy.data.objects.new("LGT_Look", L); o.rotation_euler = (0.7, -0.7, 0); COL["Cameras"].objects.link(o)
    sc.view_settings.exposure = 1.8; sc.render.resolution_x, sc.render.resolution_y, sc.render.resolution_percentage = 1800, 640, 100
    for i, (n, (e, X)) in enumerate(seats.items()): e.matrix_world = Matrix.Translation((i * 3.6 - 9, 40, 0.16)) @ Matrix.Rotation(math.radians(180 + 40), 4, "Z")
    shot("six_front.png", camera("CAM_Six", (0, 20, 3.0), (0, 40, 2.1), 58))
    for i, (n, (e, X)) in enumerate(seats.items()): e.matrix_world = Matrix.Translation((i * 3.6 - 9, 40, 0.16)) @ Matrix.Rotation(math.radians(-90), 4, "Z")
    shot("six_side.png", bpy.data.objects["CAM_Six"])
    sc.render.resolution_x, sc.render.resolution_y = 700, 1000
    shot("host.png", camera("CAM_Host", (0, 4.5, 4.4), (0, 14.5, 3.6), 32))
say("done")
