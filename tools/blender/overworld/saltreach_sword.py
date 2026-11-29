"""Saltreach Colossal Sword family (win-122): a three-storey greatsword driven at a slant into a ruined shrine platform, with pillared shrines.

  "C:/Program Files/Blender Foundation/Blender 5.2/blender" -b --python tools/blender/overworld/saltreach_sword.py     (env SALT_NORENDER=1, SALT_ONLY=...)

Spec: outputs/claude-open-world-2026-11-14/LANDMARK-BUILD-SPEC.md section 3, "Colossal Sword" (pieces Sword, ShrinePlatform, PillarShrine).
Supersedes: nothing (no sword landmark exists in tools/blender/** or BiomeDressing). Exec's saltreach_lib.py like saltreach_hero.py.
Pieces (1 BU = 1 stud, Blender Z up, front faces -Y):
  Salt_Colossal_Sword   pivot is where the blade enters the platform top; the blade runs 8 studs below it (buried), the rest leans ~11 deg.
                        Subs: Blade (Salt_Iron), Hilt (guard, wheel bosses, grip, pommel; Salt_Iron), Wraps (rotted grip cord, hanging strip;
                        Salt_Rope), Crust (salt caked where the blade bites and on the guard; Salt_Crust).
  Salt_Sword_Platform   60 x 60 two-tier hewn platform, upper tier heaved and split round the sword, steps on all four sides; top at z 4.5.
                        Subs: Lower, Upper, Steps (Salt_Stone), Drift (salt drifts banked on the windward side; Salt_Crust).
  Salt_Pillar_Shrine_A  intact four-column shrine with a stepped roof and finial; Salt_Pillar_Shrine_B the same shrine with a fallen column,
                        a split roof slab and drums on the plinth. Subs: Stone (Salt_Stone), Crust (Salt_Crust).
"""
from pathlib import Path

exec(compile((Path(__file__).resolve().parent / "saltreach_lib.py").read_text(encoding="utf-8"), "saltreach_lib.py", "exec"))

TOP = 4.5  # platform top; the sword pivot sits on it in the world, so the sword is modelled with z 0 at the platform top
TILT = Matrix.Rotation(math.radians(-11.0), 4, "X") @ Matrix.Rotation(math.radians(4.0), 4, "Y")  # leans away from the front steps, a little to the side


def blob(bm, c, R, seed, sub=3, k=0.2, uv=8.0):
    uvl = _uvl(bm)
    ox = Vector((seed, seed * 1.3, seed * 0.7))
    vs = bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)["verts"]
    for v in vs:
        u = v.co.copy()
        kk = 1 + k * fbm(u * 2 + ox, 2)
        v.co = Vector((u.x * R[0] * kk, u.y * R[1] * kk, u.z * R[2] * kk)) + Vector(c)
    for f in {f for v in vs for f in v.link_faces}:
        for l in f.loops:
            l[uvl].uv = (l.vert.co.x / uv + 0.3, (l.vert.co.z + l.vert.co.y) / uv + 0.3)


def moved(bm, build, matrix=None, offset=None, cent=(0, 0, 0)):
    """Run build(bm), then rotate (about cent) and translate only the verts it added. Old verts are marked in an int layer: a set of
    BMVert wrappers also matched verts built earlier, so each shard's tilt compounded onto the whole tier."""
    old = bm.verts.layers.int.get("old") or bm.verts.layers.int.new("old")
    for v in bm.verts:
        v[old] = 1
    build()
    vs = [v for v in bm.verts if v[old] == 0]
    if matrix is not None:
        bmesh.ops.rotate(bm, verts=vs, cent=Vector(cent), matrix=matrix)
    if offset is not None:
        bmesh.ops.translate(bm, verts=vs, vec=Vector(offset))
    bm.verts.layers.int.remove(old)  # last: removing a layer invalidates the BMVert handles in vs


# ------------------------------------------------------------------------------------------ the sword
NICKS = [(0.08, 1, 0.07, 0.010), (0.17, -1, 0.10, 0.012), (0.26, 1, 0.05, 0.008), (0.33, -1, 0.13, 0.015), (0.41, 1, 0.09, 0.011),
         (0.47, -1, 0.06, 0.008), (0.55, 1, 0.12, 0.014), (0.62, -1, 0.08, 0.010), (0.70, 1, 0.06, 0.009), (0.76, -1, 0.11, 0.013),
         (0.84, 1, 0.07, 0.010), (0.91, -1, 0.05, 0.008)]  # (t along the blade, edge side, depth as a fraction of half-width, half-length in t)


