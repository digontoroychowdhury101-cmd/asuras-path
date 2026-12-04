"""Frostmere landmark: the Ice Dragon, a serpentine dragon skeleton arching out of the Frozen Lake (LANDMARK-BUILD-SPEC section 4).

  "C:/Program Files/Blender Foundation/Blender 5.3/blender" -b --python tools/blender/landmarks/frostmere_dragon.py

Brief: outputs/claude-open-world-2026-11-14/workers/frostmere-dragon-observatory-brief.md, section 4 (concept: frostmere_1_sheet.webp, middle row).
Kit frame (frostmere_common): 1 BU = 1 stud, Z up, base centre on the lake ice (z 0) at the origin. Every piece's head end faces -Y (Roblox +Z),
so a spine piece points back toward the skull. Pieces are laid out on the lake by BiomeDressing (Frost_Dragon_* slots).

Pieces:
  - Frost_Dragon_Skull: the head lying on the ice with its jaws open about 35 degrees. Cranium and lower jaw are metaball solids (positive
    bone masses, negative orbits, nostrils and fenestrae) built twice: a fine copy whose detail is baked into a 2048 normal map, and the game
    copy voxel-remeshed at the target size (authored at that resolution, never decimated). Horns, brow and cheek spines, and the fangs are swept
    tubes. AO and up-facing frost are baked into the skull's own colour map.
  - Frost_Dragon_RibArch_Tall: six vertebrae high over the ice with three pairs of ribs plunging into heaved ice; clear 32 wide, 30+ high.
  - Frost_Dragon_RibArch_Broken: lower, one flank snapped (a splintered stub, its lower half lying in the ice).
  - Frost_Dragon_SpineTail: the column rising out of the ice, arching, plunging, and the whip tail lying out on the ice.
  - Frost_Dragon_IceHeave_A / _B: loose pressure-ice clusters with drifted snow for the gaps between the bones.
Maps (2048): Drg_Bone (tiled bone, grain along each bone), Drg_Ice (opaque glacial ice), Drg_Skull and Drg_Jaw (baked). Snow reuses Frost_Snow.
Env: FROST_ONLY=Name1,Name2 builds a subset; FROST_NORENDER=1 skips renders.
"""
from pathlib import Path
from mathutils.bvhtree import BVHTree

FAMILY = "dragon"
__file__ = str(Path(__file__).resolve().parents[1] / "overworld" / "frostmere_common.py")  # the kit helpers resolve their siblings and ROOT from __file__
exec(compile(Path(__file__).read_text(encoding="utf-8"), "frostmere_common.py", "exec"), globals())

SKULL, TALL, BROKEN, SPINE = "Frost_Dragon_Skull", "Frost_Dragon_RibArch_Tall", "Frost_Dragon_RibArch_Broken", "Frost_Dragon_SpineTail"
HEAVE_A, HEAVE_B = "Frost_Dragon_IceHeave_A", "Frost_Dragon_IceHeave_B"
SUB_CAP = 17500
S = 2.3  # skull scale: the head is drawn in a 44-stud-long frame, then scaled (about 100 long, as tall as the rib arches)
KS = S / 1.45  # sizes first tuned at S 1.45 (ice collar, surface pitting) grow by this
GAPE = math.radians(22.0)  # the concept's skull lies low with the mouth a third open
ZUP = Vector((0, 0, 1))


# ------------------------------------------------------------------------------------------ maps
def bone_maps():
    """Drg_Bone: cool grey-ivory, grain along v (each bone's length), hairline cracks, pitting, brown weathering, frost dust."""
    n = 2048
    grain, fine, low = field(n, 1.1, 7101, 8.0), field(n, 0.55, 7102, 4.0), field(n, 1.8, 7103)
    pit, crf = field(n, 0.25, 7104), field(n, 1.0, 7105, 5.0)
    crack = np.exp(-(crf / 0.035) ** 2) * (field(n, 1.5, 7106) > 0.3)
    stain = np.clip(field(n, 1.6, 7107, 2.0) * 0.5, 0, 1)
    frost = np.clip((field(n, 1.4, 7108) - 0.6) * 0.8, 0, 1)
    col = np.array([0.68, 0.64, 0.57]) * (0.92 + 0.05 * low[..., None] + 0.035 * grain[..., None])  # matches the skull's weathered bone
    col = col * (1 - 0.3 * stain[..., None]) + np.array([0.44, 0.41, 0.36]) * 0.3 * stain[..., None]
    col = col * (1 - 0.55 * crack[..., None]) * np.where(pit[..., None] > 1.9, 0.74, 1.0)
    col = col + (np.array([0.86, 0.90, 0.95]) - col) * frost[..., None] * 0.45
    h = 0.5 + 0.05 * grain + 0.02 * fine - 0.12 * crack - 0.04 * np.clip(pit - 1.5, 0, 2)
    mk("Drg_Bone", col, h, 0.70 + 0.04 * fine + 0.06 * crack - 0.08 * frost, 5.0)


def ice_maps():
    """Drg_Ice: opaque glacial ice, pale blue-cyan to a deeper blue, directional freeze streaks, white fracture lines (rougher)."""
    n = 2048
    f1, streak, deep = field(n, 1.3, 7201), field(n, 0.9, 7202, 7.0), field(n, 1.9, 7203)
    l1 = np.exp(-(field(n, 0.95, 7204) / 0.03) ** 2)
    l2 = 0.6 * np.exp(-(field(n, 0.8, 7205) / 0.02) ** 2)
    lines = np.clip(l1 + l2, 0, 1)
    w = np.clip(0.5 + 0.35 * deep, 0, 1)[..., None]
    col = np.array([0.61, 0.79, 0.87]) * (1 - w) + np.array([0.29, 0.48, 0.59]) * w
    col = col * (0.95 + 0.04 * f1[..., None])
    col = col + (np.array([0.80, 0.90, 0.96]) - col) * np.clip(streak * 0.25, 0, 0.35)[..., None]
    col = col + (np.array([0.93, 0.97, 1.0]) - col) * lines[..., None] * 0.85
    mk("Drg_Ice", col, 0.5 + 0.04 * f1 + 0.03 * streak - 0.25 * lines, 0.13 + 0.03 * f1 + 0.3 * lines, 6.0)


# ------------------------------------------------------------------------------------------ geometry helpers
def bez(p0, p1, p2, p3, n):
    return [p0 * (1 - t) ** 3 + p1 * (3 * t * (1 - t) ** 2) + p2 * (3 * t * t * (1 - t)) + p3 * t ** 3 for t in (i / (n - 1) for i in range(n))]


