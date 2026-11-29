"""Procedural Frozen Waterfall Shrine. Blender Z up, front -Y, one unit per stud."""

from pathlib import Path

exec(compile((Path(__file__).resolve().parent / "frostmere_lib.py").read_text(encoding="utf-8"),
             "frostmere_lib.py", "exec"))

PREFIX = "Frostfall_"
TOWER = "Frost_BellTower_Iced"
SHRINE = "Frost_Waterfall_Shrine"
LANTERN = "Frost_StoneLantern"
STAIR = "Frost_Shrine_Stair"
ICE = ("Frost_IceCurtain_A", "Frost_IceCurtain_B", "Frost_IceCurtain_C")
PLATFORM = 4.5
N = 512
U, V = np.meshgrid(np.arange(N, dtype=np.float32) / N, np.arange(N, dtype=np.float32) / N)
UP_AXIS = Vector((0, 0, 1))


def enlarge(pixels):
    """Upsample the procedural fields with a wrapped bilinear filter before baking."""
    coords = np.arange(TEXTURE_SIZE, dtype=np.float32) * N / TEXTURE_SIZE
    ix = coords.astype(int)
    nxt = (ix + 1) % N
    w = (coords - ix).astype(np.float32)
    shape = (1, -1) + (1,) * (pixels.ndim - 2)
    horizontal = pixels[:, ix] * (1 - w.reshape(shape)) + pixels[:, nxt] * w.reshape(shape)
    shape = (-1, 1) + (1,) * (pixels.ndim - 2)
    return horizontal[ix] * (1 - w.reshape(shape)) + horizontal[nxt] * w.reshape(shape)


def make_mat(name, low, high, tone, relief, roughness, metal=None, double=False):
    t = np.clip(tone, 0, 1)[..., None]
    color = np.array(low, np.float32) * (1 - t) + np.array(high, np.float32) * t
    return mk(PREFIX + name, enlarge(color), enlarge(relief), enlarge(np.broadcast_to(roughness, (N, N))),
              k=22, metal=None if metal is None else enlarge(np.broadcast_to(metal, (N, N))), double=double)


def bake_ice():
    g = field(N, 2.4, 905, 4)
    flow = np.sin(TAU * (3 * U + 0.093 * g + 0.15 * np.sin(TAU * V)))
    core = np.clip((flow + 0.64) * 0.56, 0, 1)
    cracks = np.zeros_like(U)
    rng = np.random.default_rng(194)
    for u, v, length, bend in rng.uniform((0, 0, .025, -.31), (1, 1, .19, .33), (24, 4)):
        rise = (V - v + 0.5) % 1 - 0.5
        delta = (U - u + rise * bend + 0.014 * np.sin(rise * 31) + 0.5) % 1 - 0.5
        taper = np.clip(1 - abs(rise) / length, 0, 1)
        cracks = np.maximum(cracks, taper * np.exp(-abs(delta) / .0045))
        branch = abs(delta + .5 * (rise - length * .23))
        cracks = np.maximum(cracks, .45 * np.exp(-branch / .003) *
                            np.clip(1 - abs(rise - .58 * length) / (.35 * length), 0, 1))
    bubbles = np.zeros_like(U)
    for u, v, radius in rng.uniform((0, 0, .0025), (1, 1, .013), (105, 3)):
        dx = ((U - u + .5) % 1 - .5) / radius
        dy = ((V - v + .5) % 1 - .5) / (radius * 1.65)
        d = np.hypot(dx, dy)
        bubbles = np.maximum(bubbles, np.exp(-((d - .66) / .25) ** 2) * np.clip(.5 - .36 * dy, .12, .9))
    sparks = np.zeros_like(U)
    for u, v in ((.12,.19), (.51,.87), (.76,.47), (.27,.63), (.91,.074)):
        distance = abs(U-u) / .003 + abs(V-v) / .005
        sparks = np.maximum(sparks, np.clip(1-distance, 0, 1))
    depth = .2 + .54 * core + .05 * g + .28 * cracks + .28 * bubbles + .27 * sparks
    relief = .51 + .10 * core - .18 * cracks + .062 * bubbles
    make_mat("Ice", (.027, .13, .26), (.36, .68, .84), depth, relief, .235 + .17 * core)
    rime = make_mat("Rime", (.095, .28, .45), (.72, .87, .97),
                    .34 + .35 * core + .18 * cracks + .19 * bubbles, relief, .43)
    normal = next(n for n in rime.node_tree.nodes if n.type == "TEX_IMAGE" and n.image.name.endswith("_Normal"))
    normal.image = bpy.data.images[PREFIX + "Ice_Normal"]


