"""Saltreach Colossal Sword, v2 revision 2 (backlog 7, 30 Nov 2026).

  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --python tools/blender/overworld/saltreach_sword.py

v2 writes ONLY to work/vesperhold-claude/saltreach-sword-v2/ (GLBs, maps, a .blend) and to
outputs/claude-open-world-2026-11-14/kit/saltreach/sword_v2_*.png. It does not write assets/, workers/ or the upload pack.
Pieces (1 BU = 1 stud, Blender Z up, front faces -Y; GLB is Y up as for the other saltreach families):
  Saltreach_Colossal_Sword  Blade (Salt_Iron): each cutting edge has a shallow channel in broken runs (never under a nick, never in the
                            lower third); Hilt, Wraps, Crust (Salt_Rope / Salt_Crust); Sword_EdgeGlow: the channel inlays and a rune line
                            in each fuller near the guard. In the GLB it is dull pale silver with emission off. The night render turns
                            emission on. The game switches it to Neon at night only; nothing flickers or animates.
  Saltreach_Sword_Skirt     Sand_Apron (Salt_Sand) and Apron_Stones (Salt_Stone). Lobed rim 40-53 studs out, z = 0 along the whole rim.
                            Partly buried stones lie beyond the rim. It replaces the v1 hard two-tier platform.
  Saltreach_Sword_Approach  Stelae (Salt_Stone): six half-buried grave markers in four profiles (sword with a snapped tip, tablet with a
                            chipped shoulder, broken stump, pointed pilgrim stele). They lean 6 to 24 degrees, positive toward the road,
                            and sit 0.4 to 1.8 studs below the sand. Stelae_Crust (Salt_Crust): salt at the sand line.
GLBs embed their maps as JPEG q90 (export_image_format JPEG, the house colour standard), so each GLB stays under 20 MB.
Origin of every piece: the rim level on the sword's centre line. The blade root sits 8 studs below it. Nothing is placed in Roblox here.
"""
from pathlib import Path

exec(compile((Path(__file__).resolve().parent / "saltreach_lib.py").read_text(encoding="utf-8"), "saltreach_lib.py", "exec"))

V2 = ROOT / "work/vesperhold-claude/saltreach-sword-v2"
RENDERS = ROOT / "outputs/claude-open-world-2026-11-14/kit/saltreach"
OUT = V2  # saltreach_lib.save() writes the Salt_* maps under OUT/maps; keep them out of assets/
JPEG_Q = 90
GLB_CAP_BYTES = 20_000_000

TILT = Matrix.Rotation(math.radians(-11.0), 4, "X") @ Matrix.Rotation(math.radians(4.0), 4, "Y")  # leans away from the front steps, a little to the side
BZ0, BZ1 = -8.0, 44.0  # blade length: the tip is buried, the top sits in the guard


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

# Edge channels: broken runs in t (t = 0 at the blade bottom, 1 at the guard). Nothing starts below t = 0.36, which skips the lower
# third of the visible blade where it meets the sand. Runs are cut round every nick on their own side.
GROOVE_BASE = [(0.36, 0.49), (0.52, 0.65), (0.68, 0.81), (0.84, 0.94)]
GC, GW, GD = 0.885, 0.055, 0.045  # channel centre (fraction of the half-width), half-width, depth in studs (about 0.33 stud wide)
RUNE_T = (0.79, 0.89)  # the fuller rune line, just below the guard


def _cut_segs(segs, lo, hi):
    out = []
    for a, b in segs:
        if hi <= a or lo >= b:
            out.append((a, b))
            continue
        if a < lo:
            out.append((a, lo))
        if hi < b:
            out.append((hi, b))
    return out


def _runs(side):
    segs = list(GROOVE_BASE)
    for (tc, sd, _depth, _hl) in NICKS:
        if sd == side:
            segs = _cut_segs(segs, tc - 0.04, tc + 0.04)
    return [(a, b) for a, b in segs if b - a >= 0.05]


RUNS = {1: _runs(1), -1: _runs(-1)}


def in_channel(side, t):
    return any(a <= t <= b for a, b in RUNS[side])


def blade_geom(t):
    """Width, thickness, fuller depth and the two nicked half-widths at blade parameter t."""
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
    return w, th, fuller, wl, wr


