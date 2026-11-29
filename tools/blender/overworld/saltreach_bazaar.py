"""Saltreach bazaar family (win-120): the basin's salt-trading town. Plaster houses, a domed courtyard house, a tower house, three merchant
stalls, a covered souk arcade, the town gate, a well court, date palms, lantern lines, a caravan tent, goods piles and a town wall.

  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --python-exit-code 1 -P tools/blender/overworld/saltreach_bazaar.py
  (env SALT_ONLY=A,B builds a subset, SALT_NORENDER=1 skips the eye-height renders)

Why new: creator, 29 Nov 2026: "Saltreach also looks rather barren and dry, we need to create intricate detailed cities and civilisations,
markets, bazaars etc. we need life in this game too." The coastal kit (saltreach_built.py) has fisher huts and salt pans but no town.
Original procedural work on saltreach_lib (exec'd): writes assets/source/overworld/saltreach/bazaar/ + family_bazaar.json, merged into the
Saltreach upload pack. Axes: Blender Z up, base centre at the origin, front -Y (Roblox +Z after glTF), the side a building turns to the street.
"""
from pathlib import Path

exec(compile((Path(__file__).resolve().parent / "saltreach_lib.py").read_text(encoding="utf-8"), "saltreach_lib.py", "exec"))

T, S, I, R, C, G, K = "Salt_Timber", "Salt_Stone", "Salt_Iron", "Salt_Rope", "Salt_Canvas", "Salt_Glow", "Salt_Bark"
PL, TL, DY, RG, CL, BR, GD, FR, PB = "Salt_Plaster", "Salt_Tile", "Salt_Dye", "Salt_Rug", "Salt_Clay", "Salt_Brass", "Salt_Goods", "Salt_Frond", "Salt_PalmBark"


# ------------------------------------------------------------------------------------------ materials
def m_plaster():
    """Lime-washed mud plaster: the wash wears thin to ochre mud, falls away in patches over brick courses, streaks under the rain line."""
    n = 1024
    g1, g2, g3 = field(n, 1.6, 501), field(n, 1.1, 502), field(n, 0.6, 503)
    streak = field(n, 1.0, 504, 10.0)
    thin = np.clip((g1 * 0.6 + g2 * 0.4 - 0.7) * 0.45, 0, 0.35)[..., None]
    col = np.array([0.88, 0.83, 0.72]) * (0.93 + 0.04 * g3[..., None]) * (1 - thin) + np.array([0.66, 0.51, 0.35]) * (0.94 + 0.05 * g3[..., None]) * thin
    yy, xx = np.mgrid[0:n, 0:n]
    row = yy // 64
    joint = (((xx + (row % 2) * 64) % 128) < 6) | ((yy % 64) < 5)
    spall = field(n, 1.8, 505) > 2.2
    brick = np.where(joint[..., None], np.array([0.44, 0.37, 0.29]), np.array([0.60, 0.50, 0.39]) * (0.9 + 0.1 * g2[..., None]))
    col = np.where(spall[..., None], brick, col)
    rim = (field(n, 1.8, 505) > 2.0) & ~spall  # the broken edge of the wash round a spall
    col = np.where(rim[..., None], col * 0.86, col)
    dirt = np.clip((streak - 0.8) * 0.35, 0, 0.28)[..., None]
    col = col * (1 - dirt) + np.array([0.47, 0.39, 0.29]) * dirt
    crack = (np.abs(field(n, 1.3, 506)) < 0.022) & (field(n, 1.0, 507) > 0.7)
    col = np.where(crack[..., None], col * 0.7, col)
    h = 0.55 + 0.05 * g1 + 0.03 * g3 - 0.2 * spall - 0.06 * rim - 0.08 * crack - 0.1 * (joint & spall)
    return mk(PL, col, h, 0.86 + 0.06 * g2 - 0.05 * thin[..., 0], 5.0)


def m_tile():
    """Glazed tile: turquoise and white squares carrying cobalt diamonds and ochre centres, in a cream grout; the glaze is glossy, the grout not."""
    n, c = 1024, 128
    r = np.random.default_rng(521)
    yy, xx = np.mgrid[0:n, 0:n]
    i, j = yy // c, xx // c
    u, v = (xx % c) / c - 0.5, (yy % c) / c - 0.5
    grout = (np.abs(u) > 0.46) | (np.abs(v) > 0.46)
    alt = ((i + j) % 2 == 0)[..., None]
    dia = (np.abs(u) + np.abs(v)) < 0.3
    dot = (np.abs(u) + np.abs(v)) < 0.08
    ring = np.abs(np.abs(u) + np.abs(v) - 0.38) < 0.025
    turq, cob, white, ochre = np.array([0.08, 0.50, 0.53]), np.array([0.07, 0.15, 0.44]), np.array([0.88, 0.86, 0.78]), np.array([0.80, 0.57, 0.18])
    col = np.where(alt, turq, white)
    col = np.where(dia[..., None], np.where(alt, cob, turq), col)
    col = np.where(ring[..., None], np.where(alt, white, cob), col)
    col = np.where(dot[..., None], ochre, col)
    col = col * r.uniform(0.9, 1.07, (8, 8))[i, j][..., None] * (0.97 + 0.03 * field(n, 1.4, 522)[..., None])
    craze = np.abs(field(n, 0.9, 523)) < 0.02
    col = np.where(craze[..., None], col * 0.85, col)
    col = np.where(grout[..., None], np.array([0.66, 0.61, 0.52]), col)
    pillow = 1 - np.clip((np.maximum(np.abs(u), np.abs(v)) - 0.38) * 8, 0, 1)
    h = np.where(grout, 0.25, 0.5 + 0.12 * pillow)
    return mk(TL, col, h, np.where(grout, 0.85, 0.16 + 0.1 * craze), 4.0)