def blade(bm, z0=-8.0, z1=44.0, nz=200):
    """Lofted blade: lenticular section with a fuller on each face, edges nicked and pitted. Width grows a little toward the guard
    (the tip is buried). UVs: planar on each face, 7 x 11 studs a tile."""
    uvl = _uvl(bm)
    xs = [-1.0, -0.86, -0.55, -0.24, -0.12, 0.0, 0.12, 0.24, 0.55, 0.86, 1.0]
    rings = []
    for i in range(nz):
        z = z0 + (z1 - z0) * i / (nz - 1)
        t = (z - z0) / (z1 - z0)
        w = 3.7 + 0.7 * t ** 0.8
        th = 0.52 + 0.16 * t
        fuller = 0.15 * min(1.0, max(0.0, (0.93 - t) / 0.08)) * min(1.0, max(0.0, (t - 0.05) / 0.08))
        wl, wr = w, w
        for (tc, side, depth, hl) in NICKS:
            d = abs(t - tc) / hl
            if d < 1:
                cut = depth * w * (1 - d * d) * (0.75 + 0.25 * math.sin(tc * 91))
                if side > 0:
                    wr -= cut
                else:
                    wl -= cut
        top = []
        for x in xs:
            hw = wr if x > 0 else wl
            prof = max(0.0, 1 - abs(x) ** 1.35)
            y = 0.05 + (th - 0.05) * prof
            if abs(x) < 0.24:
                y -= fuller * (1 - (abs(x) / 0.24) ** 2)
            top.append((x * hw, y))
        sec = top + [(px, -py) for (px, py) in reversed(top[1:-1])]
        ring = []
        for (px, py) in sec:
            pit = 0.035 * fbm(Vector((px * 1.7, py * 3.0, z * 0.9)) + Vector((4.1, 0, 0)), 2)
            ring.append(bm.verts.new(Vector((px, py + (math.copysign(pit, py) if abs(py) > 0.06 else 0.0), z))))
        rings.append(ring)
    n = len(rings[0])
    for i in range(nz - 1):
        for k in range(n):
            f = bm.faces.new((rings[i][k], rings[i][(k + 1) % n], rings[i + 1][(k + 1) % n], rings[i + 1][k]))
            for l in f.loops:  # planar per face side (no ring-wise tiling, so no bands up the blade)
                co = l.vert.co
                l[uvl].uv = (co.x / 7.0 + (0.37 if f.calc_center_median().y < 0 else 0.0), co.z / 11.0)
    for ring, z in ((rings[0], z0), (rings[-1], z1)):  # caps (the bottom is buried, the top sits inside the guard)
        c = bm.verts.new(Vector((0, 0, z)))
        for k in range(n):
            f = bm.faces.new((c, ring[k], ring[(k + 1) % n]))
            for l in f.loops:
                l[uvl].uv = (l.vert.co.x / 4 + 0.5, l.vert.co.y / 4 + 0.5)


def boss(bm, x, y, z, r, d, seg=14):
    """Short disc on the Y axis."""
    moved(bm, lambda: cyl(bm, 0, 0, -d / 2, r, r * 0.92, d, seg=seg, uvs=2.0), matrix=Matrix.Rotation(math.radians(90), 3, "X"), offset=(x, y, z))


def wheel(bm, cx, cy, cz, R, spokes=8):
    """The house wheel emblem (the motif carved on the Bellwood lion shields): rim, hub and spokes in the XZ plane."""
    ring = [Vector((cx + R * math.cos(a), cy, cz + R * math.sin(a))) for a in np.linspace(0, TAU, 25)]
    tube(bm, ring, [0.32] * len(ring), sides=6, uvs=2.0)
    boss(bm, cx, cy, cz, R * 0.26, 0.7)
    for k in range(spokes):
        a = TAU * k / spokes
        tube(bm, [Vector((cx + R * 0.24 * math.cos(a), cy, cz + R * 0.24 * math.sin(a))), Vector((cx + R * 0.95 * math.cos(a), cy, cz + R * 0.95 * math.sin(a)))],
             [0.2, 0.16], sides=5, uvs=2.0)