def surf(t, x):
    """Section top height at normalised width x, before pit noise. The inlays use this so they sit on the same surface."""
    _w, th, fuller, _wl, _wr = blade_geom(t)
    y = 0.05 + (th - 0.05) * max(0.0, 1 - abs(x) ** 1.35)
    if abs(x) < 0.24:
        y -= fuller * (1 - (abs(x) / 0.24) ** 2)
    return y


# normalised section sampling: dense across the outer 20 percent so the channel has real width
XS = [-1.0, -0.96, -0.93, -0.90, -0.87, -0.84, -0.80, -0.70, -0.55, -0.24, -0.12, 0.0, 0.12, 0.24, 0.55, 0.70, 0.80, 0.84, 0.87, 0.90,
      0.93, 0.96, 1.0]


def blade(bm, nz=150):
    """Lofted blade: lenticular section with a fuller on each face, edges nicked and pitted, and a shallow channel cut along
    each edge where in_channel() says so (both faces, because the section is mirrored). UVs: planar on each face, 7 x 11 studs a tile."""
    uvl = _uvl(bm)
    rings = []
    for i in range(nz):
        z = BZ0 + (BZ1 - BZ0) * i / (nz - 1)
        t = (z - BZ0) / (BZ1 - BZ0)
        _w, _th, _fuller, wl, wr = blade_geom(t)
        top = []
        for x in XS:
            hw = wr if x > 0 else wl
            y = surf(t, x)
            if abs(x) > 0.8 and in_channel(1 if x > 0 else -1, t):
                y -= GD * max(0.0, 1 - ((abs(x) - GC) / GW) ** 2)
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
    for ring, z in ((rings[0], BZ0), (rings[-1], BZ1)):  # caps (the bottom is buried, the top sits inside the guard)
        c = bm.verts.new(Vector((0, 0, z)))
        for k in range(n):
            f = bm.faces.new((c, ring[k], ring[(k + 1) % n]))
            for l in f.loops:
                l[uvl].uv = (l.vert.co.x / 4 + 0.5, l.vert.co.y / 4 + 0.5)


def _channel_pts(side, a, b, face, step=0.5):
    """Centre line of one channel inlay (face +1 top, -1 bottom). The centre sits 0.07 under the channel floor, so the bead
    stands only a little proud of the blade surface and reads as set into the groove."""
    z0, z1 = BZ0 + (BZ1 - BZ0) * a, BZ0 + (BZ1 - BZ0) * b
    n = max(3, int(round((z1 - z0) / step)) + 1)
    pts = []
    for i in range(n):
        z = z0 + (z1 - z0) * i / (n - 1)
        t = (z - BZ0) / (BZ1 - BZ0)
        _w, _th, _f, wl, wr = blade_geom(t)
        hw = wr if side > 0 else wl
        y = surf(t, GC) - GD - 0.07
        pts.append(Vector((side * GC * hw, face * y, z)))
    return pts


def _rune(bm, face):
    """A short rune line in the fuller near the guard: a rail down the centre and four cross ticks, sunk into the fuller floor."""
    ta, tb = RUNE_T

    def at(t, x):
        return Vector((x, face * (surf(t, 0.0) - 0.03), BZ0 + (BZ1 - BZ0) * t))

    rail = [at(ta + (tb - ta) * i / 15, 0.0) for i in range(16)]
    tube(bm, rail, [0.05] * 16, sides=4, uvs=2.0)
    for k in range(4):
        tk = ta + 0.01 + 0.03 * k
        tube(bm, [at(tk, -0.14), at(tk, 0.14)], [0.045, 0.045], sides=4, uvs=2.0)


