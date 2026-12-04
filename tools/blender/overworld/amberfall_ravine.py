"""Amberfall Ravine family "ravine" (win-118): real meshes for every grey placeholder the ravine still raised, and a village.

  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b -P tools/blender/overworld/amberfall_ravine.py
  env AMBER_ONLY=Name1,Name2 builds a subset; AMBER_NORENDER=1 skips renders.

Supersedes: nothing. The placeholder names (BiomeDressing P: Ravine_*, Cave_Rib_Arch, Cave_Roof_Slab, Cave_Stair_Run) now resolve through
BiomeDressing.Slots to the refined pieces built here, as Basin_Gate_Statue does to Saltreach_Gate_Statue. Same lib, materials and export as
amberfall_built.py; a family of its own so the existing built pack is not rebuilt.
Why (creator, 29 Nov 2026): "amberfall does not look very full and detailed, it needs a lot more work, models"; 224 of 318 dressing parts at the
crossing were grey boxes. The village pieces give the ravine its people's places: houses, a tea house, stalls, bells, banners, lantern strings,
a well and a gate.

Axes: Blender Z up, base centre at the origin, front -Y (glTF makes it Roblox +Z). A placeholder stair climbs toward Roblox -Z = Blender +Y.
Sub names pick the BiomeDressing look (LOOKS_AMBER) and the collision (Stone, Timber, Steps, Walls, Coping collide on b/h pieces).
"""
from pathlib import Path

FAMILY = "ravine"
_here = Path(__file__).resolve().parent
exec(compile((_here / "amberfall_common.py").read_text(encoding="utf-8"), "amberfall_common.py", "exec"), globals())