def sword():
    P = "Salt_Colossal_Sword"
    bl, hilt, wraps, crust = (bmesh.new() for _ in range(4))
    rr = random.Random(4471)
    blade(bl)
    GZ = 44.0
    # guard: a heavy forged bar swelling at the centre, quillons sweeping down toward the blade and ending in curled finials
    bx(hilt, 0, 0, GZ - 0.4, 11.4, 3.6, 3.2, bev=0.45, uvs=4.0)
    bx(hilt, 0, 0, GZ - 1.6, 9.4, 2.8, 1.4, bev=0.35, uvs=4.0)  # ricasso shoulder
    for sx in (-1, 1):
        pts = [Vector((sx * 5.2, 0, GZ + 1.2)), Vector((sx * 8.6, 0, GZ + 1.0)), Vector((sx * 11.6, 0, GZ - 0.4)), Vector((sx * 13.3, 0, GZ - 2.6)),
               Vector((sx * 13.1, 0, GZ - 4.6)), Vector((sx * 12.0, 0, GZ - 5.2))]
        tube(hilt, pts, [1.45, 1.3, 1.1, 0.9, 0.8, 0.7], sides=10, uvs=4.0)
        blob(hilt, (sx * 11.7, 0, GZ - 4.9), (1.05, 1.05, 1.05), 30 + sx, sub=2, k=0.12, uv=4.0)  # curl finial
    for sy in (-1, 1):
        wheel(hilt, 0, sy * 1.78, GZ + 1.2, 1.55)
    # grip and pommel
    cyl(hilt, 0, 0, GZ + 2.8, 1.25, 1.15, 10.2, seg=14, uvs=4.0)
    bx(hilt, 0, 0, GZ + 12.4, 3.0, 3.0, 0.7, bev=0.25, uvs=4.0)  # pommel collar
    lathe(hilt, [(0.01, 0.0), (1.6, 0.2), (2.4, 0.9), (2.65, 1.9), (2.3, 2.9), (1.4, 3.5), (0.5, 3.8), (0.01, 3.85), (0.01, 0.0)],
          z0=GZ + 12.9, seg=18, turns=3, uvs=4.0)
    cyl(hilt, 0, 0, GZ + 16.5, 0.55, 0.3, 1.2, seg=8, uvs=2.0)  # peen
    # rotted cord wraps: a tight helix that has slipped and gapped, and one torn strip hanging off the guard
    pts = []
    for k in range(600):
        t = k / 599
        if 0.42 < t < 0.55:
            continue  # rotted through
        a = t * TAU * 19
        pts.append(Vector((1.42 * math.cos(a), 1.42 * math.sin(a), GZ + 3.0 + 9.4 * t)))
    cut = next(i for i in range(1, len(pts)) if pts[i].z - pts[i - 1].z > 0.5)
    tube(wraps, pts[:cut], [0.27] * cut, sides=5, uvs=1.5)
    tube(wraps, pts[cut:], [0.27] * (len(pts) - cut), sides=5, uvs=1.5)
    strip = [Vector((1.3, -0.5, GZ + 3.4)), Vector((2.6, -1.5, GZ + 1.0)), Vector((3.6, -1.9, GZ - 2.2)), Vector((4.2, -2.6, GZ - 5.6)),
             Vector((4.9, -3.6, GZ - 8.4))]
    tube(wraps, strip, [0.34, 0.3, 0.28, 0.24, 0.14], sides=5, uvs=1.5)
    # salt: a caked collar where the blade bites the stone, crust along the guard top and in the fuller near the base
    for k in range(16):
        a = TAU * k / 16 + rr.uniform(-0.15, 0.15)
        r = rr.uniform(3.0, 4.6)
        blob(crust, (math.cos(a) * r * 0.9, math.sin(a) * r * 0.45, rr.uniform(-0.6, 0.4)), (rr.uniform(1.0, 2.0), rr.uniform(0.9, 1.6), rr.uniform(0.6, 1.2)),
             50 + k, sub=2, k=0.35)
    for k in range(7):
        blob(crust, (rr.uniform(-10, 10), rr.uniform(-0.6, 0.6), GZ + 2.4), (rr.uniform(0.7, 1.3), 0.9, rr.uniform(0.25, 0.4)), 80 + k, sub=2, k=0.3)
    for k in range(5):
        blob(crust, (rr.uniform(-0.3, 0.3), math.copysign(0.55, rr.uniform(-1, 1)), rr.uniform(0.5, 7.0)), (0.35, 0.22, rr.uniform(0.6, 1.4)), 90 + k, sub=2, k=0.3)
    for bm in (bl, hilt, wraps, crust):
        bmesh.ops.transform(bm, matrix=TILT, verts=bm.verts[:])
    for sub, bm, mat, sm in (("Blade", bl, "Salt_Iron", True), ("Hilt", hilt, "Salt_Iron", True), ("Wraps", wraps, "Salt_Rope", True),
                             ("Crust", crust, "Salt_Crust", True)):
        obj(P, sub, bm, MATS[mat], smooth=sm)


