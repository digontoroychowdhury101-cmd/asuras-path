"""Saltreach Canyon Tomb. One Blender unit per stud, front facing -Y."""
from pathlib import Path

exec(compile((Path(__file__).resolve().parent / "saltreach_lib.py").read_text(encoding="utf-8"), "saltreach_lib.py", "exec"))

FACADE = "Salt_Canyon_Tomb_Facade"
CLIFF_A = "Salt_Canyon_Cliff_A"
CLIFF_B = "Salt_Canyon_Cliff_B"
STEPS = "Salt_Canyon_Tomb_Steps"
STONE, ROCK, CRUST = "Salt_Stone", "Salt_Rock", "Salt_Crust"
FLOOR = 6.2
CARVED_FLOOR = 2.55
WALL = -18.1
SEAM, OUTER = 32, 108
MAP_SIZE = 2048
BED_SAMPLES = (0, .14, .27, .41, .57, .72, .85)
BED_LEVELS = (0, 3.2, 8.9, 10.2, 15.2, 21.7, 23.2, 26.4, 30.6, 31.3, 35.0,
              42.0, 46.1, 48.8, 51.0, 56.3, 57.1, 59.1, 65.1, 71.6, 73.5,
              77.3, 78.0, 82.9, 86.4, 91.9, 94.2, 99.8, 100.4, 104)
JOINTS = ((-92, 15, 42, 2.6, -.17), (-77, 69, 36, 2.8, .16), (-59, 54, 18, 2.4, -.18),
          (-48, 78, 24, 3.0, .10), (-39, 19, 19, 1.8, .28), (39, 62, 25, 2.3, -.12),
          (55, 32, 19, 2.4, .23), (64, 86, 28, 3.3, -.19), (82, 53, 38, 2.7, .12),
          (102, 18, 26, 2.3, -.23))
ALCOVES = ((-87, 19, 8, 4, 4.3), (-70, 61, 6.5, 2.9, 3.8), (-47, 40, 5.3, 4.3, 4.6),
           (-42, 38, 2.2, 1.8, 2.9), (47, 23, 7.3, 4.1, 5.6), (54, 25, 3.9, 2.9, 3.4),
           (79, 71, 6.5, 3.5, 4.8), (95, 46, 7.4, 4.5, 5.1))

# Front projections share a world-space atlas across all three rock modules.
ROCK_FRONT = (.012, .013, .976, .716)
ROCK_SHELF = (.012, .767, .976, .214)
STONE_FRONT = (.014, .014, .767, .776)
STONE_SHELF = (.805, .014, .173, .776)
STONE_SHADOW = (.014, .818, .465, .164)
STONE_FRAME = (.509, .818, .469, .164)


def packed_map(name, pixels, data=False):
    height, width = pixels.shape[:2]
    rgba = np.ones((height, width, 4), dtype=np.float32)
    rgba[:, :, :3] = pixels if pixels.ndim == 3 else pixels[:, :, None]
    image = bpy.data.images.new(name, width, height, alpha=False, is_data=data)
    image.pixels.foreach_set(rgba.ravel())
    image.file_format = "PNG"
    image.pack()
    return image


def sandstone(name):
    n = MAP_SIZE
    u = (np.arange(n, dtype=np.float32)[None, :] + .5) / n
    v = (np.arange(n, dtype=np.float32)[:, None] + .5) / n
    rng = np.random.default_rng(430 if name == ROCK else 831)
    grain = rng.uniform(-1, 1, (n, n)).astype(np.float32)
    if name == ROCK:
        x = ((u - ROCK_FRONT[0]) / ROCK_FRONT[2] - .5) * 224
        z = (v - ROCK_FRONT[1]) / ROCK_FRONT[3] * 111 - 2
        bedding = z - (1 - np.exp(-np.maximum(z, 0) / 13)) * (
            1.27 * np.sin(x * .044 + z * .031) + .63 * np.sin(x * .126 - z * .045)
            + .028 * x)
        cross = np.sin(x * .076 + z * .061) * np.sin(x * .026 - .45) * 1.55
        lamina = (.48 * np.sin(bedding * 6.9 + cross * 2.8) + .20 * np.sin(bedding * 12.7 + cross * 3.2)
                  + .31 * np.sin(bedding * 2.8 + cross))
        band_tone = rng.uniform(-.11, .13, len(BED_LEVELS))
        bed = np.interp(bedding, BED_LEVELS, band_tone).astype(np.float32)
        iron = .50 + .27 * np.sin(z * .125 + np.sin(x * .031) * 1.4) + .12 * np.sin(x * .041 + z * .057)
        color = np.array([.60, .365, .248], np.float32) + iron[..., None] * np.array([.075, .050, .060], np.float32)
        color *= (1 + bed + .043 * lamina + .011 * grain)[..., None]
        varnish = np.zeros((n, n), np.float32)
        for at, toe, width, shade in ((-95, 51, 3, .29), (-76, 35, 4.6, .44), (-53, 65, 7, .42),
                                       (-43, 57, 2.2, .35), (-29, 62, 2.7, .44), (29, 68, 4.0, .37),
                                       (43, 49, 5.2, .43), (64, 71, 3.0, .38), (71, 58, 6.0, .45),
                                       (91, 50, 4.7, .37), (104, 65, 4.0, .31)):
            drift = x - at - .079 * (z - 103) - .83 * np.sin(z * .16 + at)
            edge = np.exp(-((drift / width) ** 2) * (1 + .37 * np.sin(z * .22 + at)))
            threads = .64 + .23 * np.sin(drift * 3.9 + z * .14) + .13 * np.sin(drift * 7.1)
            varnish += shade * edge * threads * np.clip((z - toe + 2 * np.sin(x)) / 23, 0, 1)
        color *= (1 - varnish[..., None] * np.array([1, 1.08, 1.05], np.float32))
        salt = .14 * np.clip(1 - np.maximum(z, 0) / (4 + 2 * np.sin(x * .36)), 0, 1)
        color += salt[..., None] * np.array([.55, .49, .34], np.float32)
        height = lamina * .045 + .003 * grain + bed * .21
        rough = .865 + .025 * lamina - .14 * varnish
        shelf = v[:, 0] > .75
        shelf_grain = .035 * np.sin(u * 85 + v * 200 + 2 * np.sin(u * 32)) + .006 * grain
        color[shelf] = np.array([.63, .415, .277], np.float32) * (1 + shelf_grain[shelf, :, None])
        height[shelf] = shelf_grain[shelf] * 1.1
        rough[shelf] = .91
    else:
        swept = v * 554 + 1.12 * np.sin(u * 19 + v * 10) + .73 * np.sin(u * 36 - v * 16)
        lamina = .57 * np.sin(swept) + .25 * np.sin(swept * 2.2 + u * 18) + .18 * np.sin(swept * .33)
        wash = .57 * np.sin(u * 14 + v * 9) * np.sin(v * 21 - u * 19) + .35 * np.sin(u * 108 + v * 74)
        color = np.array([.76, .551, .397], np.float32) * (1 + .048 * wash + .025 * lamina + .010 * grain)[..., None]
        height = .045 * lamina + .0035 * grain
        rough = .88 + .027 * wash + .013 * lamina
        shelf = u[0] > .79
        color[:, shelf] = np.array([.745, .541, .361], np.float32) * (1 + .049 * wash[:, shelf, None] + .009 * grain[:, shelf, None])
        rough[:, shelf] = .94
        shadow = v[:, 0] > .802
        frame = u[0] > .495
        color[shadow] = np.array([.015, .007, .0045], np.float32)
        color[np.ix_(shadow, frame)] = np.array([.136, .073, .041], np.float32) * (1 + .12 * wash[np.ix_(shadow, frame)][..., None])
        height[shadow] = 0
        rough[shadow] = 1

    maps = (packed_map(f"Tomb_{name}_Color", np.clip(color, 0, 1)),
            packed_map(f"Tomb_{name}_Roughness", rough, True),
            packed_map(f"Tomb_{name}_Normal", nmap(height, 1.5), True))
    mat = material(name, *maps)
    shader = next(node for node in mat.node_tree.nodes if node.type == "BSDF_PRINCIPLED")
    shader.inputs["Specular IOR Level"].default_value = 0 if name == STONE else .20
    return mat