def bake_materials():
    bake_ice()
    soft = field(N, 2.35, 910)
    medium = field(N, 1.88, 911)
    band = field(N, 2.1, 912, 7)
    veins = np.exp(-(np.sin(TAU * (U + V * 2 + .08 * soft)) / .16) ** 2)
    mica = np.zeros_like(U)
    for u, v in ((.17,.47), (.61,.24), (.88,.66)):
        distance = abs(U - u) / .004 + abs(V - v + (U-u)*.8) / .003
        mica = np.maximum(mica, np.clip(1-distance, 0, 1))
    make_mat("Slate", (.061, .072, .086), (.30, .34, .36), .43 + .095 * medium + .15 * veins + .23 * mica,
             .5 + .029 * medium + .023 * veins, .76)
    make_mat("Snow", (.55, .66, .80), (.94, .98, 1), .61 + .15 * soft,
             .52 + .024 * medium, .89)
    grain = np.sin(TAU * (U * 7 + .062 * band))
    worn = np.clip((soft - .45) / 2.4, 0, .6)
    make_mat("Lacquer", (.12, .015, .014), (.53, .044, .023), .67 + .09 * band + .04 * grain - .27 * worn,
             .48 + .023 * band + .010 * grain, .36 + .29 * worn)
    make_mat("Bronze", (.14, .077, .043), (.77, .43, .14), .51 + .17 * soft + .06 * band,
             .49 + .025 * medium, .37 + .08 * soft, metal=.68 - .09 * np.clip(soft, -1, 1))
    make_mat("Gilt", (.37, .19, .052), (.95, .63, .19), .70 + .10 * medium,
             .5 + .015 * band, .42, metal=.55)
    make_mat("Tile", (.029, .059, .072), (.105, .205, .23), .54 + .15 * band + .08 * soft,
             .53 + .031 * band, .64)
    weave = np.sin(TAU * U * 41) * np.sin(TAU * V * 43)
    make_mat("Silk", (.18, .012, .020), (.53, .040, .060), .66 + .13 * band + .035 * weave,
             .50 + .015 * weave, .74, double=True)
    ribs = .5 + .5 * np.cos(TAU * (V * 7 + band * .018))
    lamp = make_mat("Paper", (.72, .20, .023), (1, .68, .22), .83 - .27 * ribs + .11 * soft,
                    .49 + .036 * ribs, .65)
    nodes = lamp.node_tree.nodes
    bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
    color = next(n for n in nodes if n.type == "TEX_IMAGE" and n.image.name.endswith("_Color"))
    lamp.node_tree.links.new(color.outputs["Color"], bsdf.inputs["Emission Color"])
    bsdf.inputs["Emission Strength"].default_value = .72


def project_face(face, uv, tile, vertical=UP_AXIS):
    normal = face.normal
    axis = vertical - normal * vertical.dot(normal)
    if axis.length_squared < .02:
        axis = Vector((0, 1, 0)) - normal * normal.y
    axis.normalize()
    across = axis.cross(normal).normalized()
    for loop in face.loops:
        p = loop.vert.co
        loop[uv].uv = (p.dot(across) / tile + .177, p.dot(axis) / tile + .391)


def project(mesh, tile):
    mesh.normal_update()
    uv = mesh.loops.layers.uv.verify()
    for face in mesh.faces:
        project_face(face, uv, tile)


def parts(name, *specs):
    done(name, [(sub, mesh, PREFIX + mat, smooth) for sub, mesh, mat, smooth in specs])


def prism(mesh, profile, y0, y1, yaw=0):
    rot = Matrix.Rotation(yaw, 3, "Z")
    front, back = [[mesh.verts.new(rot @ Vector((x, y, z))) for x, z in profile] for y in (y0, y1)]
    mesh.faces.new(front[::-1])
    mesh.faces.new(back)
    for i in range(len(front)):
        j = (i + 1) % len(front)
        mesh.faces.new((front[i], front[j], back[j], back[i]))


def stroke(mesh, points, radii, sides=8):
    tube(mesh, [Vector(p) for p in points], radii, sides=sides, uvs=5)


def drift(mesh, center, radii, seed, detail=3):
    rock(mesh, center, radii, random.Random(seed), sub=detail, bottom=0,
         lump=.26, rough=.055, moss_bias=-1, S=max(radii) * 2.3)


def ice_finger(mesh, x, y, z, drop, width, rng, fan=1.0):
    dx, dy = rng.uniform(-.65, .65) * width, rng.uniform(-.48, .68) * width
    ring_radii = (width, .83 * width, .56 * width, .29 * width, .012 * width)
    points = [(x + dx * t * t, y + dy * t - fan * width * math.sin(math.pi * t) * .34, z - t * drop)
              for t in (0, .17, .49, .80, 1)]
    stroke(mesh, points, ring_radii, sides=rng.choice((7, 8, 9)))


def ice_section(u, t, width, depth, bow, phase):
    x = width * .5 * u * (.75 + .25 * t + .04 * math.sin(t * 3.7)) + bow * (1 - t) ** 2
    x += .12 * math.sin(8 * t + 11 * u + phase)
    wide = math.cos(u * 1.39)
    fold = (.48 * math.sin(u * 15.6 + phase + t * 1.6) +
            .24 * math.sin(u * 31 - phase + math.sin(t * 5)) + .11 * math.sin(u * 60 + t * 8))
    mid = depth * (-.28 * wide + .36 * t ** 6 + .40 * (1 - t) ** 3)
    mid += (.36 + .64 * wide) * fold * depth * .29
    thickness = depth * (.06 + .22 * t + .16 * math.sin(t * math.pi)) * (.35 + .65 * wide)
    return x, mid, thickness


def ice_sheet(mesh, width, depth, top_at, bottom_at, bow, phase, x0=0, y0=0, nx=40, nz=28):
    """Closed corrugated sheet. Glaze turns over the lip and thins toward the pendant tips."""
    front, back = [], []
    for j in range(nz + 1):
        t = j / nz
        for row in (front, back):
            row.append([])
        for i in range(nx + 1):
            u = i / nx * 2 - 1
            z = (1 - t) * bottom_at(u) + t * top_at(u)
            x, mid, thickness = ice_section(u, t, width, depth, bow, phase)
            front[j].append(mesh.verts.new((x+x0, y0+mid-thickness, z)))
            back[j].append(mesh.verts.new((x+x0, y0+mid+thickness, z + .16 * math.sin(math.pi * t))))
    # Unroll each corrugated row horizontally and use height for the flow direction.
    uv = mesh.loops.layers.uv.verify()
    coords = {}
    for sheet in (front, back):
        for row in sheet:
            arc = [0.]
            for a, b in zip(row, row[1:]):
                arc.append(arc[-1] + math.hypot(b.co.x - a.co.x, b.co.y - a.co.y))
            for v, distance in zip(row, arc):
                coords[v] = ((distance - arc[-1]/2 + x0) / 21 + phase, v.co.z / 21)
    edges = []
    for j in range(nz):
        for i in range(nx):
            faces = (mesh.faces.new((front[j][i], front[j][i+1], front[j+1][i+1], front[j+1][i])),
                     mesh.faces.new((back[j][i+1], back[j][i], back[j+1][i], back[j+1][i+1])))
            for face in faces:
                for loop in face.loops:
                    loop[uv].uv = coords[loop.vert]
        for i in (0, nx):
            edges.append(mesh.faces.new((front[j][i], front[j+1][i], back[j+1][i], back[j][i])))
    for j in (0, nz):
        for i in range(nx):
            edges.append(mesh.faces.new((front[j][i], back[j][i], back[j][i+1], front[j][i+1])))
    for face in edges:
        face.normal_update()
        project_face(face, uv, 21)