# ------------------------------------------------------------------------------------------ the platform
def platform():
    P = "Salt_Sword_Platform"
    lower, upper, steps, drift = (bmesh.new() for _ in range(4))
    rr = random.Random(5120)
    # lower tier (top 2.5): 6 x 6 courses of 10-stud blocks; a few edge blocks lost or slumped
    for i in range(6):
        for j in range(6):
            x, y = -25 + 10 * i, -25 + 10 * j
            edge = i in (0, 5) or j in (0, 5)
            if edge and rr.random() < 0.08 and not (abs(x) < 10 or abs(y) < 10):
                continue  # never under a stair
            slump = rr.uniform(-0.5, 0.0) if edge and rr.random() < 0.3 else rr.uniform(-0.08, 0.06)
            blk(lower, x, y, -1.0 + slump, 9.85, 9.85, 3.5, rz=rr.uniform(-0.015, 0.015), bev=0.35, disp=0.18, cuts=1)
    # upper tier (top 4.5): 4 x 4 slabs; the four round the sword are split into shards that the strike heaved up and tipped outward
    for i in range(4):
        for j in range(4):
            x, y = -15 + 10 * i, -15 + 10 * j
            if i in (1, 2) and j in (1, 2):
                for (ox, oy) in ((-2.4, -2.4), (2.4, -2.4), (-2.4, 2.4), (2.4, 2.4)):
                    cx, cy = x + ox, y + oy
                    out = Vector((cx, cy, 0)).normalized()
                    if math.hypot(cx, cy) < 3.0:
                        continue  # the sword stands here
                    ang = math.radians(rr.uniform(4, 11))
                    moved(upper, lambda: blk(upper, cx, cy, 2.5 + rr.uniform(0.1, 0.4), 4.7, 4.7, 2.0, rz=rr.uniform(-0.12, 0.12), bev=0.25, disp=0.15, cuts=1),
                          matrix=Matrix.Rotation(-ang, 3, Vector((-out.y, out.x, 0))), cent=(cx - out.x * 2.3, cy - out.y * 2.3, 2.5))
                continue
            blk(upper, x, y, 2.5 + rr.uniform(-0.06, 0.06), 9.85, 9.85, 2.0, rz=rr.uniform(-0.01, 0.01), bev=0.3, disp=0.14, cuts=1)
    # steps on all four sides: three risers to the lower tier, two more to the upper tier
    for side in range(4):
        def flight():
            for k, top in enumerate((0.62, 1.25, 1.87)):
                blk(steps, 0, -30.8 - 1.6 * (2 - k), -1.0, 16.0 - k * 1.5, 1.55, top + 1.0, bev=0.25, disp=0.12, cuts=1)
            for k, top in enumerate((3.17, 3.83)):
                blk(steps, 0, -20.6 - 1.2 * (1 - k), 2.3, 10.0 - k, 1.15, top - 2.3, bev=0.2, disp=0.1, cuts=1)
        moved(steps, flight, matrix=Matrix.Rotation(side * TAU / 4, 3, "Z"))
    for k in range(9):  # fallen blocks below the slumped edges
        a = rr.uniform(0, TAU)
        r = rr.uniform(32, 37)
        blk(steps, math.cos(a) * r, math.sin(a) * r, -0.6, rr.uniform(3, 6), rr.uniform(3, 5), rr.uniform(1.6, 2.8), rz=rr.uniform(0, 3), bev=0.3,
            disp=0.25, cuts=1)
    # salt drifts banked against the windward (west and north) faces
    for k in range(22):
        if k < 12:
            x, y = -31.5 + rr.uniform(-1.5, 1.0), rr.uniform(-26, 26)
        else:
            x, y = rr.uniform(-26, 26), 31.5 + rr.uniform(-1.0, 1.5)
        if abs(x) < 9 or abs(y) < 9:
            continue  # keep the stairs clear
        blob(drift, (x, y, -0.4), (rr.uniform(3.5, 6.0), rr.uniform(3.0, 5.0), rr.uniform(1.0, 2.2)), 200 + k, sub=2, k=0.3)
    for sub, bm, mat, sm in (("Lower", lower, "Salt_Stone", False), ("Upper", upper, "Salt_Stone", False), ("Steps", steps, "Salt_Stone", False),
                             ("Drift", drift, "Salt_Crust", True)):
        obj(P, sub, bm, MATS[mat], smooth=sm)