def DQ(q):
    return ((q % 2) * 0.5, (q // 2) * 0.5, 0.5, 0.5)


def m_dye():
    """Four dyed cloths in one atlas (quadrant q, see DQ): madder with cream stripes, indigo with white and saffron pinstripes,
    saffron with madder bands, teal with cream pinstripes. Plain weave, sun-faded and stained."""
    n, h = 1024, 512
    yy, xx = np.mgrid[0:h, 0:h]
    weave = 0.9 + 0.07 * ((xx // 2 + yy // 2) % 2)

    def quad(seed, bg, stripes):
        col = np.broadcast_to(np.array(bg, float), (h, h, 3)).copy()
        for per, w, c, ph in stripes:
            col[((xx + ph) % per) < w] = c
        fade = 0.84 + 0.16 * np.clip(field(h, 1.6, seed), -1, 1)
        stain = np.clip((field(h, 1.2, seed + 1) - 1.0) * 1.2, 0, 0.4)[..., None]
        col = col * (weave * fade)[..., None]
        return col * (1 - stain) + np.array([0.40, 0.32, 0.22]) * stain

    col = np.zeros((n, n, 3))
    col[:h, :h] = quad(531, (0.58, 0.11, 0.07), [(64, 20, (0.86, 0.80, 0.66), 0), (64, 4, (0.84, 0.58, 0.14), 26)])
    col[:h, h:] = quad(533, (0.09, 0.13, 0.31), [(96, 8, (0.86, 0.84, 0.76), 0), (96, 4, (0.84, 0.58, 0.12), 20)])
    col[h:, :h] = quad(535, (0.82, 0.55, 0.15), [(128, 12, (0.50, 0.11, 0.07), 0), (128, 6, (0.50, 0.11, 0.07), 26)])
    col[h:, h:] = quad(537, (0.11, 0.38, 0.36), [(48, 6, (0.82, 0.76, 0.60), 0)])
    yy, xx = np.mgrid[0:n, 0:n]
    return mk(DY, col, 0.5 + 0.1 * ((xx // 2 + yy // 2) % 2), np.full((n, n), 0.9), 3.0, double=True)


def m_rug():
    """Four knotted rugs in one atlas (quadrant q): guard stripes, a running-zigzag border, a lattice field and a stepped medallion."""
    n, h = 1024, 512
    yy, xx = np.mgrid[0:h, 0:h]
    x, y = xx / h - 0.5, yy / h - 0.5
    d = np.maximum(np.abs(x), np.abs(y))
    md = np.abs(x) + np.abs(y)

    def rug(seed, pal):
        col = np.broadcast_to(np.array(pal[0], float), (h, h, 3)).copy()
        fx, fy = (x * 11) % 1 - 0.5, (y * 11) % 1 - 0.5
        col[(np.abs(fx) + np.abs(fy)) < 0.2] = pal[2]
        col[(np.abs(fx) + np.abs(fy)) < 0.07] = pal[3]
        for r_, k in ((0.27, 3), (0.21, 4), (0.13, 1), (0.06, 3)):
            col[md < r_] = pal[k]
        col[(d > 0.35) & (d < 0.44)] = pal[1]
        zz = (np.abs((x + y) * 26 % 2 - 1) < 0.3) | (np.abs((x - y) * 26 % 2 - 1) < 0.3)
        col[(d > 0.37) & (d < 0.42) & zz] = pal[4]
        col[(d > 0.445) & (d < 0.465)] = pal[3]
        col[d >= 0.465] = pal[1]
        pile = 0.9 + 0.07 * np.clip(field(h, 0.4, seed), -2, 2)
        wear = np.clip((field(h, 1.5, seed + 1) - 1.0) * 0.5, 0, 0.3)[..., None]
        return col * pile[..., None] * (1 - wear) + np.array([0.55, 0.50, 0.42]) * wear * 0.6

    ivory, navy, madder, ochre, indigo, rust, teal = (0.86, 0.80, 0.66), (0.08, 0.10, 0.24), (0.55, 0.10, 0.08), (0.78, 0.55, 0.18), (0.10, 0.14, 0.30), (0.62, 0.26, 0.09), (0.14, 0.38, 0.35)
    col = np.zeros((n, n, 3))
    col[:h, :h] = rug(541, (madder, navy, ivory, ochre, ivory))
    col[:h, h:] = rug(543, (indigo, rust, ivory, madder, ochre))
    col[h:, :h] = rug(545, (ivory, madder, indigo, teal, ochre))
    col[h:, h:] = rug(547, (rust, (0.12, 0.08, 0.06), ivory, indigo, ochre))
    return mk(RG, col, 0.5 + 0.05 * field(n, 0.4, 549), np.full((n, n), 0.95), 3.0, double=True)


def m_clay():
    n = 512
    g1, g2 = field(n, 1.3, 551), field(n, 0.7, 552)
    col = np.array([0.64, 0.36, 0.21]) * (0.9 + 0.07 * g1[..., None])
    bloom = np.clip((field(n, 1.6, 553) - 0.9), 0, 0.5)[..., None]  # chalky salt bloom
    col = col * (1 - bloom) + np.array([0.86, 0.80, 0.70]) * bloom
    rings = 0.03 * np.sin(np.mgrid[0:n, 0:n][0] * TAU / 24)  # throwing rings round the pot
    return mk(CL, col, 0.5 + 0.05 * g1 + rings, 0.72 + 0.1 * g2, 4.0)


def m_brass():
    n = 256
    g = field(n, 1.2, 561)
    tar = np.clip((field(n, 1.0, 562) - 0.3) * 1.1, 0, 1)[..., None]
    col = np.array([0.80, 0.60, 0.28]) * (1 - tar) + np.array([0.30, 0.32, 0.20]) * tar
    return mk(BR, col * (0.92 + 0.06 * g[..., None]), 0.5 + 0.1 * g, 0.32 + 0.4 * tar[..., 0], 3.0, metal=0.95 - 0.6 * tar[..., 0])


GOODS = [(0.85, 0.60, 0.10), (0.62, 0.14, 0.06), (0.45, 0.30, 0.16), (0.45, 0.12, 0.14), (0.40, 0.45, 0.20), (0.80, 0.32, 0.06),
         (0.30, 0.13, 0.06), (0.72, 0.48, 0.22), (0.92, 0.91, 0.88), (0.13, 0.11, 0.10), (0.74, 0.36, 0.42), (0.55, 0.60, 0.33),
         (0.16, 0.20, 0.42), (0.90, 0.56, 0.26), (0.82, 0.72, 0.46), (0.34, 0.35, 0.15)]
SPICES = (0, 1, 2, 3, 5, 4, 10, 11, 7, 12, 13, 9, 8, 14)
DATES, APRICOT, SALTG = 6, 13, 8


def m_goods():
    """Sixteen loose goods (spices, dates, grain, salt...) in 128 px cells; GQ(i) is cell i's UV rect."""
    n = 512
    grain, g = np.clip(field(n, 0.2, 571), -2, 2), field(n, 1.2, 572)
    yy, xx = np.mgrid[0:n, 0:n]
    col = np.array(GOODS)[(yy // 128) * 4 + xx // 128] * (0.86 + 0.06 * grain[..., None] + 0.05 * g[..., None])
    return mk(GD, col, 0.5 + 0.12 * grain, np.full((n, n), 0.85), 6.0)


def GQ(i):
    return ((i % 4) * 0.25 + 0.02, (i // 4) * 0.25 + 0.02, 0.21, 0.21)


def m_frond():
    """Date-palm leaflets: left half live (dark base to yellow-green, scorched tips), right half dry (tan to straw); v runs base to tip."""
    n = 256
    v, u = np.meshgrid(np.linspace(0, 1, n), np.linspace(0, 1, n), indexing="ij")
    left = (u < 0.5)[..., None]
    vein = np.exp(-(((u % 0.5) / 0.5 - 0.5) / 0.06) ** 2)[..., None]
    g = field(n, 1.2, 581)[..., None]
    vv = v[..., None]
    green = np.array([0.20, 0.30, 0.12]) * (1 - vv) + np.array([0.52, 0.56, 0.26]) * vv
    dry = np.array([0.42, 0.33, 0.20]) * (1 - vv) + np.array([0.68, 0.57, 0.38]) * vv
    col = np.where(left, green, dry) * (0.9 + 0.06 * g) + 0.06 * vein
    burn = np.clip((vv - 0.86) * 4, 0, 1) * left * 0.5
    col = col * (1 - burn) + np.array([0.56, 0.46, 0.26]) * burn
    return mk(FR, col, 0.5 + 0.3 * vein[..., 0], np.full((n, n), 0.55), 4.0, double=True)


def m_palmbark():
    """Date-palm trunk: warm grey-brown with the crossing scars of cut leaf bases (a diamond lattice), darker in the grooves."""
    n = 512
    yy, xx = np.mgrid[0:n, 0:n]
    u, v = xx / n * 3, yy / n * 2
    d1, d2 = np.abs((u + v) % 1 - 0.5), np.abs((u - v) % 1 - 0.5)
    groove = np.clip(1 - np.minimum(d1, d2) / 0.09, 0, 1)
    g, f = field(n, 1.3, 591), field(n, 0.5, 592)
    col = np.array([0.50, 0.41, 0.31]) * (0.86 + 0.08 * g[..., None] + 0.04 * f[..., None])
    col = col * (1 - 0.55 * groove[..., None]) + np.array([0.20, 0.16, 0.12]) * 0.55 * groove[..., None]
    fibre = np.clip((field(n, 0.8, 593, 12.0) - 1.2) * 0.6, 0, 0.3)[..., None]
    col = col * (1 - fibre) + np.array([0.66, 0.56, 0.42]) * fibre
    return mk(PB, col, 0.55 - 0.3 * groove + 0.04 * g, 0.88 + 0.05 * f, 6.0)


MAT_BUILDERS.update({PB: m_palmbark, PL: m_plaster, TL: m_tile, DY: m_dye, RG: m_rug, CL: m_clay, BR: m_brass, GD: m_goods, FR: m_frond})


# ------------------------------------------------------------------------------------------ geometry helpers
_GEN = [0]


def snap(bm):
    """Stamp every unstamped vert with a fresh generation; moved(bm, g) then takes the verts made since (unstamped, or stamped later by a
    nested snap). Python sets of BMVerts lose their members once bmesh.ops.subdivide_edges runs, so tracking rides on a vert int layer."""
    lay = bm.verts.layers.int.get("gen")
    if lay is None:
        lay = bm.verts.layers.int.new("gen")
    _GEN[0] += 1
    for v in bm.verts:
        if v[lay] == 0:
            v[lay] = _GEN[0]
    return _GEN[0]


def moved(bm, g, rz=0.0, d=(0, 0, 0), cent=(0, 0, 0), M=None):
    """Turn (about Z by rz, or by matrix M) then shift the verts made since snap(bm) returned g."""
    lay = bm.verts.layers.int.get("gen")
    vs = [v for v in bm.verts if v[lay] == 0 or v[lay] > g]
    if M is not None or rz:
        bmesh.ops.rotate(bm, verts=vs, cent=cent, matrix=M if M is not None else Matrix.Rotation(rz, 3, "Z"))
    bmesh.ops.translate(bm, verts=vs, vec=Vector(d))
    return vs


def uv_box(bm, faces, uvs=8.0):
    """World-stud box projection (the same as bx's stone mode): u along the face's horizontal axis, v up."""
    uvl = _uvl(bm)
    for f in faces:
        f.normal_update()
        a = max(range(3), key=lambda i: abs(f.normal[i]))
        ua, va = (0, 1) if a == 2 else (1 - a, 2)
        for l in f.loops:
            c = l.vert.co
            l[uvl].uv = (c[ua] / uvs, c[va] / uvs)


def uv_fn(bm, n0, fn, region):
    """Faces made since face count n0 take UVs fn(co) -> (s, t) in 0..1, placed inside region (u0, v0, us, vs) of an atlas."""
    uvl = _uvl(bm)
    bm.faces.ensure_lookup_table()
    u0, v0, us, vs = region
    for f in bm.faces[n0:]:
        for l in f.loops:
            s, t = fn(l.vert.co)
            l[uvl].uv = (u0 + us * min(max(s, 0.01), 0.99), v0 + vs * min(max(t, 0.01), 0.99))


def prism(bm, poly, y0, y1, uvs=8.0):
    """Extrude a simple polygon in the XZ plane (list of (x, z)) between y0 and y1."""
    before = set(bm.faces)
    fr = [bm.verts.new((x, y0, z)) for x, z in poly]
    bk = [bm.verts.new((x, y1, z)) for x, z in poly]
    bm.faces.new(fr)
    bm.faces.new(bk[::-1])
    for i in range(len(poly)):
        j = (i + 1) % len(poly)
        bm.faces.new((fr[i], fr[j], bk[j], bk[i]))
    uv_box(bm, [f for f in bm.faces if f not in before], uvs)


def parch(a, k=1.35, n=7):
    """Two-centred pointed arch of half-span a (radius k*a): points (x, dz) from springing to springing, apex at x = 0."""
    r = k * a
    cx = r - a
    left = [(cx + r * math.cos(th), r * math.sin(th)) for th in np.linspace(math.pi, math.acos(-cx / r), n)]
    return left + [(-x, z) for x, z in reversed(left[:-1])]


def arch_rise(a, k=1.35):
    return max(z for _, z in parch(a, k))


def wall(bm, x0, x1, y, d, z0, H, holes=(), uvs=8.0, k=1.35):
    """Wall along X (thickness d centred on y) from z0 to z0 + H with openings holes = [(xa, xb, za, zb, arched)]. An arched opening's head is a
    pointed arch whose apex sits 0.15 under zb; the masonry round it is real, so every opening has a reveal as deep as the wall."""
    xs = sorted({x0, x1, *[h[0] for h in holes], *[h[1] for h in holes]})
    zs = sorted({z0, z0 + H, *[h[2] for h in holes], *[h[3] for h in holes]})
    for zi in range(len(zs) - 1):
        za, zb = zs[zi], zs[zi + 1]
        run = None
        for xi in range(len(xs) - 1):
            xa, xb = xs[xi], xs[xi + 1]
            cx, cz = (xa + xb) / 2, (za + zb) / 2
            hole = any(h[0] < cx < h[1] and h[2] < cz < h[3] for h in holes)
            if not hole:
                run = (run[0], xb) if run else (xa, xb)
            if (hole or xi == len(xs) - 2) and run:
                bx(bm, (run[0] + run[1]) / 2, y, za, run[1] - run[0], d, zb - za, bev=0.0, uvs=uvs)
                run = None
    for xa, xb, za, zb, arched in holes:
        if arched:
            a, c = (xb - xa) / 2, (xa + xb) / 2
            zsp = zb - arch_rise(a, k) - 0.15
            prism(bm, [(c + x, zsp + z) for x, z in parch(a, k)] + [(xb, zb), (xa, zb)], y - d / 2, y + d / 2, uvs)


def side_wall(bm, xw, y0, y1, d, z0, H, holes=(), uvs=8.0):
    """wall() along Y at x = xw: holes are given in Y (xa/xb read as y)."""
    b = snap(bm)
    wall(bm, y0, y1, 0.0, d, z0, H, holes, uvs)
    moved(bm, b, rz=math.pi / 2, d=(xw, 0, 0))


def springing(za, zb, a, k=1.35):
    return zb - arch_rise(a, k) - 0.15


def arch_band(bm, cx, y0, y1, zs, a, w, k=1.35, n=9, uvs=4.0):
    """Moulded band following a pointed arch (springing zs, inner half-span a, w wide) between y0 and y1."""
    inner = [(cx + x, zs + z) for x, z in parch(a, k, n)]
    outer = [(cx + x, zs + z) for x, z in parch(a + w, k * a / (a + w) + (1 - a / (a + w)) * 1.0, n)]
    prism(bm, inner + outer[::-1], y0, y1, uvs)


def tympanum(bm, cx, y0, y1, zs, a, k=1.35, uvs=4.0):
    prism(bm, [(cx + x, zs + z) for x, z in parch(a, k)], y0, y1, uvs)


def merlons(bm, x0, x1, y, z, d=0.9, w=1.0, h=0.9, gap=0.75):
    """Stepped merlons (a block, a narrower block, a small pyramid) along X from x0 to x1."""
    n = max(1, int((x1 - x0 + gap) / (w + gap)))
    s0 = (x0 + x1) / 2 - (n * w + (n - 1) * gap) / 2
    for i in range(n):
        x = s0 + w / 2 + i * (w + gap)
        bx(bm, x, y, z, w, d, h, bev=0.1)
        bx(bm, x, y, z + h, w * 0.6, d * 0.8, h * 0.45, bev=0.07)
        b = snap(bm)
        cyl(bm, 0, 0, 0, w * 0.32, 0.03, h * 0.5, seg=4, uvs=4.0)
        moved(bm, b, rz=math.pi / 4, d=(x, y, z + h * 1.45))


def merlon_ring(bm, W, D, z, d=0.9, w=1.0, h=0.9, gap=0.75):
    merlons(bm, -W / 2, W / 2, -D / 2, z, d, w, h, gap)
    merlons(bm, -W / 2, W / 2, D / 2, z, d, w, h, gap)
    for sx in (-1, 1):
        b = snap(bm)
        merlons(bm, -D / 2 + 1.2, D / 2 - 1.2, 0, z, d, w, h, gap)
        moved(bm, b, rz=math.pi / 2, d=(sx * W / 2, 0, 0))


def coping(bm, W, D, z, d=1.2, h=0.35):
    for sy in (-1, 1):
        bx(bm, 0, sy * D / 2, z, W + d, d, h, bev=0.14)
    for sx in (-1, 1):
        bx(bm, sx * W / 2, 0, z, d, D - d, h, bev=0.14)


def post(bm, x, y, z0, h, r=0.25):
    cyl(bm, x, y, z0, r, r * 0.88, h, seg=7, uvs=4.0)


def viga(bm, x, y, z, L=1.2, r=0.22, dirn=-1):
    tube(bm, [Vector((x, y, z)), Vector((x, y + dirn * L, z))], [r, r * 0.92], sides=6, uvs=2.0)


def lattice(bm, cx, y, z0, w, h, nx=5, ny=7, bar=0.13, d=0.22):
    """Turned-wood screen (mashrabiya) in its frame, along X at y."""
    for zz in (z0, z0 + h - 0.3):
        bx(bm, cx, y, zz, w + 0.5, d + 0.18, 0.3, mode="timber", bev=0.05, uvs=4.0)
    for sx in (-1, 1):
        bx(bm, cx + sx * w / 2, y, z0, 0.26, d + 0.12, h, mode="timber", bev=0.04, uvs=4.0)
    for i in range(1, nx):
        bx(bm, cx - w / 2 + i * w / nx, y, z0 + 0.3, bar, d, h - 0.6, mode="timber", bev=0.0, uvs=4.0)
    for j in range(1, ny):
        bx(bm, cx, y, z0 + 0.3 + j * (h - 0.6) / ny - bar / 2, w, d, bar, mode="timber", bev=0.0, uvs=4.0)


def door(t, b, cx, y, z0, w, h, ajar=0.0, studs=True):
    """Planked double door at the wall face y: two leaves w/2 wide, battens on the face, square brass nails; ajar opens each leaf inward."""
    for s in (-1, 1):
        bt, bb = snap(t), snap(b)
        lw = w / 2
        for k in range(4):
            bx(t, cx + s * (lw - (k + 0.5) * lw / 4), y, z0, lw / 4 - 0.05, 0.3, h, mode="timber", bev=0.03, uvs=4.0)
        for zz in (h * 0.18, h * 0.72):
            bx(t, cx + s * lw / 2, y - 0.2, z0 + zz, lw - 0.3, 0.12, 0.42, mode="timber", bev=0.03, uvs=4.0)
        if studs:
            for i in range(3):
                for zz in (h * 0.18, h * 0.72):
                    bx(b, cx + s * (0.4 + i * (lw - 0.8) / 2), y - 0.3, z0 + zz + 0.11, 0.2, 0.1, 0.2, bev=0.04, uvs=1.0)
            cyl(b, cx + s * 0.35, y - 0.2, z0 + h * 0.48, 0.18, 0.18, 0.1, seg=8, uvs=1.0)
        if ajar:
            M = Matrix.Rotation(s * ajar, 3, "Z")
            hinge = (cx + s * w / 2, y, 0)
            moved(t, bt, M=M, cent=hinge)
            moved(b, bb, M=M, cent=hinge)


def lantern(b, g, x, y, ztop, drop=1.0, s=1.0):
    """Pierced-brass lantern hung on a chain from ztop: cap, six ribs round a glowing bulb, a drop finial."""
    tube(b, [Vector((x, y, ztop)), Vector((x, y, ztop - drop))], [0.04 * s, 0.04 * s], sides=4, uvs=1.0)
    z = ztop - drop
    cyl(b, x, y, z - 0.35 * s, 0.5 * s, 0.08 * s, 0.35 * s, seg=8, uvs=1.0)
    body = [(0.02, 0), (0.3, 0.12), (0.42, 0.45), (0.34, 0.8), (0.02, 0.95)]
    zb = z - 0.35 * s - 0.95 * s
    lathe(g, [(r * s * 0.9, hh * s) for r, hh in body], x, y, zb, seg=8, turns=1, uvs=1.0)
    for k in range(6):
        a = k * TAU / 6
        tube(b, [Vector((x + math.cos(a) * r * s, y + math.sin(a) * r * s, zb + hh * s)) for r, hh in body[1:-1]], [0.035 * s] * 3, sides=3, uvs=1.0)
    cyl(b, x, y, zb - 0.35 * s, 0.03 * s, 0.22 * s, 0.35 * s, seg=6, uvs=1.0)


def sheet(bm, f, nu, nv, region, off=Vector((0, 0, -0.08))):
    """Closed cloth slab: f(s, t) -> Vector over s, t in 0..1, a second skin `off` away and a rim joining them; UVs span region."""
    uvl = _uvl(bm)
    u0, v0, us, vs = region
    L = [[[bm.verts.new(f(i / nu, j / nv) + off * side) for i in range(nu + 1)] for j in range(nv + 1)] for side in (0, 1)]

    def uv(i, j):
        return (u0 + us * (0.02 + 0.96 * i / nu), v0 + vs * (0.02 + 0.96 * j / nv))

    def face(vs_, uvs_):
        fc = bm.faces.new(vs_)
        for l, u in zip(fc.loops, uvs_):
            l[uvl].uv = u

    for side in (0, 1):
        for j in range(nv):
            for i in range(nu):
                q = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
                q = q[::-1] if side else q
                face([L[side][bb][a] for a, bb in q], [uv(a, bb) for a, bb in q])
    border = [(i, 0) for i in range(nu)] + [(nu, j) for j in range(nv)] + [(i, nv) for i in range(nu, 0, -1)] + [(0, j) for j in range(nv, 0, -1)]
    for k in range(len(border)):
        a, bb = border[k], border[(k + 1) % len(border)]
        face([L[0][a[1]][a[0]], L[0][bb[1]][bb[0]], L[1][bb[1]][bb[0]], L[1][a[1]][a[0]]], [uv(*a), uv(*bb), uv(*bb), uv(*a)])


def awning(bm, x0, x1, yf, yb, zf, zb, q, sag=0.25, val=0.8, nu=12, nv=6, scal=6):
    """Dyed awning from the back rail (yb, zb) down to the front (yf, zf), sagging between rails, with a scalloped valance off the front edge."""
    reg = DQ(q)

    def f(s, t):
        return Vector((x0 + (x1 - x0) * s, yf + (yb - yf) * t, zf + (zb - zf) * t - sag * 4 * s * (1 - s) * (0.4 + 0.6 * (1 - abs(2 * t - 1)))))

    sheet(bm, f, nu, nv, reg)
    if val:
        def g_(s, t):
            return Vector((x0 + (x1 - x0) * s, yf - 0.02, zf - sag * 1.6 * s * (1 - s) - t * val * (0.62 + 0.38 * (1 - abs(math.sin(s * scal * math.pi))))))
        sheet(bm, g_, nu * 3, 1, reg, off=Vector((0, 0.06, 0)))


def hang(bm, x0, w, y, ztop, h, region, ph=0.0, fold=0.12, nu=10, nv=8, axis="x"):
    """Cloth or rug hung from a rail at ztop: folds deepen toward the hem."""
    def f(s, t):
        dy = fold * math.sin(s * TAU * 2.2 + ph) * (0.3 + 0.7 * t)
        a = x0 + s * w
        return Vector((a, y + dy, ztop - t * h)) if axis == "x" else Vector((y + dy, a, ztop - t * h))
    sheet(bm, f, nu, nv, region, off=Vector((0, 0.05, 0)) if axis == "x" else Vector((0.05, 0, 0)))


def lump(bm, c, R, seed=0, sub=2, amp=0.12, base=0.35, uvs=4.0):
    """Noisy squashed sphere (sack, mound, cushion) resting on c with half-sizes R; its underside is cut flat `base` of the way up."""
    before = set(bm.faces)
    vs = bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)["verts"]
    off = Vector((seed * 1.37, seed * 0.71, seed * 2.13))
    for v in vs:
        p = v.co.copy()
        k = 1 + amp * fbm(p * 1.4 + off, 2)
        v.co = Vector(c) + Vector((p.x * R[0] * k, p.y * R[1] * k, (max(p.z, -base) + base) * R[2] * k))
    uv_box(bm, [f for f in bm.faces if f not in before], uvs)


def mound(bm, x, y, z, r, h, gi, seed=0):
    """A heap of loose goods (goods cell gi)."""
    n0 = len(bm.faces)
    lump(bm, (x, y, z), (r, r, h), seed, sub=2, amp=0.08, base=0.0)
    uv_fn(bm, n0, lambda co: ((co.x - x) / (2 * r) + 0.5, (co.y - y) / (2 * r) + 0.5), GQ(gi))


JARS = {
    "amphora": [(0.02, 0), (0.18, 0), (0.42, 0.35), (0.62, 1.1), (0.58, 1.8), (0.32, 2.25), (0.2, 2.45), (0.27, 2.6), (0.02, 2.6)],
    "water": [(0.02, 0), (0.32, 0), (0.7, 0.45), (0.78, 0.9), (0.55, 1.35), (0.28, 1.55), (0.36, 1.7), (0.02, 1.7)],
    "pithos": [(0.02, 0), (0.45, 0), (0.95, 0.8), (1.05, 1.8), (0.85, 2.7), (0.6, 3.0), (0.7, 3.15), (0.02, 3.15)],
    "bowl": [(0.02, 0), (0.25, 0), (0.62, 0.3), (0.7, 0.42), (0.6, 0.4), (0.02, 0.14)],
    "pot": [(0.02, 0), (0.35, 0), (0.55, 0.3), (0.55, 0.7), (0.42, 0.85), (0.48, 0.95), (0.02, 0.95)],
    "pitcher": [(0.02, 0), (0.28, 0), (0.42, 0.35), (0.3, 0.9), (0.22, 1.1), (0.32, 1.3), (0.02, 1.3)],
}


def jar(bm, kind, x, y, z, s=1.0, seg=12, tilt=None):
    """A thrown pot of `kind` standing at (x, y, z), s times life size; tilt = (axis Vector, angle) leans it about its foot."""
    prof = [(r * s, h * s) for r, h in JARS[kind]]
    b = snap(bm)
    lathe(bm, prof, 0, 0, 0, seg=seg, turns=max(1, round(TAU * max(r for r, _ in prof) / 2.0)), uvs=2.0)
    moved(bm, b, M=Matrix.Rotation(tilt[1], 3, tilt[0]) if tilt else Matrix.Identity(3), d=(x, y, z))


def sack(cv, gd, x, y, s=1.0, gi=None, seed=0):
    """Open grain sack, its mouth rolled down round a heap of goods (gi) or tied shut (gi None)."""
    lump(cv, (x, y, 0), (0.72 * s, 0.66 * s, 0.82 * s), seed, sub=2, amp=0.14, base=0.25)
    ztop = 0.82 * s * 1.25 * 1.02
    pts = [Vector((x + math.cos(a) * 0.55 * s, y + math.sin(a) * 0.5 * s, ztop - 0.12 * s)) for a in np.linspace(0, TAU, 13)]
    tube(cv, pts, [0.13 * s] * len(pts), sides=5, uvs=1.0)
    if gi is not None:
        mound(gd, x, y, ztop - 0.25 * s, 0.5 * s, 0.32 * s, gi, seed)
    else:
        cyl(cv, x, y, ztop - 0.1 * s, 0.32 * s, 0.12 * s, 0.5 * s, seg=7, uvs=1.0)


def finish(name, parts):
    """parts: [(sub, bmesh, material, smooth[, recalc])]; centres the footprint on the origin then registers non-empty sub-meshes."""
    vs = [v.co for p in parts for v in p[1].verts]
    cx, cy = (min(v.x for v in vs) + max(v.x for v in vs)) / 2, (min(v.y for v in vs) + max(v.y for v in vs)) / 2
    for p in parts:
        bmesh.ops.translate(p[1], verts=p[1].verts[:], vec=Vector((-cx, -cy, 0)))
    for p in parts:
        lay = p[1].verts.layers.int.get("gen")
        if lay is not None:
            p[1].verts.layers.int.remove(lay)
        if not p[1].verts:
            p[1].free()
            continue
        obj(name, p[0], p[1], MATS[p[2]], smooth=p[3], recalc=p[4] if len(p) > 4 else True)


def footing(st, W, D, rr, h=1.4):
    """Dressed-stone footing course under the wall lines (centrelines at +-W/2, +-D/2), sunk 0.8 below grade."""
    for sy in (-1, 1):
        x = -W / 2 - 0.75
        while x < W / 2 + 0.75 - 0.3:
            w = min(rr.uniform(1.8, 3.0), W / 2 + 0.75 - x)
            blk(st, x + w / 2, sy * D / 2, -0.8, w - 0.06, 1.5, h, bev=0.12, disp=0.05)
            x += w
    for sx in (-1, 1):
        y = -D / 2 + 0.75
        while y < D / 2 - 0.75 - 0.3:
            w = min(rr.uniform(1.8, 3.0), D / 2 - 0.75 - y)
            blk(st, sx * W / 2, y + w / 2, -0.8, 1.5, w - 0.06, h, bev=0.12, disp=0.05)
            y += w


def B(n):
    return [bmesh.new() for _ in range(n)]


# ------------------------------------------------------------------------------------------ houses
def house_a():
    """Two-storey merchant house: arched door in a stone ring, barred ground windows, a timber oriel over the door, vigas, a stepped-merlon
    parapet, an outside stair up the right flank to the upper door, and a roof terrace with an indigo shade, water jars and a blanket airing."""
    rr = random.Random(701)
    p, st, t, cl, c, b, g = B(7)
    W, D, d = 18.0, 14.0, 1.0
    Z2, ZR, ZT = 9.0, 16.4, 18.0
    yf = -D / 2 - d / 2
    footing(st, W, D, rr)
    ad = 2.0
    zs_d = springing(0.6, 7.2, ad)
    wall(p, -W / 2 - d / 2, W / 2 + d / 2, -D / 2, d, 0.6, ZT - 0.6,
         [(-ad, ad, 0.6, 7.2, True), (-7.0, -5.4, 3.0, 5.2, False), (5.4, 7.0, 3.0, 5.2, False),
          (-7.3, -4.5, 10.4, 14.8, True), (4.5, 7.3, 10.4, 14.8, True), (-2.4, 2.4, 10.0, 14.8, False)])
    wall(p, -W / 2 - d / 2, W / 2 + d / 2, D / 2, d, 0.6, ZT - 0.6, [(-5.0, -3.4, 3.0, 5.2, False), (3.2, 5.2, 10.8, 14.2, True)])
    side_wall(p, -W / 2, -D / 2 + d / 2, D / 2 - d / 2, d, 0.6, ZT - 0.6, [(-2.0, -0.4, 3.0, 5.2, False), (1.4, 3.4, 10.8, 14.0, True)])
    side_wall(p, W / 2, -D / 2 + d / 2, D / 2 - d / 2, d, 0.6, ZT - 0.6, [(-4.0, -2.4, 3.0, 5.2, False), (3.4, 5.6, Z2, Z2 + 5.4, True)])
    bx(p, 0, 0, Z2 - 0.5, W, D, 0.5, bev=0.0)
    bx(p, 0, 0, ZR - 0.6, W, D, 0.6, bev=0.0)
    for z, hh in ((Z2 - 0.55, 0.5), (ZR - 0.45, 0.55)):  # string course and roof cornice
        coping(p, W, D, z, d=d + 0.5, h=hh)
    coping(p, W, D, ZT, d=d + 0.25, h=0.32)
    merlons(p, -W / 2, W / 2, -D / 2, ZT + 0.32, d=0.8, w=0.95, h=0.85, gap=0.8)
    # door: stone jambs, arch ring and step; planked leaves to the springing; a timber tympanum; brass nails
    arch_band(st, 0, yf - 0.3, yf + 0.05, zs_d, ad, 0.55)
    for sx in (-1, 1):
        bx(st, sx * (ad + 0.28), yf - 0.15, 0.6, 0.56, 0.4, zs_d - 0.6, bev=0.08)
    blk(st, 0, yf - 0.8, -0.3, 5.6, 1.7, 0.9, bev=0.15, disp=0.04)
    door(t, b, 0, -D / 2 + 0.1, 0.6, 2 * ad, zs_d - 0.6, ajar=0.35)
    tympanum(t, 0, -D / 2 + 0.0, -D / 2 + 0.3, zs_d, ad)
    for cx in (-6.2, 6.2):  # barred ground windows with a dark shutter behind
        lattice(t, cx, -D / 2 - 0.15, 3.0, 1.6, 2.2, nx=3, ny=4)
        bx(t, cx, -D / 2 + 0.45, 3.0, 1.6, 0.1, 2.2, mode="timber", bev=0.0)
        bx(st, cx, yf - 0.2, 2.75, 2.2, 0.6, 0.25, bev=0.06)
    for cx in (-5.9, 5.9):  # upper arched windows: shutters closed in the reveal, stone sill
        a = 1.4
        zs = springing(10.4, 14.8, a)
        bx(t, cx, -D / 2 + 0.3, 10.4, 2.8, 0.15, zs - 10.4, mode="timber", bev=0.02)
        tympanum(t, cx, -D / 2 + 0.22, -D / 2 + 0.38, zs, a)
        bx(st, cx, yf - 0.2, 10.15, 3.4, 0.7, 0.28, bev=0.06)
        arch_band(st, cx, yf - 0.18, yf + 0.04, zs, a, 0.35)
    # oriel: corbels, floor, lattice front and cheeks, a curtain behind, a cap
    for x in (-2.2, 0.0, 2.2):
        bx(t, x, yf - 0.85, 8.8, 0.45, 1.7, 0.9, mode="timber", bev=0.05)
    bx(t, 0, yf - 0.95, 9.65, 5.6, 1.95, 0.35, mode="timber", bev=0.05)
    lattice(t, 0, yf - 1.8, 10.0, 4.9, 4.6, nx=9, ny=11)
    for sx in (-1, 1):
        bb = snap(t)
        lattice(t, 0, 0, 10.0, 1.5, 4.6, nx=3, ny=11)
        moved(t, bb, rz=math.pi / 2, d=(sx * 2.7, yf - 1.0, 0))
    bx(t, 0, yf - 0.95, 14.6, 6.0, 2.3, 0.3, mode="timber", bev=0.05)
    bx(t, 0, yf - 0.9, 14.9, 5.2, 1.8, 0.45, mode="timber", bev=0.08)
    n0 = len(c.faces)
    hang(c, -2.3, 4.6, yf - 0.55, 14.5, 4.3, DQ(1), ph=0.6, fold=0.18)
    for zv in (Z2 - 1.0, ZR - 1.05):  # vigas through the front and back walls
        for x in np.arange(-W / 2 + 1.0, W / 2 - 0.8, 1.7):
            if abs(x) < 3.0 and zv > ZR - 2:
                continue
            viga(t, x, yf + 0.2, zv, L=1.1 + rr.uniform(0, 0.35))
            viga(t, x, D / 2 + d / 2 - 0.2, zv, L=1.0 + rr.uniform(0, 0.3), dirn=1)
    for y in (-3.5, 3.5):  # roof spouts
        for sx in (-1, 1):
            bx(t, sx * (W / 2 + d / 2 + 0.7), y, ZR + 0.15, 1.8, 0.55, 0.32, mode="timber", bev=0.04)
    # outside stair up the right flank to the upper door
    xs_ = W / 2 + d / 2 + 1.15
    n_st = 15
    for i in range(n_st):
        y = -D / 2 + 0.6 + i * 0.74
        bx(p, xs_, y + 0.37, 0, 2.3, 0.74, 0.6 * (i + 1), bev=0.05)
    bx(p, xs_, D / 2 - 1.45, 0, 2.3, 2.9, Z2, bev=0.05)
    bb = snap(p)
    prism(p, [(-D / 2 + 0.6, 0.0), (-D / 2 + 0.6, 1.5), (D / 2 - 2.9, Z2 + 1.1), (D / 2, Z2 + 1.1), (D / 2, 0.0)], -0.22, 0.22)
    moved(p, bb, rz=math.pi / 2, d=(xs_ + 1.38, 0, 0))
    # upper door leaves sit in the right wall's arched opening (y 3.4..5.6 at x = W/2)
    bt = snap(t)
    for k in range(3):
        bx(t, 0, 3.75 + k * 0.73, Z2, 0.3, 0.68, springing(Z2, Z2 + 5.4, 1.1) - Z2, mode="timber", bev=0.03)
    moved(t, bt, d=(W / 2 + 0.1, 0, 0))
    # roof terrace: shade on poles, jars, a stair-head hut, a blanket over the parapet
    for x in (-7.2, -1.8):
        for y in (-4.2, 3.6):
            post(t, x, y, ZR, 3.4, 0.18)
    awning(c, -7.6, -1.4, -4.6, 4.0, ZR + 3.0, ZR + 3.6, 1, sag=0.35, val=0.5)
    for k, (x, y) in enumerate(((-6.4, 0.5), (-5.2, 1.6), (-6.6, 2.4))):
        jar(cl, "water", x, y, ZR, s=0.9 + 0.1 * k)
    bx(p, 5.0, 3.5, ZR, 4.2, 4.2, 3.4, bev=0.18)
    coping(p, 3.4, 3.4, ZR + 3.4, d=0.9, h=0.3)
    bx(t, 5.0, 1.38, ZR, 1.6, 0.1, 2.6, mode="timber", bev=0.02)
    jar(cl, "pithos", -3.3, yf - 1.1, 0.0, s=0.75)
    jar(cl, "pithos", 3.3, yf - 1.1, 0.0, s=0.7)
    bx(t, 3.2, yf - 0.6, 6.2, 0.3, 1.4, 0.3, mode="timber", bev=0.04)  # lantern bracket
    lantern(b, g, 3.2, yf - 1.2, 6.2, drop=0.4, s=0.9)
    finish("Bazaar_House_A", [("Plaster", p, PL, False), ("Stone", st, S, False), ("Timber", t, T, False), ("Clay", cl, CL, True),
                              ("Cloth", c, DY, False), ("Brass", b, BR, False), ("Glow", g, G, True)])


def dome(bm, cx, cy, z0, R, k=1.25, n=10, seg=28, uvs=8.0):
    """Pointed dome of radius R springing at z0."""
    half = [(x, z) for x, z in parch(R, k, n) if x >= -1e-6]
    prof = [(0.02, 0.0)] + [(max(x, 0.02), z) for x, z in reversed(half)]
    lathe(bm, prof, cx, cy, z0, seg=seg, turns=max(1, round(TAU * R / uvs)), uvs=uvs)
    return z0 + arch_rise(R, k)


def finial(b, x, y, z, s=1.0):
    lathe(b, [(0.02, 0), (0.32 * s, 0.1 * s), (0.45 * s, 0.45 * s), (0.2 * s, 0.85 * s), (0.28 * s, 1.1 * s), (0.12 * s, 1.5 * s), (0.04 * s, 2.4 * s), (0.02, 2.4 * s)],
          x, y, z, seg=10, turns=1, uvs=1.0)


def house_b():
    """Domed courtyard house: a raised portal (pishtaq) framed in tile round a deep arched porch with the door at its back, a tiled dome on a
    drum, a wind-catcher with slotted vents, and a flat-roofed side wing."""
    rr = random.Random(702)
    p, st, tl, t, b, g = B(6)
    W, D, d = 15.0, 13.0, 1.0
    ZR, ZT = 8.9, 10.2
    yf = -D / 2 - d / 2
    footing(st, W, D, rr)
    for x0, x1 in ((-W / 2 - d / 2, -4.6), (4.6, W / 2 + d / 2)):
        wall(p, x0, x1, -D / 2, d, 0.6, ZT - 0.6, [((x0 + x1) / 2 - 0.8, (x0 + x1) / 2 + 0.8, 3.2, 5.8, True)])
    a = 3.0
    zs = springing(0.6, 10.0, a)
    # the portal block: 3.8 deep with the porch arch through it, rising above the parapet
    wall(p, -4.6, 4.6, -D / 2 + 1.3, 3.8, 0.6, 12.6 - 0.6, [(-a, a, 0.6, 10.0, True)])
    ypf = -D / 2 + 1.3 - 1.9
    wall(p, -a, a, -D / 2 + 3.2 + 0.4, 0.8, 0.6, 9.6, [(-1.5, 1.5, 0.6, 6.2, True)])
    door(t, b, 0, -D / 2 + 3.2, 0.6, 3.0, springing(0.6, 6.2, 1.5) - 0.6, ajar=0.0)
    tympanum(t, 0, -D / 2 + 3.3, -D / 2 + 3.6, springing(0.6, 6.2, 1.5), 1.5)
    wall(p, -W / 2 - d / 2, W / 2 + d / 2, D / 2, d, 0.6, ZT - 0.6, [(-2.0, 2.0, 3.4, 6.6, True)])
    side_wall(p, -W / 2, -D / 2 + d / 2, D / 2 - d / 2, d, 0.6, ZT - 0.6, [(-1.0, 1.0, 3.4, 6.6, True)])
    side_wall(p, W / 2, -D / 2 + d / 2, D / 2 - d / 2, d, 0.6, ZT - 0.6, [])
    bx(p, 0, 0, ZR - 0.6, W, D, 0.6, bev=0.0)
    coping(p, W, D, ZR - 0.5, d=d + 0.5, h=0.5)
    coping(p, W, D, ZT, d=d + 0.25, h=0.3)
    # tile on the portal face: the frame (alfiz), the spandrels inside it, an inscription band, the arch ring; stepped merlons on top
    fa = a + 0.55
    for zz, hh in ((10.55, 0.55), (11.5, 0.75)):
        bx(tl, 0, ypf - 0.06, zz, 2 * fa + 1.1, 0.18, hh, bev=0.03, uvs=4.0)
    for sx in (-1, 1):
        bx(tl, sx * (fa + 0.28), ypf - 0.06, 0.6, 0.55, 0.18, 9.95, bev=0.03, uvs=4.0)
    prism(tl, [(x, zs + z) for x, z in parch(a + 0.42)] + [(fa, 10.55), (-fa, 10.55)], ypf - 0.1, ypf + 0.02, 4.0)
    arch_band(st, 0, ypf - 0.2, ypf + 0.05, zs, a, 0.42)
    coping(p, 9.2, 3.8, 12.6, d=0.6, h=0.3)
    b_ = snap(p)
    merlons(p, -4.4, 4.4, 0, 12.9, d=0.7, w=0.85, h=0.75, gap=0.6)
    moved(p, b_, d=(0, ypf + 0.35, 0))
    # porch: benches either side, a lantern under the arch
    for sx in (-1, 1):
        blk(st, sx * (a - 0.55), -D / 2 + 1.3, 0.6, 0.9, 2.6, 1.3, bev=0.1, disp=0.03)
    lantern(b, g, 0, -D / 2 + 1.2, zs + arch_rise(a) - 0.3, drop=1.4, s=1.1)
    # dome on a tiled drum; brass finial
    cy = 1.2
    cyl(p, 0, cy, ZR, 4.8, 4.8, 1.8, seg=28, uvs=8.0)
    cyl(tl, 0, cy, ZR + 1.0, 4.86, 4.86, 0.6, seg=28, uvs=4.0)
    cyl(p, 0, cy, ZR + 1.8, 5.0, 4.6, 0.35, seg=28, uvs=8.0)
    top = dome(tl, 0, cy, ZR + 2.1, 4.5, k=1.22, seg=28, uvs=4.0)
    finial(b, 0, cy, top - 0.1, s=0.9)
    # wind-catcher over the back-right corner: slotted on four sides, crossed baffles inside, a slab cap with merlons
    wx, wy, ww = W / 2 - 2.2, D / 2 - 2.2, 4.2
    for sy in (-1, 1):
        wall(p, wx - ww / 2, wx + ww / 2, wy + sy * (ww / 2 - 0.3), 0.6, ZR, 11.0, [(wx - 1.5, wx - 0.4, ZR + 6.6, ZR + 10.0, True), (wx + 0.4, wx + 1.5, ZR + 6.6, ZR + 10.0, True)])
    for sx in (-1, 1):
        side_wall(p, wx + sx * (ww / 2 - 0.3), wy - ww / 2 + 0.6, wy + ww / 2 - 0.6, 0.6, ZR, 11.0, [(wy - 0.5, wy + 0.5, ZR + 6.6, ZR + 10.0, True)])
    bx(t, wx, wy, ZR + 5.0, ww - 1.2, 0.18, 5.6, mode="timber", bev=0.0)
    bx(t, wx, wy, ZR + 5.0, 0.18, ww - 1.2, 5.6, mode="timber", bev=0.0)
    bx(p, wx, wy, ZR + 11.0, ww + 0.8, ww + 0.8, 0.45, bev=0.15)
    bb = snap(p)
    merlon_ring(p, ww, ww, 0, d=0.5, w=0.7, h=0.6, gap=0.45)
    moved(p, bb, d=(wx, wy, ZR + 11.45))
    # side wing on the left: lower, flat-roofed, small arched windows, a back gate
    sw, sd, sh = 6.5, 9.0, 6.4
    sxw = -W / 2 - d / 2 - sw / 2
    wall(p, sxw - sw / 2, sxw + sw / 2 + 0.2, -sd / 2 + 1.5, 0.9, 0.6, sh, [(sxw - 1.0, sxw + 0.6, 2.4, 4.8, True)])
    wall(p, sxw - sw / 2, sxw + sw / 2 + 0.2, sd / 2 + 1.5, 0.9, 0.6, sh, [])
    side_wall(p, sxw - sw / 2, -sd / 2 + 1.95, sd / 2 + 1.05, 0.9, 0.6, sh, [(-0.4, 1.8, 0.6, 4.6, True)])
    bx(p, sxw, 1.5, sh, sw + 0.2, sd, 0.5, bev=0.0)
    coping(p, sw, sd, sh + 0.5, d=1.1, h=0.35)
    bx(t, sxw - 0.2, -sd / 2 + 1.75, 2.4, 1.6, 0.12, 1.4, mode="timber", bev=0.0)
    bx(t, sxw - sw / 2 + 0.1, 2.2, 0.6, 0.12, 2.2, 3.0, mode="timber", bev=0.0)
    finish("Bazaar_House_B", [("Plaster", p, PL, False), ("Stone", st, S, False), ("Tile", tl, TL, True), ("Timber", t, T, False),
                              ("Brass", b, BR, False), ("Glow", g, G, True)])


def tower_house():
    """Three-storey tower house: an arched shop front with a half-drawn curtain and jars inside, a timber balcony with a lattice rail under a
    teal shade, small arched windows above, vigas, stepped merlons and a little tiled cupola on the roof."""
    rr = random.Random(703)
    p, st, t, c, cl, tl = B(6)
    W, D, d = 10.0, 10.0, 1.0
    Z2, Z3, ZR, ZT = 8.0, 15.5, 22.6, 24.0
    yf = -D / 2 - d / 2
    footing(st, W, D, rr)
    wall(p, -W / 2 - d / 2, W / 2 + d / 2, -D / 2, d, 0.6, ZT - 0.6,
         [(-3.0, 3.0, 0.6, 7.2, True), (-1.4, 1.4, Z2 + 0.4, Z2 + 6.2, True), (-3.4, -1.9, 17.4, 20.6, True), (1.9, 3.4, 17.4, 20.6, True)])
    wall(p, -W / 2 - d / 2, W / 2 + d / 2, D / 2, d, 0.6, ZT - 0.6, [(-0.7, 0.7, 11.0, 13.6, True), (-0.7, 0.7, 18.0, 20.6, True)])
    for sx in (-1, 1):
        side_wall(p, sx * W / 2, -D / 2 + d / 2, D / 2 - d / 2, d, 0.6, ZT - 0.6, [(-0.5, 0.5, 4.0, 6.4, True), (-0.5, 0.5, 11.2, 13.6, True), (-0.6, 0.6, 18.0, 20.6, True)])
    for z in (Z2 - 0.5, Z3 - 0.5, ZR - 0.6):
        bx(p, 0, 0, z, W, D, 0.5, bev=0.0)
    for z in (Z2 - 0.55, Z3 - 0.55, ZR - 0.45):
        coping(p, W, D, z, d=d + 0.45, h=0.45)
    coping(p, W, D, ZT, d=d + 0.25, h=0.3)
    merlon_ring(p, W, D, ZT + 0.3, d=0.75, w=0.9, h=0.8, gap=0.7)
    # shop front: stone ring, the curtain half drawn on a rod, jars and a counter inside, sacks at the step
    a = 3.0
    zs = springing(0.6, 7.2, a)
    arch_band(st, 0, yf - 0.3, yf + 0.05, zs, a, 0.5)
    bx(t, 0, -D / 2 + 0.2, zs - 0.15, 6.2, 0.16, 0.16, mode="timber", bev=0.0)
    hang(c, -2.9, 2.6, -D / 2 + 0.35, zs - 0.1, zs - 0.7, DQ(0), ph=0.4, fold=0.22, nu=8, nv=7)
    bx(t, 0, -D / 2 + 2.6, 0.6, 5.4, 1.4, 2.4, mode="timber", bev=0.05)
    for k, x in enumerate((-2.0, -0.8, 0.5, 1.8)):
        jar(cl, ("water", "pot", "amphora", "pot")[k], x, -D / 2 + 2.6, 3.0, s=(0.7, 1.0, 0.6, 1.1)[k])
    for x in (-2.6, -1.2, 2.4):
        jar(cl, "pithos", x, D / 2 - 2.0, 0.6, s=0.8)
    # balcony: corbels, deck, lattice rails, a teal shade on two posts
    for x in (-2.4, -0.8, 0.8, 2.4):
        bx(t, x, yf - 1.0, Z2 - 0.9, 0.42, 2.0, 0.8, mode="timber", bev=0.05)
    bx(t, 0, yf - 1.15, Z2 - 0.1, 6.4, 2.3, 0.3, mode="timber", bev=0.04)
    lattice(t, 0, yf - 2.2, Z2 + 0.2, 6.0, 1.6, nx=10, ny=2, bar=0.1)
    for sx in (-1, 1):
        bb = snap(t)
        lattice(t, 0, 0, Z2 + 0.2, 2.0, 1.6, nx=3, ny=2, bar=0.1)
        moved(t, bb, rz=math.pi / 2, d=(sx * 3.1, yf - 1.2, 0))
        post(t, sx * 3.0, yf - 2.2, Z2 + 0.2, 4.4, 0.13)
    awning(c, -3.3, 3.3, yf - 2.5, yf + 0.1, Z2 + 4.5, Z2 + 5.6, 3, sag=0.2, val=0.45, nu=10, nv=4)
    door(t, st, 0, -D / 2 + 0.25, Z2 + 0.4, 2.8, springing(Z2 + 0.4, Z2 + 6.2, 1.4) - Z2 - 0.4, ajar=0.5, studs=False)
    jar(cl, "pot", -2.5, yf - 1.6, Z2 + 0.2, s=0.8)
    lump(cl, (-2.5, yf - 1.6, Z2 + 0.95), (0.5, 0.5, 0.45), 3, sub=1, amp=0.2)  # the pot's earth
    for cx in (-2.65, 2.65):  # top windows: shutters in the reveal, stone sills
        zz = springing(17.4, 20.6, 0.75)
        bx(t, cx, -D / 2 + 0.3, 17.4, 1.5, 0.14, zz - 17.4, mode="timber", bev=0.02)
        bx(st, cx, yf - 0.18, 17.15, 2.0, 0.6, 0.26, bev=0.06)
    for zv in (Z2 - 1.0, Z3 - 1.0):
        for x in np.arange(-W / 2 + 0.9, W / 2 - 0.6, 1.6):
            if zv < Z3 - 2 and abs(x) < 3.4:
                continue
            viga(t, x, yf + 0.2, zv, L=1.0 + rr.uniform(0, 0.3))
    # roof cupola
    cyl(p, 1.8, 1.8, ZR, 1.7, 1.7, 1.6, seg=16, uvs=8.0)
    cyl(tl, 1.8, 1.8, ZR + 1.0, 1.75, 1.75, 0.35, seg=16, uvs=4.0)
    dome(tl, 1.8, 1.8, ZR + 1.6, 1.65, k=1.3, seg=16, uvs=4.0)
    finish("Bazaar_Tower_House", [("Plaster", p, PL, False), ("Stone", st, S, False), ("Timber", t, T, False), ("Cloth", c, DY, False),
                                  ("Clay", cl, CL, True), ("Tile", tl, TL, True)])


# ------------------------------------------------------------------------------------------ stalls
def stall_frame(t, W, D, zf=6.0, zb=7.4):
    for sx in (-1, 1):
        for sy in (-1, 1):
            post(t, sx * (W / 2 - 0.3), sy * (D / 2 - 0.3), 0.0, zf if sy < 0 else zb, 0.22)
            cyl(t, sx * (W / 2 - 0.3), sy * (D / 2 - 0.3), -0.3, 0.42, 0.36, 0.55, seg=7, uvs=4.0)
    bx(t, 0, -D / 2 + 0.3, zf - 0.35, W, 0.32, 0.32, mode="timber", bev=0.04)
    bx(t, 0, D / 2 - 0.3, zb - 0.35, W, 0.32, 0.32, mode="timber", bev=0.04)
    for sx in (-1, 1):
        tube(t, [Vector((sx * (W / 2 - 0.3), -D / 2 + 0.3, zf - 0.2)), Vector((sx * (W / 2 - 0.3), D / 2 - 0.3, zb - 0.2))], [0.15, 0.15], sides=5, uvs=2.0)


def stall_spice():
    """Spice merchant: tiers of brass trays heaped with spices, open sacks at the front, jars on the back shelf, a balance scale and strings
    of dried chillies off the front beam, all under a madder-striped awning."""
    rr = random.Random(711)
    t, c, gd, cv, cl, b, r_ = B(7)
    W, D = 10.0, 7.0
    stall_frame(t, W, D)
    awning(c, -W / 2 - 0.6, W / 2 + 0.6, -D / 2 - 1.6, D / 2 - 0.1, 5.5, 7.5, 0, sag=0.3, val=0.85)
    k_i = 0
    for k in range(3):
        y, top = -D / 2 + 1.0 + k * 0.95, 1.0 + k * 0.6
        bx(t, 0, y, 0, W - 1.2, 0.95, top, mode="timber", bev=0.04)
        for i in range(6):
            x = -W / 2 + 1.4 + i * (W - 2.8) / 5
            cyl(b, x, y, top, 0.42, 0.45, 0.1, seg=12, uvs=1.0)
            mound(gd, x, y, top + 0.08, 0.4, 0.3 + rr.uniform(-0.06, 0.12), SPICES[k_i % len(SPICES)], k_i)
            k_i += 1
    for i in range(4):
        sack(cv, gd, -W / 2 + 1.4 + i * 2.4, -D / 2 - 0.9, s=0.9 + rr.uniform(-0.05, 0.1), gi=(7, 14, 2, 11)[i], seed=i + 20)
    bx(t, 0, D / 2 - 0.75, 0, W - 1.2, 1.0, 2.4, mode="timber", bev=0.04)
    bx(t, 0, D / 2 - 0.65, 3.8, W - 1.2, 0.8, 0.18, mode="timber", bev=0.03)
    for i in range(6):
        x = -W / 2 + 1.3 + i * (W - 2.6) / 5
        jar(cl, ("pot", "water", "pitcher")[i % 3], x, D / 2 - 0.75, 2.4, s=0.6 + 0.1 * (i % 2))
        jar(cl, "bowl", x, D / 2 - 0.65, 3.98, s=0.7)
    bx(b, 0, -D / 2 + 0.3, 4.6, 1.9, 0.07, 0.07, bev=0.0)  # balance scale
    tube(r_, [Vector((0, -D / 2 + 0.3, 5.65)), Vector((0, -D / 2 + 0.3, 4.67))], [0.03, 0.03], sides=3, uvs=1.0)
    for sx in (-1, 1):
        tube(r_, [Vector((sx * 0.9, -D / 2 + 0.3, 4.6)), Vector((sx * 0.9, -D / 2 + 0.3, 3.95))], [0.025, 0.025], sides=3, uvs=1.0)
        cyl(b, sx * 0.9, -D / 2 + 0.3, 3.85, 0.3, 0.42, 0.1, seg=10, uvs=1.0)
    for x in (-3.8, -2.6, 2.6, 3.8):  # dried chilli strings
        tube(r_, [Vector((x, -D / 2 + 0.3, 5.65)), Vector((x, -D / 2 + 0.3, 3.3))], [0.03, 0.03], sides=3, uvs=1.0)
        n0 = len(gd.faces)
        for k in range(9):
            lump(gd, (x + rr.uniform(-0.12, 0.12), -D / 2 + 0.3 + rr.uniform(-0.12, 0.12), 3.4 + k * 0.24), (0.12, 0.12, 0.16), k, sub=1, amp=0.1, base=1.0)
        uv_fn(gd, n0, lambda co: (0.5, 0.5), GQ(1 if x < 0 else 3))
    bx(t, 2.8, 1.0, 0, 1.0, 1.0, 1.2, mode="timber", bev=0.06)  # stool
    finish("Bazaar_Stall_Spice", [("Timber", t, T, False), ("Cloth", c, DY, False), ("Goods", gd, GD, True), ("Sacks", cv, C, True),
                                  ("Clay", cl, CL, True), ("Brass", b, BR, False), ("Rope", r_, R, False)])


def RQ(q):
    return DQ(q)


def rolled_rug(rg, p0, p1, r, q):
    n0 = len(rg.faces)
    tube(rg, [p0, p1], [r, r], sides=9, uvs=4.0)
    ax = (p1 - p0)
    L = ax.length
    ax.normalize()
    uv_fn(rg, n0, lambda co: ((co - p0).dot(ax) / L, 0.5 + 0.5 * math.sin((co - p0).cross(ax).length * 3.0)), RQ(q))


def stall_rugs():
    """Rug merchant: rugs hung on the back and side rails, a folded stack on a low dais, rolls leaning on a post, one spread in front, cushions;
    an indigo awning over the front."""
    rr = random.Random(712)
    t, c, rg, r_ = B(4)
    W, D = 12.0, 7.0
    stall_frame(t, W, D, zf=6.2, zb=7.0)
    post(t, 0, D / 2 - 0.3, 0, 7.0, 0.2)
    awning(c, -W / 2 - 0.5, W / 2 + 0.5, -D / 2 - 1.4, -D / 2 + 2.2, 5.8, 6.7, 1, sag=0.25, val=0.7, nu=12, nv=3)
    bx(t, 0, D / 2 - 0.45, 6.3, W - 0.6, 0.2, 0.2, mode="timber", bev=0.0)
    for k in range(3):
        hang(rg, -W / 2 + 0.9 + k * 3.55, 3.4, D / 2 - 0.55, 6.25, 5.4, RQ(k), ph=k * 1.7, fold=0.1)
    for sx in (-1, 1):
        bx(t, sx * (W / 2 - 0.3), 0, 5.3, 0.2, D - 0.6, 0.2, mode="timber", bev=0.0)
        hang(rg, -2.6, 4.6, sx * (W / 2 - 0.45), 5.25, 4.4, RQ(3 if sx < 0 else 1), ph=2.1 * sx, fold=0.08, axis="y")
    bx(t, -2.2, 0.8, 0, 3.6, 2.4, 0.4, mode="timber", bev=0.05)
    n0 = len(rg.faces)
    z = 0.4
    for k in range(7):
        w_, d_ = 3.1 - rr.uniform(0, 0.3), 2.0 - rr.uniform(0, 0.25)
        bx(rg, -2.2 + rr.uniform(-0.12, 0.12), 0.8 + rr.uniform(-0.1, 0.1), z, w_, d_, 0.22, bev=0.08, uvs=4.0)
        z += 0.22
    uv_fn(rg, n0, lambda co: ((co.x + 3.8) / 3.2, (co.z * 1.7) % 1.0), RQ(2))
    for k in range(4):  # rolls leaning on the right front post
        a = 0.25 + 0.12 * k
        x0 = W / 2 - 1.2 - k * 0.85
        rolled_rug(rg, Vector((x0, -D / 2 + 1.3, 0.4)), Vector((x0 + math.sin(a) * 4.2, -D / 2 + 1.3 + 0.3 * k, 0.4 + math.cos(a) * 4.2)), 0.38, k % 4)
    sheet(rg, lambda s, t_: Vector((-3.0 + 6.0 * s, -D / 2 - 3.6 + 3.2 * t_, 0.06 + 0.04 * math.sin(s * 9 + t_ * 4))), 10, 6, RQ(0), off=Vector((0, 0, -0.05)))
    n0 = len(c.faces)
    for k in range(4):  # cushions along the back
        lump(c, (2.0 + k * 1.1, 1.6, 0), (0.6, 0.45, 0.32), 40 + k, sub=2, amp=0.06, base=0.4)
    uv_fn(c, n0, lambda co: ((co.x * 0.4) % 1.0, (co.z * 0.8) % 1.0), DQ(2))
    for sx in (-1, 1):
        tube(r_, [Vector((sx * (W / 2 - 0.3), -D / 2 + 0.3, 6.0)), Vector((sx * (W / 2 + 1.6), -D / 2 - 1.8, 0.05))], [0.04, 0.04], sides=3, uvs=1.0)
        cyl(t, sx * (W / 2 + 1.6), -D / 2 - 1.8, -0.4, 0.1, 0.12, 0.8, seg=5, uvs=1.0)
    finish("Bazaar_Stall_Rugs", [("Timber", t, T, False), ("Cloth", c, DY, False), ("Rugs", rg, RG, False), ("Rope", r_, R, False)])


def stall_pottery():
    """Potter's stall: stepped shelves of jars, bowls and pitchers, big storage jars and a leaning amphora rack in front, plate stacks,
    three brass lanterns off the front beam, a saffron awning."""
    rr = random.Random(713)
    t, c, cl, b, g = B(5)
    W, D = 10.0, 8.0
    stall_frame(t, W, D, zf=6.2, zb=7.6)
    awning(c, -W / 2 - 0.6, W / 2 + 0.6, -D / 2 - 1.5, D / 2 - 0.1, 5.7, 7.7, 2, sag=0.3, val=0.8)
    for k in range(3):
        y, top = D / 2 - 1.0 - k * 1.25, 3.2 - k * 1.0
        bx(t, 0, y, 0, W - 1.0, 1.2, top, mode="timber", bev=0.04)
        x = -W / 2 + 1.0
        while x < W / 2 - 1.0:
            kind = rr.choice(("pot", "water", "pitcher", "bowl", "amphora"))
            s = {"pot": 0.8, "water": 0.6, "pitcher": 0.9, "bowl": 0.8, "amphora": 0.45}[kind] * rr.uniform(0.85, 1.1)
            jar(cl, kind, x + 0.4, y + rr.uniform(-0.2, 0.2), top, s=s, seg=10)
            x += 0.95
    for k, x in enumerate((-3.6, -2.0, 3.4)):
        jar(cl, "pithos", x, -D / 2 - 0.6, 0.0, s=0.9 + 0.12 * k)
    for k in range(4):  # amphora rack: a rail, amphorae leaning on it
        jar(cl, "amphora", -0.2 + k * 0.9, -D / 2 - 0.5, 0.0, s=0.85, tilt=(Vector((1, 0, 0)), -0.3))
    bx(t, 1.1, -D / 2 - 1.0, 1.8, 4.0, 0.18, 0.18, mode="timber", bev=0.0)
    for sx in (-0.9, 3.1):
        post(t, sx, -D / 2 - 1.0, 0, 2.0, 0.12)
    for k in range(2):  # plate stacks
        for j in range(7):
            cyl(cl, 3.2 + k * 0.9, -D / 2 + 0.4, j * 0.12, 0.42, 0.45, 0.1, seg=12, uvs=1.0)
    for x in (-3.0, 0.0, 3.0):
        lantern(b, g, x, -D / 2 + 0.3, 5.85, drop=0.5, s=0.9)
    finish("Bazaar_Stall_Pottery", [("Timber", t, T, False), ("Cloth", c, DY, False), ("Clay", cl, CL, True), ("Brass", b, BR, False), ("Glow", g, G, True)])


# ------------------------------------------------------------------------------------------ arcade, gate, wall
def arcade():
    """Souk arcade module (24 studs, tiles end to end): three pointed bays on stone-based piers in front, a beamed gallery, three small shops
    behind with goods on shelves and at their doors, brass lanterns in each bay, three small domes on the roof."""
    rr = random.Random(721)
    p, st, t, cl, gd, cv, b, g = B(8)
    L_, D = 24.0, 12.0
    bx(st, 0, 0.6, -0.4, L_, D + 2.4, 0.6, bev=0.05, uvs=6.0)
    holes = [(cx - 2.9, cx + 2.9, 0.0, 10.6, True) for cx in (-8.0, 0.0, 8.0)]
    wall(p, -L_ / 2, L_ / 2, -D / 2, 1.4, 0.0, 14.6, holes)
    zs = springing(0.0, 10.6, 2.9)
    for cx in (-8.0, 0.0, 8.0):
        arch_band(st, cx, -D / 2 - 0.95, -D / 2 - 0.65, zs, 2.9, 0.5)
    for xp in (-12.0, -4.0, 4.0, 12.0):
        w = 1.1 if abs(xp) > 11 else 2.2
        blk(st, xp - (0.55 if xp > 11 else -0.55 if xp < -11 else 0), -D / 2, 0.0, w + 0.5, 1.9, 1.3, bev=0.12, disp=0.04)
        bx(st, xp - (0.55 if xp > 11 else -0.55 if xp < -11 else 0), -D / 2, zs - 0.55, w + 0.5, 1.8, 0.55, bev=0.08)
    wall(p, -L_ / 2, L_ / 2, D / 2, 1.0, 0.0, 13.0, [(cx - 2.0, cx + 2.0, 0.0, 6.6, True) for cx in (-8.0, 0.0, 8.0)])
    bx(p, 0, 0, 12.9, L_, D + 1.0, 0.7, bev=0.0)
    for x in np.arange(-11.0, 12.0, 2.0):
        bx(t, x, 0, 12.3, 0.45, D - 1.0, 0.6, mode="timber", bev=0.04)
    for sy, z in ((-1, 14.6), (1, 13.0)):
        bx(p, 0, sy * D / 2, z, L_, 1.6 if sy < 0 else 1.2, 0.35, bev=0.12)
    merlons(p, -L_ / 2 + 0.6, L_ / 2 - 0.6, -D / 2, 14.95, d=0.9, w=0.9, h=0.8, gap=0.8)
    for cx in (-8.0, 0.0, 8.0):
        cyl(p, cx, 0.5, 13.6, 2.6, 2.6, 0.8, seg=20, uvs=8.0)
        top = dome(p, cx, 0.5, 14.4, 2.4, k=1.3, seg=20, uvs=8.0)
        lantern(b, g, cx, 0.5, 12.3, drop=2.0, s=1.2)
        # the shop behind its door: walls, ceiling, shelves of jars, goods spilling out in front
        bx(p, cx, D / 2 + 3.6, 0, 6.6, 0.6, 7.2, bev=0.0)
        for sx in (-1, 1):
            bx(p, cx + sx * 3.0, D / 2 + 2.0, 0, 0.6, 3.6, 7.2, bev=0.0)
        bx(p, cx, D / 2 + 2.0, 7.2, 6.6, 3.8, 0.5, bev=0.0)
        for zz in (1.4, 3.0, 4.6):
            bx(t, cx, D / 2 + 3.0, zz, 5.2, 0.7, 0.14, mode="timber", bev=0.02)
            for k in range(5):
                jar(cl, rr.choice(("pot", "water", "pitcher", "bowl")), cx - 2.0 + k * 1.0, D / 2 + 3.0, zz + 0.14, s=0.5, seg=8)
        for k in range(3):
            sack(cv, gd, cx - 2.2 + k * 1.5, D / 2 - 1.6, s=0.8, gi=SPICES[(int(cx) + k * 3) % len(SPICES)], seed=int(cx) * 7 + k)
        jar(cl, "pithos", cx + 2.6, D / 2 - 1.4, 0.0, s=0.7)
    bx(t, -4.0, 2.0, 0, 3.8, 1.0, 1.1, mode="timber", bev=0.06)  # benches down the gallery
    bx(t, 4.0, 2.0, 0, 3.8, 1.0, 1.1, mode="timber", bev=0.06)
    finish("Bazaar_Arcade", [("Plaster", p, PL, False), ("Stone", st, S, False), ("Timber", t, T, False), ("Clay", cl, CL, True),
                             ("Goods", gd, GD, True), ("Sacks", cv, C, True), ("Brass", b, BR, False), ("Glow", g, G, True)])


def gate():
    """The town gate: two battered towers with slit windows, a deep pointed archway between them framed in tile on both faces, doors swung back
    against the passage walls, banners off the towers, lanterns under the arch, stepped merlons all round."""
    rr = random.Random(731)
    p, st, tl, t, b, g, c = B(7)
    D = 14.0
    a = 5.0
    zs = springing(0.0, 16.0, a)
    wall(p, -12.0, 12.0, 0, D, 0.0, 21.0, [(-a, a, 0.0, 16.0, True)])
    for face in (-1, 1):
        yy = face * D / 2
        fa = a + 0.7
        for zz, hh in ((16.4, 0.7), (17.6, 1.1)):
            bx(tl, 0, yy + face * 0.06, zz, 2 * fa + 1.2, 0.2, hh, bev=0.03, uvs=4.0)
        for sx in (-1, 1):
            bx(tl, sx * (fa + 0.3), yy + face * 0.06, 0.0, 0.6, 0.2, 16.4, bev=0.03, uvs=4.0)
        y0, y1 = sorted((yy + face * 0.1, yy - face * 0.02))
        prism(tl, [(x, zs + z) for x, z in parch(a + 0.55)] + [(fa, 16.4), (-fa, 16.4)], y0, y1, 4.0)
        y0, y1 = sorted((yy + face * 0.25, yy - face * 0.05))
        arch_band(st, 0, y0, y1, zs, a, 0.55)
        for sx in (-1, 1):
            blk(st, sx * (a + 0.8), yy + face * 0.3, 0.0, 1.6, 0.8, 2.2, bev=0.12, disp=0.04)
        lantern(b, g, 0, yy - face * 1.0, zs + arch_rise(a) - 0.4, drop=1.8, s=1.5)
    coping(p, 24.0, D, 21.0, d=0.9, h=0.4)
    merlons(p, -11.4, 11.4, -D / 2, 21.4, d=0.8, w=1.1, h=1.0, gap=0.8)
    merlons(p, -11.4, 11.4, D / 2, 21.4, d=0.8, w=1.1, h=1.0, gap=0.8)
    for sx in (-1, 1):  # towers
        x = sx * 17.0
        for k, (w, z0, h) in enumerate(((12.0, 0.0, 3.0), (11.2, 3.0, 2.0), (10.6, 5.0, 20.0))):
            (blk if k == 0 else bx)(st if k == 0 else p, x, 0, z0 - (0.8 if k == 0 else 0), w, w, h + (0.8 if k == 0 else 0), bev=0.2)
        bx(p, x, 0, 25.0, 11.6, 11.6, 0.6, bev=0.2)
        bb = snap(p)
        merlon_ring(p, 10.8, 10.8, 0, d=0.9, w=1.1, h=1.1, gap=0.85)
        moved(p, bb, d=(x, 0, 25.6))
        for face in (-1, 1):
            for zz in (9.0, 16.0):
                bx(t, x, face * 5.32, zz, 0.5, 0.1, 2.6, mode="timber", bev=0.0)
                bx(st, x, face * 5.36, zz - 0.3, 1.3, 0.16, 0.3, bev=0.04)
        bx(tl, x, 0, 23.0, 10.75, 10.75, 0.6, bev=0.0, uvs=4.0)
        # banner off the outer face, on an iron-shod pole bracket
        bx(t, x, -D / 2 + 1.2, 22.2, 0.3, 2.0, 0.3, mode="timber", bev=0.03)
        hang(c, x - 1.4, 2.8, -5.6 - 0.9, 22.1, 11.0, DQ(0 if sx < 0 else 1), ph=0.5 * sx, fold=0.15, nu=6, nv=10)
    for sx in (-1, 1):  # doors swung back against the passage walls
        bt, bb_ = snap(t), snap(b)
        door(t, b, 0, 0, 0.0, 2 * a - 0.4, zs - 0.2, studs=True)
        moved(t, bt, rz=sx * math.pi / 2, d=(sx * (a - 0.35), -1.0, 0))
        moved(b, bb_, rz=sx * math.pi / 2, d=(sx * (a - 0.35), -1.0, 0))
    finish("Bazaar_Gate", [("Plaster", p, PL, False), ("Stone", st, S, False), ("Tile", tl, TL, False), ("Timber", t, T, False),
                           ("Brass", b, BR, False), ("Glow", g, G, True), ("Cloth", c, DY, False)])


def town_wall():
    """Town wall run (24 studs): coursed stone to 3.5 with a battered foot, plaster above, a projecting buttress, spouts, a parapet with
    stepped merlons on the outer (-Y) face."""
    rr = random.Random(741)
    p, st, t = B(3)
    L_, d = 24.0, 3.0
    for row in range(3):
        x = -L_ / 2
        while x < L_ / 2 - 0.3:
            w = min(rr.uniform(2.2, 3.6), L_ / 2 - x)
            blk(st, x + w / 2, 0, -0.8 + row * 1.45, w - 0.06, d + 0.3, 1.42, bev=0.14, disp=0.06)
            x += w
    prism(st, [(-L_ / 2, -0.8), (L_ / 2, -0.8), (L_ / 2, 1.6), (-L_ / 2, 1.6)], -d / 2 - 1.4, -d / 2 + 0.2)
    bx(p, 0, 0, 3.55, L_, d, 8.4, bev=0.0)
    bx(p, 0, -d / 2 - 1.0, 0.0, 4.0, 2.2, 12.0, bev=0.15)
    bx(p, 0, -d / 2 + 0.4, 11.95, L_, 0.8, 1.3, bev=0.12)
    bx(p, 0, 0, 11.95, L_, d, 0.2, bev=0.0)
    merlons(p, -L_ / 2 + 0.6, L_ / 2 - 0.6, -d / 2 + 0.4, 13.25, d=0.8, w=1.0, h=0.9, gap=0.85)
    for x in (-8.0, 8.0):
        bx(t, x, -d / 2 - 0.6, 11.6, 0.5, 1.6, 0.35, mode="timber", bev=0.04)
    finish("Bazaar_Town_Wall", [("Plaster", p, PL, False), ("Stone", st, S, False), ("Timber", t, T, False)])


# ------------------------------------------------------------------------------------------ well, palms, lanterns, tent, goods
def well():
    """Well court: an octagonal two-step platform, a stone well-head banded in tile, a timber frame with a brass pulley, rope and jar bucket,
    two troughs, benches and water jars."""
    rr = random.Random(751)
    st, tl, t, r_, cl, b, ir = B(7)
    cyl(st, 0, 0, -0.7, 7.4, 7.4, 1.0, seg=8, uvs=6.0)
    cyl(st, 0, 0, 0.3, 6.0, 6.0, 0.5, seg=8, uvs=6.0)
    cyl(tl, 0, 0, 0.78, 5.0, 5.0, 0.06, seg=8, uvs=4.0)
    lathe(st, [(1.9, 0), (2.6, 0), (2.6, 2.2), (2.8, 2.3), (2.8, 2.6), (1.8, 2.6), (1.85, 2.3)], 0, 0, 0.8, seg=16, turns=2, uvs=4.0)
    cyl(tl, 0, 0, 1.75, 2.64, 2.64, 0.55, seg=16, uvs=4.0)
    cyl(ir, 0, 0, 1.4, 1.88, 1.88, 0.1, seg=16, uvs=2.0)
    for sx in (-1, 1):
        post(t, sx * 2.4, 0, 0.8, 6.4, 0.24)
        bx(t, sx * 2.4, 0, 6.4, 0.6, 0.6, 0.5, mode="timber", bev=0.05)
    bx(t, 0, 0, 6.9, 5.6, 0.4, 0.4, mode="timber", bev=0.05)
    pts = [Vector((0.15 * (1 if i % 2 else -1) * 0, 0.7 * math.cos(a), 6.3 + 0.7 * math.sin(a))) for i, a in enumerate(np.linspace(0, TAU, 15))]
    tube(b, pts, [0.1] * len(pts), sides=5, uvs=1.0)
    for a in np.linspace(0, math.pi, 4)[:-1]:
        tube(b, [Vector((0, 0.68 * math.cos(a), 6.3 + 0.68 * math.sin(a))), Vector((0, -0.68 * math.cos(a), 6.3 - 0.68 * math.sin(a)))], [0.05, 0.05], sides=4, uvs=1.0)
    tube(b, [Vector((-0.3, 0, 6.3)), Vector((0.3, 0, 6.3))], [0.09, 0.09], sides=6, uvs=1.0)
    tube(r_, [Vector((0, -0.7, 6.3)), Vector((0, -0.7, 3.2))], [0.05, 0.05], sides=4, uvs=1.0)
    tube(r_, [Vector((0, 0.7, 6.3)), Vector((0.2, 0.9, 2.0)), Vector((0.9, 1.6, 2.7)), Vector((1.6, 2.3, 0.8))], [0.05] * 4, sides=4, uvs=1.0)
    jar(cl, "pot", 0, -0.7, 2.25, s=1.0)
    for sx in (-1, 1):  # troughs
        blk(st, sx * 4.4, 0, 0.8, 1.6, 4.4, 1.2, bev=0.14, disp=0.03)
        bx(tl, sx * 4.4, 0, 1.98, 1.1, 3.8, 0.06, bev=0.0, uvs=4.0)
    for k in range(4):  # benches on the diagonals
        a = math.pi / 4 + k * math.pi / 2
        bb = snap(st)
        blk(st, 0, 0, 0.8, 3.0, 0.9, 0.9, bev=0.12, disp=0.03)
        moved(st, bb, rz=a + math.pi / 2, d=(math.cos(a) * 4.9, math.sin(a) * 4.9, 0))
    for k, (x, y) in enumerate(((3.0, -3.2), (3.7, -2.4), (-3.2, 3.0))):
        jar(cl, "water", x, y, 0.8, s=0.85 + 0.08 * k)
    finish("Bazaar_Well", [("Stone", st, S, False), ("Tile", tl, TL, False), ("Timber", t, T, False), ("Rope", r_, R, False),
                           ("Clay", cl, CL, True), ("Brass", b, BR, False), ("Water", ir, I, False)])


def palm(name, H, lean, seed, n_fr=34):
    """Date palm: a ringed trunk curving off true, a boot of old leaf bases, a crown of pinnate fronds (leaflets in a V, real two-sided
    geometry), a skirt of dry fronds and hanging date clusters."""
    rr = random.Random(seed)
    bark, fr, gd = B(3)
    n = int(H / 0.7)
    pts, radii = [], []
    az0 = rr.uniform(0, TAU)
    for i in range(n + 1):
        t_ = i / n
        pts.append(Vector((math.cos(az0) * lean * H * 0.3 * t_ ** 1.6 + 0.15 * math.sin(t_ * 9), math.sin(az0) * lean * H * 0.3 * t_ ** 1.6, H * t_)))
        radii.append((1.15 * (1 - 0.22 * t_) + 0.7 * (1 - t_) ** 10) * (1.06 if i % 2 else 0.97))
    tube(bark, pts, radii, sides=12, uvs=4.0)
    top = pts[-1]
    lump(bark, top - Vector((0, 0, 1.2)), (1.6, 1.6, 1.4), seed, sub=2, amp=0.2, base=0.6, uvs=2.0)
    uvl = _uvl(fr)

    def leaflet(p, d, side, l, w, dry):
        u0 = 0.55 if dry else 0.05
        tip = p + d * l - Vector((0, 0, 0.25 * l))
        mid = p + d * l * 0.45
        quad = [p, mid + side * w, tip, mid - side * w]
        for back in (False, True):
            vs = [fr.verts.new(q) for q in quad]
            uvs_ = [(u0 + 0.2, 0.0), (u0 + 0.4, 0.45), (u0 + 0.2, 1.0), (u0, 0.45)]
            if back:
                vs, uvs_ = vs[::-1], uvs_[::-1]
            f = fr.faces.new(vs)
            for lp, u in zip(f.loops, uvs_):
                lp[uvl].uv = u

    golden = math.pi * (3 - math.sqrt(5))
    fronds = [(k / n_fr, False) for k in range(n_fr)] + [(1.05 + 0.1 * k, True) for k in range(6)]
    for k, (age, dry) in enumerate(fronds):
        az = k * golden + rr.uniform(-0.2, 0.2)
        el = math.radians(68 - 95 * min(age, 1.0)) if not dry else math.radians(-72 + rr.uniform(-8, 8))
        Lf = rr.uniform(9.0, 11.5) * (H / 30) ** 0.25 * (0.75 if dry else 1.0)
        dirv = Vector((math.cos(el) * math.cos(az), math.cos(el) * math.sin(az), math.sin(el)))
        droop = (0.18 + 0.32 * age) if not dry else 0.05
        base = top + dirv * 0.6

        def P(t_):
            return base + dirv * Lf * t_ - Vector((0, 0, droop * Lf * t_ * t_))
        tube(bark, [P(t_) for t_ in (0.0, 0.3, 0.65, 1.0)], [0.2, 0.14, 0.08, 0.03], sides=4, uvs=2.0)
        M_ = 38
        for m in range(M_):
            t_ = 0.14 + 0.86 * m / (M_ - 1)
            p = P(t_)
            T_ = (P(min(t_ + 0.02, 1.0)) - P(t_ - 0.02)).normalized()
            side = T_.cross(Vector((0, 0, 1)))
            if side.length < 0.1:
                side = T_.cross(Vector((1, 0, 0)))
            side.normalize()
            up = side.cross(T_)
            for s in (-1, 1):
                beta = math.radians(rr.uniform(12, 42))
                d = (side * s * math.cos(beta) + up * math.sin(beta) + T_ * 0.45).normalized()
                l = 2.6 * (1 - 0.5 * t_) * rr.uniform(0.85, 1.1) * (0.8 if dry else 1.0)
                leaflet(p, d, T_ * 0.6, l, 0.2, dry)
    n0 = len(gd.faces)
    for k in range(3):  # date clusters on bare stalks under the crown
        az = az0 + k * TAU / 3 + 0.5
        c0 = top + Vector((math.cos(az) * 1.6, math.sin(az) * 1.6, -1.2))
        c1 = c0 + Vector((math.cos(az) * 0.8, math.sin(az) * 0.8, -1.8))
        tube(bark, [c0, c1], [0.09, 0.07], sides=4, uvs=1.0)
        for j in range(26):
            o = Vector((rr.uniform(-0.55, 0.55), rr.uniform(-0.55, 0.55), rr.uniform(-1.4, 0.2)))
            lump(gd, c1 + o, (0.2, 0.2, 0.26), j, sub=1, amp=0.05, base=1.0)
    gi = DATES if seed % 2 else APRICOT
    uv_fn(gd, n0, lambda co: (0.5 + 0.3 * math.sin(co.x * 5), 0.5 + 0.3 * math.cos(co.y * 5)), GQ(gi))
    finish(name, [("Trunk", bark, PB, False), ("Fronds", fr, FR, False, False), ("Dates", gd, GD, True)])


def lantern_line():
    """Two poles with a sagging rope of brass lanterns and, below it, a line of dyed pennants."""
    t, r_, b, g, c = B(5)
    W = 22.0
    for sx in (-1, 1):
        post(t, sx * W / 2, 0, -0.6, 12.6, 0.28)
        bx(t, sx * W / 2, 0, 11.4, 1.4, 0.4, 0.4, mode="timber", bev=0.05)
        cyl(t, sx * W / 2, 0, -0.4, 0.55, 0.45, 0.6, seg=7, uvs=4.0)
    rope_pts = [Vector((-W / 2 + W * k / 12, 0, 11.4 - 1.8 * 4 * (k / 12) * (1 - k / 12))) for k in range(13)]
    tube(r_, rope_pts, [0.06] * 13, sides=4, uvs=1.0)
    for k in (2, 4, 6, 8, 10):
        p = rope_pts[k]
        lantern(b, g, p.x, 0, p.z, drop=0.6 + 0.3 * (k % 4 == 0), s=0.85)
    fl = [Vector((-W / 2 + W * k / 16, 0.1, 10.0 - 2.4 * 4 * (k / 16) * (1 - k / 16))) for k in range(17)]
    tube(r_, fl, [0.04] * 17, sides=3, uvs=1.0)
    for k in range(1, 16):
        p0, p1 = fl[k], fl[k] + (fl[k + 1] - fl[k]) * 0.85
        sheet(c, lambda s, t_, p0=p0, p1=p1: p0.lerp(p1, s) - Vector((0, 0, 1.3 * t_ * (1 - s))), 2, 2, DQ(k % 4), off=Vector((0, 0.03, 0)))
    finish("Bazaar_Lantern_Line", [("Timber", t, T, False), ("Rope", r_, R, False), ("Brass", b, BR, False), ("Glow", g, G, True), ("Cloth", c, DY, False)])


def tent():
    """Caravan tent: an undyed canvas roof on three ridge poles sagging between them, back and side walls to the ground, a striped valance;
    inside rugs, cushions, a low table with a brass tray and pot, jars; guy ropes to stakes."""
    rr = random.Random(761)
    c, rg, t, r_, b, cl = B(6)
    W, D = 14.0, 10.0

    def ridge(x):
        return 7.4 - 0.3 * (1 - math.cos(TAU * x / 4.5)) - 3.0 * max(0.0, abs(x) - 4.5) / 2.5

    def roof(s, t_):
        x = -W / 2 + W * s
        eave = 3.4 - 1.0 * t_
        r0 = ridge(x)
        return Vector((x, -D / 2 + D * t_, eave + (r0 - eave) * (1 - abs(2 * t_ - 1) ** 1.4)))

    sheet(c, roof, 20, 12, DQ(0))
    sheet(c, lambda s, t_: Vector((-W / 2 + W * s, D / 2 - 0.05, roof(s, 1.0).z * (1 - t_))), 14, 2, DQ(0), off=Vector((0, -0.06, 0)))
    for sx in (-1, 1):
        sheet(c, lambda s, t_, sx=sx: Vector((sx * (W / 2 - 0.05), -D / 2 + 2.5 + (D - 2.5) * s, roof(0.0 if sx < 0 else 1.0, (2.5 + (D - 2.5) * s) / D).z * (1 - t_))),
              8, 2, DQ(0), off=Vector((-sx * 0.06, 0, 0)))
    sheet(c, lambda s, t_: Vector((-W / 2 + W * s, -D / 2 - 0.02, roof(s, 0.0).z - t_ * 0.9)), 20, 1, DQ(2), off=Vector((0, 0.05, 0)))
    for x in (-4.5, 0.0, 4.5):
        post(t, x, 0, -0.5, ridge(x) + 0.4, 0.2)
    for sx in (-1, 1):
        post(t, sx * 4.0, -D / 2, -0.5, 3.9, 0.16)
        tube(r_, [Vector((sx * 4.0, -D / 2, 3.4)), Vector((sx * 6.5, -D / 2 - 3.2, 0.05))], [0.04, 0.04], sides=3, uvs=1.0)
        cyl(t, sx * 6.5, -D / 2 - 3.2, -0.4, 0.1, 0.13, 0.75, seg=5, uvs=1.0)
        for y in (-1.5, 2.5):
            tube(r_, [roof(0.0 if sx < 0 else 1.0, (y + D / 2) / D), Vector((sx * (W / 2 + 2.6), y, 0.05))], [0.04, 0.04], sides=3, uvs=1.0)
            cyl(t, sx * (W / 2 + 2.6), y, -0.4, 0.1, 0.13, 0.75, seg=5, uvs=1.0)
    for k, (x, y, w, d_, q) in enumerate(((-2.5, 0.5, 6.0, 4.2, 0), (2.4, 1.2, 5.2, 4.0, 1), (0.0, -2.6, 5.4, 3.0, 3))):
        sheet(rg, lambda s, t_, x=x, y=y, w=w, d_=d_, k=k: Vector((x - w / 2 + w * s, y - d_ / 2 + d_ * t_, 0.05 + 0.03 * k + 0.02 * math.sin(s * 7 + t_ * 5))), 8, 6, RQ(q), off=Vector((0, 0, -0.04)))
    n0 = len(c.faces)
    for k in range(6):
        lump(c, (-5.0 + k * 1.9, D / 2 - 1.2, 0.1), (0.8, 0.5, 0.45), 60 + k, sub=2, amp=0.06, base=0.4)
    uv_fn(c, n0, lambda co: ((co.x * 0.3) % 1.0, (co.z * 0.9) % 1.0), DQ(0))
    bx(t, 0.8, 0.8, 0.1, 2.4, 1.6, 0.6, mode="timber", bev=0.06)
    cyl(b, 0.8, 0.8, 0.7, 0.95, 1.0, 0.08, seg=16, uvs=1.0)
    lathe(b, [(0.02, 0), (0.3, 0), (0.42, 0.3), (0.3, 0.55), (0.12, 0.62), (0.16, 0.8), (0.02, 0.85)], 0.6, 0.7, 0.78, seg=10, turns=1, uvs=1.0)
    tube(b, [Vector((0.9, 0.7, 1.05)), Vector((1.25, 0.6, 1.2)), Vector((1.45, 0.55, 1.35))], [0.05, 0.04, 0.03], sides=4, uvs=1.0)
    for k in range(3):
        jar(cl, "water", -6.0 + k * 0.9, D / 2 - 2.6, 0.0, s=0.7)
    lantern(b, cl, 0.0, 0.0, ridge(0.0) - 0.3, drop=1.2, s=0.8)
    finish("Bazaar_Tent", [("Cloth", c, DY, False), ("Rugs", rg, RG, False), ("Timber", t, T, False),
                           ("Rope", r_, R, False), ("Brass", b, BR, False), ("Clay", cl, CL, True)])


def goods_pile():
    """Trader's corner: amphorae stood and leaning, a pyramid of sacks, crates, baskets of goods, rolled rugs."""
    rr = random.Random(771)
    cl, cv, t, gd, rg = B(5)
    for k, (x, y) in enumerate(((-3.0, 1.2), (-2.0, 1.8), (-1.0, 1.4))):
        jar(cl, "amphora", x, y, 0.0, s=0.95)
    jar(cl, "amphora", -3.4, -0.4, 0.0, s=0.9, tilt=(Vector((0, 1, 0)), 0.5))
    jar(cl, "pithos", -0.2, 2.6, 0.0, s=0.8)
    for row, n_ in enumerate((3, 2, 1)):
        for k in range(n_):
            x = 1.2 + k * 1.3 + row * 0.65
            sack(cv, gd, x, 1.4, s=0.75, gi=None, seed=80 + row * 3 + k)
    for k, (x, y, s) in enumerate(((2.6, -1.4, 1.6), (4.2, -1.0, 1.3), (3.3, -1.2, 1.1))):
        z0 = 0.0 if k < 2 else 1.6
        bx(t, x, y, z0, s, s, s, mode="timber", bev=0.05, uvs=2.0)
        for j in range(3):
            bx(t, x, y - s / 2 - 0.04, z0 + 0.15 + j * s / 3, s - 0.1, 0.08, 0.12, mode="timber", bev=0.0, uvs=2.0)
    for k, (x, y, gi) in enumerate(((-1.8, -1.6, 13), (-0.4, -1.8, 6), (0.9, -1.5, 14))):
        lathe(t, [(0.02, 0), (0.55, 0), (0.75, 0.55), (0.68, 0.58), (0.5, 0.06), (0.02, 0.06)], x, y, 0.0, seg=12, turns=3, uvs=1.0)
        mound(gd, x, y, 0.3, 0.62, 0.42, gi, k)
    for k in range(3):
        rolled_rug(rg, Vector((-4.2, -2.4 + k * 0.85, 0.42)), Vector((-1.4, -2.6 + k * 0.85, 0.42)), 0.42, k)
    rolled_rug(rg, Vector((-3.6, -1.6, 1.2)), Vector((-1.6, -1.6, 1.22)), 0.38, 3)
    finish("Bazaar_Goods_Pile", [("Clay", cl, CL, True), ("Sacks", cv, C, True), ("Timber", t, T, False), ("Goods", gd, GD, True), ("Rugs", rg, RG, False)])


BUILD = [
    ("Bazaar_House_A", house_a), ("Bazaar_House_B", house_b), ("Bazaar_Tower_House", tower_house), ("Bazaar_Stall_Spice", stall_spice),
    ("Bazaar_Stall_Rugs", stall_rugs), ("Bazaar_Stall_Pottery", stall_pottery), ("Bazaar_Arcade", arcade), ("Bazaar_Gate", gate),
    ("Bazaar_Town_Wall", town_wall), ("Bazaar_Well", well), ("Bazaar_Palm_A", lambda: palm("Bazaar_Palm_A", 30.0, 0.35, 781)),
    ("Bazaar_Palm_B", lambda: palm("Bazaar_Palm_B", 19.0, 0.6, 782, n_fr=28)), ("Bazaar_Lantern_Line", lantern_line), ("Bazaar_Tent", tent),
    ("Bazaar_Goods_Pile", goods_pile),
]

sc, cam, ground, fig = run("bazaar", BUILD, [T, S, I, R, C, G, PL, TL, DY, RG, CL, BR, GD, FR, PB])


# ------------------------------------------------------------------------------------------ street vignette (review render)
def street():
    if NORENDER or ONLY:
        return
    for o in [o for os_ in PIECES.values() for o in os_]:
        o.hide_render = True
    lay = [("Bazaar_Gate", 0, 150, 0), ("Bazaar_House_A", -30, 20, 90), ("Bazaar_Tower_House", -26, 52, 90), ("Bazaar_House_B", -31, 84, 90),
           ("Bazaar_House_A", 30, 36, -90), ("Bazaar_House_B", 30, 70, -90), ("Bazaar_Arcade", 26, 104, -90), ("Bazaar_Stall_Spice", -14, 30, 90),
           ("Bazaar_Stall_Rugs", 14, 52, -90), ("Bazaar_Stall_Pottery", -14, 64, 90), ("Bazaar_Well", 0, 92, 0), ("Bazaar_Palm_A", -8, 86, 0),
           ("Bazaar_Palm_B", 9, 98, 0), ("Bazaar_Lantern_Line", 0, 44, 0), ("Bazaar_Lantern_Line", 0, 76, 0), ("Bazaar_Tent", -16, 118, 90),
           ("Bazaar_Goods_Pile", 15, 24, -90), ("Bazaar_Town_Wall", -24, 150, 0), ("Bazaar_Town_Wall", 24, 150, 0)]
    for name, x, y, rz in lay:
        if name in PIECES:
            put(name, x, y, 0, math.radians(rz))
    ground.scale, ground.location = (400, 400, 1), Vector((0, 0, 0))
    fig.hide_render = True
    shoot(sc, cam, Vector((2.0, -24.0, 6.0)), Vector((0.0, 90.0, 9.0)), 30.0, CAPD / "eye_Bazaar_Street.png", res=(1600, 900))
    shoot(sc, cam, Vector((-60.0, -40.0, 70.0)), Vector((0.0, 70.0, 0.0)), 35.0, CAPD / "eye_Bazaar_Street_High.png", res=(1600, 900))
    clear_put()


street()