# Each outline describes the bed of a different course of water, from a broad shelf to a narrow spill.
CURTAINS = (
    (89, 54, 12, -5.0, ((-.43, .52, .46, .70, -2.1), (.45, .46, .58, .57, -2.0))),
    (73, 32, 8, 5.8, ((.34, .53, .55, .36, 5.8),)),
    (96, 43, 11, -10.2, ((-.67, .39, .64, .72, -.9), (.01, .50, .50, .45, -6.2), (.56, .29, .42, .60, -4.8))),
)


def curtain(index):
    height, width, depth, bow, layers = CURTAINS[index]
    rng = random.Random(531 + index)
    core, veil, needles, snow = (bmesh.new() for _ in range(4))
    phase = .9 + index * 1.67
    def crown(u):
        return height - (2.4 + index) * (abs(u) ** 1.6) + 1.3 * math.sin(u * 5 + phase) + .55 * math.sin(u * 12 - phase)
    def foot(u):
        notch = math.exp(-((u + (.40, -.63, .77)[index]) / (.32, .42, .48)[index]) ** 2)
        return 3.0 + (21, 32, 40)[index] * notch + 5.7 * (1 + math.sin(5.8 * u + phase)) + 3 * math.sin(19 * u + .6)
    ice_sheet(core, width, depth, crown, foot, bow, phase, nx=48)
    for k, (offset, size, high, low, sweep) in enumerate(layers):
        center = offset * width / 2
        layer_phase = phase + k * 1.9
        def top(u):
            top_fraction = high + .16 + .27 * max(0, 1 - abs(u) ** 1.6)
            return height * min(.94, top_fraction) + 1.7 * math.sin(7 * u + layer_phase)
        def bottom(u):
            return height * (.06 + low * (.26 + .51 * abs(u) ** 1.9)) + 3.7 * math.sin(8 * u + layer_phase)
        ice_sheet(veil, width * size, depth * .58, top, bottom, sweep, layer_phase, x0=center,
                  y0=-depth * (.36 + .06 * k), nx=32, nz=22)
        for _ in range(7 + k * 2):
            u = rng.uniform(-.98, .98)
            t = rng.uniform(.035, .12)
            z = bottom(u) * (1-t) + top(u) * t
            x, mid, thickness = ice_section(u, t, width*size, depth*.58, sweep, layer_phase)
            ice_finger(needles, center+x, -depth*(.36+.06*k)+mid-thickness,
                       z, min(z - .18, rng.uniform(2.5, 16)), rng.uniform(.25, .93), rng)
    for _ in range((35, 23, 31)[index]):
        u = rng.uniform(-.99, .99)
        t = rng.uniform(.86, .985)
        z = crown(u)*t + foot(u)*(1-t)
        x, mid, thickness = ice_section(u, t, width, depth, bow, phase)
        ice_finger(needles, x, mid-thickness+rng.uniform(-.33,.65),
                   z, rng.uniform(2.5, 14) + (rng.uniform(4, 15) if rng.random() < .19 else 0),
                   rng.uniform(.18, .96), rng)
    for _ in range((16, 11, 15)[index]):
        u = rng.uniform(-.97, .97)
        z = foot(u) + rng.uniform(1, 2.4)
        x, mid, thickness = ice_section(u, .025, width, depth, bow, phase)
        ice_finger(needles, x, mid-thickness, z,
                   min(z - .14, rng.uniform(3, 19)), rng.uniform(.28, 1.13), rng)
    spans = (((-.98,-.43), (-.21,.36), (.49,.97)),
             ((-.96,-.28), (-.11,.83)),
             ((-.98,-.71), (-.62,.04), (.17,.58), (.64,.97)))[index]
    for left, right in spans:
        def edge_snow(u, t, _side):
            feather = max(0.0, math.sin(math.pi * (u-left)/(right-left))) ** .47
            crossfall = t*t
            x, mid, thickness = ice_section(u, 1, width, depth, bow, phase)
            y = mid + thickness*(.98-crossfall*(1.87+.18*feather))
            z = crown(u) + .10 + feather*(.30 + (1-crossfall)*.53)
            z -= feather * .30 * max(0, math.sin(u*18+phase)) * crossfall
            return x, y, z
        roof_surface(snow, edge_snow, 0, np.linspace(left,right,21), np.linspace(0,1,8), thickness=.42)
    for mesh, tile in ((needles, 10), (snow, 11)):
        project(mesh, tile)
    parts(ICE[index], ("DeepFlow", core, "Ice", True), ("Veils", veil, "Rime", True),
          ("Icicles", needles, "Rime", True), ("SnowLip", snow, "Snow", True))