def sweep(bm, pts, rads, sides=12, uvs=6.0, side_ref=None, wob=0.0, seed=0):
    """Tube along pts with an elliptical section: rx along the side axis (kept near side_ref, or carried along the curve), ry across it.
    u wraps round the section, v is arc length / uvs (bone grain runs along the bone). wob displaces by noise, as a fraction of the radius."""
    uvl = bm.loops.layers.uv.verify()
    n = len(pts)
    sd = Vector((seed * 1.7, seed * 0.31, seed * 2.9))
    t0 = (pts[1] - pts[0]).normalized()
    side = Vector(side_ref) if side_ref is not None else t0.cross(ZUP)
    if (side - t0 * side.dot(t0)).length < 0.1:
        side = t0.cross(Vector((1, 0, 0)))
    side = (side - t0 * side.dot(t0)).normalized()
    rings, acc = [], [0.0]
    for i, (p, (rx, ry)) in enumerate(zip(pts, rads)):
        t = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
        ref = Vector(side_ref) if side_ref is not None else side
        s2 = ref - t * ref.dot(t)
        side = s2.normalized() if s2.length > 1e-4 else side
        up = t.cross(side)
        ring = []
        for k in range(sides):
            a = TAU * k / sides
            d = side * (math.cos(a) * rx) + up * (math.sin(a) * ry)
            q = p + d
            if wob:
                q = q + d * (wob * noise.noise(q * 0.45 + sd))
            ring.append(bm.verts.new(q))
        rings.append(ring)
        if i:
            acc.append(acc[-1] + (p - pts[i - 1]).length)
    tiles = max(1, round(TAU * max(max(r) for r in rads) / uvs))
    for i in range(n - 1):
        for k in range(sides):
            k2 = (k + 1) % sides
            f = bm.faces.new((rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]))
            for l, (kk, ii) in zip(f.loops, ((k, i), (k + 1, i), (k + 1, i + 1), (k, i + 1))):
                l[uvl].uv = (kk / sides * tiles, acc[ii] / uvs)
    for ring, c in ((rings[0], pts[0]), (rings[-1], pts[-1])):
        f = bm.faces.new(ring)
        for l in f.loops:
            l[uvl].uv = (0.5 + (l.vert.co - c).x / uvs, 0.5 + (l.vert.co - c).z / uvs)


def frame(t):
    t = Vector(t).normalized()
    lat = t.cross(ZUP).normalized()
    return t, lat, lat.cross(t).normalized()


def vertebra(bm, c, t, r, L, spine_h, seed, rake=0.5, proc=1.0, spine_w=1.0):
    """One vertebra at c, t pointing toward the tail: a waisted centrum, a neural spine raked back toward the tail, two transverse processes."""
    t, lat, up = frame(t)
    prof = [1.18, 1.08, 0.9, 0.82, 0.86, 1.0, 1.16]
    pts = [c + t * (L * (i / (len(prof) - 1) - 0.5)) for i in range(len(prof))]
    sweep(bm, pts, [(r * k, r * k * 0.92) for k in prof], sides=12, uvs=5.0, side_ref=lat, wob=0.06, seed=seed)
    if spine_h > 0:
        base = c + up * (r * 0.5) - t * (L * 0.1)
        tip = base + up * spine_h + t * (spine_h * rake)
        sp = bez(base, base + up * (spine_h * 0.35), base + up * (spine_h * 0.7) + t * (spine_h * rake * 0.45), tip, 7)
        sweep(bm, sp, [(r * 0.34 * spine_w * (1 - 0.7 * f), max(0.12, r * 0.95 * (1 - 0.85 * f))) for f in (i / 6 for i in range(7))],
              sides=8, uvs=5.0, side_ref=lat, wob=0.07, seed=seed + 1)
    for sg in (-1, 1):
        a = c + lat * (sg * r * 0.7) + up * (r * 0.15)
        b = c + lat * (sg * r * 1.75 * proc) - up * (r * 0.3) + t * (r * 0.25)
        sweep(bm, [a, a.lerp(b, 0.5), b], [(r * 0.36, r * 0.26), (r * 0.28, r * 0.2), (r * 0.18, r * 0.14)], sides=6, uvs=5.0, side_ref=t,
              seed=seed + 2 + sg)


def rib(bm, a, p1, p2, foot, w, th, t, seed, n=26, cut=None):
    """A flat rib from its head a to its foot, wide fore-and-aft (along t), swelling at the head; cut = fraction where it snapped."""
    pts = bez(a, p1, p2, foot, n)
    rads = []
    for i in range(n):
        f = i / (n - 1)
        k = (1.0 + 0.4 * math.exp(-((f - 0.03) / 0.05) ** 2)) * (1.0 - 0.3 * f)
        rads.append((w * k, th * k))
    if cut is not None:
        m = max(3, int(cut * n))
        pts, rads = pts[:m], rads[:m]
        d = (pts[-1] - pts[-2]).normalized()
        R = random.Random(seed)
        off = Vector((R.uniform(-1, 1), R.uniform(-1, 1), R.uniform(-1, 1))) * (w * 0.4)
        spl = [pts[-1] + off * 0.3, pts[-1] + d * (w * 1.6) + off, pts[-1] + d * (w * 2.8) + off * 1.4]  # the splinter
        sweep(bm, [pts[-2]] + spl, [rads[-2], (rads[-1][0] * 0.55, rads[-1][1] * 0.7), (rads[-1][0] * 0.3, rads[-1][1] * 0.4), (0.08, 0.08)],
              sides=8, uvs=6.0, side_ref=t, seed=seed + 5)
    sweep(bm, pts, rads, sides=12, uvs=6.0, side_ref=t, wob=0.05, seed=seed)
    return pts, rads


def icicle(bm, x, y, z_root, L, r):
    cyl(bm, x, y, z_root - L, 0.04, r, L, seg=6, uvs=6.0)


def hang(bm, pts, rads, count, lmax, seed, floor_z=None, keep=None):
    """Icicles under a bone: roots on the underside of random points, lengths never equal; tips kept above floor_z where keep(p) is true."""
    R = random.Random(seed)
    for _ in range(count):
        i = R.randrange(1, len(pts) - 1)
        p = pts[i] + (pts[i + 1] - pts[i]) * R.random()
        rr = max(rads[i])
        z0 = p.z - rr * 0.75
        L = (R.uniform(0.2, 1.0) ** 1.7) * lmax + 1.0
        if floor_z is not None and (keep is None or keep(p)):
            L = min(L, z0 - floor_z)
        if L > 0.8:
            icicle(bm, p.x + R.uniform(-0.3, 0.3) * rr, p.y + R.uniform(-0.3, 0.3) * rr, z0, L, R.uniform(0.3, 0.6) * min(rr, 1.6))


def slab(bm, c, out, L, W, T, tilt, seed):
    """A plate of lake ice heaved up: an irregular outline L x W, T thick, its inner edge (toward the bone) lifted by tilt; outer edge buried."""
    R = random.Random(seed)
    out = Vector((out.x, out.y, 0)).normalized()
    tan = Vector((-out.y, out.x, 0))
    k = R.randint(6, 8)
    poly = [(math.cos(TAU * i / k + R.uniform(-0.25, 0.25)) * L / 2 * R.uniform(0.75, 1.05),
             math.sin(TAU * i / k + R.uniform(-0.25, 0.25)) * W / 2 * R.uniform(0.7, 1.05)) for i in range(k)]
    ca, sa = math.cos(-tilt), math.sin(-tilt)

    def world(x, y, z):
        y2, z2 = y * ca - z * sa, y * sa + z * ca
        return Vector(c) + tan * x + out * y2 + ZUP * z2

    before = set(bm.faces)
    # Top: a fan from a raised centre through an inner ring, so the plate warps instead of reading as a cut paver.
    ctr = bm.verts.new(world(0, 0, T / 2 + R.uniform(0.1, 0.35) * T))
    r1 = [bm.verts.new(world(x * 0.55, y * 0.55, T / 2 + R.uniform(-0.2, 0.3) * T)) for x, y in poly]
    r2 = [bm.verts.new(world(x, y, T / 2 + R.uniform(-0.15, 0.1) * T)) for x, y in poly]
    # Sides: a fracture line that juts in and out at mid-thickness.
    mid = [bm.verts.new(world(x * R.uniform(0.9, 1.12), y * R.uniform(0.9, 1.12), R.uniform(-0.2, 0.2) * T)) for x, y in poly]
    bot = [bm.verts.new(world(x * 0.95, y * 0.95, -T / 2)) for x, y in poly]
    bm.faces.new(bot[::-1])
    for i in range(k):
        j = (i + 1) % k
        bm.faces.new((ctr, r1[i], r1[j]))
        bm.faces.new((r1[i], r2[i], r2[j], r1[j]))
        bm.faces.new((mid[i], mid[j], r2[j], r2[i]))
        bm.faces.new((bot[i], bot[j], mid[j], mid[i]))
    new = [f for f in bm.faces if f not in before]
    vs = list({v for f in new for v in f.verts})
    zmin = min(v.co.z for v in vs)
    sink = c[2] - R.uniform(1.0, 2.5) - zmin
    for v in vs:
        v.co.z += sink
    rim = list({e for f in new for e in f.edges if all(v in r2 for v in e.verts)})
    bmesh.ops.bevel(bm, geom=rim, offset=min(0.25, T * 0.1), segments=1, affect="EDGES")
    uv_planar(bm, [f for f in bm.faces if f not in before], 16.0, (R.random(), R.random()))


