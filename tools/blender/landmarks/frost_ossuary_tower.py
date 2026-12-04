"""Frostmere basin hero: Frost_OssuaryBellTower, the silent Ossuary bell tower over Baize's court (creator approved the colossal massing, 4 Dec 2026).

  "C:/Program Files/Blender Foundation/Blender 5.3/blender" -b --python tools/blender/landmarks/frost_ossuary_tower.py

Matches the approved massing (tools/blender/landmarks/frostmere_colossal_massing.py, captures/frostmere-colossal): Ossuary masonry, 340 studs from the
court floor to the finial, the court face 32 in front of the shaft centre (world x -1884 with the centre at -1852), ice heaped on the fall side to two
thirds of the height and thinning round the front. Replaces the rejected pagoda (Frost_BellTower_Iced, 84 tall), which stays in the kit unplaced.

Kit frame (frostmere_common): 1 BU = 1 stud, Z up, the shaft centre on the court floor at the origin, the court face toward -Y (Roblox +Z).
  - Plinth z 0..20, battered and rusticated, 112 wide, running back 68 under the ice. The porch is a pointed recess in its court face (16 wide, 8 deep):
    an ossuary wall of skulls and bone ends at its back and the small mourning bell hung inside, lip 9 above the floor, so it is reachable from the court.
  - Three shaft stages (96, 76, 56 tall; 64, 58, 52 wide), each with paired corner buttresses and set-offs, lancets on the three open faces, a band
    course, a bone frieze of skulls in niches and a deep corbelled eave.
  - The belfry (48 wide, 48 tall), open on four sides under pointed arches, the great bronze bell hung from a bronze headstock. Neither bell has a
    clapper (the player brings it). Then the stepped crown and a bronze finial at 340.
Sub-meshes are split by section and material so each stays under 18k triangles and each collides on its own in Roblox.
New maps: Oss_Stone, Oss_StoneBase (the plinth), Oss_StoneDark and Oss_Bone (a frieze row, a skull face and plain bone in one atlas) at 2048, Oss_Bronze and Oss_Ice 1024, Oss_Void and Oss_Glow 256.
The snow reuses the Frostmere kit's Frost_Snow. The plinth's lantern niches hold Glow_Lanterns; the game adds the lights.
"""
from pathlib import Path

FAMILY = "ossuary"
__file__ = str(Path(__file__).resolve().parents[1] / "overworld" / "frostmere_common.py")  # the kit helpers resolve their siblings and ROOT from __file__
exec(compile(Path(__file__).read_text(encoding="utf-8"), "frostmere_common.py", "exec"), globals())

NAME = "Frost_OssuaryBellTower"
TOP = 340.0
STAGES = [(64.0, 96.0), (58.0, 76.0), (52.0, 56.0)]  # (width, height); stage 0 stands on the plinth at z 20
PLINTH_H = 20.0
BELFRY_W, BELFRY_H = 48.0, 48.0
EAVE = [10.0, 9.0, 8.0]  # cornice overhang per stage


# ------------------------------------------------------------------------------------------ maps
def ashlar(n, tile_studs, rows, base, seed, joint_px, chamfer_px, tone=0.12, grime=0.35, cracks=0.6):
    """Tileable coursed ashlar: `rows` courses in the tile, blocks 5..10 studs long, recessed joints, chamfered arrises, rain grime, rime on upper arrises."""
    R = np.random.default_rng(seed)
    px = n / tile_studs
    rh = n // rows
    yy, xx = np.mgrid[0:n, 0:n]
    row = yy // rh
    fy = (yy % rh).astype(float)
    hgt = np.zeros((n, n))
    tonemap = np.zeros((n, n))
    top_edge = np.zeros((n, n))
    for r in range(rows):
        ws, s = [], 0
        while s < n:
            w = int(R.uniform(5, 10) * px)
            ws.append(w)
            s += w
        ws[-1] -= s - n
        if ws[-1] < 3 * px and len(ws) > 1:
            ws[-2] += ws[-1]
            ws.pop()
        shift = int(R.uniform(0, n))
        edges = np.cumsum([0] + ws)
        m = row == r
        xs = (xx[m] + shift) % n
        k = np.searchsorted(edges, xs, side="right") - 1
        x0, x1 = edges[k], edges[k + 1]
        dxe = np.minimum(xs - x0, x1 - 1 - xs).astype(float)
        dye = np.minimum(fy[m], rh - 1 - fy[m])
        d = np.minimum(dxe, dye)
        prof = np.clip((d - joint_px) / chamfer_px, 0, 1)
        hgt[m] = prof * (0.75 + 0.25 * np.clip((d - joint_px) / (chamfer_px * 4), 0, 1))
        tones = R.uniform(1 - tone, 1 + tone, len(ws))
        tonemap[m] = tones[k] * (d > joint_px)
        top_edge[m] = np.exp(-np.clip(rh - 1 - fy[m] - joint_px, 0, None) / (chamfer_px * 1.5)) * (d > joint_px)
    f1, f2, pit = field(n, 1.5, seed + 1), field(n, 0.6, seed + 2), field(n, 0.3, seed + 3)
    rain = np.clip((field(n, 1.7, seed + 4, 4.0) - 0.4) * 0.5, 0, 1)  # broad, soft runs (narrow ones read as stripes)
    age = field(n, 2.2, seed + 5)  # large patches of older, darker stone
    cr = np.abs(field(n, 0.8, seed + 6))
    crack = np.exp(-(cr / 0.035) ** 2) * (field(n, 1.6, seed + 7) > 0.45) * cracks  # frost cracks, in patches
    joint = tonemap == 0
    c = np.array(base) * np.where(joint[..., None], 0.45, tonemap[..., None]) * (0.92 + 0.06 * f1[..., None])
    c = c * (1 - grime * rain[..., None]) + np.array([0.12, 0.11, 0.10]) * grime * rain[..., None] * 0.5
    c = c * (1 + 0.09 * age[..., None]) * (1 - 0.6 * crack[..., None])
    c = c * np.where(pit[..., None] > 1.7, 0.72, 1.0)
    c = c + (np.array([0.86, 0.90, 0.96]) - c) * (0.55 * top_edge[..., None])
    h = hgt * 0.6 + 0.05 * f1 + 0.025 * f2 - 0.06 * np.clip(pit - 1.5, 0, 2) - 0.2 * crack
    rough = np.where(joint, 0.96, 0.8 + 0.07 * f2 - 0.12 * top_edge)
    return c, h, rough