# ------------------------------------------------------------------------------------------ the pillared shrines
def shrine(broken):
    P = "Salt_Pillar_Shrine_B" if broken else "Salt_Pillar_Shrine_A"
    st, crust = bmesh.new(), bmesh.new()
    rr = random.Random(611 if broken else 610)
    blk(st, 0, 0, -0.6, 10.6, 10.6, 1.4, bev=0.3, disp=0.12, cuts=1)  # plinth
    blk(st, 0, 0, 0.8, 9.2, 9.2, 0.6, bev=0.2, disp=0.08, cuts=1)
    blk(st, 0, -6.0, -0.6, 5.0, 1.6, 0.9, bev=0.2, disp=0.1, cuts=1)  # front step
    H = 8.6
    lost = (3.4, 3.4) if broken else None
    for (x, y) in ((-3.4, -3.4), (3.4, -3.4), (-3.4, 3.4), (3.4, 3.4)):
        bx(st, x, y, 1.4, 1.9, 1.9, 0.6, bev=0.15)  # column base
        if (x, y) == lost:
            cyl(st, x, y, 2.0, 0.72, 0.68, 2.6, seg=12, uvs=4.0)  # stump; its drums lie across the plinth and off its edge
            for (dx, dy, dz, yaw) in ((0.6, 2.9, 2.1, 0.3), (2.4, 5.6, 0.3, -0.4), (4.2, 7.4, -0.2, 0.9)):
                moved(st, lambda: cyl(st, 0, 0, -1.2, 0.7, 0.66, 2.4, seg=12, uvs=4.0),
                      matrix=Matrix.Rotation(yaw, 3, "Z") @ Matrix.Rotation(math.radians(90), 3, "X"), offset=(dx, dy, dz + 0.7))
            continue
        cyl(st, x, y, 2.0, 0.74, 0.62, H - 1.0, seg=16, uvs=4.0)  # shaft with a slight taper
        bx(st, x, y, 1.0 + H, 1.7, 1.7, 0.7, bev=0.15)  # capital
    Z = 1.7 + H
    for (x, y, sx, sy) in ((0, -3.4, 9.0, 1.5), (0, 3.4, 9.0, 1.5), (-3.4, 0, 1.5, 9.0), (3.4, 0, 1.5, 9.0)):
        if broken and (x, y) == (0, 3.4):
            bx(st, -2.0, y, Z, 5.0, sy, 1.2, rz=0.04, bev=0.15)  # broken short over the lost column
            continue
        if broken and (x, y) == (3.4, 0):
            bx(st, x, -2.0, Z, sx, 5.0, 1.2, rz=-0.04, bev=0.15)
            continue
        bx(st, x, y, Z, sx, sy, 1.2, bev=0.15)
    if broken:
        bx(st, -1.0, -1.0, Z + 1.2, 7.8, 7.8, 0.8, rz=0.03, bev=0.2)  # roof slab, its far corner gone
        bx(st, -1.0, -1.0, Z + 2.0, 5.6, 5.6, 0.7, rz=0.05, bev=0.2)
        moved(st, lambda: bx(st, 0, 0, 0, 4.2, 4.6, 0.8, bev=0.2), matrix=Matrix.Rotation(math.radians(24), 3, "Y"), offset=(4.4, 4.4, 1.6))  # fallen corner slab
    else:
        for k, (w, h) in enumerate(((10.2, 0.8), (8.0, 0.8), (5.8, 0.8), (3.6, 0.7))):
            bx(st, 0, 0, Z + 1.2 + k * 0.8, w, w, h, bev=0.18)
        lathe(st, [(0.01, 0.0), (0.9, 0.1), (1.1, 0.6), (0.6, 1.3), (0.8, 1.9), (0.3, 2.8), (0.01, 3.0), (0.01, 0.0)], z0=Z + 4.3, seg=12, turns=2, uvs=2.0)
    # offering: a low altar with a small sword-shaped stele, echoing the great blade
    blk(st, 0, 0.8, 1.4, 2.6, 1.6, 1.4, bev=0.15, disp=0.05, cuts=1)
    bx(st, 0, 0.8, 2.8, 0.5, 0.25, 2.6, bev=0.05)
    bx(st, 0, 0.8, 4.4, 1.6, 0.4, 0.3, bev=0.05)
    for k in range(6):
        blob(crust, (rr.uniform(-5.2, 5.2), rr.choice((-5.4, 5.4)) if k % 2 == 0 else rr.uniform(-5.2, 5.2), 0.7),
             (rr.uniform(0.8, 1.6), rr.uniform(0.6, 1.2), rr.uniform(0.3, 0.6)), 300 + k + (20 if broken else 0), sub=2, k=0.35)
    obj(P, "Stone", st, MATS["Salt_Stone"], smooth=False)
    obj(P, "Crust", crust, MATS["Salt_Crust"], smooth=True)