def drape(bm, x, y, ztop, L, rx, ry, seed, sides=14, rings=9, uvs=16.0):
    """A sheet of ice hanging from a bone: fluted, rx wide along the bone, ry thick, narrowing to a point L below (after the tower's cascades)."""
    R = random.Random(seed)
    sd, ph = R.uniform(0, 100), R.uniform(0, TAU)
    uvl = bm.loops.layers.uv.verify()
    rows = []
    for j in range(rings + 1):
        f = j / rings
        sc = 1 - 0.85 * f ** 0.8
        z = ztop - L * f + (0.5 * noise.noise(Vector((f * 4, sd, 0))) if 0 < j < rings else 0.0)
        row = []
        for k in range(sides):
            a = TAU * k / sides
            m = 1 + 0.16 * math.sin(5 * a + ph + 3 * f) + 0.2 * noise.noise(Vector((math.cos(a) + sd, math.sin(a), f * 3)))
            row.append(bm.verts.new(Vector((x + math.sin(a) * ry * sc * m, y + math.cos(a) * rx * sc * m, z))))
        rows.append(row)
    per = max(1, round(TAU * rx / uvs))
    for j in range(rings):
        for k in range(sides):
            k2 = (k + 1) % sides
            fc = bm.faces.new((rows[j][k], rows[j][k2], rows[j + 1][k2], rows[j + 1][k]))
            for l, kk in zip(fc.loops, (k, k + 1, k + 1, k)):
                l[uvl].uv = (kk / sides * per, l.vert.co.z / uvs)
    tip = bm.verts.new(Vector((x, y, ztop - L - 1.5)))
    for k in range(sides):
        fc = bm.faces.new((rows[-1][(k + 1) % sides], rows[-1][k], tip))
        for l in fc.loops:
            l[uvl].uv = (l.vert.co.y / uvs, l.vert.co.z / uvs)
    fc = bm.faces.new(rows[0])
    for l in fc.loops:
        l[uvl].uv = (l.vert.co.x / uvs, l.vert.co.y / uvs)


def lump(bm, c, r3, seed, sub=2):
    """Ice rubble: a lumpy faceted heap, its lower half cut flat into the lake."""
    sd = Vector((seed * 0.7, seed * 1.3, 5.0))
    before = set(bm.faces)
    for v in bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)["verts"]:
        d = v.co.copy()
        m = 1 + 0.32 * noise.noise(d * 1.3 + sd)
        v.co = Vector((c[0] + d.x * r3[0] * m, c[1] + d.y * r3[1] * m, c[2] + max(d.z * r3[2] * m, -0.5 * r3[2])))
    uv_planar(bm, [f for f in bm.faces if f not in before], 16.0, (seed * 0.137 % 1, seed * 0.291 % 1))


def collar(bm, c, out, rad, seed, n_slab=(4, 6), n_lump=(6, 9), big=1.0, sub=2):
    """The pressure collar round a bone entering the ice: rubble round the foot, slabs heaved outward from it (20-55 degrees)."""
    R = random.Random(seed)
    c = Vector(c)
    nl = R.randint(*n_lump)
    for i in range(nl):
        a = TAU * i / nl + R.uniform(-0.3, 0.3)
        p = c + Vector((math.cos(a), math.sin(a), 0)) * rad * R.uniform(0.7, 1.15)
        lump(bm, (p.x, p.y, 0.0), (R.uniform(2.5, 4.5) * big, R.uniform(2.0, 3.5) * big, R.uniform(1.5, 3.2) * big), seed * 31 + i, sub=sub)
    base = math.atan2(out.y, out.x)
    for i in range(R.randint(*n_slab)):
        a = base + R.uniform(-1.6, 1.6)
        d = Vector((math.cos(a), math.sin(a), 0))
        L, W = R.uniform(10, 19) * big, R.uniform(6, 11) * big
        slab(bm, c + d * (rad + W * 0.35), d, L, W, R.uniform(2.5, 5.0) * big, math.radians(R.uniform(20, 55)), seed * 17 + i)


def snow_ridge(bm, pts, r, seed):
    """Drifted snow along the top of a spine, between the neural spines."""
    tops = [p + ZUP * (r * 0.85) for p in pts]
    sweep(bm, tops, [(r * 1.05, r * 0.32)] * len(tops), sides=8, uvs=9.0, wob=0.25, seed=seed)


def curve_len(pts):
    return sum((b - a).length for a, b in zip(pts, pts[1:]))


def curve_at(pts, s):
    acc = 0.0
    for a, b in zip(pts, pts[1:]):
        d = (b - a).length
        if acc + d >= s:
            return a.lerp(b, (s - acc) / d), (b - a).normalized()
        acc += d
    return pts[-1], (pts[-1] - pts[-2]).normalized()