def load_crust():
    maps = []
    for channel in ("Color", "Roughness", "Normal"):
        name = f"{CRUST}_{channel}"
        image = bpy.data.images.load(str(OUT / "maps" / f"{name}.png"))
        image.name = name
        if channel != "Color":
            image.colorspace_settings.name = "Non-Color"
        image.pack()
        maps.append(image)
    mat = material(CRUST, *maps)
    next(node for node in mat.node_tree.nodes if node.type == "NORMAL_MAP").inputs["Strength"].default_value = .25
    return mat


def to_atlas(bm, surface, origin=0, cliff_face=False):
    uv = _uvl(bm)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.normal_update()
    for face in bm.faces:
        nx, ny, nz = face.normal
        bedding = cliff_face and all(vert.co.y < 0 for vert in face.verts)
        for loop in face.loops:
            x, y, z = loop.vert.co
            if surface == ROCK:
                if not bedding and (abs(nz) > .89 or abs(nx) > .91):
                    rect = ROCK_SHELF
                    s = (x + origin + 112) / 224 if abs(nz) > .89 else (y + 42) / 65
                    t = (y + 42) / 64 if abs(nz) > .89 else z / 111
                else:
                    world_x = x + origin
                    side = smoothstep((abs(world_x) - 13) / 13) * smoothstep((SEAM - abs(world_x)) / 3)
                    returned = world_x - math.copysign(.63 * max(0, y + 29) * side, world_x)
                    rect, s, t = ROCK_FRONT, (returned + 112) / 224, (z + 2) / 111
            elif surface in ("interior", "inner_frame"):
                rect = STONE_SHADOW if surface == "interior" else STONE_FRAME
                s, t = (x + .5 * y + 20) / 40, z / 28
            elif abs(nz) > .72:
                rect, s, t = STONE_SHELF, (y + (17 if origin else 28)) / 34, .18 + .45 * (x + 34) / 68
            else:
                rect = STONE_FRONT
                s = (y + 25) / 68 if abs(nx) > .75 else (x + 34) / 68
                t = (z + 2) / 91
            u0, v0, du, dv = rect
            loop[uv].uv = (u0 + du * max(0, min(s, 1)), v0 + dv * max(0, min(t, 1)))


def moved(bm, build, matrix=None, offset=None, cent=(0, 0, 0)):
    old = bm.verts.layers.int.get("old") or bm.verts.layers.int.new("old")
    for vert in bm.verts:
        vert[old] = 1
    build()
    verts = [vert for vert in bm.verts if vert[old] == 0]
    if matrix is not None:
        bmesh.ops.rotate(bm, verts=verts, cent=Vector(cent), matrix=matrix)
    if offset is not None:
        bmesh.ops.translate(bm, verts=verts, vec=Vector(offset))
    bm.verts.layers.int.remove(old)


def join_rows(bm, rows, closed=True):
    count = len(rows[0])
    for lower, upper in zip(rows, rows[1:]):
        for i in range(count if closed else count - 1):
            j = (i + 1) % count
            bm.faces.new((lower[i], lower[j], upper[j], upper[i]))


def relief(bm, outline, back, front, inset=.072, ridge=0):
    cx = sum(x for x, _ in outline) / len(outline)
    cz = sum(z for _, z in outline) / len(outline)
    rings = []
    for y, shrink in ((back, 1), (front + min(.17, (back - front) * .44), 1), (front, 1 - inset)):
        rings.append([bm.verts.new((cx + (x - cx) * shrink, y, cz + (z - cz) * shrink)) for x, z in outline])
    join_rows(bm, rings)
    bm.faces.new(reversed(rings[0]))
    if ridge:
        crest = bm.verts.new((cx, front - ridge, cz))
        for i, vert in enumerate(rings[-1]):
            bm.faces.new((vert, rings[-1][(i + 1) % len(outline)], crest))
    else:
        bm.faces.new(rings[-1])