def edge_glow(bm):
    """Sword_EdgeGlow: a thin inlay bead (radius 0.17, about 0.25 stud wide at the surface) in every edge channel run, on both faces,
    plus the fuller rune lines. Steady geometry: no animation, no flicker."""
    for side in (1, -1):
        for a, b in RUNS[side]:
            for face in (1, -1):
                pts = _channel_pts(side, a, b, face)
                tube(bm, pts, [0.17] * len(pts), sides=5, uvs=2.0)
    for face in (1, -1):
        _rune(bm, face)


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
    P = "Saltreach_Colossal_Sword"
    bl, hilt, wraps, crust, glow = (bmesh.new() for _ in range(5))
    rr = random.Random(4471)
    blade(bl)
    edge_glow(glow)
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
    # salt: a caked collar where the blade leaves the heap (the heap top is about 3.5 studs above the origin), crust along the
    # guard top and in the fuller near the base
    for k in range(16):
        a = TAU * k / 16 + rr.uniform(-0.15, 0.15)
        r = rr.uniform(3.0, 4.6)
        blob(crust, (math.cos(a) * r * 0.9, math.sin(a) * r * 0.45, rr.uniform(2.9, 3.5)), (rr.uniform(1.0, 2.0), rr.uniform(0.9, 1.6), rr.uniform(0.6, 1.2)),
             50 + k, sub=2, k=0.35)
    for k in range(7):
        blob(crust, (rr.uniform(-10, 10), rr.uniform(-0.6, 0.6), GZ + 2.4), (rr.uniform(0.7, 1.3), 0.9, rr.uniform(0.25, 0.4)), 80 + k, sub=2, k=0.3)
    for k in range(5):
        blob(crust, (rr.uniform(-0.3, 0.3), math.copysign(0.55, rr.uniform(-1, 1)), rr.uniform(0.5, 7.0)), (0.35, 0.22, rr.uniform(0.6, 1.4)), 90 + k, sub=2, k=0.3)
    for bm in (bl, hilt, wraps, crust, glow):
        bmesh.ops.transform(bm, matrix=TILT, verts=bm.verts[:])
    for sub, bm, mat, sm in (("Blade", bl, "Salt_Iron", True), ("Hilt", hilt, "Salt_Iron", True), ("Wraps", wraps, "Salt_Rope", True),
                             ("Crust", crust, "Salt_Crust", True), ("Sword_EdgeGlow", glow, "Sword_EdgeGlow", True)):
        obj(P, sub, bm, MATS[mat], smooth=sm)


# ------------------------------------------------------------------------------------------ v2: sand-drift skirt (replaces the hard plinth)
SKIRT_R0 = 20.0  # the apron starts to fall here; it reaches zero at the rim (rim_r)
SKIRT_FRAC = [0.0, 0.07, 0.15, 0.24, 0.34, 0.45, 0.56, 0.67, 0.78, 0.88, 0.95, 1.0]  # radial rings as fractions of the rim radius
SKIRT_SEG = 96
WIND2 = Vector((-0.92, 0.38)).normalized()  # the drift ridges run across this (slice_kit WIND, in the XY plane)
DRIFTS = []  # (x, y, height, size) of the wind-aligned drift ridges, filled by skirt_setup()


def rim_r(a):
    """Lobed rim, 40 to 53 studs out at polar angle a: a noise wobble plus three lobes of different wavelength, so no two
    stretches of the rim are alike. z = 0 along the whole rim."""
    base = 46.0 + 2.2 * fbm(Vector((math.cos(a) * 0.8 + 3.0, math.sin(a) * 0.8, 1.7)), 3)
    lobes = 1.8 * math.sin(4 * a + 0.7) + 1.1 * math.sin(7 * a + 2.1) + 0.6 * math.sin(11 * a + 4.0)
    return min(53.0, max(40.0, base + lobes))


def skirt_setup():
    DRIFTS.clear()
    rr = random.Random(7741)
    for _ in range(14):
        a, r = rr.uniform(0, TAU), rr.uniform(16.0, 42.0)
        DRIFTS.append((r * math.cos(a), r * math.sin(a), rr.uniform(0.6, 1.7), rr.uniform(3.0, 6.0)))


def skirt_h(x, y):
    """Surface height above the rim level. t runs 0 at SKIRT_R0 to 1 at the rim; everything is multiplied by (1 - t)^2, so the height
    is exactly 0 at the rim with no step (the terrain meets it flat). The heap under the blade is not faded."""
    r = math.hypot(x, y)
    R = rim_r(math.atan2(y, x))
    t = min(1.0, max(0.0, (r - SKIRT_R0) / (R - SKIRT_R0)))
    fade = (1.0 - t) ** 2
    h = 0.0
    for (dx, dy, dh, s) in DRIFTS:
        q = Vector((x - dx, y - dy))
        u, v = q.dot(WIND2), q.dot(Vector((-WIND2.y, WIND2.x)))
        h += dh * math.exp(-(u / (1.9 * s)) ** 2 - (v / (0.8 * s)) ** 2)
    apron = 2.4 + 0.6 * fbm(Vector((x * 0.05, y * 0.05, 1.3)) + Vector((7.0, 3.0, 0.0)), 2)
    mound = 1.4 * math.exp(-(r / 8.0) ** 2)  # the heap the blade stands in
    micro = 0.12 * fbm(Vector((x * 0.22, y * 0.22, 4.0)), 2)
    return mound + fade * (apron + h + micro)