def stone_maps():
    c, h, r = ashlar(2048, 32.0, 8, (0.71, 0.66, 0.57), 6101, 7, 10)
    mk("Oss_Stone", c, h, r, 6.0)
    c, h, r = ashlar(2048, 32.0, 8, (0.52, 0.48, 0.42), 6105, 8, 11, tone=0.15, grime=0.5, cracks=0.9)
    mk("Oss_StoneBase", c, h, r, 7.0)
    c, h, r = ashlar(2048, 16.0, 8, (0.47, 0.43, 0.37), 6111, 6, 9, tone=0.08, grime=0.25, cracks=0.4)  # warm, to sit with the bone stone
    mk("Oss_StoneDark", c, h, r, 6.0)
    n = 256
    v = 0.03 + 0.01 * field(n, 1.0, 6121)
    mk("Oss_Void", np.repeat(v[..., None], 3, 2) * np.array([1.0, 1.0, 1.15]), v, np.full((n, n), 1.0), 1.0)
    g = np.linspace(-1, 1, 256)
    gv, gu = np.meshgrid(g, g, indexing="ij")
    gl = np.clip(1 - np.sqrt(gu ** 2 + gv ** 2) * 0.8, 0, 1)[..., None]
    mk("Oss_Glow", np.array([0.85, 0.38, 0.08]) * (1 - gl) + np.array([1.0, 0.86, 0.55]) * gl, np.full((256, 256), 0.5), np.full((256, 256), 0.4), 1.0)


def oss_ice():
    """Old glacier ice: pale, milky blue, white frost runs down the flutes, bluer deep in the hollows (the kit's Frost_Ice read toy-cyan at this size)."""
    n = 1024
    f1, runs, deep = field(n, 1.3, 6151), field(n, 1.0, 6152, 8.0), field(n, 1.9, 6153)
    frost = np.clip((runs - 0.3) * 0.9, 0, 1)
    col = np.array([0.66, 0.79, 0.88]) * (0.94 + 0.05 * f1[..., None])
    col = col * (1 - 0.3 * np.clip(-deep, 0, 1)[..., None]) + np.array([0.30, 0.52, 0.70]) * 0.3 * np.clip(-deep, 0, 1)[..., None]
    col = col + (np.array([0.93, 0.96, 0.99]) - col) * frost[..., None] * 0.8
    mk("Oss_Ice", col, 0.5 + 0.08 * f1 + 0.05 * runs, 0.18 + 0.45 * frost + 0.06 * f1, 3.0)


def _skull(u, v, cx, cy, s):
    """Height, dark mask and silhouette of a skull face drawn at (cx, cy) with half-width s, in pixels; u, v pixel grids. Skull y runs -1.04..1.3."""
    x, y = (u - cx) / s, (v - cy) / s
    cran = np.clip(1 - x ** 2 - ((y - 0.25) / 1.05) ** 2, 0, 1)
    jaw = np.clip(1 - (x / 0.62) ** 2 - ((y + 0.62) / 0.42) ** 2, 0, 1)
    cheek = np.clip(1 - (x / 0.86) ** 2 - ((y + 0.1) / 0.5) ** 2, 0, 1)
    body = np.maximum(np.maximum(np.sqrt(cran), np.sqrt(jaw) * 0.85), np.sqrt(cheek) * 0.9)
    eye = np.zeros_like(x)
    for ex in (-0.38, 0.38):
        eye = np.maximum(eye, np.clip(1 - ((x - ex) / 0.27) ** 2 - ((y - 0.06) / 0.24) ** 2, 0, 1))
    nose = np.clip(1 - np.abs(x) / 0.12 - np.clip((y + 0.18) / 0.26, 0, None) - np.clip(-(y + 0.36) / 0.02, 0, None), 0, 1)
    teeth = ((np.abs(y + 0.55) < 0.12) & (np.abs(x) < 0.44)) * (np.abs(np.sin(x * 26)) > 0.25)
    dark = np.clip(np.sqrt(eye) * 1.4 + nose * 1.6, 0, 1)
    h = body * 0.9 - dark * 0.8 - teeth * 0.08
    return h, dark, body > 0.02


SK_S = 440.0 / 2048  # the projected skull face's half-width in UV


def bone_maps():
    """Oss_Bone atlas: top half a frieze row (4 skulls in pointed niches with crossed bones between), bottom-left a skull face for front-projected
    skulls, bottom-right plain bone."""
    n = 2048
    v, u = np.mgrid[0:n, 0:n].astype(float)
    f1, f2, pit = field(n, 1.6, 6131), field(n, 0.8, 6132), field(n, 0.25, 6133)
    h = 0.5 + 0.06 * f1 + 0.03 * f2 - 0.05 * np.clip(pit - 1.5, 0, 2)
    dark = np.zeros((n, n))
    top = v >= 1024
    vy = v - 1024
    for k in range(4):
        cx = (k + 0.5) * 512
        nx = (u - cx) / 190
        ny = (vy - 120) / 700
        apex = 1 - np.abs(nx) ** 1.6
        niche = top & (np.abs(nx) < 1) & (ny > 0) & (ny < 0.55 + 0.45 * apex)
        h[niche] -= 0.35
        dark[niche] = np.maximum(dark[niche], 0.55)
        sh, sd, sm = _skull(u, vy, cx, 470, 150)
        m = top & sm
        h[m] = 0.18 + 0.55 * sh[m]
        dark[m] = sd[m]
        bx_ = (k + 1) * 512 % n
        for sgn in (-1, 1):  # crossed bones between the niches
            t = (u - bx_) * 0.7071 + sgn * (vy - 512) * 0.7071
            s = -(u - bx_) * sgn * 0.7071 + (vy - 512) * 0.7071
            dist = np.abs(s)
            mm = top & (((np.abs(t) < 260) & (dist < 26)) | ((np.abs(np.abs(t) - 260) < 40) & (dist < 52)))
            h[mm] = 0.25 + 0.4 * np.sqrt(np.clip(1 - (dist[mm] / 52) ** 2, 0, 1))
            dark[mm] = 0
    h[top & ((vy < 60) | (vy > 964))] += 0.15
    sh, sd, sm = _skull(u, v, 512, 512, 440)
    q = (u < 1024) & (v < 1024)
    h[q] = np.where(sm[q], 0.2 + 0.7 * sh[q], 0.2)
    dark[q] = np.where(sm[q], sd[q], 0.3)
    col = np.array([0.80, 0.76, 0.66]) * (0.9 + 0.07 * f1[..., None]) * (1 - 0.82 * dark[..., None])
    grime = np.clip((field(n, 1.2, 6134, 10.0) - 0.2) * 0.5, 0, 1)
    col = col * (1 - 0.35 * grime[..., None]) + np.array([0.18, 0.15, 0.10]) * 0.35 * grime[..., None]
    col = col * np.where(pit[..., None] > 1.8, 0.75, 1.0)
    mk("Oss_Bone", col, h, 0.72 + 0.1 * f2 + 0.2 * dark, 7.0)