_sc, _cam, _ground, _fig = run("sword", [("Salt_Colossal_Sword", sword), ("Salt_Sword_Platform", platform), ("Salt_Pillar_Shrine_A", lambda: shrine(False)),
                                         ("Salt_Pillar_Shrine_B", lambda: shrine(True))], ["Salt_Stone", "Salt_Iron", "Salt_Rope", "Salt_Crust"])
if not NORENDER and all(n in PIECES for n in ("Salt_Colossal_Sword", "Salt_Sword_Platform", "Salt_Pillar_Shrine_A", "Salt_Pillar_Shrine_B")):
    # assembled view: the sword on the platform, a shrine on each upper-tier corner, from the front steps, low, and close on the hilt
    for o in [o for os_ in PIECES.values() for o in os_]:
        o.hide_render = True
    for o in PIECES["Salt_Colossal_Sword"]:
        o.hide_render, o.location = False, (0, 0, TOP)
    for o in PIECES["Salt_Sword_Platform"]:
        o.hide_render = False
    extra = []
    for k, (x, y) in enumerate(((-24.5, -24.5), (24.5, -24.5), (-24.5, 24.5), (24.5, 24.5))):
        for o in PIECES["Salt_Pillar_Shrine_B" if k == 1 else "Salt_Pillar_Shrine_A"]:
            c = o.copy()
            c.location, c.rotation_euler = (x, y, 2.5), (0, 0, math.atan2(-y, -x) - math.pi / 2)
            c.hide_render = False
            bpy.context.scene.collection.objects.link(c)
            extra.append(c)
    _fig.location = (6, -36, 0)
    _ground.scale, _ground.location = (300, 300, 1), Vector((0, 0, 0))
    shoot(_sc, _cam, Vector((44, -100, 30)), Vector((0, 0, 20)), 30, CAPD / "assembled_Salt_Colossal_Sword.png")
    shoot(_sc, _cam, Vector((-12, -40, 5.5)), Vector((0, 0, 30)), 22, CAPD / "low_Salt_Colossal_Sword.png")
    shoot(_sc, _cam, Vector((12, -32, 54)), Vector((0, -6, TOP + 46)), 40, CAPD / "closeup_Salt_Colossal_Sword_hilt.png")
    for c in extra:
        bpy.data.objects.remove(c)