def skirt():
    P = "Saltreach_Sword_Skirt"
    apron, stones = bmesh.new(), bmesh.new()
    uvl = _uvl(apron)
    skirt_setup()
    ctr = apron.verts.new(Vector((0.0, 0.0, skirt_h(0.0, 0.0))))
    rings = []
    for f in SKIRT_FRAC[1:]:
        ring = []
        for k in range(SKIRT_SEG):
            a = TAU * k / SKIRT_SEG
            R = rim_r(a) * f
            x, y = R * math.cos(a), R * math.sin(a)
            z = 0.0 if f == 1.0 else skirt_h(x, y)
            ring.append(apron.verts.new(Vector((x, y, z))))
        rings.append(ring)
    for k in range(SKIRT_SEG):
        apron.faces.new((ctr, rings[0][k], rings[0][(k + 1) % SKIRT_SEG]))
    for i in range(len(rings) - 1):
        for k in range(SKIRT_SEG):
            k2 = (k + 1) % SKIRT_SEG
            apron.faces.new((rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]))
    for f in apron.faces:
        for l in f.loops:
            l[uvl].uv = (l.vert.co.x / 9.0, l.vert.co.y / 9.0)
    # broken stone, half buried: 55 percent of each block below the sand line, a third of them tipped
    rr = random.Random(7742)
    for k in range(16):
        a = rr.uniform(0, TAU)
        r = rr.uniform(11.0, 38.0)
        x, y = r * math.cos(a), r * math.sin(a)
        sx, sy, sz = rr.uniform(2.2, 4.6), rr.uniform(1.8, 3.4), rr.uniform(1.3, 2.4)
        z0 = skirt_h(x, y) - 0.55 * sz
        rz = rr.uniform(0, TAU)
        if k % 3 == 0:
            tilt = Matrix.Rotation(math.radians(rr.uniform(6, 11)) * rr.choice((-1, 1)), 3, "X")
            moved(stones, lambda: blk(stones, x, y, z0, sx, sy, sz, rz=rz, bev=0.25, disp=0.16, cuts=1), matrix=tilt, cent=(x, y, z0 + sz / 2))
        else:
            blk(stones, x, y, z0, sx, sy, sz, rz=rz, bev=0.25, disp=0.16, cuts=1)
    # a few stones beyond the rim, partly buried: they break the edge of the disc without lifting the rim off z = 0
    rr2 = random.Random(7743)
    for _ in range(14):
        a = rr2.uniform(0, TAU)
        r = rim_r(a) + rr2.uniform(1.0, 5.5)
        sx, sy, sz = rr2.uniform(1.2, 2.6), rr2.uniform(1.0, 2.2), rr2.uniform(0.9, 1.8)
        blk(stones, r * math.cos(a), r * math.sin(a), -0.6 * sz, sx, sy, sz, rz=rr2.uniform(0, TAU), bev=0.2, disp=0.12, cuts=1)
    obj(P, "Sand_Apron", apron, MATS["Salt_Sand"], smooth=True)
    obj(P, "Apron_Stones", stones, MATS["Salt_Stone"], smooth=False)


# ------------------------------------------------------------------------------------------ v2: approach grave markers
# Base-centre offsets (local X, Y, Z) of the six markers, from the sword origin. The approach runs along -Y (Roblox +Z). Unchanged from v2.
APPROACH = [(-9.0, -62.0), (8.0, -106.0), (-8.0, -150.0), (9.0, -194.0), (-9.0, -238.0), (8.0, -282.0)]
STELE_KIND = ["sword", "tablet", "stump", "pilgrim", "sword", "tablet"]
STELE_LEAN = [9.0, 19.0, -6.0, 24.0, -13.0, 17.0]  # degrees; positive leans toward the road
STELE_BURY = [0.7, 1.6, 0.4, 1.1, 0.9, 1.8]  # studs below the sand line
STELE_T = {"sword": 0.6, "tablet": 0.5, "stump": 0.7, "pilgrim": 0.5}  # slab thickness