def arch_stones(mesh, yaw, y, spring, radius, thick, depth, count=13):
    for k in range(count):
        a0, a1 = math.pi * (k + .025) / count, math.pi * (k + .975) / count
        r = radius + thick * (1.18 if k == count // 2 else 1)
        profile = [(s * math.cos(a), spring + s * math.sin(a))
                   for s, a in ((radius, a0), (r, a0), (r, a1), (radius, a1))]
        prism(mesh, profile, y - depth / 2, y + depth / 2, yaw)


def arch_spandrel(mesh, yaw, y, spring, radius, wall_top, half_width):
    profile = [(-half_width, spring), (-radius, spring)]
    profile.extend((radius * math.cos(a), spring + radius * math.sin(a)) for a in np.linspace(math.pi, 0, 19)[1:])
    profile.extend(((half_width, spring), (half_width, wall_top), (-half_width, wall_top)))
    prism(mesh, profile, y - 1.25, y + 1.25, yaw)


def masonry_course(mesh, y, width, z, height, count, yaw, rng, depth=2.2):
    edges = [-width / 2] + [width * (i / count - .5) + rng.uniform(-.6, .6) for i in range(1, count)] + [width / 2]
    for lo, hi in zip(edges, edges[1:]):
        x = (lo + hi) / 2
        bx(mesh, x * math.cos(yaw) - y * math.sin(yaw), x * math.sin(yaw) + y * math.cos(yaw),
           z, hi - lo - .055, depth + rng.uniform(-.10, .12), height, rz=yaw,
           bev=rng.uniform(.11, .28), jag=rng.uniform(.015, .08), uvs=9)


def roof_surface(mesh, point, side, xs, ts, thickness=.28):
    lower, upper = [], []
    for t in ts:
        row = [point(x, t, side) for x in xs]
        upper.append([mesh.verts.new(p) for p in row])
        lower.append([mesh.verts.new((x, y, z - thickness)) for x, y, z in row])
    for j in range(len(ts) - 1):
        for i in range(len(xs) - 1):
            for ring in (upper, lower):
                mesh.faces.new((ring[j][i], ring[j][i+1], ring[j+1][i+1], ring[j+1][i]))
        for i in (0, len(xs)-1):
            mesh.faces.new((upper[j][i], upper[j+1][i], lower[j+1][i], lower[j][i]))
    for j in (0, len(ts)-1):
        for i in range(len(xs)-1):
            mesh.faces.new((upper[j][i], lower[j][i], lower[j][i+1], upper[j][i+1]))


def tower():
    base, shaft, louvres, cap, bell, glaze, ice, rime = (bmesh.new() for _ in range(8))
    rr = random.Random(934)
    for z, w, h in ((0, 31, 1.7), (1.7, 29.8, 1.2), (2.9, 27.1, 2.2), (5.1, 28.0, .72), (37, 25.0, .9),
                    (37.9, 27.3, 1.05), (39, 25.8, 1.0), (66.1, 24.0, 1.2), (67.3, 27.5, 1.3),
                    (68.6, 29.4, .85), (69.45, 28.1, .9)):
        bx(base, 0, 0, z, w, w, h, bev=min(.36, h * .18), uvs=8)
    for side in range(4):
        yaw = side * TAU / 4
        for i in range(11):
            z = 5.82 + i * 2.83
            w = 23.6 - .115 * i
            if side == 0 and i < 4:
                for x in (-7.8, 7.8):
                    bx(shaft, x, -w * .5 + 1.1, z, 7.2, 2.5, 2.76, bev=.14)
            else:
                masonry_course(shaft, -w / 2 + 1.0, w - 1.7, z, 2.78, 5 + i % 2, yaw, rr)
        for x in (-3.8, 3.8):
            if side == 0:
                bx(shaft, x, -10.9, 5.83, 1.0, 3.1, 8.5, bev=.17)
        if side == 0:
            arch_stones(shaft, 0, -11.65, 12.4, 3.6, 1.07, 1.55, count=11)
            bx(shaft, 0, -8.45, 5.83, 10, 1, 14.6, bev=.14)
        for j in range(6):
            for x in (-8.2, 8.2):
                y = -9.67
                bx(louvres, x * math.cos(yaw) - y * math.sin(yaw), x * math.sin(yaw) + y * math.cos(yaw),
                   40 + j * 2.5, 5.0, 3.2, 2.46, rz=yaw, bev=.21, jag=.12)
        arch_spandrel(louvres, yaw, -9.7, 55, 5.85, 66.25, 10.75)
        arch_stones(louvres, yaw, -11.25, 55, 5.83, 1.05, 1.34)
        masonry_course(louvres, -10.8, 23.0, 39.95, 1.12, 7, yaw, rr, depth=1.5)
        for i in range(7):
            x, y = -11.3 + i * 3.76, -12.3
            bx(louvres, x * math.cos(yaw) - y * math.sin(yaw), x * math.sin(yaw) + y * math.cos(yaw),
               65.15, 1.35, 2.4, 2.05, rz=yaw, bev=.18)
        if side != 0:
            for i in range(4):
                xz = [(-5.65, 43 + 2.8*i), (5.65, 43 + 2.8*i), (5.65, 44 + 2.8*i), (-5.65, 44 + 2.8*i)]
                prism(louvres, xz, -10.5, -9.65, yaw)

    for i in range(4):
        yaw = i * TAU / 4
        # Rings use square sections so the roof is closed between the swept hips.
        if i == 0:
            rings = [[cap.verts.new((x * w, y * w, z)) for x, y in ((-1,-1), (1,-1), (1,1), (-1,1))]
                     for w, z in ((14.65, 70.2), (14.1, 70.9), (10.8, 72.1), (7, 75.2), (2.1, 81.0), (1.85, 81.5))]
            cap.faces.new(rings[0][::-1])
            cap.faces.new(rings[-1])
            for a, b in zip(rings, rings[1:]):
                for k in range(4):
                    j = (k + 1) % 4
                    cap.faces.new((a[k], a[j], b[j], b[k]))
        hip = [(w * math.cos(yaw + math.pi / 4), w * math.sin(yaw + math.pi / 4), z)
               for w, z in ((21, 70.7), (16, 71.85), (10, 75.5), (3, 81.5))]
        stroke(cap, hip, [.58, .47, .41, .29], sides=8)
        rot = Matrix.Rotation(yaw, 3, "Z")
        for offset in (-11.7, -7.8, -3.9, 0, 3.9, 7.8, 11.7):
            limit = abs(offset)
            run = [(offset, -14.55, 70.66), (offset*.82, -11.6, 72),
                   (offset*.56, -7.55, 75.05), (offset*.17, -2.12, 81.21)]
            stroke(cap, [rot @ Vector(p) for p in run], [.24, .19, .16, .12], sides=6)
            if i in (0, 3) and limit in (3.9, 7.8, 11.7):
                p = rot @ Vector((offset, -12.6, 71.92))
                drift(rime, p, (1.4, 1.25, .52), 503+i*20+int(offset+12), 3)
    cyl(cap, 0, 0, 81.2, 2.08, 1.49, 1.09, seg=12)
    lathe(cap, [(.66,0), (.92,.36), (1.03,.73), (.67,1.2), (.35,1.5), (.18,2.1), (.05,2.2), (.05,0)],
          z0=82.17, seg=14, turns=1, uvs=5)

    profile = [(5.1, 0), (5.85, .18), (5.87, .63), (5.46, 1.10), (4.45, 2.03),
               (3.86, 3.3), (3.37, 5.26), (2.89, 7.43), (2.12, 8.77), (1.35, 9.15),
               (.43, 9.16), (.38, 8.70), (1.34, 8.67), (1.88, 8.41), (2.56, 7.16),
               (3.15, 5.05), (3.63, 3.12), (4.18, 1.83), (5.12, .67)]
    lathe(bell, profile, y=-.4, z0=46.2, seg=56, turns=5, uvs=6)
    for z, r in ((47.05, 5.5), (48.12, 4.59), (51.24, 3.49), (54.2, 2.73)):
        points = [(r * math.cos(a), -.4 + r * math.sin(a), z) for a in np.linspace(0, TAU, 49)]
        stroke(bell, points, [.115] * len(points), sides=6)
    cyl(bell, 0, -.4, 45.3, .65, .58, 1.5, seg=18)
    stroke(bell, [(0, -.4, 46.1), (.08, -.36, 54)], [.19, .16])
    stroke(bell, [(-1.08, -.4, 54.9), (-.70, -.4, 57.5), (.72, -.4, 57.5), (1.04, -.4, 54.9)],
           [.26] * 4)
    bx(louvres, 0, -.4, 57.1, 18.7, 2.0, 1.8, bev=.20)
    for x in (-6.2, 6.2):
        cyl(bell, x, -.4, 56.9, .31, .33, 3.1, seg=10)

    for i, (x, y, z, width, length, bend) in enumerate((
        (-11.3, -9.5, 66, 5.6, 31, -1), (11.2, -8.7, 68, 5.3, 24, 1.1),
        (-10.7, -10.3, 39.8, 7.2, 39, -1.6), (10.9, -10.5, 36.8, 7.0, 34, 1.2),
        (-13, 3.4, 71, 5.8, 46, 1.1), (12.7, 3.5, 69, 5.3, 37, -1.3),
        (-8.9, 11, 71, 8.0, 57, -1.1), (8.8, 10.1, 70, 6.2, 47, .6),
    )):
        ice_sheet(glaze, width, width * .55, lambda u: z - 1.7 * abs(u),
                  lambda u: max(.14, z - length * (1 - .36 * abs(u)) + 1.9 * math.sin(u * 8)),
                  bend, i * 1.18, x0=x, y0=y, nx=13, nz=17)
    for z, w, count in ((70.9, 14.6, 83), (40.1, 13.3, 42), (5.8, 13.5, 15)):
        for _ in range(count):
            side = rr.randrange(4)
            t = rr.uniform(-w, w)
            x, y = ((t, -w), (w, t), (-t, w), (-w, -t))[side]
            length = rr.uniform(.7, 3.6)
            if abs(t) > w * .46:
                length += rr.uniform(.25, 6.8) * (1 if rr.random() < .63 else .15)
            ice_finger(ice, x, y, z - rr.uniform(0,.65), min(z - .2, length), rr.uniform(.16, .65), rr)
    for i in range(29):
        x, y = rr.uniform(-13, 13), rr.choice((-1, 1)) * rr.uniform(12, 14)
        z = rr.choice((.3, .55, 5.64, 39.85))
        drift(rime, (x, y, z), (rr.uniform(.8, 2.7), rr.uniform(.4, 1.5), rr.uniform(.22, .66)), 301+i, 2)
    for i, (x,y,sx,sy) in enumerate(((-10.7,-13.1,3.65,.93), (1.3,-13.35,3.12,.85),
                                     (9.9,-12.95,4.33,1.21), (-13.2,.9,1.02,4.69), (13.1,5.3,1.2,3.2))):
        drift(rime, (x,y,70.58), (sx,sy,.58), 551+i, 3)
    for mesh, tile in ((base, 8), (shaft, 10), (louvres, 9), (cap, 10), (ice, 10), (rime, 8)):
        project(mesh, tile)
    parts(TOWER, ("Plinth", base, "Slate", False), ("Shaft", shaft, "Slate", False),
          ("Belfry", louvres, "Slate", False), ("HippedRoof", cap, "Tile", False),
          ("Bell", bell, "Bronze", True), ("Glaze", glaze, "Ice", True),
          ("IceFringes", ice, "Rime", True), ("Rime", rime, "Snow", True))

def ridge_ring(mesh, x, y, z, radius, thickness):
    outline = [(x + radius * math.cos(a), y, z + radius * math.sin(a))
               for a in np.linspace(0, TAU, 21)]
    stroke(mesh, outline, [thickness] * len(outline), sides=6)


def banner(silk, gilt, x, y, z, width, length, phase):
    def point(u, t):
        bottom = .65 * abs(u) ** 2 + .22 * math.sin(u * 8 + phase)
        return (x + u * width / 2 + .44 * t * t * math.sin(phase),
                y + t * (.62 * math.sin(4.7 * u + phase + 2 * t) + .22 * math.sin(10 * u - 5 * t)),
                z - length * t + bottom * t ** 3)
    us, ts = np.linspace(-1, 1, 15), np.linspace(0, 1, 25)
    grid = [[silk.verts.new(point(u, t)) for u in us] for t in ts]
    for a, b in zip(grid, grid[1:]):
        for i in range(len(us) - 1):
            silk.faces.new((a[i], b[i], b[i+1], a[i+1]))
    for u in (-.91, .91):
        stroke(gilt, [point(u, t) for t in ts], [.064] * len(ts), sides=5)
    stroke(gilt, [point(u, .925) for u in us], [.081] * len(us), sides=5)
    for u in np.linspace(-.97, .97, 25):
        a, b, c = point(u, 1)
        stroke(gilt, [(a,b,c+.07), (a + .045 * math.sin(u * 14), b + .04, c - .30 - .14 * math.cos(u*9))],
               [.041, .024], sides=5)
    stroke(gilt, [(x-width*.65,y,z+.1), (x+width*.65,y,z+.1)], [.11, .11])
    # Eight petals on the silk repeat the ridge's floral motif.
    center = Vector(point(0, .42)) + Vector((0,-.08,0))
    for k in range(8):
        a = k * TAU / 8
        outline = []
        for t in np.linspace(0, 1, 10):
            b = a + .37 * math.sin(t * TAU)
            r = .13 + width * .17 * math.sin(t * math.pi)
            outline.append(center + Vector((r*math.sin(b), -.11, r*math.cos(b))))
        stroke(gilt, outline, [.033] * len(outline), sides=5)


def paper_lantern(paper, trim, x, y, z, radius):
    lathe(paper, [(radius * r, h) for r, h in ((.51, 0), (.80, .23), (.96, .59), (1, 1.05), (.94, 1.58),
                                              (.78, 1.96), (.50, 2.12), (.06, 2.12), (.06, 0))],
          x=x, y=y, z0=z, seg=28, turns=1, uvs=8)
    for h, r in ((-.08, .56), (2.06, .56)):
        cyl(trim, x, y, z + h, radius * r, radius * r, .16, seg=16)
    stroke(trim, [(x, y, z + 2.16), (x, y, z + 3.43)], [.10, .10], sides=6)
    stroke(trim, [(x, y, z + .03), (x-.06, y, z-.59), (x+.06, y, z-.82)], [.075, .10, .035], sides=6)


def shrine():
    foot, wood, tile, ribs, gilt, silk, paper, snow = (bmesh.new() for _ in range(8))
    rr = random.Random(177)
    for z, w, d, h in ((0, 36.2, 23.2, .75), (.75, 34.5, 22.45, 2.75), (3.5, 35.8, 23.2, 1.0)):
        bx(foot, 0, 0, z, w, d, h, bev=.25)
    for ix in range(8):
        for side in (-1, 1):
            x = (ix - 3.5) * 4.28
            bx(foot, x, side * 11.27, 1.07, 4.14, .48, 2.15, bev=.15, jag=.06)
            if abs(x) > 7 or side > 0:
                drift(snow, (x, side * rr.uniform(10.4, 11.2), 4.45),
                      (rr.uniform(.7, 2.4), rr.uniform(.5, 1.1), rr.uniform(.25, .51)), 144+ix*2+side, 2)
    for x in (-14, -6.5, 6.5, 14):
        for y in (-8.2, 8.2):
            bx(foot, x, y, PLATFORM, 2.28, 2.28, .78, bev=.19)
            bx(wood, x, y, 5.17, 1.25, 1.23, 11.6, bev=.18, mode="timber")
            bx(gilt, x, y, 5.30, 1.39, 1.37, .20, bev=.038)
            bx(gilt, x, y, 14.83, 1.44, 1.43, .27, bev=.055)
            for k in range(3):
                bx(wood, x, y, 15.05 + k * .57, 1.77 + k*.72, 1.67 + k*.86, .55, bev=.10)
                bx(gilt, x, y - (.86 + k * .43), 15.19 + k*.57, .82 + k*.45, .25, .20, bev=.044)
    for y in (-8.15, 8.15):
        bx(wood, 0, y, 16.78, 32.5, 1.45, 1.1, bev=.13, mode="timber")
        bx(gilt, 0, y-.73, 17.02, 32.0, .14, .16, bev=.045)
    for x in (-14, 14):
        bx(wood, x, 0, 16.84, 1.35, 18.5, 1.05, bev=.13)
        bx(wood, x, 1.0, 5.2, .88, 13.3, 10.8, bev=.14)
    bx(wood, 0, 7.8, 5.2, 28.3, .8, 11.1, bev=.15)
    # Recessed entrance and flanking lattice screens sit behind the portico.
    for x in (-2.62, 2.62):
        bx(wood, x, -3.1, 4.53, 5.14, .63, 9.2, bev=.11, mode="timber")
        for dx in (-2.1, 2.1):
            bx(gilt, x+dx, -3.46, 5.00, .14, .12, 8.25, bev=.027)
        for z in (5.02, 13.08):
            bx(gilt, x, -3.47, z, 4.3, .14, .14, bev=.036)
        ridge_ring(gilt, x*.42, -3.64, 8.67, .51, .095)
        bx(gilt, x*.42, -3.49, 9.02, .28, .24, .38, bev=.05)
    for x in (-9.66, 9.66):
        bx(wood, x, -3.05, 4.55, 8.51, .68, 9.92, bev=.12)
        for k in range(7):
            bx(gilt, x + (k-3)*.92, -3.44, 9.26, .10, .085, 4.57, bev=.023)
        for k in range(4):
            bx(gilt, x, -3.45, 9.3 + k*1.48, 6.2, .10, .103, bev=.026)
    bx(wood, 0, -3.13, 13.76, 11, .72, 1.45, bev=.13)
    bx(gilt, 0, -3.53, 14.07, 4.2, .23, .43, bev=.072)

    def roof(x, t, side):
        tip = 2.15 * (abs(x) / 20.8) ** 5 * (1 - t) ** 1.22
        return (x * (1 - .15 * t ** 1.4), side * (12.70 - 12.70*t),
                17.87 + 7.25 * t ** 1.72 + tip)
    for side in (-1, 1):
        roof_surface(tile, roof, side, np.linspace(-20.8, 20.8, 32), np.linspace(0, 1, 16), thickness=.46)
        edge = [roof(x, 0, side) for x in np.linspace(-20.8, 20.8, 42)]
        stroke(wood, [(x,y,z-.22) for x,y,z in edge], [.32] * len(edge), sides=8)
        stroke(gilt, [(x,y+side*.23,z-.37) for x,y,z in edge], [.112] * len(edge), sides=6)
        for k in range(38):
            x = (k - 18.5) * 1.085
            points = []
            for j in range(16):
                t = j / 15
                a,b,c = roof(x, t, side)
                laps = .067 * ((j + k//4) % 2)
                points.append((a,b,c + .12 + laps))
            radius = rr.uniform(.17, .22)
            stroke(ribs, points, [radius * (1.16 if j==0 else 1) for j in range(len(points))], sides=6)
        for x in (-19.15, -14.67, -8.98, -3.25, 2.18, 7.72, 12.22, 17.43):
            a,b,c = roof(x, .006, side)
            cyl(gilt, a, b + side*.18, c-.35, .15, .11, .22, seg=7)
        for side_x in (-1, 1):
            pts = [roof(20.8 * side_x, t, side) for t in np.linspace(0, 1, 13)]
            stroke(ribs, pts, [.36] * len(pts), sides=8)
        for k, (x0, x1, t0, spread) in enumerate(((-18,-11,.10,.15), (-6,-2,.82,.13),
                                                   (2,8,.08,.16), (11,18,.33,.20))):
            def snow_cover(x, t, sign):
                u = (x-x0)/(x1-x0)
                edge = max(0.0, math.sin(math.pi*u)) ** .66
                width = spread * (.045 + edge) * (.82 + .15*math.sin(x*1.4+k))
                a, b, c = roof(x, t0 + width*(t-.5), sign)
                belly = edge * max(0.0, math.sin(math.pi*t)) ** .60
                return a, b, c + .33 + .24*belly
            roof_surface(snow, snow_cover, side, np.linspace(x0,x1,19), np.linspace(0,1,9), thickness=.41)
    # A stepped ridge ends in two swept, tapered bronze horns.
    ridge = [(x, 0, 25.25 + .78*(abs(x)/17.3)**5) for x in np.linspace(-17.3,17.3,35)]
    stroke(ribs, ridge, [.37] * len(ridge), sides=10)
    stroke(gilt, [(x,0,z+.33) for x,_,z in ridge], [.12] * len(ridge), sides=7)
    for side in (-1, 1):
        horn = [(side*x, 0, z) for x,z in ((16.2,25.45), (17.65,25.64), (18.76,26.23),
                                          (19.09,27.01), (18.95,27.74), (18.43,28.16))]
        stroke(gilt, horn, [.42,.41,.36,.27,.17,.025], sides=10)
        x = side * 16.3
        banner(silk, gilt, x, -9.8, 15.32, 2.48, 8.6 if side > 0 else 7.65, .3 + side)
        for y in (-7.4, 8.15):
            paper_lantern(paper, gilt, side * 10.5, y, 12.59, .94)
        paper_lantern(paper, gilt, side * 4.2, -7.65, 13.55, .75)
    for mesh, tile_size in ((foot, 8), (wood, 6), (tile, 8), (ribs, 6), (gilt, 4),
                            (silk, 4), (snow, 8)):
        project(mesh, tile_size)
    parts(SHRINE, ("Platform", foot, "Slate", False), ("LacqueredFrame", wood, "Lacquer", False),
          ("RoofPans", tile, "Tile", True), ("TileRolls", ribs, "Tile", True),
          ("Gilding", gilt, "Gilt", True), ("Banners", silk, "Silk", True),
          ("LanternPaper", paper, "Paper", True), ("Snow", snow, "Snow", True))


def stone_lantern():
    stone, rime = bmesh.new(), bmesh.new()
    for z, w, h in ((0, 2.74, .38), (.38, 2.30, .29), (.67, 1.71, .34), (2.60, 1.70, .24),
                    (2.84, 2.24, .29), (3.13, 2.02, .21), (4.67, 2.23, .33)):
        bx(stone, 0, 0, z, w, w, h, bev=.13)
    lathe(stone, [(.79,0), (.72,.22), (.52,.37), (.45,.89), (.52,1.37), (.68,1.57),
                  (.71,1.70), (.05,1.70), (.05,0)], z0=.92, seg=12, turns=1, uvs=4)
    for x in (-.77,.77):
        for y in (-.77,.77):
            bx(stone, x, y, 3.32, .37, .37, 1.48, bev=.072)
    for yaw in (0, math.pi/2, math.pi, math.pi*1.5):
        shape = [(-1.12,4.49), (1.12,4.49), (1.12,4.79), (.43,4.79),
                 (.24,4.54), (-.24,4.54), (-.43,4.79), (-1.12,4.79)]
        prism(stone, shape, -1.02, -.77, yaw)
    for layer, (w,z,h) in enumerate(((2.95, 4.88, .22), (2.58, 5.07, .20), (2.05, 5.24, .23),
                                      (1.45, 5.43, .24), (.93, 5.63, .27))):
        bx(stone, 0, 0, z, w, w, h, bev=.09, rz=.015*layer)
    cyl(stone, 0, 0, 5.87, .48, .23, .36, seg=10)
    drift(stone, (0,0,6.23), (.34,.34,.35), 301, 3)
    for i,(center,radii) in enumerate((
        ((-.81,-.95,5.17),(.63,.42,.14)), ((.50,-.55,5.50),(.72,.40,.18)),
        ((-.15,.37,5.82),(.53,.50,.15)), ((.87,.71,5.21),(.39,.59,.12)),
        ((-.86,-.75,.49),(.44,.37,.17)), ((1.04,.58,.41),(.32,.54,.12)),
        ((-.67,.92,3.11),(.47,.35,.14)),
    )):
        drift(rime, center, radii, 331+i, 3)
    project(stone, 4)
    project(rime, 4)
    parts(LANTERN, ("CarvedStone", stone, "Slate", False), ("Snow", rime, "Snow", True))


def stair():
    treads, cheeks, frost = (bmesh.new() for _ in range(3))
    rr = random.Random(848)
    for i in range(7):
        y, top = -5.13 + i*1.62, (i+1)*PLATFORM/7
        widths = [5.2 + rr.uniform(-.45,.45) for _ in range(3)]
        x = -sum(widths)/2
        for width in widths:
            depth = 1.71 + rr.uniform(-.07,.10)
            bx(treads, x+width/2, y+rr.uniform(-.05,.05), 0, width-.035, depth, top,
               bev=rr.uniform(.07,.14), jag=.05)
            x += width
    for sign in (-1, 1):
        x = sign * 8.67
        for i in range(4):
            y = -4.70 + i*3.08
            z = .82 + i*.88
            bx(cheeks, x, y, 0, 1.95, 3.02, z, bev=.16, jag=.05)
            bx(cheeks, x, y, z-.13, 2.23, 3.07, .47, bev=.13, jag=.06)
            if i != (1 if sign > 0 else 2):
                drift(frost, (x+rr.uniform(-.4,.4), y-.39, z+.32), (.83,1.06,.26), 860+sign+10*i, 3)
        bx(cheeks, x, 5.73, 0, 2.26, 1.62, PLATFORM-.11, bev=.19)
        bx(cheeks, x, 5.73, PLATFORM-.11, 2.47, 1.83, .53, bev=.14)
        drift(frost, (x, 5.72, PLATFORM+.38), (.93,.74,.21), 864+sign, 3)
        for i in (0, 2, 3, 6):
            drift(frost, (sign*rr.uniform(6.1, 7.6), -5.15+1.62*i, (i+1)*PLATFORM/7),
                  (rr.uniform(.41,.83), .38, rr.uniform(.09,.18)), 882+sign+5*i, 2)
    bx(treads, 0, 5.64, 0, 15.55, 1.68, PLATFORM, bev=.10)
    for mesh in (treads, cheeks, frost):
        project(mesh, 5)
    parts(STAIR, ("Treads", treads, "Slate", False), ("SideCheeks", cheeks, "Slate", False),
          ("SnowBanks", frost, "Snow", True))


def stage_rock(name, deposits, material_name, smooth):
    mesh = bmesh.new()
    for i, (center, radius) in enumerate(deposits):
        drift(mesh, center, radius, 430+i, 4)
    project(mesh, 19)
    data = bpy.data.meshes.new(name)
    mesh.to_mesh(data)
    mesh.free()
    data.materials.append(MATS[PREFIX + material_name])
    (data.shade_smooth if smooth else data.shade_flat)()
    scene_piece = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(scene_piece)


def assemble(scene, camera, ground, figure):
    locations = {
        TOWER: (0,27,0), SHRINE: (1.5,-11,0), STAIR: (1.5,-29,0),
        ICE[0]: (-32, 37, 1), ICE[1]: (45, 37, 5), ICE[2]: (24, 47, .4),
        LANTERN: (-13.2,-31,0),
    }
    for name, objects in PIECES.items():
        for o in objects:
            o.hide_render = False
            o.location = locations[name]
    for x,y in ((16.7,-33), (-21.5,-11), (22.1,-13.2)):
        for part in PIECES[LANTERN]:
            lamp = bpy.data.objects.new("Approach_" + part.name, part.data)
            lamp.location = (x,y,0)
            scene.collection.objects.link(lamp)
    stage_rock("Cliff", (
        ((-53,57,28),(31,20,52)), ((-40,61,49),(26,19,49)), ((-13,60,57),(28,21,54)),
        ((17,65,56),(30,23,57)), ((48,64,45),(29,26,54)), ((68,62,29),(26,21,49)),
        ((-74,68,13),(31,17,27)), ((79,80,10),(29,23,29)),
    ), "Slate", False)
    stage_rock("Cliff snow", (
        ((-46,49,82),(12,10,2.8)), ((-61,53,52),(16,9.5,2.4)), ((60,53,70),(12,9,2.8)),
        ((50,47,65),(7,10,2.0)), ((-31,50,92),(10,8,1.95)), ((12,55,106),(11,9,2.7)),
        ((-45,15,.6),(9,6,1.9)), ((-30,20,1.3),(11,7,3)), ((44,18,1.2),(13,7,2.9)),
        ((-19,-23,.1),(3.4,2.6,.9)), ((26,-29,.15),(4.5,3.1,1.18)), ((-41,-14,.15),(5,4,1.2)),
    ), "Snow", True)
    figure.location = (8.1,-39,0)
    ground.scale = (800,800,1)
    assembled = CAPD / "assembled_Frozen_Waterfall_Shrine.png"
    low = CAPD / "low_Frozen_Waterfall_Shrine.png"
    shoot(scene, camera, Vector((26,-141,36)), Vector((2,29,47)), 28, assembled, res=(1400,1000))
    shoot(scene, camera, Vector((-22,-74,5)), Vector((-1,16,32)), 20, low, res=(1400,1000))


PIECE_BUILDERS = [
    (TOWER, tower), (ICE[0], lambda: curtain(0)), (ICE[1], lambda: curtain(1)),
    (ICE[2], lambda: curtain(2)), (SHRINE, shrine), (LANTERN, stone_lantern), (STAIR, stair),
]

assemble(*run("waterfall", PIECE_BUILDERS, bake_materials))