def smoothstep(value):
    t = max(0, min(value, 1))
    return t * t * (3 - 2 * t)


def bed_height(x, level):
    skyline = np.interp(x, (-108, -99, -84, -71, -56, -40, -26, 4, 29, 45, 62, 79, 93, 108),
                        (90, 96, 101, 97, 104, 100, 94, 92, 94, 100, 107, 102, 98, 92))
    warp = 1.27 * math.sin(x * .044 + level * .031) + .63 * math.sin(x * .126 - level * .045) + .028 * x
    breaks = .71 * math.sin(.45 * x) + .63 * math.sin(1.21 * x + .45)
    return level + (1 - math.exp(-level / 13)) * warp + (level / BED_LEVELS[-1]) ** 4 * (skyline - 104 + breaks)


def front_rock(x, z, bed, t):
    broad = 3.4 * math.sin(x * .075 + z * .046) + 1.75 * math.sin(x * .185 - z * .058)
    local = 1.08 * fbm(Vector((x * .20, 5.2, z * .18)), 3)
    hardness = (math.sin(bed * 4.57) + 1.1) * .65
    ledge = np.interp(t, (0, .14, .36, .64, .85, 1), (0, -.54, -.48, .21, .36, 0))
    ledge *= hardness * (.55 + .53 * math.sin(x * .104 + bed * .76))
    buttress = (3.5 * math.exp(-((x + 61 + .14 * z) / 10) ** 2 - ((z - 31) / 32) ** 2)
                + 3.8 * math.exp(-((x - 65 + .10 * z) / 13) ** 2 - ((z - 56) / 31) ** 2))
    y = -30 + broad + local + ledge - buttress
    for at, centre, reach, depth, tilt in JOINTS:
        dx = x - at - tilt * (z - centre) - 1.14 * math.sin(z * .16 + at)
        y += depth * math.exp(-(dx / (1.24 + .49 * math.cos(z * .21 + at))) ** 2
                              - ((z - centre) / reach) ** 2) * (.71 + .28 * math.sin(z * .14 + at))
    for at, centre, rx, rz, depth in ALCOVES:
        dx = (x - at + .26 * (z - centre)) / rx
        dz = (z - centre + .36 * math.sin(x * 1.8)) / rz
        bowl = dx * dx + dz * dz
        y += depth * .85 * math.exp(-1.60 * bowl ** 1.18)
    return y + 13 * smoothstep((abs(x) - 95) / 13)


def recess(x, z, y):
    edge = min(SEAM, 31.0 - 1.05 * math.sin(z * .081) + .49 * math.sin(z * .52 + x * .43))
    shoulder = 63.0 + 29.0 * smoothstep((26 - abs(x)) / 16) + 1.26 * math.sin(x * .27)
    mask = smoothstep((edge - abs(x)) / 4.7) * smoothstep((shoulder - z) / 6.3)
    portal = smoothstep((7.5 - abs(x)) / 1.55) * smoothstep((27 - z) / 3.2)
    return_folds = 4 * mask * (1 - mask) * (.52 * math.sin(z * .45 + x) + .4 * math.sin(x * 1.8 + z * .22))
    return y + (-16.0 + 13.8 * portal - y) * mask + return_folds


def bedrock(bm, x0, x1, origin, first, last, cut=None):
    xs = np.linspace(x0, x1, math.ceil((x1 - x0) / .66) + 1)
    levels = [(i, t) for i in range(first, last) for t in BED_SAMPLES] + [(last - 1, 1)]
    rows = []
    for i, t in levels:
        level = BED_LEVELS[i] * (1 - t) + BED_LEVELS[i + 1] * t
        row = []
        for x in xs:
            z = bed_height(x, level)
            y = front_rock(x, z, i, t)
            row.append(bm.verts.new((x - origin, cut(x, z, y) if cut else y, z)))
        row.extend((bm.verts.new((x1 - origin, 21, row[-1].co.z)),
                    bm.verts.new((x0 - origin, 21, row[0].co.z))))
        rows.append(row)
    join_rows(bm, rows)
    # Only the toe and the skyline are exposed across these horizontal splits.
    for row, close in ((rows[0], first == 0), (rows[-1], last == len(BED_LEVELS) - 1)):
        if not close:
            continue
        rear = [row[-1]] + [bm.verts.new((v.co.x, 21, v.co.z)) for v in row[1:-3]] + [row[-2]]
        old_face = next(face for face in row[-1].link_faces if row[-2] in face.verts)
        corners = list(old_face.verts)
        a = corners.index(row[-1])
        centre = rear[1:-1]
        if corners[(a + 1) % len(corners)] != row[-2]:
            a = corners.index(row[-2])
            centre = centre[::-1]
        edge = bm.edges.get((row[-1], row[-2]))
        bm.faces.remove(old_face)
        bm.edges.remove(edge)
        bm.faces.new(corners[:a + 1] + centre + corners[a + 1:])
        join_rows(bm, [row[:-2], rear], closed=False)
    to_atlas(bm, ROCK, origin, cliff_face=True)
    bm.verts.index_update()
    seam_normals = {}
    for row, bed in ((rows[0], first), (rows[-1], last)):
        if bed in (0, len(BED_LEVELS) - 1):
            continue
        for j, x in enumerate(xs):
            below = bed_height(x, .15 * BED_LEVELS[bed - 1] + .85 * BED_LEVELS[bed])
            above = bed_height(x, .86 * BED_LEVELS[bed] + .14 * BED_LEVELS[bed + 1])
            y0 = front_rock(x, below, bed - 1, .85)
            y1 = front_rock(x, above, bed, .14)
            if cut:
                y0, y1 = cut(x, below, y0), cut(x, above, y1)
            along = row[min(j + 1, len(xs) - 1)].co - row[max(j - 1, 0)].co
            seam_normals[row[j].index] = along.cross(Vector((0, y1 - y0, above - below))).normalized()
    return seam_normals