def _tablet_pts():
    pts = [(0.75, -2.0)]
    for ang in (0, 25, 50, 75, 100, 125, 150, 180):
        r = 0.42 if ang == 50 else 0.75  # a bite out of the top right shoulder
        a = math.radians(ang)
        pts.append((r * math.cos(a), 2.25 + r * math.sin(a)))
    pts.append((-0.75, -2.0))
    return pts


STELE_PTS = {  # outlines in (x across, z up), local to the marker; the bottom sits 2 studs under the marker origin
    "sword": [(0.62, -2.0), (0.62, 0.0), (1.2, 0.2), (1.2, 0.7), (0.55, 0.85), (0.5, 2.2), (0.42, 3.0), (0.3, 3.1), (0.12, 3.55),
              (-0.05, 3.25), (-0.22, 3.6), (-0.4, 3.0), (-0.48, 2.2), (-0.55, 0.85), (-1.2, 0.7), (-1.2, 0.2), (-0.62, 0.0), (-0.62, -2.0)],
    "tablet": _tablet_pts(),
    "stump": [(0.7, -2.0), (0.7, 1.1), (0.5, 1.5), (0.35, 1.05), (0.12, 1.9), (-0.1, 1.45), (-0.3, 2.3), (-0.5, 1.6), (-0.7, 1.9), (-0.7, -2.0)],
    "pilgrim": [(0.55, -2.0), (0.55, 0.5), (0.42, 2.5), (0.0, 3.9), (-0.42, 2.5), (-0.55, 0.5), (-0.55, -2.0)],
}
STELE_CRACK = {  # carved or cracked line on the road-facing face (x, z), pushed into the slab
    "sword": [(0.0, 0.9), (0.04, 2.0), (-0.03, 2.8)],
    "tablet": [(-0.45, 2.2), (0.05, 1.0), (0.3, -0.5)],
    "stump": [(0.1, 1.6), (0.25, 0.6), (-0.1, -0.4)],
    "pilgrim": [(0.0, 0.8), (0.02, 2.2), (0.0, 3.2)],
}


def _seg_d(p, a, b):
    ab = b - a
    k = max(0.0, min(1.0, (p - a).dot(ab) / max(ab.length_squared, 1e-9)))
    return (p - (a + ab * k)).length


def stele(bm, kind, s, seed, rr):
    """Thin slab from a chipped outline in the XZ plane (thickness along Y): jittered edges, a cracked face, subdivided and weathered."""
    uvl = _uvl(bm)
    t = STELE_T[kind]
    base = STELE_PTS[kind]
    pts = [(x + rr.uniform(-0.05, 0.05), z + rr.uniform(-0.05, 0.05)) if z > -1.9 else (x, z) for x, z in base]
    before = set(bm.faces)
    n = len(pts)
    fr = [bm.verts.new(Vector((x * s, -t / 2, z * s))) for x, z in pts]
    bk = [bm.verts.new(Vector((x * s, t / 2, z * s))) for x, z in pts]
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((fr[i], fr[j], bk[j], bk[i]))
    bm.faces.new(fr)
    bm.faces.new(bk[::-1])
    new = [f for f in bm.faces if f not in before]
    bmesh.ops.triangulate(bm, faces=new)
    new = [f for f in bm.faces if f not in before]
    bmesh.ops.subdivide_edges(bm, edges=list({e for f in new for e in f.edges}), cuts=3, use_grid_fill=True)
    new = [f for f in bm.faces if f not in before]
    cp = STELE_CRACK[kind]
    segs = [(Vector((a[0] * s, a[1] * s)), Vector((b[0] * s, b[1] * s))) for a, b in zip(cp, cp[1:])]
    for v in {v for f in new for v in f.verts}:
        if abs(v.co.y + t / 2) < 1e-4:  # road-facing face only, still flat here
            d = min(_seg_d(Vector((v.co.x, v.co.z)), a, b) for a, b in segs)
            if d < 0.3 * s:
                v.co.y += 0.06 * (1 - d / (0.3 * s))
    bm.normal_update()
    for v in {v for f in new for v in f.verts}:
        v.co += v.normal * 0.05 * fbm(v.co * 1.4 + Vector((seed, seed * 0.6, 2.0)), 3)
    for f in new:
        for l in f.loops:
            l[uvl].uv = (l.vert.co.x / 2.5 + 0.5, l.vert.co.z / 2.5 + 0.5)