def bronze_maps():
    n = 1024
    f1, f2 = field(n, 1.5, 6141), field(n, 1.1, 6142, 6.0)
    ver = np.clip((f2 * 0.8 + f1 * 0.35 - 0.85) * 1.5, 0, 1)  # verdigris in runs, most of the bell still bronze
    base = np.array([0.40, 0.27, 0.14]) * (0.9 + 0.08 * field(n, 0.8, 6143)[..., None])
    col = base * (1 - ver[..., None]) + np.array([0.30, 0.54, 0.47]) * ver[..., None]
    material("Oss_Bronze", save("Oss_Bronze_Color", col), save("Oss_Bronze_Roughness", 0.38 + 0.42 * ver, True),
             save("Oss_Bronze_Normal", nmap(0.5 + 0.06 * f1 + 0.04 * ver, 3.0), True), save("Oss_Bronze_Metal", 0.95 - 0.85 * ver, True))


# ------------------------------------------------------------------------------------------ geometry helpers
def boxuv(bm, faces, uvs, off):
    uvl = bm.loops.layers.uv.verify()
    for f in faces:
        f.normal_update()
        a = max(range(3), key=lambda i: abs(f.normal[i]))
        ua, va = (0, 1) if a == 2 else ((1 - a), 2)
        for l in f.loops:
            c = l.vert.co
            l[uvl].uv = (c[ua] / uvs + off[0], c[va] / uvs + off[1])


def prism(bm, pts, ext, uvs=16.0):
    """Convex polygon (3D points in one plane) extruded by ext; world box-projected UVs."""
    a = [bm.verts.new(Vector(p)) for p in pts]
    b = [bm.verts.new(Vector(p) + ext) for p in pts]
    fs = [bm.faces.new(a), bm.faces.new(b[::-1])]
    for i in range(len(pts)):
        j = (i + 1) % len(pts)
        fs.append(bm.faces.new((a[i], a[j], b[j], b[i])))
    boxuv(bm, fs, uvs, (rng.random(), rng.random()))


def fpt(rz, W, t, z, d):
    """A point on face rz (0 = the court face, -Y; pi/2 = +X; pi = back; -pi/2 = -X) of a square of half-width W: t along the face, d out from it.
    On the +X face t = Y; on the -X face t = -Y."""
    c, s = math.cos(rz), math.sin(rz)
    x, y = t, -(W + d)
    return Vector((x * c - y * s, x * s + y * c, z))


def dvec(rz, d0, d1):
    return fpt(rz, 0, 0, 0, d1) - fpt(rz, 0, 0, 0, d0)


FACES = [0.0, math.pi / 2, math.pi, -math.pi / 2]
OPEN = [0.0, math.pi / 2, -math.pi / 2]  # the court face and the flanks; the back is under the ice


def fbox(bm, rz, W, t0, t1, z0, z1, d0, d1, bev=0.15, uvs=16.0, jag=0.0):
    """A bevelled box on face rz: t0..t1 along it, z0..z1, d0..d1 out from it."""
    p = fpt(rz, W, (t0 + t1) / 2, 0, (d0 + d1) / 2)
    bx(bm, p.x, p.y, z0, abs(t1 - t0), abs(d1 - d0), z1 - z0, rz=rz, bev=bev, uvs=uvs, jag=jag)


def frustum(bm, hw0, hw1, z0, h, uvs=16.0, cx=0.0, cy=0.0):
    """Square frustum, half-width hw0 at z0 to hw1 at z0 + h (a sloped cornice, a weathered cap)."""
    q = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    lo = [bm.verts.new(Vector((cx + sx * hw0, cy + sy * hw0, z0))) for sx, sy in q]
    hi = [bm.verts.new(Vector((cx + sx * hw1, cy + sy * hw1, z0 + h))) for sx, sy in q]
    fs = [bm.faces.new(lo[::-1]), bm.faces.new(hi)]
    for i in range(4):
        j = (i + 1) % 4
        fs.append(bm.faces.new((lo[i], lo[j], hi[j], hi[i])))
    boxuv(bm, fs, uvs, (rng.random(), rng.random()))


def arch(a, R, ring, n=8):
    """Pointed arch on a span of half-width a, radius R (>= a): inner and outer (ring thick) left-half points (t, dz) from the springing, apex last."""
    c = R - a
    th_i, th_o = math.acos(c / R), math.acos(c / (R + ring))
    inner = [(c - R * math.cos(th_i * i / n), R * math.sin(th_i * i / n)) for i in range(n + 1)]
    outer = [(c - (R + ring) * math.cos(th_o * i / n), (R + ring) * math.sin(th_o * i / n)) for i in range(n + 1)]
    return inner, outer


def arch_ring(bm, rz, W, a, R, ring, z0, d0, d1, n=8, uvs=16.0, t0=0.0):
    """Voussoirs of a pointed arch centred at t0 on face rz, standing d0..d1 out from it."""
    inner, outer = arch(a, R, ring, n)
    for sgn in (1, -1):
        for i in range(n):
            pts = [fpt(rz, W, t0 + sgn * t, z0 + z, d0) for t, z in (inner[i], inner[i + 1], outer[i + 1], outer[i])]
            prism(bm, pts, dvec(rz, d0, d1), uvs)


def spandrels(bm, rz, W, a, R, z0, ztop, d0, d1, n=8, uvs=16.0):
    """Infill between a pointed arch's intrados and a level top, d0..d1 (negative d is into the wall)."""
    inner, _ = arch(a, R, 0.0, n)
    for sgn in (1, -1):
        for i in range(n):
            (ta, za), (tb, zb) = inner[i], inner[i + 1]
            pts = [fpt(rz, W, sgn * ta, z0 + za, d0), fpt(rz, W, sgn * tb, z0 + zb, d0), fpt(rz, W, sgn * tb, ztop, d0), fpt(rz, W, sgn * ta, ztop, d0)]
            prism(bm, pts, dvec(rz, d0, d1), uvs)


def band(bm, rz, W, half, z0, h, proj, tile_w):
    """A Bone frieze strip on face rz: a frieze row (4 niches) about every tile_w studs, the row's height mapped to the atlas's top half."""
    uvl = bm.loops.layers.uv.verify()
    before = set(bm.faces)
    fbox(bm, rz, W, -half, half, z0, z0 + h, -0.5, proj, bev=0.0)
    tiles = max(1, round(2 * half / tile_w))
    out = dvec(rz, 0, 1)
    for f in [f for f in bm.faces if f not in before]:
        f.normal_update()
        front = f.normal.dot(out) > 0.9
        for l in f.loops:
            c = l.vert.co
            t = c.x * math.cos(rz) + c.y * math.sin(rz)  # fpt's t
            fz = min(max((c.z - z0) / h, 0.0), 1.0)
            l[uvl].uv = ((t + half) / (2 * half) * tiles, 0.5 + 0.5 * fz) if front else (0.75 + 0.2 * (t + half) / (2 * half), 0.1 + 0.3 * fz)