def rock_parts(name, x0, x1, cut=None):
    origin = (x0 + x1) / 2
    for sub, first, last in (("LowerBedding", 0, 10), ("MiddleBedding", 10, 20),
                             ("UpperBedding", 20, len(BED_LEVELS) - 1)):
        bm = bmesh.new()
        seam_normals = bedrock(bm, x0, x1, origin, first, last, cut)
        part = obj(name, sub, bm, MATS[ROCK], smooth=True)
        part.data.set_sharp_from_angle(angle=math.radians(46))
        corner_normals = [(0, 0, 0)] * len(part.data.loops)
        for poly in part.data.polygons:
            if poly.normal.y < -.15:
                for corner in poly.loop_indices:
                    corner_normals[corner] = seam_normals.get(part.data.loops[corner].vertex_index, (0, 0, 0))
        part.data.normals_split_custom_set(corner_normals)


def shard(bm, x, y, rx, ry, height, rr):
    """Tabular sandstone spall with broken corners and a dipped bedding plane."""
    turn = rr.uniform(0, TAU)
    tilt = rr.uniform(-.35, .35)
    section = []
    for k in range(7):
        a = turn + TAU * k / 7 + rr.uniform(-.17, .17)
        section.append((rx * math.cos(a) * rr.uniform(.71, 1.14), ry * math.sin(a) * rr.uniform(.68, 1.10)))
    rows = []
    for level, width, shift in ((0, .82, 0), (.29, 1, .12), (.82, .78, .23), (1, .49, .37)):
        rows.append([bm.verts.new((x + dx * width + rx * shift, y + dy * width,
                                   max(.006, height * (level + tilt * dx / rx * level)))) for dx, dy in section])
    join_rows(bm, rows)
    bm.faces.new(reversed(rows[0]))
    bm.faces.new(rows[-1])


def shaft(bm, x):
    y = -8.93
    bx(bm, x, y, CARVED_FLOOR, 3.88, 3.65, .62, bev=.17)
    bx(bm, x, y, CARVED_FLOOR + .62, 3.42, 3.32, .43, bev=.11)
    profile = ((3.6, 1.58, 0), (3.83, 1.55, 0), (4.15, 1.29, 0), (4.54, 1.34, .10),
               (5.0, 1.31, .14), (10, 1.33, .14), (16, 1.26, .14), (23.3, 1.14, .14),
               (24.0, 1.13, .10), (24.36, 1.12, 0), (24.64, 1.30, 0), (24.9, 1.28, 0),
               (25.30, 1.27, 0), (25.77, 1.53, 0), (26.19, 1.68, 0), (26.38, 1.67, 0))
    rows = []
    for z, radius, flute in profile:
        row = []
        for k in range(48):
            a = TAU * k / 48
            r = radius - flute * (.5 + .5 * math.cos(12 * a))
            r += .036 * fbm(Vector((4 * math.cos(a) + x, 4 * math.sin(a), z * .47)), 2)
            row.append(bm.verts.new((x + r * math.cos(a), y + r * math.sin(a), z)))
        rows.append(row)
    join_rows(bm, rows)
    bm.faces.new(reversed(rows[0]))
    bm.faces.new(rows[-1])
    bx(bm, x, y, 26.38, 3.65, 3.58, .59, bev=.16)
    relief(bm, [(x - .64, 25.47), (x, 26.19), (x + .64, 25.47), (x, 25.05)], -10.0, -10.56, ridge=.14)


def pediment(bm):
    base, peak, half = 34.48, 43.82, 18.05
    cz = 37.75
    angles = [TAU * i / 112 for i in range(112)]
    angles += [math.atan2(base - cz, x) % TAU for x in (-half, half)]
    rows = [[] for _ in range(9)]
    for a in sorted(angles):
        dx, dz = math.cos(a), math.sin(a)
        limits = [(peak - cz) / (dz + peak_slope * dx) for peak_slope in ((peak - base) / half, (base - peak) / half)
                  if dz + peak_slope * dx > 0]
        if dz < 0:
            limits.append((base - cz) / dz)
        edge = min(limits)
        spokes = .37 * min(1, max(0, (math.cos(8 * a) - .73) / .23))
        for row, (r, y) in zip(rows, ((edge, -8.05), (edge, -9.54), (edge * .947, -9.72), (2.91, -9.72),
                                    (2.73, -9.62), (2.53, -9.84), (2.32, -9.33 + spokes),
                                    (.72, -9.33 + spokes), (.54, -9.74))):
            row.append(bm.verts.new((r * dx, y, cz + r * dz)))
    join_rows(bm, rows)
    bm.faces.new(reversed(rows[0]))
    bm.faces.new(rows[-1])
    for side in (-1, 1):
        for z, w, depth in ((34.26, .62, 1.78), (35.02, .46, 1.60), (35.26, .22, 2.03)):
            run_length = 19.58
            rise = (45.97 - 35.26) - (35.26 - z) * .25
            length = math.hypot(run_length, rise)
            rotation = Matrix.Rotation(side * math.atan2(rise, run_length), 3, "Y")
            moved(bm, lambda: bx(bm, 0, 0, -w / 2, length, depth, w, bev=.11), rotation,
                  (side * run_length / 2, -9.24, z + rise / 2))
    bx(bm, 0, -9.21, 33.58, 39.34, 3.06, .81, bev=.22)




def place_carving(bm):
    for vert in bm.verts:
        x, y, z = vert.co
        vert.co = (x * 1.49, WALL + (y + 8.8) * 1.14, FLOOR + (z - CARVED_FLOOR) * 1.38)