def crust(bm, bury, k, rr):
    """Salt caked on the marker at the sand line: five flattened lumps in the marker's local frame."""
    for j in range(5):
        cx, cy = rr.uniform(-0.75, 0.75), rr.uniform(-0.3, 0.3)
        cz = bury + rr.uniform(-0.05, 0.2)
        R = (rr.uniform(0.28, 0.45), rr.uniform(0.2, 0.3), rr.uniform(0.12, 0.22))
        blob(bm, (cx, cy, cz), R, 120 + 7 * k + j, sub=2, k=0.3, uv=4.0)


def approach():
    P = "Saltreach_Sword_Approach"
    st, cr = bmesh.new(), bmesh.new()
    rr = random.Random(9023)
    for k, (x, y) in enumerate(APPROACH):
        kind, bury = STELE_KIND[k], STELE_BURY[k]
        s = rr.uniform(0.9, 1.12)
        # the broad face turns to the road (thickness along the road's normal), then the top leans toward it by STELE_LEAN
        M = Matrix.Rotation(math.copysign(math.pi / 2, x), 3, "Z") @ Matrix.Rotation(-math.radians(STELE_LEAN[k]), 3, "X")
        off = (x, y, -bury)
        moved(st, lambda: stele(st, kind, s, k, rr), matrix=M, offset=off)
        moved(cr, lambda: crust(cr, bury, k, rr), matrix=M, offset=off)
    obj(P, "Stelae", st, MATS["Salt_Stone"], smooth=False)
    obj(P, "Stelae_Crust", cr, MATS["Salt_Crust"], smooth=True)


# ------------------------------------------------------------------------------------------ v2 materials and render
HI = 2048  # every map in this pass is 2048 px (house rule). The saltreach_lib builders are 512/256 px, so the five materials used here are rebuilt at HI.


def m_stone_hi():
    """Salt_Stone at HI: the lib's course and brick layout, scaled so the block pattern is the same at 2048."""
    n = HI
    s = n // 512
    r = np.random.default_rng(241)
    yy, xx = np.mgrid[0:n, 0:n]
    ri, fy = yy // (64 * s), (yy % (64 * s)) / (64 * s)
    xs = (xx + (ri % 2) * 64 * s) % n
    bi, fx = xs // (128 * s), (xs % (128 * s)) / (128 * s)
    tone = r.uniform(0.86, 1.1, (8, 4))[ri, bi][..., None]
    g1, g2 = field(n, 1.4, 242), field(n, 0.9, 243)
    col = np.array([0.66, 0.62, 0.54]) * tone * (0.88 + 0.07 * g1[..., None])
    mort = ((fy < 0.05) | (fx < 0.03))[..., None]
    col = np.where(mort, np.array([0.42, 0.40, 0.35]), col)
    bloom = np.clip((field(n, 1.5, 244) - 0.7) * 1.4, 0, 0.55)[..., None]
    col = col * (1 - bloom) + np.array([0.9, 0.89, 0.84]) * bloom
    h = 0.5 + 0.08 * g1 + 0.04 * g2 - 0.3 * mort[..., 0]
    return mk("Salt_Stone", col, h, 0.8 + 0.06 * g2, 4.0)