def skull(bm, x, y, z, s, rz=0.0, tilt=0.0):
    """A front-facing skull (cranium, the jaw lost) s studs tall; UVs front-projected onto the Oss_Bone skull face. Its base sits at z."""
    uvl = bm.loops.layers.uv.verify()
    before = set(bm.faces)
    vs = bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=8, radius=0.5)["verts"]
    for v in vs:
        cx, cy, cz = v.co
        v.co = Vector((cx * (0.92 - 0.25 * max(0.0, -cz) ** 2) * s, cy * (0.9 if cy < 0 else 0.75) * s, (cz * 1.05 + (0.08 if cz > 0 else 0.0)) * s))
    zlo, zhi = -0.525 * s, 0.605 * s
    for f in [f for f in bm.faces if f not in before]:
        for l in f.loops:
            c = l.vert.co
            sy = -1.04 + (c.z - zlo) / (zhi - zlo) * 2.34
            l[uvl].uv = (0.25 + c.x / (0.46 * s) * SK_S, 0.25 + sy * SK_S)
    m = Matrix.Rotation(rz, 3, "Z") @ Matrix.Rotation(tilt, 3, "X")
    bmesh.ops.rotate(bm, verts=vs, cent=Vector((0, 0, 0)), matrix=m)
    bmesh.ops.translate(bm, verts=vs, vec=Vector((x, y, z - zlo)))


def bone_end(bm, x, y, z, r, length, uv0):
    """A long bone seen end-on in an ossuary course: a short cylinder from y back along +Y; UVs in the atlas's plain quadrant."""
    uvl = bm.loops.layers.uv.verify()
    before = set(bm.faces)
    bmesh.ops.create_cone(bm, cap_ends=True, segments=8, radius1=r * 1.1, radius2=r * 1.3, depth=length,
                          matrix=Matrix.Translation(Vector((x, y + length / 2, z))) @ Matrix.Rotation(math.pi / 2, 4, "X"))
    for f in [f for f in bm.faces if f not in before]:
        for l in f.loops:
            c = l.vert.co
            l[uvl].uv = (uv0[0] + 0.05 * (c.x - x) / r, uv0[1] + 0.05 * (c.z - z) / r)


def lathe_bell(bm, H, R, z_lip, x=0.0, y=0.0, seg=48):
    """A hollow bell: crown at z_lip + H, lip radius R, no clapper; three canons on the crown."""
    o = [(0.02, 1.0), (0.50, 1.0), (0.60, 0.95), (0.60, 0.80), (0.63, 0.60), (0.70, 0.40), (0.82, 0.20), (0.94, 0.08), (1.0, 0.02), (1.0, 0.0)]
    i_ = [(0.89, 0.0), (0.86, 0.06), (0.75, 0.18), (0.62, 0.38), (0.55, 0.60), (0.52, 0.80), (0.44, 0.92), (0.02, 0.93)]
    lathe(bm, [(r * R, z * H) for r, z in o + i_], x=x, y=y, z0=z_lip, seg=seg, turns=6, uvs=4.0)
    for k in range(3):
        a = k * math.pi / 3
        pts = [Vector((x + math.cos(a) * R * 0.25 * s, y + math.sin(a) * R * 0.25 * s, z_lip + H - 0.1 + R * 0.32 * math.sin(math.pi * (s + 1) / 2)))
               for s in (-1, -0.5, 0, 0.5, 1)]
        tube(bm, pts, [R * 0.05] * 5, sides=6)


def ice_mass(bm, cx, cy, r, h, seed, lean=(0.0, 0.0), sides=44, rings=24, flutes=11, top=0.3, squash=(1.0, 1.0), uvs=24.0):
    """A fluted heap of old ice: rings of a wandering radius narrowing upward, the top leaning toward the tower, faceted (flat shaded)."""
    R = random.Random(seed)
    ph, sd = R.uniform(0, TAU), R.uniform(0, 100)
    uvl = bm.loops.layers.uv.verify()
    rows = []
    for j in range(rings + 1):
        f = j / rings
        z = -3.0 + (h + 3.0) * f
        rad = r * (1 - (1 - top) * f ** 1.3)
        ox, oy = cx + lean[0] * f * f, cy + lean[1] * f * f
        row = []
        for k in range(sides):
            a = TAU * k / sides
            m = 1 + 0.09 * math.sin(flutes * a + ph + 2.2 * f) + 0.22 * noise.noise(Vector((math.cos(a) * 1.6 + sd, math.sin(a) * 1.6, f * 3.5)))
            dz = 2.5 * noise.noise(Vector((a * 2, f * 5, sd))) if 0 < j < rings else 0.0
            row.append(bm.verts.new(Vector((ox + math.cos(a) * rad * m * squash[0], oy + math.sin(a) * rad * m * squash[1], z + dz))))
        rows.append(row)
    per = max(1, round(TAU * r / uvs))
    for j in range(rings):
        for k in range(sides):
            k2 = (k + 1) % sides
            fc = bm.faces.new((rows[j][k], rows[j][k2], rows[j + 1][k2], rows[j + 1][k]))
            for l, kk in zip(fc.loops, (k, k + 1, k + 1, k)):
                l[uvl].uv = (kk / sides * per, l.vert.co.z / uvs)
    tip = bm.verts.new(Vector((cx + lean[0] * 1.08, cy + lean[1] * 1.08, h + r * top * 0.5)))
    for k in range(sides):
        fc = bm.faces.new((rows[-1][k], rows[-1][(k + 1) % sides], tip))
        for l in fc.loops:
            l[uvl].uv = ((l.vert.co.x - cx) / uvs, (l.vert.co.y - cy) / uvs)
    fc = bm.faces.new(rows[0][::-1])
    for l in fc.loops:
        l[uvl].uv = ((l.vert.co.x - cx) / uvs, (l.vert.co.y - cy) / uvs)


def icicles(bm, rz, W, half, z, count, seed, lmax):
    R = random.Random(seed)
    for _ in range(count):
        t = R.uniform(-half, half)
        L = R.uniform(0.25, 1.0) ** 1.6 * lmax + 1.5
        p = fpt(rz, W, t, 0.0, R.uniform(-0.6, 0.2))
        cyl(bm, p.x, p.y, z - L, 0.05, R.uniform(0.35, 0.8) * (0.4 + L / lmax), L, seg=6, uvs=6.0)