def door(trim, chamber, inner_frame):
    bottom, width = FLOOR, 10.9
    height, mouth, end = 16, -22.6, -6.7
    centre = (mouth + end) / 2
    for side in (-1, 1):
        bx(chamber, side * (width / 2 + .69), centre, bottom, 1.45, end - mouth, height, bev=.09)
        bx(trim, side * 6.3, -19.9, bottom, 1.65, 5.46, height + .65, bev=.16)
        bx(trim, side * 7.39, -19.15, bottom, .64, 3.45, height + 1.32, bev=.12)
        bx(inner_frame, side * 3.94, -8.65, bottom, .48, .75, 12.45, bev=.075)
    bx(chamber, 0, end, bottom, width + .4, .82, height + .28, bev=.09)
    bx(chamber, 0, centre, bottom + height, width + 1.2, end - mouth, 1.0, bev=.14)
    bx(chamber, 0, centre, bottom - .40, width + 1.1, end - mouth, .43, bev=.08)
    bx(inner_frame, 0, -8.65, bottom + 12.4, 8.3, .75, .5, bev=.09)
    bx(trim, 0, -20.6, bottom - .75, 14.58, 5.0, .75, bev=.12)
    bx(trim, 0, -20.15, bottom + height, 14.85, 4.94, .81, bev=.14)
    bx(trim, 0, -20.28, bottom + height + .81, 16.35, 5.3, .58, bev=.12)
    bx(trim, 0, -20.40, bottom + height + 1.39, 16.70, 5.77, .52, bev=.13)


def guardian(bm, centre, mirror):
    # Depths are relative to the raised ground of the carving, at y = -18.39.
    def carve(points, depth, inset=.065, ridge=0):
        relief(bm, [(centre + mirror * x, FLOOR + z) for x, z in points], WALL + .22,
               WALL - depth, inset, ridge)

    carve([(-6.55, .5), (6.55, .5), (6.55, 25.3), (5.6, 27.05), (3.30, 29.05),
           (-3.3, 29.05), (-5.6, 27.05), (-6.55, 25.3)], .29, .028)
    carve([(-3.20, 1.0), (3.45, 1.0), (3.07, 2.08), (-3.00, 2.08)], 1.26, .034)
    carve([(-2.74, 8.4), (-2.30, 16.5), (-1.55, 19.9), (.83, 21.35), (2.03, 21.0),
           (3.48, 18.90), (2.64, 10.95), (1.76, 8.1), (.18, 7.6)], .88)
    for foot, lean in ((-1.49, .38), (1.42, -.16)):
        carve([(foot + x, z) for x, z in ((-.66, 2), (-1, 2.3), (-.70, 3.15),
                                           (-.55 + lean, 7.7), (lean, 9.78), (.70 + lean, 9.6),
                                           (.84, 4.30), (.64, 2.65), (1, 2.02))], 1.19)
        for z in (3.34, 4.09, 4.86):
            carve([(foot - .66, z), (foot + .72, z + .17), (foot + .72, z + .41), (foot - .66, z + .26)], 1.29)
    for rib, shift in enumerate((-.74, 0, .69)):
        z = 8.0 + abs(shift) * .48
        carve([(shift - .35, z), (shift + .35, z + .07), (shift + .32, 13.1),
               (shift - .37, 13.1 - .15 * rib)], 1.20)
    carve([(-2.05, 12.8), (1.95, 12.7), (2.35, 13.65), (-2.22, 13.62)], 1.26, .04)
    carve([(-1.85, 18.35), (-1.4, 20.05), (.93, 20.7), (2.52, 19.94),
           (2.30, 16.2), (1.7, 14.35), (-.56, 14.55)], 1.12, ridge=.13)
    carve([(-.80, 19.1), (-.97, 22.8), (.13, 23.5), (1.34, 23.1),
           (1.38, 20.2), (.79, 19.05)], 1.25)
    carve([(-1.36, 21.03), (-1.64, 23.73), (-1.21, 24.87), (-.31, 25.6), (.46, 25.83),
           (1.49, 25.13), (1.98, 24.05), (1.68, 21.7), (1.16, 21.13), (.98, 23.18),
           (-.66, 23.04), (-.85, 21.15)], 1.43, .037)
    carve([(-1.57, 23.46), (-1.26, 24.13), (.63, 24.24), (1.91, 23.81), (1.83, 23.30),
           (.49, 23.56), (-.72, 23.33)], 1.57, .047)
    carve([(-.17, 23.38), (.37, 23.6), (.61, 22.29), (.08, 22.03), (-.25, 22.33)], 1.70, ridge=.06)
    carve([(-2.11, 20.09), (-3.39, 19.49), (-3.64, 16.81), (-4.49, 16.01),
           (-4.75, 16.77), (-4.61, 17.55), (-3.89, 18.13), (-3.68, 20.69), (-2.83, 21.02)], 1.27)
    spear = -4.72 if mirror > 0 else -4.9
    carve([(spear - .13, .88), (spear + .17, .87), (spear + .43, 24.01), (spear + .06, 24.01)], 1.44, .03)
    carve([(spear + .23, 23.45), (spear - .31, 24.38), (spear + .38, 27.50),
           (spear + .92, 24.5)], 1.50, ridge=.12)
    carve([(spear - .37, 16.1), (spear - .33, 17.05), (spear + .51, 17.18),
           (spear + .72, 16.51), (spear + .42, 16.08)], 1.58)
    shield = [(2.18, 6.26), (1.05, 7.13), (.43, 9.63), (.56, 17.6), (1.15, 19.10),
              (3.24, 19.68), (4.48, 18.85), (4.90, 17.68), (4.66, 10.12), (3.76, 7.24)]
    carve(shield, 1.43, .038)
    carve(shield, 1.62, .21, .085)
    carve([(2.68 + .69 * math.cos(i * TAU / 12), 13.25 + .93 * math.sin(i * TAU / 12))
           for i in range(12)], 1.71, ridge=.10)
    carve([(2.43, 8.57), (2.87, 8.76), (2.98, 12.4), (2.55, 12.5)], 1.71)
    carve([(2.55, 14.13), (2.97, 14.32), (2.98, 17.72), (2.54, 17.55)], 1.71)