def m_crust_hi():
    """Salt_Crust at HI: Voronoi salt plates with cracks; the same seeds as the lib builder."""
    n = HI
    r = np.random.default_rng(211)
    pts = r.random((52, 2))
    yy, xx = (np.mgrid[0:n, 0:n] + 0.5) / n
    d1, d2, idx = np.full((n, n), 9.0), np.full((n, n), 9.0), np.zeros((n, n), int)
    for i, (px, py) in enumerate(pts):
        dx, dy = np.abs(xx - px), np.abs(yy - py)
        d = np.hypot(np.minimum(dx, 1 - dx), np.minimum(dy, 1 - dy))
        new1 = d < d1
        d2 = np.where(new1, d1, np.minimum(d2, d))
        idx = np.where(new1, i, idx)
        d1 = np.minimum(d1, d)
    edge = d2 - d1
    tone = r.uniform(0.9, 1.05, 52)[idx][..., None]
    g = field(n, 1.1, 212)
    col = np.array([0.90, 0.89, 0.84]) * tone * (0.94 + 0.04 * g[..., None])
    crack = np.clip(1 - edge / 0.018, 0, 1)[..., None]
    col = col * (1 - 0.5 * crack) + np.array([0.52, 0.47, 0.38]) * 0.5 * crack
    stain = np.clip((field(n, 1.5, 213) - 0.9) * 1.5, 0, 0.5)[..., None]
    col = col * (1 - stain) + np.array([0.7, 0.6, 0.42]) * stain
    h = 0.55 + 0.08 * np.clip(edge / 0.05, 0, 1) - 0.3 * crack[..., 0] + 0.03 * g
    return mk("Salt_Crust", col, h, 0.55 + 0.1 * g, 4.0)


def m_iron_hi():
    n = HI
    g = field(n, 1.2, 251)
    rust = np.clip((field(n, 1.0, 252) - 0.2) * 1.2, 0, 1)[..., None]
    col = np.array([0.18, 0.17, 0.17]) * (1 - rust) + np.array([0.48, 0.24, 0.10]) * rust
    return mk("Salt_Iron", col * (0.9 + 0.08 * g[..., None]), 0.5 + 0.1 * g, 0.55 + 0.35 * rust[..., 0], 3.0, metal=0.9 - 0.7 * rust[..., 0])