# ------------------------------------------------------------------------------------------ spine pieces
def arch_piece(name, z_crown, z_end, half, n_vert, r, spine_hs, rib_specs, foot_x, bulge, seed, clear):
    """A rib arch: n_vert vertebrae along y in [-half, half] (crown z_crown, ends z_end). rib_specs: (vertebra, rake, left, right), each
    side "rib", "snap" (snapped, its lower half in the ice), "stub" or None (nothing). clear: ice never hangs below this inside the walk."""
    R = random.Random(seed)
    bone, ice, snow = bmesh.new(), bmesh.new(), bmesh.new()
    L = 2 * half / n_vert
    cl = []
    for i in range(n_vert):
        y = -half + L * (i + 0.5)
        f = y / half
        cl.append(Vector((0.4 * math.sin(1.7 * f + seed), y, z_end + (z_crown - z_end) * (1 - f * f))))
    for i, c in enumerate(cl):
        a, b = cl[max(i - 1, 0)], cl[min(i + 1, n_vert - 1)]
        vertebra(bone, c, b - a, r * (1.0 - 0.06 * i / n_vert), L * 0.93, spine_hs[i], seed + i * 7)
    ends = [cl[0] - Vector((0, L * 0.4, 0))] + cl + [cl[-1] + Vector((0, L * 0.4, 0))]
    snow_ridge(snow, ends, r, seed + 3)
    corridor = foot_x - 2.5  # half-width of the walk under the arch: icicle tips stay 26 above the ice inside it
    hang(ice, ends, [(r, r)] * len(ends), 10, 6.0, seed + 4, floor_z=clear)
    for k in range(3):  # ice sheets hanging under the spine between the rib heads
        c = cl[1 + k * (n_vert - 2) // 3]
        dl = min(R.uniform(5, 9), c.z - r * 0.6 - 1.5 - clear)
        if dl > 1.5:
            drape(ice, c.x + R.uniform(-0.6, 0.6), c.y + L * 0.5, c.z - r * 0.6, dl, R.uniform(2.2, 3.4), 1.0, seed + 60 + k)
    kinds = {}
    for vi, rake, left, right in rib_specs:
        c = cl[vi]
        t = (cl[min(vi + 1, n_vert - 1)] - cl[max(vi - 1, 0)]).normalized()
        for sg, kind in ((-1, left), (1, right)):
            kinds[(vi, sg)] = kind
            if kind not in ("rib", "snap"):
                continue
            fx = sg * (foot_x + R.uniform(-1.2, 1.2))
            ax = Vector((sg * r * 1.05, c.y, c.z - r * 0.25))
            foot = Vector((fx, c.y + rake, -3.0))
            p1 = Vector((sg * (foot_x * 0.55), c.y + rake * 0.15, c.z + 2.5))
            p2 = Vector((sg * (foot_x + bulge + R.uniform(-1, 1)), c.y + rake * 0.7, c.z * 0.5))
            w, th = R.uniform(1.45, 1.8) * r / 2.6, R.uniform(0.9, 1.05) * r / 2.6
            if kind == "snap":
                rib(bone, ax, p1, p2, foot, w, th, t, seed + vi * 13 + sg, cut=0.42)
                # the lost lower half lies broken in the ice below the stub
                lo = bez(ax, p1, p2, foot, 26)[16:]
                frag = [Vector((p.x + sg * (4.5 + (1 - p.z / 24.0) * 3.0), p.y + rake * 0.3, max(0.4, p.z * 0.18) - 0.6)) for p in lo]
                sweep(bone, frag, [(w * 0.8, th * 0.85)] * len(frag), sides=10, uvs=6.0, side_ref=t, wob=0.05, seed=seed + 91)
                collar(ice, frag[len(frag) // 2], Vector((sg, 0, 0)), 4.0, seed + vi * 5 + 50, n_slab=(2, 3), n_lump=(3, 4), big=0.7, sub=1)
                continue
            pts, rads = rib(bone, ax, p1, p2, foot, w, th, t, seed + vi * 13 + sg)
            hang(ice, pts[: len(pts) * 3 // 4], rads, 5, 9.0, seed + vi * 3 + sg, floor_z=clear, keep=lambda p: abs(p.x) < corridor)
            if R.random() < 0.5:  # a drape off the rib's outer shoulder, outside the walk
                q = pts[len(pts) // 3]
                drape(ice, q.x + sg * 0.6, q.y, q.z - max(rads[len(pts) // 3]) * 0.6, R.uniform(7, 13), R.uniform(1.4, 2.2), 0.8, seed + vi * 7 + sg + 80)
            collar(ice, Vector((fx, foot.y, 0.0)), Vector((sg, 0, 0)), 4.0, seed + vi * 5 + sg + 20, n_slab=(2, 3), n_lump=(3, 4), sub=1)
    for i, c in enumerate(cl):  # short rib stubs where a vertebra carries no full rib
        for sg in (-1, 1):
            k = kinds.get((i, sg), "maybe")
            if k in ("rib", "snap", None) or (k == "maybe" and R.random() < 0.35):
                continue
            a = Vector((sg * r * 1.0, c.y, c.z - r * 0.3))
            b = a + Vector((sg * R.uniform(3.5, 6.0), R.uniform(0.5, 1.5), -R.uniform(1.5, 3.5)))
            sweep(bone, [a, a.lerp(b, 0.5), b], [(r * 0.5, r * 0.32), (r * 0.42, r * 0.28), (r * 0.12, r * 0.12)], sides=8, uvs=6.0,
                  side_ref=Vector((0, 1, 0)), seed=seed + i * 11 + sg)
    obj(name, "Bone", bone, MATS["Drg_Bone"], smooth=True)
    obj(name, "Ice", ice, MATS["Drg_Ice"])
    obj(name, "Snow", snow, MATS["Frost_Snow"], smooth=True)


def rib_tall():
    """A rib on five of the six vertebrae each side (the sheet's ribcage tunnel), spacing 6 to 7.5; the last vertebra carries stubs."""
    arch_piece(TALL, z_crown=41.0, z_end=37.0, half=18.0, n_vert=6, r=2.6, spine_hs=[7.0, 8.4, 9.6, 9.0, 8.0, 7.2],
               rib_specs=[(0, 2.2, "rib", "rib"), (1, 2.6, "rib", "rib"), (2, 3.0, "rib", "rib"), (3, 3.2, "rib", "rib"), (4, 3.6, "rib", "rib"),
                          (5, 0.0, "stub", "stub")], foot_x=19.0, bulge=5.0, seed=7300, clear=27.0)


def rib_broken():
    """Lower and wrecked: the +X flank keeps three ribs, the -X flank one snapped stub over its fallen half and a few short stubs."""
    arch_piece(BROKEN, z_crown=31.0, z_end=27.0, half=14.0, n_vert=5, r=2.3, spine_hs=[5.5, 6.6, 5.0, 6.0, 4.6],
               rib_specs=[(0, 2.2, "stub", "rib"), (1, 2.5, "snap", "rib"), (2, 2.8, None, "stub"), (3, 3.0, "stub", "rib"),
                          (4, 0.0, None, "stub")], foot_x=15.0, bulge=4.0, seed=7400, clear=24.5)


def spine_tail():
    """Head end at -Y: the column rises out of the ice, arches to about 19, plunges near y +6, re-emerges and lies out as the whip tail."""
    bone, ice, snow, tb = bmesh.new(), bmesh.new(), bmesh.new(), bmesh.new()
    a1 = bez(Vector((0, -60, -4)), Vector((1.0, -46, 19)), Vector((-1.5, -16, 26)), Vector((0.5, 8, -5)), 40)
    a2 = bez(Vector((1.0, 13, -3)), Vector((2.5, 24, 9)), Vector((5.0, 36, 7)), Vector((3.0, 46, 1.6)), 24)
    tail = bez(Vector((3.0, 46, 1.6)), Vector((1.0, 52, 0.9)), Vector((-4.0, 56, 1.0)), Vector((-7.5, 60, 2.8)), 14)
    seed = 7500
    for k, (curve, r0, r1, L0, L1, h0, h1) in enumerate(((a1, 2.4, 1.9, 5.0, 4.4, 6.0, 4.2), (a2, 1.7, 1.15, 3.9, 3.0, 3.6, 1.8))):
        total, s, i, line = curve_len(curve), 0.0, 0, []
        while s < total - 0.5:
            f = s / total
            L = L0 + (L1 - L0) * f
            c, t = curve_at(curve, s + L / 2)
            if c.z > -0.6 * L:  # vertebrae wholly under the ice are not built
                vertebra(bone, c, t, r0 + (r1 - r0) * f, L * 0.93, h0 + (h1 - h0) * f, seed + k * 300 + i * 7, proc=1.0 - 0.4 * f)
                line.append(c)
            s += L
            i += 1
        snow_ridge(snow, line, r0 * 0.9, seed + k)
        hang(ice, line, [(r0, r0)] * len(line), 6 - 3 * k, 3.0, seed + 40 + k)
        for p in ((curve[0], curve[-1]) if k == 0 else (curve[0],)):
            collar(ice, Vector((p.x, p.y, 0.0)), Vector((0, -1 if p.y < 0 else 1, 0)), 3.5, seed + int(p.y), n_slab=(3, 5), big=0.8)
    total, s, i = curve_len(tail), 0.0, 0  # the whip tail: tapering vertebrae lying on the ice, then a bony tip
    while s < total - 0.6:
        f = s / total
        L = 2.9 - 1.3 * f
        c, t = curve_at(tail, s + L / 2)
        vertebra(tb, c, t, 1.1 - 0.55 * f, L * 0.92, 1.6 - 1.2 * f, seed + 900 + i * 7, proc=0.5)
        s += L
        i += 1
    end, d = tail[-1], (tail[-1] - tail[-2]).normalized()
    sweep(tb, [end, end + d * 2.5 + ZUP * 0.4, end + d * 5.0 + ZUP * 1.4], [(0.5, 0.5), (0.3, 0.3), (0.05, 0.05)], sides=8, uvs=5.0, seed=seed + 950)
    obj(SPINE, "Vertebrae", bone, MATS["Drg_Bone"], smooth=True)
    obj(SPINE, "TailTip", tb, MATS["Drg_Bone"], smooth=True)
    obj(SPINE, "Ice", ice, MATS["Drg_Ice"])
    obj(SPINE, "Snow", snow, MATS["Frost_Snow"], smooth=True)


def heave(name, n_slab, big, seed):
    ice, snow = bmesh.new(), bmesh.new()
    R = random.Random(seed)
    collar(ice, Vector((0, 0, 0)), Vector((0, -1, 0)), 3.0 * big, seed, n_slab=n_slab, big=big)
    for i in range(R.randint(3, 5)):  # drifted snow banked against the slabs
        a = R.uniform(0, TAU)
        p = Vector((math.cos(a), math.sin(a), 0)) * R.uniform(3, 9) * big
        lump(snow, (p.x, p.y, 0.0), (R.uniform(4, 7) * big, R.uniform(2.5, 4) * big, R.uniform(1.0, 2.2) * big), seed + 70 + i, sub=3)
    obj(name, "IceSlabs", ice, MATS["Drg_Ice"])
    obj(name, "SnowDrift", snow, MATS["Frost_Snow"], smooth=True)


# ------------------------------------------------------------------------------------------ the skull
K_MB = 1 / 0.574  # a metaball ellipsoid's semi-axes are 0.574 x radius x size (measured in Blender 5.3)


def mball(name, elems, res):
    """elems: (centre, semi-axes, negative). Returns the converted mesh object."""
    mb = bpy.data.metaballs.new(name)
    mb.resolution = mb.render_resolution = res
    mb.threshold = 0.6
    for co, ax, neg in elems:
        e = mb.elements.new(type="ELLIPSOID")
        m = max(ax)
        e.co, e.radius, e.stiffness, e.use_negative = co, m * K_MB, 2.0, neg
        e.size_x, e.size_y, e.size_z = ax[0] / m, ax[1] / m, ax[2] / m
    o = bpy.data.objects.new(name, mb)
    bpy.context.scene.collection.objects.link(o)
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.convert(target="MESH")
    return bpy.context.view_layer.objects.active


def carve(o, cuts, M):
    """Cut the sockets, fenestrae, nostrils and palate as true holes: one exact boolean against ellipsoid cutters (metaball negatives only dent the field)."""
    if not cuts:
        return
    bm = bmesh.new()
    for co, ax, _ in cuts:
        g = bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1.0)["verts"]
        for v in g:
            v.co = M @ Vector((co[0] + v.co.x * ax[0], co[1] + v.co.y * ax[1], co[2] + v.co.z * ax[2]))
    me = bpy.data.meshes.new(o.name + "_cut")
    bm.to_mesh(me)
    bm.free()
    cutter = bpy.data.objects.new(o.name + "_cut", me)
    bpy.context.scene.collection.objects.link(cutter)
    cutter.hide_render = True
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    mod = o.modifiers.new("cut", "BOOLEAN")
    mod.operation, mod.solver, mod.object = "DIFFERENCE", "EXACT", cutter
    mod.use_self, mod.use_hole_tolerant = True, True
    bpy.ops.object.modifier_apply(modifier="cut")
    bpy.data.objects.remove(cutter)
    bpy.data.meshes.remove(me)


def mirror(elems):
    out = []
    for co, ax, neg in elems:
        out.append((co, ax, neg))
        if abs(co[0]) > 1e-3:
            out.append(((-co[0], co[1], co[2]), ax, neg))
    return out


def upper_teeth(sg):
    """(x, y, length) along the upper jaw margin in the closed cranium frame: close-set, a canine near the front, a fang at the back of the snout."""
    fs = [i / 12 for i in range(13)]
    return [(sg * (5.6 - 1.9 * f), -6 - 20.5 * f, 8.4 if i == 10 else (6.6 if i == 3 else 3.2 + 2.6 * f)) for i, f in enumerate(fs)]


def lower_teeth(sg):
    fs = [i / 10 for i in range(11)]
    return [(sg * (6.6 - 3.4 * f), -2 - 22 * f, 7.4 if i == 8 else 3.0 + 2.8 * f) for i, f in enumerate(fs)]


def cranium_elems():
    """The cranium closed, in a 44-stud frame: snout tip at y -30, occiput y +15, jaw hinge at (+-8, 9, -4)."""
    E = [((0, 9, 1), (8.5, 7.5, 7.5), False), ((0, 3, 4), (7.5, 8, 4.6), False), ((0, -4, 3.4), (7.0, 6.0, 3.6), False),
         ((5.2, -13, -0.8), (1.7, 12.0, 2.3), False), ((8.6, 1, -1.5), (1.5, 7.0, 1.7), False), ((8.2, 9, -3.2), (2.0, 2.6, 2.2), False),
         ((6.2, -4, 4.8), (3.2, 4.2, 1.9), False), ((0, 15, 4.5), (8.5, 2.2, 6.2), False), ((0, -15, 3.4), (1.6, 9.5, 1.3), False),
         ((3.5, 13.5, 7.5), (2.2, 2.4, 2.6), False)]  # the last: horn bosses
    for i, y in enumerate((-9, -14, -19, -24, -28)):
        E.append(((0, y, 2.4 - 0.55 * i), (6.0 - 0.7 * i, 3.4, 3.5 - 0.38 * i), False))
    E += [((6.9, -3.5, 1.4), (3.0, 3.4, 3.0), True), ((5.9, -12, 0.2), (1.6, 4.2, 1.9), True), ((2.4, -26.0, 2.4), (1.7, 3.3, 1.8), True),
          ((4.6, 7, 6.6), (2.4, 3.2, 2.6), True), ((7.7, 4, -0.6), (1.4, 3.0, 2.0), True), ((0, -11, -3.6), (4.0, 16.0, 2.6), True),
          ((0, 8, -4.5), (5.0, 6.0, 3.0), True)]  # orbits, antorbital fenestrae, nostrils, temporal openings, palate, braincase floor
    E += [((6.6, -3.2, 5.0), (2.6, 5.5, 1.5), False),  # the brow ridge, overhanging the socket so it reads dark from below
          ((0, 6, 8.6), (1.1, 8.0, 2.2), False), ((0, -16, 5.0), (1.0, 6.0, 1.4), False), ((1.6, -22, 4.2), (0.9, 5.0, 1.2), False)]  # sagittal and nasal crests, nostril rims
    E += [((x, y, -1.6), (1.25, 1.1, 1.5), False) for x, y, _ in upper_teeth(1)]  # tooth sockets: a scalloped bony margin
    return mirror(E)


def jaw_elems():
    """The lower jaw in the cranium's frame (closed): two rami meeting at the chin, a coronoid rise, a fenestra in each ramus."""
    E = [((0, -27, -5.6), (3.0, 3.0, 1.9), False)]
    for i in range(7):
        f = i / 6
        E.append(((3.2 + 4.9 * f, -25 + 33 * f, -6.0 + 0.6 * f), (1.6, 3.4, 2.4 + 1.0 * f), False))
    E += [((7.6, 4.5, -3.2), (1.3, 2.4, 2.6), False), ((8.2, 10, -5.0), (1.9, 2.6, 2.1), False), ((6.4, -3, -5.9), (1.0, 4.4, 1.3), True)]
    E += [((x, y, -4.6), (1.15, 1.0, 1.3), False) for x, y, _ in lower_teeth(1)]  # tooth sockets
    return mirror(E)


HINGE = Vector((0, 9.0, -4.0))


def GREAT_HORN(sg):
    """The great horns in the closed cranium frame: back and up from the horn bosses; with the head opened they sweep back at about 30 degrees."""
    return [Vector((sg * 3.6, 13.5, 8.0)), Vector((sg * 5.0, 18.0, 16.0)), Vector((sg * 7.5, 27.0, 24.0)), Vector((sg * 10.0, 40.0, 30.0))]


def skull_pose():
    """Cranium and jaw matrices: the jaw lies on the ice (chin a little lower), the cranium opens GAPE about the hinge."""
    jaw = Matrix.Translation((0, 0, 7.9 * S)) @ Matrix.Scale(S, 4) @ Matrix.Rotation(math.radians(4.0), 4, "X")  # +X turn lowers -Y (the chin)
    open_ = Matrix.Translation(HINGE) @ Matrix.Rotation(-GAPE, 4, "X") @ Matrix.Translation(-HINGE)  # -X turn lifts the snout
    return jaw @ open_, jaw


def seat(bvh, M, local, toward):
    """Where a point hanging off the jaw meets the bone: a ray from 8 units out (in the mouth) toward the bone along `toward` (closed frame),
    against the game mesh. Returns (surface point, world direction into the bone) or (None, dir) if nothing is hit."""
    d = (M.to_3x3() @ toward).normalized()
    hit = bvh.ray_cast(M @ (local - toward * 8.0), d, 24.0 * S)
    return (hit[0] if hit[0] is not None else None), d


def tooth_row(bm, M, teeth, z, down, seed, bvh, curve_back=0.25):
    """Teeth seated in the bone: each root is snapped to the remeshed jaw margin (a ray from the mouth) and sunk into it."""
    R = random.Random(seed)
    sgn = -1 if down else 1
    into = Vector((0, 0, -sgn))
    for x, y, L in teeth:
        base = Vector((x, y, z))
        d = Vector((0, curve_back, sgn)).normalized()
        tip = base + d * L + Vector((-0.12 * x, 0, 0)) * (L / 6)
        mid = base + Vector((0, 0, sgn * L * 0.55))
        rb = R.uniform(0.38, 0.48) * (0.8 + L / 12) * S  # in studs: a tooth thickens with the skull
        hit, dw = seat(bvh, M, base, into)
        off = (hit + dw * 0.25 * S - M @ base) if hit is not None else Vector()
        c = bez(base + into * 1.2, base, mid, tip, 10)  # one smooth curve from the socket to the point
        ps = [M @ p + off for p in c]
        rads = [(rb * (1.2 - 0.2 * min(1.0, 4 * i / 9)) * (1 - i / 9) ** 0.85 + 0.05, 0.0) for i in range(10)]
        sweep(bm, ps, [(r, r * 0.8) for r, _ in rads], sides=8, uvs=4.0, seed=seed + int(y * 10))


def horn(bm, M, pts, r0, seed, ridges=True):
    n = 18
    c = bez(*pts, n)
    rads = []
    for i in range(n):
        f = i / (n - 1)
        k = (1 - f) ** 0.85 + 0.03
        if ridges and f < 0.75:
            k *= 1 + 0.07 * math.sin(f * 40)
        rads.append((r0 * k, r0 * k * 0.85))
    sweep(bm, [M @ p for p in c], [(a * KS, b * KS) for a, b in rads], sides=12, uvs=6.0, wob=0.04, seed=seed)  # radii grow with the skull


def remesh_low(o, target):
    """Voxel remesh at the voxel size that lands the triangle count near `target` (the game mesh is authored at this resolution)."""
    src = o.data.copy()
    area = sum(p.area for p in o.data.polygons)
    v = math.sqrt(area / (target / 2))
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    for _ in range(4):
        o.data = src.copy()
        mod = o.modifiers.new("rm", "REMESH")
        mod.mode, mod.voxel_size, mod.use_smooth_shade = "VOXEL", v, True
        bpy.ops.object.modifier_apply(modifier="rm")
        o.data.calc_loop_triangles()
        tr = len(o.data.loop_triangles)
        if 0.8 * target <= tr <= SUB_CAP:
            break
        v *= math.sqrt(tr / target)
    sm = o.modifiers.new("sm", "CORRECTIVE_SMOOTH")
    sm.factor, sm.iterations, sm.use_only_smooth = 0.5, 4, True
    bpy.ops.object.modifier_apply(modifier="sm")
    o.data.calc_loop_triangles()
    return len(o.data.loop_triangles), v


def unwrap(o):
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    if not o.data.uv_layers:
        o.data.uv_layers.new(name="UVMap")
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(64), island_margin=0.004, area_weight=0.0, correct_aspect=True, scale_to_bounds=False)
    bpy.ops.uv.average_islands_scale()
    try:
        bpy.ops.uv.pack_islands(rotate=True, margin=0.004, shape_method="CONCAVE")
    except TypeError:
        bpy.ops.uv.pack_islands(rotate=True, margin=0.004)
    bpy.ops.object.mode_set(mode="OBJECT")


def bake_noise(low, size):
    """Object-space noise for the skull composite, as two EMIT bakes, each channel standardised over the covered texels.
    UV-space noise jumped at every smart-UV island edge (the stepped patches on the snout and brow); this runs on across seams and from cranium to jaw.
    Returns f1 (broad tint and frost break-up), f2 (grain), crf (crack lines where it crosses zero, stretched along the skull), the crack mask
    and streak (stretched down the skull's height: grime runs)."""
    m = bpy.data.materials.new("noise_tmp")
    try:
        m.use_nodes = True
    except Exception:
        pass
    nt = m.node_tree
    N = nt.nodes
    for n in list(N):
        N.remove(n)
    out, em, cc, tc = N.new("ShaderNodeOutputMaterial"), N.new("ShaderNodeEmission"), N.new("ShaderNodeCombineColor"), N.new("ShaderNodeTexCoord")
    img = N.new("ShaderNodeTexImage")
    N.active = img
    nt.links.new(cc.outputs[0], em.inputs["Color"])
    nt.links.new(em.outputs[0], out.inputs["Surface"])

    def noise(scale, stretch, detail, offset):
        mp = N.new("ShaderNodeMapping")
        mp.inputs["Location"].default_value, mp.inputs["Scale"].default_value = offset, stretch
        nz = N.new("ShaderNodeTexNoise")
        nz.inputs["Scale"].default_value, nz.inputs["Detail"].default_value = scale, detail
        nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])
        nt.links.new(mp.outputs["Vector"], nz.inputs["Vector"])
        return nz.outputs["Fac"]

    passes = [[(0.06, (1, 1, 1), 3.0, (11, 3, 7)), (0.9, (1, 1, 1), 2.0, (5, 17, 2)), (0.12, (1, 0.25, 1), 2.0, (23, 9, 31))],
              [(0.1, (1, 1, 1), 2.0, (41, 13, 3)), (0.3, (1, 1, 0.12), 3.0, (7, 29, 11)), (0.1, (1, 1, 1), 2.0, (41, 13, 3))]]
    keep = list(low.data.materials)
    low.data.materials.clear()
    low.data.materials.append(m)
    chans = []
    for spec in passes:
        for i, s in enumerate(spec):
            for l in list(cc.inputs[i].links):
                nt.links.remove(l)
            nt.links.new(noise(*s), cc.inputs[i])
        im = bpy.data.images.new("bk_noise", size, size, alpha=False, float_buffer=True, is_data=True)
        img.image = im
        bpy.ops.object.select_all(action="DESELECT")
        low.select_set(True)
        bpy.context.view_layer.objects.active = low
        bpy.ops.object.bake(type="EMIT", margin=16)
        a = np.empty(size * size * 4, np.float32)
        im.pixels.foreach_get(a)
        a = a.reshape(size, size, 4)
        chans += [a[..., k].copy() for k in range(3)]
        bpy.data.images.remove(im)
    low.data.materials.clear()
    for mm in keep:
        low.data.materials.append(mm)
    bpy.data.materials.remove(m)
    cover = chans[0] > 1e-6
    res = []
    for c in chans[:5]:
        z = np.zeros_like(c)
        v = c[cover]
        z[cover] = (v - v.mean()) / (v.std() + 1e-6)
        res.append(z)
    return res


def bake_skull_part(low, high, mname, size=2048):
    """Bake normal (fine copy -> game mesh), AO and object-space normal on the game mesh; compose Color / Roughness; build the material."""
    sc = bpy.context.scene
    eng = sc.render.engine
    sc.render.engine = "CYCLES"
    sc.cycles.device, sc.cycles.samples = "CPU", 48
    sc.render.bake.margin, sc.render.bake.use_clear = 16, True
    tmp = bpy.data.materials.new("bake_tmp")
    try:
        tmp.use_nodes = True
    except Exception:
        pass
    tn = tmp.node_tree.nodes.new("ShaderNodeTexImage")
    tmp.node_tree.nodes.active = tn
    low.data.materials.clear()
    low.data.materials.append(tmp)
    out = {}
    for kind in ("NORMAL", "AO", "OBJN"):
        im = bpy.data.images.new(f"bk_{mname}_{kind}", size, size, alpha=False, float_buffer=True, is_data=True)
        tn.image = im
        bpy.ops.object.select_all(action="DESELECT")
        low.select_set(True)
        bpy.context.view_layer.objects.active = low
        if kind == "NORMAL":
            high.hide_render = False
            high.select_set(True)
            bpy.ops.object.bake(type="NORMAL", use_selected_to_active=True, cage_extrusion=0.6 * S, max_ray_distance=1.5 * S,
                                normal_space="TANGENT", margin=16)
            high.hide_render = True
        elif kind == "AO":
            bpy.ops.object.bake(type="AO", margin=16)
        else:
            bpy.ops.object.bake(type="NORMAL", normal_space="OBJECT", margin=16)
        a = np.empty(size * size * 4, np.float32)
        im.pixels.foreach_get(a)
        out[kind] = a.reshape(size, size, 4)[..., :3].copy()
        bpy.data.images.remove(im)
    f1, f2, crf, cmask, streak = bake_noise(low, size)
    sc.render.engine = eng
    ao = np.clip(out["AO"][..., 0], 0, 1)
    upz = np.clip(out["OBJN"][..., 2] * 2 - 1, -1, 1)
    crack = np.exp(-(crf / 0.02) ** 2) * (cmask > 0.6)
    frost = np.clip((upz - 0.45) * 2.2, 0, 1) * np.clip(0.6 + 0.5 * f1, 0, 1)
    col = np.array([0.66, 0.62, 0.55]) * (0.90 + 0.07 * f1[..., None] + 0.025 * f2[..., None])  # weathered grey-brown bone
    col = col * (0.22 + 0.78 * (ao ** 1.5)[..., None])
    wash = (np.clip(0.6 - ao, 0, 0.6) / 0.6)[..., None]  # dark crevice wash in the sockets, fenestrae and under the brow
    col = col * (1 - 0.5 * wash) + np.array([0.15, 0.12, 0.09]) * 0.5 * wash
    grime = (np.clip(streak * 0.5 - 0.15, 0, 1) * np.clip(0.4 - upz, 0, 1))[..., None]  # runs down the sides and under the jaw
    col = col * (1 - 0.4 * grime) + np.array([0.24, 0.20, 0.15]) * 0.4 * grime
    col = col * (1 - 0.3 * crack[..., None])
    col = col + (np.array([0.88, 0.92, 0.97]) - col) * frost[..., None] * 0.55
    rough = 0.70 + 0.12 * (1 - ao) + 0.04 * f2 - 0.12 * frost
    m = material(mname, save(mname + "_Color", np.clip(col, 0, 1)), save(mname + "_Roughness", np.clip(rough, 0, 1), True),
                 save(mname + "_Normal", np.clip(out["NORMAL"], 0, 1), True))
    low.data.materials.clear()
    low.data.materials.append(m)
    bpy.data.materials.remove(tmp)
    return m


def register(piece, sub, o):
    """Put a non-bmesh object (a baked skull part) into the piece the way obj() does."""
    o.name = o.data.name = f"{piece}__{sub}"
    o.data.calc_loop_triangles()
    tris = len(o.data.loop_triangles)
    assert tris < SUB_CAP, (o.name, tris)
    PIECES.setdefault(piece, []).append(o)
    manifest["pieces"].setdefault(piece, {"sub_meshes": {}})["sub_meshes"][o.name] = tris


def skull():
    Mc, Mj = skull_pose()
    parts = {}
    for key, elems, M, target in (("Cranium", cranium_elems(), Mc, 15500), ("Jaw", jaw_elems(), Mj, 9000)):
        pos, cuts = [e for e in elems if not e[2]], [e for e in elems if e[2]]
        hi = mball(f"DrgHi{key}", pos, 0.22)
        hi.data.transform(M)
        carve(hi, cuts, M)
        sd = Vector((3.1, 7.7, 1.3)) if key == "Cranium" else Vector((9.0, 2.0, 4.0))
        hi.data.update()
        for v in hi.data.vertices:  # bone surface: shallow pitting and grain, carried into the normal map by the bake
            p = v.co.copy()
            q = p / KS
            v.co = p + v.normal * KS * (0.10 * noise.noise(q * 0.9 + sd) + 0.05 * noise.noise(Vector((q.x * 3, q.y * 0.6, q.z * 3)) + sd))
        lo = mball(f"DrgLo{key}", pos, 0.5)
        lo.data.transform(M)
        carve(lo, cuts, M)
        tr, vox = remesh_low(lo, target)
        print("DRG_SKULL", key, "tris", tr, "voxel", round(vox, 3), "hi verts", len(hi.data.vertices), flush=True)
        unwrap(lo)
        hi.hide_render = True
        parts[key] = (lo, hi)
    bvh = {k: BVHTree.FromPolygons([v.co.copy() for v in parts[k][0].data.vertices], [tuple(f.vertices) for f in parts[k][0].data.polygons]) for k in parts}
    hs = bmesh.new()  # horns, brow and cheek spines (cranium), jaw spurs, crest spikes and the fangs: tiled bone
    for sg in (-1, 1):
        horn(hs, Mc, GREAT_HORN(sg), 2.4, 7801 + sg)
        horn(hs, Mc, [Vector((sg * 7.2, 11, 4.0)), Vector((sg * 10, 13, 9.0)), Vector((sg * 12.5, 15, 13.0)), Vector((sg * 14, 19, 15.0))], 1.2, 7811 + sg)
        horn(hs, Mc, [Vector((sg * 6.5, -2.5, 5.6)), Vector((sg * 7.6, 0.5, 8.2)), Vector((sg * 8.6, 3.5, 9.4)), Vector((sg * 9.4, 6.0, 9.6))], 0.75, 7821 + sg, False)
        horn(hs, Mc, [Vector((sg * 9.6, 2.0, -1.4)), Vector((sg * 11.5, 4.5, -1.0)), Vector((sg * 13.0, 7.0, -0.2)), Vector((sg * 14.0, 9.5, 0.8))], 0.8, 7831 + sg, False)
        horn(hs, Mj, [Vector((sg * 8.6, 10.5, -6.0)), Vector((sg * 10.2, 13.0, -6.6)), Vector((sg * 11.4, 15.0, -6.0)), Vector((sg * 12.0, 16.5, -5.0))], 0.7, 7841 + sg, False)
    for i, y in enumerate((16.5, 18.5, 20.5)):  # crest spikes along the frill
        horn(hs, Mc, [Vector((0, y - 1.5, 9.0 - i * 0.8)), Vector((0, y - 1.0, 11.5 - i)), Vector((0, y - 0.3, 13.5 - i)), Vector((0, y + 0.7, 14.5 - i))],
             0.7 - 0.1 * i, 7850 + i, False)
    for sg in (-1, 1):  # close-set rows seated in their sockets
        tooth_row(hs, Mc, upper_teeth(sg), -2.6, True, 7860 + sg, bvh["Cranium"])
        tooth_row(hs, Mj, lower_teeth(sg), -4.1, False, 7870 + sg, bvh["Jaw"])
    obj(SKULL, "HornsTeeth", hs, MATS["Drg_Bone"], smooth=True)
    ice = bmesh.new()
    R = random.Random(7900)
    for sg in (-1, 1):  # icicles hung from the upper jaw margin between the teeth, rooted on the bone
        t = upper_teeth(sg)
        for (x0, y0, _), (x1, y1, _) in zip(t, t[1:]):
            hit, _d = seat(bvh["Cranium"], Mc, Vector(((x0 + x1) / 2, (y0 + y1) / 2, -2.6)), Vector((0, 0, 1)))
            if hit is not None and R.random() < 0.75:
                L = min(hit.z - 2.0, R.uniform(2.5, 9.0) * KS)
                if L > 1.0:
                    icicle(ice, hit.x, hit.y, hit.z + 0.4, L, R.uniform(0.35, 0.7) * KS)
    for _ in range(14):  # and from the brow, cheeks and palate (rooted by a ray up from below)
        lp = Vector((R.uniform(-8, 8), R.uniform(-22, 6), -6.0))
        hit, _d = seat(bvh["Cranium"], Mc, lp, Vector((0, 0, 1)))
        if hit is not None:
            L = min(hit.z - 2.0, R.uniform(2.0, 7.0) * KS)
            if L > 1.0:
                icicle(ice, hit.x, hit.y, hit.z + 0.4, L, R.uniform(0.3, 0.6) * KS)
    for sg in (-1, 1):  # and under the great horns
        hc = bez(*GREAT_HORN(sg), 11)
        for f in (0.35, 0.6, 0.85):
            p = Mc @ hc[int(f * 10)]
            icicle(ice, p.x, p.y, p.z - 1.0, R.uniform(2.0, 6.0) * KS, R.uniform(0.35, 0.6) * KS)
    for sg in (-1, 1):  # the pressure collar round the jaw: rubble along both rami and the chin, slabs heaved outward
        for y in (-22, -8, 6):
            p = Mj @ Vector((sg * 7.5, y, -7.5))
            collar(ice, Vector((p.x, p.y, 0.0)), Vector((sg, 0, 0)), 4.5 * KS, 7910 + y + sg * 3, n_slab=(0, 1), n_lump=(3, 4), big=1.1)  # low: the jaw stays in view
    chin = Mj @ Vector((0, -30, -7))
    collar(ice, Vector((chin.x, chin.y, 0.0)), Vector((0, -1, 0)), 5.0 * KS, 7950, n_slab=(1, 2), n_lump=(4, 6), big=1.2)  # low, so the chin and its teeth show
    back = Mj @ Vector((0, 16, -7))
    collar(ice, Vector((back.x, back.y, 0.0)), Vector((0, 1, 0)), 7.0 * KS, 7960, n_slab=(3, 4), n_lump=(5, 7), big=1.2 * KS)
    obj(SKULL, "IceHeaveIcicles", ice, MATS["Drg_Ice"])
    for key, mname in (("Cranium", "Drg_Skull"), ("Jaw", "Drg_Jaw")):
        lo, hi = parts[key]
        bake_skull_part(lo, hi, mname)
        register(SKULL, key, lo)
    for key in parts:
        bpy.data.objects.remove(parts[key][1])


# ------------------------------------------------------------------------------------------ review renders
LAYOUT = [  # the lake assembly for the review shots only (BiomeDressing owns the game placement): piece, x, y, yaw (deg)
    (SKULL, 0, -55, 0), (TALL, 3, 52, -6), (TALL, 10, 92, -12), (BROKEN, 22, 135, -20), (SPINE, 48, 222, -18), (SPINE, 88, 340, -8),
    (HEAVE_A, -22, 30, 40), (HEAVE_B, 26, 70, -30), (HEAVE_A, 34, 112, 120), (HEAVE_B, 12, 168, 75), (HEAVE_B, 66, 282, 10),
]


def lake_shots():
    sc = bpy.context.scene
    cam = sc.camera
    sc.world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.58, 0.68, 0.80, 1)
    sun = bpy.data.objects["sun"]
    sun.data.energy = 2.6
    sun.rotation_euler = (math.radians(62), 0.0, math.radians(-130))
    g = bpy.data.objects["Ground"]
    g.scale, g.location = (1500, 1500, 1), Vector((0, 150, 0))
    p = next(n for n in g.data.materials[0].node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    p.inputs["Base Color"].default_value, p.inputs["Roughness"].default_value = (0.10, 0.15, 0.21, 1), 0.18  # dark lake ice
    for os_ in PIECES.values():
        for o in os_:
            o.hide_render = True
    for name, x, y, yaw in LAYOUT:
        if name in PIECES:
            put(name, x, y, 0.0, math.radians(yaw))
    for o in bpy.data.objects:
        if o.name.startswith("Ref_Figure"):
            o.hide_render = False
            o.location = (16.0, -128.0, 0.0)
    shots = [("skull_eye", (70, -150, 6.0), (0, -60, 26), 35), ("tunnel_walk", (3, 18, 5.5), (8, 90, 16), 30),
             ("road_far", (360, -330, 95), (20, 70, 14), 42), ("skull_front", (6, -215, 10), (0, -60, 28), 40),
             ("broken_arch", (-40, 120, 8), (22, 135, 18), 30), ("tail", (120, 300, 20), (70, 300, 6), 35)]
    out = []
    for name, eye, tgt, lens in shots:
        path = CAP / f"dragon_{name}.png"
        shoot(sc, cam, Vector(eye), Vector(tgt), lens, path, res=(1280, 960))
        out.append(path)
    return out


prep()
snow_mat()
bone_maps()
ice_maps()
run_family([(SKULL, skull), (TALL, rib_tall), (BROKEN, rib_broken), (SPINE, spine_tail),
            (HEAVE_A, lambda: heave(HEAVE_A, (5, 7), 1.0, 7601)), (HEAVE_B, lambda: heave(HEAVE_B, (3, 4), 0.65, 7602))])
if not NORENDER and not ONLY:
    for p in lake_shots():
        print("DRG_SHOT", p.relative_to(ROOT), flush=True)
print("DRG_OK", flush=True)