def attic(bm):
    for z, width, depth, height in ((52.7, 53, 5.5, .65), (53.5, 51.8, 4.5, 6.5),
                                     (59.6, 52.0, 5.4, .61), (60.2, 51.7, 5.7, .81)):
        bx(bm, 0, -14.4, z, width, depth, height, bev=.20)
    for side in (-1, 1):
        # The shoulder ends of the attic stay in the cliff where the pediment descends.
        outline = [(side * x, z) for x, z in ((13.4, 58.3), (23.4, 58.3), (23.4, 63.7),
                                             (18.7, 64.0), (16.1, 68.7), (13.4, 69.0))]
        relief(bm, outline, -15.5, -18.7, .057)
        for z, w, h in ((61.2, 3.65, .52), (61.72, 2.91, 5.4), (67.11, 3.4, .59)):
            bx(bm, side * 12.8, -18.5, z, w, 2.72, h, bev=.16)
    relief(bm, [(-12.0, 60.2), (12.0, 60.2), (11.18, 75.1), (8.93, 80.9), (4.7, 84.42),
                (0, 86.5), (-4.7, 84.42), (-8.93, 80.9), (-11.18, 75.1)], -14.25, -18.21, .049)
    for side in (-1, 1):
        for z, width, h in ((65.3, 3.15, .54), (65.84, 2.24, 10.0), (75.84, 2.73, .62), (76.46, 3.44, .63)):
            bx(bm, side * 8.65, -18.45, z, width, 3.65, h, bev=.15)
        for i in range(6):
            a = (i + .37) * math.pi / 12
            b = (i + 1.31) * math.pi / 12
            outline = [(side * radius * math.cos(theta), 76.5 + .79 * radius * math.sin(theta))
                       for radius, theta in ((7.55, a), (9.29, a), (9.29, b), (7.55, b))]
            relief(bm, outline, -18.0, -20.03, .04)
    for z, width, h in ((64.7, 13.6, .60), (65.3, 11.9, .58), (65.88, 9.2, .82), (66.7, 8.3, .50)):
        bx(bm, 0, -19.13, z, width, 4.1, h, bev=.14)
    profile = ((67.2, 2.55), (67.53, 2.97), (67.94, 2.83), (68.52, 1.96), (69.13, 2.02),
               (69.58, 2.99), (70.47, 4.01), (71.82, 4.80), (73.25, 4.81), (74.42, 4.40),
               (75.42, 3.63), (76.10, 2.15), (76.81, 1.83), (77.25, 2.12), (77.74, 2.54),
               (78.20, 2.47), (78.44, 1.66), (78.85, 1.48), (79.27, .56), (80.12, .32))
    rows = []
    for z, radius in profile:
        row = []
        for i in range(49):
            theta = math.pi * i / 48
            r = radius * (1 + .021 * math.cos(16 * theta) * smoothstep((radius - 2.8) / 1.25))
            row.append(bm.verts.new((r * math.cos(theta), -17.94 - .93 * r * math.sin(theta), z)))
        rows.append(row)
    join_rows(bm, rows)
    bm.faces.new(reversed(rows[0]))
    bm.faces.new(rows[-1])
    for side in (-1, 1):
        outline = [(side * x, z) for x, z in ((3.2, 75.6), (5.08, 76.07), (5.88, 75.36), (5.74, 74.26),
                                             (4.95, 73.22), (4.24, 72.54), (4.27, 73.42),
                                             (4.92, 74.19), (4.76, 75.29), (3.91, 75.23))]
        relief(bm, outline, -17.78, -20.01, .056)


def facade():
    rock_parts(FACADE, -SEAM, SEAM, recess)
    frame, columns, jambs, chamber, inner_frame, west, east, top, upper = (bmesh.new() for _ in range(9))
    for side in (-1, 1):
        bx(frame, side * 18.0, -13.6, FLOOR, 25.15, 9.1, 34.0, bev=.29)
        bx(frame, side * 18.05, -16.3, 0, 24.4, 8.0, FLOOR, bev=.32)
    bx(frame, 0, -13.65, FLOOR + 16.2, 11.1, 9.0, 17.65, bev=.20)
    bx(frame, 0, -18.35, FLOOR - .60, 59.6, 5.1, .60, bev=.16)
    for z, w, depth, h in ((39.90, 59.1, 4.65, 1.26), (41.16, 56.4, 4.12, 1.54),
                            (42.70, 57.0, 4.19, 3.16), (45.86, 58.2, 4.74, .80),
                            (46.66, 59.1, 5.07, .86), (47.52, 58.4, 4.73, .79),
                            (48.31, 60.2, 5.71, .95)):
        bx(frame, 0, -18.65, z, w, depth, h, bev=.16)
    for i in range(27):
        if i in (2, 24):
            continue
        x = (i - 13) * 2.10
        bx(frame, x, -21.02, 43.03 + .05 * math.sin(i * 1.6), 1.22, 1.06, 2.07, bev=.11)
    for x in (-17.04, -6.21, 6.21, 17.04):
        shaft(columns, x)
    pediment(top)
    for bm in (columns, top):
        place_carving(bm)
    door(jambs, chamber, inner_frame)
    guardian(west, -17.4, -1)
    guardian(east, 17.4, 1)
    attic(upper)
    relief(frame, [(-4.45, 27.9), (-4.45, 31.1), (-2.3, 33.0), (2.30, 33.0),
                   (4.45, 31.1), (4.45, 27.9)], -17.9, -19.05, .078)
    for side in (-1, 1):
        relief(frame, [(side * x, z) for x, z in ((.3, 29.14), (2.65, 29.85), (2.8, 31.20),
                                                 (2.17, 31.61), (2.06, 30.22), (.3, 29.55))], -19.0, -19.33)

    for sub, bm, surface, smooth in (("Frame", frame, STONE, False), ("Columns", columns, STONE, True),
                                     ("Doorway", jambs, STONE, False), ("Vestibule", chamber, "interior", False),
                                     ("InnerFrame", inner_frame, "inner_frame", False), ("Guardian_West", west, STONE, False),
                                     ("Guardian_East", east, STONE, False), ("Pediment", top, STONE, False),
                                     ("AtticAndUrn", upper, STONE, True)):
        to_atlas(bm, surface)
        part = obj(FACADE, sub, bm, MATS[STONE], smooth=smooth)
        if smooth:
            part.data.set_sharp_from_angle(angle=math.radians(38))