# ------------------------------------------------------------------------------------------ the tower
def tower():
    rng.seed(6200)
    R = random.Random(6200)
    S_pl, S = bmesh.new(), [bmesh.new() for _ in STAGES]
    S_bel, S_cr = bmesh.new(), bmesh.new()
    T_lo, T_mid, T_hi = bmesh.new(), bmesh.new(), bmesh.new()
    VOID, BONE_P, BONE_F, BRZ, ICE_B, ICE_S, ICE_F, SNOW, GLOW = (bmesh.new() for _ in range(9))
    NICHES = (-43.0, -26.0, 26.0, 43.0)  # lantern niches in the plinth's court face, either side of the porch

    # --- plinth: battered core, rusticated courses on the court face and flanks, a stepped base moulding and a cornice
    PW, PB, PF = 56.0, 68.0, -32.0  # half-width, back, court face (y)
    pa, pR, pz = 8.0, 11.0, 8.0  # the porch: half-span, arch radius, springing
    FW = -PF  # the court face's half-width in fpt terms

    def side_span(rz, ext_front=0.0, inset=0.0):
        """t range of a flank (rz = +-pi/2) from the court face (extended by ext_front) to the back."""
        return (PF - ext_front + inset, PB) if rz > 0 else (-PB, -PF + ext_front - inset)

    bx(S_pl, (-PW + 1 - pa) / 2, (PF + 1 + PB) / 2, 0, PW - 1 - pa, PB - PF - 1, PLINTH_H, bev=0.0, uvs=32)
    bx(S_pl, (PW - 1 + pa) / 2, (PF + 1 + PB) / 2, 0, PW - 1 - pa, PB - PF - 1, PLINTH_H, bev=0.0, uvs=32)
    bx(S_pl, 0, (PF + 8 + PB) / 2, 0, 2 * pa, PB - PF - 8, PLINTH_H, bev=0.0, uvs=32)
    for dz, pr in ((0.0, 2.2), (1.4, 1.5), (2.6, 0.8)):  # base moulding, stepped
        for t0, t1 in ((-PW - pr, -pa - 1.8), (pa + 1.8, PW + pr)):
            fbox(T_lo, 0.0, FW, t0, t1, dz, dz + 1.4, -1, pr, bev=0.12)
        for rz in (math.pi / 2, -math.pi / 2):
            fbox(T_lo, rz, PW, *side_span(rz, pr), dz, dz + 1.4, -1, pr, bev=0.12)
    for c in range(4):  # rusticated courses, each set back a little (the batter)
        z0, inset = 4.0 + c * 3.6, 0.35 * c
        for rz in OPEN:
            W = (FW if rz == 0.0 else PW) - inset
            span = (-PW + inset, PW - inset) if rz == 0.0 else side_span(rz, 0.0, inset)
            t = span[0]
            while t < span[1] - 0.5:
                L = min(R.uniform(6.0, 10.0), span[1] - t)
                gaps = [(-pa - 2, pa + 2)] + ([(tc - 3.2, tc + 3.2) for tc in NICHES] if c < 3 else []) if rz == 0.0 else []
                hit = next(((lo, hi) for lo, hi in gaps if t + L > lo and t < hi), None)
                if hit:  # leave the porch mouth, its jambs and the niches open
                    if t < hit[0] - 1.0:
                        L = hit[0] - t
                    else:
                        t = hit[1]
                        continue
                fbox(S_pl, rz, W, t + 0.18, t + L - 0.18, z0 + 0.18, z0 + 3.42, -0.5, 0.9 + R.uniform(-0.15, 0.2), bev=0.45, uvs=32)
                t += L
    for t0, t1 in ((-PW - 1.5, -pa - 2), (pa + 2, PW + 1.5)):  # cornice
        fbox(T_lo, 0.0, FW, t0, t1, PLINTH_H - 2.2, PLINTH_H, -1, 1.6, bev=0.2)
    fbox(T_lo, 0.0, FW, -pa - 2, pa + 2, PLINTH_H - 1.2, PLINTH_H, -1, 1.6, bev=0.2)
    for rz in (math.pi / 2, -math.pi / 2):
        fbox(T_lo, rz, PW, *side_span(rz, 1.5), PLINTH_H - 2.2, PLINTH_H, -1, 1.6, bev=0.2)
    for x0, x1 in ((-PW, -34.0), (34.0, PW)):  # snow on the plinth's shoulders (the shaft covers the middle)
        bx(SNOW, (x0 + x1) / 2, (PF + PB) / 2, PLINTH_H, x1 - x0 + 2.6, PB - PF + 1.0, 0.9, bev=0.35, jag=0.4, uvs=12)

    # --- the porch: a pointed recess 16 wide in the court face, jambs, voussoirs and hood, the ossuary wall and the mourning bell
    inner, _ = arch(pa, pR, 0.0)
    apex = pz + inner[-1][1]
    spandrels(T_lo, 0.0, FW, pa, pR, pz, PLINTH_H, -8.0, 0.0)
    for sgn in (-1, 1):
        t0, t1 = sorted((sgn * pa, sgn * (pa + 1.8)))
        fbox(T_lo, 0.0, FW, t0, t1, 0.8, pz - 1.2, -0.5, 1.2, bev=0.2)  # jamb shafts
        c_ = sgn * (pa + 0.9)
        fbox(T_lo, 0.0, FW, c_ - 1.6, c_ + 1.6, pz - 1.2, pz, -0.5, 1.6, bev=0.25)  # capitals
        fbox(T_lo, 0.0, FW, c_ - 1.5, c_ + 1.5, 0, 0.8, -0.5, 1.5, bev=0.2)  # bases
    arch_ring(T_lo, 0.0, FW, pa, pR, 2.4, pz, -0.5, 1.2, n=9)
    arch_ring(T_lo, 0.0, FW, pa + 2.4, pR + 2.4, 0.9, pz, -0.5, 1.8, n=9)  # the hood mould
    bx(VOID, 0, PF + 8.2, 0, 2 * pa, 0.4, apex, bev=0.0)  # a dark backing behind the bone wall

    def halfw(zz):  # the porch opening's half-width at height zz
        if zz <= pz:
            return pa
        dz = zz - pz
        for (ta, za), (tb, zb) in zip(inner, inner[1:]):
            if za <= dz <= zb:
                return -(ta + (tb - ta) * (dz - za) / max(zb - za, 1e-6))
        return 0.0

    zc, row = 0.25, 0
    while True:  # courses of bone ends between rows of skulls, narrowing under the arch
        rh = 0.95 if row % 2 == 0 else 1.78
        lim = halfw(zc + rh) - 0.5
        if lim < 0.9:
            break
        if row % 2 == 0:
            n_ = int(2 * lim / 0.82)
            for i in range(n_):
                bone_end(BONE_P, -lim + (i + 0.5) * 2 * lim / n_, PF + 7.0, zc + 0.45, 0.32, 1.2, (0.78, 0.2))
        else:
            n_ = int(2 * lim / 1.72)
            for i in range(n_):
                skull(BONE_P, -lim + (i + 0.5) * 2 * lim / n_, PF + 7.4, zc + 0.04, 1.55, rz=R.uniform(-0.25, 0.25), tilt=R.uniform(-0.12, 0.12))
        zc += rh
        row += 1
    # the portal: an outer order, flanking piers and a steep gable over the porch carrying a great skull, so the door reads from the court
    arch_ring(T_lo, 0.0, FW, pa + 3.3, pR + 3.3, 2.0, pz, -0.5, 2.4, n=9)
    for sgn in (-1, 1):
        t0, t1 = sorted((sgn * (pa + 5.6), sgn * (pa + 9.4)))
        fbox(T_lo, 0.0, FW, t0, t1, 0, 27.0, -0.5, 2.6, bev=0.3)
        prism(T_lo, [fpt(0.0, FW, t0, 27.0, -0.5), fpt(0.0, FW, t1, 27.0, -0.5), fpt(0.0, FW, (t0 + t1) / 2, 32.0, -0.5)], dvec(0.0, -0.5, 2.6), 16)
    prism(T_lo, [fpt(0.0, FW, -(pa + 5.6), 21.0, -0.5), fpt(0.0, FW, pa + 5.6, 21.0, -0.5), fpt(0.0, FW, 0.0, 37.0, -0.5)], dvec(0.0, -0.5, 1.6), 16)
    prism(T_lo, [fpt(0.0, FW, -(pa + 6.6), 20.4, 1.0), fpt(0.0, FW, pa + 6.6, 20.4, 1.0), fpt(0.0, FW, 0.0, 38.4, 1.0)], dvec(0.0, 1.0, 2.3), 16)
    prism(VOID, [fpt(0.0, FW, -5.0, 23.0, 2.3), fpt(0.0, FW, 5.0, 23.0, 2.3), fpt(0.0, FW, 0.0, 32.5, 2.3)], dvec(0.0, 2.3, 2.4), 8)
    skull(BONE_P, 0.0, PF - 2.4, 24.4, 5.0)  # its brow 4.7 past the court face, still inside the 6-stud margin
    for tc in NICHES:  # lantern niches: a dark pointed recess, a framed head, a sill and a glowing stone lantern
        nz, nw, nh = 6.5, 3.2, 6.0
        inner_n, _ = arch(nw / 2, nw * 0.75, 0.0, 6)
        sp = nz + nh - inner_n[-1][1]
        prism(VOID, [fpt(0.0, FW, tc - nw / 2, nz, -1.0), fpt(0.0, FW, tc + nw / 2, nz, -1.0), fpt(0.0, FW, tc + nw / 2, sp, -1.0),
                     fpt(0.0, FW, tc - nw / 2, sp, -1.0)], dvec(0.0, -1.0, -0.9), 8)
        for sgn in (1, -1):
            for (a0, b0), (a1, b1) in zip(inner_n, inner_n[1:]):
                prism(VOID, [fpt(0.0, FW, tc + sgn * a0, sp + b0, -1.0), fpt(0.0, FW, tc + sgn * a1, sp + b1, -1.0), fpt(0.0, FW, tc, sp + b1, -1.0),
                             fpt(0.0, FW, tc, sp + b0, -1.0)], dvec(0.0, -1.0, -0.9), 8)
            j0, j1 = sorted((tc + sgn * nw / 2, tc + sgn * (nw / 2 + 1.0)))
            fbox(T_lo, 0.0, FW, j0, j1, nz - 0.2, sp, -1.0, 1.2, bev=0.15)
        arch_ring(T_lo, 0.0, FW, nw / 2, nw * 0.75, 1.0, sp, -1.0, 1.2, n=6, t0=tc)
        fbox(T_lo, 0.0, FW, tc - nw / 2 - 1.6, tc + nw / 2 + 1.6, nz - 1.6, nz, -1.0, 1.9, bev=0.2)
        fbox(T_lo, 0.0, FW, tc - nw / 2 - 1.6, tc + nw / 2 + 1.6, 3.6, nz - 1.6, -1.0, 0.9, bev=0.2)  # a plain panel under the sill
        fbox(T_lo, 0.0, FW, tc - nw / 2 - 1.2, tc + nw / 2 + 1.2, sp + nw * 0.75 + 1.2, 14.8, -1.0, 0.9, bev=0.2)  # the stone over the head
        fbox(T_lo, 0.0, FW, tc - 1.0, tc + 1.0, nz, nz + 0.5, -0.9, 0.5, bev=0.1)  # the lantern's foot
        fbox(GLOW, 0.0, FW, tc - 0.75, tc + 0.75, nz + 0.5, nz + 2.6, -0.8, 0.4, bev=0.08)
        fbox(T_lo, 0.0, FW, tc - 1.05, tc + 1.05, nz + 2.6, nz + 3.2, -0.9, 0.55, bev=0.12)  # its cap
        fbox(SNOW, 0.0, FW, tc - nw / 2 - 1.4, tc + nw / 2 + 1.4, nz, nz + 0.4, 0.0, 1.8, bev=0.12, uvs=12)
    # the mourning bell, hung from a bronze bracket out of the back wall; lip 9 above the court, so it can be reached
    by = PF + 4.2
    bx(BRZ, 0, (by + PF + 8.0) / 2, 15.0, 0.9, PF + 8.0 - by + 0.4, 0.8, bev=0.1)
    bx(BRZ, 0, by, 13.9, 0.7, 0.7, 1.9, bev=0.1)
    lathe_bell(BRZ, 4.6, 2.6, 9.0, y=by, seg=32)

    # --- the shaft: three stages
    z = PLINTH_H
    lancet_h, lancet_w, frieze_h = [26.0, 22.0, 18.0], [6.0, 5.0, 4.2], [7.0, 6.0, 5.2]
    for k, (w, h) in enumerate(STAGES):
        W, top = w / 2, z + h
        trim = (T_lo, T_mid, T_hi)[k]
        bx(S[k], 0, 0, z, w, w, h + 0.5, bev=0.0, uvs=32)
        fz = top - 9.0 - frieze_h[k]  # the frieze's foot; the band course is under it, the corbel table over it
        bw, p = 10.0 - 2 * k, 8.0 - 2 * k
        z1, z2 = z + h * 0.42, fz - 1.8 - 0.9 * p - 0.5
        for rz in FACES:  # paired buttresses at each corner with two set-offs, stopping under the band course
            for sgn in (-1, 1):
                t0, t1 = (W - bw, W) if sgn > 0 else (-W, -W + bw)
                along = fpt(rz, W, t1, 0, 0) - fpt(rz, W, t0, 0, 0)
                fbox(S[k], rz, W, t0, t1, z, z1, -0.5, p, bev=0.3, uvs=32)
                prism(S[k], [fpt(rz, W, t0, z1, -0.5), fpt(rz, W, t0, z1, p), fpt(rz, W, t0, z1 + 0.5 * p, 0.6 * p), fpt(rz, W, t0, z1 + 0.5 * p, -0.5)], along, 32)
                fbox(S[k], rz, W, t0 + 0.4, t1 - 0.4, z1 + 0.5 * p - 0.01, z2, -0.5, 0.6 * p, bev=0.3, uvs=32)
                prism(S[k], [fpt(rz, W, t0 + 0.4, z2, -0.5), fpt(rz, W, t0 + 0.4, z2, 0.6 * p), fpt(rz, W, t0 + 0.4, z2 + 0.9 * p, -0.5)],
                      fpt(rz, W, t1 - 0.4, 0, 0) - fpt(rz, W, t0 + 0.4, 0, 0), 32)
                q = [fpt(rz, W, t0 + 0.2, z1 + 0.15, p + 0.3), fpt(rz, W, t0 + 0.2, z1 + 0.5 * p + 0.15, 0.6 * p),
                     fpt(rz, W, t0 + 0.2, z1 + 0.5 * p + 0.9, 0.6 * p - 0.3), fpt(rz, W, t0 + 0.2, z1 + 0.8, p - 0.1)]
                prism(SNOW, q, fpt(rz, W, t1 - 0.2, 0, 0) - fpt(rz, W, t0 + 0.2, 0, 0), 12)
        o = EAVE[k]
        for rz in FACES:  # band course, bone frieze, its fillet, the corbel table
            fbox(trim, rz, W, -W - 1.4, W + 1.4, fz - 1.8, fz, -0.5, 1.4, bev=0.25)
            band(BONE_F, rz, W, W, fz, frieze_h[k], 0.35, frieze_h[k] * 3.2)
            fbox(trim, rz, W, -W - 0.4, W + 0.4, fz + frieze_h[k], fz + frieze_h[k] + 0.8, -0.5, 0.9, bev=0.15)
            nc = max(4, round(2 * W / 6.5))
            for i in range(nc + 1):
                t = -W + 2 * W * i / nc
                for j, (pz0, pz1, pr) in enumerate(((top - 9.0, top - 6.0, 0.35), (top - 6.0, top - 3.0, 0.65), (top - 3.0, top, 0.95))):
                    fbox(trim, rz, W, t - 1.3 + 0.15 * j, t + 1.3 - 0.15 * j, pz0, pz1, -0.5, o * pr, bev=0.2)
        bx(trim, 0, 0, top - 0.6, 2 * (W + o), 2 * (W + o), 0.6, bev=0.15)  # the eave's soffit
        frustum(trim, W + o + 0.01, W + o - 2.6, top, 3.4, uvs=16)  # its sloped cornice
        frustum(SNOW, W + o - 0.4, W + o - 3.2, top + 2.9, 1.3, uvs=12)
        for rz in FACES:
            if not (rz == 0.0 and k == 0):
                icicles(ICE_F, rz, W + o - 0.6, W + o - 1.0, top - 0.6, 26 if rz == math.pi else 14, 6300 + k * 10 + int(rz * 7), 12.0 - 2 * k)
        # lancets on the court face and the flanks: a dark panel in a projecting pointed frame, a sill with snow
        lw, lh = lancet_w[k], lancet_h[k]
        zl = z + (h - frieze_h[k] - 9.0) * 0.5 - lh * 0.5
        R_ = lw * 0.75
        inner_l, _ = arch(lw / 2, R_, 0.0)
        spring = zl + lh - inner_l[-1][1]
        thin = lambda rz: dvec(rz, 0.05, 0.15)  # noqa: E731
        for rz in OPEN:
            for c in (-1, 0, 1):
                t = c * (w - 2 * bw) / 3.3
                prism(VOID, [fpt(rz, W, t - lw / 2, zl, 0.05), fpt(rz, W, t + lw / 2, zl, 0.05), fpt(rz, W, t + lw / 2, spring, 0.05),
                             fpt(rz, W, t - lw / 2, spring, 0.05)], thin(rz), 8)
                for sgn in (1, -1):
                    for (a0, b0), (a1, b1) in zip(inner_l, inner_l[1:]):
                        prism(VOID, [fpt(rz, W, t + sgn * a0, spring + b0, 0.05), fpt(rz, W, t + sgn * a1, spring + b1, 0.05),
                                     fpt(rz, W, t, spring + b1, 0.05), fpt(rz, W, t, spring + b0, 0.05)], thin(rz), 8)
                    j0, j1 = sorted((t + sgn * lw / 2, t + sgn * (lw / 2 + 0.9)))
                    fbox(trim, rz, W, j0, j1, zl, spring, -0.5, 1.1, bev=0.15)  # jambs
                arch_ring(trim, rz, W, lw / 2, R_, 0.9, spring, -0.5, 1.1, n=6, t0=t)
                fbox(trim, rz, W, t - lw / 2 - 1.4, t + lw / 2 + 1.4, zl - 1.2, zl, -0.5, 1.8, bev=0.2)  # sill
                fbox(SNOW, rz, W, t - lw / 2 - 1.2, t + lw / 2 + 1.2, zl, zl + 0.45, 0.2, 1.7, bev=0.15, uvs=12)
        z = top

    # --- the belfry: four corner piers, pointed openings on all four faces, spandrels, a floor, a parapet and the head course
    B = BELFRY_W / 2
    zb = z
    bx(T_hi, 0, 0, zb, BELFRY_W, BELFRY_W, 2.0, bev=0.2)
    oa, oR = 12.0, 15.0
    spring = zb + 26.0
    for sx in (-1, 1):
        for sy in (-1, 1):
            bx(S_bel, sx * (B - 6), sy * (B - 6), zb, 12.0, 12.0, BELFRY_H, bev=0.3, uvs=32)
            for ax, ay in ((sx * (B - 12.6), sy * (B - 6)), (sx * (B - 6), sy * (B - 12.6))):  # attached shafts on the opening jambs
                cyl(T_hi, ax, ay, zb + 2.0, 1.1, 1.1, spring - zb - 3.4, seg=10, uvs=8)
                bx(T_hi, ax, ay, spring - 1.4, 3.4, 3.4, 1.4, bev=0.25)
    for rz in FACES:
        spandrels(S_bel, rz, B, oa, oR, spring, zb + BELFRY_H, -12.0, 0.0, n=9, uvs=32)
        arch_ring(T_hi, rz, B, oa, oR, 2.2, spring, -0.5, 1.2, n=9)
        arch_ring(T_hi, rz, B, oa - 1.4, oR - 1.4, 1.4, spring, -12.0, -10.4, n=9)  # an inner order seen through the opening
        fbox(T_hi, rz, B, -oa, oa, zb + 2.0, zb + 6.5, -2.0, -0.6, bev=0.2)  # parapet
        fbox(T_hi, rz, B, -oa - 0.2, oa + 0.2, zb + 6.5, zb + 7.4, -2.4, -0.2, bev=0.2)  # its coping
        fbox(SNOW, rz, B, -oa, oa, zb + 7.4, zb + 7.9, -2.3, -0.3, bev=0.15, uvs=12)
        icicles(ICE_F, rz, B + 0.9, oa + 2.0, zb + BELFRY_H + 0.6, 12 if rz == math.pi else 6, 6400 + int(rz * 7), 7.0)
        for i in range(9):
            t = -B + 2 * B * i / 8
            fbox(T_hi, rz, B, t - 1.1, t + 1.1, zb + BELFRY_H - 2.0, zb + BELFRY_H + 0.6, -0.5, 3.2, bev=0.2)
    zh = zb + BELFRY_H
    bx(T_hi, 0, 0, zh, BELFRY_W + 8.0, BELFRY_W + 8.0, 0.6, bev=0.15)
    frustum(T_hi, B + 4.0, B + 1.6, zh + 0.6, 3.0, uvs=16)
    frustum(SNOW, B + 3.6, B + 1.4, zh + 3.4, 1.0, uvs=12)
    for sx in (-1, 1):  # squat corner pinnacles break the belfry's box against the sky
        for sy in (-1, 1):
            px, py = sx * (B - 1.0), sy * (B - 1.0)
            bx(S_cr, px, py, zh + 3.0, 5.0, 5.0, 7.0, bev=0.3, uvs=32)
            bx(T_hi, px, py, zh + 9.6, 6.0, 6.0, 1.0, bev=0.2)
            frustum(S_cr, 2.8, 0.25, zh + 10.6, 8.0, uvs=32, cx=px, cy=py)
            frustum(SNOW, 2.9, 1.4, zh + 10.5, 2.0, uvs=12, cx=px, cy=py)
    # the great bell and its headstock
    bx(BRZ, 0, 0, zb + 35.0, BELFRY_W - 8.0, 3.4, 3.4, bev=0.3)
    for sx in (-1, 1):
        bx(BRZ, sx * 3.2, 0, zb + 32.6, 1.2, 2.6, 2.6, bev=0.15)
    lathe_bell(BRZ, 21.0, 10.0, zb + 12.5, seg=56)
    z = zh + 3.6

    # --- the crown: stepped slabs, each with a weathered top and snow, a pyramidal cap and the bronze finial
    for w, h in ((44.0, 7.0), (35.0, 6.5), (27.0, 6.0), (19.0, 5.5)):
        bx(S_cr, 0, 0, z, w, w, h - 1.6, bev=0.3, uvs=32)
        frustum(T_hi, w / 2 + 0.8, w / 2 - 1.4, z + h - 1.6, 1.6, uvs=16)
        frustum(SNOW, w / 2 + 0.3, w / 2 - 1.6, z + h - 0.15, 0.7, uvs=12)
        z += h
    frustum(S_cr, 9.5, 3.0, z, 4.5, uvs=32)
    z += 4.5
    fin = [(0.02, 0.0), (2.6, 0.0), (2.6, 0.7), (1.6, 1.2), (1.4, 1.6), (2.4, 2.6), (2.9, 3.6), (2.4, 4.6), (1.0, 5.3), (0.7, 5.6), (1.4, 5.9),
           (1.4, 6.3), (0.5, 6.6), (0.25, TOP - z - 0.2), (0.02, TOP - z)]
    lathe(BRZ, fin, z0=z, seg=24, turns=3, uvs=3.0)

    # --- the ice: heaped on the fall side (+Y) to two thirds of the height, thinner tongues round the flanks, none on the court face
    ice_mass(ICE_B, 0.0, 58.0, 44.0, 228.0, 6501, lean=(0.0, -14.0), squash=(1.15, 0.8))
    ice_mass(ICE_B, -30.0, 66.0, 26.0, 150.0, 6502, lean=(6.0, -8.0))
    ice_mass(ICE_B, 32.0, 64.0, 24.0, 126.0, 6503, lean=(-5.0, -8.0))
    ice_mass(ICE_S, -44.0, 10.0, 18.0, 166.0, 6511, lean=(8.0, 2.0), squash=(0.8, 1.2), sides=36, rings=20)
    ice_mass(ICE_S, 44.0, 12.0, 16.0, 138.0, 6512, lean=(-7.0, 2.0), squash=(0.8, 1.2), sides=36, rings=20)
    ice_mass(ICE_S, -50.0, 38.0, 14.0, 96.0, 6513, lean=(4.0, -2.0), sides=30, rings=16)
    ice_mass(ICE_S, 50.0, 40.0, 13.0, 80.0, 6514, lean=(-4.0, -2.0), sides=30, rings=16)

    subs = [("Stone_Plinth", S_pl, "Oss_StoneBase"), ("Stone_Stage0", S[0], "Oss_Stone"), ("Stone_Stage1", S[1], "Oss_Stone"), ("Stone_Stage2", S[2], "Oss_Stone"),
            ("Stone_Belfry", S_bel, "Oss_Stone"), ("Stone_Crown", S_cr, "Oss_Stone"), ("Trim_Lower", T_lo, "Oss_StoneDark"), ("Trim_Middle", T_mid, "Oss_StoneDark"),
            ("Trim_Upper", T_hi, "Oss_StoneDark"), ("Void", VOID, "Oss_Void"), ("Bone_Porch", BONE_P, "Oss_Bone"), ("Bone_Frieze", BONE_F, "Oss_Bone"),
            ("Bronze", BRZ, "Oss_Bronze"), ("Ice_Back", ICE_B, "Oss_Ice"), ("Ice_Flanks", ICE_S, "Oss_Ice"), ("Ice_Fringe", ICE_F, "Oss_Ice"), ("Glow_Lanterns", GLOW, "Oss_Glow"),
            ("Snow", SNOW, "Frost_Snow")]
    for sub, bm, mat in subs:
        obj(NAME, sub, bm, MATS[mat], smooth=(sub == "Bronze"))