def m_rope_hi():
    n = HI
    yy, xx = np.mgrid[0:n, 0:n]
    tw = 0.5 + 0.5 * np.sin((xx + yy * 0.7) * TAU / (16 * (n // 256)))  # 16 strands per tile, as at 256
    g = field(n, 1.0, 261)
    col = np.array([0.52, 0.42, 0.26]) * (0.7 + 0.35 * tw[..., None]) * (0.92 + 0.06 * g[..., None])
    return mk("Salt_Rope", col, 0.4 + 0.4 * tw, np.full((n, n), 0.9), 4.0)


def m_sand():
    """Salt_Sand at HI: warm drift sand with wind ripples on an integer-period tile (9 studs, matching the apron UVs)."""
    n = HI
    g1, g2 = field(n, 1.3, 401), field(n, 0.7, 402)
    yy, xx = np.mgrid[0:n, 0:n] / n
    rip = 0.5 + 0.5 * np.sin(TAU * (3 * xx + 2 * yy) + 2.0 * g2)
    col = np.array([0.64, 0.56, 0.42]) * (0.88 + 0.08 * g1[..., None] + 0.05 * rip[..., None])
    return mk("Salt_Sand", col, 0.5 + 0.04 * g1 + 0.06 * rip, 0.85 + 0.05 * g2, 3.0)


def m_edge_glow():
    """Sword_EdgeGlow: dull pale oxidised silver by day (emission off, the state exported to the GLB). Night renders turn the
    emission on through light(). It has no texture and no animation. In Roblox it is set to Neon at night only."""
    m = bpy.data.materials.new("Sword_EdgeGlow")
    m.use_nodes = True
    p = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    p.inputs["Base Color"].default_value = (0.62, 0.62, 0.59, 1)
    p.inputs["Metallic"].default_value = 0.55
    p.inputs["Roughness"].default_value = 0.55
    p.inputs["Emission Color"].default_value = (0.78, 0.9, 1.0, 1)
    p.inputs["Emission Strength"].default_value = 0.0
    MATS["Sword_EdgeGlow"] = m


def _glow_emission(strength):
    p = next(n for n in MATS["Sword_EdgeGlow"].node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    p.inputs["Emission Strength"].default_value = strength


def light(night):
    sc = bpy.context.scene
    bg = next(n for n in sc.world.node_tree.nodes if n.type == "BACKGROUND")
    sun = bpy.data.objects["sun"]
    if night:
        bg.inputs["Color"].default_value = (0.03, 0.05, 0.10, 1)
        bg.inputs["Strength"].default_value = 0.6
        sun.data.energy, sun.data.color = 0.25, (0.7, 0.8, 1.0)
    else:
        bg.inputs["Color"].default_value = (0.55, 0.64, 0.72, 1)
        bg.inputs["Strength"].default_value = 0.9
        sun.data.energy, sun.data.color = 2.4, (1.0, 1.0, 1.0)
    _glow_emission(2.0 if night else 0.0)


def export_v2(piece):
    objs = PIECES[piece]
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    path = V2 / f"{piece}.glb"
    kw = dict(filepath=str(path), export_format="GLB", use_selection=True, export_apply=False)
    try:
        bpy.ops.export_scene.gltf(**kw, export_image_format="JPEG", export_jpeg_quality=JPEG_Q)
        fmt = f"JPEG q{JPEG_Q}"
    except TypeError:
        bpy.ops.export_scene.gltf(**kw)
        fmt = "AUTO (exporter has no JPEG option)"
    subs, lo, hi = inspect_glb(path)
    for k, v in subs.items():
        assert v["tris"] < TRI_CAP, (k, v["tris"])
    assert path.stat().st_size < GLB_CAP_BYTES, (piece, path.stat().st_size)
    return path, subs, lo, hi, fmt


def main_v2():
    for d in (V2, V2 / "maps", RENDERS):
        d.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    m_stone_hi(), m_iron_hi(), m_rope_hi(), m_crust_hi()
    m_sand()
    m_edge_glow()
    sc, cam, ground = setup_render()
    next(n for n in ground.data.materials[0].node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (0.50, 0.44, 0.31, 1)
    fig = make_figure()
    sword()
    skirt()
    approach()
    report = {}
    for piece in ("Saltreach_Colossal_Sword", "Saltreach_Sword_Skirt", "Saltreach_Sword_Approach"):
        path, subs, lo, hi, fmt = export_v2(piece)
        blo, bhi = bbox(PIECES[piece])
        report[piece] = {"glb": str(path), "glb_bytes": path.stat().st_size, "image_format": fmt, "subs": subs,
                         "bbox_blender_min": [round(v, 2) for v in blo], "bbox_blender_max": [round(v, 2) for v in bhi]}
        print("SWORD_V2_PIECE", piece, json.dumps(subs), "bytes", path.stat().st_size, fmt, "blender bbox", [round(v, 2) for v in blo], [round(v, 2) for v in bhi], flush=True)

    # renders: the figure is a 5.5-stud reference, shown only in the close shots. The glow is off in every day render.
    def shoot_v2(eye, target, lens, name, res, night, figure):
        light(night)
        fig.hide_render = not figure
        shoot(sc, cam, Vector(eye), Vector(target), lens, RENDERS / name, res=res)
        print("SWORD_V2_RENDER", name, "night" if night else "day", flush=True)

    EYE = 1.7 / 1.8 * 5.5  # 1.7 m eye height on a 5.5-stud avatar, scaled: about 5.2 studs
    fig.location = (-14.0, -22.0, 0.0)
    shoot_v2((-38.0, -46.0, EYE), (0.0, 0.0, 30.0), 28, "sword_v2_hero.png", (720, 1280), False, True)  # about 60 studs from the blade
    shoot_v2((-68.0, -94.0, EYE), (0.0, 0.0, 28.0), 35, "sword_v2_night.png", (1280, 720), True, False)  # night, about 116 studs
    shoot_v2((-150.0, -260.0, 12.0), (0.0, 0.0, 26.0), 35, "sword_v2_distance.png", (1280, 720), False, False)  # 300 studs, day
    shoot_v2((-150.0, -260.0, 12.0), (0.0, 0.0, 26.0), 35, "sword_v2_night_300.png", (1280, 720), True, False)  # 300 studs, night
    # close-up of three markers (k = 0 to 2, about 40 to 100 studs down the road) at eye height, looking down the approach
    shoot_v2((-30.0, -50.0, EYE), (5.3, -98.5, 1.2), 35, "sword_v2_stelae.png", (1280, 720), False, False)

    light(False)  # leave the saved .blend in the day state
    bpy.ops.wm.save_as_mainfile(filepath=str(V2 / "saltreach_sword_v2.blend"), compress=True)
    print("SWORD_V2_DONE", json.dumps({"approach_offsets": APPROACH, "pieces": report}), flush=True)


main_v2()