def cliff(name, x0, x1):
    rock_parts(name, x0, x1)
    origin = (x0 + x1) / 2
    rubble = bmesh.new()
    left = name == CLIFF_A
    rng = random.Random(1227 if left else 1763)
    falls = ((-16, 4, 3.7, 6.0), (13.7, 5.1, 3.2, 6.8)) if left else (
        (-22, 4.25, 3.65, 6.1), (14.6, 4.8, 3.7, 4.49))
    for x, rx, ry, z in falls:
        y = front_rock(x + origin, 0, 0, 0) - 3.45
        shard(rubble, x, y, rx, ry, z, rng)
    for centre, width in ((-25, 9), (-8, 7), (8, 11), (24, 8)):
        for _ in range(17):
            x = centre + rng.uniform(-width, width)
            toe = front_rock(x + origin, 0, 0, 0)
            distance = rng.uniform(1.3, 9.4)
            scale = rng.uniform(.34, 1.95) * (1.20 - .06 * distance)
            shard(rubble, x, toe - distance, scale * 1.2, scale * rng.uniform(.52, .93),
                  rng.uniform(.32, 1.37) * scale, rng)
    to_atlas(rubble, ROCK, origin)
    obj(name, "Talus", rubble, MATS[ROCK])


def stairs():
    treads, landing, sand, rubble = (bmesh.new() for _ in range(4))
    bottom = 0
    for i in range(10):
        z = FLOOR * (i + 1) / 10
        width = 49.6 - i * .45
        front, back = -15.5 + 2.53 * i, 15.5
        joints = [-width / 2] + [width * f + .62 * math.sin(i * 2.3 + j * 3.7)
                                 for j, f in enumerate((-.31, -.12, .105, .30))] + [width / 2]
        bm = landing if i == 9 else treads
        for j, (lo, hi) in enumerate(zip(joints, joints[1:])):
            approach = front + .22 * math.sin(i * 1.8 + j * 1.7)
            bx(bm, (lo + hi) / 2, (approach + back) / 2, bottom, hi - lo - .045, back - approach,
               z - bottom, rz=.005 * math.sin(i * 2.52 + j), bev=.13, jag=.04)
        bottom = z
    rng = random.Random(3280)
    for side in (-1, 1):
        rows = []
        for y in np.linspace(-15.85, 14.95, 59):
            t = min(1, (y + 15.85) / 30.8)
            rise = 6.40 * t ** 1.15
            envelope = math.sin(math.pi * t) ** .68
            mid = side * (24.65 - 3.9 * t + .81 * math.sin(y * .40 + side))
            rows.append([sand.verts.new((mid + s * (2.75 + .49 * t), y,
                                         rise * envelope * max(0, 1 - s * s) ** 1.2
                                         + .51 * envelope * (1 - abs(s)))) for s in np.linspace(-1, 1, 22)])
        join_rows(sand, rows, closed=False)
        for _ in range(25):
            y = rng.uniform(-15, 14)
            x = side * (23 + rng.uniform(-1.9, 2.1) - .15 * y)
            shard(rubble, x, y, rng.uniform(.18, .85), rng.uniform(.17, .71), rng.uniform(.14, .97), rng)
    uv = _uvl(sand)
    for face in sand.faces:
        for loop in face.loops:
            loop[uv].uv = (loop.vert.co.x / 8, loop.vert.co.y / 9)
    for bm in (treads, landing, rubble):
        to_atlas(bm, STONE, origin=1)
    done(STEPS, [("Treads", treads, STONE, False), ("Landing", landing, STONE, False),
                 ("Drifts", sand, CRUST, True), ("Spalls", rubble, STONE, False)], centre=False)


MAT_BUILDERS[STONE] = lambda: sandstone(STONE)
MAT_BUILDERS[ROCK] = lambda: sandstone(ROCK)
MAT_BUILDERS[CRUST] = load_crust
_kit_setup_render, _kit_render_piece = setup_render, render_piece
_kit_mat_maps, _kit_merge_pack, _kit_run = mat_maps, merge_pack, run
EXPORTED, CAPTURED = set(), set()
PIVOT_OFFSETS = {}


def mat_maps():
    # Keep the loose material slots shared by the other families. Tomb atlases travel inside each GLB.
    return {name: maps for name, maps in _kit_mat_maps().items() if name == CRUST}


def export_piece(fam, name):
    objects = PIECES[name]
    lo, hi = bbox(objects)
    pivot = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, 0))
    PIVOT_OFFSETS[name] = pivot
    bpy.ops.object.select_all(action="DESELECT")
    for part in objects:
        part.data.transform(Matrix.Translation(-pivot))
        part.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    path = OUT / fam / f"{name}.glb"
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", use_selection=True, export_apply=False)
    subs, lo, hi = inspect_glb(path)
    for sub, info in subs.items():
        assert info["tris"] < TRI_CAP, (sub, info["tris"])
    assert abs(lo[1]) < .0001, (name, lo)
    file_size = path.stat().st_size
    assert file_size < 20_000_000, (path, file_size)
    sizes = [round(hi[i] - lo[i], 2) for i in range(3)]
    materials = {sub: info["material"] for sub, info in subs.items()}
    embedded = {mat: {slot: [MAP_SIZE, MAP_SIZE] for slot in ("ColorMap", "NormalMap", "RoughnessMap")}
                for mat in sorted(set(materials.values()) - {CRUST})}
    EXPORTED.add(name)
    return {
        "name": name, "family": fam, "file": path.name,
        "sub_meshes": {sub: info["tris"] for sub, info in subs.items()}, "sub_mesh_materials": materials,
        "tris_total": sum(info["tris"] for info in subs.values()), "size_studs_xyz_roblox": sizes,
        "bbox_min_max_roblox": [[round(value, 2) for value in corner] for corner in (lo, hi)],
        "file_size_bytes": file_size, "max_texture_px": MAP_SIZE, "embedded_maps_per_material": embedded,
        "pivot": "base centre at origin (Y up)", "studio_target": f"ServerStorage/SaltreachKit/{name}",
        "registry_file": REGISTRY,
    }