# ------------------------------------------------------------------------------------------ review renders
def hero_shots():
    sc = bpy.context.scene
    cam = sc.camera
    sc.world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.56, 0.66, 0.80, 1)
    sun = bpy.data.objects["sun"]
    sun.data.energy = 3.2
    sun.rotation_euler = (math.radians(55), 0.0, math.radians(-140))
    for o in bpy.data.objects:
        if o.name.startswith("Ref_Figure"):
            o.hide_render = False
            o.location = (-14.0, -40.0, 0.0)
    g = bpy.data.objects["Ground"]
    g.scale, g.location = (900, 900, 1), Vector((0, 0, 0))
    shots = [("court", (0, -236, 7), (0, 0, 168), 16), ("three_quarter", (-210, -300, 70), (0, 10, 170), 22),
             ("porch", (9, -66, 6), (0, -27, 11), 32), ("fall_side", (230, 210, 90), (0, 20, 150), 24),
             ("belfry", (-70, -150, 300), (0, 0, 280), 30)]
    out = []
    for name, eye, tgt, lens in shots:
        p = CAP / f"ossuary_tower_{name}.png"
        shoot(sc, cam, Vector(eye), Vector(tgt), lens, p, res=(1280, 960))
        out.append(p)
    return out


prep()
snow_mat()
stone_maps()
oss_ice()
bone_maps()
bronze_maps()
run_family([(NAME, tower)])
if not NORENDER:
    for p in hero_shots():
        print("OSS_SHOT", p.relative_to(ROOT), flush=True)
print("OSS_OK", flush=True)