# ------------------------------------------------------------------------------------------ materials (new ones on top of built_mats)
def ravine_mats():
    built_mats()
    n = 512
    yy, xx = np.mgrid[0:n, 0:n]
    f1, f2 = field(n, 1.2, 401), field(n, 0.8, 402)
    wear = np.clip((field(n, 1.0, 403, 3.0) - 0.9) * 0.8, 0, 1)
    col = np.array([0.52, 0.07, 0.04]) * (0.86 + 0.08 * f1[..., None]) * (1 - wear[..., None]) + np.array([0.30, 0.17, 0.10]) * wear[..., None]
    mk("Amb_Lacquer", col, 0.5 + 0.04 * f1 - 0.08 * wear, 0.34 + 0.4 * wear + 0.04 * f2, 3.0)
    grime = np.clip((field(n, 1.3, 411, 6.0) - 0.2) * 0.5, 0, 1)
    col = np.array([0.86, 0.78, 0.62]) * (0.92 + 0.05 * f1[..., None]) * (1 - 0.35 * grime[..., None])
    mk("Amb_Plaster", col, 0.5 + 0.06 * f2 + 0.02 * f1, 0.9 + 0.04 * f1, 2.5)
    weave = 0.5 + 0.25 * np.sin(xx / n * TAU * 96) * np.sin(yy / n * TAU * 96)
    border = ((yy % 256) < 18) | ((yy % 256) > 238)
    col = np.where(border[..., None], np.array([0.78, 0.56, 0.16]), np.array([0.58, 0.07, 0.05]))
    col = col * (0.88 + 0.1 * weave[..., None] + 0.04 * f1[..., None])
    mk("Amb_Cloth", col, 0.5 + 0.05 * weave, np.full((n, n), 0.86), 1.5, double=True)
    stripe = ((xx // 48) % 2 == 0)
    col = np.where(stripe[..., None], np.array([0.66, 0.12, 0.06]), np.array([0.86, 0.76, 0.56])) * (0.9 + 0.08 * weave[..., None] + 0.04 * f2[..., None])
    mk("Amb_Awning", col, 0.5 + 0.04 * weave, np.full((n, n), 0.88), 1.5, double=True)
    cells = (np.random.default_rng(421).uniform(0, 1, (16, 16)) * 5).astype(int)[yy // 32, xx // 32]
    pal = np.array([[0.62, 0.36, 0.12], [0.78, 0.58, 0.18], [0.48, 0.18, 0.08], [0.40, 0.44, 0.16], [0.70, 0.50, 0.30]])
    sp = np.sqrt(((xx % 32) - 16) ** 2 + ((yy % 32) - 16) ** 2) / 16
    col = pal[cells] * (1.05 - 0.4 * sp[..., None] ** 2) * (0.92 + 0.06 * f1[..., None])
    mk("Amb_Goods", col, 0.6 - 0.2 * sp ** 2, np.full((n, n), 0.7), 3.0)


L = lambda: bmesh.new()  # noqa: E731


def nf(bm):
    bm.faces.ensure_lookup_table()
    return len(bm.faces)


def move(bm, n0, dx=0.0, dy=0.0, dz=0.0, rz=0.0, sx=1.0, sy=1.0, sz=1.0, rx=0.0, ry=0.0):
    """Scale about the origin, rotate (X, then Y, then Z), then translate every vert of the faces created after index n0."""
    bm.faces.ensure_lookup_table()
    vs = list({v for f in bm.faces[n0:] for v in f.verts})
    R = Matrix.Rotation(rz, 3, "Z") @ Matrix.Rotation(ry, 3, "Y") @ Matrix.Rotation(rx, 3, "X")
    for v in vs:
        v.co = R @ Vector((v.co.x * sx, v.co.y * sy, v.co.z * sz)) + Vector((dx, dy, dz))


def roof_rect(bm, hx, hy, z0, h, curl=1.6, flat=0.18, p=1.6, thick=0.9, x=0.0, y=0.0, rz=0.0, n=14):
    """Curved hip roof hx by hy (half extents): the square roof() stretched in Y, so the eaves keep their sweep."""
    n0 = nf(bm)
    roof(bm, dict(hw=hx, z0=0.0, h=h, flat=flat, p=p, curl=curl, thick=thick), n=n)
    move(bm, n0, x, y, z0, rz, 1.0, hy / hx, 1.0)


def bell(b, x, y, z, r, seg=12):
    """A temple bell hanging from z: crown, waist, flared lip."""
    h = r * 2.2
    lathe(b, [(0.05, 0.0), (r * 0.55, -0.15), (r * 0.85, -h * 0.7), (r, -h), (r * 0.2, -h - 0.05), (0.05, -h * 0.9)], x, y, z, seg=seg)


def eave_bells(b, hx, hy, z, size=0.45, y=0.0):
    for sx, sy in ((-1, -1), (-1, 1), (1, -1), (1, 1)):
        bell(b, sx * hx * 1.02, y + sy * hy * 1.02, z, size, seg=8)


def finial(b, x, y, z, h=3.0, r=0.8):
    lathe(b, [(0.05, 0), (r, 0), (r * 0.8, h * 0.18), (r * 0.45, h * 0.3), (r * 0.7, h * 0.45), (r * 0.3, h * 0.62), (r * 0.5, h * 0.75),
              (r * 0.15, h * 0.9), (0.05, h)], x, y, z, seg=12)


def paper_lantern(g, x, y, z, r=0.7, h=1.4):
    lathe(g, [(0.05, -h / 2), (r * 0.55, -h / 2), (r, -h / 4), (r * 1.05, 0), (r, h / 4), (r * 0.55, h / 2), (0.05, h / 2)], x, y, z, seg=10)


def column(t, s, x, y, z0, h, r=0.75):
    bx(s, x, y, z0, r * 2.6, r * 2.6, 0.7, bev=0.12)
    cyl(t, x, y, z0 + 0.7, r, r * 0.92, h, seg=10, uvs=4.0)


def brackets(t, x0, x1, y, z, n, rz=0.0):
    """A row of stacked timber brackets (dougong) along X from x0 to x1 at y, reaching out toward -Y; rz turns the whole row about Z."""
    for k in range(n):
        x = x0 + (x1 - x0) * (k + 0.5) / n
        n0 = nf(t)
        bx(t, x, y, z, 0.8, 0.8, 0.5, mode="timber", bev=0.05)
        bx(t, x, y - 0.35, z + 0.5, 1.6, 0.6, 0.4, mode="timber", bev=0.05)
        bx(t, x, y - 0.7, z + 0.9, 2.2, 0.6, 0.4, mode="timber", bev=0.05)
        move(t, n0, rz=rz)


def lancet(bm, x, y, z0, w, h, d, rz=0.0):
    """A blind lancet niche frame: two jambs and a round arch head, stone strips proud of the wall."""
    n0 = nf(bm)
    bx(bm, -w / 2, 0, z0, 0.5, d, h, bev=0.06)
    bx(bm, w / 2, 0, z0, 0.5, d, h, bev=0.06)
    arch(bm, 0.0, 0.0, z0 + h, w / 2, 0.5, d, n=9, gap=0.0, a0=0.0, a1=math.pi)
    move(bm, n0, x, y, 0.0, rz)


def steps(bm, n, rise, tread, width, y0=0.0, z0=0.0, jag=0.0, x=0.0):
    """n steps climbing toward +Y from y0, each a block from z0 to its tread."""
    for i in range(n):
        bx(bm, x, y0 + tread * (i + 0.5), z0, width, tread + 0.02, rise * (i + 1), bev=0.06, jag=jag)


def stone_lantern(s, d, rf, g, x, y, z):
    bx(s, x, y, z, 2.2, 2.2, 1.6, bev=0.12)
    bx(s, x, y, z + 1.6, 1.1, 1.1, 2.8, bev=0.1)
    bx(d, x, y, z + 4.4, 2.2, 2.2, 0.4, bev=0.08)
    for ax, ay in ((-1, -1), (-1, 1), (1, -1), (1, 1)):
        bx(d, x + 0.75 * ax, y + 0.75 * ay, z + 4.8, 0.35, 0.35, 1.4, bev=0.04)
    cyl(rf, x, y, z + 6.2, 1.8, 0.2, 1.2, seg=8)
    bx(g, x, y, z + 4.9, 1.0, 1.0, 1.2, bev=0.05, uvs=4.0)


# ------------------------------------------------------------------------------------------ placeholder replacements
def mausoleum():
    N = "Amber_Mausoleum"
    s, d, rf, b, t, g = L(), L(), L(), L(), L(), L()
    bx(s, 0, 0, -1.5, 36.0, 40.0, 2.1, bev=0.25)
    bx(s, 0, 1.0, 0.6, 31.0, 34.0, 1.2, bev=0.2)
    for k in range(6):  # front stair up to the podium (top at 1.8), climbing toward +Y from the front edge
        bx(s, 0, -19.6 + k * 0.6, -1.5, 11.0, 0.62, 0.55 * (k + 1), bev=0.06)
    W, D, H, z0 = 24.0, 24.0, 13.0, 1.8
    bx(s, 0, D / 2 + 1.0, z0, W, 2.0, H, bev=0.15)  # back
    for sx in (-1, 1):
        bx(s, sx * (W / 2 - 1.0), 2.0, z0, 2.0, D, H, bev=0.15)  # flanks
        bx(s, sx * (W / 4 + 2.0), -D / 2 + 3.0, z0, W / 2 - 4.0, 2.0, H, bev=0.15)  # front wall either side of the door
        for yy in (-3.0, 7.0):
            lancet(d, sx * (W / 2 + 0.1), yy, z0 + 2.0, 3.0, 6.5, 0.5, rz=math.pi / 2)
        for yy in (-D / 2 + 2.5, D / 2 + 1.5):  # corner buttresses, capped
            bx(s, sx * (W / 2 + 0.6), yy, z0, 3.2, 3.2, H + 1.0, bev=0.2)
            bx(d, sx * (W / 2 + 0.6), yy, z0 + H + 1.0, 3.6, 3.6, 0.5, bev=0.1)
    bx(s, 0, -D / 2 + 3.0, z0 + 10.5, 8.0, 2.0, H - 10.5, bev=0.12)  # lintel
    lancet(d, 0, -D / 2 + 1.9, z0, 7.0, 8.0, 0.6)  # door frame
    bx(d, 0, 2.0, z0 + H - 0.2, W + 2.6, D + 2.6, 1.0, bev=0.15)  # cornice
    for px in (-7.5, -2.8, 2.8, 7.5):  # portico: four columns and an architrave
        bx(s, px, -16.0, z0, 2.4, 2.4, 0.8, bev=0.12)
        cyl(s, px, -16.0, z0 + 0.8, 0.95, 0.85, 9.6, seg=12, uvs=4.0)
        bx(d, px, -16.0, z0 + 10.4, 2.2, 2.2, 0.6, bev=0.1)
    bx(d, 0, -16.0, z0 + 11.0, 19.0, 2.4, 1.4, bev=0.12)
    for sx in (-1, 1):  # bronze doors, studded, with ring pulls
        bx(b, sx * 1.6, -D / 2 + 3.6, z0, 3.1, 0.4, 7.4, bev=0.05)
        for r in range(4):
            for c in range(2):
                cyl(b, sx * (0.9 + c * 1.4), -D / 2 + 3.32, z0 + 1.2 + r * 1.6, 0.16, 0.12, 0.25, seg=6)
        tube(b, [Vector((sx * 0.7 + 0.5 * math.cos(a), -D / 2 + 3.2, z0 + 3.6 + 0.5 * math.sin(a))) for a in np.linspace(0, TAU, 9)], [0.08] * 9, sides=4)
    brackets(t, -W / 2, W / 2, -D / 2 + 1.0, z0 + H + 0.6, 7)
    brackets(t, -W / 2, W / 2, -D / 2 - 3.0, z0 + H + 0.6, 7, rz=math.pi)
    for sx in (-1, 1):
        brackets(t, -D / 2 + 2.0, D / 2, -W / 2, z0 + H + 0.6, 6, rz=sx * math.pi / 2)
    roof_rect(rf, 17.0, 20.0, z0 + H + 1.6, 4.6, curl=1.8, y=0.0)  # double-eave roof; the lower eave reaches over the portico
    roof_rect(rf, 10.5, 11.0, z0 + H + 6.4, 4.8, curl=1.6, y=2.0)
    finial(b, 0, 2.0, z0 + H + 10.9, 3.4, 0.9)
    eave_bells(b, 17.0, 20.0, z0 + H + 2.4, 0.45)
    for sx in (-1, 1):  # stone lanterns either side of the stair
        stone_lantern(s, d, rf, g, sx * 8.5, -18.5, -1.5)
    obj(N, "Stone", s, MATS["Amb_Stone"])
    obj(N, "Coping", d, MATS["Amb_StoneDark"])
    obj(N, "Roof", rf, MATS["Amb_Roof"])
    obj(N, "Bronze", b, MATS["Amb_Bronze"])
    obj(N, "Timber", t, MATS["Amb_Lacquer"])
    obj(N, "Glow", g, MATS["Amb_Glow"])


def rail(s, x0, y0, x1, y1, z=1.5):
    """A stone balustrade from (x0, y0) to (x1, y1): turned balusters and a handrail."""
    Lr = math.hypot(x1 - x0, y1 - y0)
    n = max(2, int(Lr / 1.0))
    for k in range(n + 1):
        u = k / n
        lathe(s, [(0.05, 0), (0.32, 0), (0.42, 0.35), (0.26, 0.8), (0.34, 1.05), (0.05, 1.1)], x0 + (x1 - x0) * u, y0 + (y1 - y0) * u, z, seg=6)
    n0 = nf(s)
    bx(s, 0, 0, z + 1.1, Lr + 0.6, 0.8, 0.5, bev=0.08)
    move(s, n0, (x0 + x1) / 2, (y0 + y1) / 2, 0, math.atan2(y1 - y0, x1 - x0))


def overlook_pavilion():
    N = "Amber_Overlook_Pavilion"
    fl, s, t, rf, b, g = L(), L(), L(), L(), L(), L()
    bx(fl, 0, 0, -0.5, 30.0, 30.0, 2.0, bev=0.2)
    for k in range(3):
        bx(fl, 0, -16.35 + k * 0.9, -0.5, 9.0, 0.9, 0.5 * (k + 1), bev=0.06)
    for a in ((-14.2, 14.2, 14.2, 14.2), (-14.2, -14.2, -14.2, 14.2), (14.2, -14.2, 14.2, 14.2), (-14.2, -14.2, -5.0, -14.2), (5.0, -14.2, 14.2, -14.2)):
        rail(s, *a)
    for px, py in ((-14.2, -14.2), (14.2, -14.2), (-14.2, 14.2), (14.2, 14.2), (-5.0, -14.2), (5.0, -14.2)):
        bx(s, px, py, 1.5, 1.2, 1.2, 1.9, bev=0.1)
        lathe(s, [(0.05, 0), (0.6, 0), (0.7, 0.3), (0.3, 0.7), (0.05, 1.0)], px, py, 3.4, seg=8)
    P = 11.0
    for px in (-P, 0.0, P):
        for py in (-P, 0.0, P):
            if px or py:
                column(t, s, px, py, 1.5, 10.5, 0.7)
    for sy in (-P, P):
        bx(t, 0, sy, 12.0, 2 * P + 1.6, 1.0, 1.2, mode="timber", bev=0.06)
    for sx in (-P, P):
        bx(t, sx, 0, 12.0, 1.0, 2 * P + 1.6, 1.2, mode="timber", bev=0.06)
    brackets(t, -P, P, -P, 13.2, 5)
    brackets(t, -P, P, -P, 13.2, 5, rz=math.pi)
    for sx in (-1, 1):
        brackets(t, -P, P, -P, 13.2, 5, rz=sx * math.pi / 2)
        bx(t, sx * (P - 1.4), 0, 2.9, 1.4, 14.0, 0.4, mode="timber", bev=0.04)  # benches
        for yy in (-6.0, 0.0, 6.0):
            bx(t, sx * (P - 1.4), yy, 1.5, 1.0, 0.5, 1.4, mode="timber", bev=0.03)
    roof_rect(rf, 15.5, 15.5, 13.8, 4.2, curl=1.8)
    roof_rect(rf, 8.5, 8.5, 17.6, 4.0, curl=1.4)
    bx(t, 0, 0, 13.2, 2 * P - 2.0, 2 * P - 2.0, 0.4, mode="timber", bev=0.03)  # coffer ceiling board
    finial(b, 0, 0, 21.2, 2.6, 0.7)
    eave_bells(b, 15.5, 15.5, 15.4, 0.45)
    bell(b, 0, 0, 13.2, 1.9, seg=16)  # the great bell under the centre, and its striker log
    tube(t, [Vector((-4.5, 0.0, 10.2)), Vector((-2.2, 0.0, 10.2))], [0.3, 0.3], sides=6)
    tube(t, [Vector((-4.5, 0.0, 13.2)), Vector((-4.5, 0.0, 10.4))], [0.04, 0.04], sides=3)
    for px, py in ((-P, -P), (P, -P), (-P, P), (P, P)):
        tube(b, [Vector((px * 0.9, py * 0.9, 13.2)), Vector((px * 0.9, py * 0.9, 11.4))], [0.05, 0.05], sides=4)
        paper_lantern(g, px * 0.9, py * 0.9, 10.6, 0.75, 1.6)
    obj(N, "Floor", fl, MATS["Amb_Stone"])
    obj(N, "Stone", s, MATS["Amb_StoneDark"])
    obj(N, "Timber", t, MATS["Amb_Lacquer"])
    obj(N, "Roof", rf, MATS["Amb_Roof"])
    obj(N, "Bronze", b, MATS["Amb_Bronze"])
    obj(N, "Glow", g, MATS["Amb_Glow"])


def parapet():
    N = "Amber_Parapet"
    s, c = L(), L()
    bx(s, 0, 0, -0.4, 14.0, 2.4, 0.9, bev=0.12)
    for x in (-6.4, 6.4):
        bx(s, x, 0, 0.5, 1.5, 1.6, 2.9, bev=0.12)
        lathe(c, [(0.05, 0), (0.75, 0), (0.85, 0.25), (0.45, 0.55), (0.6, 0.75), (0.05, 1.1)], x, 0, 3.4, seg=10)
    for k in range(11):
        lathe(s, [(0.05, 0), (0.3, 0), (0.38, 0.4), (0.24, 0.95), (0.3, 1.3), (0.05, 1.35)], -5.0 + k * 1.0, 0, 0.5, seg=6)
    bx(c, 0, 0, 1.85, 11.6, 1.0, 0.45, bev=0.08)
    bx(c, 0, 0, 2.3, 12.0, 1.3, 0.5, bev=0.1)
    obj(N, "Stone", s, MATS["Amb_Stone"])
    obj(N, "Coping", c, MATS["Amb_StoneDark"])


def span_pylon():
    N = "Amber_Span_Pylon"
    s, d, b, g = L(), L(), L(), L()
    bx(s, 0, 0, -0.6, 7.0, 7.0, 1.6, bev=0.2)
    bx(s, 0, 0, 1.0, 6.0, 6.0, 0.8, bev=0.15)
    bx(s, 0, 0, 1.8, 4.8, 4.8, 9.0, bev=0.35)
    for a in range(4):  # a blind niche on each face
        n0 = nf(d)
        lancet(d, 0, -2.45, 3.2, 2.6, 4.4, 0.3)
        move(d, n0, rz=a * math.pi / 2)
    bx(d, 0, 0, 10.8, 5.8, 5.8, 0.6, bev=0.12)
    bx(d, 0, 0, 11.4, 5.2, 5.2, 0.5, bev=0.1)
    for sx in (-1, 1):
        for sy in (-1, 1):
            cyl(d, sx * 2.2, sy * 2.2, 11.9, 0.55, 0.08, 2.6, seg=6)
    cyl(s, 0, 0, 11.9, 2.4, 0.2, 4.0, seg=8)
    tube(b, [Vector((0, -2.4, 9.0)), Vector((0, -3.6, 9.3)), Vector((0, -4.0, 8.8))], [0.15, 0.13, 0.11], sides=5)  # lantern arm toward the deck
    bx(b, 0, -4.0, 6.9, 1.3, 1.3, 0.2, bev=0.03)
    bx(b, 0, -4.0, 8.4, 1.5, 1.5, 0.25, bev=0.03)
    for sx in (-1, 1):
        for sy in (-1, 1):
            bx(b, sx * 0.55, -4.0 + sy * 0.55, 7.1, 0.12, 0.12, 1.3, bev=0.0)
    bx(g, 0, -4.0, 7.1, 1.0, 1.0, 1.3, bev=0.05, uvs=4.0)
    obj(N, "Stone", s, MATS["Amb_Stone"])
    obj(N, "Coping", d, MATS["Amb_StoneDark"])
    obj(N, "Bronze", b, MATS["Amb_Bronze"])
    obj(N, "Glow", g, MATS["Amb_Glow"])


def rope_post():
    N = "Amber_Rope_Post"
    t, rp, c = L(), L(), L()
    cyl(t, 0, 0, -0.5, 0.75, 0.62, 8.4, seg=8, uvs=4.0)
    cyl(t, 0, 0, 7.9, 0.9, 0.1, 1.1, seg=8, uvs=4.0)
    for z in (6.8, 7.3):
        rope(rp, [Vector((0.82 * math.cos(a), 0.82 * math.sin(a), z)) for a in np.linspace(0, TAU, 12)], 0.14)
    rope(rp, [Vector((0.8, 0, 7.0)), Vector((1.0, 0.1, 6.0)), Vector((0.95, 0.15, 5.0))], 0.12)
    tube(c, [Vector((-0.8, 0, 7.1)), Vector((-1.0, 0.1, 6.2)), Vector((-1.1, 0.0, 4.6)), Vector((-1.0, -0.1, 3.4))], [0.32, 0.3, 0.26, 0.2], sides=4)
    obj(N, "Timber", t, MATS["Amb_Timber"])
    obj(N, "Rope", rp, MATS["Amb_Rope"], smooth=True)
    obj(N, "Cloth", c, MATS["Amb_Cloth"])


def lift_station():
    N = "Amber_Lift_Station"
    s, t, rf, rp = L(), L(), L(), L()
    bx(s, 0, 0, -0.8, 18.0, 18.0, 3.6, bev=0.25)
    for k in range(4):
        bx(s, 0, -12.15 + k * 0.9, -0.8, 6.0, 0.9, 0.9 * (k + 1), bev=0.06)
    bx(t, 0, 0, 2.8, 15.5, 15.5, 0.5, mode="timber", bev=0.04)
    for sx in (-1, 1):
        for sy in (-1, 1):
            bx(t, sx * 7.0, sy * 7.0, 2.8, 1.2, 1.2, 14.8, mode="timber", bev=0.08)
        tube(t, [Vector((sx * 7.0, -7.0, 4.0)), Vector((sx * 7.0, 7.0, 14.0))], [0.3, 0.3], sides=6)
        tube(t, [Vector((-7.0, 7.0, 4.0)), Vector((7.0, 7.0, 14.0))] if sx > 0 else [Vector((7.0, -7.0, 14.0)), Vector((-7.0, -7.0, 14.0))],
             [0.3, 0.3], sides=6)
    for sy in (-7.0, 7.0):
        bx(t, 0, sy, 16.6, 15.6, 1.0, 1.0, mode="timber", bev=0.06)
    for sx in (-7.0, 7.0):
        bx(t, sx, 0, 16.6, 1.0, 15.6, 1.0, mode="timber", bev=0.06)
    roof_rect(rf, 10.0, 10.0, 17.6, 3.8, curl=1.4)
    for sx in (-1, 1):  # winch trestles
        bx(t, sx * 2.0, 2.0, 3.3, 0.9, 2.4, 6.6, mode="timber", bev=0.06)
    R = 4.2  # the winch: a spoked wheel on an axle along X, crank handles
    n0 = nf(t)
    cyl(t, 0, 0, -2.4, 0.45, 0.45, 4.8, seg=10)
    for k in range(16):
        a, a2 = TAU * k / 16, TAU * (k + 1) / 16
        for zz in (-1.0, 1.0):
            tube(t, [Vector((math.cos(a) * R, math.sin(a) * R, zz)), Vector((math.cos(a2) * R, math.sin(a2) * R, zz))], [0.3, 0.3], sides=5)
    for k in range(8):
        a = TAU * k / 8
        for zz in (-1.0, 1.0):
            tube(t, [Vector((0, 0, zz)), Vector((math.cos(a) * R, math.sin(a) * R, zz))], [0.2, 0.2], sides=5)
    for k in range(12):
        a = TAU * k / 12
        tube(t, [Vector((math.cos(a) * R, math.sin(a) * R, -1.1)), Vector((math.cos(a) * R, math.sin(a) * R, 1.1))], [0.14, 0.14], sides=4)
    for sz in (-1, 1):
        tube(t, [Vector((0, 0, sz * 2.4)), Vector((1.6, 0, sz * 2.6)), Vector((1.6, 0, sz * 3.4))], [0.16, 0.16, 0.16], sides=5)
    move(t, n0, 0, 2.0, 9.6, ry=math.pi / 2)
    for sx in (-0.6, 0.6):  # hauling ropes off the wheel and down the cliff (-Y)
        rope(rp, [Vector((sx, 2.0 - R, 9.6)), Vector((sx, -6.0, 6.0)), Vector((sx, -9.2, 1.5)), Vector((sx, -9.6, -3.0))], 0.16)
    obj(N, "Stone", s, MATS["Amb_Stone"])
    obj(N, "Timber", t, MATS["Amb_Timber"])
    obj(N, "Roof", rf, MATS["Amb_Roof"])
    obj(N, "Rope", rp, MATS["Amb_Rope"], smooth=True)


def lift_pylon():
    N = "Amber_Lift_Pylon"
    t, b, rp, s = L(), L(), L(), L()
    bx(s, 0, 0, -0.8, 6.0, 6.0, 1.8, bev=0.2)
    H = 38.0

    def leg(sx, sy, f):
        return Vector((sx * (2.5 - 1.2 * f), sy * (2.5 - 1.2 * f), 1.0 + H * f))

    for sx in (-1, 1):
        for sy in (-1, 1):
            tube(t, [leg(sx, sy, 0.0), leg(sx, sy, 1.0)], [0.42, 0.32], sides=6)
    corners = ((-1, -1), (1, -1), (1, 1), (-1, 1))
    for k in range(5):  # cross braces and ring beams per bay
        f0, f1 = k / 5, (k + 1) / 5
        for i in range(4):
            (ax, ay), (cx, cy) = corners[i], corners[(i + 1) % 4]
            tube(t, [leg(ax, ay, f0), leg(cx, cy, f1)], [0.18, 0.18], sides=4)
            tube(t, [leg(ax, ay, f1), leg(cx, cy, f1)], [0.2, 0.2], sides=4)
    bx(t, 0, 0, H + 1.0, 3.8, 3.8, 0.6, mode="timber", bev=0.05)
    bx(t, 0, 0, H + 1.6, 0.8, 3.0, 1.6, mode="timber", bev=0.05)
    n0 = nf(b)  # the sheave, its axle along X
    lathe(b, [(0.2, -0.3), (1.1, -0.3), (1.2, 0.0), (1.1, 0.3), (0.2, 0.3)], 0, 0, 0, seg=14)
    move(b, n0, 0, 0, H + 2.6, ry=math.pi / 2)
    for sx in (-0.35, 0.35):
        rope(rp, [Vector((sx, -12.0, H - 1.0)), Vector((sx, -1.0, H + 3.6)), Vector((sx, 1.0, H + 3.6)), Vector((sx, 12.0, H - 1.0))], 0.12)
    obj(N, "Stone", s, MATS["Amb_Stone"])
    obj(N, "Timber", t, MATS["Amb_Timber"])
    obj(N, "Bronze", b, MATS["Amb_Bronze"])
    obj(N, "Rope", rp, MATS["Amb_Rope"], smooth=True)


def cliff_stair(name, rise, seed):
    """22 worn steps climbing toward +Y, stepped cheek walls, rope rail on timber posts. Footprint 6 x 11, top at 22 * rise."""
    rr = random.Random(seed)
    st, w, t, rp = L(), L(), L(), L()
    n, tread, width = 22, 0.5, 6.0
    y0 = -n * tread / 2
    for i in range(n):
        bx(st, rr.uniform(-0.08, 0.08), y0 + tread * (i + 0.5), 0.0, width - 1.4, tread + 0.03, rise * (i + 1), bev=0.07, jag=0.06)
    for sx in (-1, 1):
        for i in range(0, n, 2):
            bx(w, sx * (width / 2 - 0.35), y0 + tread * (i + 1), 0.0, 0.7, tread * 2 + 0.02, rise * (i + 2) + 0.8, bev=0.08, jag=0.15)
        pts = []
        for i in range(0, n, 5):
            z = rise * (i + 1) + 0.8
            cyl(t, sx * (width / 2 - 0.35), y0 + tread * (i + 0.5), z, 0.2, 0.18, 2.4, seg=6, uvs=4.0)
            pts.append(Vector((sx * (width / 2 - 0.35), y0 + tread * (i + 0.5), z + 2.1)))
        rope(rp, pts, 0.09)
    obj(name, "Steps", st, MATS["Amb_Stone"])
    obj(name, "Walls", w, MATS["Amb_StoneDark"])
    obj(name, "Timber", t, MATS["Amb_Timber"])
    obj(name, "Rope", rp, MATS["Amb_Rope"], smooth=True)


def grotto_landing():
    N = "Amber_Grotto_Landing"
    rr = random.Random(2611)
    s, c, b, g = L(), L(), L(), L()
    for ix in range(5):
        for iy in range(4):
            bx(s, -8.0 + ix * 4.0 + rr.uniform(-0.1, 0.1), -5.25 + iy * 3.5, -0.6 + rr.uniform(-0.05, 0.05), 3.9, 3.4, 1.6, bev=0.14, jag=0.04)
    for sx in (-1, 1):
        bx(c, sx * 9.6, 0, -0.6, 1.2, 14.0, 2.0, bev=0.15, jag=0.2)
    for k in range(3):  # candles and a bronze offering bowl at the back
        cyl(g, -2.0 + k * 1.2, 6.0, 1.0, 0.14, 0.14, 0.5 + 0.2 * k, seg=6)
    lathe(b, [(0.05, 0.0), (0.9, 0.0), (1.2, 0.5), (1.0, 0.7), (0.6, 0.4), (0.05, 0.4)], 2.4, 6.0, 1.0, seg=14)
    obj(N, "Stone", s, MATS["Amb_Stone"])
    obj(N, "Coping", c, MATS["Amb_StoneDark"])
    obj(N, "Bronze", b, MATS["Amb_Bronze"])
    obj(N, "Glow", g, MATS["Amb_Glow"])


def bell_post():
    N = "Amber_Bell_Post"
    s, t, rf, b, c = L(), L(), L(), L(), L()
    bx(s, 0, 0, -0.5, 3.0, 3.0, 1.3, bev=0.15)
    bx(s, 0, 0, 0.8, 1.5, 1.5, 7.8, bev=0.15)
    bx(t, 0, 0, 8.6, 3.8, 1.0, 0.6, mode="timber", bev=0.05)
    for sx in (-1, 1):
        bx(t, sx * 1.6, 0, 7.4, 0.5, 0.6, 1.4, mode="timber", bev=0.04)
    roof_rect(rf, 2.4, 1.4, 9.2, 1.6, curl=0.8, n=8)
    tube(t, [Vector((0, -0.4, 8.7)), Vector((0, -1.2, 8.7))], [0.15, 0.15], sides=5)
    bell(b, 0, -0.9, 8.5, 0.8)
    tube(c, [Vector((0, -0.9, 6.6)), Vector((0.05, -0.95, 5.2)), Vector((0.0, -0.9, 4.0))], [0.08, 0.08, 0.06], sides=4)
    bx(c, 0.0, -0.9, 3.4, 0.25, 0.25, 0.6, bev=0.0)
    obj(N, "Stone", s, MATS["Amb_Stone"])
    obj(N, "Timber", t, MATS["Amb_Lacquer"])
    obj(N, "Roof", rf, MATS["Amb_Roof"])
    obj(N, "Bronze", b, MATS["Amb_Bronze"])
    obj(N, "Cloth", c, MATS["Amb_Cloth"])


def cairn():
    N = "Amber_Cairn"
    rr = random.Random(2621)
    s = L()
    z = 0.0
    for r, h in ((1.5, 1.1), (1.25, 0.9), (1.0, 0.8), (0.75, 0.7), (0.5, 0.6)):
        rock(s, Vector((rr.uniform(-0.12, 0.12), rr.uniform(-0.12, 0.12), z + h / 2)), Vector((r, r * rr.uniform(0.8, 1.0), h / 2)), rr, sub=2,
             flat_top=z + h * 0.95, bottom=z, rough=0.06, lump=0.15)
        z += h * 0.88
    obj(N, "Stone", s, MATS["Amb_Stone"])


def cave_rib():
    N = "Amber_Cave_Rib"
    s = L()
    for sx in (-1, 1):
        bx(s, sx * 7.6, 0, -0.4, 2.8, 3.0, 8.4, bev=0.3, jag=0.4)
    arch(s, 0.0, 0.0, 8.0, 6.2, 2.0, 3.0, n=13, gap=0.06, a0=0.0, a1=math.pi)
    for k in range(6):
        a = math.pi * (k + 0.5) / 6
        bx(s, math.cos(a) * 8.4, 0, 8.0 + math.sin(a) * 8.4 - 0.6, 1.6, 2.6, 1.2, bev=0.25, jag=0.4)
    obj(N, "Stone", s, MATS["Amb_StoneDark"])


def cave_roof():
    N = "Amber_Cave_Roof"
    rr = random.Random(2631)
    s = L()
    rock(s, Vector((0, 0, 1.5)), Vector((12.0, 12.0, 1.6)), rr, sub=3, flat_top=2.9, bottom=0.0, rough=0.05, lump=0.12)
    obj(N, "Stone", s, MATS["Amb_StoneDark"])


def cave_stair():
    N = "Amber_Cave_Stair"
    st, w = L(), L()
    n, rise, tread, width = 10, 0.8, 2.0, 10.0
    steps(st, n, rise, tread, width - 1.8, y0=-n * tread / 2, jag=0.12)
    for sx in (-1, 1):
        for i in range(0, n, 2):
            bx(w, sx * (width / 2 - 0.45), -n * tread / 2 + tread * (i + 1), 0.0, 0.9, tread * 2, rise * (i + 2) + 0.6, bev=0.15, jag=0.3)
    obj(N, "Steps", st, MATS["Amb_Stone"])
    obj(N, "Walls", w, MATS["Amb_StoneDark"])


# ------------------------------------------------------------------------------------------ village
def lattice(t, x0, x1, z0, z1, y, d=0.18, n=6, rz=0.0):
    """A window lattice in the XZ plane at y (rz turns it about Z through the origin)."""
    n0 = nf(t)
    for k in range(n + 1):
        bx(t, x0 + (x1 - x0) * k / n, y, z0, d, d, z1 - z0, mode="timber", bev=0.0)
    m = max(2, int(n * (z1 - z0) / (x1 - x0)))
    for k in range(m + 1):
        bx(t, (x0 + x1) / 2, y, z0 + (z1 - z0) * k / m - d / 2, x1 - x0, d, d, mode="timber", bev=0.0)
    move(t, n0, rz=rz)


def house(N, W, D, two, seed):
    """A ravine house: a stone ground storey, a plaster upper storey in a lacquered frame (two), a curved tile roof, lanterns, a woodpile."""
    s, p, t, rf, g, c = L(), L(), L(), L(), L(), L()
    bx(s, 0, 0, -0.8, W + 1.2, D + 1.2, 1.4, bev=0.15)
    H1 = 6.2
    for sx in (-1, 1):  # front wall either side of the door, the door head
        bx(s, sx * (W / 4 + 1.0), -D / 2, 0.6, W / 2 - 2.0, 1.2, H1, bev=0.12)
    bx(s, 0, -D / 2, 5.2, 4.0, 1.2, H1 - 4.6, bev=0.1)
    bx(s, 0, D / 2, 0.6, W, 1.2, H1, bev=0.12)
    for sx in (-1, 1):
        bx(s, sx * W / 2, 0, 0.6, 1.2, D, H1, bev=0.12)
        for yy in (-D / 4, D / 4):  # side windows: a frame and a lattice
            bx(t, sx * (W / 2 + 0.65), yy, 2.8, 0.2, 2.0, 1.8, mode="timber", bev=0.02)
            lattice(t, yy - 0.9, yy + 0.9, 2.9, 4.5, -sx * (W / 2 + 0.75), n=4, rz=math.pi / 2)
    for sx in (-1, 1):  # noren curtain at the door on its rod
        bx(c, sx * 0.95, -D / 2 - 0.75, 2.6, 1.8, 0.08, 2.3, bev=0.0)
    tube(t, [Vector((-1.9, -D / 2 - 0.75, 4.95)), Vector((1.9, -D / 2 - 0.75, 4.95))], [0.08, 0.08], sides=4)
    top = 0.6 + H1
    if two:
        H2 = 5.4
        bx(t, 0, 0, top, W + 1.6, D + 1.6, 0.6, mode="timber", bev=0.05)  # jettied floor and its corbels
        for sx in (-1, 1):
            for sy in (-1, 1):
                tube(t, [Vector((sx * W / 2, sy * D / 2, top - 1.6)), Vector((sx * (W / 2 + 0.7), sy * (D / 2 + 0.7), top))], [0.22, 0.22], sides=5)
        z2 = top + 0.6
        for sy in (-1, 1):
            bx(p, 0, sy * (D / 2 + 0.2), z2, W + 0.4, 0.5, H2, bev=0.05)
        for sx in (-1, 1):
            bx(p, sx * (W / 2 + 0.2), 0, z2, 0.5, D + 0.4, H2, bev=0.05)
        for x in np.linspace(-W / 2 - 0.3, W / 2 + 0.3, 5):  # frame posts proud of the plaster
            for sy in (-1, 1):
                bx(t, x, sy * (D / 2 + 0.55), z2, 0.45, 0.3, H2, mode="timber", bev=0.03)
        for sy in (-1, 1):
            for zz in (z2, z2 + H2 / 2, z2 + H2 - 0.4):
                bx(t, 0, sy * (D / 2 + 0.55), zz, W + 1.0, 0.3, 0.4, mode="timber", bev=0.03)
        lattice(t, -2.4, 2.4, z2 + 1.2, z2 + H2 - 1.2, -D / 2 - 0.62, n=6)
        bx(t, 0, -D / 2 - 1.6, z2 - 0.1, W - 2.0, 2.4, 0.35, mode="timber", bev=0.03)  # balcony
        for x in np.linspace(-W / 2 + 1.2, W / 2 - 1.2, 9):
            bx(t, x, -D / 2 - 2.7, z2 + 0.25, 0.22, 0.22, 1.3, mode="timber", bev=0.0)
        bx(t, 0, -D / 2 - 2.7, z2 + 1.5, W - 2.0, 0.35, 0.3, mode="timber", bev=0.03)
        for sx in (-1, 1):
            tube(t, [Vector((sx * (W / 2 - 1.2), -D / 2 - 0.4, z2 - 2.2)), Vector((sx * (W / 2 - 1.2), -D / 2 - 2.6, z2 - 0.1))], [0.18, 0.18], sides=5)
        top = z2 + H2
    roof_rect(rf, W / 2 + 2.4, D / 2 + 2.4, top, 3.4 + 0.08 * W, curl=1.4 + 0.02 * W, n=12)
    for sx in (-1, 1):  # lanterns either side of the door
        tube(t, [Vector((sx * 2.4, -D / 2 - 0.9, 0.6 + H1)), Vector((sx * 2.4, -D / 2 - 0.9, 0.6 + H1 - 0.6))], [0.04, 0.04], sides=3)
        paper_lantern(g, sx * 2.4, -D / 2 - 0.9, 0.6 + H1 - 1.2, 0.5, 1.0)
    for k in range(4):  # firewood stack against the east wall
        for j in range(3 - k // 2):
            x = W / 2 + 1.0 + j * 0.55 + 0.27 * (k % 2)
            tube(t, [Vector((x, -D / 4 - 1.5, 0.9 + k * 0.5)), Vector((x, -D / 4 + 1.5, 0.9 + k * 0.5))], [0.25, 0.25], sides=5)
    lathe(s, [(0.05, 0), (0.7, 0), (0.95, 0.6), (0.85, 1.4), (0.55, 1.7), (0.6, 1.85), (0.05, 1.85)], -W / 2 - 1.2, -D / 2 + 1.0, 0.6, seg=10)
    obj(N, "Stone", s, MATS["Amb_Stone"])
    if two:
        obj(N, "Plaster", p, MATS["Amb_Plaster"])
    obj(N, "Timber", t, MATS["Amb_Lacquer"])
    obj(N, "Roof", rf, MATS["Amb_Roof"])
    obj(N, "Glow", g, MATS["Amb_Glow"])
    obj(N, "Cloth", c, MATS["Amb_Cloth"])


def pointed_ring(t, xc, y, zs, w, th=0.28, d=0.5, k=5):
    """An equilateral pointed arch in the XZ plane: two arcs of radius w, each struck from the opposite springer at (xc -+ w/2, zs);
    timber segments k per side. Apex at zs + 0.866 w."""
    for side in (-1, 1):
        cx = xc - side * w / 2  # the left arc is struck from the right springer, and the reverse
        a0 = math.pi if side == -1 else 0.0
        a1 = 2 * math.pi / 3 if side == -1 else math.pi / 3
        for i in range(k):
            s, e = a0 + (a1 - a0) * i / k, a0 + (a1 - a0) * (i + 1) / k
            p0 = Vector((cx + w * math.cos(s), 0, zs + w * math.sin(s)))
            p1 = Vector((cx + w * math.cos(e), 0, zs + w * math.sin(e)))
            m, dv = (p0 + p1) / 2, p1 - p0
            n0 = nf(t)
            bx(t, 0, 0, -th / 2, dv.length + 0.06, d, th, mode="timber", bev=0.03)
            move(t, n0, m.x, y, m.z, ry=-math.atan2(dv.z, dv.x))


def arch_x(xc, w, zs, z):
    """Half width of an equilateral pointed arch (span w, springing zs) at height z."""
    if z <= zs:
        return w / 2
    dz = z - zs
    return max(0.0, math.sqrt(max(w * w - dz * dz, 0.0)) - w / 2)


def pointed_window(t, p, xc, x0, x1, sill, w, y, zt):
    """A pointed lattice window of span w in a plaster bay [x0, x1] that runs to zt: frame, lattice, head bars, and plaster round it
    (below the sill, either side, the spandrels in strips that follow the arc, and above the apex)."""
    zs = sill + 1.9
    apex = zs + 0.866 * w
    bx(t, xc, y - 0.05, sill - 0.25, w + 0.6, 0.6, 0.25, mode="timber", bev=0.03)  # sill board
    for sx in (-1, 1):
        bx(t, xc + sx * (w / 2 + 0.12), y, sill, 0.26, 0.5, zs - sill, mode="timber", bev=0.03)
    pointed_ring(t, xc, y, zs, w + 0.24, 0.26, 0.5)
    lattice(t, xc - w / 2 + 0.1, xc + w / 2 - 0.1, sill, zs, y + 0.12, d=0.12, n=4)
    for k in (-1, 0, 1):  # head bars, each up to the arc
        x = xc + k * w / 4
        top = zs + math.sqrt(max(w * w - (abs(x - xc) + w / 2) ** 2, 0.0))
        bx(t, x, y + 0.12, zs, 0.12, 0.12, top - zs, mode="timber", bev=0.0)
    pw = 0.4
    bx(p, (x0 + x1) / 2, y + 0.35, 0.8, x1 - x0, pw, sill - 0.8, bev=0.04)
    for sx, xa, xb in ((-1, x0, xc - w / 2 - 0.25), (1, xc + w / 2 + 0.25, x1)):
        if xb - xa > 0.05:
            bx(p, (xa + xb) / 2, y + 0.35, sill, xb - xa, pw, zt - sill, bev=0.04)
    n = 5
    for i in range(n):  # spandrels: strips whose inner edges follow the arc
        za, zb = zs + (apex - zs) * i / n, zs + (apex - zs) * (i + 1) / n
        hx = arch_x(xc, w + 0.5, zs, zb)
        for sx in (-1, 1):
            xa, xb = (xc - w / 2 - 0.25, xc - hx) if sx < 0 else (xc + hx, xc + w / 2 + 0.25)
            if xb - xa > 0.05:
                bx(p, (xa + xb) / 2, y + 0.35, za, xb - xa, pw, zb - za + 0.02, bev=0.0)
    bx(p, xc, y + 0.35, apex - 0.05, w + 0.5, pw, zt - apex + 0.05, bev=0.04)


def cliff_dwelling(N, B, seed):
    """A dwelling cut into the ravine's west wall (win-134): a lacquered timber front with plaster panels and pointed lattice windows, set in
    a rough rock surround under a rock overhang, with a small curved eave on brackets and a stone threshold that steps down toward the chasm.
    B (variant): an off-centre door, a wide and a narrow window, prayer flags strung from rock to rock, an offering niche with candles, a bench.
    Front -Y; the back rock (y > 0.6) sits in the cliff. 16 x 12 x 12."""
    rr = random.Random(seed)
    w, s, p, t, rf, g, c = L(), L(), L(), L(), L(), L(), L()
    ro, bz = L(), L()
    TOP = 7.8  # the frame's head beam
    # rock: the back mass the front is cut into, the jambs either side, the overhang
    # mode "timber" lays the sandstone streaks along each block's long side, so the bedding runs level as in the ravine wall
    bx(w, 0, 3.0, -2.6, 17.0, 4.8, 14.4, mode="timber", bev=0.3, jag=0.35)
    for sx in (-1, 1):
        z = -2.4
        while z < 9.6:
            h = rr.uniform(1.6, 2.6)
            wide = 1.0 - 0.35 * max(z, 0.0) / 9.6  # the jamb widens toward its foot
            bx(w, sx * (rr.uniform(6.9, 7.4) + 0.4 * (1 - wide)), rr.uniform(0.4, 0.9), z, rr.uniform(2.0, 2.8) * (0.8 + 0.6 * wide),
               rr.uniform(4.6, 5.6), h + 0.3, rz=rr.uniform(-0.12, 0.12), mode="timber", bev=0.25, jag=0.4)
            n0 = nf(w)  # a facing stone, set proud and tilted, so the jamb's face is not one plane
            bx(w, 0, 0, -h * 0.4, rr.uniform(1.2, 1.9), rr.uniform(0.9, 1.4), h * 0.8, mode="timber", bev=0.2, jag=0.35)
            move(w, n0, sx * rr.uniform(6.5, 7.3), rr.uniform(-2.5, -1.9), z + h / 2, ry=rr.uniform(-0.15, 0.15), rx=rr.uniform(-0.1, 0.1))
            z += h
        for k in range(2):  # fallen blocks at the foot of the jamb
            bx(w, sx * rr.uniform(7.6, 8.6), rr.uniform(-4.2, -2.6), -1.6, rr.uniform(1.2, 1.9), rr.uniform(1.2, 1.8), rr.uniform(1.4, 2.2),
               rz=rr.uniform(-0.6, 0.6), bev=0.2, jag=0.3)
    x = -8.6
    while x < 8.6:  # the overhang: a lip of blocks, deeper and lower at the middle
        wd = min(rr.uniform(2.6, 3.6), 8.6 - x)
        mid = 1.0 - abs(x + wd / 2) / 8.6
        bx(w, x + wd / 2, rr.uniform(-0.2, 0.4) - 1.2 * mid, 9.5 - 0.3 * mid + rr.uniform(-0.15, 0.15), wd + 0.3, rr.uniform(6.4, 7.2) + 1.6 * mid,
           rr.uniform(2.2, 2.8), rz=rr.uniform(-0.05, 0.05), mode="timber", bev=0.3, jag=0.45)
        if abs(x + wd / 2) > 3.0:  # a tooth of rock hangs under the lip, clear of the eave
            n0 = nf(w)
            bx(w, 0, 0, -0.5, wd * 0.5, 1.4, 1.0, mode="timber", bev=0.2, jag=0.3)
            move(w, n0, x + wd / 2, -2.9 - 0.8 * mid, 9.1, ry=rr.uniform(-0.2, 0.2))
        x += wd
    # the threshold: a paved platform and steps down to the terrace
    for x0, x1 in ((-6.4, -2.2), (-2.2, 2.2), (2.2, 6.4)):
        bx(s, (x0 + x1) / 2, -2.3, -2.6, x1 - x0 - 0.06, 5.4, 3.4, bev=0.12)
    dx = -2.6 if B else 0.0  # the steps sit before the door
    for k, (yy, top) in enumerate(((-5.6, 0.3), (-6.7, -0.2), (-7.7, -0.7))):
        bx(s, dx + rr.uniform(-0.1, 0.1), yy, -2.6, 4.2 - 0.3 * k, 1.1, top + 2.6, bev=0.1)
    # the front: bays between lacquered posts
    y = -0.3
    bays = [(-5.6, -1.0, "door"), (-1.0, 3.4, "win"), (3.4, 5.6, "small")] if B else [(-5.6, -1.8, "win"), (-1.8, 1.8, "door"), (1.8, 5.6, "win")]
    for xp in sorted({b[0] for b in bays} | {b[1] for b in bays}):
        bx(t, xp, y, 0.8, 0.55, 0.6, TOP - 0.8, mode="timber", bev=0.04)
    bx(t, 0, y, 0.6, 11.9, 0.7, 0.4, mode="timber", bev=0.04)  # sole plate
    bx(t, 0, y - 0.05, TOP, 12.6, 0.8, 0.55, mode="timber", bev=0.05)  # head beam
    for x0, x1, kind in bays:
        xc = (x0 + x1) / 2
        if kind == "door":
            dw = 2.6
            for sx in (-1, 1):
                bx(t, xc + sx * dw / 4, y + 0.55, 0.8, dw / 2 - 0.04, 0.18, 4.6, mode="timber", bev=0.03)  # the two leaves, a little in
                for zz in (1.6, 3.2, 4.8):
                    bx(t, xc + sx * dw / 4, y + 0.42, zz, dw / 2 - 0.3, 0.1, 0.16, mode="timber", bev=0.0)
            bx(t, xc, y - 0.2, 5.4, dw + 1.2, 0.8, 0.5, mode="timber", bev=0.04)  # lintel
            for sx in (-1, 1):
                bx(t, xc + sx * (dw / 2 + 0.2), y, 0.8, 0.3, 0.55, 4.6, mode="timber", bev=0.03)
                if x1 - x0 - dw > 1.4:
                    bx(p, xc + sx * ((x1 - x0) / 2 + dw / 2 + 0.35) / 2, y + 0.35, 0.8, (x1 - x0) / 2 - dw / 2 - 0.35, 0.4, TOP - 0.8, bev=0.04)
            bx(p, xc, y + 0.35, 5.9, x1 - x0 - 0.4, 0.4, TOP - 5.9, bev=0.04)
            bx(t, xc, y - 0.32, 6.25, 1.6, 0.12, 0.9, mode="timber", bev=0.02)  # name board
            for sx in (-1, 1):  # noren on its rod
                bx(c, xc + sx * (dw / 4 + 0.02), y - 0.75, 3.2, dw / 2 - 0.1, 0.06, 2.0, bev=0.0)
            tube(t, [Vector((xc - dw / 2 - 0.2, y - 0.75, 5.25)), Vector((xc + dw / 2 + 0.2, y - 0.75, 5.25))], [0.07, 0.07], sides=4)
        else:
            ww = 1.2 if kind == "small" else min(2.2, x1 - x0 - 1.4)
            pointed_window(t, p, xc, x0 + 0.27, x1 - 0.27, 2.4 if kind == "small" else 2.0, ww, y, TOP)
    # the eave: a short curved roof on a row of brackets, tucked under the rock lip
    brackets(t, -5.4, 5.4, y - 0.3, TOP - 0.9, 5)
    roof_rect(rf, 7.0, 1.9, TOP + 0.5, 1.2, curl=1.1, flat=0.35, thick=0.45, y=-1.9, n=10)
    for sx in (-1, 1):
        tube(t, [Vector((sx * 4.0, -3.3, TOP + 0.6)), Vector((sx * 4.0, -3.3, TOP - 0.2))], [0.04, 0.04], sides=3)
        paper_lantern(g, sx * 4.0, -3.3, TOP - 0.75, 0.45, 0.9)
    if B:
        # prayer flags strung across the rock lip, sagging, every flag a little turned
        pts = [Vector((-7.2 + 14.4 * k / 10, -3.0, 9.1 - 0.9 * math.sin(math.pi * k / 10))) for k in range(11)]
        tube(ro, pts, [0.05] * len(pts), sides=4)
        for k in range(1, 10):
            q = pts[k]
            n0 = nf(c)
            bx(c, 0, 0, -0.95, 0.7, 0.04, 0.9, bev=0.0)
            move(c, n0, q.x, q.y, q.z, rz=rr.uniform(-0.25, 0.25))
        # offering niche on the north jamb: a ledge, a little roof, a bronze bowl and three candles
        nx = -6.9
        bx(s, nx, -2.6, 2.6, 1.6, 1.2, 0.35, bev=0.06)
        for k in range(2):
            bx(s, nx + 0.5 - k, -2.6, 0.8, 0.35, 0.9, 1.8, bev=0.06)
        lathe(bz, [(0.05, 0), (0.35, 0), (0.5, 0.2), (0.45, 0.35), (0.05, 0.3)], nx + 0.25, -2.6, 2.95, seg=10)
        for k, (cx, ch) in enumerate(((-0.45, 0.5), (-0.15, 0.35), (0.6, 0.45))):
            cyl(g, nx + cx, -2.7 + 0.15 * k, 2.95, 0.09, 0.09, ch, seg=6)
        roof_rect(rf, 1.1, 0.8, 4.0, 0.55, curl=0.6, flat=0.3, thick=0.2, x=nx, y=-2.5, n=6)
        bx(t, 4.4, -3.6, 0.8, 2.6, 0.7, 0.18, mode="timber", bev=0.03)  # a bench by the narrow window
        for sx in (-1, 1):
            bx(t, 4.4 + sx * 1.05, -3.6, 0.8, 0.22, 0.5, 0.95, mode="timber", bev=0.02)
        lathe(s, [(0.05, 0), (0.45, 0), (0.6, 0.4), (0.5, 0.95), (0.35, 1.05), (0.4, 1.15), (0.05, 1.15)], 5.8, -2.8, 0.8, seg=10)  # water jar
    else:
        stone_lantern(s, s, rf, g, 6.4, -4.6, 0.8)
        for k in range(3):  # firewood against the south jamb
            for j in range(3 - k):
                xx = -6.1 + j * 0.5 + 0.25 * k
                tube(t, [Vector((xx, -3.6, 1.05 + k * 0.45)), Vector((xx, -1.4, 1.05 + k * 0.45))], [0.22, 0.22], sides=5)
    obj(N, "Walls", w, MATS["Amb_StoneDark"])
    obj(N, "Stone", s, MATS["Amb_Stone"])
    obj(N, "Plaster", p, MATS["Amb_Plaster"])
    obj(N, "Timber", t, MATS["Amb_Lacquer"])
    obj(N, "Roof", rf, MATS["Amb_Roof"])
    obj(N, "Glow", g, MATS["Amb_Glow"])
    obj(N, "Cloth", c, MATS["Amb_Cloth"])
    if B:
        obj(N, "Rope", ro, MATS["Amb_Rope"])
        obj(N, "Bronze", bz, MATS["Amb_Bronze"])


def teahouse():
    N = "Amber_TeaHouse"
    s, p, t, tw, rf, g, c, b = L(), L(), L(), L(), L(), L(), L(), L()
    W, D = 20.0, 16.0
    bx(s, 0, 0, -0.8, W + 2.0, D + 2.0, 1.6, bev=0.2)
    for k in range(3):
        bx(s, 0, -D / 2 - 3.4 + k * 0.8, -0.8, 7.0, 0.8, 0.53 * (k + 1), bev=0.05)
    for x in np.linspace(-W / 2, W / 2, 5):  # open ground floor: lacquer columns
        for y in (-D / 2, D / 2):
            column(t, s, x, y, 0.8, 5.9, 0.55)
    for y in (-D / 2 + 5.3, D / 2 - 5.3):
        for sx in (-1, 1):
            column(t, s, sx * W / 2, y, 0.8, 5.9, 0.55)
    bx(p, 0, D / 2 - 0.3, 0.8, W, 0.5, 6.6, bev=0.04)
    for tx, ty in ((-6.0, -3.0), (0.0, -3.0), (6.0, -3.0), (-3.0, 2.5), (3.0, 2.5)):  # tables, stools, teapots
        cyl(tw, tx, ty, 0.8, 0.25, 0.25, 2.2, seg=8)
        cyl(tw, tx, ty, 3.0, 1.5, 1.5, 0.25, seg=14)
        for a in range(4):
            ang = a * math.pi / 2 + 0.4
            cyl(tw, tx + math.cos(ang) * 2.2, ty + math.sin(ang) * 2.2, 0.8, 0.45, 0.45, 1.5, seg=8)
        lathe(b, [(0.05, 0), (0.3, 0), (0.42, 0.25), (0.3, 0.5), (0.1, 0.55), (0.05, 0.55)], tx, ty, 3.25, seg=8)
    bx(t, 0, 0, 7.4, W + 1.6, D + 1.6, 0.6, mode="timber", bev=0.05)
    brackets(t, -W / 2, W / 2, -D / 2, 6.9, 7)
    roof_rect(rf, W / 2 + 2.6, D / 2 + 2.6, 8.0, 1.8, curl=1.6, flat=0.6, n=12)  # lower eave, then the plaster upper storey
    z2 = 9.0
    for sy in (-1, 1):
        bx(p, 0, sy * (D / 2 - 1.5), z2, W - 3.0, 0.5, 5.4, bev=0.05)
    for sx in (-1, 1):
        bx(p, sx * (W / 2 - 1.5), 0, z2, 0.5, D - 3.0, 5.4, bev=0.05)
    for x in np.linspace(-W / 2 + 1.5, W / 2 - 1.5, 6):
        for sy in (-1, 1):
            bx(t, x, sy * (D / 2 - 1.15), z2, 0.45, 0.3, 5.4, mode="timber", bev=0.03)
    for x0 in (-6.4, -1.6, 3.2):
        lattice(t, x0, x0 + 3.2, z2 + 1.2, z2 + 4.2, -D / 2 + 1.05, n=6)
    roof_rect(rf, W / 2 + 1.0, D / 2 + 1.0, z2 + 5.4, 4.6, curl=2.0, n=14)
    finial(b, 0, 0, z2 + 9.8, 2.2, 0.6)
    eave_bells(b, W / 2 + 1.0, D / 2 + 1.0, z2 + 6.2, 0.4)
    for x in np.linspace(-W / 2 + 1.0, W / 2 - 1.0, 7):  # a row of paper lanterns under the lower eave
        tube(t, [Vector((x, -D / 2 - 1.4, 7.9)), Vector((x, -D / 2 - 1.4, 7.0))], [0.04, 0.04], sides=3)
        paper_lantern(g, x, -D / 2 - 1.4, 6.3, 0.6, 1.2)
    for sx in (-1, 1):  # two long hanging banners at the entrance
        bx(c, sx * 3.0, -D / 2 - 0.9, 1.4, 1.6, 0.08, 5.6, bev=0.0)
        tube(t, [Vector((sx * 3.0 - 1.0, -D / 2 - 0.9, 7.1)), Vector((sx * 3.0 + 1.0, -D / 2 - 0.9, 7.1))], [0.1, 0.1], sides=4)
    obj(N, "Stone", s, MATS["Amb_Stone"])
    obj(N, "Plaster", p, MATS["Amb_Plaster"])
    obj(N, "Timber", t, MATS["Amb_Lacquer"])
    obj(N, "Goods", tw, MATS["Amb_Timber"])
    obj(N, "Roof", rf, MATS["Amb_Roof"])
    obj(N, "Glow", g, MATS["Amb_Glow"])
    obj(N, "Cloth", c, MATS["Amb_Cloth"])
    obj(N, "Bronze", b, MATS["Amb_Bronze"])


def market_stall(N, seed, wide=False):
    rr = random.Random(seed)
    t, a, gd, c = L(), L(), L(), L()
    W, D = (12.0, 7.0) if wide else (9.0, 6.0)
    for sx in (-1, 1):
        for sy in (-1, 1):
            bx(t, sx * (W / 2 - 0.3), sy * (D / 2 - 0.3), 0.0, 0.5, 0.5, 6.4 if sy > 0 else 5.2, mode="timber", bev=0.04)
    bx(t, 0, -D / 2 + 1.2, 0.0, W - 0.8, 1.6, 2.6, mode="timber", bev=0.05)  # counter
    bx(t, 0, -D / 2 + 1.2, 2.6, W - 0.4, 2.0, 0.25, mode="timber", bev=0.03)
    bx(t, 0, D / 2 - 1.0, 0.0, W - 1.0, 1.2, 1.0, mode="timber", bev=0.04)  # back shelf
    bx(t, 0, D / 2 - 1.0, 2.2, W - 1.0, 1.2, 0.2, mode="timber", bev=0.02)
    n0 = nf(a)  # striped awning sloping down to the front, with a scalloped valance
    bx(a, 0, 0, 0, W + 1.2, D + 1.8, 0.12, bev=0.0, uvs=6.0)
    a.faces.ensure_lookup_table()
    for v in {v for f in a.faces[n0:] for v in f.verts}:
        v.co.z += 5.2 + 1.4 * (v.co.y + (D + 1.8) / 2) / (D + 1.8)
    for k in range(int(W + 1.2)):
        bx(a, -(W + 1.2) / 2 + k + 0.5, -(D + 1.8) / 2, 4.5 - 0.25 * (k % 2), 0.95, 0.06, 0.7 + 0.25 * (k % 2), bev=0.0)
    for k in range(int(W / 1.6)):  # baskets of produce on the counter
        x = -W / 2 + 1.2 + k * 1.6
        lathe(gd, [(0.05, 0), (0.6, 0), (0.75, 0.45), (0.7, 0.55), (0.05, 0.55)], x, -D / 2 + 1.2, 2.85, seg=10)
        rock(gd, Vector((x, -D / 2 + 1.2, 3.5)), Vector((0.55, 0.55, 0.28)), rr, sub=1, rough=0.2, lump=0.4)
    for k in range(int(W / 1.8)):  # jars on the back shelf
        lathe(gd, [(0.05, 0), (0.4, 0), (0.55, 0.5), (0.45, 1.0), (0.22, 1.2), (0.28, 1.35), (0.05, 1.35)], -W / 2 + 1.2 + k * 1.8, D / 2 - 1.0, 2.4, seg=10)
    for x in (-W / 2 - 0.6, W / 2 + 0.6):  # sacks at the sides
        for k in range(2):
            rock(gd, Vector((x, -1.0 + k * 1.6, 0.7)), Vector((0.8, 0.7, 0.75)), rr, sub=1, rough=0.1, lump=0.3, bottom=0.0)
    for k in range(4):  # gourds hanging from the front beam
        x = -W / 2 + 1.5 + k * (W - 3) / 3
        tube(c, [Vector((x, -D / 2 + 0.2, 5.1)), Vector((x, -D / 2 + 0.2, 4.3))], [0.03, 0.03], sides=3)
        lathe(gd, [(0.05, 0), (0.3, -0.2), (0.4, -0.6), (0.2, -0.95), (0.05, -1.0)], x, -D / 2 + 0.2, 4.3, seg=8)
    obj(N, "Timber", t, MATS["Amb_Timber"])
    obj(N, "Cloth", a, MATS["Amb_Awning"])
    obj(N, "Goods", gd, MATS["Amb_Goods"])
    obj(N, "Rope", c, MATS["Amb_Rope"])


def bell_cluster():
    N = "Amber_Bell_Cluster"
    s, t, b, c, rf = L(), L(), L(), L(), L()
    bx(s, 0, 0, -0.5, 8.0, 3.4, 1.2, bev=0.15)
    for sx in (-1, 1):
        bx(s, sx * 3.4, 0, 0.7, 1.3, 1.3, 1.0, bev=0.1)
        bx(t, sx * 3.4, 0, 1.7, 0.8, 0.8, 6.9, mode="timber", bev=0.05)
        tube(t, [Vector((sx * 3.4, 0, 4.4)), Vector((sx * 2.2, 0, 8.4))], [0.18, 0.18], sides=5)
    bx(t, 0, 0, 8.6, 8.6, 0.9, 0.8, mode="timber", bev=0.06)
    roof_rect(rf, 4.8, 1.6, 9.4, 1.6, curl=0.9, n=8)
    for x, r in ((-2.4, 0.5), (-1.2, 0.7), (0.0, 0.95), (1.2, 0.7), (2.4, 0.5)):
        bell(b, x, 0, 8.6, r)
        tube(c, [Vector((x, 0, 8.6 - r * 2.2 - 0.1)), Vector((x, 0.05, 8.6 - r * 2.2 - 1.4))], [0.05, 0.04], sides=3)
    obj(N, "Stone", s, MATS["Amb_Stone"])
    obj(N, "Timber", t, MATS["Amb_Lacquer"])
    obj(N, "Bronze", b, MATS["Amb_Bronze"])
    obj(N, "Cloth", c, MATS["Amb_Cloth"])
    obj(N, "Roof", rf, MATS["Amb_Roof"])


def banner_pole():
    N = "Amber_Banner_Pole"
    s, t, c, b = L(), L(), L(), L()
    bx(s, 0, 0, -0.5, 2.6, 2.6, 1.4, bev=0.15)
    cyl(t, 0, 0, 0.9, 0.32, 0.26, 16.6, seg=8, uvs=4.0)
    bx(t, 1.0, 0, 15.6, 2.8, 0.3, 0.3, mode="timber", bev=0.02)
    finial(b, 0, 0, 17.5, 1.2, 0.35)
    for k in range(10):  # a long banner from the crossbar, curving a little in the wind
        bx(c, 1.4, 0.18 * math.sin(k * 0.7), 15.5 - (k + 1) * 1.25, 2.0, 0.06, 1.27, bev=0.0)
    for x in (0.6, 1.4, 2.2):
        tube(c, [Vector((x, 0.0, 3.0)), Vector((x, 0.0, 2.2))], [0.06, 0.03], sides=3)
    obj(N, "Stone", s, MATS["Amb_Stone"])
    obj(N, "Timber", t, MATS["Amb_Lacquer"])
    obj(N, "Cloth", c, MATS["Amb_Cloth"])
    obj(N, "Bronze", b, MATS["Amb_Bronze"])


def lantern_string():
    N = "Amber_Lantern_String"
    t, rp, g, c = L(), L(), L(), L()
    S = 10.0
    for sx in (-1, 1):
        cyl(t, sx * S, 0, -0.6, 0.3, 0.26, 9.4, seg=8, uvs=4.0)
        bx(t, sx * S, 0, 8.6, 0.9, 0.3, 0.3, mode="timber", bev=0.02)
    pts = [Vector((-S + 2 * S * k / 16, 0, 8.4 - 2.2 * 4 * (k / 16) * (1 - k / 16))) for k in range(17)]
    rope(rp, pts, 0.06)
    for k in range(1, 8):
        q = pts[2 * k]
        tube(rp, [q, q - Vector((0, 0, 0.5))], [0.03, 0.03], sides=3)
        paper_lantern(g, q.x, q.y, q.z - 1.2, 0.55, 1.1)
    for k in range(16):  # prayer flags between the lanterns
        q = pts[k].lerp(pts[k + 1], 0.5)
        bx(c, q.x, q.y, q.z - 0.7, 0.45, 0.04, 0.7, bev=0.0)
    obj(N, "Timber", t, MATS["Amb_Lacquer"])
    obj(N, "Rope", rp, MATS["Amb_Rope"], smooth=True)
    obj(N, "Glow", g, MATS["Amb_Glow"])
    obj(N, "Cloth", c, MATS["Amb_Cloth"])


def well():
    N = "Amber_Well"
    s, t, rf, rp = L(), L(), L(), L()
    for k in range(14):
        a = TAU * k / 14
        bx(s, math.cos(a) * 2.2, math.sin(a) * 2.2, -0.4, 1.2, 0.7, 2.6, rz=a + math.pi / 2, bev=0.1, jag=0.06)
    cyl(s, 0, 0, 2.1, 2.9, 2.9, 0.35, seg=16)
    for sx in (-1, 1):
        bx(t, sx * 2.6, 0, 2.2, 0.5, 0.5, 4.6, mode="timber", bev=0.04)
    roof_rect(rf, 3.6, 2.4, 6.8, 1.8, curl=0.8, n=8)
    bx(t, 0, 0, 6.6, 5.8, 0.5, 0.4, mode="timber", bev=0.03)
    tube(t, [Vector((-2.4, 0, 5.4)), Vector((2.4, 0, 5.4))], [0.28, 0.28], sides=8)  # windlass
    rope(rp, [Vector((0.4, 0, 5.4)), Vector((0.4, 0, 3.6)), Vector((0.4, 0, 2.9))], 0.06)
    lathe(t, [(0.05, 0), (0.5, 0), (0.6, 0.8), (0.05, 0.8)], 1.4, 1.4, 2.45, seg=10)  # a bucket on the rim
    obj(N, "Stone", s, MATS["Amb_Stone"])
    obj(N, "Timber", t, MATS["Amb_Timber"])
    obj(N, "Roof", rf, MATS["Amb_Roof"])
    obj(N, "Rope", rp, MATS["Amb_Rope"], smooth=True)


def village_gate():
    N = "Amber_Village_Gate"
    s, t, rf, b, c = L(), L(), L(), L(), L()
    for x in (-9.0, -4.0, 4.0, 9.0):
        bx(s, x, 0, -0.6, 2.6, 3.2, 1.6, bev=0.15)
        cyl(t, x, 0, 1.0, 0.75, 0.7, 12.0 if abs(x) < 5 else 9.0, seg=10, uvs=4.0)
        for sy in (-1, 1):  # stone drums bracing the posts front and back
            bx(s, x, sy * 1.5, 1.0, 1.2, 0.8, 2.2, bev=0.1)
    bx(t, 0, 0, 10.6, 10.6, 1.2, 1.2, mode="timber", bev=0.05)
    bx(t, 0, 0, 12.4, 10.0, 1.0, 0.8, mode="timber", bev=0.05)
    for sx in (-1, 1):
        bx(t, sx * 6.5, 0, 7.8, 6.0, 1.0, 0.9, mode="timber", bev=0.05)
    bx(b, 0, -0.65, 9.0, 4.2, 0.2, 1.4, bev=0.03)  # name board
    roof_rect(rf, 6.6, 2.2, 13.2, 2.6, curl=1.6, n=10)
    for sx in (-1, 1):
        roof_rect(rf, 3.8, 1.9, 9.0, 1.8, curl=1.2, x=sx * 6.6, n=8)
    finial(b, 0, 0, 15.6, 1.4, 0.4)
    for x in (-4.0, 4.0):
        bx(c, x, -0.9, 3.6, 1.4, 0.06, 5.6, bev=0.0)
    obj(N, "Stone", s, MATS["Amb_Stone"])
    obj(N, "Timber", t, MATS["Amb_Lacquer"])
    obj(N, "Roof", rf, MATS["Amb_Roof"])
    obj(N, "Bronze", b, MATS["Amb_Bronze"])
    obj(N, "Cloth", c, MATS["Amb_Cloth"])


BUILD = [
    ("Amber_Mausoleum", mausoleum), ("Amber_Overlook_Pavilion", overlook_pavilion), ("Amber_Parapet", parapet),
    ("Amber_Span_Pylon", span_pylon), ("Amber_Rope_Post", rope_post), ("Amber_Lift_Station", lift_station), ("Amber_Lift_Pylon", lift_pylon),
    ("Amber_Cliff_Stair", lambda: cliff_stair("Amber_Cliff_Stair", 0.9, 2601)),
    ("Amber_Cliff_Stair_Low", lambda: cliff_stair("Amber_Cliff_Stair_Low", 0.7, 2602)),
    ("Amber_Cliff_Stair_Mid", lambda: cliff_stair("Amber_Cliff_Stair_Mid", 1.0, 2603)),
    ("Amber_Cliff_Stair_Steep", lambda: cliff_stair("Amber_Cliff_Stair_Steep", 1.15, 2604)),
    # win-134: the dwelling stair is cut down the west wall at 39 degrees; the four flights above climb 54 to 66 degrees and were
    # all dropped from its bed (a flight must climb within -1..+2 of the ground over its 11 studs). 22 x 0.4 = 8.8 over 11.
    ("Amber_Cliff_Stair_Gentle", lambda: cliff_stair("Amber_Cliff_Stair_Gentle", 0.4, 2605)),
    ("Amber_Grotto_Landing", grotto_landing), ("Amber_Bell_Post", bell_post), ("Amber_Cairn", cairn),
    ("Amber_Cave_Rib", cave_rib), ("Amber_Cave_Roof", cave_roof), ("Amber_Cave_Stair", cave_stair),
    ("Amber_House_A", lambda: house("Amber_House_A", 12.0, 10.0, True, 2701)),
    ("Amber_House_B", lambda: house("Amber_House_B", 10.0, 8.0, False, 2702)),
    ("Amber_TeaHouse", teahouse),
    ("Amber_Market_Stall", lambda: market_stall("Amber_Market_Stall", 2711)),
    ("Amber_Market_Stall_Wide", lambda: market_stall("Amber_Market_Stall_Wide", 2712, True)),
    ("Amber_Bell_Cluster", bell_cluster), ("Amber_Banner_Pole", banner_pole), ("Amber_Lantern_String", lantern_string),
    ("Amber_Well", well), ("Amber_Village_Gate", village_gate),
    # win-134: the dwellings cut into the west wall above the terrace at the dwelling stair's foot
    ("Amber_Cliff_Dwelling_A", lambda: cliff_dwelling("Amber_Cliff_Dwelling_A", False, 2801)),
    ("Amber_Cliff_Dwelling_B", lambda: cliff_dwelling("Amber_Cliff_Dwelling_B", True, 2802)),
]

prep()
ravine_mats()
run_family(BUILD)