def merge_pack():
    result = _kit_merge_pack()
    path = UP / "upload_manifest.json"
    pack = json.loads(path.read_text(encoding="utf-8"))
    pack["texture_cap_px"] = MAP_SIZE
    pack["format"] = "GLB (glTF 2.0, textures embedded; shared kit maps also loose in maps/)"
    for piece in pack["pieces"].values():
        for name in piece.get("embedded_maps_per_material", {}):
            piece["maps_per_material"].pop(name, None)
    path.write_text(json.dumps(pack, indent=2) + "\n", encoding="utf-8")
    instructions = UP / "UPLOAD.md"
    body = instructions.read_text(encoding="utf-8").replace(
        "all textures <= 1024 px.", "tomb textures are up to 2048 px. Shared kit maps are up to 1024 px."
    ).replace(
        "Salt_Rock is a 1024 atlas, not tiled: leave StudsPerTile default.",
        "Leave StudsPerTile at its default for Salt_Rock. Tomb Salt_Rock and Salt_Stone use distinct, "
        "embedded atlases. Use the importer's maps for those sub-meshes."
    )
    instructions.write_text(body, encoding="utf-8")
    return result


def setup_render():
    sc, cam, ground = _kit_setup_render()
    bpy.context.preferences.filepaths.save_version = 0
    sun = bpy.data.objects["sun"]
    sun.rotation_euler = Vector((.47, .92, -.85)).to_track_quat("-Z", "Y").to_euler()
    sun.data.energy, sun.data.color, sun.data.angle = 3.4, (1, .90, .77), math.radians(5.5)
    fill = bpy.data.lights.new("Canyon bounce", "SUN")
    fill.energy, fill.color = .43, (1, .82, .69)
    ob = bpy.data.objects.new("Canyon bounce", fill)
    sc.collection.objects.link(ob)
    ob.rotation_euler = Vector((-.62, .76, -.39)).to_track_quat("-Z", "Y").to_euler()
    bounce = bpy.data.lights.new("Threshold bounce", "POINT")
    bounce.energy, bounce.color, bounce.shadow_soft_size = 105, (1, .78, .58), 1.25
    sc.collection.objects.link(bpy.data.objects.new(bounce.name, bounce))
    sky = next(node for node in sc.world.node_tree.nodes if node.type == "BACKGROUND")
    sky.inputs["Color"].default_value = (.35, .48, .66, 1)
    sky.inputs["Strength"].default_value = .46
    nt = ground.data.materials[0].node_tree
    tex = nt.nodes.new("ShaderNodeTexCoord")
    grain = nt.nodes.new("ShaderNodeTexNoise")
    grain.inputs["Scale"].default_value = .22
    nt.links.new(tex.outputs["Object"], grain.inputs["Vector"])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = (.30, .188, .105, 1)
    ramp.color_ramp.elements[1].color = (.49, .35, .21, 1)
    nt.links.new(grain.outputs["Fac"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"])
    return sc, cam, ground


def render_piece(name, sc, cam, ground, fig):
    bounce = bpy.data.objects["Threshold bounce"]
    bounce.hide_render = name != FACADE
    if name == FACADE:
        bounce.location = Vector((.1, -17.2, 10.4)) - PIVOT_OFFSETS[name]
    shader = next(node for node in fig.data.materials[0].node_tree.nodes if node.type == "BSDF_PRINCIPLED")
    shader.inputs["Base Color"].default_value = (.12, .23, .22, 1)
    path = _kit_render_piece(name, sc, cam, ground, fig)
    CAPTURED.add(name)
    return path


def run():
    build = [(FACADE, facade), (CLIFF_A, lambda: cliff(CLIFF_A, -OUTER, -SEAM)),
             (CLIFF_B, lambda: cliff(CLIFF_B, SEAM, OUTER)), (STEPS, stairs)]
    sc, cam, ground, fig = _kit_run("tomb", build, [STONE, ROCK, CRUST])
    expected = {name for name, _ in build if not ONLY or name in ONLY}
    assert expected <= EXPORTED, f"Tomb export failed: {sorted(expected - EXPORTED)}"
    if not NORENDER:
        assert expected <= CAPTURED, f"Tomb eye render failed: {sorted(expected - CAPTURED)}"
    if ONLY or NORENDER:
        return
    assembly = ((FACADE, (0, 0, 0)), (CLIFF_A, (-70, 0, 0)),
                (CLIFF_B, (70, 0, 0)), (STEPS, (0, -35, 0)))
    for name, location in assembly:
        for part in PIECES[name]:
            part.hide_render, part.location = False, Vector(location) + PIVOT_OFFSETS[name]
    bounce = bpy.data.objects["Threshold bounce"]
    bounce.location, bounce.hide_render = (.1, -17.2, 10.4), False
    fig.location = (8.6, -55.5, 0)
    ground.scale, ground.location = (1300, 1300, 1), (0, 0, 0)
    shoot(sc, cam, Vector((27, -195, 20)), Vector((3, -23, 49)), 24,
          CAPD / "assembled_Salt_Canyon_Tomb.png", res=(1760, 1100))
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT / "tomb" / "saltreach_tomb.blend"), compress=True)
    shoot(sc, cam, Vector((-2, -80, 5.5)), Vector((1, -21, 32)), 18,
          CAPD / "low_Salt_Canyon_Tomb.png", res=(1550, 1260), vert=True)
    note("- Tomb rework pass 2 final. Cleared the attic molding from the wheel, softened the wind-cut pockets "
         "and projected the bedding around the recess returns. The low capture is about 60 studs from the "
         "guards. Preview bounce reveals the inner door frame. Regenerated the four GLBs and six captures. "
         "Embedded 2048 px sandstone atlases. No Studio import, upload or registration.")


run()
